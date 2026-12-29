# Pacifica OBD-II BLE Carrier PCB v2.0 — Zero-Solder JLCPCB Turnkey PCBA Package

**Target:** Full 6-button build (`Unlock`, `Lock`, `Left Slide`, `Right Slide`, `Liftgate`, `Remote Start`) for the 2017 Chrysler Pacifica Limited.
**Mechanical match:** Verified `v1.1` `98 × 68 × 15 mm` enclosure — **both** `3 mm` lip and `12 mm` recessed-port neck variants (`0.000000 mm³` B-Rep interference, including mated plugs, wire bends, `-15..0 mm` Z-sweep, and `5.0 mm` `J1` `-Y` unplug sweep).
**Board outline:** `40.0 × 37.0 × 1.6 mm` (`7.0 × 6.5 mm` `S4` notch, `R1.0` inner, `R0.5` outer).
**Generated & verified:** Dec 28, 2026 with **KiCad 10.0.3** (`ERC = 0`, `DRC = 0`, `unconnected = 0`, `schematic parity = 0`, `CPL max_err = 0.0007 mm`).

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
  2. `BOM.csv` (29 lines: 11 Basic, 4 Preferred, 14 Extended; includes `C17209540`)
  3. `CPL.csv` (47 Top-side SMT placements, 151 joints)
- **Fallback (DIY XIAO, only if `C17209540` is out of stock):**
  1. `gerbers.zip` (same file)
  2. `BOM_no_xiao.csv` (28 lines: 11 Basic, 4 Preferred, 13 Extended)
  3. `CPL_no_xiao.csv` (46 Top-side SMT placements, 137 joints)

### Exact JLCPCB Settings
- **PCB:** `FR-4`, `2` layers, `40 × 37 mm`, Qty `5`, `1` design, `Single PCB`, `1.6 mm`, `Green` / `White`, `HASL (with lead)` (`$2.00`; or `LeadFree HASL` `+$1.10`, `ENIG` `+$16.80`), `1 oz`, Via Covering **`Tented`**, Remove Order Number **`Specify a location`** (`JLCJLCJLCJLC` on `B.SilkS`).
- **PCBA:** `ON`, **`Economic`**, **`Top Side`**, Qty **`2`** (or `5`), Tooling holes **`Added by JLCPCB`**, Confirm Parts Placement **`Yes`** (`+$0.45` recommended).
- **DFM notes:** (a) If JLCPCB asks why `U4` (`C17209540`) has `14` pads instead of `22`, confirm bottom pads `15–22` (NFC, BAT±, SWD) are intentionally omitted/NC over soldermask; `C17209540` is sold as a 3-piece kit (board + 2 loose headers) — confirm SMT-reflow the XIAO board only, do not install headers. (b) If breakaway edge rails are added, snap off and **file mouse-bite nubs flush** (`v1.1` locating ribs leave `0.15 mm`/side; `U4` USB-C sits `0.03 mm` inside `+Y`).
- **2D/3D placement preview check (vs [`docs/images/fig2_pcb_callout_and_3d.png`](../../docs/images/fig2_pcb_callout_and_3d.png)):**
  - `U4` (XIAO): USB-C points **UP** (`+Y`), `D0` top-left.
  - `J1` (`SM02B-GHS-TB`): plug opening faces **DOWN** (`-Y`), mounting tabs at bottom, Pin-1 (`+12V_RAW`) **top-left**.
  - `D1` (`SS210`): cathode stripe faces **RIGHT** (toward white bar & dot).
  - `D2` (`SMBJ24A`): cathode stripe faces **UP** (toward white bar & dot).
  - `U1` (`LM5164`), `U3` (`TPS22919`), `U5` (`LM66100`), `D3` (`LBAV199`), `K1–K6` (`TLP172AM`): Pin-1 dot **top-left**.
  - `U2` (`MCP1700`): Pin-1 **bottom-right** (single tab pin 3 on left).
  - `J2` (6P) & `J3` (8P): signal pins **left**, mounting tabs **right**, Pin-1 **top-left**.

