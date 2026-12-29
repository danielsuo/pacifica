use pacifica_core::adc::{
    median5, raw_saadc_to_vbat_mv, samples_to_vbat_mv, LvdMonitor, VBAT_SAMPLE_INTERVAL_LVD_MS,
    VBAT_SAMPLE_INTERVAL_NORMAL_MS,
};
use pacifica_core::controller::{
    Button, Controller, Outputs, ADV_INTERVAL_LVD_UNITS, ADV_INTERVAL_NORMAL_UNITS,
    FOB_BOOT_DELAY_MS, POST_PULSE_HOLD_MS, PULSE_GAP_MS, PULSE_MS,
};
use pacifica_core::protocol::{
    compute_mac_trunc, encode_command, verify_envelope, ChallengeFrame, Command, Opcode,
    RuntimeConfig, StatusCode, StatusFlags, StatusFrame, DEFAULT_DRIVE_TIMEOUT_S, DEFAULT_LVD_MV,
    MAX_COMMAND_LEN, NONCE_LEN, PSK_LEN, RSSI_UNAVAILABLE, SERVICE_UUID_LE,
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

struct Harness {
    ctrl: Controller,
    counter: u32,
    nonce_seed: u64,
}

impl Harness {
    fn new() -> Self {
        let mut ctrl = Controller::new(Some(TEST_PSK));
        ctrl.on_connect(Some(nonce_from_seed(1)));
        Self {
            ctrl,
            counter: 1,
            nonce_seed: 2,
        }
    }

    fn send(&mut self, opcode: Opcode, payload: &[u8], now_ms: u64) -> StatusCode {
        let nonce = self.ctrl.challenge().expect("active nonce").nonce;
        let frame = sign(&TEST_PSK, &nonce, opcode as u8, self.counter, payload);
        self.counter += 1;
        let next = nonce_from_seed(self.nonce_seed);
        self.nonce_seed += 1;
        let out = self.ctrl.handle_command(&frame, now_ms, || Some(next));
        assert!(out.challenge_rotated);
        assert_eq!(self.ctrl.challenge().unwrap().nonce, next);
        assert_eq!(self.ctrl.challenge().unwrap().min_counter, self.counter);
        out.status
    }
}

#[test]
fn service_uuid_le_matches_canonical_uuid() {
    let doc: Value = serde_json::from_str(TEST_VECTORS_JSON).unwrap();
    let uuid_str = doc["uuids"]["service"].as_str().unwrap().replace('-', "");
    let mut be = decode_hex(&uuid_str);
    be.reverse();
    assert_eq!(be.as_slice(), &SERVICE_UUID_LE);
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
        ctrl.handle_command(&f0, 0, || Some(nonce_from_seed(2)))
            .status,
        StatusCode::ErrInternal
    );

    ctrl.on_connect(Some(nonce_from_seed(1)));

    // Short, long, and mismatched payload_len frames.
    assert_eq!(
        ctrl.handle_command(&[0u8; 22], 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrMalformed
    );
    assert_eq!(
        ctrl.handle_command(&[0u8; 40], 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrMalformed
    );
    let mut bad_len = f0.clone();
    bad_len[6] = 1;
    assert_eq!(
        ctrl.handle_command(&bad_len, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrMalformed
    );
    let mut bad_len_17 = vec![1u8; 39];
    bad_len_17[6] = 17;
    assert_eq!(
        ctrl.handle_command(&bad_len_17, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrMalformed
    );

    // Bad version.
    let mut bad_ver = f0.clone();
    bad_ver[0] = 2;
    assert_eq!(
        ctrl.handle_command(&bad_ver, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrBadVersion
    );

    // Flipping any single bit in the MAC or opcode fails without rotating nonce.
    let mut tampered = f0.clone();
    tampered[22] ^= 0x01;
    let res = ctrl.handle_command(&tampered, 0, || panic!("must not consume rng"));
    assert_eq!(res.status, StatusCode::ErrBadMac);
    assert!(!res.challenge_rotated);
    assert_eq!(ctrl.challenge().unwrap().nonce, nonce_from_seed(1));
    assert_eq!(ctrl.last_counter(), 0);

    // Wrong nonce and wrong PSK.
    let wrong_nonce = sign(&TEST_PSK, &nonce_from_seed(99), Opcode::Ping as u8, 1, &[]);
    assert_eq!(
        ctrl.handle_command(&wrong_nonce, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrBadMac
    );
    let wrong_psk = sign(&[0xAA; 32], &nonce_from_seed(1), Opcode::Ping as u8, 1, &[]);
    assert_eq!(
        ctrl.handle_command(&wrong_psk, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrBadMac
    );

    // Counter 0 is <= initial last_counter (0).
    let zero_ctr = sign(&TEST_PSK, &nonce_from_seed(1), Opcode::Ping as u8, 0, &[]);
    assert_eq!(
        ctrl.handle_command(&zero_ctr, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrReplay
    );

    // Accept counter = 10 -> rotates nonce to seed 2.
    let f10 = sign(&TEST_PSK, &nonce_from_seed(1), Opcode::Ping as u8, 10, &[]);
    let ok = ctrl.handle_command(&f10, 0, || Some(nonce_from_seed(2)));
    assert_eq!(ok.status, StatusCode::Ok);
    assert!(ok.challenge_rotated);
    assert_eq!(ctrl.challenge().unwrap().nonce, nonce_from_seed(2));
    assert_eq!(ctrl.challenge().unwrap().min_counter, 11);

    // Exact replay of f10 fails MAC (nonce rotated).
    assert_eq!(
        ctrl.handle_command(&f10, 0, || panic!("must not consume rng"))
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
            ctrl.handle_command(&fs, 0, || panic!("must not consume rng"))
                .status,
            StatusCode::ErrReplay
        );
    }

    // Reconnect rotates nonce; disconnect invalidates it.
    ctrl.on_disconnect();
    assert!(ctrl.challenge().is_none());
    ctrl.on_connect(Some(nonce_from_seed(3)));
    assert_eq!(ctrl.challenge().unwrap().nonce, nonce_from_seed(3));
    assert_eq!(ctrl.challenge().unwrap().min_counter, 11);

    // TRNG failure after auth invalidates nonce, advances counter, and fails closed.
    let f11 = sign(
        &TEST_PSK,
        &nonce_from_seed(3),
        Opcode::Unlock as u8,
        11,
        &[],
    );
    let fail = ctrl.handle_command(&f11, 0, || None);
    assert_eq!(fail.status, StatusCode::ErrInternal);
    assert_eq!(ctrl.outputs(), Outputs::SAFE_OFF);
    assert_eq!(ctrl.last_counter(), 11);
    assert!(ctrl.challenge().is_none());

    // Counter exhaustion at u32::MAX.
    ctrl.on_connect(Some(nonce_from_seed(4)));
    let fmax = sign(
        &TEST_PSK,
        &nonce_from_seed(4),
        Opcode::Ping as u8,
        u32::MAX,
        &[],
    );
    assert_eq!(
        ctrl.handle_command(&fmax, 0, || Some(nonce_from_seed(5)))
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
        ctrl.handle_command(&fmax2, 0, || panic!("must not consume rng"))
            .status,
        StatusCode::ErrReplay
    );
}

#[test]
fn unprovisioned_controller_fails_closed() {
    let mut ctrl = Controller::new(None);
    assert!(!ctrl.is_provisioned());
    ctrl.on_connect(Some(nonce_from_seed(1)));
    let frame = sign(
        &[0u8; 32],
        &nonce_from_seed(1),
        Opcode::Unlock as u8,
        1,
        &[],
    );
    let res = ctrl.handle_command(&frame, 0, || panic!("must not consume rng"));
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
    let nonce = h.ctrl.challenge().unwrap().nonce;
    let frame = sign(&TEST_PSK, &nonce, 0x7F, h.counter, &[0u8; 16]);
    h.counter += 1;
    let out = h
        .ctrl
        .handle_command(&frame, 0, || Some(nonce_from_seed(999)));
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
