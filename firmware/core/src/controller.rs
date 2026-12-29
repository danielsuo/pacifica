//! Fail-safe fob power, mutually exclusive relay sequencer, drive-session
//! timer, LVD enforcement, and authenticated BLE command controller.

use crate::adc::LvdMonitor;
use crate::protocol::{
    verify_envelope, ChallengeFrame, Command, RuntimeConfig, StatusCode, StatusFlags, StatusFrame,
    DEFAULT_DRIVE_TIMEOUT_S, DEFAULT_LVD_MV, NONCE_LEN, PROTOCOL_VERSION, PSK_LEN,
    RSSI_UNAVAILABLE,
};
use crate::{FW_MAJOR, FW_MINOR, FW_PATCH};

/// Donor fob MCU boot / `C6` + crystal stabilization delay (`>= 150 ms`).
pub const FOB_BOOT_DELAY_MS: u64 = 200;

/// Single PhotoMOS relay assertion duration (`250 ms`).
pub const PULSE_MS: u64 = 250;

/// Inter-pulse LOW gap for double-press buttons (`300 ms`).
pub const PULSE_GAP_MS: u64 = 300;

/// Post-pulse `FOB_EN` hold so the fob completes its 433.92 MHz RF transmission
/// before cutting power on `LOCK` or non-drive-session auxiliary presses.
pub const POST_PULSE_HOLD_MS: u64 = 1_500;

/// Normal BLE advertising interval (`1000 ms` in `0.625 ms` units), used
/// whenever fewer than [`MAX_SESSIONS`] centrals are connected.
pub const ADV_INTERVAL_NORMAL_UNITS: u32 = 1_600;

/// LVD lockout BLE advertising interval (`4000 ms` in `0.625 ms` units), used
/// whenever fewer than [`MAX_SESSIONS`] centrals are connected.
pub const ADV_INTERVAL_LVD_UNITS: u32 = 6_400;

/// Maximum simultaneous BLE central sessions (e.g., 2 iPhones + 2 Apple Watches).
pub const MAX_SESSIONS: usize = 4;

/// Bounded index (`0..MAX_SESSIONS`) identifying one concurrent BLE session slot.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct SessionSlot(u8);

impl SessionSlot {
    /// All valid session slots in ascending order.
    pub const ALL: [Self; MAX_SESSIONS] = [Self(0), Self(1), Self(2), Self(3)];

    /// Constructs a [`SessionSlot`] if `index < MAX_SESSIONS`.
    pub const fn new(index: usize) -> Option<Self> {
        if index < MAX_SESSIONS {
            Some(Self(index as u8))
        } else {
            None
        }
    }

    /// Returns the underlying slot index in `0..MAX_SESSIONS`.
    pub const fn index(self) -> usize {
        self.0 as usize
    }
}

/// Per-connection authentication, replay, and reporting state.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
struct Session {
    active: bool,
    nonce: Option<[u8; NONCE_LEN]>,
    last_counter: u32,
    last_status: StatusCode,
    last_rssi: i8,
}

impl Session {
    const EMPTY: Self = Self {
        active: false,
        nonce: None,
        last_counter: 0,
        last_status: StatusCode::Ok,
        last_rssi: RSSI_UNAVAILABLE,
    };
}

/// The six isolated `TLP172AM` PhotoMOS channels on carrier PCB v2.0.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Button {
    /// `U4 D2` (`P0.28`) -> `R4` -> `K1` -> `J2` 3-4 -> fob `SW2`
    Unlock,
    /// `U4 D3` (`P0.29`) -> `R5` -> `K2` -> `J2` 5-6 -> fob `SW1`
    Lock,
    /// `U4 D6` (`P1.11`) -> `R8` -> `K5` -> `J3` 5-6 -> fob `SW6`
    LeftSlide,
    /// `U4 D7` (`P1.12`) -> `R9` -> `K6` -> `J3` 7-8 -> fob `SW5`
    RightSlide,
    /// `U4 D4` (`P0.04`) -> `R6` -> `K3` -> `J3` 1-2 -> fob `SW4`
    Liftgate,
    /// `U4 D5` (`P0.05`) -> `R7` -> `K4` -> `J3` 3-4 -> fob `SW3`
    RemoteStart,
}

