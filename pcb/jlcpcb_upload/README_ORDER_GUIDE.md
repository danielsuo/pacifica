# Pacifica OBD-II BLE Carrier PCB v2.0b — Zero-Solder JLCPCB Turnkey PCBA Package

**Target:** Full 6-button build (`Unlock`, `Lock`, `Left Slide`, `Right Slide`, `Liftgate`, `Remote Start`) for the 2017 Chrysler Pacifica Limited.
**Mechanical match:** Verified `v1.1` `98 × 68 × 15 mm` enclosure — **both** `3 mm` lip and `12 mm` recessed-port neck variants (`0.000000 mm³` B-Rep interference, including mated plugs, wire bends, `-15..0 mm` Z-sweep, and `5.0 mm` `J1` `-Y` unplug sweep; `F1` `1812L050/72GR` height is `2.0 mm`, well under the `6.0 mm` component cap and clear of `HD1–HD4`).
**Board outline:** `40.0 × 37.0 × 1.6 mm` (`7.0 × 6.5 mm` `S4` notch, `R1.0` inner, `R0.5` outer).
**Generated & verified:** Dec 28, 2026 with **KiCad 10.0.3** (`ERC = 0`, `DRC = 0`, `unconnected = 0`, `schematic parity = 0`; `gerbers.zip` and `CPL*.csv` unchanged from v2.0; **GO-TO-ORDER** after resolving all 3 `P1` items in [`docs/ELECTRONICS_PANEL_AUDIT.md`](../../docs/ELECTRONICS_PANEL_AUDIT.md)).

