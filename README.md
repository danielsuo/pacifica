# Pacifica OBD-II BLE Key

Minimal-profile, direct-plug, power-only OBD-II Bluetooth Low Energy fob box for a **2017 Chrysler Pacifica Limited** (FCC ID `M3N-97395900`, full 6-button build: Unlock, Lock, Left Slide, Right Slide, Liftgate, Remote Start).

- **Zero soldering on the carrier PCB (v2.0b):** 100% top-side SMT (`40.0 × 37.0 × 1.6 mm`, `47` parts, `151` joints, `0` PTH component holes, `0` bottom-mask openings) assembled by JLCPCB with the Seeed XIAO `nRF52840` pre-soldered, a TI `LM66100DCKR` ideal diode (`U5`) for automatic USB-C flashing isolation (no solder jumper), and three keyed JST sockets (`J1` locking 2P JST-GH, `J2` 6P JST-SH, `J3` 8P JST-SH).
- **17 hand-solder joints total (6-button):** `3` on the J1962M OBD-II plug (Pin 16 → mandatory `1 A` fast-acting inline pico fuse → Red JST-GH wire, plus Black → Pin 4) + `14` pre-crimped JST-SH wire tips on the donor fob PCB (`9` total for 2-button Unlock/Lock).
- **Power-only OBD-II, negligible parasitic draw:** Wires only Pin 16 (`+12 V`) and Pin 4 (chassis `GND`); Pin 5 and all CAN/data pins stay disconnected. Draws **`30.15 µA` typical** at `12.6 V` while BLE advertising (`0.0651 Ah` / `0.081%` of an `80 Ah` H7 AGM battery over 90 days; `93.11 µA` worst-case at `85 °C`; `21.30 µA` in `11.8 V` LVD cutoff).
- **Compact, recessed-port enclosure:** `98.0 × 68.0 × 15.0 mm` body with a recommended **`12 mm` neck** to clear the Pacifica's recessed under-dash OBD-II pocket (plus the original `3 mm` lip variant and parametric OpenSCAD). Verified `0.000000 mm³` B-Rep interference across static, swept-assembly, and `5.0 mm` `J1` unplug checks.
- **Single-plate, support-free fitment print:** `11` PLA parts (split `12 mm` enclosure + 1:1 mockups of every inner part, including a pin-free hollow J1962 plug) on one `256 × 256 mm` Bambu Lab X1C plate with **`0.000 mm²` overhang `> 45°`** (`0` geometry/code diff against carrier PCB v2.0/v2.0b).
- **Full-stack software & CI included:** Pure-Rust `nRF52840` firmware ([`firmware/`](firmware/)), shared HMAC-SHA256 challenge-response BLE protocol ([`protocol/`](protocol/)), native SwiftUI iOS 17+ and watchOS 10+ companion apps with Siri App Intents, WatchConnectivity key sync & proximity engine ([`ios/`](ios/)), and GitHub Actions CI for UF2 builds, iOS Simulator tests, watchOS Simulator builds, and single-bundle TestFlight upload.

> **Status — v2.0b GO TO ORDER:** Hardware, CAD, turnkey JLCPCB PCBA files, Rust firmware, and the iOS 17+ / watchOS 10+ apps are all included. All 3 `P1` findings from the independent 3-reviewer electronics audit ([`docs/ELECTRONICS_PANEL_AUDIT.md`](docs/ELECTRONICS_PANEL_AUDIT.md)) are resolved in **v2.0b** with **zero Gerber/CPL respin** (`0 P0 · 0 open P1 · 4 P2`; KiCad 10.0.3 `ERC = 0`, `DRC = 0`, `unconnected = 0`, `schematic parity = 0`).

![Carrier PCB v2.0 assembly callout, KiCad 3D views, and enclosure Z-stack](docs/images/fig2_pcb_callout_and_3d.png)

![Single-plate support-free Bambu Lab X1C fitment plate](docs/images/fig1_x1c_fitment_plate.png)

---

## Electronics Panel Audit (v2.0b — GO TO ORDER)

