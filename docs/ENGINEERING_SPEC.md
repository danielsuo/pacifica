# Minimal-Profile Direct-Plug OBD-II Bluetooth Fob Box — 2017 Chrysler Pacifica Limited

*Build-ready hardware, electrical, battery-drain, and 3D-printed ASA enclosure specification — **v2** (baseline `v1.1` enclosure). Live-verified **Mon Dec 28, 2026, 4:25 PM PT**.*

> **Repository note:** This document preserves the original baseline engineering specification (`3 mm` neck, discrete Pololu `D36V6F3` carrier, `76.2 µA` typ sleep, FCC `M3N-97395900` fob photogrammetry, and parametric OpenSCAD). For the current **v2.0 zero-solder JLCPCB turnkey carrier PCB** (`LM5164` + `LM66100` ideal diode + locking `JST-GH`, `30.15 µA` typ sleep, live JLCPCB/JLC3DP pricing, and updated Amazon cart), see [`JLCPCB_PRICING_AND_MAX_TURNKEY_REPORT.md`](JLCPCB_PRICING_AND_MAX_TURNKEY_REPORT.md). For the recommended **12 mm recessed-port neck** and single-plate support-free fitment print, see [`../cad/README_FITMENT.md`](../cad/README_FITMENT.md) and [`../cad/pacifica_obd_fob_box_x1c.3mf`](../cad/pacifica_obd_fob_box_x1c.3mf).

---

## Executive Summary