## What Changed in v2.0b (Zero-Gerber-Respin Electronics Panel `P1` Fixes)
All three `P1` findings from the independent 3-reviewer electronics audit ([`docs/ELECTRONICS_PANEL_AUDIT.md`](../../docs/ELECTRONICS_PANEL_AUDIT.md)) are resolved with **drop-in BOM swaps and one inline harness fuse** — `gerbers.zip`, `CPL.csv`, and `CPL_no_xiao.csv` are byte-identical to v2.0:
1. **`P1-1` — `R4–R9` (`330 Ω` `C23138` → `220 Ω` `0603 1%` Basic `C22962`, UNI-ROYAL `0603WAF2200T5E`):** Raises `K1–K6` (`TLP172AM`) `H0H1` LED drive to `7.49 mA` typ (`5.92–6.60 mA` min @ `+85 °C`, `5.95 mA` min @ `−40 °C`, clearing Toshiba's `5.0 mA` recommended min and `~4.8 mA` `+85 °C` worst-case `I_FT`) while keeping `I_F,max = 9.24 mA < 10 mA` `nRF52840` `H0H1` pin limit (`< 12 mA` `TLP172AM` `+85 °C` derated max).
2. **`P1-2` — `D1` + Option B non-sacrificial `40 V / 400 ms` Pulse 5b front end (all `pad 1 = K` at `−X` verified live via EasyEDA):**
   - `D1`: `SS210` (`C14996`, `100 V`) → **MDD `SS2200` (`C14332`, `200 V / 2 A`, `SMA/DO-214AC`, `V_F = 0.95 V @ 2 A`)** — clears ISO 7637-2 Pulse 1 (`113–164 V` reverse). Same MDD `SS22 THRU SS2200` package (`4.70–5.30 mm` span); EasyEDA `SMA_L4.4-W2.8-LS5.4-RD` has `pad 1 = C (K)` at `−X`, `0.00000 mm` CPL centroid error, `rot = 180°` (`K → +X = V_PROT`).
   - `D2`: `SMBJ24A` (`C224017`) → **Littelfuse `SMBJ40A` (`C157525`, `V_RWM = 40.0 V`, `V_BR = 44.40–49.10 V` / `41.54 V` min @ `−40 °C`, `V_C = 64.5 V @ 9.3 A`, `I_R = 1 µA`, `SMB/DO-214AA`)** — survives `28 V` jump-start and `35–40 V / 400 ms` suppressed load dump without conducting. Same Littelfuse `SMBJ` package (`5.21–5.59 mm` span); EasyEDA `SMB_L4.6-W3.6-LS5.3-RD` has `pad 1 = K` at `−X`, `0.00000 mm` CPL centroid error, `rot = 270°` (`K → +Y = V_PROT`). *(Backup if `C157525` is low: MDD `SMBJ40A` `C114003`, also `pad 1 = K` at `−X`.)*
   - `F1`: `1812L050/60GR` (`C19078719`, `60 V`) → **LUTE `1812L050/72GR` (`C42376300`, `72 Vdc`, `0.50 A` hold / `1.0 A` trip, `F1812`)** (`pad_err = 0.00044 mm`).
   - `C1, C7, C10`: consolidated from `2× 4.7 µF 50 V` (`C29823`) + `1× 2.2 µF 50 V` (`C50254`) → **`3× 2.2 µF 100 V` X7R `1206` (`C577211`, YAGEO `CC1206KKX7R0BB225`)** (`pad_err = 0.00042 mm`; saves 1 Extended feeder). Re-verified `R10 = 1 Ω` `14.4 V` hot-plug RLC ODE (`L = 1–10 µH`, `R_in = 0.20–0.35 Ω`): `V_PROT,pk = 14.28–20.74 V` nom (`21.24 V` at `−20%`, `22.16 V` at `−50%` DC-bias derating; `≪ 40 V` `V_RWM`, `E_R10 ≤ 0.42 mJ`).
   - `C2, C3`: `100 nF 50 V` (`C14663`) → **`100 nF 100 V` X7R `0603` (`C15725`, Samsung `CL10B104KC8NNNC`)** (`pad_err = 0.00002 mm`).
   - *(Lower-cost Option A — `SMBJ28A` keeping `50 V` caps & `60 V` PTC, sacrificial on `35–40 V / 400 ms` Pulse 5b — saves `$6.26` subtotal / `$8.45` landed; see [`docs/JLCPCB_PRICING_AND_MAX_TURNKEY_REPORT.md`](../../docs/JLCPCB_PRICING_AND_MAX_TURNKEY_REPORT.md).)*
3. **`P1-3` — Mandatory inline harness fuse (not on PCB):** Solder a **fast-acting `1 A`, `≥ 60 VDC` axial/pico fuse** — **Littelfuse `0251001.NRT1L`** (PICO II 251 Series, Very Fast-Acting, `1 A`, `125 VAC / 125 VDC`, `300 A @ 125 VDC` / `50 A @ 125 VAC`, `Ø2.8 × 7.11 mm`, `0.256 A²s`; [LCSC `C178926`](https://www.lcsc.com/product-detail/C178926.html), [JLCPCB `C178926`](https://jlcpcb.com/partdetail/Littelfuse-0251001NRT1L/C178926), [datasheet](https://www.lcsc.com/datasheet/C178926.pdf)) — directly onto **J1962M Pin 16** inside the OBD-II plug housing, upstream of the `28 AWG` pigtail and `J1` (see Step 3.2).

## What Changed in v2.0 (Zero Soldering on the Carrier PCB!)
1. **Eliminated `JP1` manual solder bridge → `U5` TI `LM66100DCKR` (`C2869734`) + `R15` `100 kΩ` (`C25803`):**
   - `U5` `~CE` (pin 3) is driven by `U4` pin 14 (`USB_VBUS`) with `R15 = 100 kΩ` pulldown to `GND` (in parallel with XIAO's onboard `R5 = 100 kΩ`).
   - USB-C unplugged: `U5` ON (`91 mΩ` typ, `V_XIAO = 3.292 V` typ, `[3.193, 3.385] V` worst-case). Sleep drain: **`30.15 µA` typ** (`+0.13 µA` vs v1.0 `30.02 µA`).
   - USB-C plugged in (OBD unplugged OR even accidentally connected): `VBUS = 5 V > VIN + 80 mV` turns `U5` OFF in `2 µs` (`IOUT,OFF = 0.2 µA` typ, `0.5 µA` max @ `25 °C`, `1.7 µA` max @ `-40..+85 °C`). Flash and re-flash UF2 anytime with zero soldering!
2. **Eliminated `J1` PTH solder pads → `J1` JST-GH 1.25 mm 2P side-entry locking socket `SM02B-GHS-TB(LF)(SN)` (`C189893`):**
   - `1.0 A AC/DC (AWG #26)`, `50 V AC/DC`, `500 VAC/min` withstand, `-40..+105 °C`, `PA9T` UL94V-0, positive tactile locking latch, `0.65 mm` pad-to-pad HV gap (`≥ 0.50 mm`).
   - `4.25 mm` header / `4.35 mm` mated (`GHR-02V-S`, `3.75 mm` wide), exits `-Y` at bottom-left (`X = [5.475, 9.225] mm`, `0.575 mm` clear of `X = 9.8` J1962 pillar, `2.775 mm` clear of `X = 12.0` locating rib, `7.025 mm` clear of `S1` boss).
   - **100% Top-side SMT:** `47` SMT parts (`151` joints), `57` tented `Ø0.6/0.3 mm` vias, `0` PTH component holes, `0` `B.Mask` openings, `0` bottom-side solder fillets.

## 1. Upload to JLCPCB (https://cart.jlcpcb.com/quote)
- **Recommended (XIAO `nRF52840` pre-soldered):**
  1. `gerbers.zip` (RS-274X Gerbers + Excellon PTH/NPTH drill, 12 files)
  2. `BOM.csv` (28 lines: 7 Basic, 4 Preferred, 17 Extended; includes `C17209540`)
  3. `CPL.csv` (47 Top-side SMT placements, 151 joints)
- **Fallback (DIY XIAO, only if `C17209540` is out of stock):**
  1. `gerbers.zip` (same file)
  2. `BOM_no_xiao.csv` (27 lines: 7 Basic, 4 Preferred, 16 Extended)
  3. `CPL_no_xiao.csv` (46 Top-side SMT placements, 137 joints)

### Exact JLCPCB Settings
- **PCB:** `FR-4`, `2` layers, `40 × 37 mm`, Qty `5`, `1` design, `Single PCB`, `1.6 mm`, `Green` / `White`, `HASL (with lead)` (`$2.00`; or `LeadFree HASL` `+$1.10` for RoHS, `ENIG` `+$16.80` for maximum `U4` pad flatness), `1 oz`, Via Covering **`Tented`**, Remove Order Number **`Specify a location`** (`JLCJLCJLCJLC` on `B.SilkS`).
- **PCBA:** `ON`, **`Economic`**, **`Top Side`**, Qty **`2`** (or `5`), Tooling holes **`Added by JLCPCB`**, Confirm Parts Placement **`Yes`** (`+$0.45` recommended).
- **DFM notes:** (a) If JLCPCB asks why `U4` (`C17209540`) has `14` pads instead of `22`, confirm bottom pads `15–22` (NFC, BAT±, SWD) are intentionally omitted/NC over soldermask; `C17209540` is sold as a 3-piece kit (board + 2 loose headers) — confirm SMT-reflow the XIAO board only, do not install headers. (b) If breakaway edge rails are added, snap off and **file mouse-bite nubs flush** (`v1.1` locating ribs leave `0.15 mm`/side; `U4` USB-C sits `0.03 mm` inside `+Y`). (c) Never attach a LiPo battery to `U4`'s `BAT+` pad.
- **2D/3D placement preview check (vs [`docs/images/fig2_pcb_callout_and_3d.png`](../../docs/images/fig2_pcb_callout_and_3d.png)):**
  - `U4` (XIAO): USB-C points **UP** (`+Y`), `D0` top-left.
  - `J1` (`SM02B-GHS-TB`): plug opening faces **DOWN** (`-Y`), mounting tabs at bottom, Pin-1 (`+12V_RAW`) **top-left**.
  - `D1` (`SS2200`, `C14332`): cathode stripe faces **RIGHT** (toward white bar & dot, `V_PROT`).
  - `D2` (`SMBJ40A`, `C157525`): cathode stripe faces **UP** (toward white bar & dot, `V_PROT`).
  - `U1` (`LM5164`), `U3` (`TPS22919`), `U5` (`LM66100`), `D3` (`LBAV199`), `K1–K6` (`TLP172AM`): Pin-1 dot **top-left**.
  - `U2` (`MCP1700`): Pin-1 **bottom-right** (single tab pin 3 on left).
  - `J2` (6P) & `J3` (8P): signal pins **left**, mounting tabs **right**, Pin-1 **top-left**.

## 2. Live-Verified Pricing Snapshot — v2.0b (Dec 28, 2026 PT, Oct 22 2026 Price Guide)
| Config (5 PCBs, HASL) | Goods Subtotal | US DDP Tariff (35%) | UPS Express Saver DDP | Landed Total (US) | Δ vs v2.0 (Sub / Landed) |
|---|---:|---:|---:|---:|---:|
| Economic, 2 asm, w/ XIAO | `$113.08` | `$39.58` | `$25.54` | **`$178.20`** | `+$9.31` / `+$12.57` |
| Economic, 5 asm, w/ XIAO | `$178.91` | `$62.62` | `$25.54` | **`$267.07`** | `+$10.01` / `+$13.51` |
| Economic, 2 asm, no-XIAO | `$88.34` | `$30.92` | `$25.54` | **`$144.80`** | `+$9.31` / `+$12.57` |
| Economic, 5 asm, no-XIAO | `$121.65` | `$42.58` | `$25.54` | **`$189.77`** | `+$10.00` / `+$13.50` |
| Standard, 2 asm, w/ XIAO | `$128.29` | `$44.90` | `$25.54` | **`$198.73`** | `−$1.43` / `−$1.93` |
| Standard, 5 asm, w/ XIAO | `$194.12` | `$67.94` | `$25.54` | **`$287.60`** | `−$0.74` / `−$1.00` |

*(Optional: Confirm Parts Placement `+$0.45` (`+$0.61` w/ 35% DDP), LeadFree HASL `+$1.10`, ENIG `+$16.80`. FedEx DDP `$28.26`, DHL DDP `$29.39`. Global Standard Direct Line is capped at `≤ $59` order value. Economic delta vs v2.0 is `3 × $3.07 = +$9.21` Extended feeders + `+$0.10` parts at 2 asm [`+$0.79` at 5 asm]; Standard drops by 1 line because `C1, C7, C10` merge.)*

## 3. Assembly Steps (0 Joints on Carrier PCB · 17 Total for Full 6-Button Build)
1. **Flash UF2 firmware (0 joints):** Build a PSK-provisioned `pacifica_key.uf2` per [`firmware/README.md`](../../firmware/README.md) (the CI artifact is intentionally unprovisioned/fail-closed). Plug USB-C into `U4` (board out of case, OBD unplugged), double-tap `RST`, drag-and-drop `.uf2`. `U5` (`LM66100`) auto-isolates `LM5164` — no jumper to bridge or wick. The included firmware configures `D2–D7` as `H0H1` high-drive (`7.49 mA` typ LED drive with `R4–R9 = 220 Ω`), keeps `UART0` disabled on `D6` (`P1.11`), keeps `P0.14` Hi-Z, and actuates `≤ 1` button at a time. *(Bench note: `U2` is fed upstream of `U5`, so on USB-C alone `+3V0_FOB = 0 V`; apply `+12 V` on `J1` to test donor fob power.)*
2. **OBD-II plug pigtail + mandatory `1 A` inline fuse (3 joints):** Insert 1 Red (Pin 1, left looking at PCB top, **latch facing UP**) and 1 Black (Pin 2, right) pre-crimped JST-GH silicone wire (`B07PBHN7TM`) into a `2P` `GHR-02V-S` housing. Snip to `~4–5 cm`. **Mandatory (`P1-3`):** trim and solder a **fast-acting `1 A`, `≥ 60 VDC` axial/pico fuse** — **Littelfuse `0251001.NRT1L`** (`125 VAC / 125 VDC`, `300 A @ 125 VDC`, `Ø2.8 × 7.11 mm`; [LCSC `C178926`](https://www.lcsc.com/product-detail/C178926.html), [datasheet](https://www.lcsc.com/datasheet/C178926.pdf)) — directly onto J1962M **Pin 16 (`+12V`)** inside the OBD-II plug housing, then solder the Red wire to the fuse's other lead (upstream of the `28 AWG` pigtail and `J1`; verify physical fit inside the `4–5 cm` run). Solder Black → **Pin 4 (chassis `GND`; leave Pin 5 NC!)**. **Thoroughly insulate the fuse body and all three joints with heat-shrink** (this protects the `28 AWG` lead and `1.0 A` `J1` socket on the Pacifica's always-on `10 A` Pin 16 circuit, upstream of `F1`), and **click into `J1`**.
3. **Donor fob pigtails (14 joints for all 6 buttons; 6 joints if 2-btn only):** Using `B0DJWFB7LF` pre-crimped `30 AWG` JST-SH silicone leads (double-ended — cut in half for `7.5 cm` leads):
   - `J2` (6P): `1=+3.0V_FOB` (Red), `2=GND` (Blk), `3–4=Unlock (SW2)`, `5–6=Lock (SW1)`.
   - `J3` (8P): `1–2=Liftgate (SW4)`, `3–4=Remote Start (SW3)`, `5–6=Left Slide (SW6)`, `7–8=Right Slide (SW5)`.
   - Click `J2` and `J3` into the carrier PCB.
4. **Close enclosure:** Press `4× M2×3×3` brass heat-set inserts into `top_shell`, apply `1/16 in` foam squares on `HD1–HD4` (and fob pads), slide `J1962M` + `j1962_gate` in, close with `4× M2×8` SHCS.

## 4. Package Contents
- **Upload bundle (`pcb/jlcpcb_upload/` & `pacifica_obd_carrier_jlcpcb_upload.zip`):** `gerbers.zip`, `BOM.csv`, `CPL.csv`, `BOM_no_xiao.csv`, `CPL_no_xiao.csv`, `README_ORDER_GUIDE.md`
- **KiCad 10.0.3 source (`pcb/kicad/`):** `.kicad_pro`, `.kicad_sch`, `.kicad_pcb`, `.kicad_dru`, `fp-lib-table`, `sym-lib-table`, `libs/` (`pacifica.kicad_sym` + `pacifica.pretty/*.kicad_mod`), `pacifica_obd_carrier.step`, `pacifica_obd_carrier_schematic.pdf`
- **Documentation & renders (`docs/`):** [`ELECTRONICS_PANEL_AUDIT.md`](../../docs/ELECTRONICS_PANEL_AUDIT.md), [`JLCPCB_PRICING_AND_MAX_TURNKEY_REPORT.md`](../../docs/JLCPCB_PRICING_AND_MAX_TURNKEY_REPORT.md), [`images/fig1_pcb_top_bottom_layers.png`](../../docs/images/fig1_pcb_top_bottom_layers.png), [`images/fig2_pcb_callout_and_3d.png`](../../docs/images/fig2_pcb_callout_and_3d.png)