impl Button {
    pub const fn pulse_count(self) -> u8 {
        match self {
            Self::Unlock | Self::Lock => 1,
            Self::LeftSlide | Self::RightSlide | Self::Liftgate | Self::RemoteStart => 2,
        }
    }
}

/// Desired physical GPIO output state.
///
/// Using `Option<Button>` makes simultaneous assertion of two PhotoMOS relays
/// unrepresentable in the type system.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Outputs {
    pub fob_pwr: bool,
    pub active_button: Option<Button>,
}

impl Outputs {
    pub const SAFE_OFF: Self = Self {
        fob_pwr: false,
        active_button: None,
    };
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum SeqPhase {
    Idle,
    BootWait {
        button: Button,
        until_ms: u64,
    },
    Pulse {
        button: Button,
        remaining_after: u8,
        until_ms: u64,
    },
    Gap {
        button: Button,
        remaining_after: u8,
        until_ms: u64,
    },
}

impl SeqPhase {
    const fn is_busy(self) -> bool {
        !matches!(self, Self::Idle)
    }

    const fn deadline_ms(self) -> Option<u64> {
        match self {
            Self::Idle => None,
            Self::BootWait { until_ms, .. }
            | Self::Pulse { until_ms, .. }
            | Self::Gap { until_ms, .. } => Some(until_ms),
        }
    }

