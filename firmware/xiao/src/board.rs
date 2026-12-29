//! Seeed XIAO `nRF52840` (`102010448`) board support for Pacifica OBD-II
//! carrier PCB v2.0b (`pcb/kicad/pacifica_obd_carrier.kicad_sch`).
//!
//! Verified pinout (`U4` castellated pads 1..14):
//! - Pad 1  `D0` (`P0.02` / `AIN0`) -> `VBAT_SENSE` (`R1=2.2 MΩ`, `R2=180 kΩ`, `C3=100 nF`, `D3=LBAV199LT1G`)
//! - Pad 2  `D1` (`P0.03`)          -> `FOB_EN`     (`U3 TPS22919` pin 3 `ON`, `R3=100 kΩ` PD; active-HIGH)
//! - Pad 3  `D2` (`P0.28`)          -> `BTN_UNLOCK` (`R4=220 Ω` -> `K1` -> `J2` 3-4 -> fob `SW2`, `H0H1`)
//! - Pad 4  `D3` (`P0.29`)          -> `BTN_LOCK`   (`R5=220 Ω` -> `K2` -> `J2` 5-6 -> fob `SW1`, `H0H1`)
//! - Pad 5  `D4` (`P0.04`)          -> `BTN_LIFT`   (`R6=220 Ω` -> `K3` -> `J3` 1-2 -> fob `SW4`, `H0H1`)
//! - Pad 6  `D5` (`P0.05`)          -> `BTN_START`  (`R7=220 Ω` -> `K4` -> `J3` 3-4 -> fob `SW3`, `H0H1`)
//! - Pad 7  `D6` (`P1.11`)          -> `BTN_SLIDE_L`(`R8=220 Ω` -> `K5` -> `J3` 5-6 -> fob `SW6`, `H0H1`)
//! - Pad 8  `D7` (`P1.12`)          -> `BTN_SLIDE_R`(`R9=220 Ω` -> `K6` -> `J3` 7-8 -> fob `SW5`, `H0H1`)
//! - Pads 9..11 `D8..D10` (`P1.13..P1.15`) -> NC (disconnected)
//! - Pad 12 `3V3` -> `+3V3_XIAO` (`U5 LM66100` `VOUT`)
//! - Pad 13 `GND` -> `GND`
//! - Pad 14 `5V`  -> `USB_VBUS` (`U5 ~CE`, `R15=100 kΩ` PD)

use core::arch::global_asm;
use core::ptr::write_volatile;

use embassy_nrf::gpio::{Level, Output, OutputDrive};
use embassy_nrf::interrupt::InterruptExt;
use embassy_nrf::peripherals::{
    P0_02, P0_03, P0_04, P0_05, P0_20, P0_21, P0_22, P0_23, P0_24, P0_25, P0_28, P0_29, P1_11,
    P1_12, SAADC,
};
use embassy_nrf::saadc::{
    ChannelConfig, Config as SaadcConfig, Gain, Oversample, Reference, Resistor, Resolution, Saadc,
    Time,
};
use embassy_nrf::{bind_interrupts, interrupt, saadc};
use embassy_time::Timer;
use pacifica_core::adc::{samples_to_vbat_mv, VBAT_MEDIAN_SAMPLES};
use pacifica_core::controller::{Button, Outputs};

bind_interrupts!(struct SaadcIrqs {
    SAADC => saadc::InterruptHandler;
});

// nRF52840 GPIO register map (Product Specification §6.8.2).
// Used only in `pre_init`, `panic_handler`, and `HardFault` where HAL/statics
// cannot be safely assumed initialized.
const P0_BASE: usize = 0x5000_0000;
const P1_BASE: usize = 0x5000_0300;
const GPIO_OUTCLR_OFF: usize = 0x50C;
const GPIO_PIN_CNF_OFF: usize = 0x700;

// DIR=Input(0), INPUT=Disconnect(1), PULL=Disabled(0), DRIVE=S0S1(0), SENSE=Disabled(0)
const PIN_CNF_DISCONNECTED: u32 = 0x0000_0002;
// DIR=Output(1), INPUT=Disconnect(1), PULL=Disabled(0), DRIVE=S0S1(0), SENSE=Disabled(0)
const PIN_CNF_OUT_S0S1: u32 = 0x0000_0003;
// DIR=Output(1), INPUT=Disconnect(1), PULL=Disabled(0), DRIVE=H0H1(3 << 8), SENSE=Disabled(0)
const PIN_CNF_OUT_H0H1: u32 = 0x0000_0303;

const P0_FOB_EN_PIN: usize = 3; // D1
const P0_BTN_PINS: [usize; 4] = [28, 29, 4, 5]; // D2, D3, D4, D5
const P1_BTN_PINS: [usize; 2] = [11, 12]; // D6, D7

