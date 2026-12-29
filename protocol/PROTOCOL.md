# PacificaKey BLE Protocol Specification (v1)

Canonical wire contract shared by the Seeed XIAO `nRF52840` firmware (`firmware/`) and the iOS companion app (`ios/`). Machine-readable golden vectors live in [`test_vectors.json`](test_vectors.json).

All multi-byte integers are **little-endian (LE)**.

---

## 1. GAP & Advertising

- **Device Name:** `PacificaKey` (11 ASCII bytes)
- **Primary Advertising Packet (`ADV_IND`, 21 bytes ≤ 31 bytes):**
  - Flags (`0x01`): `0x06` (LE General Discoverable, BR/EDR Not Supported)
  - Complete List of 128-bit Service UUIDs (`0x07`): `7C4A0001-6B3E-4F92-9A1D-E5B8F021C300` (placed in primary `ADV_IND` so iOS CoreBluetooth background `bluetooth-central` scanning discovers it reliably)
  - Wire-order (LE) 128-bit UUID bytes: `00 c3 21 f0 b8 e5 1d 9a 92 4f 3e 6b 01 00 4a 7c`
- **Scan Response (`SCAN_RSP`, 13 bytes ≤ 31 bytes):**
  - Complete Local Name (`0x09`): `PacificaKey`
- **Advertising Interval (active whenever `< 4` centrals are connected):**
  - Normal: `1000 ms` (`1600 × 0.625 ms`), connectable scannable undirected
  - LVD lockout: `4000 ms` (`6400 × 0.625 ms`), connectable scannable undirected (lets the app read `lvd` status and `vbat_mv` while minimizing battery draw)
  - Advertising pauses automatically once all `4` peripheral connection slots are occupied and resumes immediately when any connection drops (§5.5).
- **Concurrent Connections:** Up to `4` simultaneous BLE centrals (`conn_count = 4`, `periph_role_count = 4`, `event_length = 6` / `7.5 ms` per link).
- **ATT MTU:** Command frames are `23..=39` bytes, so a single-packet write requires `ATT_MTU >= 42`. Firmware advertises/accepts `ATT_MTU = 256` (iOS CoreBluetooth automatically negotiates `>= 185`).

---

## 2. GATT Profile

All four UUIDs share the vendor-specific base `7C4Axxxx-6B3E-4F92-9A1D-E5B8F021C300`.

| Role | UUID | Properties | Length | Notes |
|---|---|---|---|---|
| **Service** | `7C4A0001-6B3E-4F92-9A1D-E5B8F021C300` | Primary | — | `PacificaKey` service |
| **Command** | `7C4A0002-6B3E-4F92-9A1D-E5B8F021C300` | `Write` (with response) | `23..=39 B` (variable) | Authenticated command frame |
| **Status** | `7C4A0003-6B3E-4F92-9A1D-E5B8F021C300` | `Read`, `Notify` | `16 B` (fixed) | Live power, LVD, voltage, RSSI, result |
| **Challenge** | `7C4A0004-6B3E-4F92-9A1D-E5B8F021C300` | `Read`, `Notify` | `12 B` (fixed) | Current `nonce` + `min_counter` |

---

## 3. Binary Frame Layouts

### 3.1 Command Frame (`7C4A0002`, `23..=39` bytes)

```text
[version:u8=1][opcode:u8][counter:u32 LE][payload_len:u8][payload:0..16B][hmac_trunc:16B]
```

| Offset | Size | Field | Type | Description |
|---:|---:|---|---|---|
| `0` | `1` | `version` | `u8` | Protocol version; MUST be `1` (`0x01`) |
| `1` | `1` | `opcode` | `u8` | Command opcode (§4) |
| `2` | `4` | `counter` | `u32 LE` | Strictly monotonic counter; MUST satisfy `counter > last_counter` (i.e. `counter >= min_counter`) |
| `6` | `1` | `payload_len` | `u8` | Payload byte length `N`, `0 <= N <= 16`; total frame length MUST equal `7 + N + 16` |
| `7` | `N` | `payload` | `[u8; N]` | Opcode-specific payload (§4) |
| `7 + N` | `16` | `hmac_trunc` | `[u8; 16]` | First 16 bytes of `HMAC-SHA256` (§5) |

### 3.2 Status Frame (`7C4A0003`, `16` bytes LE)

