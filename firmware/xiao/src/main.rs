//! PacificaKey firmware for Seeed XIAO `nRF52840` (carrier PCB v2.0).
//!
//! Targets the stock Adafruit nRF52 bootloader with SoftDevice `S140 v7.3.0`
//! (`FLASH = 0x0002_7000..0x000E_D000`, UF2 family `0xADA52840`).

#![no_std]
#![no_main]
#![deny(clippy::all)]

mod board;

mod provisioning {
    include!(concat!(env!("OUT_DIR"), "/provisioning.rs"));
}

use core::mem;
use core::panic::PanicInfo;

use cortex_m_rt::{exception, ExceptionFrame};
use embassy_executor::Spawner;
use embassy_futures::select::{select, select3, Either, Either3};
use embassy_nrf::config::LfclkSource;
use embassy_nrf::interrupt;
use embassy_sync::blocking_mutex::raw::NoopRawMutex;
use embassy_sync::channel::Channel;
use embassy_sync::signal::Signal;
use embassy_time::{Instant, Timer};
use heapless::Vec;
use nrf_softdevice::ble::advertisement_builder::{
    Flag, LegacyAdvertisementBuilder, LegacyAdvertisementPayload, ServiceList,
};
use nrf_softdevice::ble::{gatt_server, peripheral, Connection};
use nrf_softdevice::{random_bytes, raw, Softdevice};
use pacifica_core::adc::VBAT_BOOT_SETTLE_MS;
use pacifica_core::controller::Controller;
use pacifica_core::protocol::{
    ChallengeFrame, CHALLENGE_LEN, DEVICE_NAME, MAX_COMMAND_LEN, NONCE_LEN, SERVICE_UUID_LE,
};

use crate::board::{
    force_outputs_safe_low_raw, qspi_flash_deep_power_down, QspiFlashPins, RelayOutputs, RelayPins,
    VbatAdc,
};

/// Status refresh interval while a BLE central is connected (updates RSSI,
/// `fob_rem_s`, and `uptime_s`). Disabled when disconnected for ultra-low power.
const CONNECTED_STATUS_REFRESH_MS: u64 = 2_000;

/// Maximum async retries when waiting for SoftDevice TRNG entropy pool refill.
const TRNG_MAX_ATTEMPTS: usize = 10;
const TRNG_RETRY_DELAY_MS: u64 = 2;

/// Primary `ADV_IND` (21 B <= 31 B): flags + complete 128-bit service UUID so
/// iOS CoreBluetooth background scanning matches reliably.
static ADV_DATA: LegacyAdvertisementPayload = LegacyAdvertisementBuilder::new()
    .flags(&[Flag::GeneralDiscovery, Flag::LE_Only])
    .services_128(ServiceList::Complete, &[SERVICE_UUID_LE])
    .build();

/// `SCAN_RSP` (13 B <= 31 B): complete local device name `PacificaKey`.
static SCAN_DATA: LegacyAdvertisementPayload = LegacyAdvertisementBuilder::new()
    .full_name(DEVICE_NAME)
    .build();

#[panic_handler]
fn panic(_info: &PanicInfo) -> ! {
    // SAFETY: Fault path; immediately drop all relays and FOB_EN before reset.
    unsafe { force_outputs_safe_low_raw() };
    cortex_m::peripheral::SCB::sys_reset();
}

#[exception]
unsafe fn HardFault(_ef: &ExceptionFrame) -> ! {
    force_outputs_safe_low_raw();
    cortex_m::peripheral::SCB::sys_reset();
}

// `nrf_softdevice::gatt_service` generates `PacificaKeyServiceEvent` whose
// variants all end in `Write` (`CommandWrite`, `StatusCccdWrite`, `ChallengeCccdWrite`).
#[allow(clippy::enum_variant_names)]
mod gatt {
    use heapless::Vec;
    use pacifica_core::protocol::{CHALLENGE_LEN, MAX_COMMAND_LEN, STATUS_LEN};

    #[nrf_softdevice::gatt_service(uuid = "7c4a0001-6b3e-4f92-9a1d-e5b8f021c300")]
    pub struct PacificaKeyService {
        #[characteristic(uuid = "7c4a0002-6b3e-4f92-9a1d-e5b8f021c300", write)]
        pub command: Vec<u8, MAX_COMMAND_LEN>,

        #[characteristic(uuid = "7c4a0003-6b3e-4f92-9a1d-e5b8f021c300", read, notify)]
        pub status: [u8; STATUS_LEN],