    const fn estimated_end_ms(self) -> Option<u64> {
        match self {
            Self::Idle => None,
            Self::BootWait { button, until_ms } => {
                let n = button.pulse_count() as u64;
                let pulses = n * PULSE_MS + (n - 1) * PULSE_GAP_MS;
                Some(until_ms.saturating_add(pulses))
            }
            Self::Pulse {
                remaining_after,
                until_ms,
                ..
            } => {
                let rem = remaining_after as u64;
                Some(until_ms.saturating_add(rem * (PULSE_GAP_MS + PULSE_MS)))
            }
            Self::Gap {
                remaining_after,
                until_ms,
                ..
            } => {
                let rem = remaining_after as u64;
                let tail = if rem == 0 {
                    0
                } else {
                    rem * PULSE_MS + (rem - 1) * PULSE_GAP_MS
                };
                Some(until_ms.saturating_add(tail))
            }
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct CommandOutcome {
    pub status: StatusCode,
    pub challenge_rotated: bool,
    pub outputs_changed: bool,
    /// `true` when shared hardware/status state (outputs, flags, drive/hold
    /// deadline, or runtime config) changed, indicating `Status` should be
    /// fanned out to all other subscribed connections.
    pub shared_status_changed: bool,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
struct SharedSnapshot {
    outputs: Outputs,
    flags: StatusFlags,
    drive_deadline_ms: Option<u64>,
    hold_deadline_ms: Option<u64>,
    config: RuntimeConfig,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct VbatOutcome {
    pub lvd_changed: bool,
    pub outputs_changed: bool,
}

/// Complete deterministic controller state machine.
///
/// Up to [`MAX_SESSIONS`] concurrent BLE connections hold independent
/// challenge nonces, monotonic replay counters, `last_status`, and `last_rssi`,
/// while sharing a single mutually exclusive fob/relay, LVD, and drive-timer
/// state machine.
pub struct Controller {
    psk: Option<[u8; PSK_LEN]>,
    sessions: [Session; MAX_SESSIONS],
    config: RuntimeConfig,
    lvd: LvdMonitor,
    fob_pwr: bool,
    fob_powered_since_ms: Option<u64>,
    drive_deadline_ms: Option<u64>,
    hold_deadline_ms: Option<u64>,
    seq: SeqPhase,
    last_status: StatusCode,
}

impl Controller {
    /// Creates a new controller in the strictly fail-safe boot-off state
    /// (`FOB_EN = LOW`, all relays LOW, no active sessions or nonces).
    pub const fn new(psk: Option<[u8; PSK_LEN]>) -> Self {
        Self {
            psk,
            sessions: [Session::EMPTY; MAX_SESSIONS],
            config: RuntimeConfig {
                drive_timeout_s: DEFAULT_DRIVE_TIMEOUT_S,
                lvd_mv: DEFAULT_LVD_MV,
            },
            lvd: LvdMonitor::new(DEFAULT_LVD_MV),
            fob_pwr: false,
            fob_powered_since_ms: None,
            drive_deadline_ms: None,
            hold_deadline_ms: None,
            seq: SeqPhase::Idle,
            last_status: StatusCode::Ok,
        }
    }

    pub const fn is_provisioned(&self) -> bool {
        self.psk.is_some()
    }

    pub const fn config(&self) -> RuntimeConfig {
        self.config
    }

    pub const fn lvd(&self) -> &LvdMonitor {
        &self.lvd
    }

    pub const fn is_lvd_locked(&self) -> bool {
        self.lvd.is_locked()
    }

    pub const fn is_busy(&self) -> bool {
        self.seq.is_busy()
    }

    pub const fn is_drive_active(&self) -> bool {
        self.drive_deadline_ms.is_some()
    }

    pub const fn is_connected(&self, slot: SessionSlot) -> bool {
        self.sessions[slot.index()].active
    }

    /// Number of currently active BLE session slots (`0..=MAX_SESSIONS`).
    pub fn active_sessions(&self) -> usize {
        self.sessions.iter().filter(|s| s.active).count()
    }

    /// Returns the lowest-indexed inactive slot, or `None` when all
    /// [`MAX_SESSIONS`] slots are occupied.
    pub fn allocate_slot(&self) -> Option<SessionSlot> {
        SessionSlot::ALL
            .into_iter()
            .find(|&slot| !self.sessions[slot.index()].active)
    }

    pub const fn last_counter(&self, slot: SessionSlot) -> u32 {
        self.sessions[slot.index()].last_counter
    }

    pub const fn last_status(&self, slot: SessionSlot) -> StatusCode {
        self.sessions[slot.index()].last_status
    }

    pub const fn adv_interval_units(&self) -> u32 {
        if self.lvd.is_locked() {
            ADV_INTERVAL_LVD_UNITS
        } else {
            ADV_INTERVAL_NORMAL_UNITS
        }
    }

    pub const fn outputs(&self) -> Outputs {
        if self.lvd.is_locked() || !self.fob_pwr {
            return Outputs::SAFE_OFF;
        }
        let active_button = match self.seq {
            SeqPhase::Pulse { button, .. } => Some(button),
            SeqPhase::Idle | SeqPhase::BootWait { .. } | SeqPhase::Gap { .. } => None,
        };
        Outputs {
            fob_pwr: true,
            active_button,
        }
    }

    /// Opens `slot` with a fresh connection nonce (or `None` to fail closed if
    /// TRNG failed), leaving all other slots untouched.
    ///
    /// Preserves `slot`'s `last_counter` monotonically across reconnects within
    /// a boot; clients adopt `max(local_next_counter, challenge.min_counter)`.
    pub fn on_connect(&mut self, slot: SessionSlot, fresh_nonce: Option<[u8; NONCE_LEN]>) {
        let session = &mut self.sessions[slot.index()];
        session.active = true;
        session.nonce = fresh_nonce;
        session.last_status = StatusCode::Ok;
        session.last_rssi = RSSI_UNAVAILABLE;
    }

    /// Releases `slot`, invalidating its session nonce and clearing its RSSI
    /// and per-session `last_status`. Does not disturb other active slots or
    /// abruptly kill an active drive session (the drive timer handles automatic
    /// cutoff, and a new connection gets a fresh nonce).
    pub fn on_disconnect(&mut self, slot: SessionSlot) {
        let session = &mut self.sessions[slot.index()];
        session.active = false;
        session.nonce = None;
        session.last_status = StatusCode::Ok;
        session.last_rssi = RSSI_UNAVAILABLE;
    }

    /// Updates the peripheral-measured RSSI for an active `slot`.
    pub fn set_rssi(&mut self, slot: SessionSlot, rssi: Option<i8>) {
        let session = &mut self.sessions[slot.index()];
        if session.active {
            session.last_rssi = rssi.unwrap_or(RSSI_UNAVAILABLE);
        }
    }

    /// Returns the strongest valid RSSI (in dBm) across all active sessions, or
    /// [`RSSI_UNAVAILABLE`] (`127`) if no active session has a measurement.
    pub fn strongest_rssi(&self) -> i8 {
        self.sessions
            .iter()
            .filter(|s| s.active && s.last_rssi != RSSI_UNAVAILABLE)
            .map(|s| s.last_rssi)
            .max()
            .unwrap_or(RSSI_UNAVAILABLE)
    }

    /// Returns `slot`'s current `Challenge` frame if it is active with a valid nonce.
    pub const fn challenge(&self, slot: SessionSlot) -> Option<ChallengeFrame> {
        let session = &self.sessions[slot.index()];
        if !session.active {
            return None;
        }
        match session.nonce {
            Some(nonce) => Some(ChallengeFrame {
                nonce,
                min_counter: session.last_counter.saturating_add(1),
            }),
            None => None,
        }
    }

    /// Immediately deasserts all relays, cuts `FOB_EN = LOW`, and clears all
    /// pending pulse/hold/drive timers.
    pub fn force_fob_off(&mut self) {
        self.seq = SeqPhase::Idle;
        self.fob_pwr = false;
        self.fob_powered_since_ms = None;
        self.drive_deadline_ms = None;
        self.hold_deadline_ms = None;
    }

    /// Earliest monotonic timestamp (`ms`) at which [`Self::tick`] must next run,
    /// or `None` when completely idle (allowing indefinite WFE sleep until an
    /// external event or periodic SAADC wakeup).
    pub fn next_deadline_ms(&self) -> Option<u64> {
        [
            self.seq.deadline_ms(),
            self.drive_deadline_ms,
            self.hold_deadline_ms,
        ]
        .into_iter()
        .flatten()
        .min()
    }

    /// Advances pulse sequencing and power-off timers to `now_ms`.
    /// Returns `true` if `outputs()` or `StatusFlags` changed.
    pub fn tick(&mut self, now_ms: u64) -> bool {
        let prev_out = self.outputs();
        let prev_flags = self.status_flags();

        if self.lvd.is_locked() {
            self.force_fob_off();
            return self.outputs() != prev_out || self.status_flags() != prev_flags;
        }

        loop {
            match self.seq {
                SeqPhase::Idle => break,
                SeqPhase::BootWait { button, until_ms } if now_ms >= until_ms => {
                    self.seq = SeqPhase::Pulse {
                        button,
                        remaining_after: button.pulse_count().saturating_sub(1),
                        until_ms: until_ms.saturating_add(PULSE_MS),
                    };
                }
                SeqPhase::Pulse {
                    button,
                    remaining_after,
                    until_ms,
                } if now_ms >= until_ms => {
                    if remaining_after > 0 {
                        self.seq = SeqPhase::Gap {
                            button,
                            remaining_after,
                            until_ms: until_ms.saturating_add(PULSE_GAP_MS),
                        };
                    } else {
                        self.seq = SeqPhase::Idle;
                        if self.drive_deadline_ms.is_none() {
                            self.hold_deadline_ms =
                                Some(until_ms.saturating_add(POST_PULSE_HOLD_MS));
                        }
                    }
                }
                SeqPhase::Gap {
                    button,
                    remaining_after,
                    until_ms,
                } if now_ms >= until_ms => {
                    self.seq = SeqPhase::Pulse {
                        button,
                        remaining_after: remaining_after.saturating_sub(1),
                        until_ms: until_ms.saturating_add(PULSE_MS),
                    };
                }
                _ => break,
            }
        }

        if let Some(d) = self.drive_deadline_ms {
            if now_ms >= d {
                self.drive_deadline_ms = None;
            }
        }
        if let Some(h) = self.hold_deadline_ms {
            if now_ms >= h {
                self.hold_deadline_ms = None;
            }
        }

        if !self.seq.is_busy()
            && self.drive_deadline_ms.is_none()
            && self.hold_deadline_ms.is_none()
        {
            self.force_fob_off();
        }

        self.outputs() != prev_out || self.status_flags() != prev_flags
    }

    /// Records a filtered 12 V battery sample and enforces immediate LVD cutoff.
    pub fn record_vbat_mv(&mut self, vbat_mv: u16, now_ms: u64) -> VbatOutcome {
        let prev_out = self.outputs();
        self.tick(now_ms);
        let lvd_changed = self.lvd.update(vbat_mv);
        if self.lvd.is_locked() {
            self.force_fob_off();
        }
        VbatOutcome {
            lvd_changed,
            outputs_changed: self.outputs() != prev_out,
        }
    }

    const fn shared_snapshot(&self) -> SharedSnapshot {
        SharedSnapshot {
            outputs: self.outputs(),
            flags: self.status_flags(),
            drive_deadline_ms: self.drive_deadline_ms,
            hold_deadline_ms: self.hold_deadline_ms,
            config: self.config,
        }
    }

    /// Verifies and executes a raw BLE `Command` frame received on `slot`.
    ///
    /// `next_nonce` is invoked only after framing, version, HMAC-SHA256, and
    /// monotonic counter verification all succeed against `slot`'s session. If
    /// it returns `None`, only `slot`'s active nonce is invalidated and the
    /// command fails closed with [`StatusCode::ErrInternal`].
    pub fn handle_command<F>(
        &mut self,
        slot: SessionSlot,
        frame: &[u8],
        now_ms: u64,
        next_nonce: F,
    ) -> CommandOutcome
    where
        F: FnOnce() -> Option<[u8; NONCE_LEN]>,
    {
        let prev = self.shared_snapshot();
        self.tick(now_ms);

        let Some(psk) = self.psk.as_ref() else {
            return self.finish_cmd(slot, StatusCode::ErrUnprovisioned, false, prev);
        };
        let session = &self.sessions[slot.index()];
        if !session.active {
            return self.finish_cmd(slot, StatusCode::ErrInternal, false, prev);
        }
        let Some(nonce) = session.nonce.as_ref() else {
            return self.finish_cmd(slot, StatusCode::ErrInternal, false, prev);
        };

        let env = match verify_envelope(psk, nonce, session.last_counter, frame) {
            Ok(env) => env,
            Err(code) => return self.finish_cmd(slot, code, false, prev),
        };

        // Commit anti-replay state before executing so a rejected-while-busy or
        // rejected-while-LVD authenticated frame can never be replayed later.
        let session = &mut self.sessions[slot.index()];
        session.last_counter = env.counter;
        let Some(fresh) = next_nonce() else {
            session.nonce = None;
            return self.finish_cmd(slot, StatusCode::ErrInternal, false, prev);
        };
        session.nonce = Some(fresh);

        let status = match Command::decode(env.opcode, env.payload) {
            Ok(cmd) => self.execute_command(cmd, now_ms),
            Err(code) => code,
        };
        self.finish_cmd(slot, status, true, prev)
    }

    fn finish_cmd(
        &mut self,
        slot: SessionSlot,
        status: StatusCode,
        challenge_rotated: bool,
        prev: SharedSnapshot,
    ) -> CommandOutcome {
        let session = &mut self.sessions[slot.index()];
        if session.active {
            session.last_status = status;
        }
        self.last_status = status;
        let after = self.shared_snapshot();
        CommandOutcome {
            status,
            challenge_rotated,
            outputs_changed: after.outputs != prev.outputs,
            shared_status_changed: after != prev,
        }
    }

    fn execute_command(&mut self, cmd: Command, now_ms: u64) -> StatusCode {
        match cmd {
            Command::Unlock => self.start_button(Button::Unlock, now_ms),
            Command::Lock => self.start_button(Button::Lock, now_ms),
            Command::LeftSlide => self.start_button(Button::LeftSlide, now_ms),
            Command::RightSlide => self.start_button(Button::RightSlide, now_ms),
            Command::Liftgate => self.start_button(Button::Liftgate, now_ms),
            Command::RemoteStart => self.start_button(Button::RemoteStart, now_ms),
            Command::FobPower(false) => {
                self.force_fob_off();
                StatusCode::Ok
            }
            Command::FobPower(true) => {
                if self.lvd.is_locked() {
                    return StatusCode::ErrLvdLockout;
                }
                self.ensure_fob_powered(now_ms);
                self.drive_deadline_ms =
                    Some(now_ms.saturating_add(self.config.drive_timeout_ms()));
                self.hold_deadline_ms = None;
                StatusCode::Ok
            }
            Command::SetConfig(cfg) => {
                self.config = cfg;
                self.lvd.set_threshold_mv(cfg.lvd_mv);
                self.refresh_drive_if_active(now_ms);
                StatusCode::Ok
            }
            Command::Ping => {
                self.refresh_drive_if_active(now_ms);
                StatusCode::Ok
            }
        }
    }

    fn start_button(&mut self, button: Button, now_ms: u64) -> StatusCode {
        if self.lvd.is_locked() {
            return StatusCode::ErrLvdLockout;
        }
        if self.seq.is_busy() {
            return StatusCode::ErrBusy;
        }

        let powered_since = self.ensure_fob_powered(now_ms);
        let ready_at = powered_since.saturating_add(FOB_BOOT_DELAY_MS);
        self.seq = if now_ms < ready_at {
            SeqPhase::BootWait {
                button,
                until_ms: ready_at,
            }
        } else {
            SeqPhase::Pulse {
                button,
                remaining_after: button.pulse_count().saturating_sub(1),
                until_ms: now_ms.saturating_add(PULSE_MS),
            }
        };

        self.hold_deadline_ms = None;
        match button {
            Button::Unlock => {
                self.drive_deadline_ms =
                    Some(now_ms.saturating_add(self.config.drive_timeout_ms()));
            }
            Button::Lock => {
                self.drive_deadline_ms = None;
            }
            Button::LeftSlide | Button::RightSlide | Button::Liftgate | Button::RemoteStart => {
                self.refresh_drive_if_active(now_ms);
            }
        }
        StatusCode::Ok
    }

    fn ensure_fob_powered(&mut self, now_ms: u64) -> u64 {
        if !self.fob_pwr {
            self.fob_pwr = true;
            self.fob_powered_since_ms = Some(now_ms);
            now_ms
        } else {
            *self.fob_powered_since_ms.get_or_insert(now_ms)
        }
    }

    fn refresh_drive_if_active(&mut self, now_ms: u64) {
        if self.drive_deadline_ms.is_some() {
            self.drive_deadline_ms = Some(now_ms.saturating_add(self.config.drive_timeout_ms()));
        }
    }

    pub const fn status_flags(&self) -> StatusFlags {
        StatusFlags {
            fob_pwr: self.fob_pwr && !self.lvd.is_locked(),
            lvd: self.lvd.is_locked(),
            drive_active: self.drive_deadline_ms.is_some(),
            busy: self.seq.is_busy(),
        }
    }

    /// Remaining seconds (rounded up) until `FOB_EN` cuts off; `0` if OFF.
    pub fn fob_rem_s(&self, now_ms: u64) -> u16 {
        if !self.fob_pwr || self.lvd.is_locked() {
            return 0;
        }
        let seq_hold_end = if self.drive_deadline_ms.is_none() {
            self.seq
                .estimated_end_ms()
                .map(|t| t.saturating_add(POST_PULSE_HOLD_MS))
        } else {
            None
        };
        let deadline = [self.drive_deadline_ms, self.hold_deadline_ms, seq_hold_end]
            .into_iter()
            .flatten()
            .max()
            .unwrap_or(now_ms);
        let rem_ms = deadline.saturating_sub(now_ms);
        let rem_s = rem_ms.div_ceil(1_000);
        rem_s.min(u16::MAX as u64) as u16
    }

    /// Builds the `Status` frame tailored for `slot` (shared hardware state
    /// plus `slot`'s own `last_status` and `last_rssi`).
    pub fn status_frame_for(&self, slot: SessionSlot, now_ms: u64) -> StatusFrame {
        let session = &self.sessions[slot.index()];
        self.build_status_frame(now_ms, session.last_status, session.last_rssi)
    }

    /// Builds an aggregate `Status` frame using the most recent command status
    /// and [`Self::strongest_rssi`] across all active sessions.
    pub fn status_frame(&self, now_ms: u64) -> StatusFrame {
        self.build_status_frame(now_ms, self.last_status, self.strongest_rssi())
    }

    fn build_status_frame(
        &self,
        now_ms: u64,
        last_status: StatusCode,
        last_rssi: i8,
    ) -> StatusFrame {
        StatusFrame {
            version: PROTOCOL_VERSION,
            flags: self.status_flags(),
            vbat_mv: self.lvd.last_vbat_mv(),
            fob_rem_s: self.fob_rem_s(now_ms),
            last_status: last_status as u8,
            last_rssi,
            uptime_s: (now_ms / 1_000).min(u32::MAX as u64) as u32,
            fw_major: FW_MAJOR,
            fw_minor: FW_MINOR,
            fw_patch: FW_PATCH,
        }
    }
}