// Onboard XIAO nRF52840 pins kept disconnected for zero quiescent drain:
// P0.13 (HICHG), P0.14 (READ_BAT), P0.26 (LED_R), P0.06 (LED_B), P0.30 (LED_G),
// and spare carrier pads D8..D10 (P1.13..P1.15).
const P0_UNUSED_PINS: [usize; 5] = [6, 13, 14, 26, 30];
const P1_UNUSED_PINS: [usize; 3] = [13, 14, 15];

// Earliest possible reset hook (runs before `.data`/`.bss` init; uses only
// caller-saved registers r0..r2 and touches zero RAM/stack, per cortex-m-rt).
// Clears D2..D7 and D1 (FOB_EN) latches first, then configures D2..D7 as H0H1
// output LOW and D1 as S0S1 output LOW (stripping any bootloader pull-up/sense).
global_asm!(
    ".section .text.__pre_init, \"ax\"",
    ".global __pre_init",
    ".type __pre_init, %function",
    ".thumb_func",
    "__pre_init:",
    "  movw r0, #0x0000",
    "  movt r0, #0x5000",    // P0_BASE = 0x5000_0000
    "  add  r1, r0, #0x300", // P1_BASE = 0x5000_0300
    "  movw r2, #0x0030",
    "  movt r2, #0x3000",      // P0.{4,5,28,29}
    "  str  r2, [r0, #0x50C]", // P0.OUTCLR
    "  movw r2, #0x1800",      // P1.{11,12}
    "  str  r2, [r1, #0x50C]", // P1.OUTCLR
    "  movs r2, #0x08",        // P0.03 (FOB_EN)
    "  str  r2, [r0, #0x50C]", // P0.OUTCLR
    "  movw r2, #0x0303",      // DIR=Out, INPUT=Disconnect, PULL=None, DRIVE=H0H1
    "  str  r2, [r0, #0x710]", // P0.04 (D4, K3)
    "  str  r2, [r0, #0x714]", // P0.05 (D5, K4)
    "  str  r2, [r0, #0x770]", // P0.28 (D2, K1)
    "  str  r2, [r0, #0x774]", // P0.29 (D3, K2)
    "  str  r2, [r1, #0x72C]", // P1.11 (D6, K5)
    "  str  r2, [r1, #0x730]", // P1.12 (D7, K6)
    "  movs r2, #0x03",        // DIR=Out, INPUT=Disconnect, PULL=None, DRIVE=S0S1
    "  str  r2, [r0, #0x70C]", // P0.03 (D1, FOB_EN)
    "  bx   lr",
    ".size __pre_init, . - __pre_init",
);

/// Forces all six PhotoMOS outputs (`D2..D7`) and `FOB_EN` (`D1`) strictly LOW
/// using raw volatile GPIO writes, and disconnects unused/LED/`READ_BAT` pins.
///
/// Clears output latches (`OUTCLR`) *before* writing `PIN_CNF` so no pin can
/// glitch HIGH, and strips any pull-up/sense left by the Adafruit bootloader
/// (`BUTTON_DFU_OTA` on `P0.03`).
///
/// # Safety
/// Writes directly to nRF52840 `P0`/`P1` MMIO registers without referencing
/// `.data`/`.bss`. Call only before `embassy_nrf::init`, or from
/// `panic_handler` / `HardFault`.
#[inline(always)]
pub unsafe fn force_outputs_safe_low_raw() {
    let p0_btn_mask: u32 = (1 << 28) | (1 << 29) | (1 << 4) | (1 << 5);
    let p1_btn_mask: u32 = (1 << 11) | (1 << 12);

    // 1. Deassert all relay latches first, then FOB_EN latch.
    write_volatile((P0_BASE + GPIO_OUTCLR_OFF) as *mut u32, p0_btn_mask);
    write_volatile((P1_BASE + GPIO_OUTCLR_OFF) as *mut u32, p1_btn_mask);
    write_volatile((P0_BASE + GPIO_OUTCLR_OFF) as *mut u32, 1 << P0_FOB_EN_PIN);

    // 2. Drive relays LOW (H0H1) and FOB_EN LOW (S0S1), no pull, no sense.
    for pin in P0_BTN_PINS {
        write_volatile(
            (P0_BASE + GPIO_PIN_CNF_OFF + 4 * pin) as *mut u32,
            PIN_CNF_OUT_H0H1,
        );
    }
    for pin in P1_BTN_PINS {
        write_volatile(
            (P1_BASE + GPIO_PIN_CNF_OFF + 4 * pin) as *mut u32,
            PIN_CNF_OUT_H0H1,
        );
    }
    write_volatile(
        (P0_BASE + GPIO_PIN_CNF_OFF + 4 * P0_FOB_EN_PIN) as *mut u32,
        PIN_CNF_OUT_S0S1,
    );

    // 3. Disconnect onboard RGB LEDs, READ_BAT, HICHG, and spare D8..D10.
    for pin in P0_UNUSED_PINS {
        write_volatile(
            (P0_BASE + GPIO_PIN_CNF_OFF + 4 * pin) as *mut u32,
            PIN_CNF_DISCONNECTED,
        );
    }
    for pin in P1_UNUSED_PINS {
        write_volatile(
            (P1_BASE + GPIO_PIN_CNF_OFF + 4 * pin) as *mut u32,
            PIN_CNF_DISCONNECTED,
        );
    }
}