        #[characteristic(uuid = "7c4a0004-6b3e-4f92-9a1d-e5b8f021c300", read, notify)]
        pub challenge: [u8; CHALLENGE_LEN],
    }

    #[nrf_softdevice::gatt_server]
    pub struct Server {
        pub key: PacificaKeyService,
    }
}

use gatt::{PacificaKeyServiceEvent, Server, ServerEvent};

#[embassy_executor::task]
async fn softdevice_task(sd: &'static Softdevice) -> ! {
    sd.run().await
}

fn now_ms() -> u64 {
    Instant::now().as_millis()
}

async fn sleep_until_ms(deadline_ms: u64) {
    Timer::at(Instant::from_millis(deadline_ms)).await;
}

async fn draw_nonce(sd: &Softdevice) -> Option<[u8; NONCE_LEN]> {
    let mut buf = [0u8; NONCE_LEN];
    for attempt in 0..TRNG_MAX_ATTEMPTS {
        if random_bytes(sd, &mut buf).is_ok() {
            return Some(buf);
        }
        if attempt + 1 < TRNG_MAX_ATTEMPTS {
            Timer::after_millis(TRNG_RETRY_DELAY_MS).await;
        }
    }
    None
}

fn encoded_challenge(ctrl: &Controller) -> [u8; CHALLENGE_LEN] {
    ctrl.challenge()
        .unwrap_or(ChallengeFrame {
            nonce: [0u8; NONCE_LEN],
            min_counter: ctrl.last_counter().saturating_add(1),
        })
        .encode()
}

fn push_status(server: &Server, conn: Option<&Connection>, ctrl: &Controller, t_ms: u64) {
    let raw = ctrl.status_frame(t_ms).encode();
    if let Some(c) = conn {
        if server.key.status_notify(c, &raw).is_ok() {
            return;
        }
    }
    let _ = server.key.status_set(&raw);
}

fn push_challenge(server: &Server, conn: Option<&Connection>, ctrl: &Controller) {
    let raw = encoded_challenge(ctrl);
    if let Some(c) = conn {
        if server.key.challenge_notify(c, &raw).is_ok() {
            return;
        }
    }
    let _ = server.key.challenge_set(&raw);
}

struct AppState {
    ctrl: Controller,
    relays: RelayOutputs,
    adc: VbatAdc,
    next_vbat_ms: u64,
}

impl AppState {
    fn next_core_wakeup_ms(&self) -> u64 {
        match self.ctrl.next_deadline_ms() {
            Some(d) => d.min(self.next_vbat_ms),
            None => self.next_vbat_ms,
        }
    }

    /// Runs due controller transitions and (if due) one 5-sample SAADC burst.
    /// Returns `(status_dirty, lvd_changed)`.
    async fn service_due(&mut self) -> (bool, bool) {
        let t = now_ms();
        let mut dirty = self.ctrl.tick(t);
        self.relays.apply(self.ctrl.outputs());

        let mut lvd_changed = false;
        if t >= self.next_vbat_ms {
            let vbat_mv = self.adc.sample_mv(provisioning::D1_VF_OFFSET_MV).await;
            let t_after = now_ms();
            let out = self.ctrl.record_vbat_mv(vbat_mv, t_after);
            self.relays.apply(self.ctrl.outputs());
            self.next_vbat_ms = t_after.saturating_add(self.ctrl.lvd().sample_interval_ms());
            lvd_changed = out.lvd_changed;
            dirty = true;
        }
        (dirty, lvd_changed)
    }

    /// Sleeps (WFE) between controller deadlines and periodic SAADC reads while
    /// advertising. Returns only when LVD state flips so advertising restarts
    /// with the updated interval (`1000 ms` <-> `4000 ms`).
    async fn run_idle_until_lvd_change(&mut self, server: &Server) {
        loop {
            sleep_until_ms(self.next_core_wakeup_ms()).await;
            let (dirty, lvd_changed) = self.service_due().await;
            if dirty {
                push_status(server, None, &self.ctrl, now_ms());
            }
            if lvd_changed {
                return;
            }
        }
    }