```text
[version:u8=1][flags:u8][vbat_mv:u16 LE][fob_rem_s:u16 LE][last_status:u8][last_rssi:i8][uptime_s:u32 LE][fw_major:u8][fw_minor:u8][fw_patch:u16 LE]
```

| Offset | Size | Field | Type | Description |
|---:|---:|---|---|---|
| `0` | `1` | `version` | `u8` | Protocol version (`1`) |
| `1` | `1` | `flags` | `u8` | Bitmask (below); bits `4..7` reserved (`0`, ignore on decode) |
| `2` | `2` | `vbat_mv` | `u16 LE` | Latest filtered 12 V battery reading in millivolts (`0` before first sample) |
| `4` | `2` | `fob_rem_s` | `u16 LE` | Remaining seconds (rounded up) before `FOB_EN` turns OFF; `0` when fob is OFF |
| `6` | `1` | `last_status` | `u8` | Result code of the most recent command (§6); `0x00` at boot |
| `7` | `1` | `last_rssi` | `i8` | Peripheral-measured connection RSSI in dBm (two's complement); `127` (`0x7F`) if unavailable |
| `8` | `4` | `uptime_s` | `u32 LE` | Seconds elapsed since firmware boot |
| `12` | `1` | `fw_major` | `u8` | Firmware major version |
| `13` | `1` | `fw_minor` | `u8` | Firmware minor version |
| `14` | `2` | `fw_patch` | `u16 LE` | Firmware patch version |

`flags` bitmask:

| Bit | Mask | Name | Meaning |
|---:|---:|---|---|
| `0` | `0x01` | `fob_pwr` | `FOB_EN` (`U3 TPS22919`) is currently asserted HIGH (`+3.0 V` to donor fob) |
| `1` | `0x02` | `lvd` | 12 V battery low-voltage lockout is active (`FOB_EN` forced LOW) |
| `2` | `0x04` | `drive_active` | Active drive session timer is keeping the fob powered |
| `3` | `0x08` | `busy` | Fob boot delay or button pulse sequence is currently executing |
| `4..7` | `0xF0` | reserved | Always `0` when encoded; receivers MUST ignore |

### 3.3 Challenge Frame (`7C4A0004`, `12` bytes LE)

```text
[nonce:8B][min_counter:u32 LE]
```

| Offset | Size | Field | Type | Description |
|---:|---:|---|---|---|
| `0` | `8` | `nonce` | `[u8; 8]` | Fresh 8-byte random challenge from hardware TRNG |
| `8` | `4` | `min_counter` | `u32 LE` | `last_counter.saturating_add(1)` (`1` initially after boot) |

---

## 4. Opcodes & Semantics

| Opcode | Name | Payload | Relay / Fob Action | Post-Action Fob Power |
|---:|---|---|---|---|
| `0x01` | `UNLOCK` | `0 B` | `K1` (`SW2`), `1× 250 ms` | Starts/refreshes drive session (`drive_timeout_s`) |
| `0x02` | `LOCK` | `0 B` | `K2` (`SW1`), `1× 250 ms` | Ends drive session; holds `FOB_EN` HIGH `1.5 s`, then cuts LOW |
| `0x03` | `LEFT_SLIDE` | `0 B` | `K5` (`SW6`), `2× 250 ms` (`300 ms` gap) | Refreshes drive session if active; else holds `1.5 s`, then cuts LOW |
| `0x04` | `RIGHT_SLIDE` | `0 B` | `K6` (`SW5`), `2× 250 ms` (`300 ms` gap) | Refreshes drive session if active; else holds `1.5 s`, then cuts LOW |
| `0x05` | `LIFTGATE` | `0 B` | `K3` (`SW4`), `2× 250 ms` (`300 ms` gap) | Refreshes drive session if active; else holds `1.5 s`, then cuts LOW |
| `0x06` | `REMOTE_START` | `0 B` | `K4` (`SW3`), `2× 250 ms` (`300 ms` gap) | Refreshes drive session if active; else holds `1.5 s`, then cuts LOW |
| `0x07` | `FOB_POWER` | `1 B`: `enable: u8` (`0x00` or `0x01`) | `0x01`: assert `FOB_EN` HIGH; `0x00`: release any relay & cut `FOB_EN` LOW immediately | `0x01` starts/refreshes drive session; `0x00` ends drive session |
| `0x08` | `SET_CONFIG` | `4 B`: `drive_timeout_s: u16 LE`, `lvd_mv: u16 LE` | Updates runtime config (ranges below) | Refreshes drive session if already active (never enables fob) |
| `0x09` | `PING` | `0 B` | No relay action (keepalive) | Refreshes drive session if already active (never enables fob) |

### Configuration Bounds & Defaults (`SET_CONFIG`)

- `drive_timeout_s`: `30..=7200` seconds (default `900` = `15 min`).
- `lvd_mv`: `10500..=13000` mV (default `11800` mV). LVD triggers after `3` consecutive periodic samples strictly below `lvd_mv`, and clears only when a sample is strictly above `lvd_mv + 300` mV (default `> 12100` mV).
- Out-of-range values or wrong payload lengths return `ERR_INVALID_PAYLOAD` (`0x06`) and leave existing config unchanged.

### Sequencing & Lockout Rules

- If a button command (`0x01..=0x06`) arrives while `FOB_EN` is LOW (or has been HIGH for less than `200 ms`), firmware asserts `FOB_EN = HIGH` and waits until at least `200 ms` (`>= 150 ms`) of stabilization has elapsed before pulsing the relay.
- Relays are strictly mutually exclusive: at most one of `K1..K6` is HIGH at any instant. Button commands received while `busy == 1` (boot delay, active pulse, or inter-pulse gap) are rejected with `ERR_BUSY` (`0x07`). A new button command is allowed during the `1.5 s` post-pulse hold (when `busy == 0` and the fob is already powered).
- During LVD lockout (`lvd == 1`), `0x01..=0x06` and `FOB_POWER(1)` are rejected with `ERR_LVD_LOCKOUT` (`0x08`). `FOB_POWER(0)`, `SET_CONFIG`, and `PING` remain accepted.
- Note: `FOB_POWER(0)` is always honored immediately, even while `busy == 1` (safe emergency kill).

---

## 5. Authentication, Replay Protection & Provisioning

### 5.1 MAC Computation

Given a shared 32-byte pre-shared key `psk_32B` and the current 8-byte `nonce_8B` from `Challenge`:

```text
mac_input  = nonce_8B || version || opcode || counter_le || payload_len || payload
hmac_trunc = HMAC-SHA256(psk_32B, mac_input)[0..16]
```

### 5.2 Verification Order (Firmware)

1. Check provisioning: if no PSK is provisioned, reject with `ERR_UNPROVISIONED` (`0x09`).
2. Check framing: `frame.len()` in `23..=39`, `payload_len <= 16`, and `frame.len() == 7 + payload_len + 16`; else `ERR_MALFORMED` (`0x01`).
3. Check `version == 1`; else `ERR_BAD_VERSION` (`0x02`).
4. Compute `HMAC-SHA256(psk_32B, mac_input)[0..16]` and compare against `frame[7 + N..]` in **constant time**; on mismatch (including wrong/stale nonce), reject with `ERR_BAD_MAC` (`0x03`).
5. Check replay: require `counter > last_counter` (and `last_counter < u32::MAX`); else reject with `ERR_REPLAY` (`0x04`).
6. **Commit anti-replay state:** set `last_counter = counter` and rotate `nonce` to a fresh 8-byte hardware-TRNG value (if TRNG fails, invalidate the active nonce and fail closed with `ERR_INTERNAL`). Committing on every authenticated command (even if step 7 returns `ERR_BUSY` or `ERR_LVD_LOCKOUT`) prevents replaying a captured frame later once the fob becomes idle or LVD clears.
7. Decode opcode/payload and execute (returning `OK`, `ERR_UNKNOWN_OPCODE`, `ERR_INVALID_PAYLOAD`, `ERR_BUSY`, or `ERR_LVD_LOCKOUT`).
8. Update and notify `Challenge` (whenever rotated) and `Status`.

Unauthenticated failures (steps 1–5) do **not** advance `last_counter` or rotate `nonce`, so an unauthenticated peer cannot desynchronize an in-flight client request. On every new BLE connection, firmware rotates `nonce` before serving commands.

### 5.3 Client Flow (iOS)

1. Connect to `PacificaKey`, discover service `7C4A0001-...` and all three characteristics.
2. Subscribe (`setNotifyValue(true)`) to `Status` and `Challenge`, and read both once.
3. Serialize outgoing commands (one in flight at a time). For each command:
   - Choose `counter = max(local_next_counter, challenge.min_counter)`.
   - Sign with the latest `challenge.nonce` and write to `Command` (with response).
   - Await the updated `Status` (for `last_status`) and `Challenge` (for the rotated `nonce` and `min_counter`).
   - If `ERR_BAD_MAC` or `ERR_REPLAY` occurs (e.g., stale cached challenge after reconnect), re-read `Challenge` and retry once.
4. While a drive session is active and the phone remains nearby, send `PING` periodically (e.g., every `60–120 s`) to keep the `15 min` drive timer refreshed.

### 5.4 PSK Format & QR Onboarding

- A PSK is `32` random bytes (`64` lowercase/uppercase hex characters), e.g. `openssl rand -hex 32`.
- QR codes may encode either the raw 64-character hex string or `pacificakey://psk?v=1&key=<64-hex>`.

### 5.5 Multi-Connection Semantics (Up to 4 Concurrent Centrals)

All v1 UUIDs, opcodes, and binary frame layouts (`23..=39 B` `Command`, `16 B` `Status`, `12 B` `Challenge`) are unchanged when multiple centrals (e.g., 2 iPhones + 2 Apple Watches) connect simultaneously:

- **Per-connection session table (`MAX_SESSIONS = 4`):** Each active BLE link occupies one slot (`0..4`) with its own rotating 8-byte `nonce`, monotonic `last_counter`, `last_status`, and `last_rssi`. Another central connecting, sending commands, failing authentication, or disconnecting never invalidates a peer's pending `nonce` or advances its `last_counter`. A frame signed against slot A's `nonce` is rejected on slot B with `ERR_BAD_MAC` (`0x03`).
- **Per-connection GATT reads & notifications:** `Challenge` and `Status` enable read authorization (`rd_auth = 1`), so both `Read` (at offset `0`; non-zero Read Blob offsets return `Invalid Offset` or `Attribute Not Long`) and `Notify` return the requesting connection's own `Challenge` (`nonce` + `min_counter`) and `Status` (`last_status` + `last_rssi`) rather than a shared attribute-table snapshot. `Command` is write-only (`NoAccess` on read); `Status` and `Challenge` are read/notify-only (`NoAccess` on write).
- **Slot release & reconnect:** Disconnecting a link invalidates that slot's `nonce`, clears its `last_rssi` (`127`) and `last_status` (`OK`), and frees the slot without disturbing other active links or an active drive session. The slot's `last_counter` remains monotonic across reconnects within a boot (advertised via `min_counter` on the fresh `Challenge`, matching `counter = max(local_next_counter, challenge.min_counter)` in §5.3).
- **Shared hardware state & `Status` fan-out:** All 4 slots share the single mutually exclusive fob/relay sequencer, `11.8 V` LVD monitor, runtime config, and drive-session timer. A button command from one slot while another slot's sequence is `busy` returns `ERR_BUSY` (`0x07`) to the requester (still committing that slot's counter and rotating its nonce); `FOB_POWER(0)` from any slot immediately kills any active relay and cuts `FOB_EN` LOW. Whenever a command or timer/SAADC event changes shared state, firmware notifies `Status` to every subscribed connection (each receiving its own `last_status` and `last_rssi`); commands that leave shared state unchanged (such as rejected commands or an idle `PING`) notify only the requesting slot so a peer's `ERR_BUSY` or `ERR_BAD_MAC` never clobbers another device's in-flight command result.
- **Periodic refresh:** While at least one connected central is subscribed to `Status`, firmware refreshes subscribed peers every `2 s` (reset after any broadcast fan-out); with `0` subscribers, the refresh timer is disabled so idle advertising stays at `1000 ms` (`4000 ms` in LVD).

