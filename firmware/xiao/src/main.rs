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

use core::array;
use core::cell::{Cell, RefCell};
use core::mem;
use core::panic::PanicInfo;
use core::ptr;

use cortex_m_rt::{exception, ExceptionFrame};
use embassy_executor::Spawner;
use embassy_futures::join::{join3, join_array};
use embassy_futures::select::{select, Either};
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
use nrf_softdevice::ble::{
    gatt_server, peripheral, Connection, DeferredReadReply, GattError, GattStatus,
};
use nrf_softdevice::{random_bytes, raw, RawError, Softdevice};
use pacifica_core::adc::VBAT_BOOT_SETTLE_MS;
use pacifica_core::controller::{Controller, SessionSlot, MAX_SESSIONS};
use pacifica_core::protocol::{
    ChallengeFrame, CHALLENGE_LEN, DEVICE_NAME, MAX_COMMAND_LEN, NONCE_LEN, SERVICE_UUID_LE,
};

use crate::board::{
    force_outputs_safe_low_raw, qspi_flash_deep_power_down, QspiFlashPins, RelayOutputs, RelayPins,
    VbatAdc,
};

const _: () = assert!(MAX_SESSIONS <= raw::BLE_GAP_ROLE_COUNT_COMBINED_MAX as usize);

/// Status refresh interval while at least one connected central is subscribed
/// to `Status` notifications (updates RSSI, `fob_rem_s`, and `uptime_s`).
/// Disabled when no central is subscribed for ultra-low power.
const CONNECTED_STATUS_REFRESH_MS: u64 = 2_000;

/// Per-connection queued `Command` depth (isolated so one noisy peer cannot
/// starve another connection's commands).
const CMD_QUEUE_DEPTH: usize = 4;

/// Maximum async retries when waiting for SoftDevice TRNG entropy pool refill.
const TRNG_MAX_ATTEMPTS: usize = 10;
const TRNG_RETRY_DELAY_MS: u64 = 2;

/// Retries if `sd_ble_gatts_rw_authorize_reply` returns `NRF_ERROR_BUSY`.
const READ_REPLY_MAX_RETRIES: usize = 5;
const READ_REPLY_RETRY_MS: u64 = 2;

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

/// GATT server built with `ServiceBuilder` so `Challenge` and `Status` enable
/// SoftDevice read authorization (`rd_auth = 1` / `deferred_read`).
///
/// SoftDevice stores only one shared backing value per characteristic handle
/// (which `sd_ble_gatts_hvx` also updates as a side effect). With
/// `deferred_read`, SoftDevice never serves a read from that shared buffer:
/// every ATT read triggers `on_deferred_read` and replies with the requesting
/// connection's own nonce/`min_counter` or `last_status`/`last_rssi`.
mod gatt {
    use heapless::Vec;
    use nrf_softdevice::ble::gatt_server::builder::ServiceBuilder;
    use nrf_softdevice::ble::gatt_server::characteristic::{Attribute, Metadata, Properties};
    use nrf_softdevice::ble::gatt_server::{self, NotifyValueError, RegisterError, WriteOp};
    use nrf_softdevice::ble::{Connection, DeferredReadReply, GattError, SecurityMode, Uuid};
    use nrf_softdevice::Softdevice;
    use pacifica_core::protocol::{
        CHALLENGE_LEN, CHALLENGE_UUID_LE, COMMAND_UUID_LE, MAX_COMMAND_LEN, SERVICE_UUID_LE,
        STATUS_LEN, STATUS_UUID_LE,
    };

    #[derive(Clone, Copy, PartialEq, Eq)]
    pub enum ReadTarget {
        Status,
        Challenge,
    }

    pub enum ServerEvent {
        CommandWrite(Vec<u8, MAX_COMMAND_LEN>),
        StatusCccd {
            notifications: bool,
        },
        ChallengeCccd {
            notifications: bool,
        },
        DeferredRead {
            target: ReadTarget,
            offset: usize,
            reply: DeferredReadReply,
        },
    }

    pub struct Server {
        command_value_handle: u16,
        status_value_handle: u16,
        status_cccd_handle: u16,
        challenge_value_handle: u16,
        challenge_cccd_handle: u16,
    }

