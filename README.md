# Pacifica OBD-II BLE Key

Minimal-profile, direct-plug, power-only OBD-II Bluetooth Low Energy fob box for a **2017 Chrysler Pacifica Limited** (FCC ID `M3N-97395900`, full 6-button build: Unlock, Lock, Left Slide, Right Slide, Liftgate, Remote Start).

- **Zero soldering on the carrier PCB (v2.0):** 100% top-side SMT (`40.0 × 37.0 × 1.6 mm`, `47` parts, `151` joints, `0` PTH component holes, `0` bottom-mask openings) assembled by JLCPCB with the Seeed XIAO `nRF52840` pre-soldered, a TI `LM66100DCKR` ideal diode (`U5`) for automatic USB-C flashing isolation (no solder jumper), and three keyed JST sockets (`J1` locking 2P JST-GH, `J2` 6P JST-SH, `J3` 8P JST-SH).
- **16 hand-solder joints total (6-button):** `2` pre-crimped JST-GH wire tips on the J1962M OBD-II plug + `14` pre-crimped JST-SH wire tips on the donor fob PCB (`8` total for 2-button Unlock/Lock).
- **Power-only OBD-II, negligible parasitic draw:** Wires only Pin 16 (`+12 V`) and Pin 4 (chassis `GND`); Pin 5 and all CAN/data pins stay disconnected. Draws **`30.15 µA` typical** at `12.6 V` while BLE advertising (`0.0651 Ah` / `0.081%` of an `80 Ah` H7 AGM battery over 90 days; `93.11 µA` worst-case at `85 °C`; `21.30 µA` in `11.8 V` LVD cutoff).
- **Compact, recessed-port enclosure:** `98.0 × 68.0 × 15.0 mm` body with a recommended **`12 mm` neck** to clear the Pacifica's recessed under-dash OBD-II pocket (plus the original `3 mm` lip variant and parametric OpenSCAD). Verified `0.000000 mm³` B-Rep interference across static, swept-assembly, and `5.0 mm` `J1` unplug checks.
- **Single-plate, support-free fitment print:** `11` PLA parts (split `12 mm` enclosure + 1:1 mockups of every inner part, including a pin-free hollow J1962 plug) on one `256 × 256 mm` Bambu Lab X1C plate with **`0.000 mm²` overhang `> 45°`** (`0` geometry/code diff against carrier PCB v2.0).

> **Status:** Hardware, CAD, and turnkey JLCPCB PCBA files are complete and verified (KiCad 10.0.3 `ERC = 0`, `DRC = 0`, `unconnected = 0`, `schematic parity = 0`, CPL vs EasyEDA `max_err = 0.00071 mm`). Firmware is not yet included in this repository; flash UF2 images over USB-C once ready.

![Carrier PCB v2.0 assembly callout, KiCad 3D views, and enclosure Z-stack](docs/images/fig2_pcb_callout_and_3d.png)

![Single-plate support-free Bambu Lab X1C fitment plate](docs/images/fig1_x1c_fitment_plate.png)

---

## Live-Verified Pricing Summary (Dec 28, 2026 PT)

Full breakdowns, 29-line LCSC BOM, tariff notes, and primary-source links are in [`docs/JLCPCB_PRICING_AND_MAX_TURNKEY_REPORT.md`](docs/JLCPCB_PRICING_AND_MAX_TURNKEY_REPORT.md).

### All-In Project Cost (Full 6-Button, 2 Assembled Boards w/ XIAO, US Landed)