/// Pins connected to the onboard 2 MB QSPI NOR flash (`P25Q16H`) on XIAO nRF52840.
pub struct QspiFlashPins {
    pub sck: P0_21,
    pub csn: P0_25,
    pub io0: P0_20,
    pub io1: P0_24,
    pub io2: P0_22,
    pub io3: P0_23,
}

/// Sends SPI Mode 0 Deep Power-Down (`0xB9`) to the onboard 2 MB QSPI flash
/// once at boot without leaving the QSPI peripheral enabled, returning `CSN`
/// held HIGH so the flash stays in deep power-down (`~1 µA` instead of `~15 µA`).
pub fn qspi_flash_deep_power_down(pins: QspiFlashPins) -> Output<'static> {
    const CMD_DEEP_POWER_DOWN: u8 = 0xB9;
    // At 64 MHz CPU clock, 64 cycles is ~1 µs (well within P25Q16H SPI timing).
    const HALF_CLK_CYCLES: u32 = 64;
    const SETTLE_CYCLES: u32 = 640; // ~10 µs (> tDP = 3 µs)

    let mut csn = Output::new(pins.csn, Level::High, OutputDrive::Standard);
    let mut sck = Output::new(pins.sck, Level::Low, OutputDrive::Standard);
    let mut mosi = Output::new(pins.io0, Level::Low, OutputDrive::Standard);
    let wp = Output::new(pins.io2, Level::High, OutputDrive::Standard);
    let hold = Output::new(pins.io3, Level::High, OutputDrive::Standard);
    let _miso = pins.io1; // stays disconnected

    cortex_m::asm::delay(SETTLE_CYCLES);
    csn.set_low();
    cortex_m::asm::delay(HALF_CLK_CYCLES);

    for bit in (0..8).rev() {
        if (CMD_DEEP_POWER_DOWN >> bit) & 1 != 0 {
            mosi.set_high();
        } else {
            mosi.set_low();
        }
        cortex_m::asm::delay(HALF_CLK_CYCLES);
        sck.set_high();
        cortex_m::asm::delay(HALF_CLK_CYCLES);
        sck.set_low();
    }

    cortex_m::asm::delay(HALF_CLK_CYCLES);
    csn.set_high();
    cortex_m::asm::delay(SETTLE_CYCLES);

    // Dropping returns SCK/IO0/IO2/IO3 to disconnected input state.
    drop((sck, mosi, wp, hold));
    csn
}

/// Carrier PCB v2.0 control pins for `U3` (`FOB_EN`) and `K1..K6` (`TLP172AM`).
pub struct RelayPins {
    pub fob_en: P0_03,
    pub unlock: P0_28,
    pub lock: P0_29,
    pub liftgate: P0_04,
    pub remote_start: P0_05,
    pub left_slide: P1_11,
    pub right_slide: P1_12,
}

/// Break-before-make GPIO driver for `FOB_EN` and the six `H0H1` PhotoMOS relays.
pub struct RelayOutputs {
    fob_en: Output<'static>,
    unlock: Output<'static>,
    lock: Output<'static>,
    liftgate: Output<'static>,
    remote_start: Output<'static>,
    left_slide: Output<'static>,
    right_slide: Output<'static>,
}

impl RelayOutputs {
    /// Initializes every output strictly LOW, with `D2..D7` in `H0H1` high-drive
    /// (`OutputDrive::HighDrive`, required for `R4..R9 = 220 Ω` -> `7.49 mA` typ,
    /// `>= 5.92 mA` at `+85 °C`, `> 5 mA` `TLP172AM` recommended min).
    pub fn new(pins: RelayPins) -> Self {
        Self {
            fob_en: Output::new(pins.fob_en, Level::Low, OutputDrive::Standard),
            unlock: Output::new(pins.unlock, Level::Low, OutputDrive::HighDrive),
            lock: Output::new(pins.lock, Level::Low, OutputDrive::HighDrive),
            liftgate: Output::new(pins.liftgate, Level::Low, OutputDrive::HighDrive),
            remote_start: Output::new(pins.remote_start, Level::Low, OutputDrive::HighDrive),
            left_slide: Output::new(pins.left_slide, Level::Low, OutputDrive::HighDrive),
            right_slide: Output::new(pins.right_slide, Level::Low, OutputDrive::HighDrive),
        }
    }