    impl Server {
        pub fn new(sd: &mut Softdevice) -> Result<Self, RegisterError> {
            let mut sb = ServiceBuilder::new(sd, Uuid::new_128(&SERVICE_UUID_LE))?;

            // Slice a real 1-byte stack array so `p_value` is a valid RAM
            // address even with `init_len = 0`.
            let empty = [0u8; 1];
            let command_attr = Attribute::new(&empty[..0])
                .variable_len(MAX_COMMAND_LEN as u16)
                .read_security(SecurityMode::NoAccess)
                .write_security(SecurityMode::Open);
            let command = sb
                .add_characteristic(
                    Uuid::new_128(&COMMAND_UUID_LE),
                    command_attr,
                    Metadata::new(Properties::new().write()),
                )?
                .build();

            let status_attr = Attribute::new([0u8; STATUS_LEN])
                .read_security(SecurityMode::Open)
                .write_security(SecurityMode::NoAccess)
                .deferred_read();
            let status = sb
                .add_characteristic(
                    Uuid::new_128(&STATUS_UUID_LE),
                    status_attr,
                    Metadata::new(Properties::new().read().notify()),
                )?
                .build();

            let challenge_attr = Attribute::new([0u8; CHALLENGE_LEN])
                .read_security(SecurityMode::Open)
                .write_security(SecurityMode::NoAccess)
                .deferred_read();
            let challenge = sb
                .add_characteristic(
                    Uuid::new_128(&CHALLENGE_UUID_LE),
                    challenge_attr,
                    Metadata::new(Properties::new().read().notify()),
                )?
                .build();

            let _ = sb.build();

            Ok(Self {
                command_value_handle: command.value_handle,
                status_value_handle: status.value_handle,
                status_cccd_handle: status.cccd_handle,
                challenge_value_handle: challenge.value_handle,
                challenge_cccd_handle: challenge.cccd_handle,
            })
        }

        pub fn status_notify(
            &self,
            conn: &Connection,
            val: &[u8; STATUS_LEN],
        ) -> Result<(), NotifyValueError> {
            gatt_server::notify_value(conn, self.status_value_handle, val)
        }

        pub fn challenge_notify(
            &self,
            conn: &Connection,
            val: &[u8; CHALLENGE_LEN],
        ) -> Result<(), NotifyValueError> {
            gatt_server::notify_value(conn, self.challenge_value_handle, val)
        }
    }

    impl gatt_server::Server for Server {
        type Event = ServerEvent;

        fn on_write(
            &self,
            _conn: &Connection,
            handle: u16,
            op: WriteOp,
            offset: usize,
            data: &[u8],
        ) -> Option<Self::Event> {
            if handle == self.command_value_handle {
                if op == WriteOp::Request && offset == 0 {
                    return Vec::from_slice(data).ok().map(ServerEvent::CommandWrite);
                }
                return None;
            }
            if handle == self.status_cccd_handle && !data.is_empty() {
                return Some(ServerEvent::StatusCccd {
                    notifications: (data[0] & 0x01) != 0,
                });
            }
            if handle == self.challenge_cccd_handle && !data.is_empty() {
                return Some(ServerEvent::ChallengeCccd {
                    notifications: (data[0] & 0x01) != 0,
                });
            }
            None
        }

        fn on_deferred_read(
            &self,
            handle: u16,
            offset: usize,
            reply: DeferredReadReply,
        ) -> Option<Self::Event> {
            let target = if handle == self.challenge_value_handle {
                ReadTarget::Challenge
            } else if handle == self.status_value_handle {
                ReadTarget::Status
            } else {
                let _ = reply.reply(Err(GattError::ATTERR_ATTRIBUTE_NOT_FOUND));
                return None;
            };
            Some(ServerEvent::DeferredRead {
                target,
                offset,
                reply,
            })
        }
    }
}

use gatt::{ReadTarget, Server, ServerEvent};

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

fn encoded_challenge(ctrl: &Controller, slot: SessionSlot) -> [u8; CHALLENGE_LEN] {
    ctrl.challenge(slot)
        .unwrap_or(ChallengeFrame {
            nonce: [0u8; NONCE_LEN],
            min_counter: ctrl.last_counter(slot).saturating_add(1),
        })
        .encode()
}

