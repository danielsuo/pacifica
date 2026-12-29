use pacifica_core::adc::{
    median5, raw_saadc_to_vbat_mv, samples_to_vbat_mv, LvdMonitor, VBAT_SAMPLE_INTERVAL_LVD_MS,
    VBAT_SAMPLE_INTERVAL_NORMAL_MS,
};
use pacifica_core::controller::{
    Button, Controller, Outputs, SessionSlot, ADV_INTERVAL_LVD_UNITS, ADV_INTERVAL_NORMAL_UNITS,
    FOB_BOOT_DELAY_MS, MAX_SESSIONS, POST_PULSE_HOLD_MS, PULSE_GAP_MS, PULSE_MS,
};
use pacifica_core::protocol::{
    compute_mac_trunc, encode_command, verify_envelope, ChallengeFrame, Command, Opcode,
    RuntimeConfig, StatusCode, StatusFlags, StatusFrame, CHALLENGE_UUID_LE, COMMAND_UUID_LE,
    DEFAULT_DRIVE_TIMEOUT_S, DEFAULT_LVD_MV, MAX_COMMAND_LEN, NONCE_LEN, PSK_LEN, RSSI_UNAVAILABLE,
    SERVICE_UUID_LE, STATUS_UUID_LE,
};
use serde_json::Value;

const TEST_VECTORS_JSON: &str = include_str!("../../../protocol/test_vectors.json");

const TEST_PSK: [u8; PSK_LEN] = [
    0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f,
    0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19, 0x1a, 0x1b, 0x1c, 0x1d, 0x1e, 0x1f,
];

fn decode_hex(s: &str) -> Vec<u8> {
    assert_eq!(s.len() % 2, 0, "odd hex length: {s}");
    (0..s.len())
        .step_by(2)
        .map(|i| u8::from_str_radix(&s[i..i + 2], 16).expect("valid hex byte"))
        .collect()
}

fn nonce_from_seed(seed: u64) -> [u8; NONCE_LEN] {
    seed.to_le_bytes()
}

fn sign(
    psk: &[u8; PSK_LEN],
    nonce: &[u8; NONCE_LEN],
    opcode: u8,
    counter: u32,
    payload: &[u8],
) -> Vec<u8> {
    let mut buf = [0u8; MAX_COMMAND_LEN];
    let len = encode_command(psk, nonce, opcode, counter, payload, &mut buf).unwrap();
    buf[..len].to_vec()
}

const SLOT0: SessionSlot = SessionSlot::ALL[0];

struct Harness {
    ctrl: Controller,
    counter: u32,
    nonce_seed: u64,
}

impl Harness {
    fn new() -> Self {
        let mut ctrl = Controller::new(Some(TEST_PSK));
        ctrl.on_connect(SLOT0, Some(nonce_from_seed(1)));
        Self {
            ctrl,
            counter: 1,
            nonce_seed: 2,
        }
    }

    fn send(&mut self, opcode: Opcode, payload: &[u8], now_ms: u64) -> StatusCode {
        let nonce = self.ctrl.challenge(SLOT0).expect("active nonce").nonce;
        let frame = sign(&TEST_PSK, &nonce, opcode as u8, self.counter, payload);
        self.counter += 1;
        let next = nonce_from_seed(self.nonce_seed);
        self.nonce_seed += 1;
        let out = self
            .ctrl
            .handle_command(SLOT0, &frame, now_ms, || Some(next));
        assert!(out.challenge_rotated);
        assert_eq!(self.ctrl.challenge(SLOT0).unwrap().nonce, next);
        assert_eq!(
            self.ctrl.challenge(SLOT0).unwrap().min_counter,
            self.counter
        );
        out.status
    }
}

#[test]
fn gatt_uuids_le_match_canonical_uuids() {
    let doc: Value = serde_json::from_str(TEST_VECTORS_JSON).unwrap();
    let expected = [
        ("service", &SERVICE_UUID_LE),
        ("command", &COMMAND_UUID_LE),
        ("status", &STATUS_UUID_LE),
        ("challenge", &CHALLENGE_UUID_LE),
    ];
    for (key, actual_le) in expected {
        let uuid_str = doc["uuids"][key].as_str().unwrap().replace('-', "");
        let mut be = decode_hex(&uuid_str);
        be.reverse();
        assert_eq!(be.as_slice(), actual_le, "UUID mismatch for {key}");
    }
}

#[test]
fn golden_command_vectors_match_byte_for_byte() {
    let doc: Value = serde_json::from_str(TEST_VECTORS_JSON).unwrap();
    let vectors = doc["command_vectors"].as_array().unwrap();
    assert_eq!(vectors.len(), 3);

    for v in vectors {
        let name = v["name"].as_str().unwrap();
        let psk: [u8; PSK_LEN] = decode_hex(v["psk_hex"].as_str().unwrap())
            .try_into()
            .unwrap();
        let nonce: [u8; NONCE_LEN] = decode_hex(v["nonce_hex"].as_str().unwrap())
            .try_into()
            .unwrap();
        let opcode = v["opcode"].as_u64().unwrap() as u8;
        let counter = v["counter"].as_u64().unwrap() as u32;
        let payload = decode_hex(v["payload_hex"].as_str().unwrap());
        let expected_mac = decode_hex(v["hmac_trunc_hex"].as_str().unwrap());
        let expected_frame = decode_hex(v["frame_hex"].as_str().unwrap());
        let expected_len = v["frame_len"].as_u64().unwrap() as usize;

        let encoded = sign(&psk, &nonce, opcode, counter, &payload);
        assert_eq!(encoded.len(), expected_len, "{name}");
        assert_eq!(encoded, expected_frame, "{name}");

        let body_len = 7 + payload.len();
        let mac = compute_mac_trunc(&psk, &nonce, &encoded[..body_len]);
        assert_eq!(mac.as_slice(), expected_mac.as_slice(), "{name}");

        let env = verify_envelope(&psk, &nonce, counter - 1, &expected_frame).expect(name);
        assert_eq!(env.opcode, opcode, "{name}");
        assert_eq!(env.counter, counter, "{name}");
        assert_eq!(env.payload, payload.as_slice(), "{name}");
        assert!(Command::decode(env.opcode, env.payload).is_ok(), "{name}");
    }
}