---

## 6. Status Codes (`last_status`)

| Code | Name | Meaning |
|---:|---|---|
| `0x00` | `OK` | Command accepted (or initial boot state) |
| `0x01` | `ERR_MALFORMED` | Invalid total frame length or `payload_len` mismatch / `> 16` |
| `0x02` | `ERR_BAD_VERSION` | Unsupported protocol version (`!= 1`) |
| `0x03` | `ERR_BAD_MAC` | Constant-time HMAC-SHA256 mismatch (bad PSK, tampered bytes, or stale nonce) |
| `0x04` | `ERR_REPLAY` | `counter <= last_counter` or counter exhausted (`u32::MAX`) |
| `0x05` | `ERR_UNKNOWN_OPCODE` | Opcode outside `0x01..=0x09` |
| `0x06` | `ERR_INVALID_PAYLOAD` | Wrong payload length or out-of-range parameter for opcode |
| `0x07` | `ERR_BUSY` | Another button boot/pulse sequence is currently in progress |
| `0x08` | `ERR_LVD_LOCKOUT` | Command blocked by active 12 V battery LVD lockout |
| `0x09` | `ERR_UNPROVISIONED` | Firmware has no provisioned PSK (fails closed) |
| `0x0A` | `ERR_INTERNAL` | Internal fault (e.g., hardware TRNG unavailable; fails closed) |