async fn reply_deferred_read(reply: DeferredReadReply, offset: usize, frame: &[u8]) {
    // Both `Challenge` (12 B) and `Status` (16 B) fit in a single default-MTU
    // ATT Read Response (<= 22 B), so non-zero Read Blob offsets are rejected.
    let res = if offset == 0 {
        Ok(frame)
    } else if offset > frame.len() {
        Err(GattError::ATTERR_INVALID_OFFSET)
    } else {
        Err(GattError::ATTERR_ATTRIBUTE_NOT_LONG)
    };

    let conn = reply.conn().clone();
    if reply.reply(res.map(Some)) != Err(RawError::Busy) {
        return;
    }

    let (gatt_status, update, p_data, len) = match res {
        Ok(data) => (GattStatus::SUCCESS, 1u8, data.as_ptr(), data.len() as u16),
        Err(err) => (err.to_status(), 0u8, ptr::null(), 0u16),
    };
    let reply_params = raw::ble_gatts_rw_authorize_reply_params_t {
        type_: raw::BLE_GATTS_AUTHORIZE_TYPE_READ as u8,
        params: raw::ble_gatts_rw_authorize_reply_params_t__bindgen_ty_1 {
            read: raw::ble_gatts_authorize_params_t {
                gatt_status: gatt_status.into(),
                _bitfield_1: raw::ble_gatts_authorize_params_t::new_bitfield_1(update),
                offset: 0,
                len,
                p_data,
            },
        },
    };

    for _ in 0..READ_REPLY_MAX_RETRIES {
        Timer::after_millis(READ_REPLY_RETRY_MS).await;
        let Some(handle) = conn.handle() else {
            return;
        };
        // SAFETY: `DeferredReadReply::reply` consumed its drop guard after
        // `NRF_ERROR_BUSY`, leaving the read authorization request pending for
        // `handle`. `frame` stays valid for this synchronous SVC, which copies
        // `p_data[..len]` into the SoftDevice before returning.
        let rc = unsafe { raw::sd_ble_gatts_rw_authorize_reply(handle, &reply_params) };
        if RawError::convert(rc) != Err(RawError::Busy) {
            return;
        }
    }
}

struct PendingRead {
    target: ReadTarget,
    offset: usize,
    reply: DeferredReadReply,
}

/// Thread-mode-only mailbox for one BLE connection slot (`0..MAX_SESSIONS`).
///
/// Only `adv_loop` allocates a slot (`assign`), and only `AppState::run`
/// releases it (`release`) after `slot_loop` signals `pending_disconnect`, so
/// a queued command or deferred read can never leak across slot reuse.
struct SlotMailbox {
    start: Signal<NoopRawMutex, Connection>,
    conn: RefCell<Option<Connection>>,
    pending_connect: Cell<bool>,
    pending_disconnect: Cell<bool>,
    cmds: Channel<NoopRawMutex, Vec<u8, MAX_COMMAND_LEN>, CMD_QUEUE_DEPTH>,
    status_subscribed: Cell<bool>,
    challenge_subscribed: Cell<bool>,
    push_status_on_cccd: Cell<bool>,
    push_challenge_on_cccd: Cell<bool>,
    // BLE ATT permits at most one outstanding read request per connection.
    pending_read: Cell<Option<PendingRead>>,
}

impl SlotMailbox {
    const fn new() -> Self {
        Self {
            start: Signal::new(),
            conn: RefCell::new(None),
            pending_connect: Cell::new(false),
            pending_disconnect: Cell::new(false),
            cmds: Channel::new(),
            status_subscribed: Cell::new(false),
            challenge_subscribed: Cell::new(false),
            push_status_on_cccd: Cell::new(false),
            push_challenge_on_cccd: Cell::new(false),
            pending_read: Cell::new(None),
        }
    }

    fn is_free(&self) -> bool {
        self.conn.borrow().is_none()
    }

    fn is_ready(&self) -> bool {
        !self.is_free() && !self.pending_connect.get() && !self.pending_disconnect.get()
    }

    fn clone_conn(&self) -> Option<Connection> {
        self.conn.borrow().clone()
    }

    fn rssi(&self) -> Option<i8> {
        self.conn.borrow().as_ref().and_then(Connection::rssi)
    }

    fn clear_queues_and_flags(&self) {
        self.pending_connect.set(false);
        self.pending_disconnect.set(false);
        self.status_subscribed.set(false);
        self.challenge_subscribed.set(false);
        self.push_status_on_cccd.set(false);
        self.push_challenge_on_cccd.set(false);
        while self.cmds.try_receive().is_ok() {}
        drop(self.pending_read.take());
    }