#[test]
fn golden_status_and_challenge_vectors_round_trip() {
    let doc: Value = serde_json::from_str(TEST_VECTORS_JSON).unwrap();

    for v in doc["status_vectors"].as_array().unwrap() {
        let name = v["name"].as_str().unwrap();
        let raw = decode_hex(v["frame_hex"].as_str().unwrap());
        let decoded = StatusFrame::decode(&raw).expect(name);
        assert_eq!(decoded.version, v["version"].as_u64().unwrap() as u8);
        assert_eq!(decoded.flags.to_u8(), v["flags"].as_u64().unwrap() as u8);
        assert_eq!(decoded.flags.fob_pwr, v["fob_pwr"].as_bool().unwrap());
        assert_eq!(decoded.flags.lvd, v["lvd"].as_bool().unwrap());
        assert_eq!(
            decoded.flags.drive_active,
            v["drive_active"].as_bool().unwrap()
        );
        assert_eq!(decoded.flags.busy, v["busy"].as_bool().unwrap());
        assert_eq!(decoded.vbat_mv, v["vbat_mv"].as_u64().unwrap() as u16);
        assert_eq!(decoded.fob_rem_s, v["fob_rem_s"].as_u64().unwrap() as u16);
        assert_eq!(
            decoded.last_status,
            v["last_status"].as_u64().unwrap() as u8
        );
        assert_eq!(decoded.last_rssi, v["last_rssi"].as_i64().unwrap() as i8);
        assert_eq!(decoded.uptime_s, v["uptime_s"].as_u64().unwrap() as u32);
        assert_eq!(decoded.fw_major, v["fw_major"].as_u64().unwrap() as u8);
        assert_eq!(decoded.fw_minor, v["fw_minor"].as_u64().unwrap() as u8);
        assert_eq!(decoded.fw_patch, v["fw_patch"].as_u64().unwrap() as u16);
        assert_eq!(decoded.encode().as_slice(), raw.as_slice(), "{name}");
    }

    // Reserved status flag bits 4..7 are ignored on decode.
    assert_eq!(StatusFlags::from_u8(0xF5).to_u8(), 0x05);
    assert_eq!(StatusFrame::decode(&[1; 15]), Err(StatusCode::ErrMalformed));
    assert_eq!(
        StatusFrame::decode(&[2; 16]),
        Err(StatusCode::ErrBadVersion)
    );

    for v in doc["challenge_vectors"].as_array().unwrap() {
        let name = v["name"].as_str().unwrap();
        let raw = decode_hex(v["frame_hex"].as_str().unwrap());
        let decoded = ChallengeFrame::decode(&raw).expect(name);
        let expected_nonce = decode_hex(v["nonce_hex"].as_str().unwrap());
        assert_eq!(decoded.nonce.as_slice(), expected_nonce.as_slice());
        assert_eq!(
            decoded.min_counter,
            v["min_counter"].as_u64().unwrap() as u32
        );
        assert_eq!(decoded.encode().as_slice(), raw.as_slice(), "{name}");
    }
    assert_eq!(
        ChallengeFrame::decode(&[0; 11]),
        Err(StatusCode::ErrMalformed)
    );
}