---

## 7. Golden Test Vectors

> **Warning:** The PSKs below are public, synthetic test constants. **Never** flash them onto a vehicle.

### 7.1 Command / HMAC-SHA256 Vectors

#### Vector 1 — `v1_unlock_empty_payload` (`UNLOCK`, 0-byte payload, 23-byte frame)
- `psk` (32 B): `000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f`
- `nonce` (8 B): `a1b2c3d4e5f60718`
- `version`: `1`, `opcode`: `0x01` (`UNLOCK`), `counter`: `1` (`0x00000001`), `payload`: `""` (`0 B`)
- `mac_input` (15 B): `a1b2c3d4e5f6071801010100000000`
- `hmac_full` (32 B): `58e29d2bd156abb0983a029c6564a659608a4774d77160543e8eac71a17e3927`
- `hmac_trunc` (16 B): `58e29d2bd156abb0983a029c6564a659`
- `frame` (23 B): `0101010000000058e29d2bd156abb0983a029c6564a659`

#### Vector 2 — `v2_fob_power_on_1b_payload` (`FOB_POWER(1)`, 1-byte payload, 24-byte frame)
- `psk` (32 B): `000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f`
- `nonce` (8 B): `0f1e2d3c4b5a6978`
- `version`: `1`, `opcode`: `0x07` (`FOB_POWER`), `counter`: `66051` (`0x00010203`), `payload`: `01` (`1 B`)
- `mac_input` (16 B): `0f1e2d3c4b5a69780107030201000101`
- `hmac_full` (32 B): `4ca4d9963bbbce3445644352c50dc99440ccf0dc75e349a3b508768c914c74d1`
- `hmac_trunc` (16 B): `4ca4d9963bbbce3445644352c50dc994`
- `frame` (24 B): `01070302010001014ca4d9963bbbce3445644352c50dc994`