- **Will it drain your car's battery? No — effectively zero.** At `12.6 V`, the box draws **`76.2 µA` (`0.076 mA`) typical** while parked and advertising over BLE every `500 ms` (**`181.0 µA` / `0.181 mA` worst-case** with `100 ms` fast advertising and datasheet-max leakages — well below the `0.3 mA` target). Over **90 days parked**, that is **`0.165 Ah` (`0.21%` of an `80 Ah` H7 AGM battery; `0.24%` of a `70 Ah` H6 AGM)** — **`131×` lower** than MoboKey PRO's published `10 mA` standby draw (`21.6 Ah` / `27.0%` of H7 over 90 days; `55×` lower even vs. our worst case). An `11.8 V` low-voltage cutoff (with `12.2 V` resume hysteresis) drops draw to **`67.6 µA`** and shuts off BLE + the fob.
- **Minimal-profile, zero-cable direct plug:** **`98.0 × 68.0 × 15.0 mm`** (`3.86 × 2.68 × 0.59 in`) flat body — smaller than the SAE J1962 `100 × 80 mm` Technician Access Area — plus a **`46.0 × 24.0 × 3.0 mm`** parametric recessed-port neck (`18.0 mm` / `0.71 in` total drop below the port face; strictly inside SAE J1962's `47.7 × 24.7 mm` DLC clearance box). The bare male J1962 plug seats straight up into the downward-pointing OBD-II port with **zero dangling cable** and **zero CAN/data pins wired** (Pin 16 `+12 V` and Pin 4 `Chassis GND` only; Pin 5 left `NC` per SAE J1962 §6.7).
- **Verified real fob PCB layout + Amazon donor fob:** Modeled directly from official FCC ID **`M3N-97395900`** internal photos (Continental **`A2C97395900_01`**, `433.92 MHz`, `52.9 × 29.0 mm ± 0.8 mm` photogrammetric). **Bonus finding:** the OEM PCB uses **7 discrete 4-pin SMD tactile switches** (not carbon-pill pads!), and both antennas (`125 kHz` 3D LF coil + `433.92 MHz` perimeter loop) sit on the **nose half**, while the CR2032 ground plane sits on the **tail half**. Recommended Amazon donor fob: **Keyless2Go 7-Button** ([`B08V22CR4N`](https://www.amazon.com/dp/B08V22CR4N), **`$31.45`**, `4.6★` / `250` ratings, brand-new aftermarket, 12 left in stock); backup **SUPALAND** ([`B0BG84JDWK`](https://www.amazon.com/dp/B0BG84JDWK), **`$32.95`**, `4.5★` / `197` ratings, In Stock); OEM-branded listing **Mopar** ([`B076T8F61S`](https://www.amazon.com/dp/B076T8F61S), **`$35.99`**, `3.8★` / `141` ratings, 15 left — see caveats in §3).
- **Electronics BOM cost (excl. donor fob, shipping & tax):**
  - **2-button minimal (Unlock + Lock):** **`$23.00` per-unit** (`$29.42` LCSC-MOQ cart; **`$25.09` per-unit** incl. JLCPCB bare PCB share, M2 hardware & `43.44 g` ASA) with SparkFun `DEV-09911` (`$2.25`).
  - **6-button full (Unlock, Lock, Liftgate, Remote Start, Slide L, Slide R):** **`$26.55` per-unit** (`$32.96` LCSC-MOQ cart; **`$28.64` per-unit** incl. PCB share, M2 hardware & ASA) with SparkFun `DEV-09911` — or **`$30.39` per-unit** (`$42.90` cart w/ 2-pack) with the 90° right-angle `B0DHQTNH5G` J1962M (trim 90° pin tails flush with flange; see §4.1).
  - **Amazon-first ready-to-buy shopping list (§4.5):** **`$133.24`** Amazon cart (9 items incl. donor fob, XIAO, 90° J1962M 2-pk, full `1 kg` Polymaker ASA spool, M2 inserts/screws, 30 & 24 AWG silicone wire, and neoprene foam; `+$1.99` ship on `B0DHQTNH5G`) + **`$18.18` (2-btn) / `$21.72` (6-btn)** authentic specialty electronics (Pololu `D36V6F3` + LCSC 15-line SMD cart + JLCPCB 5-pk) = **`$151.42` / `$154.96`** excl. shipping/tax (skip consumables you already own!).
- **Verified CAD & DFM (v1.1):** Built in `build123d` and checked across all **91 static solid pairs** AND **3 swept assembly paths** (`comp_j1962` `−Y`, `j1962_gate` `−Y`, `bottom_lid` `−Z` in `0.5 mm` steps) → **`0.000000 mm³` interference**; positive gate-lock verified (`36.400 mm³` @ `dy = −0.5 mm`, `1.796 mm³` @ `dz = +0.5 mm`); `j1962_gate` B-Rep min thickness **`1.500 mm` Z / `1.900 mm` Y**; all **3 printable STLs** are `100%` watertight & winding-consistent (`open_edges = 0`), **`38.44 cm³` / `43.44 g`** solid upper bound in neat **Polymaker ASA Black (`PF01001`, `$25.99/1 kg` direct / `$24.48` Amazon, In Stock, HDT `103 °C` @ `0.45 MPa`)**. Every nominal RF keepout is **`≥ 20.9 mm`** (`19.9 mm` worst-case with `−1.0 mm` aftermarket fob shift).

![Fig 1 — Multi-Angle 3D CAD Renders Pacifica OBD-II Fob Box v1.1](images/fig1_multiangle_3d.png)

**CAD files in this repository:** [`cad/step/pacifica_obd_fob_box_3mm.step`](../cad/step/pacifica_obd_fob_box_3mm.step) (`3 mm` neck), [`cad/step/pacifica_obd_fob_box_12mm.step`](../cad/step/pacifica_obd_fob_box_12mm.step) (`12 mm` neck, recommended), [`cad/stl/production_12mm/`](../cad/stl/production_12mm/) (`top_shell.stl`, `bottom_lid.stl`, `j1962_gate.stl`), [`cad/pacifica_obd_fob_box_x1c.3mf`](../cad/pacifica_obd_fob_box_x1c.3mf) (4-plate X1C project with both `3 mm` and `12 mm` ASA + PLA dummy plates), and [`cad/scad/pacifica_obd_fob_box.scad`](../cad/scad/pacifica_obd_fob_box.scad).

---

## 1. Verified Vehicle Specs — 2017 Chrysler Pacifica Limited

### 1.1 OBD-II Port (SAE J1962 Type A), Location, Orientation & Fuse
| Parameter | Verified Spec | Source |
|---|---|---|
| Standard & connector | **SAE J1962 Type A** (12 V, 16-pin `2×8` trapezoid, single continuous center alignment tab; vehicle side = female, dongle = male) | [SAE J1962 (2016) PDF](https://jaxengineer.com/wp-content/download/SAE-J1962-2016.pdf) Fig. A2; [Wikipedia](https://en.wikipedia.org/wiki/On-board_diagnostics); [SAE](https://www.sae.org/standards/j1962-diagnostic-connector) |
| Pin 16 (`+12 V`) | **Permanent (unswitched) battery positive**, `12 V DC` nominal, `≥ 4.0 A` supported; stays energized key-off, key-on, and during cranking | SAE J1962 §6.3.10 & §6.5.5; [AESTECHNO](https://www.aestechno.com/en/resources/pinouts/obd2-obd-ii/) |
| Pin 4 (`Chassis GND`) | Vehicle chassis power ground (**extended blade** for make-first / break-last mating) — **USE THIS** | SAE J1962 §6.3.3, §6.5.3, Fig. A2 Note 1 |
| Pin 5 (`Signal GND`) | Communication reference ground (`≤ 1.5 A`). **Leave unconnected (`NC`)** — SAE J1962 §6.7 mandates **`≥ 1 MΩ`** impedance between Pins 4 and 5! | SAE J1962 §6.5.4 & §6.7 |
| Pins 1–3, 6–15 | CAN (`6/14`), K/L-line, discretionary — **all left unconnected (`NC`)** (zero bus traffic, zero ECU wakeups) | SAE J1962 Table 1 |
| Factory DLC fuse (2017 RU) | Engine-compartment PDC: **2017 Gas = `F28` (`10 A` Red**, shared with USB/AUX/Video USB); **2017 Hybrid = `F28A` (`10 A` Red**, Diagnostic Port) | [fuse-box.info](https://fuse-box.info/chrysler/chrysler-pacifica-ru-2017-2018-fuses) |
| Port location & orientation | Driver's footwell, **under lower-left dashboard, left of steering column, above brake pedal**; no panel removal needed; **connector points downward at an angle** (same spot on Hybrid) | [Keysolved](https://keysolved.com/obd-port-location/chrysler/pacifica); [OBD Advisor](https://obdadvisor.com/obd2-port-locator/chrysler/pacifica/) |
| Normative keep-clear zones | **DLC Clearance Area:** `48 (−0.3) × 25 (−0.3) × 35 mm` (`12 mm` mating overlap + up to `23 mm` max recess). **Technician Access Area:** `100 × 80 × 120 mm` min | SAE J1962 Fig. 3 & Fig. 4 |
| Mating / unmating force | **`110 N` max** without spring clip; **`142 N` max** with spring clip (16 contact pairs); `220 N` polarization mis-mating | SAE J1962 §5.10.4.c–d |
| Mating-face geometry (Type A male) | Inner trapezoid `37.55 ± 0.15 mm` (wide) / `31.5 mm` (narrow), `15° ± 2°` taper, `4.0 mm` pin pitch, `8.6 mm` row spacing, center tab `29.5 ± 0.15 × 1.55 ± 0.10 × 11.6 ± 0.10 mm` | SAE J1962 Fig. A2 |

**Knee-clearance & orientation note:** Because the Pacifica's DLC points downward at an angle above the brake pedal, a traditional straight OBD-II dongle sticks `45–60 mm` down into the shin/knee zone. Our flat box sits **perpendicular (90°) to the plug axis**, protruding only **`15.0 mm` body + `3.0 mm` neck = `18.0 mm` (`0.71 in`)** below the port face (or `17.0 mm` at `neck_h = 2.0 mm`). Print the included `2 mm` `fit_template` first (5 min) to verify trim/hood-release clearance, and toggle `mirror_x = true` (note: also mirrors the carrier PCB's `S4` notch, so mirror your PCB layout and keep `use_oem_pins = false` — enforced by an OpenSCAD `assert`) or increase `neck_h` (`2.0–20.0 mm`) in OpenSCAD if the port is recessed or close to a bracket. *(Also note: the Pacifica's OBD-II port sits far from the dashboard Start button, so the fob's unpowered passive emergency RFID chip cannot be read from the port — but **test powered-ON proximity start** with a live fob held at the OBD-II port before soldering to verify the interior LF antenna reliably detects it there!)*

### 1.2 Factory 12 V AGM Battery Capacity
| 2017 Pacifica Configuration | BCI Group / Type | Reference CCA / RC | Capacity (`Ah`) | Source |
|---|---|---|---|---|
| **Gas 3.6L V6 (incl. Limited, primary)** | **Group 94R / H7 AGM** (`315 × 175 × 190 mm`) | `730–850 CCA` (ref `MTX-94R/H7`: `850 CCA`, `140 min` RC) | **`80 Ah`** | [GarageDex](https://garagedex.com/battery/chrysler/pacifica/2017/); [SpecSizes](https://specsizes.com/battery-size/chrysler/pacifica/2017); [Interstate MTX-94R/H7](https://www.interstatebatteries.com/products/mtx-94r/h7) |
| **Hybrid / PHEV (or Group 48 variants)** | **Group 48 / H6 AGM** | Ref `MTX-48/H6`: `760 CCA`, `120 min` RC | **`70 Ah`** | [GarageDex](https://garagedex.com/battery/chrysler/pacifica/2017/); [Interstate MTX-48/H6](https://www.interstatebatteries.com/products/mtx-48/h6) |
| **ESS Auxiliary (if equipped w/ Start-Stop)** | **AUX14 / Group 400 AGM** (secondary) | `200 CCA` | **`14 Ah`** | [Battery Warehouse AUX14](https://shop.batterywarehouse.com/product/commander-aux14-auxiliary-group-200-14ah/) |

*All drain percentages in §6 are computed conservatively against the **main battery alone** (`80 Ah` H7 and `70 Ah` H6), ignoring any extra `14 Ah` ESS auxiliary battery.*

---

## 2. Verified FCC Internal PCB Layout — `M3N-97395900` (`68217832AB/AC/AD`)

- **FCC ID:** [`M3N-97395900`](https://fccid.io/M3N-97395900) — **Continental Automotive Systems, Inc.**, Model `97395900`, Equipment Class `DSC` (Part 15.231 RKE Tx), **`433.92 MHz`**, granted `2015-10-21` (tested by University of Michigan Radiation Laboratory).
- **OEM part numbers:** `68217832AB`, `68217832AC` (superseded by `68217832AD`), **7-button, No KeySense**, `CR2032` battery, **`4A (Hitag-AES)`** transponder, `Y171` emergency blade (`68289894AB`) — verified via [MoparPartsGiant](https://www.moparpartsgiant.com/parts/mopar-fob-integrated-key-fob~68217832ac.html), [RemotesAndKeys](https://remotesandkeys.com/products/2017-chrysler-pacifica-smart-key-remote-5024), and [CarAndTruckRemotes](https://www.carandtruckremotes.com/products/2017-chrysler-pacifica-smart-remote-key-fob).
- **Direct FCC photo exhibits (all `HTTP 200`):** [7-btn PCB front (`F1DBCC13.jpg`)](https://fccid.io/images/device/M3N/-97395900/Internal-Photos-F1DBCC13.jpg) · [7-btn PCB back (`8F89F4A9.jpg`)](https://fccid.io/images/device/M3N/-97395900/Internal-Photos-8F89F4A9.jpg) · [7-btn exploded (`EA6BFECF.jpg`)](https://fccid.io/images/device/M3N/-97395900/Internal-Photos-EA6BFECF.jpg) · [7-btn exterior (`27CEDC91.jpg`)](https://fccid.io/images/device/M3N/-97395900/External-Photos-27CEDC91.jpg).
- **Outer fob shell dimensions (for reference):** `2.8 × 1.57 × 0.75 in` (`71.1 × 39.9 × 19.05 mm`, listed as package dims on OEM [`B076T8F61S`](https://www.amazon.com/dp/B076T8F61S)); `3.15 × 1.5 in` (`80.0 × 38.1 mm`, listed on [`B0BG84JDWK`](https://www.amazon.com/dp/B0BG84JDWK)).

![Fig 4 — Annotated FCC M3N-97395900 Internal PCB Layout](images/fig4_fcc_fob_annotated.png)

### 2.1 Photogrammetric Scale Calibration (Verified vs. Parametric)
Because the FCC internal photos do not include a physical ruler, we calibrated **`17.00 px/mm`** on `F1DBCC13.jpg` (`1056 × 801 px`) against the known JEDEC package of the main IC and cross-checked against **three independent components** (all dimensions remain parametric in OpenSCAD; measure your actual bare PCB with calipers before the final print):

| Reference Feature | Measured (px) | Derived (mm) | Known / Nominal Spec | Status |
|---|---|---|---|---|
| **NXP `NCF29A1M` (`A1M15`) body** | `85 × 85 px` | **`5.00 × 5.00 mm`** (scale `17.00 px/mm`) | `HVQFN-32 (5×5 mm)` ([LCSC C2654848](https://www.lcsc.com/product-detail/C2654848.html)) | Primary scale |
| `NCF29A1M` 8-pin span (7 pitches) | `60.0 px` | `17.14 px/mm` (`+0.8%`) | `7 × 0.5 mm = 3.50 mm` | Cross-check ✓ |
| `27.600 MHz` crystal (`27600 K516Y`) | `54 × 43 px` | `3.18 × 2.53 mm` | Standard SMD `3225` (`3.2 × 2.5 mm`) | Cross-check ✓ |
| SMD tactile switch body (×7) | `71 × 55 px` | `4.18 × 3.24 mm` | Standard `4.2 × 3.2 mm` 4-pin SMD tact | Cross-check ✓ |
| Premo 3D LF coil (`X-00240-085R1-S`, back) | `212 × 230 px` (`17.15 px/mm`) | `12.36 × 13.41 mm` incl. leads (`11.95 mm` body) | [Premo `3DC11LP`](https://grupopremo.com/products/3dc11lp): `13 × 11.6 × 3.2 mm`, `125 kHz`, `−40..+85 °C` *(+0.4 mm height parallax)* | Cross-check ✓ |

### 2.2 OEM PCB (`A2C97395900_01`) Coordinates & Key Findings
- **PCB envelope (photogrammetric, `±0.8 mm`):** **`52.94 × 29.00 mm`** (`900 × 493 px`; back `908 × 499 px` → `29.09 mm`), tapered hexagonal/stadium outline: **`23.0 mm`** wide at nose (5%), **`29.0 mm`** mid (30–70%), **`20.1 mm`** at tail (95%).
- **Z-stack (conservative, parametric):** `1.2 mm` FR-4 (OEM `~1.0 mm`) + `2.5 mm` front SMD tactile switches + `4.0 mm` back max (`3.2 mm` Premo 3D LF coil; `~4.0 mm` CR2032 `+` side spring clip kept intact, no desoldering required) = **`7.7 mm` total**.
- **Two diagonal unplated locating holes** (`x` from nose, `y` from centerline, `+y` = right side of upright fob):
  - Nose oval slot: `x = 17.4 mm, y = +9.8 mm`, `3.2 × 2.8 mm` (inside RF half — **never** put a metal screw here!).
  - Tail round hole: `x = 45.2 mm, y = −8.0 mm`, `Ø2.7 mm` (`2.65 × 2.71 mm`).
- **RF split (huge layout win):** The **nose half (`0–26.5 mm` from nose)** has **no ground plane** and holds both the via-stitched **`433.92 MHz` perimeter loop antenna** and the **`125 kHz` 3-axis LF coil** (`1.2–13.6 mm` from nose, back side). The **tail half (`28.1–52.9 mm`)** holds the solid ground plane and **CR2032 battery contacts** (center 3-prong leaf spring = `−` / `GND`; angled side clip = `+` / `+3.0 V` — **always confirm polarity with a DMM before soldering**).
- **7 discrete 4-pin SMD tactile switches** (mapped directly against `EA6BFECF.jpg`; **NOT** carbon-pill pads — solder 30 AWG Kynar straight to the two switched leads of each tactile switch after checking continuity with a DMM):

| Ref | Fob Button | Press Pattern | `x` from nose (mm) | `y` from CL (mm) | Wired in Build? |
|---|---|---|---|---|---|
| `SW2` | **Unlock** (Row 1 L) | `1×` (`150 ms`) | `10.5` | `−5.9` | **2-btn & 6-btn** (`K1`) |
| `SW1` | **Lock** (Row 1 R) | `1×` (`150 ms`) | `10.4` | `+5.4` | **2-btn & 6-btn** (`K2`) |
| `SW4` | **Power Liftgate** (Row 2 L) | `×2` (`150/300/150 ms`) | `24.1` | `−6.6` | 6-btn (`K3`) |
| `SW3` | **Remote Start** (Row 2 R) | `×2` (`150/300/150 ms`) | `24.1` | `+6.2` | 6-btn (`K4`) |
| `SW6` | **Left Sliding Door** (Row 3 L) | `×2` (`150/300/150 ms`) | `38.2` | `−6.6` | 6-btn (`K5`) |
| `SW5` | **Right Sliding Door** (Row 3 R) | `×2` (`150/300/150 ms`) | `38.2` | `+6.1` | 6-btn (`K6`) |
| `SW7` | **PANIC** (Row 4 C) | Hold | `50.1` | `−0.1` | Unwired (optional `D8`) |

---

## 3. Live-Verified Amazon Donor Fobs (`M3N-97395900`, 7-Button)

*(Verified live via headless Chrome `HTTP/1.1 200` on Dec 28, 2026; note Amazon returns `503` to bare `curl` requests.)*

| Role | Listing / Brand (Seller) | ASIN & Link | Price | Rating | Stock | Condition & PCB-Layout Note |
|---|---|---|---|---|---|---|
| **Primary (best-reviewed new)** | **Keyless2Go** 7-Button Proximity Smart Key (`M3N-97395900`, `68217832AC/AB`, no KeySense) | [`B08V22CR4N`](https://www.amazon.com/dp/B08V22CR4N) | **`$31.45`** | `4.6★` (`250`) | Only 12 left in stock | **Brand-new aftermarket** (unprogrammed/virgin, ready for locksmith/AlfaOBD). Fits the OEM shell, so outer outline, button centers & CR2032 pocket match; internal IC/coil trace layout can vary slightly (`±1 mm` handled by our cradle). |
| **Backup (full stock, new)** | **SUPALAND** 7-Button Proximity Smart Key (`M3N-97395900`, `68217832AC/AB`, `433 MHz`, Supaland Official) | [`B0BG84JDWK`](https://www.amazon.com/dp/B0BG84JDWK) | **`$32.95`** | `4.5★` (`197`) | In Stock | **New aftermarket, "Ready to Program"**, uncut blade + battery/electronics pre-installed. Same `±1 mm` aftermarket PCB variance note. |
| **OEM-branded option (caveat)** | **Mopar OEM** 7-Button Smart Proximity Key Fob (`68217832AD` / `68217832-OE`, 3rd-party seller `RP_Accessories`) | [`B076T8F61S`](https://www.amazon.com/dp/B076T8F61S) | **`$35.99`** | `3.8★` (`141`) | Only 15 left in stock | Listed as OEM (uncut key included), which — if genuine Continental — matches `A2C97395900_01` 1:1. **Caveat:** 3rd-party seller at `$35.99` (vs. `$177.10` genuine new Mopar on [MoparPartsGiant](https://www.moparpartsgiant.com/parts/mopar-fob-integrated-key-fob~68217832ac.html)) and lower `3.8★` rating; listing does not explicitly say "virgin/unlocked" — verify with seller or test-program immediately before cracking open. |

*Non-Amazon verified OEM reference (if you want guaranteed genuine Continental `A2C97395900_01` PCB):* [CarAndTruckRemotes](https://www.carandtruckremotes.com/products/2017-chrysler-pacifica-smart-remote-key-fob) (`$50.95`, SKU `DJC-68217832AC`, In Stock, genuine OEM like-new; confirm unlocked/re-flashed) or [RemotesAndKeys](https://remotesandkeys.com/products/2017-chrysler-pacifica-smart-key-remote-5024) (`OEM Refurbished $59.95`, `OEM New $184.95`, `Aftermarket New $49.95`, all In Stock).

**How the enclosure handles `±1 mm` aftermarket PCB variance:** The cradle inner pocket is **`54.9 × 31.0 mm`** (`+1.0 mm` per side around `52.9 × 29.0 mm`), with `use_oem_pins = false` by default. Line the two mid-edge retaining walls and top hold-down pads with `1.0 mm` closed-cell EPDM/Poron foam strips (or adjust `fob_pcb_l`, `fob_pcb_w`, `fob_tol` in OpenSCAD after measuring your bare board). Keep the **uncut/cut mechanical emergency blade** out of the box (in your wallet or at home) as a dead-phone door backup, and **program + test the fob in the van before opening its shell**.

---

## 4. Complete Bill of Materials (Live-Verified Dec 28, 2026)

### 4.1 Direct-Plug Male J1962 OBD-II Connector Options (Choose One)
All three are **bare flanged J1962M 16-pin plugs** (`~41.0 × 18.5 mm` shroud, `~20.0 mm` incl. latch bump, `~41.5 × 19.5 mm` rear molded retention flange with `~1.8 mm` neck groove) that slide into the **exact same** ASA C-slot collar *(note: `DEV-09911` drops straight in with no trimming; both 90° PCB-mount options require trimming their protruding pin tails flush with the `−Y` flange edge — see below)*:

| Option | Part / SKU | Style | Price | Stock | Notes |
|---|---|---|---|---|---|
| **A. Recommended (US stock, lowest cost, no trim)** | [SparkFun `DEV-09911`](https://www.sparkfun.com/obd-ii-connector.html) | Bare **Type A (12 V)** male, short straight solder tails (`~4 mm`), mounted **90° perpendicular** to the flat box | **`$2.25`** | In Stock | Verified continuous Type A center tab & ruler photos (`~41 × 20 mm`). Straight tails stay inside the flange footprint (**no trimming needed**). Solder just 2 flexible 24 AWG wires (Pin 16 & Pin 4) bent 90° — **0 N** on PCB. |
| **B. True 90° right-angle (2-pack, Amazon)** | [MeitrciL 90° J1962M (`B0DHQTNH5G`)](https://www.amazon.com/dp/B0DHQTNH5G) | Bare **90° right-angle** gold-plated 16-pin J1962M (listed 12 V), ABS shell | **`$12.19` / 2-pk** (`$6.10/ea`, `+$1.99` ship) | In stock (ships 2–3 d) | No ratings yet. **Two fitment notes from product photos:** (1) shows a **split center tab** (Type B male; per SAE J1962 §5.1 Type B male mates with both Type A 12 V and Type B 24 V — verify on arrival); (2) the 90° PCB-mount pin tails bend **past the wide (`−Y`) flange edge** (`Y = 4.75 mm`), whereas `j1962_gate`'s inner lock skirt sits at `Y = 4.40 mm` (`0.35 mm` clearance) — **trim protruding 90° pin tails flush with the flange** (`Y ≥ 4.75 mm`) before inserting, and wire Pins 16 & 4 with short flexible jumpers (don't rigid-solder to carrier PCB). |
| **C. True 90° right-angle (single, Amazon)** | [Elecbee 90° J1962M (`B0CKMS9K6Z`)](https://www.amazon.com/dp/B0CKMS9K6Z) | Bare **90° right-angle** gold-plated 16-pin J1962M (listed 12 V) | **`$2.59`** (`+$9.02` ship) | In stock (ships 2–3 d) | No ratings yet. Same two photo-verified notes as Option B: **split center tab** (Type B male — verify on arrival) and **trim protruding 90° pin tails flush with the `−Y` flange edge** (`Y ≥ 4.75 mm`, `0.35 mm` to gate skirt at `Y = 4.40 mm`) before inserting; wire Pins 16 & 4 with flexible jumpers. |

*(Note: DigiKey/Elecbee direct storefronts returned Cloudflare `403` to automated checks, so only live-verified `HTTP 200` SparkFun and Amazon listings are linked above. Keep all 16 metal blades installed for firm anti-vibration retention in the port, leaving the 14 unused tails completely unconnected.)*

### 4.2 Core Electronics BOM (All In Stock)
| Ref | Component / MPN | Vendor & SKU (Link) | Pkg | Qty (2b / 6b) | Unit USD | MOQ | 2b MOQ Cart | 6b MOQ Cart | Stock |
|---|---|---|---|---:|---:|---:|---:|---:|---:|
| `J1` | Bare J1962M Type A plug (`DEV-09911`) | [SparkFun `DEV-09911`](https://www.sparkfun.com/obd-ii-connector.html) | Bare | 1 / 1 | `$2.2500` | 1 | `$2.25` | `$2.25` | In Stock |
| `U4` | **Seeed XIAO nRF52840** (BLE 5.4, `21×17.8 mm`) | [Seeed `102010448`](https://www.seeedstudio.com/Seeed-XIAO-BLE-nRF52840-p-5201.html) | SMD | 1 / 1 | `$10.9900`* | 1 | `$10.99` | `$10.99` | In Stock (US) |
| `U1` | **Pololu `D36V6F3`** (`4–50 V → 3.3 V`, `600 mA`) | [Pololu `#3791`](https://www.pololu.com/product/3791) | `13×10×3 mm` | 1 / 1 | `$6.9500` | 1 | `$6.95` | `$6.95` | In Stock |
| `F1` | Littelfuse `0466001.NRHF` (`1 A`, `63 V DC` fast fuse) | [LCSC `C151135`](https://www.lcsc.com/product-detail/C151135.html) | 1206 | 1 / 1 | `$0.0817` | 10 | `$0.82` | `$0.82` | 71,530 |
| `D1` | MDD `SS110` (`100 V`, `1 A` Schottky, rev-pol) | [LCSC `C2482`](https://www.lcsc.com/product-detail/C2482.html) | SMA | 1 / 1 | `$0.0195` | 50 | `$0.98` | `$0.98` | 550,000 |
| `D2` | Littelfuse `SMBJ24A` (`24 V` TVS, `Vc=38.9 V`, `Ir≤1 µA`) | [LCSC `C224017`](https://www.lcsc.com/product-detail/C224017.html) | SMB | 1 / 1 | `$0.1182` | 5 | `$0.59` | `$0.59` | 16,775 |
| `C1` | JIERR `ERA50V33M5X11` (`33 µF`, `50 V`, `105 °C`, laid flat) | [LCSC `C49256810`](https://www.lcsc.com/product-detail/C49256810.html) | `Ø5×11 mm` | 1 / 1 | `$0.0360` | 20 | `$0.72` | `$0.72` | 33,020 |
| `U2` | Microchip `MCP1700T-3002E/TT` (`3.0 V` LDO, `1.6 µA` Iq) | [LCSC `C62244`](https://www.lcsc.com/product-detail/C62244.html) | SOT-23 | 1 / 1 | `$0.5149` | 1 | `$0.51` | `$0.51` | 9,314 |
| `U3` | TI `TPS22919DCKR` (`1.5 A` load sw, QOD, `2 nA` ISD) | [LCSC `C2149796`](https://www.lcsc.com/product-detail/C2149796.html) | SC-70-6 | 1 / 1 | `$0.1311` | 5 | `$0.66` | `$0.66` | 61,560 |
| `K1–Kn` | Toshiba `TLP172AM(TPL,E` PhotoMOS (`60 V`, `−40..+110 °C`) | [LCSC `C2152276`](https://www.lcsc.com/product-detail/C2152276.html) | SOP-4 (SO6) | 2 / 6 | `$0.8845` | 1 | `$1.77` | `$5.31` | 14,564 |
| `D3` | LRC `LBAV199LT1G` (`85 V`, `5 nA` low-leak dual clamp) | [LCSC `C12740`](https://www.lcsc.com/product-detail/C12740.html) | SOT-23 | 1 / 1 | `$0.0359` | 20 | `$0.72` | `$0.72` | 117,040 |
| `R1` | YAGEO `RC0805FR-072M2L` (`2.2 MΩ`, `1%`, `150 V`) | [LCSC `C137552`](https://www.lcsc.com/product-detail/C137552.html) | 0805 | 1 / 1 | `$0.0031` | 100 | `$0.31` | `$0.31` | 16,100 |
| `R2` | YAGEO `RC0805FR-07180KL` (`180 kΩ`, `1%`, `150 V`) | [LCSC `C137586`](https://www.lcsc.com/product-detail/C137586.html) | 0805 | 1 / 1 | `$0.0101` | 50 | `$0.51` | `$0.51` | 58,750 |
| `R3` | YAGEO `RC0805FR-07100KL` (`100 kΩ`, `1%`, `ON` pull-down) | [LCSC `C96346`](https://www.lcsc.com/product-detail/C96346.html) | 0805 | 1 / 1 | `$0.0032` | 100 | `$0.32` | `$0.32` | 2,873,000 |
| `R4–Rn` | UNI-ROYAL `0805W8F3300T5E` (`330 Ω`, `1%`, LED limit) | [LCSC `C17630`](https://www.lcsc.com/product-detail/C17630.html) | 0805 | 2 / 6 | `$0.0029` | 100 | `$0.29` | `$0.29` | 488,200 |
| `C2,C3` | FH `0805B104K500NT` (`100 nF`, `50 V`, X7R) | [LCSC `C38141`](https://www.lcsc.com/product-detail/C38141.html) | 0805 | 2 / 2 | `$0.0052` | 100 | `$0.52` | `$0.52` | 3,608,400 |
| `C4,C5` | Samsung `CL21B105KOFNNNE` (`1 µF`, `16 V`, X7R) | [LCSC `C24123`](https://www.lcsc.com/product-detail/C24123.html) | 0805 | 2 / 2 | `$0.0146` | 10 | `$0.15` | `$0.15` | 306,430 |
| `C6` | Samsung `CL21B106KOQNNNE` (`10 µF`, `16 V`, X7R) | [LCSC `C95841`](https://www.lcsc.com/product-detail/C95841.html) | 0805 | 1 / 1 | `$0.0382` | 10 | `$0.38` | `$0.38` | 444,070 |
| **Total** | **Core electronics (unrounded sum)** | — | — | — | **`$23.00` / `$26.55`** | — | **`$29.42`** | **`$32.96`** | — |

*\*Seeed `102010448` is `$10.99` from the US warehouse (`$9.90` China/Germany). Unrounded totals: 2-btn per-unit `$22.9963` (MOQ cart `$29.4234`); 6-btn per-unit `$26.5459` (MOQ cart `$32.9614`). Individual rounded MOQ cells differ by `$0.02` due to half-cent rounding (e.g. `50 × $0.0195 = $0.975`). Swapping `J1` to `B0DHQTNH5G` 90° 2-pack: `$26.84` / `$30.39` per-unit (`$39.36` / `$42.90` cart). Swapping to `B0CKMS9K6Z` 90°: `$23.34` / `$26.89` per-unit (`$29.76` / `$33.30` cart).*

### 4.3 PCB, Enclosure Hardware, Filament & Consumables
| Item | Spec / SKU (Link) | Qty Used | Per-Unit Share | Pack Price | Stock |
|---|---|---:|---:|---:|---|
| Carrier PCB (`40 × 37 × 1.6 mm`, 2-layer FR-4) | [JLCPCB](https://jlcpcb.com/) ("From `$2.00 / 5 pcs`") | 1 | `$0.40` | `$2.00` (5 pcs) | Made to order |
| Brass heat-set inserts (`M2 × 3 × 3 mm`) | [HANGLIFE `B0CS6XJSSL`](https://www.amazon.com/dp/B0CS6XJSSL) (`4.7★`, `1,380` ratings) | 4 | `$0.36` | `$8.99` (100 pcs) | Only 16 left |
| Socket head cap screws (`M2 × 8 mm` SHCS) | [Bambu Lab `AA023`](https://us.store.bambulab.com/products/m2-socket-head-cap-machine-screws-shcs?id=42341511430280) | 4 | `$0.21` | `$1.05` (20 pcs) | In Stock |
| **Neat ASA filament (Black, `1.75 mm`, NO CF)** | [Polymaker ASA Black `PF01001`](https://shop.polymaker.com/products/asa) *(Jet Black `PF01044` `$26.99` also in stock; Amazon `$24.48` in §4.5)* | `43.44 g` | `$1.13` | `$25.99` (1 kg) | **In Stock** |
| 30 AWG wire-wrap wire (fob leads) | [Adafruit `#1446`](https://www.adafruit.com/product/1446) (200 m, blue) *(or stranded silicone in §4.5)* | `~1 m` | `<$0.05` | `$7.50` (200 m) | In Stock |
| 24 AWG silicone wire (J1962 power jumpers) | [BNTECHGO `B01CQJF3BS`](https://www.amazon.com/dp/B01CQJF3BS) (red/black, `10 ft` ea, `−60..+200 °C`) | `~15 cm` | `<$0.20` | `$6.98` (20 ft) | In Stock |
| Closed-cell foam tape (fob & carrier hold-down) | [Yotache `B082F37WJH`](https://www.amazon.com/dp/B082F37WJH) (CR/neoprene, `1 in × 1/16 in × 33 ft`; `1.59 mm` compresses into `1.0 mm` gap) | `~10 cm` | `<$0.20` | `$15.18` (33 ft) | In Stock |
| *Out-of-stock note:* Bambu ASA Black `45101` | [Bambu Lab `45101`](https://us.store.bambulab.com/products/asa-filament?id=41227780817032) (`HDT 100 °C`, `$17.99` sale / `$29.99` typ) | — | — | — | **Sold Out** (use Polymaker `PF01001`) |

*All-in per-unit build cost (electronics + PCB + M2 hardware + `43.44 g` ASA @ `$25.99/kg`, excl. wire/foam/donor fob/shipping): **`$25.09` (2-btn, `$25.0948`)** / **`$28.64` (6-btn, `$28.6444`)**. Electronics + JLCPCB 5-pack MOQ cart: **`$31.42` (2-btn)** / **`$34.96` (6-btn)**.*

### 4.4 Verified Alternatives & Rejected Parts (Why We Picked Each)
- **Buck `U1` — honest `Iq` disclosure:** [Pololu `D36V6F3` (`#3791`)](https://www.pololu.com/product/3791/specs) is rated `4–50 V`, `< 0.1 mA` (`100 µA`) max, `< 2 µA` shutdown. Reading Pololu's [official `Iq` graph](https://a.pololu-files.com/picture/0J9276.1200.png?d675910d3bbe2c407ac671d66e89e6fc) directly, **`Iq` is `56.7 µA` at `12.0 V` and `56.0 µA` at `12.6 V`** (it crosses `< 50 µA` only above `~18 V`: `48.7 µA` @ `18 V`). It is still our primary pick because it is a tiny, ready-made `50 V` module (`$6.95`, zero inductor layout) and keeps total sleep drain at `76.2 µA` (`~3.9×` below `0.3 mA`).
  - *Strictly `< 50 µA` custom-PCB alternative:* [TI `LM5164`](https://www.ti.com/product/LM5164) ([`LM5164DDAT`, LCSC `C2071198`](https://www.lcsc.com/product-detail/C2071198.html), `$4.88`, `258` in stock, `6–100 V`, **`10 µA` typ `Iq`**) — cuts total sleep drain to **`30.2 µA`** (requires external inductor + passives on the custom PCB).
  - *Rejected:* [TI `TPS62933`](https://www.ti.com/product/TPS62933) (`12 µA` `Iq`, **only `30 V` max `Vin`** — fails the `≥ 36 V` automotive load-dump rule!); [Pololu `D24V5F3` (`#2842`)](https://www.pololu.com/product/2842/specs) (`36 V`, `0.2 mA` max `Iq`, `$8.95` — worse than `D36V6F3`); [Pololu `D36V6F5` (`#3792`)](https://www.pololu.com/product/3792) (`5 V`, `72.0 µA` @ `12.6 V`, plus feeding XIAO `VBUS` wastes `50 µA` in its `100 kΩ` pull-down and wakes `BQ25101`).
- **TVS `D2`:** `SMBJ24A` (`Vrwm = 24 V`, `Vc = 38.9 V @ 15.5 A`) survives a `24 V` dual-battery jump-start without blowing `F1` while clamping `11.1 V` below `D36V6F3`'s `50 V` limit. Alt for `36 V` bucks: Littelfuse [`SMBJ18A` (`C151256`)](https://www.lcsc.com/product-detail/C151256.html) (`$0.1447`, `Vc = 29.2 V`, `24,325` in stock).
- **Fuse `F1`:** Fast-blow `0466001.NRHF` (`1 A`, `63 V DC`) protects the `24 AWG` jumpers and clears well below the van's `10 A` `F28` fuse. Resettable PTC alt: LUTE [`1812L050/60GR` (`C19078719`)](https://www.lcsc.com/product-detail/C19078719.html) (`60 V`, `0.5 A` hold / `1 A` trip, `$0.0617`, `76,680` in stock).
- **Bulk cap `C1`:** Pololu recommends `≥ 33 µF` electrolytic close to `VIN` to damp destructive LC spikes on inductive leads. Radial `ERA50V33M5X11` laid flat is **`5.0 mm` tall** (saves `2.7 mm` vs. vertical SMD [`RVT1H330M0607`, `C72509`](https://www.lcsc.com/product-detail/C72509.html), `7.7 mm` tall, `$0.0403`).
- **LDO `U2` & load switch `U3`:** Through-hole LDO alt [`MCP1700-3002E/TO` (`C185558`)](https://www.lcsc.com/product-detail/C185558.html) (`$0.4751`, `72` in stock). [TI `TPS22919`](https://www.ti.com/product/TPS22919) beats a bare [`AO3401A` (`C15127`)](https://www.lcsc.com/product-detail/C15127.html) (`$0.0795`, `950,865` in stock) because it integrates **`24 Ω` Quick Output Discharge (QOD)** (`5τ = 1.20 ms` on `10 µF` `C6`, cleanly killing the fob rail to `0 V` so it cannot linger alive on bulk capacitance), inrush control, short-circuit protection, and `2 nA` typ `ISD`.
- **Button switches `K1–K6`:** Toshiba `TLP172AM` (`$0.8845`, `−40..+110 °C`, `3.75 kVrms`, `RON ≤ 2 Ω`, `IFT ≤ 3 mA`, `IOFF = 0.1 nA typ`) is chosen over Panasonic [`AQY212GSX` (`C415471`)](https://www.lcsc.com/product-detail/C415471.html) (`$1.7188`, `−40..+85 °C`, `+$1.67` 2b / `+$5.01` 6b) and Toshiba [`TLP241A(TP1,F` (`C2152214`)](https://www.lcsc.com/product-detail/C2152214.html) (`$1.6977`, `−20..+85 °C`) for higher cabin-heat margin (`+110 °C`) and half the price. **Why PhotoMOS over `CD4066`?** Galvanic isolation guarantees **zero back-powering** of the `0 V` fob through ESD diodes and works on any scanned key-matrix polarity. (If using an analog switch, prefer [`SN74LV4066ADR`, `C2673268`](https://www.lcsc.com/product-detail/C2673268.html), `2–5.5 V`, `21 Ω`, `$0.4544`, powered from always-on `3.3 V` — not [`CD4066BM96`, `C54755`](https://www.lcsc.com/product-detail/C54755.html), `$0.1788`, which is marginal at `3.0 V` min.)
- **ADC clamp `D3`:** `LBAV199LT1G` (`5 nA` max leakage → only **`0.83 mV` ADC / `11.0 mV` battery skew**). Do **not** use a `BAT54S` Schottky here: `2 µA` reverse leakage across `R_th = 166.4 kΩ` would skew the reading by **`332.8 mV` (`4.40 V` at the battery!)**.

### 4.5 Amazon-First Shopping List (Ready to Buy)

*Every Amazon `/dp/` link below was live-verified `HTTP/1.1 200` on its main-frame request via headless Chrome on Dec 28, 2026 (all prices are **one-time purchase**, not Subscribe & Save, excl. tax/shipping). **Bottom line:** buy the **9 big/mechanical items on Amazon** (`$133.24`, skipping anything you already own), then grab the **specialty automotive electronics in 2 tiny authentic orders** — Pololu (`$6.95`) + LCSC (`$9.23` 2-btn / `$12.77` 6-btn) — plus the `$2.00` JLCPCB custom PCB (or order the same MPNs from DigiKey/Mouser for US-stocked authorized shipping). Trying to buy the 15 SMD parts on Amazon instead costs **`$132.82+`** in mostly unrated 3rd-party packs and **still** lacks `TPS22919`, `2.2 MΩ`, and `180 kΩ`.*

#### A. Primary Amazon Cart (9 Items — Clean, Authentic Listings)
| # | Item & What It Does | Amazon Listing (ASIN & Seller) | Buy Qty (Used) | Price (1-Time) | Rating | Stock / Notes |
|---|---|---|---:|---:|---|---|
| 1 | **Donor 7-btn smart key fob** (`M3N-97395900`, virgin) — sacrificial fob PCB inside box | [Keyless2Go `B08V22CR4N`](https://www.amazon.com/dp/B08V22CR4N) | 1 (1) | **`$31.45`** | `4.6★` (`250`) | Only 12 left. Backup: [SUPALAND `B0BG84JDWK`](https://www.amazon.com/dp/B0BG84JDWK) (`$32.95`, `4.5★/197`, In Stock). OEM-branded (3P caveat, §3): [`B076T8F61S`](https://www.amazon.com/dp/B076T8F61S) (`$35.99`, `3.8★/141`, 15 left). |
| 2 | **BLE MCU** (`U4`) — authenticates phone, gates fob power & pulses buttons | [Seeed XIAO nRF52840 `B09T9VVQG7`](https://www.amazon.com/dp/B09T9VVQG7) *(Seeed Studio Official, ships from Amazon)* | 1 (1) | **`$16.99`** | `4.5★` (`129`) | Orderable, est. Jan 13–25 (**unsoldered** — avoid pre-soldered [`B0DRNTBPNT`](https://www.amazon.com/dp/B0DRNTBPNT) `$17.99`, whose headers won't fit the `15 mm` box). Faster/cheaper direct: [Seeed `102010448`](https://www.seeedstudio.com/Seeed-XIAO-BLE-nRF52840-p-5201.html) (`$10.99`, US In Stock). |
| 3 | **90° male J1962 OBD-II plug** (`J1`) — direct plug, power-only (Pins 16 & 4) | [MeitrciL 90° 2-pk `B0DHQTNH5G`](https://www.amazon.com/dp/B0DHQTNH5G) | 1 pk (1 of 2) | **`$12.19`** *(`+$1.99` ship)* | No ratings | In stock (ships 2–3 d). Split Type B tab; **trim 90° pin tails flush w/ `−Y` flange** (§4.1). Alt: [Elecbee `B0CKMS9K6Z`](https://www.amazon.com/dp/B0CKMS9K6Z) (`$2.59 + $9.02` ship). **No-trim pick:** [SparkFun `DEV-09911`](https://www.sparkfun.com/obd-ii-connector.html) (`$2.25` direct). |
| 4 | **Neat black ASA filament** (`1.75 mm`, `1 kg`, **NO CF**) — `80 °C`-safe RF-transparent shell | [Polymaker ASA Black `PF01001` `B09DKPYYBP`](https://www.amazon.com/dp/B09DKPYYBP) *(Polymaker LLC)* | 1 spool (`43.44 g`) | **`$24.48`** | `4.5★` (`2,537`) | In Stock (cheaper than `$25.99` direct!). Jet Black `PF01044`: [`B0BT9GTN34`](https://www.amazon.com/dp/B0BT9GTN34) (`$24.29`, In Stock). |
| 5 | **Brass heat-set inserts** (`M2 × 3 × 3 mm`) — 4 threaded bosses in `top_shell` | [HANGLIFE 100-pk `B0CS6XJSSL`](https://www.amazon.com/dp/B0CS6XJSSL) | 1 pk (4) | **`$8.99`** | `4.7★` (`1,380`) | Only 16 left. |
| 6 | **M2 × 8 mm SHCS screws** — 4 flush lid fasteners (matches `Ø4.3 × 2.2 mm` counterbore) | [HEXPHANT 50-pk `B0GHYGPGTW`](https://www.amazon.com/dp/B0GHYGPGTW) *(hexphant US, black-oxide 304 SS + hex key)* | 1 pk (4) | **`$6.69`** | `4.7★` (`125`) | In Stock (verify head `≤ Ø3.8 × 2.0 mm`). Alt w/ stated `Ø3.80 × 1.93 mm` head: [iexcell 100-pk `B0D4JMPT86`](https://www.amazon.com/dp/B0D4JMPT86) (`$8.68`, `4.8★/1,611`, 12.9 alloy, Only 9 left). |
| 7 | **30 AWG stranded silicone wire** — flexible leads to fob battery pads & tact switches | [Fermerry 6-color × 25 ft `B089CXFH4H`](https://www.amazon.com/dp/B089CXFH4H) *(Fermerry Technology)* | 1 kit (`~1 m`) | **`$10.29`** | `4.7★` (`617`) | In Stock. `200 °C` silicone, `OD 0.8 mm`, incl. 18 pcs heat-shrink (better vibration fatigue than solid wire-wrap). |
| 8 | **24 AWG stranded silicone wire** — red/black flexible jumpers from J1962 Pins 16 & 4 | [BNTECHGO R/B × 10 ft `B01CQJF3BS`](https://www.amazon.com/dp/B01CQJF3BS) *(BNTECHGO-US)* | 1 kit (`~15 cm`) | **`$6.98`** | `4.5★` (`246`) | In Stock. `−60..+200 °C`, `600 V`, `OD 1.6 mm`. |
| 9 | **Closed-cell foam tape** — cushions & holds down fob + carrier PCBs in `1.0 mm` gaps | [Yotache CR/Neoprene `B082F37WJH`](https://www.amazon.com/dp/B082F37WJH) *(YoTache, `1 in × 1/16 in × 33 ft`)* | 1 roll (`~10 cm`) | **`$15.18`** | `4.4★` (`8,145`) | In Stock (`1.59 mm` compresses snugly into `1.0 mm` gap; flame-retardant CR/neoprene). Exact-`1 mm` alts: [silicone sponge `B0GYDZB864`](https://www.amazon.com/dp/B0GYDZB864) (`$13.50`, `5.0★/1`, ships 3–4 d) or budget [uxcell EVA `B07L6M4PN1`](https://www.amazon.com/dp/B07L6M4PN1) (`$5.89`, `4.5★/467` — EVA softens more in hot cabins). |
| — | **Amazon Cart Subtotal** | — | — | **`$133.24`** | — | `+$1.99` ship on `B0DHQTNH5G` = **`$135.23`** *(or `$123.95` w/ EVA foam; `$121.05` if buying `DEV-09911` at SparkFun)*. |

**Optional Amazon extras (`$15.68` combined):**
- **Bench-prototype perfboard:** [ELEGOO 32-pc FR-4 kit `B072Z7Y19F`](https://www.amazon.com/dp/B072Z7Y19F) (`$9.99`, `4.8★/2,090`, In Stock, incl. `4×6 cm`) or [LAMPVPATH 4-pk `4×6 cm` `B07Y3PVDMZ`](https://www.amazon.com/dp/B07Y3PVDMZ) (`$6.39`, `4.6★/225`, In Stock). **⚠️ SMD fitment note:** The BOM's `SC-70-6` `TPS22919`, `SOT-23` `MCP1700`/`LBAV199`, `SO6` `TLP172AM`, `1206` fuse, `SMA`/`SMB` diodes, and `0805` passives **require the custom `40 × 37 mm` JLCPCB PCB** to fit the `15 mm` enclosure — they do *not* drop onto `2.54 mm` perfboard without SMD-to-DIP breakout adapters or through-hole equivalents (e.g., `MCP1700-3002E/TO`, DIP-4 PhotoMOS) for bench testing!
- **Polyimide (Kapton-style) tape:** [VCHOMY 2-roll `10 mm × 33 m` `B0C9PMHWGS`](https://www.amazon.com/dp/B0C9PMHWGS) (`$5.69`, `4.6★/242`, In Stock) — insulates fob solder joints and holds `C1` flat.

#### B. Specialty Electronics (Safer Authentic Source) vs. Amazon Alternatives
| Ref / Role | Recommended Authentic Source (Buy This) | 2b / 6b Cart | Live-Checked Amazon Alternative (if any) & Caveat |
|---|---|---:|---|
| `U1` `50 V → 3.3 V` low-`Iq` buck | [Pololu `D36V6F3` `#3791`](https://www.pololu.com/product/3791) *(qty 1, In Stock)* | `$6.95` | **`D36V6F3` not sold on Amazon.** Closest: [Pololu `D24V5F3` `B07K8VXYQV`](https://www.amazon.com/dp/B07K8VXYQV) (`$17.99`, `4.0★/11`, Only 20 left, 3P `HOMETIGO`) — **only `36 V` max & `0.2 mA` max `Iq`; MUST swap `SMBJ24A` → `SMBJ18A` (`Vc = 29.2 V`)!** |
| Carrier PCB (`40×37×1.6 mm`, notched) | [JLCPCB](https://jlcpcb.com/) *(2-layer FR-4, 5 pcs)* | `$2.00` | Custom PCB required for SMD `15 mm` build (see perfboard warning above). |
| `F1` `1 A 63 V` fast fuse (1206) | [Littelfuse `0466001.NRHF` (`C151135`)](https://www.lcsc.com/product-detail/C151135.html) *(MOQ 10)* | `$0.82` | [MECCANIXITY 30-pk `B0H6XRB834`](https://www.amazon.com/dp/B0H6XRB834) (`$6.99 + $1.10` ship, **no ratings**, Only 3 left) — prefer genuine Littelfuse for car safety. |
| `D1` `100 V 1 A` Schottky (SMA) | [MDD `SS110` (`C2482`)](https://www.lcsc.com/product-detail/C2482.html) *(MOQ 50)* | `$0.98` | [Chanzon 100-pk `B079KJR28H`](https://www.amazon.com/dp/B079KJR28H) (`$4.99`, `4.1★/5`, In Stock, Chanzon) — usable, `5×` LCSC price. |
| `D2` `24 V` TVS diode (SMB) | [Littelfuse `SMBJ24A` (`C224017`)](https://www.lcsc.com/product-detail/C224017.html) *(MOQ 5)* | `$0.59` | [Vishay `SMBJ24A-E3/52` 5-pk `B011NAFGUY`](https://www.amazon.com/dp/B011NAFGUY) (`$13.56 + $1.99` ship, `5.0★/2`, 3P `Monody Trading`, ships 2–3 d) — `23×` LCSC price. |
| `C1` `33 µF 50 V 105 °C` (`Ø5×11`) | [JIERR `ERA50V33M5X11` (`C49256810`)](https://www.lcsc.com/product-detail/C49256810.html) *(MOQ 20)* | `$0.72` | [E-Projects 5-pk `B07YDWWPVR`](https://www.amazon.com/dp/B07YDWWPVR) (`$6.61`, `4.1★/38`, Only 16 left) — *"Manufacturer: Various"*; verify diameter `≤ 6.3 mm` (`8 mm` won't fit `7.9 mm` headroom). |
| `U2` `3.0 V` LDO (`1.6 µA` `Iq`) | [Microchip `MCP1700T-3002E/TT` (`C62244`)](https://www.lcsc.com/product-detail/C62244.html) *(qty 1, SOT-23)* | `$0.51` | [`MCP1700-3002E/TO` `B00AZV766U`](https://www.amazon.com/dp/B00AZV766U) (`$18.00 + $1.88` ship, **no ratings**, Only 1 left, 3P `Commerbest Trading`, **TO-92** not SOT-23) — `35×` LCSC price; buy LCSC/DigiKey/Mouser! |
| `U3` Fob load switch w/ QOD | [TI `TPS22919DCKR` (`C2149796`)](https://www.lcsc.com/product-detail/C2149796.html) *(MOQ 5, SC-70-6)* | `$0.66` | **`TPS22919` not sold on Amazon.** Bare P-MOSFET fallback: [`AO3401A` 100-pk `B08RHFLH1K`](https://www.amazon.com/dp/B08RHFLH1K) (`$6.49`, `4.8★/30`, Only 20 left, 3P) — **lacks `24 Ω` QOD**, inrush limit & short-circuit protection (needs gate pull-up + bleeder). |
| `K1–Kn` PhotoMOS relays (2 or 6) | [Toshiba `TLP172AM` (`C2152276`)](https://www.lcsc.com/product-detail/C2152276.html) *(qty 2 / 6, SO6)* | `$1.77` / `$5.31` | [`TLP172AM` 10-pk `B0H4YY6DKF`](https://www.amazon.com/dp/B0H4YY6DKF) (`$48.60`, **no ratings**, 3P, ships 2–3 d) or [`AQY212GS` 10-pk `B0C7N8TFNB`](https://www.amazon.com/dp/B0C7N8TFNB) (`$5.52 + $5.50` ship, **no ratings**, 3P, ships 4–5 d) — counterfeit risk; buy genuine Toshiba! *(Non-isolated DIP-14 [`CD4066BE` `B09KHCBY2G`](https://www.amazon.com/dp/B09KHCBY2G), `$7.99`, `5.0★/13`, In Stock, is marginal at `3.0 V` — not recommended, §4.4.)* |
| `D3` `5 nA` dual clamp (SOT-23) | [LRC `LBAV199LT1G` (`C12740`)](https://www.lcsc.com/product-detail/C12740.html) *(MOQ 20)* | `$0.72` | [`BAV199` 20-pk `B0GVYNGSLR`](https://www.amazon.com/dp/B0GVYNGSLR) (`$9.00 + $2.00` ship, **no ratings**, 3P, In Stock) — buy LCSC/DigiKey/Mouser. |
| `R1–R9` `0805` `1%` resistors | LCSC [`C137552`](https://www.lcsc.com/product-detail/C137552.html) + [`C137586`](https://www.lcsc.com/product-detail/C137586.html) + [`C96346`](https://www.lcsc.com/product-detail/C96346.html) + [`C17630`](https://www.lcsc.com/product-detail/C17630.html) | `$1.43` | [Chanzon 1200-pk `0805` `±1%` `B08RYMY6XK`](https://www.amazon.com/dp/B08RYMY6XK) (`$8.59`, `4.6★/233`, In Stock) — has `100 kΩ` & `330 Ω`, **missing `2.2 MΩ` & `180 kΩ`!** |
| `C2–C6` `0805` X7R MLCCs | LCSC [`C38141`](https://www.lcsc.com/product-detail/C38141.html) + [`C24123`](https://www.lcsc.com/product-detail/C24123.html) + [`C95841`](https://www.lcsc.com/product-detail/C95841.html) | `$1.05` | [Chanzon 1000-pk `0805` X7R `B0G58TZR67`](https://www.amazon.com/dp/B0G58TZR67) (`$9.99`, `4.8★/10`, In Stock) — `100 nF 50 V`, `1 µF 25 V`, **`10 µF 10 V`** (vs. `16 V` LCSC; `±20%`). |
| — | **Specialty Subtotal** *(Pololu `$6.95` + JLCPCB `$2.00` + LCSC `$9.23` / `$12.77` unrounded)* | **`$18.18` / `$21.72`** | *Amazon 10-pack SMD alt sum: `$132.82` + `$6.97` listed ship (still missing `TPS22919`, `2.2 MΩ`, `180 kΩ`, and `D36V6F3`!).* |

*Combined **Amazon-First + Specialty Grand Total** (excl. shipping/tax, incl. donor fob & full `1 kg` ASA spool): **`$151.42` (2-btn)** / **`$154.96` (6-btn)** (unrounded LCSC: `$9.2334` / `$12.7714`; rounded LCSC row cells sum `$0.02` higher per §4.2; `R1–R9` unrounded `$1.425`, `C2–C6` unrounded `$1.048`). With budget EVA foam `B07L6M4PN1`: **`$142.13` / `$145.67`**. Note: if you prefer a single US-stocked authorized distributor instead of LCSC, search the exact MPNs from §4.2 on DigiKey or Mouser (DigiKey blocked automated checks with `403` and Mouser was not scraped, so no unverified links are included).*

---

## 5. Electrical Design, Wiring Schematic & Pinout

![Fig 3 — Electrical Wiring Schematic & State Machine v1.1](images/fig3_wiring_schematic.png)

### 5.1 Key Electrical Verification Checks
- **Protection chain order:** `J1 Pin 16 → F1 (1 A, 63 V) → D1 (SS110, 100 V Schottky) → [D2 SMBJ24A to GND ‖ C1 33 µF 50 V ‖ C2 100 nF 50 V] → U1 D36V6F3 VIN`. Placing `D1` *before* unidirectional `D2` blocks reverse polarity up to `−100 V` without forward-biasing `D2` and blowing `F1`.
- **LDO dropout headroom ([MCP1700 datasheet](https://ww1.microchip.com/downloads/aemDocuments/documents/APID/ProductDocuments/DataSheets/MCP1700-Data-Sheet-20001826F.pdf)):** `D36V6F3` min output (`3.3 V − 4%`) = `3.168 V`. `MCP1700-3002E` max `VOUT` (`+3%`) = `3.090 V`. Datasheet dropout is `178 mV typ / 350 mV max @ 250 mA` (linearly scaled to `20 mA` fob TX peak: `14.2 mV typ / 28.0 mV max`) → **`+50.0 mV` worst-case margin** (and `~286 mV` nominal).
- **High-Z battery-sense divider (`R1 = 2.2 MΩ`, `R2 = 180 kΩ`, `1%`, `C3 = 100 nF`):** `R_tot = 2.38 MΩ`, ratio `0.075630`, `R_th = 166.39 kΩ`, `τ = 16.64 ms` (`5τ = 83.2 ms`). `C3` supplies the nRF52840 SAADC sampling capacitor cleanly (use `TACQ = 40 µs`, `0.6 V` internal ref, `1/3` gain → `1.8 V` FS = `23.80 V` max, `5.81 mV/LSB` at 12-bit; or `1/4` gain → `2.4 V` FS = `31.73 V` max, `7.75 mV/LSB` to cover `24 V` jump-starts).
  - `V_PROT = 11.8 V` → `0.892 V` (`4.96 µA`) · *with `D1` `Vf ≈ 0.25 V`, `11.8 V` battery ≈ `11.55 V` at `V_PROT` → `0.874 V` (calibrate once with a DMM!)*
  - `V_PROT = 12.2 V` → `0.923 V` · `12.6 V` → `0.953 V` (`5.29 µA`; `12.35 V` → `0.934 V`) · `13.4 V` → `1.013 V` · `14.4 V` → `1.089 V`
  - `V_PROT = 38.9 V` (TVS clamp) → **`2.942 V < 3.3 V`** (stays safely below `VDD` even during a clamped load dump!). Even at `50.0 V`, clamp current into `3.6 V` is only `1.09 µA`.
- **PhotoMOS LED drive (`R4–R9 = 330 Ω`):** `TLP172AM` requires `IFT ≤ 3 mA` (recommended `IF = 5–25 mA`, `7.5 mA` typ; `VF = 1.1–1.4 V`, `1.27 V` typ). With `330 Ω` and nRF52840 GPIO set to **high-drive (`H0H1`)**: `IF = 6.15 mA` typ (`4.85 mA` at `VOH = 3.0 V, VF = 1.4 V`; `6.67 mA` at `3.3 V, 1.1 V`). At stacked worst-case `D36V6F3` `−4%` (`3.168 V`), `H0H1` `VOH = VDD − 0.4 V = 2.768 V`, and `VF = 1.4 V`, `330 Ω` yields **`4.15 mA`** — still `> 3 mA` `IFT` max, though slightly below Toshiba's `5 mA` recommended minimum (swap to `270 Ω` for **`5.07 mA` worst / `7.52 mA` typ / `8.15 mA` max** if you want full `≥ 5 mA` margin over aging and temperature). Pulse **only one button at a time**.
- **XIAO `3V3` powering ([XIAO v1.1 schematic](https://files.seeedstudio.com/wiki/XIAO-BLE/Seeed-Studio-XIAO-nRF52840-Sense-v1.1.pdf), [Wiki](https://wiki.seeedstudio.com/XIAO_BLE/)):** Feed `D36V6F3` `3.3 V` into `3V3` (leaving `5V/VBUS` and `BAT+` unconnected). Onboard Schottky `D1` blocks back-feed into `VBUS` and its `100 kΩ` pull-down; however, onboard LDO `U6`'s body diode can still bias `VIN`/`VBAT` through `Q1` (`R8` pulls `Q1`'s gate to `0 V`), so bench-verify `3V3`-fed sleep current with `P0.14` Hi-Z/HIGH (§8.6c). In firmware: (1) put the onboard `2 MB` QSPI flash into Deep Power-Down (`0xB9`), (2) keep `P0.14` (`READ_BAT_ENABLE`) Hi-Z/HIGH, (3) disable RGB LEDs, (4) enable nRF52840 internal DC/DC. **Never connect USB-C while plugged into OBD-II 12 V** — and note that plugging USB-C in even while *unplugged* from OBD-II can back-feed `3.3 V` into `D36V6F3` `VOUT` (`VIN = 0`), so **flash the XIAO before soldering or place a `3V3` solder jumper between `U1 VOUT` and `U4 3V3`** (open it for USB-C recovery; use BLE OTA DFU for routine updates).

### 5.2 Exact Pinout & Wiring Table
| From (Part / Pin) | Net | To (Part / Pin) | Build | Notes |
|---|---|---|---|---|
| `J1` Pin 16 | `+12V_RAW` | `F1` → `D1` (anode) | All | `24 AWG` flexible jumper (red) |
| `J1` Pin 4 | `GND` | Carrier `GND` plane | All | `24 AWG` flexible jumper (black); **Pin 5 = `NC`!** |
| `D1` (cathode) | `V_PROT` | `D2` (cathode), `C1+`, `C2`, `R1`, `U1 VIN` | All | `D2` anode, `C1−`, `C2` to `GND`; `U1 SHDN` float |
| `U1 VOUT` | `+3.3V` | `U4 3V3` *(via opt. solder jumper)*, `U2` Pin 3 (`VIN`), `C4`, `D3` Pin 2 | All | `U2` SOT-23: `1=GND, 2=VOUT, 3=VIN` |
| `U2` Pin 2 (`VOUT`) | `+3.0V` | `C5` (`1 µF`), `U3` Pin 1 (`IN`) | All | `U3` SC-70-6: `1=IN, 2=GND, 3=ON, 4=NC, 5=QOD, 6=VOUT` |
| `U3` Pin 6 (`VOUT`) + Pin 5 (`QOD`) | `+3.0V_FOB` | `C6` (`10 µF`), Fob CR2032 `+` side clip | All | Tie `QOD` directly to `VOUT` (`24 Ω` discharge); `30 AWG` |
| Carrier `GND` | `GND` | Fob CR2032 `−` center spring | All | Verify fob `+`/`−` with DMM; **remove CR2032 cell!** |
| `R1`/`R2` junction | `VBAT_SENSE` | `U4 D0` (`P0.02/AIN0`), `C3`, `D3` Pin 3 | All | `D3` `LBAV199LT1G` SOT-23 ([LRC Rev.O](https://datasheet.lcsc.com/datasheet/pdf/e75e83c624074d44b75611b0fe98ac5f.pdf?productCode=C12740)): `1=A→GND, 2=K→+3.3V, 3=common (K1/A2)→VBAT_SENSE` |
| `U4 D1` (`P0.03`) | `FOB_EN` | `U3` Pin 3 (`ON`), `R3` (`100 kΩ` to `GND`) | All | Active-HIGH; `0 V` in sleep |
| `U4 D2` (`P0.28`) | `BTN_UNLOCK` | `R4` (`330 Ω`) → `K1` Pin 1; `K1` Pins 4,6 → `SW2` | **2b & 6b** | `TLP172AM` SO6: `1=A, 3=K→GND, 4/6=Drain` (no pins 2,5!) |
| `U4 D3` (`P0.29`) | `BTN_LOCK` | `R5` (`330 Ω`) → `K2` Pin 1; `K2` Pins 4,6 → `SW1` | **2b & 6b** | `1×` `150 ms` pulse |
| `U4 D4` (`P0.04`) | `BTN_LIFT` | `R6` (`330 Ω`) → `K3` Pin 1; `K3` Pins 4,6 → `SW4` | 6b opt. | `×2` pulse (`150 ms` ON / `300 ms` OFF / `150 ms` ON) |
| `U4 D5` (`P0.05`) | `BTN_START` | `R7` (`330 Ω`) → `K4` Pin 1; `K4` Pins 4,6 → `SW3` | 6b opt. | `×2` pulse (Lock first if required by vehicle) |
| `U4 D6` (`P1.11`) | `BTN_SLIDE_L` | `R8` (`330 Ω`) → `K5` Pin 1; `K5` Pins 4,6 → `SW6` | 6b opt. | `×2` pulse |
| `U4 D7` (`P1.12`) | `BTN_SLIDE_R` | `R9` (`330 Ω`) → `K6` Pin 1; `K6` Pins 4,6 → `SW5` | 6b opt. | `×2` pulse |
| `U4 D8–D10` (`P1.13–15`) | Spare | `NC` (configure disconnected/input) | — | Optional `SW7` PANIC on `D8` |

### 5.3 Firmware Timing, `200 ms` Boot Delay & `11.8 V` Cutoff Logic
1. **Parked Sleep:** `FOB_EN = 0` (fob rail held at `0 V` via QOD). BLE connectable advertising at `500 ms` interval. Sample `VBAT_SENSE` once every `60 s` (take 4× oversampled SAADC read, then disable SAADC immediately).
2. **Auth & `200 ms` Fob Boot:** Require **BLE LESC bonding + app-layer nonce challenge-response (HMAC-SHA256 or Ed25519)** with per-family-member keys (never trust MAC/RSSI alone). On verified auth, drive `FOB_EN = 1`, wait **`200 ms`** for `C6` + `NCF29A1M` power-on reset and `27.6 MHz` crystal stabilization before pulsing any PhotoMOS.
3. **Button Pulse:** Configure `D2–D7` as `H0H1`; assert **one** channel at a time (`150 ms` for `1×`; `150 ms ON / 300 ms OFF / 150 ms ON` for `×2`).
4. **Zero-Wire Engine-Running Keep-Alive (extends authenticated session only):** Once in an authenticated `FOB_EN = 1` session, keep `FOB_EN = 1` while any authenticated phone stays connected **OR** `V_BAT ≥ 13.4 V` (alternator/DC-DC charging) so a mid-drive BLE drop never triggers *"Key Fob Has Left the Vehicle"*. **Security rule:** `V_BAT ≥ 13.4 V` must **never** wake/enable `FOB_EN` from Parked Sleep without phone authentication (so a trickle charger, PHEV 12 V maintenance charge, or external jump pack cannot power the fob unattended), and include a manual **"Lock & Sleep"** command in the app to force `FOB_EN = 0` immediately when parking on a battery tender. When `V_BAT < 13.0 V` and all phones disconnect for `20–30 s`, optionally pulse `Lock`, then drive `FOB_EN = 0`. *(Note: during cold cranking, `V_BAT` briefly dips to `7–9 V`; `D36V6F3` regulates down to `4 V`, and `3×` consecutive `60 s` samples prevent cranking from triggering LVD!)*
5. **`11.8 V` Low-Voltage Cutoff (LVD):** If calibrated `V_BAT < 11.8 V` for **3 consecutive `60 s` samples** (`3 min`, ignoring cranking transients), force `FOB_EN = 0`, stop BLE advertising, and sleep in System ON waking once every `5 min` to re-check `V_BAT`. Resume normal advertising only when `V_BAT ≥ 12.2 V` (`0.4 V` hysteresis). *(At `11.8 V` the AGM battery is already deeply discharged; note our `67.6 µA` cutoff draw is still `148×` below MoboKey PRO, and use your backup mechanical blade if the van battery dies.)*

---

## 6. Parasitic Battery-Drain Budget (`V_BAT = 12.6 V`)

### 6.1 Component-by-Component Current Table
Formula: `I_12V,total = I_12V,direct + (I_3V3,total × 3.3 V) / (V_BAT × η_inc)`. Buck `Iq` is read directly from Pololu's [`D36V6x` `Iq` graph](https://a.pololu-files.com/picture/0J9276.1200.png?d675910d3bbe2c407ac671d66e89e6fc) and active efficiency (`~70%` @ `~24 mA`, `12 V`) from Pololu's [efficiency graph](https://a.pololu-files.com/picture/0J9267.1200.png?19401969e9eefeeafea91928f3156e42). nRF52840 BLE currents are anchored to [Seeed's `< 5 µA` standby spec](https://wiki.seeedstudio.com/XIAO_BLE/) and [PPK2-measured nRF52840 figures](https://digitalmonk.biz/nrf52840-power-optimization-sleep-modes-dma-ble/) (`~8.8 µA` @ `1000 ms` adv, `~88 µA` @ `100 ms` adv, `82 µA` @ `500 ms` connected standby, `2.8 mA` @ `20 ms` active).

| Rail / Component | Sleep Typ (`500 ms` adv) | Sleep Worst (`100 ms` adv) | Sleep Alt (`LM5164`) | LVD Cutoff (`<11.8 V`) | Connected Idle (fob ON) | Active Pulse (`150 ms`) |
|---|---:|---:|---:|---:|---:|---:|
| **12 V direct:** `U1` buck `Iq` | `56.00 µA` | `100.00 µA` | `10.00 µA` | `56.70 µA` | `56.00 µA` | `56.00 µA` |
| **12 V direct:** `R1+R2` (`2.38 MΩ`) | `5.29 µA` | `5.29 µA` | `5.29 µA` | `4.96 µA` | `5.29 µA` | `5.29 µA` |
| **12 V direct:** `D2` `SMBJ24A` `Ir` | `0.20 µA` | `1.00 µA` | `0.20 µA` | `0.20 µA` | `0.20 µA` | `0.20 µA` |
| **12 V direct:** `C1` `33 µF` leak (`0.01CV` max) | `2.00 µA` | `16.50 µA` | `2.00 µA` | `2.00 µA` | `2.00 µA` | `2.00 µA` |
| *Subtotal `I_12V,direct`* | *`63.49 µA`* | *`122.79 µA`* | *`17.49 µA`* | *`63.86 µA`* | *`63.49 µA`* | *`63.49 µA`* |
| **3.3 V:** `U4` XIAO nRF52840 | `30.00 µA` | `95.00 µA` | `30.00 µA` | `5.00 µA` | `82.00 µA` | `2,800.00 µA` |
| **3.3 V:** `U2` `MCP1700` `Iq` | `1.60 µA` | `4.00 µA` | `1.60 µA` | `1.60 µA` | `1.60 µA` | `1.60 µA` |
| **3.3 V:** `U3` `TPS22919` (`ISD`/`Iq`) | `0.002 µA` | `1.00 µA` | `0.002 µA` | `0.002 µA` | `8.00 µA` | `8.00 µA` |
| **3.3 V:** `R3` `100 kΩ` (`FOB_EN` pd) | `0.00 µA` | `0.00 µA` | `0.00 µA` | `0.00 µA` | `33.00 µA` | `33.00 µA` |
| **3.3 V:** `K1–K6` `TLP172AM` LED | `0.00 µA` | `0.00 µA` | `0.00 µA` | `0.00 µA` | `0.00 µA` | `6,150.00 µA` |
| **3.0 V:** Fob PCB (est. idle / TX) | `0.00 µA` | `0.00 µA` | `0.00 µA` | `0.00 µA` | `15.00 µA` | `15,000.00 µA` |
| *Subtotal `I_3V3,total`* | *`31.602 µA`* | *`100.00 µA`* | *`31.602 µA`* | *`6.602 µA`* | *`139.60 µA`* | *`23,992.60 µA`* |
| Assumed `η_inc` (PFM burst / active) | `65%` | `45%` | `65%` | `50%` | `65%` | `70%` |
| *Reflected `I_12V,load`* | *`12.73 µA`* | *`58.20 µA`* | *`12.73 µA`* | *`3.69 µA`* | *`56.25 µA`* | *`8,976.82 µA`* |
| **TOTAL @ Battery (`12.6 V` / `11.8 V`)** | **`76.22 µA` (`0.076 mA`)** | **`180.99 µA` (`0.181 mA`)** | **`30.22 µA` (`0.030 mA`)** | **`67.55 µA` (`0.068 mA`)** | **`119.74 µA` (`0.120 mA`)** | **`9,040.31 µA` (`9.04 mA`)** |

*Notes: Dominant sleep limiter is `U1` `D36V6F3` `Iq` (`73.5%` of typical sleep draw). `30 µA` XIAO sleep = `5 µA` board base + `~20 µA` `500 ms` BLE adv + `~5 µA` SAADC/margin (interpolated between `8.8 µA` @ `1000 ms` and `88 µA` @ `100 ms`). `95 µA` worst-case = `88 µA` (`100 ms` adv) + `5 µA` base + `2 µA` SAADC. `15 µA` fob PKE idle and `15 mA` `433.92 MHz` TX are engineering estimates (verify on bench with a DMM; even if fob TX were `30 mA` for `150 ms`, it adds `0.00047 mAh` at `12.6 V` (`0.00125 mAh` at `3.0 V`) per press). Keep `R3` populated (TI's `TPS22919` datasheet specifies `ON: Do not leave floating`); raising `R3` from `100 kΩ` to `1 MΩ` (`3.3 µA` @ `3.3 V`) saves `29.7 µA` @ `3.3 V` in Connected Idle while staying within datasheet guidance. `D1` `SS110` is forward-biased in normal operation, so its reverse leakage does not add to drain; `R1+R2` is conservatively evaluated at full `12.6 V` (`11.8 V` in LVD), using the displayed rounded `5.29 µA` (`12.6 / 2.38 = 5.2941 µA`; keeping unrounded adds `0.004 µA`: `76.23` / `181.00` / `30.23 µA`, `0.1647 Ah` @ 90 d).*

### 6.2 Cumulative Drain vs. Pacifica AGM Battery & MoboKey PRO
MoboKey explicitly publishes on its own site: *"MoboKey PRO draws 10 mA on standby, and more with active security on."* ([Remote Starter Guide](https://mobokey.com/a-guide-to-remote-car-starter-installation/); [Kill Switch Guide](https://mobokey.com/kill-switch-for-a-car-the-complete-2026-guide/)).

| Mode / Device | Avg Draw | 7 Days (1 wk) | 30 Days (1 mo) | 90 Days (3 mo) |
|---|---:|---|---|---|
| **DIY Sleep Typ (`D36V6F3`, `500 ms`)** | **`0.076 mA`** | `0.0128 Ah` (`0.016%` H7 / `0.018%` H6) | `0.0549 Ah` (`0.069%` H7 / `0.078%` H6) | **`0.1646 Ah` (`0.206%` H7 / `0.235%` H6)** |
| **DIY Sleep Worst (`D36V6F3`, `100 ms`)** | **`0.181 mA`** | `0.0304 Ah` (`0.038%` H7 / `0.043%` H6) | `0.1303 Ah` (`0.163%` H7 / `0.186%` H6) | **`0.3909 Ah` (`0.489%` H7 / `0.558%` H6)** |
| **DIY Sleep Alt (`LM5164`, `500 ms`)** | **`0.030 mA`** | `0.0051 Ah` (`0.006%` H7 / `0.007%` H6) | `0.0218 Ah` (`0.027%` H7 / `0.031%` H6) | **`0.0653 Ah` (`0.082%` H7 / `0.093%` H6)** |
| DIY LVD Cutoff (`< 11.8 V`, BLE off) | `0.068 mA` | `0.0113 Ah` (`0.014%` H7 / `0.016%` H6) | `0.0486 Ah` (`0.061%` H7 / `0.069%` H6) | `0.1459 Ah` (`0.182%` H7 / `0.208%` H6) |
| DIY Connected Idle (24/7, fob ON) | `0.120 mA` | `0.0201 Ah` (`0.025%` H7 / `0.029%` H6) | `0.0862 Ah` (`0.108%` H7 / `0.123%` H6) | `0.2586 Ah` (`0.323%` H7 / `0.369%` H6) |
| **MoboKey PRO (published standby)** | **`10.000 mA`** | `1.6800 Ah` (`2.100%` H7 / `2.400%` H6) | `7.2000 Ah` (`9.000%` H7 / `10.286%` H6) | **`21.6000 Ah` (`27.000%` H7 / `30.857%` H6)** |

*MoboKey PRO is **`131.2×`** our typical DIY sleep draw (`55.3×` our worst-case). In practical terms, `0.076 mA` is negligible compared to a parked vehicle's own factory quiescent draw and AGM self-discharge — even if you leave the van at the airport for 3 months.*

---

## 7. Minimal-Profile 3D-Printed ASA Enclosure Engineering Spec

![Fig 2 — Orthographic Layout, RF Keepouts & Cross-Sections v1.1](images/fig2_orthographic_layout.png)

### 7.1 Dimensions, Z-Stack & Verified CAD Gate (`build123d` + `trimesh`, v1.1)
- **Outer body:** **`98.0 × 68.0 × 15.0 mm`** (`R = 4.0 mm` outer corners, `2.0 mm` structural walls, `11.0 mm` interior cavity `Z = 2.0..13.0 mm`, parting line `Z = 5.0 mm`).
- **J1962M neck riser:** **`46.0 × 24.0 × 3.0 mm`** (`Z = 15.0..18.0 mm`, strictly inside SAE J1962 Fig. 4's `47.7 × 24.7 mm` DLC clearance area; `12.0 mm` J1962M shroud protrudes above `Z = 18.2 mm` and seats inside the vehicle port).
- **Minimum printed feature thickness:** Every wall, rib, cradle rail, and gate section is **`≥ 0.95 mm`** (outer shell `2.0 mm`; `j1962_gate` B-Rep slab-probed minimum **`1.500 mm` Z / `1.900 mm` Y** with zero pockets or thin skins; exceeds the `0.80 mm` / `0.88 mm` FDM minimum-wall floor). Parting-lip & gate clearance = **`0.15 mm`** (ASA standard).
- **Z-stack clearances (inside `11.0 mm` cavity, `Z = 2.0..13.0 mm`):**
  - *Fob bay:* `4.5 mm` below PCB (`Z = 2.0..6.5`, clears `3.2 mm` LF coil by `1.3 mm` & `4.0 mm` CR2032 clip by `0.5 mm`) + `1.2 mm` FR-4 (`6.5..7.7`) + `2.5 mm` tact switches (`7.7..10.2`) → **`2.8 mm` air gap** to ceiling (lid flex can never press a button!). Two `top_shell` edge hold-down pads (`Z = 8.7..13.0`) clamp the fob via `1.0 mm` closed-cell foam strips, clear of all switches.
  - *Carrier bay:* `1.5 mm` standoffs (`2.0..3.5`) + `1.6 mm` FR-4 (`3.5..5.1`) + `5.0 mm` `C1` laid flat (`5.1..10.1`; XIAO is `4.2 mm`, `D36V6F3` `3.5 mm`, `TLP172AM` `2.1 mm`) → **`2.9 mm` air gap** to ceiling. Retained in `X/Y` by `bottom_lid` perimeter ribs to `Z = 6.0 mm` (`0.9 mm` above PCB top) and in `Z` against road vibration by **4 `top_shell` hold-down pads** (`Z = 6.1..13.0`, leaving a `1.0 mm` gap for closed-cell foam strips on 4 bare-PCB spots clear of all components).
  - *J1962 bay:* Flange `Z = 14.4..16.4`, groove `16.4..18.2`, solder tails `8.9..14.4` (`5.5 mm`) → **`6.9 mm` clearance** above floor for flexible `24 AWG` jumpers.

| Printed Part | Bounding Box (mm) | Volume (`cm³`) | Mass @ `1.13 g/cm³` (100% solid) | Watertight | Winding | Open Edges |
|---|---|---:|---:|---|---|---:|
| `top_shell.stl` | `98.00 × 68.00 × 13.00` | `17.909` | `20.24 g` | `True` | `True` | `0` |
| `bottom_lid.stl` | `98.00 × 68.00 × 14.35` | `19.630` | `22.18 g` | `True` | `True` | `0` |
| `j1962_gate.stl` | `41.60 × 5.90 × 7.50` | `0.901` | `1.02 g` | `True` | `True` | `0` |
| **Total** | `98.00 × 68.00 × 18.00` (asm.) | **`38.440`** | **`43.44 g`** (`$1.13` ASA)* | **3/3 ✓** | **3/3 ✓** | **`0`** |

*\*`38.440 × 1.13 = 43.437 g` (`$1.129` @ `$25.99/kg`). Static boolean interference: **`0.000000 mm³`** across all 3 printed-vs-printed, 33 printed-vs-component, and 55 component-vs-component pairs (91/91). **Swept assembly checks (`0.5 mm` steps):** `comp_j1962` `−Y` (`−25..0 mm`, incl. flush-trimmed 90° tails & square-corner flange slot) = **`0.000000 mm³`**; `j1962_gate` `−Y` (`−25..0 mm`) = **`0.000000 mm³`**; `bottom_lid` `−Z` (`−20..0 mm`) = **`0.000000 mm³`**. **Positive gate-lock probe:** `dy = −0.5 mm` → **`36.400 mm³`**, `dz = +0.5 mm` → **`1.796 mm³`**.*

### 7.2 J1962M Mechanical Retention (Zero Force on Solder Joints)
1. **Full-height slide-in C-slot + keyed gate + lid lock wall (v1.1):** `top_shell`'s `−Y` slot is open all the way down to the `Z = 5.0 mm` parting line (and cut to `fy0 + 1.0 = 5.55 mm` past the `r = 0.8 mm` pocket-corner fillets), so the J1962M plug, its `5.5 mm` solder tails (`Z = 8.9..14.4`), and pre-soldered `24 AWG` jumpers slide straight in from `−Y` into the `1.5 mm` groove shelf (engages the `1.8 mm` neck groove on 3 sides). Next, slide `j1962_gate` in from `−Y` to close the 4th side (its `1.5 mm` side ears tuck under `top_shell`'s shelf at `Z = 16.5 mm`, blocking `+Z` lift). When `bottom_lid` closes up from `−Z`, its **flush `2.0 mm` upward front wall skirt** (`X = 9.45..51.05, Y = 0.0..2.0, Z = 5.0..13.0`) seals the `−Y` opening and traps `j1962_gate`'s **full-width `2.25 mm` inner locking skirt** (`Y = 2.15..4.40, Z = 10.5..13.15`, `2.5 mm` vertical overlap, `0.15 mm` gap) so the gate cannot back out across the entire `41.6 mm` span.
2. **Insertion force (`142 N` max push UP):** Two full-depth ASA compression pillars (`3.2 × 18.5 mm` each = **`118.4 mm²`**) rise from `bottom_lid` straight to the left/right edges of the J1962M rear flange (clear of all 16 pins) → **`1.20 MPa`** compressive stress (vs. Polymaker ASA tensile `43.8 MPa` XY / `32 MPa` Z).
3. **Extraction force (`142 N` max pull DOWN):** Carried by the `1.5 mm` C-slot groove shelf (`80.5 mm` 3-side perimeter = `120.8 mm²` → **`1.18 MPa` shear**, **`3.53 MPa` cantilever bending** at `0.75 mm` arm; `0.78 MPa` shear across all 4 sides), flanked symmetrically by `S1` and `S2` M2 screws (`1.0 mm` from the flange). The two `24 AWG` jumpers carry **`0 N`**.

### 7.3 RF Keepouts & Fastener Placement (Zero Metal Within `20 mm` of Any Antenna)
- **Polymer rule:** **100% neat, non-conductive ASA (`σ = 0`)**. **Strictly NO `-CF`, `-GF`, `-ESD`, or metallic-flake filament** (conductive fillers detune and attenuate `2.4 GHz`, `433.92 MHz`, and `125 kHz`).
- **Carrier PCB copper cutout:** Remove all top/bottom copper & ground pour under the XIAO's blue `2.4 GHz` ceramic chip antenna (`X = 4.0..7.5 mm, Y = 46..63.8 mm`).
- **Fasteners:** `4×` `M2 × 3 × 3 mm` brass heat-set inserts (`Ø2.7 mm` bore × `4.0 mm` deep, `Ø6.0 mm` boss → `1.5 mm` wall) + `4×` `M2 × 8 mm` SHCS (`Ø4.3 × 2.2 mm` flush counterbore, `2.8 mm` lid shoulder, `5.2 mm` thread past parting line into `3.0 mm` insert, `Ø2.3 mm` blind clearance to `Z = 11.5 mm`, leaving `3.5 mm` solid top wall). The two antenna corners use **non-conductive neat-ASA alignment tongues** instead of screws *(the top-right corner is `~55–60 mm` from `S3`/`S4`; if slight ASA lid warp leaves a hairline gap, add a tiny `~0.3 mm` snap detent on that tongue in OpenSCAD or a small strip of Kapton/tape)*.

| Pair (edge-to-edge, metal radius `1.9 mm` for SHCS head) | Distance (mm) | With `(−1 X, −1 Y)` mm Fob Shift |
|---|---:|---:|
| Carrier PCB ↔ Fob `433.92 MHz` loop (conservative full-width box) | **`20.90 mm`** | `19.90 mm` |
| Carrier PCB ↔ Fob `125 kHz` 3D LF coil | **`28.90 mm`** | `27.90 mm` |
| J1962M pins ↔ Fob `433.92 MHz` loop / `125 kHz` coil | **`25.27 mm`** / **`40.26 mm`** | `23.87 mm` / `38.85 mm` |
| J1962M pins ↔ XIAO `2.4 GHz` ceramic antenna | **`30.20 mm`** (`ΔY = 29.25 mm`) | `30.20 mm` |
| XIAO `2.4 GHz` antenna ↔ Fob `433.92 MHz` loop / `125 kHz` coil | **`57.40 mm`** / **`65.40 mm`** | `56.40 mm` / `64.40 mm` |
| `S1 (5.5, 14.5)` ↔ XIAO / `433` / `LF` | `33.60` / `61.60` / `74.39 mm` | `≥ 33.60 mm` |
| `S2 (55.0, 14.5)` ↔ XIAO / `433` / `LF` | `57.40` / **`22.64`** / `38.08 mm` | `≥ 21.32 mm` |
| `S3 (92.0, 5.5)` ↔ XIAO / `433` / `LF` | `93.60` / **`29.55`** / `43.26 mm` | `≥ 28.55 mm` |
| `S4 (41.5, 62.0)` ↔ XIAO / `433` / `LF` *(in `7.0 × 6.5 mm` carrier notch, `1.5 mm` boss clr)* | `32.16` / **`21.50`** / `29.50 mm` | `≥ 20.50 mm` |

### 7.4 ASA Polymer & Slicer Settings ([PolyLite ASA TDS V5.4](https://cdn.shopify.com/s/files/1/0548/7299/7945/files/PolyLite_ASA_TDS_EN_V5.4.pdf))
- **Thermal margin for `80 °C` parked cabin:** **HDT `103 °C` (`0.45 MPa`) / `100 °C` (`1.8 MPa`)**, Vicat `105 °C`, `Tg = 98 °C`, density `1.13 g/cm³` (`+20–23 °C` margin above `80 °C`! Do **not** use PLA `~55–58 °C` or PETG `~69–72 °C`).
- **Slicer profile (`0.4 mm` nozzle, enclosed printer e.g. Bambu X1C):** `0.16 mm` layers (`0.12 mm` fine, `0.20 mm` first layer), **Arachne** walls, `3–4` wall loops, `5/5` top/bottom shells, `25% Gyroid` infill (`100%` modifier around J1962 neck, gate & compression pillars), nozzle `240–260 °C`, bed `90–95 °C` (TDS `75–95 °C`; preheat `15–20 min` to `~50 °C` chamber soak, `Aux Fan = 0%` during print), **`Shrinkage (XY) = 99.5%`** (`+0.5%` XY comp; `Z = 100%`), `XY` hole comp `+0.05 mm`, elephant-foot comp `0.12 mm`, `5 mm` outer brim, slow-cool `< 45 °C` before removal.
- **Orientation & safety:** Print `bottom_lid` exterior face-down on Textured PEI (zero supports, clean matte finish); print `top_shell` parting-face-down with snug supports under the `1.5 mm` C-slot shelf (or neck-up with internal tree supports — clean the C-slot groove cleanly); print `j1962_gate` **on a `±X` end with a `5 mm` brim** (and tiny support under the `1.5 mm` ear step) so `Y-Z` layer lines run continuously through the `+Y` tongue root and inner lock skirt — or **flat on its `−Z` face** with snug supports under the `1.5 mm` tongue and front cap so `X-Y` fibers stay continuous in bending *(avoid printing flat on `−Y`, which puts extraction bending tension across `X-Z` inter-layer bonds!)*. Dry spool at **`70 °C × 6–7 h`** if damp (respecting the `70 °C` cardboard-spool glue cap). Enable carbon filtration & ventilate styrene/VOC fumes (`15–30%` during print, `80–100%` for `10 min` after printing).

---

## 8. Pre-Build Checklist & Real-World Gotchas

1. **Test LF proximity at the OBD-II port first:** Hold your working fob right against the Pacifica's OBD-II port (with your other fob far away) and verify the van starts reliably when you press Start, *and* verify the exterior door handle does **not** unlock the locked van when the fob is held there. (If the van complains *"Key Fob Not Detected"*, move the box to the center console via a short OBD-II extension.)
2. **Program the donor fob before cracking it open** (2017 is pre-2018 FCA SGW — locksmith or AlfaOBD + OBDLink MX+). Verify all 7 buttons + proximity start work, then remove the CR2032 and keep the emergency blade in your wallet/home.
3. **Print `fit_template` first** (2 mm slab, ~5 min) to verify `98 × 68 mm` sweeps clear of the hood-release lever, kick panel, and brake pedal; set `mirror_x = true` or bump `neck_h` if needed. *(If using `mirror_x = true`, also mirror the carrier PCB's `S4` notch layout and keep `use_oem_pins = false`, since the OEM `A2C97395900_01` locating holes are asymmetric.)*
4. **Measure your actual J1962M flange/groove and bare fob PCB with calipers** before printing the final ASA parts, and confirm `M2` insert bore (`Ø2.7 mm`) on a tiny scrap test. **If using 90° Amazon plug `B0DHQTNH5G` or `B0CKMS9K6Z`:** trim the protruding 90° pin tails flush with the wide (`−Y`) flange edge (`Y ≥ 4.75 mm`) so they clear `j1962_gate`'s inner lock skirt (`Y = 4.40 mm`, `0.35 mm` gap), and verify the split Type B center tab seats cleanly in your Pacifica's Type A port (SparkFun `DEV-09911` avoids both).
5. **Security & theft reminder:** A thief who physically finds and unplugs the box could crack it open and hold the unpowered fob PCB directly against the Start button (passive emergency RFID) or apply `3 V`. Matte-black, unmarked, flush-mounted ASA looks like a generic OBD-II cap/tracker — and consider security-Torx M2 screws or checking your auto-insurance policy regarding a key stored in the vehicle. Remove the box before smog checks or dealer OBD-II diagnostics.
6. **Bench-verify before plugging into the van:** With a current-limited `12.6 V` bench supply, confirm (a) `+3.3 V` and `+3.0 V` rails, (b) `0.00 V` on `+3.0V_FOB` when `FOB_EN = 0`, (c) `< 0.2 mA` `3V3`-fed sleep current on a DMM with `P0.14` Hi-Z/HIGH (if `> 0.5 mA`, check QSPI flash DPD `0xB9`, `P0.14`, LEDs, and any `U6` body-diode / `Q1` back-bias draw into `VBAT`!), (d) `D1` `Vf` calibration for the `11.8 V` LVD threshold, and (e) `> 1 MΩ` (open) between `J1` Pins 4 and 5 and all other unused pins.

---

## 9. Parametric OpenSCAD Script (`pacifica_obd_fob_box.scad`)

*(Saved standalone at [`cad/scad/pacifica_obd_fob_box.scad`](../cad/scad/pacifica_obd_fob_box.scad) alongside the `build123d`/`trimesh`-verified multi-solid STEPs in [`cad/step/`](../cad/step/) and `12 mm` production STLs in [`cad/stl/production_12mm/`](../cad/stl/production_12mm/). Note: `openscad` CLI was not installed on the build host, so geometry/watertightness/interference were verified on the 1:1-matching `build123d` B-Rep model and this `.scad` was statically checked for balanced delimiters and zero undefined identifiers; open in OpenSCAD, pick `part`, press `F6` → `F7` to export STL.)*

```openscad
// ============================================================================
// 2017 Chrysler Pacifica Limited — Minimal-Profile Direct-Plug OBD-II
// Bluetooth Fob Box (Parametric OpenSCAD v1.1)
//
// Fits:
//   - Bare J1962M 16-pin plug: SparkFun DEV-09911 (Type A, straight tails,
//     no trimming needed) OR 90-deg right-angle J1962M (Amazon B0DHQTNH5G /
//     B0CKMS9K6Z — both show split Type B center tabs in photos and their
//     protruding 90-deg pin tails MUST be trimmed flush with the -Y flange
//     edge, Y >= 4.75 mm, to clear the gate's inner lock skirt at Y = 4.40 mm!)
//   - Donor fob PCB: FCC ID M3N-97395900 (Continental A2C97395900_01,
//     OEM 68217832AB/AC/AD, 52.9 x 29.0 mm +/- 1.0 mm aftermarket variance)
//   - Carrier PCB: 40.0 x 37.0 x 1.6 mm (7.0 x 6.5 mm corner notch for S4)
//     holding Seeed XIAO nRF52840, Pololu D36V6F3, MCP1700, TPS22919,
//     up to 6x Toshiba TLP172AM PhotoMOS, and 12V protection stage
//
// Material: Neat (NON-CF, NON-GF, NON-ESD) matte-black ASA (e.g. Polymaker
//   ASA Black PF01001, HDT 103 C @ 0.45 MPa).
// Slicer:   0.4 mm nozzle, 0.16-0.20 mm layers (0.12 mm fine), 3-4 walls,
//   Arachne, 5/5 top/bottom, 25% Gyroid (100% around J1962 neck/pillars),
//   50 C chamber soak, 5 mm outer brim, XY hole comp +0.05 mm,
//   elephant-foot comp 0.12 mm, Shrinkage (XY) = 99.5% (+0.5% XY comp).
//   (Leave apply_asa_xy_scale = false if compensating in your slicer!)
// ============================================================================

/* [Export Selection] */
// Which part to render/export
part = "exploded"; // [top_shell, bottom_lid, j1962_gate, fit_template, assembled, exploded]
// Mirror X if your under-dash trim/hood release blocks the +X sweep direction.
// NOTE: Also mirrors the carrier PCB S4 notch (mirror your PCB layout!) and
// cannot be combined with use_oem_pins = true (asymmetric OEM fob holes).
mirror_x = false;
// Set true ONLY if your slicer does NOT apply 99.5% XY shrinkage compensation
apply_asa_xy_scale = false;
asa_xy_scale = 1.005;

/* [Outer Envelope (mm)] */
box_l   = 98.0;   // < 100 mm SAE J1962 Fig. 4 Technician Access Area
box_w   = 68.0;   // < 80 mm SAE J1962 Fig. 4 Technician Access Area
box_h   = 15.0;   // Body thickness (0.59 in); 11.0 mm interior cavity
wall    = 2.0;    // Structural wall (>= 2.0 mm)
r_out   = 4.0;    // Outer corner radius
split_z = 5.0;    // Parting line height (bottom lid 0..split_z)
lip_gap = 0.15;   // ASA parting-lip & gate clearance
// Standoff neck height for recessed OBD-II ports (min 2.0 mm, up to 20 mm)
neck_h  = 3.0;

/* [J1962M Connector — measure your plug with calipers before final print] */
j_cx      = 30.25;
j_cy      = 14.50;
j_fl_w    = 41.5;  // Rear molded retention flange width
j_fl_d    = 19.5;  // Rear molded retention flange depth
j_fl_h    = 2.0;   // Rear molded retention flange thickness
j_gr_w    = 38.5;  // Retention groove neck width (between shroud & flange)
j_gr_d    = 16.5;  // Retention groove neck depth
j_gr_h    = 1.8;   // Retention groove axial height
j_shelf_t = 1.5;   // Captured groove shelf thickness (< j_gr_h)
j_neck_w  = 46.0;  // <= 47.7 mm SAE J1962 Fig. 4 DLC clearance
j_neck_d  = 24.0;  // <= 24.7 mm SAE J1962 Fig. 4 DLC clearance
j_clr     = 0.20;  // Radial pocket clearance
j_pin_clr_x = 15.0; // Leftmost solder-tail X (pillars stay outside this)

/* [Donor Fob PCB — M3N-97395900 (tweak after measuring your bare board!)] */
fob_cx    = 79.4;
fob_pcb_l = 52.9;  // Photogrammetric OEM length (FCC F1DBCC13.jpg)
fob_pcb_w = 29.0;  // Photogrammetric OEM max width
fob_pcb_t = 1.2;   // FR-4 thickness (conservative; OEM ~1.0 mm)
fob_tol   = 1.0;   // Per-side allowance for aftermarket variance + foam strip
fob_y0    = 10.55; // Tail (PANIC/battery/GND) Y; nose (antennas) at +Y
fob_z0    = 6.5;   // 4.5 mm below PCB (clears 3.2 mm coil & 4.0 mm CR2032 clip)
// Optional non-conductive ASA locating pins for exact OEM A2C97395900_01 holes
use_oem_pins = false;

/* [Carrier PCB (mm)] */
c_x0 = 4.0;  c_y0 = 27.0;
c_x1 = 44.0; c_y1 = 64.0;
c_nx = 37.0; c_ny = 57.5; // +X/+Y corner notch clearing S4 boss
c_z0 = 3.5;  c_t  = 1.6;  // 1.5 mm standoff above floor

/* [Fasteners — M2x3x3 Brass Heat-Set Inserts + M2x8 SHCS] */
boss_r      = 3.0;   // OD 6.0 mm (1.5 mm wall around 3.0 mm insert)
ins_hole_r  = 1.35;  // Ø2.7 mm bore for Ø3.0 mm knurled insert
ins_depth   = 4.0;   // Insert bore depth (3.0 mm insert + 1.0 mm margin)
scr_clr_r   = 1.15;  // Ø2.3 mm M2 clearance hole
cbore_r     = 2.15;  // Ø4.3 mm counterbore for Ø3.8 mm SHCS head
cbore_d     = 2.2;   // Flush recess for 2.0 mm SHCS head

$fn = 48;

// Derived coordinates
r_in    = max(0.5, r_out - wall);
j_top_z = box_h + neck_h;
j_fl_z1 = j_top_z - j_shelf_t - 0.10;
j_fl_z0 = j_fl_z1 - j_fl_h;
nx0 = j_cx - j_neck_w/2; ny0 = j_cy - j_neck_d/2;
nx1 = j_cx + j_neck_w/2; ny1 = j_cy + j_neck_d/2;
fx0 = j_cx - j_fl_w/2 - j_clr; fy0 = j_cy - j_fl_d/2 - j_clr;
fx1 = j_cx + j_fl_w/2 + j_clr; fy1 = j_cy + j_fl_d/2 + j_clr;
gx0 = j_cx - j_gr_w/2 - j_clr; gy0 = j_cy - j_gr_d/2 - j_clr;
gx1 = j_cx + j_gr_w/2 + j_clr; gy1 = j_cy + j_gr_d/2 + j_clr;
fob_y1 = fob_y0 + fob_pcb_l;
fob_z1 = fob_z0 + fob_pcb_t;
f_px0  = fob_cx - fob_pcb_w/2 - fob_tol;
f_px1  = fob_cx + fob_pcb_w/2 + fob_tol;
f_py0  = fob_y0 - fob_tol;
f_py1  = fob_y1 + fob_tol;

screws = [
    [ 5.5, 14.50], // S1: J1962 left flank
    [55.0, 14.50], // S2: J1962 right flank
    [92.0,  5.50], // S3: Fob tail (GND end, far from antennas)
    [41.5, 62.00]  // S4: Front-mid (in carrier PCB corner notch)
];
c_z1 = c_z0 + c_t;
gate_skirt_z0 = box_h - wall - 2.5; // 2.5 mm vertical overlap behind lid front wall

assert(neck_h >= 2.0, "neck_h must be >= 2.0 mm to clear the 1.5 mm groove shelf + 2.0 mm flange pocket");
assert(j_shelf_t < j_gr_h, "j_shelf_t must be thinner than j_gr_h");
assert(wall >= 2.0, "wall should remain >= 2.0 mm for automotive ASA rigidity");
assert(!(mirror_x && use_oem_pins), "mirror_x mirrors the asymmetric OEM A2C97395900_01 locating holes; keep use_oem_pins = false (and mirror the carrier PCB S4 notch layout)");

// Helpers
module rbox(x0, y0, x1, y1, z0, z1, r=0) {
    w = x1 - x0; d = y1 - y0; h = z1 - z0;
    if (r > 0) {
        translate([x0, y0, z0])
            linear_extrude(height = h)
                offset(r = r)
                    translate([r, r]) square([w - 2*r, d - 2*r]);
    } else {
        translate([x0, y0, z0]) cube([w, d, h]);
    }
}

module cyl_z(cx, cy, z0, z1, r) {
    translate([cx, cy, z0]) cylinder(h = z1 - z0, r = r);
}

// 1. Top Shell (dash-facing, carries J1962 C-slot neck & 4 M2 insert bosses)
module top_shell() {
    difference() {
        union() {
            difference() {
                rbox(0, 0, box_l, box_w, split_z, box_h, r_out);
                rbox(wall, wall, box_l - wall, box_w - wall, split_z - 0.1, box_h - wall, r_in);
            }
            // J1962 recessed-port neck riser (46 x 24 mm <= SAE 47.7 x 24.7 mm)
            rbox(nx0, ny0, nx1, ny1, box_h - wall, j_top_z, 2.0);
            // Lateral J1962 flange reinforcement rails
            rbox(fx0 - 1.2, fy0, fx0, fy1, 10.0, box_h - wall);
            rbox(fx1, fy0, fx1 + 1.2, fy1, 10.0, box_h - wall);
            // 4x M2 heat-set insert bosses
            for (s = screws)
                cyl_z(s[0], s[1], split_z, box_h - wall + 0.1, boss_r);
            // Neat-ASA divider rib (wire pass-through left open at Y = 18..32)
            rbox(54.0, 32.0, 55.2, 60.0, 9.0, box_h - wall + 0.1);
            // Fob PCB edge hold-down pads (1.0 mm gap for closed-cell foam; clear of switches!)
            rbox(fob_cx - fob_pcb_w/2 + 0.2, 27.0, fob_cx - fob_pcb_w/2 + 2.2, 35.0, fob_z1 + 1.0, box_h - wall + 0.1);
            rbox(fob_cx + fob_pcb_w/2 - 2.2, 27.0, fob_cx + fob_pcb_w/2 - 0.2, 35.0, fob_z1 + 1.0, box_h - wall + 0.1);
            // Carrier PCB Z-retention hold-down pads (1.0 mm gap for closed-cell foam; clear of all parts!)
            rbox( 4.5, 40.5,  7.5, 44.0, c_z1 + 1.0, box_h - wall + 0.1);
            rbox(21.0, 36.0, 25.0, 39.5, c_z1 + 1.0, box_h - wall + 0.1);
            rbox(31.5, 59.5, 35.5, 63.0, c_z1 + 1.0, box_h - wall + 0.1);
            rbox(39.5, 55.0, 43.0, 57.0, c_z1 + 1.0, box_h - wall + 0.1);
        }
        // J1962 flange pocket
        rbox(fx0, fy0, fx1, fy1, box_h - wall - 0.2, j_top_z - j_shelf_t, 0.8);
        // J1962 C-slot groove opening (open to -Y for lateral slide-in)
        rbox(gx0, -0.5, gx1, gy1, j_top_z - j_shelf_t - 0.1, j_top_z + 0.2, 0);
        // -Y slide-in slot open to split_z & fy0 + 1.0 (clears r=0.8 corner fillets + 5.5 mm solder tails)
        rbox(fx0, -0.5, fx1, fy0 + 1.0, split_z - 0.1, j_top_z - j_shelf_t, 0);
        // M2 insert bores + blind screw clearance (leaves >= 3.5 mm solid top)
        for (s = screws) {
            cyl_z(s[0], s[1], split_z - 0.1, split_z + ins_depth, ins_hole_r);
            cyl_z(s[0], s[1], split_z - 0.1, min(box_h - wall - 1.0, 11.5), scr_clr_r);
        }
    }
}

// 2. Keyed J1962 Retention Gate (slides in from -Y; full-width 2.25 mm inner skirt
//    locked behind bottom_lid's upward -Y front wall — every section >= 1.50 mm!)
module j1962_gate() {
    g = lip_gap;
    union() {
        rbox(fx0 + g, ny0, fx1 - g, fy0 - g, box_h - wall + g, j_top_z - j_shelf_t - g);
        rbox(gx0 + g, ny0, gx1 - g, fy0 - g, j_top_z - j_shelf_t - g - 0.1, j_top_z - j_shelf_t + 0.1);
        rbox(gx0 + g, ny0, gx1 - g, gy0 - g, j_top_z - j_shelf_t, j_top_z);
        rbox(fx0 + g, 0.0, fx1 - g, ny0 + 0.1, box_h - wall + g, box_h);
        rbox(fx0 + g, wall + g, fx1 - g, fy0 - g, gate_skirt_z0, box_h - wall + g + 0.1);
    }
}

// 3. Bottom Lid (cabin-facing, carries standoffs, fob cradle & 142 N pillars)
module bottom_lid() {
    g = lip_gap;
    difference() {
        union() {
            difference() {
                rbox(0, 0, box_l, box_w, 0, split_z, r_out);
                rbox(wall, wall, box_l - wall, box_w - wall, wall, split_z + 0.1, r_in);
            }
            // 4x M2 screw bosses
            for (s = screws)
                cyl_z(s[0], s[1], wall - 0.1, split_z, boss_r);
            // 2x J1962 full-depth compression pillars (118.4 mm^2 bearing area; 1.20 MPa @ 142 N)
            rbox(j_cx - j_fl_w/2 + 0.3, j_cy - j_fl_d/2 + 0.5, j_pin_clr_x - 2.0, j_cy + j_fl_d/2 - 0.5, wall - 0.1, j_fl_z0 - 0.05);
            rbox(2*j_cx - (j_pin_clr_x - 2.0), j_cy - j_fl_d/2 + 0.5, j_cx + j_fl_w/2 - 0.3, j_cy + j_fl_d/2 - 0.5, wall - 0.1, j_fl_z0 - 0.05);
            // Flush upward -Y front wall skirt (closes slide-in slot & locks j1962_gate in -Y)
            rbox(fx0 + g, 0.0, fx1 - g, wall, split_z - 0.1, box_h - wall);
            // Carrier PCB standoffs (1.5 mm) + locating ribs (0.9 mm above PCB top, 0.15 mm clr)
            for (p = [[5,28],[40,28],[5,59],[32,59],[40,52]])
                rbox(p[0], p[1], p[0]+3.0, p[1]+3.0, wall - 0.1, c_z0);
            rbox(c_x0 - 1.15, 32.0, c_x0 - 0.15, 42.0, wall - 0.1, 6.0);
            rbox(c_x1 + 0.15, 32.0, c_x1 + 1.15, 52.0, wall - 0.1, 6.0);
            rbox(12.0, c_y0 - 1.15, 36.0, c_y0 - 0.15, wall - 0.1, 6.0);
            rbox(12.0, c_y1 + 0.15, 32.0, c_y1 + 1.15, wall - 0.1, 6.0);
            // Fob PCB support ledges (clear of 3D LF coil & CR2032 battery clip)
            rbox(f_px0, 26.0, f_px0 + 3.5, 48.0, wall - 0.1, fob_z0);
            rbox(f_px1 - 3.5, 28.0, f_px1, 48.0, wall - 0.1, fob_z0);
            rbox(fob_cx - 12.0, fob_y1 - 4.45, fob_cx - 9.0, f_py1 - 0.05, wall - 0.1, fob_z0);
            rbox(fob_cx + 9.0,  fob_y1 - 4.45, fob_cx + 12.0, f_py1 - 0.05, wall - 0.1, fob_z0);
            // Fob PCB cradle retaining walls (wire gap open on -X tail side Y=10..26)
            rbox(f_px0 - 1.2, 26.0, f_px0, 58.0, wall - 0.1, 8.5);
            rbox(f_px1, 26.0, min(f_px1 + 0.95, box_l - wall - g), 58.0, wall - 0.1, 8.5);
            rbox(fob_cx - 9.5, f_py1, fob_cx + 9.5, min(f_py1 + 1.2, box_w - wall - g), wall - 0.1, 8.5);
            rbox(fob_cx - 9.5, f_py0 - 1.2, fob_cx + 7.5, f_py0, wall - 0.1, 8.5);
            // Optional non-conductive ASA locating pins (OEM A2C97395900_01 only)
            if (use_oem_pins) {
                cyl_z(fob_cx + 9.76, fob_y1 - 17.39, wall - 0.1, fob_z1 + 0.4, 1.15);
                cyl_z(fob_cx - 7.96, fob_y1 - 45.19, wall - 0.1, fob_z1 + 0.4, 1.10);
            }
            // Non-conductive ASA alignment tongues at antenna corners & edges
            rbox(wall + g, 50.0, wall + g + 1.0, 60.0, wall - 0.1, split_z + 2.0);
            rbox(box_l - wall - g - 1.0, 52.0, box_l - wall - g, 60.0, wall - 0.1, split_z + 2.0);
            rbox(50.0, box_w - wall - g - 1.0, 62.0, box_w - wall - g, wall - 0.1, split_z + 1.8);
            rbox(62.0, wall + g, 84.0, wall + g + 1.0, wall - 0.1, split_z + 1.8);
        }
        // M2 clearance holes & flush SHCS counterbores
        for (s = screws) {
            cyl_z(s[0], s[1], -0.1, split_z + 0.1, scr_clr_r);
            cyl_z(s[0], s[1], -0.1, cbore_d, cbore_r);
        }
    }
}

// 4. Quick 2 mm under-dash fit-check template (print first in 5 min!)
module fit_template() {
    difference() {
        rbox(0, 0, box_l, box_w, 0, 2.0, r_out);
        rbox(gx0, gy0, gx1, gy1, -0.1, 2.1, 1.0);
    }
}

module orient() {
    sx = apply_asa_xy_scale ? asa_xy_scale : 1.0;
    scale([sx, sx, 1.0])
        mirror([mirror_x ? 1 : 0, 0, 0])
            children();
}

orient() {
    if (part == "top_shell")    top_shell();
    if (part == "bottom_lid")   bottom_lid();
    if (part == "j1962_gate")   j1962_gate();
    if (part == "fit_template") fit_template();
    if (part == "assembled") {
        color([0.18, 0.19, 0.21]) top_shell();
        color([0.24, 0.25, 0.28]) bottom_lid();
        color([0.32, 0.34, 0.38]) j1962_gate();
    }
    if (part == "exploded") {
        color([0.18, 0.19, 0.21]) translate([0, 0, 22]) top_shell();
        color([0.35, 0.55, 0.80]) translate([0, -14, 22]) j1962_gate();
        color([0.24, 0.25, 0.28]) bottom_lid();
    }
}
```

---

## 10. Verification Receipt Summary (Mon Dec 28, 2026, 4:25 PM PT — v2)

- **Math & drain budget:** All photogrammetry, divider, LED drive, dropout, QOD, drain, BOM, and RF keepout figures computed and checked programmatically (including v2 ASA mass/all-in and §4.5 Amazon-first cart totals).
- **B-Rep CAD, swept assembly, thin-wall & watertightness (v1.1):** Verified in `build123d` / `trimesh` — static `max_interference_mm3 = 0.000000` (91/91 pairs), swept `j1962` `−Y` = `0.000000 mm³` (51 steps, `−25..0 mm`, incl. flush-trimmed 90° tails & square-corner flange slot), swept `gate` `−Y` = `0.000000 mm³` (51 steps), swept `lid` `−Z` = `0.000000 mm³` (41 steps), positive gate lock `dy = −0.5 mm → 36.400 mm³` / `dz = +0.5 mm → 1.796 mm³`, `j1962_gate` min thickness `Z = 1.500 mm, Y = 1.900 mm`, `3/3` STLs `watertight=True`, `winding=True`, `open_edges=0`, total `38.440 cm³ = 43.44 g`.
- **OpenSCAD static check (v1.1):** `{}: 23`, `(): 121`, `[]: 43` balanced; `0` undefined identifiers.
- **Live URLs:** **104 unique URLs** verified `HTTP 200` (`0` redirects) on Dec 28, 2026: `70` non-Amazon URLs + `1` LRC `LBAV199LT1G` datasheet PDF + `33` Amazon `/dp/` product pages (`6` baseline + `27` in §4.5; note Amazon blocks bare `curl` with `503`).
- **Visual inspection:** Figures 1–4 and the `LBAV199LT1G` datasheet pinout inspected directly (zero label overlaps, verified pin numbering & assembly order).
