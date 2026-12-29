//! Hardware-independent `no_std` core for the PacificaKey BLE fob controller.
//!
//! Contains the canonical v1 BLE wire protocol (`protocol`), 12 V battery
//! SAADC scaling and low-voltage-disconnect hysteresis (`adc`), and the
//! fail-safe, mutually exclusive fob power and relay sequencer (`controller`).

#![no_std]
#![forbid(unsafe_code)]
#![deny(clippy::all)]

pub mod adc;
pub mod controller;
pub mod protocol;

pub const FW_MAJOR: u8 = 0;
pub const FW_MINOR: u8 = 1;
pub const FW_PATCH: u16 = 0;