    async fn run_connected(
        &mut self,
        sd: &Softdevice,
        server: &Server,
        conn: &Connection,
        cmd_ch: &Channel<NoopRawMutex, Vec<u8, MAX_COMMAND_LEN>, 4>,
        cccd_sig: &Signal<NoopRawMutex, ()>,
    ) {
        // Keep one pre-drawn nonce ready so `handle_command` stays synchronous
        // and never burns TRNG entropy on rejected/unauthenticated frames.
        let mut spare_nonce = draw_nonce(sd).await;
        let mut next_refresh_ms = now_ms().saturating_add(CONNECTED_STATUS_REFRESH_MS);

        loop {
            let wake_ms = self.next_core_wakeup_ms().min(next_refresh_ms);
            match select3(cmd_ch.receive(), cccd_sig.wait(), sleep_until_ms(wake_ms)).await {
                Either3::First(frame) => {
                    if spare_nonce.is_none() {
                        spare_nonce = draw_nonce(sd).await;
                    }
                    let t = now_ms();
                    self.ctrl.set_rssi(conn.rssi());
                    let outcome = self.ctrl.handle_command(&frame, t, || spare_nonce.take());
                    self.relays.apply(self.ctrl.outputs());

                    if outcome.challenge_rotated || self.ctrl.challenge().is_none() {
                        push_challenge(server, Some(conn), &self.ctrl);
                    }
                    push_status(server, Some(conn), &self.ctrl, t);

                    if spare_nonce.is_none() {
                        spare_nonce = draw_nonce(sd).await;
                    }
                }
                Either3::Second(()) => {
                    let t = now_ms();
                    self.ctrl.set_rssi(conn.rssi());
                    push_challenge(server, Some(conn), &self.ctrl);
                    push_status(server, Some(conn), &self.ctrl, t);
                }
                Either3::Third(()) => {
                    let (mut dirty, _) = self.service_due().await;
                    let t = now_ms();
                    if t >= next_refresh_ms {
                        next_refresh_ms = t.saturating_add(CONNECTED_STATUS_REFRESH_MS);
                        dirty = true;
                    }
                    if dirty {
                        self.ctrl.set_rssi(conn.rssi());
                        push_status(server, Some(conn), &self.ctrl, t);
                    }
                }
            }
        }
    }
}