    /// Applies `out` using strict break-before-make ordering:
    /// 1. Clear every relay other than `out.active_button` (all if `!fob_pwr`).
    /// 2. If `!fob_pwr`, clear `FOB_EN` and return.
    /// 3. Assert `FOB_EN`, then assert at most one relay.
    pub fn apply(&mut self, out: Outputs) {
        let want = if out.fob_pwr { out.active_button } else { None };

        if want != Some(Button::Unlock) {
            self.unlock.set_low();
        }
        if want != Some(Button::Lock) {
            self.lock.set_low();
        }
        if want != Some(Button::Liftgate) {
            self.liftgate.set_low();
        }
        if want != Some(Button::RemoteStart) {
            self.remote_start.set_low();
        }
        if want != Some(Button::LeftSlide) {
            self.left_slide.set_low();
        }
        if want != Some(Button::RightSlide) {
            self.right_slide.set_low();
        }

        if !out.fob_pwr {
            self.fob_en.set_low();
            return;
        }

        self.fob_en.set_high();
        match want {
            None => {}
            Some(Button::Unlock) => self.unlock.set_high(),
            Some(Button::Lock) => self.lock.set_high(),
            Some(Button::Liftgate) => self.liftgate.set_high(),
            Some(Button::RemoteStart) => self.remote_start.set_high(),
            Some(Button::LeftSlide) => self.left_slide.set_high(),
            Some(Button::RightSlide) => self.right_slide.set_high(),
        }
    }
}

/// On-demand 12-bit SAADC sampler for `VBAT_SENSE` (`D0` / `P0.02` / `AIN0`).
///
/// Re-initializes SAADC only for each periodic 5-sample median burst and drops
/// it immediately afterward. `embassy_nrf::saadc::Saadc::sample` stops EasyDMA
/// on completion/cancellation and `Saadc::drop` clears `SAADC.ENABLE = 0`,
/// keeping SAADC disabled between bursts to preserve the `~30 µA` sleep budget.
pub struct VbatAdc {
    saadc: SAADC,
    pin: P0_02,
    samples_since_cal: u16,
}

impl VbatAdc {
    const RECALIBRATE_EVERY: u16 = 60; // ~1 h at 60 s sampling
    const INTER_SAMPLE_DELAY_MS: u64 = 5;

    pub fn new(saadc: SAADC, pin: P0_02) -> Self {
        // SoftDevice S140 reserves P0, P1, and P4; keep SAADC at P3.
        interrupt::SAADC.set_priority(interrupt::Priority::P3);
        Self {
            saadc,
            pin,
            samples_since_cal: Self::RECALIBRATE_EVERY,
        }
    }

    pub async fn sample_mv(&mut self, diode_drop_mv: u16) -> u16 {
        let mut cfg = SaadcConfig::default();
        cfg.resolution = Resolution::_12BIT;
        cfg.oversample = Oversample::BYPASS;

        let mut ch = ChannelConfig::single_ended(&mut self.pin);
        ch.reference = Reference::INTERNAL; // 0.6 V
        ch.gain = Gain::GAIN1_4; // 2.4 V FS (31.73 V max, 7.75 mV/LSB)
        ch.resistor = Resistor::BYPASS;
        ch.time = Time::_40US; // 40 µs TACQ for 2.2 MΩ / 180 kΩ + 100 nF C3

        let mut adc = Saadc::new(&mut self.saadc, SaadcIrqs, cfg, [ch]);
        if self.samples_since_cal >= Self::RECALIBRATE_EVERY {
            adc.calibrate().await;
            self.samples_since_cal = 0;
        } else {
            self.samples_since_cal += 1;
        }

        let mut burst = [0i16; VBAT_MEDIAN_SAMPLES];
        for (i, slot) in burst.iter_mut().enumerate() {
            if i > 0 {
                Timer::after_millis(Self::INTER_SAMPLE_DELAY_MS).await;
            }
            let mut one = [0i16; 1];
            adc.sample(&mut one).await;
            *slot = one[0];
        }

        drop(adc);
        samples_to_vbat_mv(burst, diode_drop_mv)
    }
}