    fn assign(&self, conn: Connection) {
        self.clear_queues_and_flags();
        *self.conn.borrow_mut() = Some(conn.clone());
        self.pending_connect.set(true);
        self.start.signal(conn);
    }

    fn release(&self) {
        self.clear_queues_and_flags();
        let old = self.conn.borrow_mut().take();
        drop(old);
    }

    fn has_pending_read(&self) -> bool {
        let req = self.pending_read.take();
        let present = req.is_some();
        self.pending_read.set(req);
        present
    }

    fn has_pending_work(&self) -> bool {
        self.pending_disconnect.get()
            || self.pending_connect.get()
            || !self.cmds.is_empty()
            || self.push_status_on_cccd.get()
            || self.push_challenge_on_cccd.get()
            || self.has_pending_read()
    }
}

struct BleHub {
    slots: [SlotMailbox; MAX_SESSIONS],
    adv_interval_units: Cell<u32>,
    app_wake: Signal<NoopRawMutex, ()>,
    adv_wake: Signal<NoopRawMutex, ()>,
}

impl BleHub {
    fn new(initial_adv_interval_units: u32) -> Self {
        Self {
            slots: array::from_fn(|_| SlotMailbox::new()),
            adv_interval_units: Cell::new(initial_adv_interval_units),
            app_wake: Signal::new(),
            adv_wake: Signal::new(),
        }
    }

    fn slot(&self, slot: SessionSlot) -> &SlotMailbox {
        &self.slots[slot.index()]
    }

    fn find_free_slot(&self) -> Option<SessionSlot> {
        SessionSlot::ALL
            .into_iter()
            .find(|&slot| self.slot(slot).is_free())
    }

    fn any_status_subscribed(&self) -> bool {
        self.slots
            .iter()
            .any(|mb| mb.is_ready() && mb.status_subscribed.get())
    }

    fn has_pending_work(&self) -> bool {
        self.slots.iter().any(SlotMailbox::has_pending_work)
    }
}

fn notify_status(
    server: &Server,
    mb: &SlotMailbox,
    ctrl: &mut Controller,
    slot: SessionSlot,
    t_ms: u64,
) {
    mb.push_status_on_cccd.set(false);
    if !mb.is_ready() || !mb.status_subscribed.get() {
        return;
    }
    let Some(conn) = mb.clone_conn() else {
        return;
    };
    ctrl.set_rssi(slot, conn.rssi());
    let frame = ctrl.status_frame_for(slot, t_ms).encode();
    let _ = server.status_notify(&conn, &frame);
}

fn notify_challenge(server: &Server, mb: &SlotMailbox, ctrl: &Controller, slot: SessionSlot) {
    mb.push_challenge_on_cccd.set(false);
    if !mb.is_ready() || !mb.challenge_subscribed.get() {
        return;
    }
    let Some(conn) = mb.clone_conn() else {
        return;
    };
    let frame = encoded_challenge(ctrl, slot);
    let _ = server.challenge_notify(&conn, &frame);
}

/// Keeps connectable `ADV_IND` active whenever fewer than `MAX_SESSIONS`
/// centrals are connected, pausing at 4/4 and resuming as soon as a slot frees.
async fn adv_loop(sd: &Softdevice, hub: &BleHub) -> ! {
    loop {
        let Some(slot) = hub.find_free_slot() else {
            hub.adv_wake.wait().await;
            continue;
        };

        let interval = hub.adv_interval_units.get();
        let adv_cfg = peripheral::Config {
            interval,
            ..Default::default()
        };
        let adv = peripheral::ConnectableAdvertisement::ScannableUndirected {
            adv_data: &ADV_DATA,
            scan_data: &SCAN_DATA,
        };
        // Ignore slot-free wakes while already advertising at the same interval
        // so we do not needlessly interrupt an active `ADV_IND` set.
        let wait_interval_change = async {
            loop {
                hub.adv_wake.wait().await;
                if hub.adv_interval_units.get() != interval {
                    return;
                }
            }
        };

        match select(
            peripheral::advertise_connectable(sd, adv, &adv_cfg),
            wait_interval_change,
        )
        .await
        {
            Either::First(Ok(conn)) => {
                conn.start_rssi();
                hub.slot(slot).assign(conn);
                hub.app_wake.signal(());
            }
            Either::First(Err(_)) => {
                let _ = select(Timer::after_millis(1_000), hub.adv_wake.wait()).await;
            }
            Either::Second(()) => {
                // LVD state flipped; dropping `advertise_connectable` stops
                // advertising so the next iteration restarts at the new interval.
            }
        }
    }
}

