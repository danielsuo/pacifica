# PacificaKey Firmware (Seeed XIAO `nRF52840`)

Pure-Rust, `no_std` BLE firmware for the **Seeed XIAO `nRF52840`** (`102010448`, `C17209540`) on carrier PCB **v2.0**, built on [`embassy-nrf`](https://github.com/embassy-rs/embassy) and [`nrf-softdevice`](https://github.com/embassy-rs/nrf-softdevice) (pinned commit `b0ac850c0a5a05b8a5aef4f752b48115755b8542`).

Flashes directly over **USB-C UF2 drag-and-drop** onto the stock out-of-the-box Adafruit nRF52 bootloader — **no J-Link or SWD programmer required**.

The shared BLE GATT & HMAC-SHA256 wire contract lives in [`../protocol/PROTOCOL.md`](../protocol/PROTOCOL.md) and [`../protocol/test_vectors.json`](../protocol/test_vectors.json).

---

## Workspace Layout

| Crate | Target | Purpose |
|---|---|---|
| `core/` (`pacifica-core`) | `no_std` (host-tested) | BLE v1 framing, constant-time HMAC-SHA256 (`hmac`/`sha2`/`subtle`), 4-slot per-connection nonce + counter replay guard, SAADC scaling + 5-sample median, 3-sample LVD hysteresis, and mutually exclusive fob power/relay sequencer |
| `xiao/` (`pacifica-xiao`) | `thumbv7em-none-eabihf` | Seeed XIAO `nRF52840` + SoftDevice `S140 v7.3.0` firmware, fail-LOW `pre_init`/panic/`HardFault`, `H0H1` relay driver, on-demand `40 µs` SAADC, DC/DC + QSPI flash Deep Power-Down (`0xB9`), 4-link async BLE GATT server (`conn_count = 4`) |
| `uf2/` (`pacifica-uf2`) | host CLI | Strict ELF32 ARM `PT_LOAD` → UF2 converter and verifier (`0xADA52840`, `[0x27000, 0xED000)`, SoftDevice RAM-reservation guard, Cortex-M vector table check, SHA-256) |

---

## Stock Bootloader & Memory Map

Matches Seeed's `Adafruit_nRF52_Arduino` `nrf52840_s140_v7.ld` and `Adafruit_nRF52_Bootloader` `xiao_nrf52840_ble`:

- **SoftDevice:** Nordic `S140 v7.3.0` (compatible with `S140 v7.x.x`)
- **UF2 Family ID:** `0xADA52840` (`UF2_FLAG_FAMILY_ID_PRESENT = 0x00002000`, `256 B` payload per `512 B` block)
- **Flash layout (`xiao/memory.x`):**
  - `0x00000000..0x00001000` — MBR (`4 KiB`, untouched)
  - `0x00001000..0x00027000` — SoftDevice `S140 v7.3.0` (`152 KiB`, untouched)
  - `0x00027000..0x000ED000` — **Application (`792 KiB` / `811,008 B`)**
  - `0x000ED000..0x000F4000` — InternalFS / reserved (`28 KiB`, untouched)
  - `0x000F4000..0x00100000` — Bootloader + MBR/BL settings (`48 KiB`, untouched)
- **RAM layout:** `0x20010000..0x20040000` (`192 KiB` app; `64 KiB` reserved for `S140` at `0x20000000..0x20010000` for `conn_count = 4`, `periph_role_count = 4`, `event_length = 6` / `7.5 ms`, `att_mtu = 256`, `hvn_tx_queue_size = 6`, `4` VS UUID slots, and the default `1408 B` attribute table).
  - *Sizing rationale:* Upstream `nrf-softdevice`'s 6-link `S140 v7.3.0` example (`event_length = 24`, `att_mtu = 256`, `hvn_tx_queue_size = 1`) reports `31,496 B` (`0x20007B08`) on `nRF52840`. Raising `hvn_tx_queue_size` to `6` across `4` links adds roughly `~10 KiB` of TX buffer headroom (past the old `32 KiB` / `0x20008000` boundary), while staying well under both the `64 KiB` reservation and `S140`'s `64 KiB` dynamic-RAM ceiling (`ble.h`). `pacifica-uf2 convert` also rejects any ELF `PT_LOAD` segment whose virtual address overlaps `0x20000000..0x20010000`.

Before first flash, double-tap `RST` and confirm `INFO_UF2.TXT` on the `XIAO-BOOT` (or `XIAO-SENSE`) drive reports `SoftDevice: S140 7.3.0`. (If an older board ever reports `S140 6.x`, update its bootloader via Adafruit's `update-xiao_nrf52840_ble_bootloader-*.uf2` over USB-C first — still no J-Link.)

> **Bootloader `P0.03` note:** Upstream `Adafruit_nRF52_Bootloader`'s `xiao_nrf52840_ble/board.h` defines `BUTTON_DFU_OTA = P0.03` (`D1`) with an internal pull-up (`~13 kΩ`) briefly sampled (`~100 µs`) at reset. Against carrier `R3 = 100 kΩ`, `P0.03` sits around `~2.92 V` during that sample, so it reads HIGH (does **not** enter OTA DFU), though `U3` (`TPS22919`) may see a brief sub-millisecond enable pulse before `__pre_init` immediately clears the pull-up and drives `P0.03` LOW. All six PhotoMOS relays (`D2–D7`) remain LOW/unpowered throughout, so no button can be pressed.

---

## Verified v2.0 Hardware Pinout

Cross-checked against `pcb/kicad/pacifica_obd_carrier.kicad_sch`, `pcb/kicad/pacifica_obd_carrier.kicad_pcb`, and Seeed's `variant.cpp`:

| `U4` Pad | XIAO Pin | `nRF52840` | Net | Carrier Path | Donor Fob | Config / Idle |
|---:|---|---|---|---|---|---|
| 1 | `D0` | `P0.02` (`AIN0`) | `VBAT_SENSE` | `R1 2.2 MΩ` / `R2 180 kΩ`, `C3 100 nF`, `D3 LBAV199LT1G` | — | SAADC 12-bit, `0.6 V` ref, `1/4` gain, `40 µs` `TACQ`, disabled between reads |
| 2 | `D1` | `P0.03` | `FOB_EN` | `U3 TPS22919` pin 3 (`ON`), `R3 100 kΩ` PD | `+3.0V_FOB` (`J2.1`) | Output `S0S1`, strictly **LOW** at boot/fault/LVD |
| 3 | `D2` | `P0.28` | `BTN_UNLOCK` | `R4 220 Ω` → `K1 TLP172AM` → `J2` 3–4 | `SW2` Unlock (`1× 250 ms`) | Output **`H0H1`**, idle **LOW** |
| 4 | `D3` | `P0.29` | `BTN_LOCK` | `R5 220 Ω` → `K2 TLP172AM` → `J2` 5–6 | `SW1` Lock (`1× 250 ms`) | Output **`H0H1`**, idle **LOW** |
| 5 | `D4` | `P0.04` | `BTN_LIFT` | `R6 220 Ω` → `K3 TLP172AM` → `J3` 1–2 | `SW4` Liftgate (`2× 250 ms`, `300 ms` gap) | Output **`H0H1`**, idle **LOW** |
| 6 | `D5` | `P0.05` | `BTN_START` | `R7 220 Ω` → `K4 TLP172AM` → `J3` 3–4 | `SW3` Remote Start (`2× 250 ms`, `300 ms` gap) | Output **`H0H1`**, idle **LOW** |
| 7 | `D6` | `P1.11` | `BTN_SLIDE_L` | `R8 220 Ω` → `K5 TLP172AM` → `J3` 5–6 | `SW6` Left Slide (`2× 250 ms`, `300 ms` gap) | Output **`H0H1`**, idle **LOW** |
| 8 | `D7` | `P1.12` | `BTN_SLIDE_R` | `R9 220 Ω` → `K6 TLP172AM` → `J3` 7–8 | `SW5` Right Slide (`2× 250 ms`, `300 ms` gap) | Output **`H0H1`**, idle **LOW** |
| 9–11 | `D8–D10` | `P1.13–P1.15` | NC | Spare | — | Disconnected (input buffer off) |

Onboard low-power hygiene: `P0.14` (`READ_BAT`), `P0.13` (`HICHG`), and RGB LEDs (`P0.26`, `P0.06`, `P0.30`) are disconnected; the onboard `2 MB` QSPI flash (`P0.20–P0.25`) is placed into Deep Power-Down (`0xB9`) at boot with `CSN` (`P0.25`) held HIGH; `REG1` internal DC/DC is enabled via `sd_power_dcdc_mode_set`; the `32.768 kHz` external LFCLK crystal is used; and `embassy-executor` sleeps via `WFE` with zero busy-wait loops.

---

## Safety & Power Behavior

- **Fail-LOW:** `__pre_init`, `#[panic_handler]`, and `HardFault` all clear `D2–D7` and `D1` (`FOB_EN`) latches before configuring outputs (and reset on panic/fault).
- **Fob power-on sequencing:** `200 ms` stabilization delay (`>= 150 ms`) after `FOB_EN` rises before pulsing any relay. Strict break-before-make mutual exclusion (`Option<Button>`).
  - `UNLOCK` / `FOB_POWER(1)`: starts/refreshes drive session (default `15 min` / `900 s`, configurable `30..=7200 s` via `SET_CONFIG`, refreshed by authenticated commands such as `PING`).
  - `LOCK`: ends drive session, holds `FOB_EN` HIGH for `1.5 s` after the pulse, then cuts LOW.
  - `LEFT_SLIDE` / `RIGHT_SLIDE` / `LIFTGATE` / `REMOTE_START`: refreshes an active drive session; otherwise holds `FOB_EN` HIGH for `1.5 s` after the second pulse, then cuts LOW.
  - `FOB_POWER(0)`: immediately drops any active relay and cuts `FOB_EN` LOW.
- **Multi-connection BLE (`conn_count = 4`):** Supports up to `4` simultaneous centrals (e.g., 2 iPhones + 2 Apple Watches) with zero changes to the v1 wire protocol. Connectable `ADV_IND` stays active at `1000 ms` (`4000 ms` in LVD) whenever fewer than `4` slots are occupied, pauses when all `4` slots are full, and resumes immediately when any link drops. Each slot (`0..4`) holds its own rotating 8-byte `nonce`, monotonic `last_counter`, `last_status`, `last_rssi`, and 4-deep command queue (drained round-robin); `Challenge` and `Status` use SoftDevice read authorization (`rd_auth = 1` / `deferred_read`) so both GATT reads and notifications always return the requesting connection's own session values. All 4 slots share the single mutually exclusive relay/fob/LVD/drive-timer state machine, shared state changes fan out `Status` to every subscribed connection, disconnecting one device never disrupts remaining links or an active drive session, and the `2 s` periodic `Status` refresh timer runs only while at least one central is subscribed to `Status` (preserving the `~30 µA` idle advertising budget at `0` connections).
- **12 V Battery LVD:** Waits `100 ms` (`> 5τ = 83.2 ms`) after boot, then takes a 5-sample median SAADC burst every `60 s` (every `300 s` in LVD), disabling SAADC between bursts. Three consecutive readings `< 11,800 mV` enter LVD lockout (`FOB_EN = LOW`, relays LOW, advertising slowed from `1000 ms` to `4000 ms`). Clears only strictly above `12,100 mV` (`lvd_mv + 300 mV`).
  - **Optional `D1` (`SS2200`) calibration:** `R1` senses `V_PROT` downstream of `D1`. By default `PACIFICA_D1_VF_MV=0` (conservative; trips slightly early by `D1`'s forward drop). Measure `V_BAT − V_PROT` at idle with a DMM and pass `PACIFICA_D1_VF_MV=<mV>` (`0..=1000`, typically `~150–500` depending on load and temperature) at build time if desired.

---

## Build, Provision & Flash

### 1. Prerequisites

```bash
rustup target add thumbv7em-none-eabihf
```

### 2. Run Host Unit Tests

```bash
cd firmware
cargo test --locked
```

### 3. Generate a Unique 32-Byte PSK & Build `pacifica_key.uf2`

There is **no hardcoded production key**. `pacifica-xiao/build.rs` refuses to build without a PSK (and rejects all-zero, all-`0xFF`, and the public test-vector PSKs from `protocol/test_vectors.json` unless `PACIFICA_ALLOW_TEST_PSK=1` is set).

```bash
cd firmware

# 1. Generate a private 32-byte key (gitignored via *.psk; keep it out of argv/history)
(umask 077 && openssl rand -hex 32 > key.psk)

# 2. Cross-compile with your key (optionally add PACIFICA_D1_VF_MV=200 after DMM check)
PACIFICA_PSK_FILE="$PWD/key.psk" \
  cargo build --locked --release -p pacifica-xiao --target thumbv7em-none-eabihf

# 3. Convert ELF -> UF2 and verify headers, family ID, flash bounds & vector table
cargo run --locked -p pacifica-uf2 -- convert \
  target/thumbv7em-none-eabihf/release/pacifica-xiao \
  pacifica_key.uf2
```

*(You can also pass `PACIFICA_PSK_HEX` instead of `PACIFICA_PSK_FILE`. For CI or a key-less smoke build, pass `--features allow-unprovisioned` — the resulting `.uf2` contains no key and rejects every BLE command with `ERR_UNPROVISIONED (0x09)`. **Note:** the `.uf2` uploaded by GitHub Actions CI is intentionally unprovisioned; always build locally with your own `key.psk` before installing in a vehicle.)*

### 4. Pair the Key with the iOS App

Paste the 64-character hex string from `key.psk` into the PacificaKey iOS app, or render a QR code locally via stdin (keeping the key out of `argv`, e.g., `{ printf 'pacificakey://psk?v=1&key='; tr -d '\n' < key.psk; } | qrencode -t ANSIUTF8`) and scan it. Store a backup in your password manager and delete `key.psk` when done.

### 5. Flash over USB-C (No J-Link)

1. Unplug the carrier from the vehicle's OBD-II port (`U5 LM66100` also auto-isolates `+3V3` from USB-C `VBUS`).
2. Plug USB-C into `U4` (Seeed XIAO `nRF52840`) and **double-tap `RST`**.
3. Copy `pacifica_key.uf2` onto the mounted `XIAO-BOOT` volume; the board reboots automatically into `PacificaKey`.
