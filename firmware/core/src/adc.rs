//! 12 V battery SAADC conversion, median filtering, and LVD hysteresis.
//!
//! Carrier PCB v2.0 divider (`pacifica_obd_carrier.kicad_sch`):
//! - `R1 = 2.2 MΩ` (`V_PROT` -> `VBAT_SENSE`)
//! - `R2 = 180 kΩ` (`VBAT_SENSE` -> `GND`)
//! - `C3 = 100 nF` charge reservoir (`R_th = 166.39 kΩ`, `τ = 16.64 ms`, `5τ = 83.2 ms`)
//! - `D3 = LBAV199LT1G` clamp to `GND` / `+3V3_XIAO`
//! - `U4` pin 1 `D0` (`P0.02` / `AIN0`)
//!
//! SAADC configuration:
//! - 12-bit single-ended (`0..=4095`, denominator `4096`)
//! - Internal `0.6 V` reference, `1/4` gain -> `2.4 V` full-scale (`31.73 V` max,
//!   `7.75 mV/LSB`, covers `24 V` jump-starts without clipping)
//! - `40 µs` acquisition time (`TACQ = 40 µs`) for the high-impedance divider

use crate::protocol::{DEFAULT_LVD_MV, LVD_HYSTERESIS_MV};

pub const R1_KOHM: u64 = 2_200;
pub const R2_KOHM: u64 = 180;
pub const SAADC_VREF_MV: u64 = 600;
pub const SAADC_GAIN_INV: u64 = 4; // 1/4 gain -> 2,400 mV full scale
pub const SAADC_FULL_SCALE_MV: u64 = SAADC_VREF_MV * SAADC_GAIN_INV;
pub const SAADC_COUNTS_12BIT: u64 = 4_096;
pub const SAADC_MAX_RAW: i16 = 4_095;

/// Number of consecutive periodic readings strictly below `lvd_mv` required
/// to enter LVD lockout (filters cold-crank transients).
pub const LVD_TRIP_SAMPLES: u8 = 3;

/// Number of raw SAADC conversions taken per periodic battery measurement.
pub const VBAT_MEDIAN_SAMPLES: usize = 5;

/// Initial settle delay after boot before the first SAADC read (`> 5τ = 83.2 ms`).
pub const VBAT_BOOT_SETTLE_MS: u64 = 100;

/// Periodic battery sampling interval in normal operation (`60 s`).
pub const VBAT_SAMPLE_INTERVAL_NORMAL_MS: u64 = 60_000;

/// Periodic battery sampling interval during LVD lockout (`5 min`).
pub const VBAT_SAMPLE_INTERVAL_LVD_MS: u64 = 300_000;

/// Returns the median of 5 signed SAADC samples (in-place insertion sort, no alloc).
pub fn median5(mut samples: [i16; VBAT_MEDIAN_SAMPLES]) -> i16 {
    let mut i = 1;
    while i < samples.len() {
        let key = samples[i];
        let mut j = i;
        while j > 0 && samples[j - 1] > key {
            samples[j] = samples[j - 1];
            j -= 1;
        }
        samples[j] = key;
        i += 1;
    }
    samples[VBAT_MEDIAN_SAMPLES / 2]
}

/// Converts a 12-bit single-ended nRF52840 SAADC reading (`0.6 V` ref, `1/4` gain)
/// into battery millivolts using nearest-integer rounding.
///
/// Negative offset-noise readings clamp to `0` (and return `0` without adding
/// `diode_drop_mv` so an unplugged `0 V` rail reads `0 mV`). Readings above
/// `4095` clamp to `4095`. `diode_drop_mv` compensates for the measured forward
/// drop of reverse-polarity Schottky `D1` (`SS2200`); pass `0` for conservative
/// uncalibrated `V_PROT` reporting.
pub fn raw_saadc_to_vbat_mv(raw: i16, diode_drop_mv: u16) -> u16 {
    if raw <= 0 {
        return 0;
    }
    let clamped = raw.min(SAADC_MAX_RAW) as u64;
    let numer = clamped * SAADC_FULL_SCALE_MV * (R1_KOHM + R2_KOHM);
    let denom = SAADC_COUNTS_12BIT * R2_KOHM;
    let v_prot_mv = (numer + denom / 2) / denom;
    let total = v_prot_mv.saturating_add(diode_drop_mv as u64);
    total.min(u16::MAX as u64) as u16
}

/// Filters a 5-sample SAADC burst with [`median5`] and converts to millivolts.
pub fn samples_to_vbat_mv(samples: [i16; VBAT_MEDIAN_SAMPLES], diode_drop_mv: u16) -> u16 {
    raw_saadc_to_vbat_mv(median5(samples), diode_drop_mv)
}

/// Three-sample debounced low-voltage-disconnect monitor with `300 mV` hysteresis.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct LvdMonitor {
    threshold_mv: u16,
    low_streak: u8,
    locked: bool,
    last_vbat_mv: u16,
}

impl Default for LvdMonitor {
    fn default() -> Self {
        Self::new(DEFAULT_LVD_MV)
    }
}

impl LvdMonitor {
    pub const fn new(threshold_mv: u16) -> Self {
        Self {
            threshold_mv,
            low_streak: 0,
            locked: false,
            last_vbat_mv: 0,
        }
    }

    pub const fn is_locked(&self) -> bool {
        self.locked
    }

    pub const fn low_streak(&self) -> u8 {
        self.low_streak
    }

    pub const fn last_vbat_mv(&self) -> u16 {
        self.last_vbat_mv
    }

    pub const fn threshold_mv(&self) -> u16 {
        self.threshold_mv
    }

    pub const fn clear_threshold_mv(&self) -> u16 {
        self.threshold_mv.saturating_add(LVD_HYSTERESIS_MV)
    }

    /// Updates the trip threshold. Lockout state only clears on a subsequent
    /// sample strictly above `new_threshold_mv + LVD_HYSTERESIS_MV`.
    pub fn set_threshold_mv(&mut self, threshold_mv: u16) {
        self.threshold_mv = threshold_mv;
    }

    /// Records one filtered battery sample and returns `true` if `locked` changed.
    pub fn update(&mut self, vbat_mv: u16) -> bool {
        self.last_vbat_mv = vbat_mv;
        let prev = self.locked;
        if self.locked {
            if vbat_mv > self.clear_threshold_mv() {
                self.locked = false;
                self.low_streak = 0;
            }
        } else if vbat_mv < self.threshold_mv {
            self.low_streak = self.low_streak.saturating_add(1);
            if self.low_streak >= LVD_TRIP_SAMPLES {
                self.locked = true;
            }
        } else {
            self.low_streak = 0;
        }
        self.locked != prev
    }

    pub const fn sample_interval_ms(&self) -> u64 {
        if self.locked {
            VBAT_SAMPLE_INTERVAL_LVD_MS
        } else {
            VBAT_SAMPLE_INTERVAL_NORMAL_MS
        }
    }
}
