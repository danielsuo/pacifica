//! PacificaKey BLE v1 binary framing and HMAC-SHA256 authentication.
//!
//! Matches `protocol/PROTOCOL.md` and `protocol/test_vectors.json` byte-for-byte.

use hmac::{Hmac, Mac};
use sha2::Sha256;
use subtle::ConstantTimeEq;

type HmacSha256 = Hmac<Sha256>;

pub const PROTOCOL_VERSION: u8 = 1;
pub const DEVICE_NAME: &str = "PacificaKey";

/// Primary service UUID `7C4A0001-6B3E-4F92-9A1D-E5B8F021C300` in BLE
/// little-endian advertising/SoftDevice wire order.
pub const SERVICE_UUID_LE: [u8; 16] = [
    0x00, 0xC3, 0x21, 0xF0, 0xB8, 0xE5, 0x1D, 0x9A, 0x92, 0x4F, 0x3E, 0x6B, 0x01, 0x00, 0x4A, 0x7C,
];

/// `Command` characteristic UUID `7C4A0002-6B3E-4F92-9A1D-E5B8F021C300` (LE).
pub const COMMAND_UUID_LE: [u8; 16] = [
    0x00, 0xC3, 0x21, 0xF0, 0xB8, 0xE5, 0x1D, 0x9A, 0x92, 0x4F, 0x3E, 0x6B, 0x02, 0x00, 0x4A, 0x7C,
];

/// `Status` characteristic UUID `7C4A0003-6B3E-4F92-9A1D-E5B8F021C300` (LE).
pub const STATUS_UUID_LE: [u8; 16] = [
    0x00, 0xC3, 0x21, 0xF0, 0xB8, 0xE5, 0x1D, 0x9A, 0x92, 0x4F, 0x3E, 0x6B, 0x03, 0x00, 0x4A, 0x7C,
];

/// `Challenge` characteristic UUID `7C4A0004-6B3E-4F92-9A1D-E5B8F021C300` (LE).
pub const CHALLENGE_UUID_LE: [u8; 16] = [
    0x00, 0xC3, 0x21, 0xF0, 0xB8, 0xE5, 0x1D, 0x9A, 0x92, 0x4F, 0x3E, 0x6B, 0x04, 0x00, 0x4A, 0x7C,
];

pub const PSK_LEN: usize = 32;
pub const NONCE_LEN: usize = 8;
pub const HEADER_LEN: usize = 7; // version(1) + opcode(1) + counter(4) + payload_len(1)
pub const MAX_PAYLOAD_LEN: usize = 16;
pub const MAC_LEN: usize = 16;
pub const MIN_COMMAND_LEN: usize = HEADER_LEN + MAC_LEN; // 23
pub const MAX_COMMAND_LEN: usize = HEADER_LEN + MAX_PAYLOAD_LEN + MAC_LEN; // 39
pub const STATUS_LEN: usize = 16;
pub const CHALLENGE_LEN: usize = 12;

/// Bluetooth Core Spec sentinel indicating RSSI is unavailable.
pub const RSSI_UNAVAILABLE: i8 = 127;

pub const DEFAULT_DRIVE_TIMEOUT_S: u16 = 900; // 15 min
pub const MIN_DRIVE_TIMEOUT_S: u16 = 30;
pub const MAX_DRIVE_TIMEOUT_S: u16 = 7_200; // 2 h

pub const DEFAULT_LVD_MV: u16 = 11_800;
pub const MIN_LVD_MV: u16 = 10_500;
pub const MAX_LVD_MV: u16 = 13_000;
pub const LVD_HYSTERESIS_MV: u16 = 300; // clears strictly above 12,100 mV at default

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[repr(u8)]
pub enum Opcode {
    Unlock = 0x01,
    Lock = 0x02,
    LeftSlide = 0x03,
    RightSlide = 0x04,
    Liftgate = 0x05,
    RemoteStart = 0x06,
    FobPower = 0x07,
    SetConfig = 0x08,
    Ping = 0x09,
}