## 2. Live-Verified Pricing Snapshot (Dec 28, 2026 PT, Oct 22 2026 Price Guide)
| Config (5 PCBs, HASL) | Goods Subtotal | US DDP Tariff (35%) | UPS Express Saver DDP | Landed Total (US) |
|---|---:|---:|---:|---:|
| Economic, 2 asm, w/ XIAO | `$103.77` | `$36.32` | `$25.54` | **`$165.63`** |
| Economic, 5 asm, w/ XIAO | `$168.90` | `$59.12` | `$25.54` | **`$253.56`** |
| Economic, 2 asm, no-XIAO | `$79.03` | `$27.66` | `$25.54` | **`$132.23`** |
| Economic, 5 asm, no-XIAO | `$111.65` | `$39.08` | `$25.54` | **`$176.27`** |
| Standard, 2 asm, w/ XIAO | `$129.72` | `$45.40` | `$25.54` | **`$200.66`** |
| Standard, 5 asm, w/ XIAO | `$194.86` | `$68.20` | `$25.54` | **`$288.60`** |

*(Optional: Confirm Parts Placement `+$0.45` (`+$0.61` w/ 35% DDP), LeadFree HASL `+$1.10`, ENIG `+$16.80`. FedEx DDP `$28.26`, DHL DDP `$29.39`. Global Standard Direct Line is capped at `≤ $59` order value.)*

## 3. Assembly Steps (0 Joints on Carrier PCB · 16 Total for Full 6-Button Build)
1. **Flash UF2 firmware (0 joints):** Plug USB-C into `U4` (board out of case, OBD unplugged), double-tap `RST`, drag-and-drop `.uf2`. `U5` (`LM66100`) auto-isolates `LM5164` — no jumper to bridge or wick. Configure `D2–D7` as `H0H1` high-drive in firmware (`6.15 mA` typ LED drive).
2. **OBD-II plug pigtail (2 joints):** Insert 1 Red (Pin 1, left looking at PCB top, **latch facing UP**) and 1 Black (Pin 2, right) pre-crimped JST-GH silicone wire (`B07PBHN7TM`) into a `2P` `GHR-02V-S` housing. Snip to `~4–5 cm`, solder Red → J1962M **Pin 16 (`+12V`)** and Black → **Pin 4 (chassis `GND`; leave Pin 5 NC!)**, **thoroughly insulate both joints with heat-shrink** (this short pigtail sits **upstream of `F1`**), and **click into `J1`**.
3. **Donor fob pigtails (14 joints for all 6 buttons; 6 joints if 2-btn only):** Using `B0DJWFB7LF` pre-crimped `30 AWG` JST-SH silicone leads (double-ended — cut in half for `7.5 cm` leads):
   - `J2` (6P): `1=+3.0V_FOB` (Red), `2=GND` (Blk), `3–4=Unlock (SW2)`, `5–6=Lock (SW1)`.
   - `J3` (8P): `1–2=Liftgate (SW4)`, `3–4=Remote Start (SW3)`, `5–6=Left Slide (SW6)`, `7–8=Right Slide (SW5)`.
   - Click `J2` and `J3` into the carrier PCB.
4. **Close enclosure:** Press `4× M2×3×3` brass heat-set inserts into `top_shell`, apply `1/16 in` foam squares on `HD1–HD4` (and fob pads), slide `J1962M` + `j1962_gate` in, close with `4× M2×8` SHCS.

## 4. Package Contents
- **Upload bundle (`pcb/jlcpcb_upload/` & `pacifica_obd_carrier_jlcpcb_upload.zip`):** `gerbers.zip`, `BOM.csv`, `CPL.csv`, `BOM_no_xiao.csv`, `CPL_no_xiao.csv`, `README_ORDER_GUIDE.md`
- **KiCad 10.0.3 source (`pcb/kicad/`):** `.kicad_pro`, `.kicad_sch`, `.kicad_pcb`, `.kicad_dru`, `fp-lib-table`, `sym-lib-table`, `libs/` (`pacifica.kicad_sym` + `pacifica.pretty/*.kicad_mod`), `pacifica_obd_carrier.step`, `pacifica_obd_carrier_schematic.pdf`
- **Documentation & renders (`docs/`):** [`JLCPCB_PRICING_AND_MAX_TURNKEY_REPORT.md`](../../docs/JLCPCB_PRICING_AND_MAX_TURNKEY_REPORT.md), [`images/fig1_pcb_top_bottom_layers.png`](../../docs/images/fig1_pcb_top_bottom_layers.png), [`images/fig2_pcb_callout_and_3d.png`](../../docs/images/fig2_pcb_callout_and_3d.png)