#[embassy_executor::main]
async fn main(spawner: Spawner) {
    // SAFETY: Runs before `embassy_nrf::init`; reinforces `__pre_init` and
    // disconnects onboard RGB LEDs, READ_BAT, HICHG, and spare D8..D10 pins.
    unsafe { force_outputs_safe_low_raw() };

    // SoftDevice S140 reserves interrupt priorities P0, P1, and P4.
    let mut nrf_cfg = embassy_nrf::config::Config::default();
    nrf_cfg.gpiote_interrupt_priority = interrupt::Priority::P2;
    nrf_cfg.time_interrupt_priority = interrupt::Priority::P2;
    nrf_cfg.lfclk_source = LfclkSource::ExternalXtal;
    let p = embassy_nrf::init(nrf_cfg);

    // Initialize FOB_EN (LOW) and K1..K6 (LOW, H0H1) immediately.
    let relays = RelayOutputs::new(RelayPins {
        fob_en: p.P0_03,
        unlock: p.P0_28,
        lock: p.P0_29,
        liftgate: p.P0_04,
        remote_start: p.P0_05,
        left_slide: p.P1_11,
        right_slide: p.P1_12,
    });

    // Put onboard 2 MB QSPI flash into Deep Power-Down (0xB9); keep CSN HIGH.
    let _qspi_csn = qspi_flash_deep_power_down(QspiFlashPins {
        sck: p.P0_21,
        csn: p.P0_25,
        io0: p.P0_20,
        io1: p.P0_24,
        io2: p.P0_22,
        io3: p.P0_23,
    });

    let adc = VbatAdc::new(p.SAADC, p.P0_02);

    let sd_cfg = nrf_softdevice::Config {
        clock: Some(raw::nrf_clock_lf_cfg_t {
            source: raw::NRF_CLOCK_LF_SRC_XTAL as u8,
            rc_ctiv: 0,
            rc_temp_ctiv: 0,
            accuracy: raw::NRF_CLOCK_LF_ACCURACY_50_PPM as u8,
        }),
        conn_gap: Some(raw::ble_gap_conn_cfg_t {
            conn_count: 1,
            event_length: 24,
        }),
        conn_gatt: Some(raw::ble_gatt_conn_cfg_t { att_mtu: 256 }),
        conn_gatts: Some(raw::ble_gatts_conn_cfg_t {
            hvn_tx_queue_size: 6,
        }),
        common_vs_uuid: Some(raw::ble_common_cfg_vs_uuid_t { vs_uuid_count: 4 }),
        gatts_attr_tab_size: Some(raw::ble_gatts_cfg_attr_tab_size_t {
            attr_tab_size: raw::BLE_GATTS_ATTR_TAB_SIZE_DEFAULT,
        }),
        gap_role_count: Some(raw::ble_gap_cfg_role_count_t {
            adv_set_count: raw::BLE_GAP_ADV_SET_COUNT_DEFAULT as u8,
            periph_role_count: 1,
            central_role_count: 0,
            central_sec_count: 0,
            _bitfield_1: raw::ble_gap_cfg_role_count_t::new_bitfield_1(0),
        }),
        gap_device_name: Some(raw::ble_gap_cfg_device_name_t {
            p_value: DEVICE_NAME.as_ptr() as _,
            current_len: DEVICE_NAME.len() as u16,
            max_len: DEVICE_NAME.len() as u16,
            write_perm: unsafe { mem::zeroed() },
            _bitfield_1: raw::ble_gap_cfg_device_name_t::new_bitfield_1(
                raw::BLE_GATTS_VLOC_STACK as u8,
            ),
        }),
        ..Default::default()
    };

    let sd = Softdevice::enable(&sd_cfg);

    // Enable nRF52840 internal REG1 DC/DC buck converter through SoftDevice
    // (XIAO is powered on 3V3/VDD via U5 LM66100).
    let dcdc_rc = unsafe {
        raw::sd_power_dcdc_mode_set(raw::NRF_POWER_DCDC_MODES_NRF_POWER_DCDC_ENABLE as u8)
    };
    assert_eq!(dcdc_rc, raw::NRF_SUCCESS);

    let server = Server::new(sd).expect("register GATT server");
    spawner
        .spawn(softdevice_task(sd))
        .expect("spawn softdevice_task");

    let mut app = AppState {
        ctrl: Controller::new(provisioning::PROVISIONED_PSK),
        relays,
        adc,
        next_vbat_ms: now_ms().saturating_add(VBAT_BOOT_SETTLE_MS),
    };
    app.relays.apply(app.ctrl.outputs());
    push_status(&server, None, &app.ctrl, now_ms());
    push_challenge(&server, None, &app.ctrl);

    loop {
        let adv_cfg = peripheral::Config {
            interval: app.ctrl.adv_interval_units(),
            ..Default::default()
        };
        let adv = peripheral::ConnectableAdvertisement::ScannableUndirected {
            adv_data: &ADV_DATA,
            scan_data: &SCAN_DATA,
        };

        let conn = match select(
            peripheral::advertise_connectable(sd, adv, &adv_cfg),
            app.run_idle_until_lvd_change(&server),
        )
        .await
        {
            Either::First(Ok(conn)) => conn,
            Either::First(Err(_)) => {
                let retry_at = now_ms().saturating_add(1_000);
                while now_ms() < retry_at {
                    sleep_until_ms(app.next_core_wakeup_ms().min(retry_at)).await;
                    let (dirty, _) = app.service_due().await;
                    if dirty {
                        push_status(&server, None, &app.ctrl, now_ms());
                    }
                }
                continue;
            }
            Either::Second(()) => continue, // LVD state changed; restart adv interval
        };

        conn.start_rssi();
        let fresh_nonce = draw_nonce(sd).await;
        app.ctrl.on_connect(fresh_nonce);
        push_challenge(&server, None, &app.ctrl);
        push_status(&server, None, &app.ctrl, now_ms());

        let cmd_ch: Channel<NoopRawMutex, Vec<u8, MAX_COMMAND_LEN>, 4> = Channel::new();
        let cccd_sig: Signal<NoopRawMutex, ()> = Signal::new();

        let gatt_fut = gatt_server::run(&conn, &server, |event| match event {
            ServerEvent::Key(PacificaKeyServiceEvent::CommandWrite(frame)) => {
                let _ = cmd_ch.try_send(frame);
            }
            ServerEvent::Key(
                PacificaKeyServiceEvent::StatusCccdWrite {
                    notifications: true,
                }
                | PacificaKeyServiceEvent::ChallengeCccdWrite {
                    notifications: true,
                },
            ) => {
                cccd_sig.signal(());
            }
            _ => {}
        });

        let app_fut = app.run_connected(sd, &server, &conn, &cmd_ch, &cccd_sig);
        let _ = select(gatt_fut, app_fut).await;

        app.ctrl.on_disconnect();
        app.relays.apply(app.ctrl.outputs());
        push_challenge(&server, None, &app.ctrl);
        push_status(&server, None, &app.ctrl, now_ms());
    }
}