| Path | JLCPCB PCBA (incl. 35% DDP + $25.54 UPS DDP) | Enclosure (incl. 40% DDP, combined ship) | Amazon Remaining Parts (incl. $1.99 ship) | All-In Total (pre-CA sales tax) | Notes |
|---|---:|---:|---:|---:|---|
| **A. X1C ASA (already own spool)** | $165.63 | $1.13 *(filament)* | $111.47 | **$277.10** *(+$1.13 fil.)* | Lowest cash outlay; fastest iteration |
| **B. JLC3DP SLS `3201PA-F` (Grayish Black)** | $165.63 | $15.58 | $111.47 | **$292.68** | Cheapest max-turnkey if no ASA (`147 °C` HDT) |
| **C. JLC3DP MJF `PA12-HP` (Dyed Black)** | $165.63 | $23.02 | $111.47 | **$300.12** | Best OEM finish & `175 °C` HDT |
| **D. X1C ASA (buy new 1 kg spool)** | $165.63 | *(in Amazon: $24.48)* | $135.95 | **$301.58** | Leaves ~950 g ASA for spares/re-prints |

*Excludes optional `$0.45` Confirm Parts Placement (`+$0.61` w/ DDP), optional `+$1.10` LeadFree HASL (`+$1.49` w/ DDP), locksmith/AlfaOBD fob programming, and sales tax on Amazon items. Combined PCBA + 3DP parcel is `~0.25–0.35 kg`, inside the flat `≤ 0.50 kg` `$25.54` UPS DDP bracket (`$0.00` extra shipping).*

### JLCPCB PCBA Matrix (5 PCBs, 2-Layer FR-4, HASL, Oct 22 2026 Fee Schedule)

| Configuration | Lines (B/P/E) | Goods Subtotal | 35% US DDP | +UPS DDP ($25.54) | +FedEx DDP ($28.26) | +DHL DDP ($29.39) |
|---|---|---:|---:|---:|---:|---:|
| **Economic · 2 asm · w/ XIAO (rec.)** | 29 (11B/4P/14E) | **$103.77** | $36.32 | **$165.63** | $168.35 | $169.48 |
| Economic · 5 asm · w/ XIAO | 29 (11B/4P/14E) | **$168.90** | $59.12 | **$253.56** | $256.28 | $257.41 |
| Economic · 2 asm · no-XIAO | 28 (11B/4P/13E) | **$79.03** | $27.66 | **$132.23** | $134.95 | $136.08 |
| Economic · 5 asm · no-XIAO | 28 (11B/4P/13E) | **$111.65** | $39.08 | **$176.27** | $178.99 | $180.12 |
| Standard · 2 asm · w/ XIAO | 29 (11B/4P/14E) | **$129.72** | $45.40 | **$200.66** | $203.38 | $204.51 |
| Standard · 5 asm · w/ XIAO | 29 (11B/4P/14E) | **$194.86** | $68.20 | **$288.60** | $291.32 | $292.45 |

*Includes JLCPCB part attrition (`loss_num`) and `min_buy` on all `29/29` in-stock LCSC lines (min stock `395`, `C17209540`). Uses the `$2.00` 5-pc promo PCB slot (`+$2.00` non-promo; `+$16.80` ENIG). Individual US orders require DDP (Dec 22, 2026 tariff FAQ: `35%` PCB/SMT, `40%` 3D printing). Global Standard Direct Line (`$6.90–$8.87`) is capped at `≤ $59` order value and is ineligible for PCBA.*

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

*Totals: **`$109.48`** (`$111.47` w/ `$1.99` ship) for 7 items without ASA; **`$133.96`** (`$135.95` w/ ship) for 8 items with ASA.*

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

### 2. Upload the v2.0 carrier PCB to JLCPCB