/// Runs the GATT event pump for a single connection slot.
async fn slot_loop(server: &Server, mb: &SlotMailbox, app_wake: &Signal<NoopRawMutex, ()>) -> ! {
    loop {
        let conn = mb.start.wait().await;
        let _ = gatt_server::run(&conn, server, |event| {
            match event {
                ServerEvent::CommandWrite(frame) => {
                    let _ = mb.cmds.try_send(frame);
                }
                ServerEvent::StatusCccd { notifications } => {
                    mb.status_subscribed.set(notifications);
                    if notifications {
                        mb.push_status_on_cccd.set(true);
                    }
                }
                ServerEvent::ChallengeCccd { notifications } => {
                    mb.challenge_subscribed.set(notifications);
                    if notifications {
                        mb.push_challenge_on_cccd.set(true);
                    }
                }
                ServerEvent::DeferredRead {
                    target,
                    offset,
                    reply,
                } => {
                    mb.pending_read.set(Some(PendingRead {
                        target,
                        offset,
                        reply,
                    }));
                }
            }
            app_wake.signal(());
        })
        .await;
        drop(conn);
        mb.pending_disconnect.set(true);
        app_wake.signal(());
    }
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

    /// Single serialized owner of `Controller`, `RelayOutputs`, and `VbatAdc`.
    async fn run(&mut self, sd: &Softdevice, server: &Server, hub: &BleHub) -> ! {
        // Keep one pre-drawn nonce ready so connects and `handle_command` stay
        // synchronous and never burn TRNG entropy on rejected frames.
        let mut spare_nonce = draw_nonce(sd).await;
        let mut next_refresh_ms: Option<u64> = None;

        loop {
            // 1. Release disconnected slots before reusing them.
            for slot in SessionSlot::ALL {
                let mb = hub.slot(slot);
                if mb.pending_disconnect.get() {
                    mb.release();
                    self.ctrl.on_disconnect(slot);
                    self.relays.apply(self.ctrl.outputs());
                    hub.adv_wake.signal(());
                }
            }

            // 2. Open newly connected slots with a fresh per-connection nonce.
            for slot in SessionSlot::ALL {
                let mb = hub.slot(slot);
                if !mb.pending_connect.get() || mb.pending_disconnect.get() {
                    continue;
                }
                if spare_nonce.is_none() {
                    spare_nonce = draw_nonce(sd).await;
                }
                if mb.pending_disconnect.get() {
                    continue;
                }
                self.ctrl.on_connect(slot, spare_nonce.take());
                mb.pending_connect.set(false);
            }

            // 3. Drain at most one command per slot (round-robin) so a noisy
            //    peer cannot starve relay deadlines, reads, or another slot's
            //    `FOB_POWER(0)` emergency kill.
            let mut status_dirty = [false; MAX_SESSIONS];
            let mut broadcast_happened = false;
            for slot in SessionSlot::ALL {
                let mb = hub.slot(slot);
                if !mb.is_ready() {
                    continue;
                }
                let Ok(frame) = mb.cmds.try_receive() else {
                    continue;
                };
                if spare_nonce.is_none() {
                    spare_nonce = draw_nonce(sd).await;
                }
                if !mb.is_ready() {
                    continue;
                }

                let t = now_ms();
                self.ctrl.set_rssi(slot, mb.rssi());
                let outcome = self
                    .ctrl
                    .handle_command(slot, &frame, t, || spare_nonce.take());
                self.relays.apply(self.ctrl.outputs());

                if outcome.challenge_rotated || self.ctrl.challenge(slot).is_none() {
                    notify_challenge(server, mb, &self.ctrl, slot);
                }
                notify_status(server, mb, &mut self.ctrl, slot, t);
                status_dirty[slot.index()] = false;

                if outcome.shared_status_changed {
                    broadcast_happened = true;
                    for other in SessionSlot::ALL {
                        if other != slot {
                            status_dirty[other.index()] = true;
                        }
                    }
                }
            }

            if broadcast_happened {
                let t = now_ms();
                for slot in SessionSlot::ALL {
                    let mb = hub.slot(slot);
                    // Defer slots that still have a queued command so a peer
                    // fan-out cannot race ahead of their own command result.
                    if status_dirty[slot.index()] && mb.cmds.is_empty() {
                        notify_status(server, mb, &mut self.ctrl, slot, t);
                    }
                }
                if hub.any_status_subscribed() {
                    next_refresh_ms = Some(t.saturating_add(CONNECTED_STATUS_REFRESH_MS));
                }
            }

            // 4. Push initial snapshots for newly enabled CCCD subscriptions.
            for slot in SessionSlot::ALL {
                let mb = hub.slot(slot);
                if !mb.is_ready() {
                    continue;
                }
                if mb.push_challenge_on_cccd.get() {
                    notify_challenge(server, mb, &self.ctrl, slot);
                }
                if mb.push_status_on_cccd.get() {
                    notify_status(server, mb, &mut self.ctrl, slot, now_ms());
                }
            }

            // 5. Answer per-connection deferred GATT reads once that slot's
            //    queued commands have been processed.
            for slot in SessionSlot::ALL {
                let mb = hub.slot(slot);
                if !mb.is_ready() || !mb.cmds.is_empty() {
                    continue;
                }
                let Some(req) = mb.pending_read.take() else {
                    continue;
                };
                match req.target {
                    ReadTarget::Challenge => {
                        let frame = encoded_challenge(&self.ctrl, slot);
                        reply_deferred_read(req.reply, req.offset, &frame).await;
                    }
                    ReadTarget::Status => {
                        self.ctrl.set_rssi(slot, mb.rssi());
                        let frame = self.ctrl.status_frame_for(slot, now_ms()).encode();
                        reply_deferred_read(req.reply, req.offset, &frame).await;
                    }
                }
            }

            // 6. Service relay/drive timers, periodic SAADC, and status refresh.
            let (mut dirty, lvd_changed) = self.service_due().await;
            if lvd_changed {
                hub.adv_interval_units.set(self.ctrl.adv_interval_units());
                hub.adv_wake.signal(());
            }

            let t = now_ms();
            if hub.any_status_subscribed() {
                match next_refresh_ms {
                    None => next_refresh_ms = Some(t.saturating_add(CONNECTED_STATUS_REFRESH_MS)),
                    Some(refresh_at) if t >= refresh_at => dirty = true,
                    Some(_) => {}
                }
                if dirty {
                    for slot in SessionSlot::ALL {
                        let mb = hub.slot(slot);
                        if mb.cmds.is_empty() {
                            notify_status(server, mb, &mut self.ctrl, slot, t);
                        }
                    }
                    next_refresh_ms = Some(t.saturating_add(CONNECTED_STATUS_REFRESH_MS));
                }
            } else {
                next_refresh_ms = None;
            }

            // 7. Refill the single spare nonce after a connect or valid command.
            if spare_nonce.is_none() {
                spare_nonce = draw_nonce(sd).await;
            }

            // 8. Sleep (WFE) until a BLE mailbox event or the next deadline.
            hub.app_wake.reset();
            if hub.has_pending_work() {
                continue;
            }
            let wake_ms = match next_refresh_ms {
                Some(r) => self.next_core_wakeup_ms().min(r),
                None => self.next_core_wakeup_ms(),
            };
            let _ = select(hub.app_wake.wait(), sleep_until_ms(wake_ms)).await;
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
            conn_count: MAX_SESSIONS as u8,
            // 6 * 1.25 ms = 7.5 ms per link: fits a full 251 B DLE exchange at
            // 1 Mbps (~4.4 ms), meets BLE_GAP_EVENT_LENGTH_CODED_PHY_MIN (6),
            // and lets all 4 links share a 30 ms iOS connection interval
            // (4 * 7.5 ms = 30 ms) without inflating SoftDevice RAM.
            event_length: 6,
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
            periph_role_count: MAX_SESSIONS as u8,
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

    let hub = BleHub::new(app.ctrl.adv_interval_units());
    let slot_loops = SessionSlot::ALL.map(|slot| slot_loop(&server, hub.slot(slot), &hub.app_wake));

    // Poll `adv_loop` -> `slot_loops` -> `app.run` so a newly accepted
    // connection registers its `gatt_server::run` portal before yielding back
    // to `softdevice_task`.
    let _ = join3(
        adv_loop(sd, &hub),
        join_array(slot_loops),
        app.run(sd, &server, &hub),
    )
    .await;
}