An independent 3-reviewer, 7-domain hardware audit of the v2.0 PCB ([`docs/ELECTRONICS_PANEL_AUDIT.md`](docs/ELECTRONICS_PANEL_AUDIT.md)) found **`0 P0 · 3 P1 · 4 P2`**. All three `P1` items are **resolved in v2.0b** with drop-in BOM swaps and one inline harness fuse (`gerbers.zip`, `CPL.csv`, and `CPL_no_xiao.csv` remain byte-identical to v2.0):

| ID | v2.0b Fix | Why |
|---|---|---|
| **`P1-1`** | `R4–R9`: `330 Ω` → **`220 Ω` `0603 1%` Basic** ([`C22962`](https://jlcpcb.com/partdetail/23689-0603WAF2200T5E/C22962)) | Raises `TLP172AM` `H0H1` drive to `7.49 mA` typ (`≥ 5.92 mA` @ `+85 °C`, clearing `5.0 mA` min & `~4.8 mA` hot-cabin `I_FT`) while keeping `I_F,max = 9.24 mA < 10 mA` `nRF52840` pin limit |
| **`P1-2`** *(Option B)* | `D1` → MDD **`SS2200`** ([`C14332`](https://jlcpcb.com/partdetail/MDD_Microdiode_Semiconductor-SS2200/C14332), `200 V / 2 A`); `D2` → Littelfuse **`SMBJ40A`** ([`C157525`](https://jlcpcb.com/partdetail/Littelfuse-SMBJ40A/C157525), `40 V` `V_RWM` / `64.5 V` `V_C`); `F1` → LUTE **`1812L050/72GR`** ([`C42376300`](https://jlcpcb.com/partdetail/LUTE-1812L05072GR/C42376300), `72 V`); `C1, C7, C10` → **`3× 2.2 µF 100 V` X7R** ([`C577211`](https://jlcpcb.com/partdetail/YAGEO-CC1206KKX7R0BB225/C577211)); `C2, C3` → **`100 nF 100 V` X7R** ([`C15725`](https://jlcpcb.com/partdetail/16407-CL10B104KC8NNNC/C15725)) | Clears ISO 7637-2 Pulse 1 (`113–164 V` reverse), `28 V` jump-start, and **non-sacrificial** `35–40 V / 400 ms` suppressed load dump (Pulse 5b). `D1`/`D2` verified `pad 1 = K` at `−X` (`0.00000 mm` CPL centroid error) via live EasyEDA API; `R10 = 1 Ω` `14.4 V` hot-plug peak `≤ 20.74 V` nom (`22.16 V` at `−50%` derating, `≪ 40 V`) |
| **`P1-3`** | Mandatory **fast-acting `1 A`, `≥ 60 VDC` axial/pico inline fuse** — Littelfuse **`0251001.NRT1L`** (`125 VAC / 125 VDC`, `300 A @ 125 VDC`, `Ø2.8 × 7.11 mm`; [LCSC `C178926`](https://www.lcsc.com/product-detail/C178926.html), [datasheet](https://www.lcsc.com/datasheet/C178926.pdf)) | Soldered directly onto J1962M Pin 16 inside the OBD-II plug housing, protecting the `28 AWG` pigtail and `1.0 A` `J1` socket upstream of `F1` on the Pacifica's always-on `10 A` Pin 16 circuit |

*The four remaining `P2` items are non-blocking (USB-C-only bench note documented below; optional v2.1 layout refinements for `C13`/`C2`, `ANT_KO` margin, and `J1–J3` anchor-tab stitching; choose `ENIG` for maximum `U4` pad flatness; bench-measure hot sleep current once assembled).*

---

## Firmware (`firmware/`)

Pure-Rust workspace targeting the Seeed XIAO `nRF52840` (`thumbv7em-none-eabihf`, `embassy-nrf` + `nrf-softdevice` `S140 v7.3.0`), documented in [`firmware/README.md`](firmware/README.md):

- **Crates:** `pacifica-core` (`#![no_std]`, `#![forbid(unsafe_code)]` protocol, SAADC/LVD, and relay controller), `pacifica-xiao` (board support, fail-LOW `__pre_init`/panic/`HardFault`, `H0H1` break-before-make relays, `UART0` disabled on `D6`, `P0.14` Hi-Z, QSPI flash deep power-down, `REG1` DC/DC, WFE idle), and `pacifica-uf2` (strict ELF32 → UF2 converter/verifier for `0x00027000..0x000ED000`).
- **Shared BLE protocol:** [`protocol/PROTOCOL.md`](protocol/PROTOCOL.md) and [`protocol/test_vectors.json`](protocol/test_vectors.json) — 256-bit PSK, rotating 8-byte TRNG nonce + monotonic counter, truncated 16-byte `HMAC-SHA256` verified in constant time, 9 opcodes, `11.8 V` LVD lockout (`> 12.1 V` hysteresis clear), and optional `PACIFICA_D1_VF_MV` diode-drop calibration.
- **CI & `.uf2` artifact:** [`.github/workflows/firmware.yml`](.github/workflows/firmware.yml) runs `rustfmt`, host unit tests, host + `thumbv7em-none-eabihf` `clippy -D warnings`, a fail-closed missing-PSK check, an ephemeral-key provisioned build check (not uploaded), and uploads the verified **unprovisioned** `pacifica-key-uf2-unprovisioned` artifact (`pacifica_key.uf2` + `.sha256`). The CI artifact intentionally embeds **no secret** and rejects commands with `ERR_UNPROVISIONED`; build locally with `PACIFICA_PSK_FILE` before flashing your vehicle (see [`firmware/README.md`](firmware/README.md)).

## iOS & watchOS Apps (`ios/`)

Native SwiftUI iOS 17+ (**PacificaKey**) and embedded watchOS 10+ (**PacificaKeyWatch**) companion apps (generated via XcodeGen from [`ios/project.yml`](ios/project.yml)), documented in [`ios/README.md`](ios/README.md):

- **iOS features:** CoreBluetooth `bluetooth-central` state restoration and auto-reconnect, serialized challenge-response command queue, Keychain-stored 256-bit PSK (hex paste or `pacificakey://psk?v=1&key=...` QR scanner), live 12 V battery/LVD status & Drive Mode countdown, 6-button haptic grid + `FOB_POWER(0)` emergency kill, opt-in RSSI proximity engine (median + EMA, hysteresis, dwell, cooldown), and 6 Siri/Shortcuts `AppIntent`s.
- **watchOS 10+ companion & wrist Siri:** Embedded `PacificaKeyWatch` (`com.danielsuo.pacificakey.watchkitapp`) shares the same protocol, Keychain, BLE manager, and all 6 Siri / Shortcuts / Action Button `AppIntent`s directly on Apple Watch (e.g., *"Hey Siri, unlock Pacifica with PacificaKey"*). `WatchConnectivity` automatically syncs PSK saves/deletions from iPhone into the Watch's local Keychain (plus manual **Sync Key to Watch** / **Refresh**) so the Watch connects directly over CoreBluetooth when the iPhone is off or out of range, with wrist-sized controls, Remote Start confirmation, `WKInterfaceDevice` haptics, and `FOB_POWER(0)` emergency kill.
- **Tests & TestFlight CI:** `32` `XCTest`s in [`ios/PacificaKeyTests/`](ios/PacificaKeyTests/) validate directly against [`protocol/test_vectors.json`](protocol/test_vectors.json), the proximity state machine, and `WatchKeySync` payload encoding/validation/ordering. [`.github/workflows/ios-testflight.yml`](.github/workflows/ios-testflight.yml) runs `build-and-test` on `macos-15` (Xcode 26+, iPhone 16 Simulator tests + auto-detected Apple Watch Simulator build, zero secrets required) and a single-bundle `testflight` upload job that skips cleanly until the 8 App Store Connect signing secrets (including `WATCH_PROVISIONING_PROFILE_BASE64`) are configured — follow [`docs/TESTFLIGHT_SETUP.md`](docs/TESTFLIGHT_SETUP.md) to enable TestFlight builds.

---

## Live-Verified Pricing Summary — v2.0b (Dec 28, 2026 PT)

Full breakdowns, 28-line LCSC BOM, Option A vs Option B delta, tariff notes, and primary-source links are in [`docs/JLCPCB_PRICING_AND_MAX_TURNKEY_REPORT.md`](docs/JLCPCB_PRICING_AND_MAX_TURNKEY_REPORT.md).

### All-In Project Cost (Full 6-Button, 2 Assembled Boards w/ XIAO, US Landed)

| Path | JLCPCB PCBA (incl. 35% DDP + $25.54 UPS DDP) | Enclosure (incl. 40% DDP, combined ship) | Amazon Remaining Parts (incl. $1.99 ship) | All-In Total (pre-CA sales tax) | Notes |
|---|---:|---:|---:|---:|---|
| **A. X1C ASA (already own spool)** | $178.20 | $1.13 *(filament)* | $111.47 | **$289.67** *(+$1.13 fil.)* | Lowest cash outlay; fastest iteration |
| **B. JLC3DP SLS `3201PA-F` (Grayish Black)** | $178.20 | $15.58 | $111.47 | **$305.25** | Cheapest max-turnkey if no ASA (`147 °C` HDT) |
| **C. JLC3DP MJF `PA12-HP` (Dyed Black)** | $178.20 | $23.02 | $111.47 | **$312.69** | Best OEM finish & `175 °C` HDT |
| **D. X1C ASA (buy new 1 kg spool)** | $178.20 | *(in Amazon: $24.48)* | $135.95 | **$314.15** | Leaves ~950 g ASA for spares/re-prints |

*Excludes the mandatory loose `1 A` inline fuse (Littelfuse `0251001.NRT1L`, `$0.2414/ea` at [LCSC `C178926`](https://www.lcsc.com/product-detail/C178926.html) + any separate shipping), optional `$0.45` Confirm Parts Placement (`+$0.61` w/ DDP), optional `+$1.10` LeadFree HASL (`+$1.49` w/ DDP), locksmith/AlfaOBD fob programming, and sales tax on Amazon items. Combined PCBA + 3DP parcel is `~0.25–0.35 kg`, inside the flat `≤ 0.50 kg` `$25.54` UPS DDP bracket (`$0.00` extra shipping).*

### JLCPCB PCBA Matrix — v2.0b (5 PCBs, 2-Layer FR-4, HASL, Oct 22 2026 Fee Schedule)

| Configuration | Lines (B/P/E) | Goods Subtotal | 35% US DDP | +UPS DDP ($25.54) | +FedEx DDP ($28.26) | +DHL DDP ($29.39) |
|---|---|---:|---:|---:|---:|---:|
| **Economic · 2 asm · w/ XIAO (rec.)** | 28 (7B/4P/17E) | **$113.08** | $39.58 | **$178.20** | $180.92 | $182.05 |
| Economic · 5 asm · w/ XIAO | 28 (7B/4P/17E) | **$178.91** | $62.62 | **$267.07** | $269.79 | $270.92 |
| Economic · 2 asm · no-XIAO | 27 (7B/4P/16E) | **$88.34** | $30.92 | **$144.80** | $147.52 | $148.65 |
| Economic · 5 asm · no-XIAO | 27 (7B/4P/16E) | **$121.65** | $42.58 | **$189.77** | $192.49 | $193.62 |
| Standard · 2 asm · w/ XIAO | 28 (7B/4P/17E) | **$128.29** | $44.90 | **$198.73** | $201.45 | $202.58 |
| Standard · 5 asm · w/ XIAO | 28 (7B/4P/17E) | **$194.12** | $67.94 | **$287.60** | $290.32 | $291.45 |

*v2.0b Option B adds `+$9.31` goods subtotal (`+$12.57` landed) vs v2.0 (`$103.77` / `$165.63`) on Economic 2 asm w/ XIAO — `3 × $3.07 = +$9.21` Extended feeders + `+$0.10` parts (`+$6.26` subtotal / `+$8.45` landed vs sacrificial Option A `SMBJ28A`). Includes JLCPCB part attrition (`loss_num`) and `min_buy` on all `28/28` in-stock LCSC lines (min stock `395`, `C17209540`). Uses the `$2.00` 5-pc promo PCB slot (`+$2.00` non-promo; `+$16.80` ENIG). Individual US orders require DDP (Dec 22, 2026 tariff FAQ: `35%` PCB/SMT, `40%` 3D printing). Global Standard Direct Line (`$6.90–$8.87`) is capped at `≤ $59` order value and is ineligible for PCBA.*

### Optional JLC3DP `12 mm` Enclosure (3 Parts) vs Home ASA

| Option | HDT (0.45 MPa) | 3-Part Subtotal | 40% US DDP | Combined w/ PCBA | Standalone (+$8.03 GSDL) |
|---|---|---:|---:|---:|---:|
| SLS `3201PA-F` Nylon (Grayish Black) | 147 °C | $11.13 | $4.45 | **$15.58** | $23.61 |
| MJF `PA12-HP` Nylon (Natural Gray) | 175 °C | $14.89 | $5.96 | **$20.85** | $28.88 |
| MJF `PA12-HP` Nylon (Dyed Black) | 175 °C | $16.44 | $6.58 | **$23.02** | $31.05 |
| Bambu X1C · Polymaker ASA Black | 103 °C (TDS) | $1.13 *(46.2 g fil.)* | $0.00 | **$1.13** *(or $24.48 spool)* | — |

*Upload the 3 STLs in [`cad/stl/production_12mm/`](cad/stl/production_12mm/) for JLC3DP. Both SLS and MJF PA12 are thermoplastics that accept brass heat-set inserts (`~220–240 °C` iron); expect a possible light file pass on the `0.15 mm`/side PCB locating ribs given `±0.3 mm` SLS/MJF tolerance. Avoid SLA resins for heat-set inserts (thermoset).*

### Amazon Remaining Parts (Full 6-Button)

| Item | ASIN | Price | Notes |
|---|---|---:|---|
| Keyless2Go 7-btn donor fob (`M3N-97395900`) | [`B08V22CR4N`](https://www.amazon.com/dp/B08V22CR4N) | $31.45 | Required |
| MeitrciL 90° J1962M OBD-II plug (2-pk) | [`B0DHQTNH5G`](https://www.amazon.com/dp/B0DHQTNH5G) | $12.19 | `+$1.99` shipping; trim 90° tails flush with `−Y` flange |
| JST-SH 1.0 mm pre-crimped 30 AWG silicone kit | [`B0DJWFB7LF`](https://www.amazon.com/dp/B0DJWFB7LF) | $15.99 | For `J2` (6P) & `J3` (8P) |
| JST-GH 1.25 mm pre-crimped silicone kit + heat-shrink | [`B07PBHN7TM`](https://www.amazon.com/dp/B07PBHN7TM) | $18.99 | For `J1` (2P); alt [`B0CKZCFC54`](https://www.amazon.com/dp/B0CKZCFC54) (`28 AWG`) |
| Polymaker ASA Black 1 kg (`PF01001`) | [`B09DKPYYBP`](https://www.amazon.com/dp/B09DKPYYBP) | $24.48 | Omit if using JLC3DP or you already own ASA |
| HANGLIFE `M2×3×3` brass heat-set inserts (100-pk) | [`B0CS6XJSSL`](https://www.amazon.com/dp/B0CS6XJSSL) | $8.99 | Uses `4` |
| HEXPHANT `M2×8` SHCS (50-pk) | [`B0GHYGPGTW`](https://www.amazon.com/dp/B0GHYGPGTW) | $6.69 | Uses `4` |
| Yotache CR/neoprene foam `1/16 in` | [`B082F37WJH`](https://www.amazon.com/dp/B082F37WJH) | $15.18 | For `HD1–HD4` & fob hold-down pads |

*Totals: **`$109.48`** (`$111.47` w/ `$1.99` ship) for 7 items without ASA; **`$133.96`** (`$135.95` w/ ship) for 8 items with ASA. **Also required (separate loose part, `P1-3`):** a fast-acting `1 A`, `≥ 60 VDC` axial/pico inline fuse — **Littelfuse `0251001.NRT1L`** (PICO II 251 Series, `125 VAC / 125 VDC`, `300 A @ 125 VDC`, `Ø2.8 × 7.11 mm`; [LCSC `C178926`](https://www.lcsc.com/product-detail/C178926.html), [JLCPCB `C178926`](https://jlcpcb.com/partdetail/Littelfuse-0251001NRT1L/C178926), `$0.2414/ea`, [datasheet](https://www.lcsc.com/datasheet/C178926.pdf)).*

---

## 3-Step Build Guide

### 1. Print the support-free fitment plate & dry-fit

Open [`cad/pacifica_full_fitment_plate_x1c.3mf`](cad/pacifica_full_fitment_plate_x1c.3mf) in Bambu Studio (`Bambu PLA Basic @BBL X1C`, `0.20mm Standard`, `enable_support = 0`, `~69 g` est. sliced, `~71–97 min` est.) and follow [`cad/README_FITMENT.md`](cad/README_FITMENT.md).

- Check the **Slice preview** before printing (especially the small `COIL` `3.2 mm` and `CARRIER` `3.4 mm` recessed labels). Only `j1962_gate_12mm` uses a `5 mm` outer brim.
- When pressing `fob_lf_coil_mockup` and `fob_cr2032_mockup` into `fob_pcb_mockup`, **orient both recessed `COIL` and `BATT` labels inward toward the center of the fob PCB** (the rectangular pegs prevent swapping, not `180°` reversal) and press flush.
- Expect a **snug lid close in rigid PLA** (`foam_pad_mockup` has `0.000 mm` nominal Z clearance at the two `1.0 mm` hold-down pads; real `1/16 in` neoprene compresses).
- Dry-plug the **100% plastic, pin-free** `j1962_plug_mockup` into the Pacifica's OBD-II port above the dead pedal. Keep `mirror_x = false` (wide edge at `−Y`, sweeping outboard/left and forward away from the knee airbag). Add an optional small dab of CA glue along the split-neck seam for repeated unplugging. If clearance is tight within `~1 mm`, double-check with the one-piece `dummy_gauge_12mm` (Plate 3 of [`cad/pacifica_obd_fob_box_x1c.3mf`](cad/pacifica_obd_fob_box_x1c.3mf); `Z_stop = 27.20 mm` vs `28.50 mm` on the fitment plug).
- **PLA is for fitment only.** Print the final in-vehicle enclosure in neat **non-CF ASA** from [`cad/pacifica_obd_fob_box_x1c.3mf`](cad/pacifica_obd_fob_box_x1c.3mf) (Plate 4 for `12 mm` neck, Plate 1 for `3 mm` neck), or order PA12 from JLC3DP in Step 2.

![Exploded fitment assembly and cutaway](docs/images/fig2_fitment_exploded_cutaway.png)

### 2. Upload the v2.0b carrier PCB to JLCPCB

Upload these three files from [`pcb/jlcpcb_upload/`](pcb/jlcpcb_upload/) (also bundled in [`pacifica_obd_carrier_jlcpcb_upload.zip`](pcb/jlcpcb_upload/pacifica_obd_carrier_jlcpcb_upload.zip)) at [cart.jlcpcb.com/quote](https://cart.jlcpcb.com/quote), following [`pcb/jlcpcb_upload/README_ORDER_GUIDE.md`](pcb/jlcpcb_upload/README_ORDER_GUIDE.md):

1. [`gerbers.zip`](pcb/jlcpcb_upload/gerbers.zip)
2. [`BOM.csv`](pcb/jlcpcb_upload/BOM.csv) *(fallback if `C17209540` is out of stock: [`BOM_no_xiao.csv`](pcb/jlcpcb_upload/BOM_no_xiao.csv))*
3. [`CPL.csv`](pcb/jlcpcb_upload/CPL.csv) *(fallback: [`CPL_no_xiao.csv`](pcb/jlcpcb_upload/CPL_no_xiao.csv))*

Key settings: `FR-4`, `2` layers, `40 × 37 mm`, Qty `5`, `1.6 mm`, `1 oz`, **Tented** vias, Remove Order Number **Specify a location** (`JLCJLCJLCJLC` on `B.SilkS`), PCBA **Economic / Top Side**, Qty `2` (or `5`), Tooling holes **Added by JLCPCB**, Confirm Parts Placement **Yes** (`+$0.45` recommended). Add a DFM note for `U4` (`C17209540`): reflow the XIAO board only (omit the 2 loose pin headers; bottom pads `15–22` are intentionally NC over soldermask). Optionally add the 3 STLs in [`cad/stl/production_12mm/`](cad/stl/production_12mm/) via JLC3DP in the same cart.

### 3. Flash firmware, solder 17 joints & click all 3 JST plugs in

1. **Flash UF2 firmware (0 joints):** Build a PSK-provisioned `pacifica_key.uf2` per [`firmware/README.md`](firmware/README.md) (and pair the same PSK in the [iOS app](ios/README.md)). With the board out of the case and OBD unplugged, plug USB-C into `U4`, double-tap `RST`, and drag-and-drop your `.uf2`. `U5` (`LM66100`) auto-isolates `LM5164` in `2 µs` — no jumper to bridge or wick. *(Bench note: `U2` sits upstream of `U5`, so `+3V0_FOB = 0 V` on USB-C alone — supply `+12 V` on `J1` to test donor fob power. Never attach a LiPo battery to `U4`'s `BAT+` pad.)*
2. **OBD-II plug pigtail + mandatory `1 A` inline fuse (3 joints):** Load a `2P` `GHR-02V-S` housing (`B07PBHN7TM`) looking at the PCB top with the **latch facing UP** (**Red = Pin 1, left**; **Black = Pin 2, right**) and snip to `~4–5 cm`. **Mandatory (`P1-3`):** solder a **fast-acting `1 A`, `≥ 60 VDC` axial/pico fuse** — **Littelfuse `0251001.NRT1L`** (`125 VAC / 125 VDC`, `300 A @ 125 VDC`, `Ø2.8 × 7.11 mm`; [LCSC `C178926`](https://www.lcsc.com/product-detail/C178926.html), [datasheet](https://www.lcsc.com/datasheet/C178926.pdf)) — directly onto J1962M **Pin 16 (`+12 V`)** inside the OBD-II plug housing, then solder the **Red** wire to the fuse's other lead (upstream of the `28 AWG` pigtail and `J1`; verify physical fit in the `4–5 cm` run). Solder **Black** → J1962M **Pin 4 (chassis `GND`; leave Pin 5 NC)**. **Thoroughly insulate the fuse body and all three joints with heat-shrink** (this pigtail sits upstream of onboard PTC `F1` on the vehicle's `10 A` Pin 16 circuit).
3. **Donor fob pigtails (14 joints for 6 buttons):** Cut double-ended pre-crimped `30 AWG` JST-SH leads (`B0DJWFB7LF`) in half (`~7.5 cm`) and solder to the donor fob pads (see annotated layout in [`docs/images/fig4_fcc_fob_annotated.png`](docs/images/fig4_fcc_fob_annotated.png)):
   - `J2` (6P): `1 = +3.0V_FOB` (Red), `2 = GND` (Black), `3–4 = Unlock (SW2)`, `5–6 = Lock (SW1)`
   - `J3` (8P): `1–2 = Liftgate (SW4)`, `3–4 = Remote Start (SW3)`, `5–6 = Left Slide (SW6)`, `7–8 = Right Slide (SW5)`
4. **Click & close:** Click `J1`, `J2`, and `J3` into the carrier PCB. Press `4× M2×3×3` brass heat-set inserts into `top_shell`, apply `1/16 in` neoprene foam squares on `HD1–HD4` and the fob hold-down pads (never over the switches), slide in the J1962M plug (wide edge at `−Y`) + `j1962_gate`, and close with `4× M2×8` SHCS.

---

## Fitment & PCB Reference Views

![2017 Pacifica under-dash OBD-II fitment overlay](docs/images/pacifica_obd_fitment_overlay.png)

![4-plate Bambu Lab X1C production ASA and PLA dummy preview](docs/images/x1c_plates_preview.png)

![Carrier PCB v2.0 top/bottom copper, courtyard, and keepout layers](docs/images/fig1_pcb_top_bottom_layers.png)

---

## Repository Layout

```text
.github/workflows/
  firmware.yml                          # Rust fmt, tests, clippy, PSK gate & UF2 artifact CI
  ios-testflight.yml                    # macOS XcodeGen, iOS XCTest, watchOS build & TestFlight upload
protocol/
  PROTOCOL.md                           # Canonical BLE GATT & HMAC-SHA256 framing spec
  test_vectors.json                     # Shared deterministic vectors (Rust & Swift XCTests)
firmware/
  core/                                 # no_std protocol, SAADC/LVD & relay controller (pacifica-core)
  xiao/                                 # XIAO nRF52840 S140 v7.3.0 firmware (pacifica-xiao)
  uf2/                                  # Strict ELF32 -> UF2 converter/verifier (pacifica-uf2)
  README.md                             # Pinout, safety behavior, PSK provisioning & flashing guide
ios/
  PacificaKey/                          # SwiftUI iOS 17+ app & shared BLE/Keychain/WatchSync/Intents core
  PacificaKeyWatch/                     # Embedded SwiftUI watchOS 10+ companion app (standalone BLE + Siri)
  PacificaKeyTests/                     # 32 XCTests (protocol vectors, proximity & WatchKeySync)
  project.yml                           # XcodeGen project spec (plus ExportOptions.plist & AppIcon.svg)
  README.md                             # Local iOS/watchOS build, test & pairing guide
cad/
  pacifica_full_fitment_plate_x1c.3mf   # 1-plate, 11-part, support-free PLA fitment set (12 mm)
  pacifica_obd_fob_box_x1c.3mf          # 4-plate X1C project (3 mm & 12 mm ASA + PLA dummies)
  README_FITMENT.md                     # Fitment print notes, assembly order & depth-stop note
  step/                                 # Full fitment assembly, 12 mm, and 3 mm STEPs
  stl/fitment/                          # 11 individual support-free fitment STLs
  stl/production_12mm/                  # 3 production 12 mm STLs (ready for JLC3DP upload)
  scad/pacifica_obd_fob_box.scad        # Parametric OpenSCAD v1.1 source
pcb/
  jlcpcb_upload/                        # gerbers.zip, BOM*.csv, CPL*.csv, order guide & upload ZIP (v2.0b)
  kicad/                                # KiCad 10.0.3 project, libs/, board STEP & schematic PDF (v2.0b)
docs/
  ELECTRONICS_PANEL_AUDIT.md                # 3-reviewer 7-domain PCB audit (v2.0b P1s resolved)
  JLCPCB_PRICING_AND_MAX_TURNKEY_REPORT.md  # v2.0b PCB engineering, live pricing, BOM & SHA-256s
  TESTFLIGHT_SETUP.md                       # App Store Connect secrets & TestFlight CI setup
  ENGINEERING_SPEC.md                       # Baseline v1.1 spec, FCC fob layout & RF keepouts
  images/                                   # Renders, fitment overlay, PCB layers & spec diagrams
```

## License

[MIT](LICENSE) — Copyright (c) 2026 Daniel Suo. The MIT license applies to the original CAD, PCB, firmware, iOS/watchOS apps, and documentation; annotated third-party reference stills in [`docs/images/pacifica_obd_fitment_overlay.png`](docs/images/pacifica_obd_fitment_overlay.png) (CarCareKiosk / YouTube `ufmcAuftMK0`) and [`docs/images/fig4_fcc_fob_annotated.png`](docs/images/fig4_fcc_fob_annotated.png) (FCC ID `M3N-97395900` filing) remain attributed to their respective sources.