Upload these three files from [`pcb/jlcpcb_upload/`](pcb/jlcpcb_upload/) (also bundled in [`pacifica_obd_carrier_jlcpcb_upload.zip`](pcb/jlcpcb_upload/pacifica_obd_carrier_jlcpcb_upload.zip)) at [cart.jlcpcb.com/quote](https://cart.jlcpcb.com/quote), following [`pcb/jlcpcb_upload/README_ORDER_GUIDE.md`](pcb/jlcpcb_upload/README_ORDER_GUIDE.md):

1. [`gerbers.zip`](pcb/jlcpcb_upload/gerbers.zip)
2. [`BOM.csv`](pcb/jlcpcb_upload/BOM.csv) *(fallback if `C17209540` is out of stock: [`BOM_no_xiao.csv`](pcb/jlcpcb_upload/BOM_no_xiao.csv))*
3. [`CPL.csv`](pcb/jlcpcb_upload/CPL.csv) *(fallback: [`CPL_no_xiao.csv`](pcb/jlcpcb_upload/CPL_no_xiao.csv))*

Key settings: `FR-4`, `2` layers, `40 × 37 mm`, Qty `5`, `1.6 mm`, `1 oz`, **Tented** vias, Remove Order Number **Specify a location** (`JLCJLCJLCJLC` on `B.SilkS`), PCBA **Economic / Top Side**, Qty `2` (or `5`), Tooling holes **Added by JLCPCB**, Confirm Parts Placement **Yes** (`+$0.45` recommended). Add a DFM note for `U4` (`C17209540`): reflow the XIAO board only (omit the 2 loose pin headers; bottom pads `15–22` are intentionally NC over soldermask). Optionally add the 3 STLs in [`cad/stl/production_12mm/`](cad/stl/production_12mm/) via JLC3DP in the same cart.

### 3. Solder 16 wire tips & click all 3 JST plugs in

1. **Flash UF2 firmware (0 joints):** With the board out of the case and OBD unplugged, plug USB-C into `U4`, double-tap `RST`, and drag-and-drop your `.uf2`. `U5` (`LM66100`) auto-isolates `LM5164` in `2 µs` — no jumper to bridge or wick. Configure `D2–D7` as `H0H1` high-drive.
2. **OBD-II plug pigtail (2 joints):** Load a `2P` `GHR-02V-S` housing (`B07PBHN7TM`) looking at the PCB top with the **latch facing UP**: **Red = Pin 1 (left)** → J1962M **Pin 16 (`+12 V`)**, **Black = Pin 2 (right)** → J1962M **Pin 4 (chassis `GND`; leave Pin 5 NC)**. Snip to `~4–5 cm` and **thoroughly insulate both joints with heat-shrink** (this pigtail sits upstream of fuse `F1`).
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
cad/
  pacifica_full_fitment_plate_x1c.3mf   # 1-plate, 11-part, support-free PLA fitment set (12 mm)
  pacifica_obd_fob_box_x1c.3mf          # 4-plate X1C project (3 mm & 12 mm ASA + PLA dummies)
  README_FITMENT.md                     # Fitment print notes, assembly order & depth-stop note
  step/                                 # Full fitment assembly, 12 mm, and 3 mm STEPs
  stl/fitment/                          # 11 individual support-free fitment STLs
  stl/production_12mm/                  # 3 production 12 mm STLs (ready for JLC3DP upload)
  scad/pacifica_obd_fob_box.scad        # Parametric OpenSCAD v1.1 source
pcb/
  jlcpcb_upload/                        # gerbers.zip, BOM*.csv, CPL*.csv, order guide & upload ZIP
  kicad/                                # KiCad 10.0.3 project, libs/, board STEP & schematic PDF
docs/
  JLCPCB_PRICING_AND_MAX_TURNKEY_REPORT.md  # v2.0 PCB engineering, live pricing, BOM & SHA-256s
  ENGINEERING_SPEC.md                       # Baseline v1.1 spec, FCC fob layout & RF keepouts
  images/                                   # Renders, fitment overlay, PCB layers & spec diagrams
```

## License

[MIT](LICENSE) — Copyright (c) 2026 Daniel Suo. The MIT license applies to the original CAD, PCB, and documentation; annotated third-party reference stills in [`docs/images/pacifica_obd_fitment_overlay.png`](docs/images/pacifica_obd_fitment_overlay.png) (CarCareKiosk / YouTube `ufmcAuftMK0`) and [`docs/images/fig4_fcc_fob_annotated.png`](docs/images/fig4_fcc_fob_annotated.png) (FCC ID `M3N-97395900` filing) remain attributed to their respective sources.