#### Vector 3 — `v3_set_config_4b_payload` (`SET_CONFIG(1200, 11800)`, 4-byte payload, 27-byte frame)
- `psk` (32 B): `6f9c2a41d83b70e5124a8f09c36e5b7d91a04c2e87f31b65d40e92c83a715f0b`
- `nonce` (8 B): `deadbeefcafebabe`
- `version`: `1`, `opcode`: `0x08` (`SET_CONFIG`), `counter`: `305419896` (`0x12345678`), `payload`: `b004182e` (`drive_timeout_s = 1200`, `lvd_mv = 11800`)
- `mac_input` (19 B): `deadbeefcafebabe01087856341204b004182e`
- `hmac_full` (32 B): `f9077be42194b2531576e6e9302d391e35049f4d5a9971e43f7d0b7752afabaf`
- `hmac_trunc` (16 B): `f9077be42194b2531576e6e9302d391e`
- `frame` (27 B): `01087856341204b004182ef9077be42194b2531576e6e9302d391e`

### 7.2 Status Vectors (16 bytes)

| Name | Fields | `frame_hex` |
|---|---|---|
| `s1_drive_active_busy` | `ver=1, flags=0x0D (fob_pwr\|drive_active\|busy), vbat_mv=12640, fob_rem_s=895, last_status=0x00, last_rssi=-62, uptime_s=3661, fw=0.1.0` | `010d60317f0300c24d0e000000010000` |
| `s2_lvd_lockout_low_rssi` | `ver=1, flags=0x02 (lvd), vbat_mv=11799, fob_rem_s=0, last_status=0x08, last_rssi=-95, uptime_s=86400, fw=1.2.300` | `0102172e000008a18051010001022c01` |

### 7.3 Challenge Vectors (12 bytes)

| Name | Fields | `frame_hex` |
|---|---|---|
| `c1_initial_connect` | `nonce=a1b2c3d4e5f60718, min_counter=1` | `a1b2c3d4e5f6071801000000` |
| `c2_multibyte_counter` | `nonce=deadbeefcafebabe, min_counter=305419897 (0x12345679)` | `deadbeefcafebabe79563412` |