#[test]
fn auth_rejects_malformed_tampered_wrong_nonce_replay_and_exhaustion() {
    let mut ctrl = Controller::new(Some(TEST_PSK));
    // No nonce before connect -> fails closed.
    let f0 = sign(&TEST_PSK, &nonce_from_seed(1), Opcode::Ping as u8, 1, &[]);
    assert_eq!(
        ctrl.handle_command(SLOT0, &f0, 0, || Some(nonce_from_seed(2)))
            .status,
        StatusCode::ErrInternal
    );

    ctrl.on_connect(SLOT0, Some(nonce_from_seed(1)));

    // Short, long, and mismatched payload_len frames.
    assert_eq!(
        ctrl.handle_command(SLOT0, &[0u8; 22], 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrMalformed
    );
    assert_eq!(
        ctrl.handle_command(SLOT0, &[0u8; 40], 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrMalformed
    );
    let mut bad_len = f0.clone();
    bad_len[6] = 1;
    assert_eq!(
        ctrl.handle_command(SLOT0, &bad_len, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrMalformed
    );
    let mut bad_len_17 = vec![1u8; 39];
    bad_len_17[6] = 17;
    assert_eq!(
        ctrl.handle_command(SLOT0, &bad_len_17, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrMalformed
    );

    // Bad version.
    let mut bad_ver = f0.clone();
    bad_ver[0] = 2;
    assert_eq!(
        ctrl.handle_command(SLOT0, &bad_ver, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrBadVersion
    );

    // Flipping any single bit in the MAC or opcode fails without rotating nonce.
    let mut tampered = f0.clone();
    tampered[22] ^= 0x01;
    let res = ctrl.handle_command(SLOT0, &tampered, 0, || panic!("must not consume rng"));
    assert_eq!(res.status, StatusCode::ErrBadMac);
    assert!(!res.challenge_rotated);
    assert_eq!(ctrl.challenge(SLOT0).unwrap().nonce, nonce_from_seed(1));
    assert_eq!(ctrl.last_counter(SLOT0), 0);

    // Wrong nonce and wrong PSK.
    let wrong_nonce = sign(&TEST_PSK, &nonce_from_seed(99), Opcode::Ping as u8, 1, &[]);
    assert_eq!(
        ctrl.handle_command(SLOT0, &wrong_nonce, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrBadMac
    );
    let wrong_psk = sign(&[0xAA; 32], &nonce_from_seed(1), Opcode::Ping as u8, 1, &[]);
    assert_eq!(
        ctrl.handle_command(SLOT0, &wrong_psk, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrBadMac
    );

    // Counter 0 is <= initial last_counter (0).
    let zero_ctr = sign(&TEST_PSK, &nonce_from_seed(1), Opcode::Ping as u8, 0, &[]);
    assert_eq!(
        ctrl.handle_command(SLOT0, &zero_ctr, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrReplay
    );

    // Accept counter = 10 -> rotates nonce to seed 2.
    let f10 = sign(&TEST_PSK, &nonce_from_seed(1), Opcode::Ping as u8, 10, &[]);
    let ok = ctrl.handle_command(SLOT0, &f10, 0, || Some(nonce_from_seed(2)));
    assert_eq!(ok.status, StatusCode::Ok);
    assert!(ok.challenge_rotated);
    assert_eq!(ctrl.challenge(SLOT0).unwrap().nonce, nonce_from_seed(2));
    assert_eq!(ctrl.challenge(SLOT0).unwrap().min_counter, 11);

    // Exact replay of f10 fails MAC (nonce rotated).
    assert_eq!(
        ctrl.handle_command(SLOT0, &f10, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrBadMac
    );

    // Even signed with the new nonce, counter <= 10 fails with ErrReplay.
    for stale in [9u32, 10u32] {
        let fs = sign(
            &TEST_PSK,
            &nonce_from_seed(2),
            Opcode::Ping as u8,
            stale,
            &[],
        );
        assert_eq!(
            ctrl.handle_command(SLOT0, &fs, 0, || panic!("must not consume rng"))
                .status,
            StatusCode::ErrReplay
        );
    }

    // Reconnect rotates nonce; disconnect invalidates it.
    ctrl.on_disconnect(SLOT0);
    assert!(ctrl.challenge(SLOT0).is_none());
    ctrl.on_connect(SLOT0, Some(nonce_from_seed(3)));
    assert_eq!(ctrl.challenge(SLOT0).unwrap().nonce, nonce_from_seed(3));
    assert_eq!(ctrl.challenge(SLOT0).unwrap().min_counter, 11);

    // TRNG failure after auth invalidates nonce, advances counter, and fails closed.
    let f11 = sign(
        &TEST_PSK,
        &nonce_from_seed(3),
        Opcode::Unlock as u8,
        11,
        &[],
    );
    let fail = ctrl.handle_command(SLOT0, &f11, 0, || None);
    assert_eq!(fail.status, StatusCode::ErrInternal);
    assert_eq!(ctrl.outputs(), Outputs::SAFE_OFF);
    assert_eq!(ctrl.last_counter(SLOT0), 11);
    assert!(ctrl.challenge(SLOT0).is_none());

    // Counter exhaustion at u32::MAX.
    ctrl.on_connect(SLOT0, Some(nonce_from_seed(4)));
    let fmax = sign(
        &TEST_PSK,
        &nonce_from_seed(4),
        Opcode::Ping as u8,
        u32::MAX,
        &[],
    );
    assert_eq!(
        ctrl.handle_command(SLOT0, &fmax, 0, || Some(nonce_from_seed(5)))
            .status,
        StatusCode::Ok
    );
    let fmax2 = sign(
        &TEST_PSK,
        &nonce_from_seed(5),
        Opcode::Ping as u8,
        u32::MAX,
        &[],
    );
    assert_eq!(
        ctrl.handle_command(SLOT0, &fmax2, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrReplay
    );
}

#[test]
fn unprovisioned_controller_fails_closed() {
    let mut ctrl = Controller::new(None);
    assert!(!ctrl.is_provisioned());
    ctrl.on_connect(SLOT0, Some(nonce_from_seed(1)));
    let frame = sign(
        &[0u8; 32],
        &nonce_from_seed(1),
        Opcode::Unlock as u8,
        1,
        &[],
    );
    let res = ctrl.handle_command(SLOT0, &frame, 0, || panic!("must not consume rng"));
    assert_eq!(res.status, StatusCode::ErrUnprovisioned);
    assert_eq!(ctrl.outputs(), Outputs::SAFE_OFF);
}

#[test]
fn boot_off_invariant_and_initial_status() {
    let ctrl = Controller::new(Some(TEST_PSK));
    assert_eq!(ctrl.outputs(), Outputs::SAFE_OFF);
    assert!(!ctrl.is_busy());
    assert!(!ctrl.is_drive_active());
    assert!(!ctrl.is_lvd_locked());
    assert_eq!(ctrl.next_deadline_ms(), None);
    assert_eq!(ctrl.adv_interval_units(), ADV_INTERVAL_NORMAL_UNITS);
    let st = ctrl.status_frame(0);
    assert_eq!(st.flags.to_u8(), 0);
    assert_eq!(st.vbat_mv, 0);
    assert_eq!(st.fob_rem_s, 0);
    assert_eq!(st.last_status, StatusCode::Ok as u8);
    assert_eq!(st.last_rssi, RSSI_UNAVAILABLE);
}

#[test]
fn unlock_single_pulse_boot_delay_and_drive_session_timeout_and_keepalive() {
    let mut h = Harness::new();
    let t0 = 1_000;
    assert_eq!(h.send(Opcode::Unlock, &[], t0), StatusCode::Ok);

    // During 200 ms boot stabilization: FOB_EN HIGH, ZERO buttons pressed.
    assert_eq!(
        h.ctrl.outputs(),
        Outputs {
            fob_pwr: true,
            active_button: None
        }
    );
    assert!(h.ctrl.is_busy());
    assert!(h.ctrl.is_drive_active());

    h.ctrl.tick(t0 + FOB_BOOT_DELAY_MS - 1);
    assert_eq!(h.ctrl.outputs().active_button, None);

    // At +200 ms: Unlock pulses HIGH for exactly 250 ms.
    h.ctrl.tick(t0 + FOB_BOOT_DELAY_MS);
    assert_eq!(
        h.ctrl.outputs(),
        Outputs {
            fob_pwr: true,
            active_button: Some(Button::Unlock)
        }
    );
    h.ctrl.tick(t0 + FOB_BOOT_DELAY_MS + PULSE_MS - 1);
    assert_eq!(h.ctrl.outputs().active_button, Some(Button::Unlock));

    // At +450 ms: relay releases, fob stays powered for 15 min drive session.
    h.ctrl.tick(t0 + FOB_BOOT_DELAY_MS + PULSE_MS);
    assert_eq!(
        h.ctrl.outputs(),
        Outputs {
            fob_pwr: true,
            active_button: None
        }
    );
    assert!(!h.ctrl.is_busy());
    assert!(h.ctrl.is_drive_active());

    // PING at +10 min refreshes the 15 min timeout.
    let t_ping = t0 + 600_000;
    assert_eq!(h.send(Opcode::Ping, &[], t_ping), StatusCode::Ok);
    let default_ms = (DEFAULT_DRIVE_TIMEOUT_S as u64) * 1_000;
    h.ctrl.tick(t0 + default_ms + 1_000);
    assert!(h.ctrl.outputs().fob_pwr);
    h.ctrl.tick(t_ping + default_ms - 1);
    assert!(h.ctrl.outputs().fob_pwr);
    assert_eq!(h.ctrl.fob_rem_s(t_ping + default_ms - 1), 1);

    // Expires cleanly at t_ping + 15 min.
    h.ctrl.tick(t_ping + default_ms);
    assert_eq!(h.ctrl.outputs(), Outputs::SAFE_OFF);
    assert!(!h.ctrl.is_drive_active());
    assert_eq!(h.ctrl.fob_rem_s(t_ping + default_ms), 0);
    assert_eq!(h.ctrl.next_deadline_ms(), None);

    // PING when off must NEVER power on the fob.
    assert_eq!(
        h.send(Opcode::Ping, &[], t_ping + default_ms + 100),
        StatusCode::Ok
    );
    assert_eq!(h.ctrl.outputs(), Outputs::SAFE_OFF);
}

#[test]
fn lock_cuts_fob_power_1500ms_after_pulse_and_cancels_drive_session() {
    let mut h = Harness::new();
    assert_eq!(h.send(Opcode::FobPower, &[1], 0), StatusCode::Ok);
    assert!(h.ctrl.is_drive_active());

    // Already powered for 1000 ms (>= 200 ms), so LOCK starts pulsing immediately.
    let t_lock = 1_000;
    assert_eq!(h.send(Opcode::Lock, &[], t_lock), StatusCode::Ok);
    assert!(!h.ctrl.is_drive_active());
    assert_eq!(
        h.ctrl.outputs(),
        Outputs {
            fob_pwr: true,
            active_button: Some(Button::Lock)
        }
    );

    h.ctrl.tick(t_lock + PULSE_MS);
    assert_eq!(
        h.ctrl.outputs(),
        Outputs {
            fob_pwr: true,
            active_button: None
        }
    );
    assert!(!h.ctrl.is_busy());

    h.ctrl.tick(t_lock + PULSE_MS + POST_PULSE_HOLD_MS - 1);
    assert!(h.ctrl.outputs().fob_pwr);

    h.ctrl.tick(t_lock + PULSE_MS + POST_PULSE_HOLD_MS);
    assert_eq!(h.ctrl.outputs(), Outputs::SAFE_OFF);
}

#[test]
fn partial_boot_delay_after_fob_power_on_is_respected() {
    let mut h = Harness::new();
    assert_eq!(h.send(Opcode::FobPower, &[1], 100), StatusCode::Ok);
    // Only 50 ms elapsed -> must wait remaining 150 ms until t = 300.
    assert_eq!(h.send(Opcode::Unlock, &[], 150), StatusCode::Ok);
    assert_eq!(h.ctrl.outputs().active_button, None);
    h.ctrl.tick(299);
    assert_eq!(h.ctrl.outputs().active_button, None);
    h.ctrl.tick(300);
    assert_eq!(h.ctrl.outputs().active_button, Some(Button::Unlock));
}

#[test]
fn all_four_double_pulse_buttons_exact_timing_and_auto_power_off() {
    let cases = [
        (Opcode::LeftSlide, Button::LeftSlide),
        (Opcode::RightSlide, Button::RightSlide),
        (Opcode::Liftgate, Button::Liftgate),
        (Opcode::RemoteStart, Button::RemoteStart),
    ];

    for (opcode, expected_btn) in cases {
        let mut h = Harness::new();
        assert_eq!(h.send(opcode, &[], 0), StatusCode::Ok);
        assert!(!h.ctrl.is_drive_active());

        // Boot wait [0, 200)
        h.ctrl.tick(FOB_BOOT_DELAY_MS - 1);
        assert_eq!(
            h.ctrl.outputs(),
            Outputs {
                fob_pwr: true,
                active_button: None
            }
        );

        // Pulse 1 [200, 450)
        let p1 = FOB_BOOT_DELAY_MS;
        h.ctrl.tick(p1);
        assert_eq!(h.ctrl.outputs().active_button, Some(expected_btn));
        h.ctrl.tick(p1 + PULSE_MS - 1);
        assert_eq!(h.ctrl.outputs().active_button, Some(expected_btn));

        // Gap [450, 750)
        let gap = p1 + PULSE_MS;
        h.ctrl.tick(gap);
        assert_eq!(h.ctrl.outputs().active_button, None);
        assert!(h.ctrl.is_busy());
        h.ctrl.tick(gap + PULSE_GAP_MS - 1);
        assert_eq!(h.ctrl.outputs().active_button, None);

        // Pulse 2 [750, 1000)
        let p2 = gap + PULSE_GAP_MS;
        h.ctrl.tick(p2);
        assert_eq!(h.ctrl.outputs().active_button, Some(expected_btn));
        h.ctrl.tick(p2 + PULSE_MS - 1);
        assert_eq!(h.ctrl.outputs().active_button, Some(expected_btn));

        // Post-pulse hold [1000, 2500), then OFF (no drive session).
        let end = p2 + PULSE_MS;
        h.ctrl.tick(end);
        assert_eq!(
            h.ctrl.outputs(),
            Outputs {
                fob_pwr: true,
                active_button: None
            }
        );
        assert!(!h.ctrl.is_busy());
        h.ctrl.tick(end + POST_PULSE_HOLD_MS - 1);
        assert!(h.ctrl.outputs().fob_pwr);
        h.ctrl.tick(end + POST_PULSE_HOLD_MS);
        assert_eq!(h.ctrl.outputs(), Outputs::SAFE_OFF);
    }
}

#[test]
fn mutual_exclusion_and_emergency_fob_power_off() {
    let mut h = Harness::new();
    assert_eq!(h.send(Opcode::Liftgate, &[], 0), StatusCode::Ok);

    // Rejected during boot wait, pulse 1, and gap; active button never changes.
    assert_eq!(h.send(Opcode::Unlock, &[], 50), StatusCode::ErrBusy);
    assert_eq!(h.ctrl.outputs().active_button, None);

    assert_eq!(h.send(Opcode::Lock, &[], 250), StatusCode::ErrBusy);
    assert_eq!(h.ctrl.outputs().active_button, Some(Button::Liftgate));

    assert_eq!(h.send(Opcode::RemoteStart, &[], 500), StatusCode::ErrBusy);
    assert_eq!(h.ctrl.outputs().active_button, None);

    // FOB_POWER(0) during pulse 2 immediately kills both relay and FOB_EN.
    h.ctrl.tick(800);
    assert_eq!(h.ctrl.outputs().active_button, Some(Button::Liftgate));
    assert_eq!(h.send(Opcode::FobPower, &[0], 800), StatusCode::Ok);
    assert_eq!(h.ctrl.outputs(), Outputs::SAFE_OFF);
    assert!(!h.ctrl.is_busy());
}

#[test]
fn lvd_three_sample_trip_and_strict_12100mv_hysteresis() {
    let mut h = Harness::new();
    assert_eq!(h.send(Opcode::Unlock, &[], 0), StatusCode::Ok);
    h.ctrl.tick(250);
    assert_eq!(h.ctrl.outputs().active_button, Some(Button::Unlock));

    // Two low samples followed by 11,800 mV (not strictly below) reset streak.
    assert!(!h.ctrl.record_vbat_mv(11_799, 260).lvd_changed);
    assert!(!h.ctrl.record_vbat_mv(8_500, 270).lvd_changed); // cranking dip
    assert!(!h.ctrl.record_vbat_mv(11_800, 280).lvd_changed);
    assert_eq!(h.ctrl.lvd().low_streak(), 0);
    assert!(h.ctrl.outputs().fob_pwr);

    // Three consecutive samples < 11,800 mV immediately trip LVD & kill mid-pulse.
    assert!(!h.ctrl.record_vbat_mv(11_799, 290).lvd_changed);
    assert!(!h.ctrl.record_vbat_mv(11_750, 300).lvd_changed);
    let trip = h.ctrl.record_vbat_mv(11_799, 310);
    assert!(trip.lvd_changed);
    assert!(trip.outputs_changed);
    assert!(h.ctrl.is_lvd_locked());
    assert_eq!(h.ctrl.outputs(), Outputs::SAFE_OFF);
    assert!(!h.ctrl.is_drive_active());
    assert_eq!(h.ctrl.adv_interval_units(), ADV_INTERVAL_LVD_UNITS);
    assert_eq!(
        h.ctrl.lvd().sample_interval_ms(),
        VBAT_SAMPLE_INTERVAL_LVD_MS
    );

    // Powering/button commands rejected; PING, FOB_POWER(0), SET_CONFIG allowed.
    assert_eq!(h.send(Opcode::Unlock, &[], 400), StatusCode::ErrLvdLockout);
    assert_eq!(
        h.send(Opcode::FobPower, &[1], 410),
        StatusCode::ErrLvdLockout
    );
    assert_eq!(h.send(Opcode::Ping, &[], 420), StatusCode::Ok);
    assert_eq!(h.send(Opcode::FobPower, &[0], 430), StatusCode::Ok);
    assert_eq!(h.ctrl.outputs(), Outputs::SAFE_OFF);

    // Stays locked at 12,099 and exactly 12,100 mV; clears strictly above 12,100.
    assert!(!h.ctrl.record_vbat_mv(12_099, 500).lvd_changed);
    assert!(h.ctrl.is_lvd_locked());
    assert!(!h.ctrl.record_vbat_mv(12_100, 600).lvd_changed);
    assert!(h.ctrl.is_lvd_locked());
    assert!(h.ctrl.record_vbat_mv(12_101, 700).lvd_changed);
    assert!(!h.ctrl.is_lvd_locked());
    // Clearing LVD must NOT auto-power the fob without a new authenticated command.
    assert_eq!(h.ctrl.outputs(), Outputs::SAFE_OFF);
    assert_eq!(h.ctrl.adv_interval_units(), ADV_INTERVAL_NORMAL_UNITS);
    assert_eq!(
        h.ctrl.lvd().sample_interval_ms(),
        VBAT_SAMPLE_INTERVAL_NORMAL_MS
    );
    assert_eq!(h.send(Opcode::Unlock, &[], 800), StatusCode::Ok);
}

#[test]
fn set_config_and_invalid_payload_validation() {
    let mut h = Harness::new();
    // Invalid FOB_POWER value and length.
    assert_eq!(
        h.send(Opcode::FobPower, &[2], 0),
        StatusCode::ErrInvalidPayload
    );
    assert_eq!(
        h.send(Opcode::FobPower, &[], 0),
        StatusCode::ErrInvalidPayload
    );
    // Unexpected payload on UNLOCK.
    assert_eq!(
        h.send(Opcode::Unlock, &[0], 0),
        StatusCode::ErrInvalidPayload
    );
    // Unknown opcode still rotates nonce and returns ErrUnknownOpcode.
    let nonce = h.ctrl.challenge(SLOT0).unwrap().nonce;
    let frame = sign(&TEST_PSK, &nonce, 0x7F, h.counter, &[0u8; 16]);
    h.counter += 1;
    let out = h
        .ctrl
        .handle_command(SLOT0, &frame, 0, || Some(nonce_from_seed(999)));
    assert_eq!(out.status, StatusCode::ErrUnknownOpcode);
    assert!(out.challenge_rotated);

    // Out-of-range SET_CONFIG leaves defaults untouched.
    let bad_timeout = [29u16.to_le_bytes(), 11_800u16.to_le_bytes()].concat();
    assert_eq!(
        h.send(Opcode::SetConfig, &bad_timeout, 10),
        StatusCode::ErrInvalidPayload
    );
    let bad_lvd = [900u16.to_le_bytes(), 10_499u16.to_le_bytes()].concat();
    assert_eq!(
        h.send(Opcode::SetConfig, &bad_lvd, 20),
        StatusCode::ErrInvalidPayload
    );
    assert_eq!(h.ctrl.config(), RuntimeConfig::default());

    // Valid SET_CONFIG updates timeout and LVD threshold.
    let good = [60u16.to_le_bytes(), 12_000u16.to_le_bytes()].concat();
    assert_eq!(h.send(Opcode::SetConfig, &good, 30), StatusCode::Ok);
    assert_eq!(h.ctrl.config().drive_timeout_s, 60);
    assert_eq!(h.ctrl.lvd().threshold_mv(), 12_000);
    assert_eq!(h.ctrl.lvd().clear_threshold_mv(), 12_300);

    // Verify default LvdMonitor matches 11,800 / 12,100.
    let m = LvdMonitor::default();
    assert_eq!(m.threshold_mv(), DEFAULT_LVD_MV);
    assert_eq!(m.clear_threshold_mv(), 12_100);
}

#[test]
fn saadc_divider_math_and_median5() {
    assert_eq!(median5([4000, -5, 1626, 1628, 1625]), 1626);
    assert_eq!(median5([5, 4, 3, 2, 1]), 3);

    // Negative offset noise and zero clamp to 0 even with diode offset.
    assert_eq!(raw_saadc_to_vbat_mv(-12, 250), 0);
    assert_eq!(raw_saadc_to_vbat_mv(0, 250), 0);

    // 12.600 V -> V_adc = 12.6 * 180 / 2380 = 0.952941 V -> raw = 1626.35
    // 1626 * 2400 * 2380 / (4096 * 180) = 12597.26 -> 12597 mV
    assert_eq!(raw_saadc_to_vbat_mv(1626, 0), 12_597);
    assert_eq!(raw_saadc_to_vbat_mv(1626, 250), 12_847);

    // 11.800 V -> raw = 1523.09 -> 1523 -> 11799 mV, 1524 -> 11807 mV
    assert_eq!(raw_saadc_to_vbat_mv(1523, 0), 11_799);
    assert_eq!(raw_saadc_to_vbat_mv(1524, 0), 11_807);

    // Full scale (4095) and over-range clamp: 4095 * 2400 * 2380 / (4096 * 180) = 31726 mV.
    assert_eq!(raw_saadc_to_vbat_mv(4095, 0), 31_726);
    assert_eq!(raw_saadc_to_vbat_mv(5000, 0), 31_726);

    // Spike-immune burst conversion.
    assert_eq!(samples_to_vbat_mv([0, 1626, 4095, 1627, 1625], 0), 12_597);
}

#[test]
fn multi_session_four_concurrent_independent_nonces_and_counters() {
    assert_eq!(MAX_SESSIONS, 4);
    for i in 0..MAX_SESSIONS {
        assert_eq!(SessionSlot::new(i).unwrap().index(), i);
    }
    assert_eq!(SessionSlot::new(MAX_SESSIONS), None);
    assert_eq!(SessionSlot::new(usize::MAX), None);

    let mut ctrl = Controller::new(Some(TEST_PSK));
    assert_eq!(ctrl.active_sessions(), 0);

    for (i, &expected) in SessionSlot::ALL.iter().enumerate() {
        let slot = ctrl.allocate_slot().expect("free slot");
        assert_eq!(slot, expected);
        ctrl.on_connect(slot, Some(nonce_from_seed(100 + i as u64)));
        assert!(ctrl.is_connected(slot));
    }
    assert_eq!(ctrl.active_sessions(), MAX_SESSIONS);
    assert_eq!(ctrl.allocate_slot(), None);

    // Advance each slot to a completely different counter (slot 0 jumps to 500
    // while slot 1 still succeeds with counter 1).
    let counters = [500u32, 1, 42, 10_000];
    for (i, &slot) in SessionSlot::ALL.iter().enumerate() {
        let nonce = ctrl.challenge(slot).unwrap().nonce;
        assert_eq!(nonce, nonce_from_seed(100 + i as u64));
        let frame = sign(&TEST_PSK, &nonce, Opcode::Ping as u8, counters[i], &[]);
        let next = nonce_from_seed(200 + i as u64);
        let out = ctrl.handle_command(slot, &frame, 10, || Some(next));
        assert_eq!(out.status, StatusCode::Ok);
        assert!(out.challenge_rotated);
        // Idle PING does not change shared hardware state.
        assert!(!out.shared_status_changed);
    }

    // Verify each slot kept its own rotated nonce, min_counter, and replay floor.
    for (i, &slot) in SessionSlot::ALL.iter().enumerate() {
        let ch = ctrl.challenge(slot).unwrap();
        assert_eq!(ch.nonce, nonce_from_seed(200 + i as u64));
        assert_eq!(ch.min_counter, counters[i] + 1);
        assert_eq!(ctrl.last_counter(slot), counters[i]);

        let stale = sign(&TEST_PSK, &ch.nonce, Opcode::Ping as u8, counters[i], &[]);
        let res = ctrl.handle_command(slot, &stale, 20, || panic!("must not consume rng"));
        assert_eq!(res.status, StatusCode::ErrReplay);
        assert!(!res.challenge_rotated);
        assert_eq!(ctrl.challenge(slot).unwrap().nonce, ch.nonce);
    }
}

#[test]
fn multi_session_no_cross_phone_nonce_stomping_and_cross_slot_mac_rejected() {
    let [phone_a, phone_b, watch_a, _] = SessionSlot::ALL;
    let mut ctrl = Controller::new(Some(TEST_PSK));

    // Phone A connects and signs a command before Phone B joins.
    ctrl.on_connect(phone_a, Some(nonce_from_seed(0xA1)));
    let ch_a = ctrl.challenge(phone_a).unwrap();
    let pending_a = sign(
        &TEST_PSK,
        &ch_a.nonce,
        Opcode::Unlock as u8,
        ch_a.min_counter,
        &[],
    );

    // Phone B connects, sends a command with a high counter, and Watch A connects
    // and disconnects; none of this may invalidate Phone A's pending challenge.
    ctrl.on_connect(phone_b, Some(nonce_from_seed(0xB1)));
    let ch_b = ctrl.challenge(phone_b).unwrap();
    let ping_b = sign(&TEST_PSK, &ch_b.nonce, Opcode::Ping as u8, 999, &[]);
    let out_b = ctrl.handle_command(phone_b, &ping_b, 50, || Some(nonce_from_seed(0xB2)));
    assert_eq!(out_b.status, StatusCode::Ok);

    ctrl.on_connect(watch_a, Some(nonce_from_seed(0xC1)));
    ctrl.on_disconnect(watch_a);

    assert_eq!(ctrl.challenge(phone_a), Some(ch_a));

    // Submitting Phone A's valid signed frame on Phone B's slot is rejected with
    // ErrBadMac without rotating either nonce or tainting Phone A's last_status.
    let cross = ctrl.handle_command(phone_b, &pending_a, 60, || panic!("must not consume rng"));
    assert_eq!(cross.status, StatusCode::ErrBadMac);
    assert!(!cross.challenge_rotated);
    assert!(!cross.shared_status_changed);
    assert_eq!(ctrl.outputs(), Outputs::SAFE_OFF);
    assert_eq!(
        ctrl.challenge(phone_b).unwrap().nonce,
        nonce_from_seed(0xB2)
    );
    assert_eq!(ctrl.last_counter(phone_b), 999);
    assert_eq!(ctrl.last_status(phone_b), StatusCode::ErrBadMac);
    assert_eq!(ctrl.last_status(phone_a), StatusCode::Ok);
    assert_eq!(ctrl.challenge(phone_a), Some(ch_a));

    // Phone A's originally signed frame still succeeds on Phone A's slot.
    let out_a = ctrl.handle_command(phone_a, &pending_a, 70, || Some(nonce_from_seed(0xA2)));
    assert_eq!(out_a.status, StatusCode::Ok);
    assert!(out_a.challenge_rotated);
    assert!(out_a.shared_status_changed);
    assert!(ctrl.is_drive_active());
    assert_eq!(
        ctrl.challenge(phone_a).unwrap().nonce,
        nonce_from_seed(0xA2)
    );
    assert_eq!(ctrl.challenge(phone_a).unwrap().min_counter, 2);
    assert_eq!(
        ctrl.challenge(phone_b).unwrap().nonce,
        nonce_from_seed(0xB2)
    );
}

#[test]
fn multi_session_slot_release_reconnect_and_rssi_isolation() {
    let [s0, s1, s2, s3] = SessionSlot::ALL;
    let mut ctrl = Controller::new(Some(TEST_PSK));

    // RSSI updates on an inactive slot are ignored.
    ctrl.set_rssi(s0, Some(-40));
    assert_eq!(ctrl.strongest_rssi(), RSSI_UNAVAILABLE);

    for (i, &slot) in SessionSlot::ALL.iter().enumerate() {
        ctrl.on_connect(slot, Some(nonce_from_seed(10 + i as u64)));
    }
    ctrl.set_rssi(s0, Some(-75));
    ctrl.set_rssi(s1, Some(-52));
    ctrl.set_rssi(s2, None); // 127 sentinel must not beat -52
    ctrl.set_rssi(s3, Some(-88));
    assert_eq!(ctrl.strongest_rssi(), -52);
    assert_eq!(ctrl.status_frame(0).last_rssi, -52);
    assert_eq!(ctrl.status_frame_for(s0, 0).last_rssi, -75);
    assert_eq!(ctrl.status_frame_for(s1, 0).last_rssi, -52);
    assert_eq!(ctrl.status_frame_for(s2, 0).last_rssi, RSSI_UNAVAILABLE);
    assert_eq!(ctrl.status_frame_for(s3, 0).last_rssi, -88);

    // Slot 1 starts a drive session and advances its counter to 7, then fails a
    // malformed command so its per-slot last_status is non-OK.
    let unlock_s1 = sign(
        &TEST_PSK,
        &nonce_from_seed(11),
        Opcode::Unlock as u8,
        7,
        &[],
    );
    assert_eq!(
        ctrl.handle_command(s1, &unlock_s1, 100, || Some(nonce_from_seed(21)))
            .status,
        StatusCode::Ok
    );
    let stale_s1 = sign(&TEST_PSK, &nonce_from_seed(21), Opcode::Ping as u8, 8, &[]);
    assert_eq!(
        ctrl.handle_command(s1, &[0u8; 5], 110, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrMalformed
    );
    assert_eq!(ctrl.last_status(s1), StatusCode::ErrMalformed);
    assert_eq!(ctrl.last_status(s0), StatusCode::Ok);

    // Disconnecting slot 1 preserves the drive session and all other slots.
    ctrl.on_disconnect(s1);
    assert!(!ctrl.is_connected(s1));
    assert_eq!(ctrl.active_sessions(), 3);
    assert_eq!(ctrl.allocate_slot(), Some(s1));
    assert!(ctrl.challenge(s1).is_none());
    assert!(ctrl.is_drive_active());
    assert!(ctrl.outputs().fob_pwr);
    assert_eq!(ctrl.strongest_rssi(), -75);
    assert_eq!(ctrl.challenge(s0).unwrap().nonce, nonce_from_seed(10));
    assert_eq!(ctrl.challenge(s2).unwrap().nonce, nonce_from_seed(12));
    assert_eq!(ctrl.challenge(s3).unwrap().nonce, nonce_from_seed(13));
    assert_eq!(
        ctrl.handle_command(s1, &stale_s1, 120, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrInternal
    );

    // Reconnecting slot 1 issues a fresh nonce, resets last_status/RSSI, keeps
    // min_counter monotonic (8), and rejects the pre-disconnect signed frame.
    ctrl.on_connect(s1, Some(nonce_from_seed(31)));
    assert_eq!(ctrl.active_sessions(), MAX_SESSIONS);
    assert_eq!(ctrl.allocate_slot(), None);
    let ch1 = ctrl.challenge(s1).unwrap();
    assert_eq!(ch1.nonce, nonce_from_seed(31));
    assert_eq!(ch1.min_counter, 8);
    assert_eq!(
        ctrl.status_frame_for(s1, 130).last_status,
        StatusCode::Ok as u8
    );
    assert_eq!(ctrl.status_frame_for(s1, 130).last_rssi, RSSI_UNAVAILABLE);
    assert_eq!(
        ctrl.handle_command(s1, &stale_s1, 130, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrBadMac
    );
    let fresh_s1 = sign(&TEST_PSK, &ch1.nonce, Opcode::Ping as u8, 8, &[]);
    let ping_out = ctrl.handle_command(s1, &fresh_s1, 5_000, || Some(nonce_from_seed(32)));
    assert_eq!(ping_out.status, StatusCode::Ok);
    assert!(ping_out.shared_status_changed); // drive deadline refreshed + pulse finished

    // Disconnecting all remaining slots restores RSSI_UNAVAILABLE.
    for slot in SessionSlot::ALL {
        ctrl.on_disconnect(slot);
    }
    assert_eq!(ctrl.active_sessions(), 0);
    assert_eq!(ctrl.strongest_rssi(), RSSI_UNAVAILABLE);
}

#[test]
fn multi_session_shared_relay_mutual_exclusion_and_status_isolation() {
    let [phone_a, phone_b, watch_a, _] = SessionSlot::ALL;
    let mut ctrl = Controller::new(Some(TEST_PSK));
    ctrl.on_connect(phone_a, Some(nonce_from_seed(1)));
    ctrl.on_connect(phone_b, Some(nonce_from_seed(2)));
    ctrl.on_connect(watch_a, Some(nonce_from_seed(3)));

    // Phone A starts a Liftgate double-pulse.
    let lift_a = sign(
        &TEST_PSK,
        &nonce_from_seed(1),
        Opcode::Liftgate as u8,
        1,
        &[],
    );
    let out_a = ctrl.handle_command(phone_a, &lift_a, 0, || Some(nonce_from_seed(11)));
    assert_eq!(out_a.status, StatusCode::Ok);
    assert!(out_a.shared_status_changed);

    // Advance into pulse 1 (t = 250 ms).
    assert!(ctrl.tick(250));
    assert_eq!(ctrl.outputs().active_button, Some(Button::Liftgate));

    // Phone B attempts LOCK mid-pulse -> ErrBusy, Phone B's nonce rotates and
    // counter commits, shared state unchanged, Phone A's pulse & status intact.
    let lock_b = sign(&TEST_PSK, &nonce_from_seed(2), Opcode::Lock as u8, 1, &[]);
    let out_b = ctrl.handle_command(phone_b, &lock_b, 260, || Some(nonce_from_seed(12)));
    assert_eq!(out_b.status, StatusCode::ErrBusy);
    assert!(out_b.challenge_rotated);
    assert!(!out_b.outputs_changed);
    assert!(!out_b.shared_status_changed);
    assert_eq!(ctrl.outputs().active_button, Some(Button::Liftgate));
    assert_eq!(ctrl.challenge(phone_b).unwrap().nonce, nonce_from_seed(12));
    assert_eq!(ctrl.challenge(phone_b).unwrap().min_counter, 2);
    assert_eq!(
        ctrl.status_frame_for(phone_a, 260).last_status,
        StatusCode::Ok as u8
    );
    assert_eq!(
        ctrl.status_frame_for(phone_b, 260).last_status,
        StatusCode::ErrBusy as u8
    );
    assert_eq!(
        ctrl.status_frame_for(watch_a, 260).last_status,
        StatusCode::Ok as u8
    );
    assert!(ctrl.status_frame_for(watch_a, 260).flags.busy);

    // Replaying Phone B's rejected LOCK after the pulse finishes still fails
    // (and reports shared_status_changed because tick() completed the pulse).
    let replay_b = ctrl.handle_command(phone_b, &lock_b, 3_000, || panic!("must not consume rng"));
    assert_eq!(replay_b.status, StatusCode::ErrBadMac);
    assert!(replay_b.shared_status_changed);
    assert_eq!(ctrl.outputs(), Outputs::SAFE_OFF);
    assert_eq!(ctrl.last_status(phone_a), StatusCode::Ok);
}

#[test]
fn multi_session_emergency_fob_power_off_from_any_slot_and_fault_isolation() {
    for &killer in &SessionSlot::ALL {
        let starter = SessionSlot::ALL[(killer.index() + 1) % MAX_SESSIONS];
        let mut ctrl = Controller::new(Some(TEST_PSK));
        for (i, &slot) in SessionSlot::ALL.iter().enumerate() {
            ctrl.on_connect(slot, Some(nonce_from_seed(50 + i as u64)));
        }

        let start_nonce = ctrl.challenge(starter).unwrap().nonce;
        let unlock = sign(&TEST_PSK, &start_nonce, Opcode::Unlock as u8, 1, &[]);
        assert_eq!(
            ctrl.handle_command(starter, &unlock, 0, || Some(nonce_from_seed(60)))
                .status,
            StatusCode::Ok
        );
        ctrl.tick(FOB_BOOT_DELAY_MS + 10);
        assert_eq!(ctrl.outputs().active_button, Some(Button::Unlock));
        assert!(ctrl.is_drive_active());

        let kill_nonce = ctrl.challenge(killer).unwrap().nonce;
        let kill = sign(&TEST_PSK, &kill_nonce, Opcode::FobPower as u8, 1, &[0]);
        let out = ctrl.handle_command(killer, &kill, FOB_BOOT_DELAY_MS + 20, || {
            Some(nonce_from_seed(70))
        });
        assert_eq!(out.status, StatusCode::Ok);
        assert!(out.outputs_changed);
        assert!(out.shared_status_changed);
        assert_eq!(ctrl.outputs(), Outputs::SAFE_OFF);
        assert!(!ctrl.is_busy());
        assert!(!ctrl.is_drive_active());

        for &slot in &SessionSlot::ALL {
            let st = ctrl.status_frame_for(slot, FOB_BOOT_DELAY_MS + 20);
            assert_eq!(st.flags.to_u8(), 0);
            assert_eq!(st.fob_rem_s, 0);
        }
    }

    // TRNG failure on slot 1 invalidates only slot 1; slot 0 remains usable.
    let [s0, s1, _, _] = SessionSlot::ALL;
    let mut ctrl = Controller::new(Some(TEST_PSK));
    ctrl.on_connect(s0, Some(nonce_from_seed(1)));
    ctrl.on_connect(s1, Some(nonce_from_seed(2)));
    let f1 = sign(&TEST_PSK, &nonce_from_seed(2), Opcode::Unlock as u8, 1, &[]);
    let fail = ctrl.handle_command(s1, &f1, 0, || None);
    assert_eq!(fail.status, StatusCode::ErrInternal);
    assert!(ctrl.challenge(s1).is_none());
    assert_eq!(ctrl.challenge(s0).unwrap().nonce, nonce_from_seed(1));

    let f0 = sign(&TEST_PSK, &nonce_from_seed(1), Opcode::Unlock as u8, 1, &[]);
    assert_eq!(
        ctrl.handle_command(s0, &f0, 10, || Some(nonce_from_seed(3)))
            .status,
        StatusCode::Ok
    );

    // Shared LVD lockout kills the fob and blocks every active slot.
    ctrl.on_connect(s1, Some(nonce_from_seed(4)));
    ctrl.record_vbat_mv(11_700, 20);
    ctrl.record_vbat_mv(11_700, 30);
    assert!(ctrl.record_vbat_mv(11_700, 40).lvd_changed);
    assert_eq!(ctrl.outputs(), Outputs::SAFE_OFF);
    for (slot, next_seed) in [(s0, 5u64), (s1, 6u64)] {
        let ch = ctrl.challenge(slot).unwrap();
        let u = sign(
            &TEST_PSK,
            &ch.nonce,
            Opcode::Unlock as u8,
            ch.min_counter,
            &[],
        );
        assert_eq!(
            ctrl.handle_command(slot, &u, 50, || Some(nonce_from_seed(next_seed)))
                .status,
            StatusCode::ErrLvdLockout
        );
        assert!(ctrl.status_frame_for(slot, 50).flags.lvd);
    }
}