impl Opcode {
    pub const fn from_u8(raw: u8) -> Option<Self> {
        match raw {
            0x01 => Some(Self::Unlock),
            0x02 => Some(Self::Lock),
            0x03 => Some(Self::LeftSlide),
            0x04 => Some(Self::RightSlide),
            0x05 => Some(Self::Liftgate),
            0x06 => Some(Self::RemoteStart),
            0x07 => Some(Self::FobPower),
            0x08 => Some(Self::SetConfig),
            0x09 => Some(Self::Ping),
            _ => None,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[repr(u8)]
pub enum StatusCode {
    Ok = 0x00,
    ErrMalformed = 0x01,
    ErrBadVersion = 0x02,
    ErrBadMac = 0x03,
    ErrReplay = 0x04,
    ErrUnknownOpcode = 0x05,
    ErrInvalidPayload = 0x06,
    ErrBusy = 0x07,
    ErrLvdLockout = 0x08,
    ErrUnprovisioned = 0x09,
    ErrInternal = 0x0A,
}

impl StatusCode {
    pub const fn from_u8(raw: u8) -> Option<Self> {
        match raw {
            0x00 => Some(Self::Ok),
            0x01 => Some(Self::ErrMalformed),
            0x02 => Some(Self::ErrBadVersion),
            0x03 => Some(Self::ErrBadMac),
            0x04 => Some(Self::ErrReplay),
            0x05 => Some(Self::ErrUnknownOpcode),
            0x06 => Some(Self::ErrInvalidPayload),
            0x07 => Some(Self::ErrBusy),
            0x08 => Some(Self::ErrLvdLockout),
            0x09 => Some(Self::ErrUnprovisioned),
            0x0A => Some(Self::ErrInternal),
            _ => None,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct RuntimeConfig {
    pub drive_timeout_s: u16,
    pub lvd_mv: u16,
}

impl Default for RuntimeConfig {
    fn default() -> Self {
        Self {
            drive_timeout_s: DEFAULT_DRIVE_TIMEOUT_S,
            lvd_mv: DEFAULT_LVD_MV,
        }
    }
}

impl RuntimeConfig {
    pub const fn new(drive_timeout_s: u16, lvd_mv: u16) -> Result<Self, StatusCode> {
        if drive_timeout_s < MIN_DRIVE_TIMEOUT_S || drive_timeout_s > MAX_DRIVE_TIMEOUT_S {
            return Err(StatusCode::ErrInvalidPayload);
        }
        if lvd_mv < MIN_LVD_MV || lvd_mv > MAX_LVD_MV {
            return Err(StatusCode::ErrInvalidPayload);
        }
        Ok(Self {
            drive_timeout_s,
            lvd_mv,
        })
    }

    pub const fn lvd_clear_mv(self) -> u16 {
        self.lvd_mv.saturating_add(LVD_HYSTERESIS_MV)
    }

    pub const fn drive_timeout_ms(self) -> u64 {
        (self.drive_timeout_s as u64) * 1_000
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Command {
    Unlock,
    Lock,
    LeftSlide,
    RightSlide,
    Liftgate,
    RemoteStart,
    FobPower(bool),
    SetConfig(RuntimeConfig),
    Ping,
}

impl Command {
    pub fn decode(opcode_raw: u8, payload: &[u8]) -> Result<Self, StatusCode> {
        let opcode = Opcode::from_u8(opcode_raw).ok_or(StatusCode::ErrUnknownOpcode)?;
        match opcode {
            Opcode::Unlock => expect_empty(payload, Self::Unlock),
            Opcode::Lock => expect_empty(payload, Self::Lock),
            Opcode::LeftSlide => expect_empty(payload, Self::LeftSlide),
            Opcode::RightSlide => expect_empty(payload, Self::RightSlide),
            Opcode::Liftgate => expect_empty(payload, Self::Liftgate),
            Opcode::RemoteStart => expect_empty(payload, Self::RemoteStart),
            Opcode::Ping => expect_empty(payload, Self::Ping),
            Opcode::FobPower => match payload {
                [0x00] => Ok(Self::FobPower(false)),
                [0x01] => Ok(Self::FobPower(true)),
                _ => Err(StatusCode::ErrInvalidPayload),
            },
            Opcode::SetConfig => {
                if payload.len() != 4 {
                    return Err(StatusCode::ErrInvalidPayload);
                }
                let drive_timeout_s = u16::from_le_bytes([payload[0], payload[1]]);
                let lvd_mv = u16::from_le_bytes([payload[2], payload[3]]);
                Ok(Self::SetConfig(RuntimeConfig::new(
                    drive_timeout_s,
                    lvd_mv,
                )?))
            }
        }
    }
}

fn expect_empty(payload: &[u8], cmd: Command) -> Result<Command, StatusCode> {
    if payload.is_empty() {
        Ok(cmd)
    } else {
        Err(StatusCode::ErrInvalidPayload)
    }
}

/// Computes `HMAC-SHA256(psk, nonce || body)[0..16]`, where `body` is
/// `version || opcode || counter_le || payload_len || payload`.
pub fn compute_mac_trunc(
    psk: &[u8; PSK_LEN],
    nonce: &[u8; NONCE_LEN],
    body: &[u8],
) -> [u8; MAC_LEN] {
    // HMAC-SHA256 accepts keys of any length; 32 bytes is always valid.
    let mut mac = <HmacSha256 as Mac>::new_from_slice(psk).expect("32-byte HMAC key");
    mac.update(nonce);
    mac.update(body);
    let full = mac.finalize().into_bytes();
    let mut out = [0u8; MAC_LEN];
    out.copy_from_slice(&full[..MAC_LEN]);
    out
}

/// Encodes and signs a v1 command frame into `out`, returning the frame length
/// (`23..=39`).
pub fn encode_command(
    psk: &[u8; PSK_LEN],
    nonce: &[u8; NONCE_LEN],
    opcode: u8,
    counter: u32,
    payload: &[u8],
    out: &mut [u8; MAX_COMMAND_LEN],
) -> Result<usize, StatusCode> {
    if payload.len() > MAX_PAYLOAD_LEN {
        return Err(StatusCode::ErrMalformed);
    }
    let body_len = HEADER_LEN + payload.len();
    out[0] = PROTOCOL_VERSION;
    out[1] = opcode;
    out[2..6].copy_from_slice(&counter.to_le_bytes());
    out[6] = payload.len() as u8;
    out[HEADER_LEN..body_len].copy_from_slice(payload);
    let tag = compute_mac_trunc(psk, nonce, &out[..body_len]);
    out[body_len..body_len + MAC_LEN].copy_from_slice(&tag);
    Ok(body_len + MAC_LEN)
}

/// A command frame whose framing, version, and truncated HMAC-SHA256 have all
/// been verified (prior to opcode/payload decoding).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct AuthenticatedEnvelope<'a> {
    pub opcode: u8,
    pub counter: u32,
    pub payload: &'a [u8],
}

/// Validates framing, version, constant-time HMAC-SHA256, and strict counter
/// monotonicity (`counter > last_counter`) in the exact order specified by
/// `protocol/PROTOCOL.md` §5.2.
pub fn verify_envelope<'a>(
    psk: &[u8; PSK_LEN],
    nonce: &[u8; NONCE_LEN],
    last_counter: u32,
    frame: &'a [u8],
) -> Result<AuthenticatedEnvelope<'a>, StatusCode> {
    if frame.len() < MIN_COMMAND_LEN || frame.len() > MAX_COMMAND_LEN {
        return Err(StatusCode::ErrMalformed);
    }
    let payload_len = frame[6] as usize;
    if payload_len > MAX_PAYLOAD_LEN || frame.len() != HEADER_LEN + payload_len + MAC_LEN {
        return Err(StatusCode::ErrMalformed);
    }
    if frame[0] != PROTOCOL_VERSION {
        return Err(StatusCode::ErrBadVersion);
    }

    let body_len = HEADER_LEN + payload_len;
    let body = &frame[..body_len];
    let provided_mac = &frame[body_len..body_len + MAC_LEN];
    let expected_mac = compute_mac_trunc(psk, nonce, body);
    if expected_mac.ct_eq(provided_mac).unwrap_u8() != 1 {
        return Err(StatusCode::ErrBadMac);
    }

    let counter = u32::from_le_bytes([frame[2], frame[3], frame[4], frame[5]]);
    if last_counter == u32::MAX || counter <= last_counter {
        return Err(StatusCode::ErrReplay);
    }

    Ok(AuthenticatedEnvelope {
        opcode: frame[1],
        counter,
        payload: &frame[HEADER_LEN..body_len],
    })
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct StatusFlags {
    pub fob_pwr: bool,
    pub lvd: bool,
    pub drive_active: bool,
    pub busy: bool,
}

impl StatusFlags {
    pub const fn to_u8(self) -> u8 {
        (self.fob_pwr as u8)
            | ((self.lvd as u8) << 1)
            | ((self.drive_active as u8) << 2)
            | ((self.busy as u8) << 3)
    }

    /// Decodes known bits `0..=3` and ignores reserved bits `4..=7`.
    pub const fn from_u8(raw: u8) -> Self {
        Self {
            fob_pwr: (raw & 0x01) != 0,
            lvd: (raw & 0x02) != 0,
            drive_active: (raw & 0x04) != 0,
            busy: (raw & 0x08) != 0,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct StatusFrame {
    pub version: u8,
    pub flags: StatusFlags,
    pub vbat_mv: u16,
    pub fob_rem_s: u16,
    pub last_status: u8,
    pub last_rssi: i8,
    pub uptime_s: u32,
    pub fw_major: u8,
    pub fw_minor: u8,
    pub fw_patch: u16,
}

impl StatusFrame {
    pub fn encode(&self) -> [u8; STATUS_LEN] {
        let mut out = [0u8; STATUS_LEN];
        out[0] = self.version;
        out[1] = self.flags.to_u8();
        out[2..4].copy_from_slice(&self.vbat_mv.to_le_bytes());
        out[4..6].copy_from_slice(&self.fob_rem_s.to_le_bytes());
        out[6] = self.last_status;
        out[7] = self.last_rssi as u8;
        out[8..12].copy_from_slice(&self.uptime_s.to_le_bytes());
        out[12] = self.fw_major;
        out[13] = self.fw_minor;
        out[14..16].copy_from_slice(&self.fw_patch.to_le_bytes());
        out
    }

    pub fn decode(raw: &[u8]) -> Result<Self, StatusCode> {
        if raw.len() != STATUS_LEN {
            return Err(StatusCode::ErrMalformed);
        }
        if raw[0] != PROTOCOL_VERSION {
            return Err(StatusCode::ErrBadVersion);
        }
        Ok(Self {
            version: raw[0],
            flags: StatusFlags::from_u8(raw[1]),
            vbat_mv: u16::from_le_bytes([raw[2], raw[3]]),
            fob_rem_s: u16::from_le_bytes([raw[4], raw[5]]),
            last_status: raw[6],
            last_rssi: raw[7] as i8,
            uptime_s: u32::from_le_bytes([raw[8], raw[9], raw[10], raw[11]]),
            fw_major: raw[12],
            fw_minor: raw[13],
            fw_patch: u16::from_le_bytes([raw[14], raw[15]]),
        })
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct ChallengeFrame {
    pub nonce: [u8; NONCE_LEN],
    pub min_counter: u32,
}

impl ChallengeFrame {
    pub fn encode(&self) -> [u8; CHALLENGE_LEN] {
        let mut out = [0u8; CHALLENGE_LEN];
        out[..NONCE_LEN].copy_from_slice(&self.nonce);
        out[NONCE_LEN..CHALLENGE_LEN].copy_from_slice(&self.min_counter.to_le_bytes());
        out
    }

    pub fn decode(raw: &[u8]) -> Result<Self, StatusCode> {
        if raw.len() != CHALLENGE_LEN {
            return Err(StatusCode::ErrMalformed);
        }
        let mut nonce = [0u8; NONCE_LEN];
        nonce.copy_from_slice(&raw[..NONCE_LEN]);
        let min_counter = u32::from_le_bytes([raw[8], raw[9], raw[10], raw[11]]);
        Ok(Self { nonce, min_counter })
    }
}
