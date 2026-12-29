# Pacifica OBD-II BLE Carrier PCB v2.0b — Max-Turnkey JLCPCB Upgrade & Live Itemized Pricing

**Date:** Mon Dec 28, 2026 (`10:48 PM PT` v2.0b BOM update; baseline v2.0 `6:21 PM PT` / `2026-12-29 UTC`) · **Target:** Full 6-button build (`Unlock`, `Lock`, `Left Slide`, `Right Slide`, `Liftgate`, `Remote Start`) · **Board:** `40.0 × 37.0 × 1.6 mm` (`1,434.55 mm²`, `7.0 × 6.5 mm` `S4` notch) · **Enclosure:** Verified `v1.1` `98 × 68 × 15 mm` (`3 mm` lip & `12 mm` recessed-port neck)

> **v2.0b Update (Zero-Gerber-Respin Electronics Panel `P1` Fixes — GO TO ORDER):** Following the independent 3-reviewer audit ([`ELECTRONICS_PANEL_AUDIT.md`](ELECTRONICS_PANEL_AUDIT.md)), `v2.0b` swaps `R4–R9` (`330 Ω → 220 Ω` Basic `C22962`), `D1` (`SS210 →` MDD `SS2200` `C14332`), and applies **Option B** non-sacrificial `40 V / 400 ms` Pulse 5b protection (`D2` Littelfuse `SMBJ40A` `C157525`, `F1` LUTE `1812L050/72GR` `C42376300`, `C1/C7/C10` consolidated to `3× 2.2 µF 100 V` X7R `C577211`, `C2/C3` upgraded to `100 nF 100 V` X7R `C15725`), plus a mandatory **fast-acting `1 A`, `≥ 60 VDC` inline fuse** (Littelfuse `0251001.NRT1L`, [LCSC `C178926`](https://www.lcsc.com/product-detail/C178926.html)) at J1962M Pin 16. `gerbers.zip`, `CPL.csv`, and `CPL_no_xiao.csv` are byte-identical to v2.0. Economic 2-asm w/ XIAO delta vs v2.0: **`+$9.31` goods subtotal** (`$103.77 → $113.08`; `3 × $3.07 = +$9.21` Extended feeders + `+$0.0966` parts), **`+$12.57` US landed** (`$165.63 → $178.20` w/ 35% DDP + UPS DDP) — and only **`+$6.26` subtotal / `+$8.45` landed** over sacrificial Option A (`SMBJ28A`). See §2.1a for the Option A vs Option B comparison.

## 1. Executive Summary

We upgraded the Pacifica OBD-II carrier PCB from **v1.0** to **v2.0 (100% Top-Side SMT, Zero-Solder Carrier PCB)** and pulled **live, primary-source JLCPCB + JLC3DP pricing, US shipping, and US DDP tariff rates** on Dec 28, 2026 PT:

- **ZERO soldering on the JLCPCB carrier PCB (`0` joints, down from `3` in v1.0):**
  1. **`JP1` manual solder bridge eliminated** → replaced by **TI `LM66100DCKR` ideal diode (`U5`, `C2869734`, stock `15,345`)** + **`R15` `100 kΩ` (`C25803`, Basic, already on BOM)**. USB-C `VBUS` (`U4` pin 14) automatically shuts `U5` OFF in `2 µs` (`0.2 µA` typ / `0.5 µA` max @ `25 °C` / `1.7 µA` max @ `−40..+85 °C` reverse leakage). Flash and re-flash UF2 anytime with zero soldering. Sleep drain moves by just **`+0.13 µA`** (`30.02 → 30.15 µA` typ, `0.081%` of an `80 Ah` H7 AGM over 90 days).
  2. **`J1` through-hole OBD-II solder pads eliminated** → replaced by **JST-GH 1.25 mm 2-pin side-entry locking SMD socket `SM02B-GHS-TB(LF)(SN)` (`C189893`, stock `14,570`)** (`1.0 A` @ AWG #26, `50 V AC/DC`, `500 VAC/min`, `−40..+105 °C`, positive latch, `0.65 mm` pad-to-pad HV gap). Every connection to the carrier PCB now **clicks in via keyed JST** (`J1` 2P JST-GH, `J2` 6P JST-SH, `J3` 8P JST-SH). `0` PTH component holes, `0` `B.Mask` openings, `0` bottom-side solder fillets.
- **Recommended JLCPCB order (v2.0b, Economic PCBA, 5 PCBs / 2 assembled, XIAO `nRF52840` pre-soldered, HASL):**
  - **Goods subtotal:** **`$113.08`** *(`+$9.31` vs v2.0 `$103.77` for `P1-1` + `P1-2` Option B: `+$9.21` for 3 net Extended feeders + `+$0.10` parts)*.
  - **US DDP import tariff (`35.00%`, mandatory for US individuals):** **`$39.58`** *(vs `$36.32` in v2.0)*.
  - **US shipping (UPS Express Saver DDP, 2–4 business days, `≤ 500 g`):** **`$25.54`** *(FedEx DDP `$28.26`, DHL DDP `$29.39`; Global Standard Direct Line `$6.90–$8.87` is capped at `≤ $59` order value and therefore **ineligible** for the PCBA order)*.
  - **Total landed to California (2 assembled boards, w/ XIAO):** **`$178.20`** *(`+$12.57` vs v2.0 `$165.63`; `+$0.61` if adding recommended `$0.45` Confirm Parts Placement; **5 assembled = `$267.07`** landed, `+$13.51` vs v2.0 `$253.56`)*.
- **Optional JLC3DP `12 mm` 3-part enclosure add-on (combined into the same `≤ 500 g` UPS DDP parcel = `$0.00` extra shipping!):**
  - **SLS `3201PA-F` Nylon (Grayish Black, `147 °C` HDT):** **`$11.13`** + `$4.45` (`40%` DDP) = **`$15.58`** *(cheaper than buying a `$24.48` 1 kg ASA spool if you don't already own ASA!)*.
  - **MJF `PA12-HP` Nylon (Black, `175 °C` HDT):** **`$16.44`** + `$6.58` (`40%` DDP) = **`$23.02`** *(Natural Gray: `$20.85`)*.
  - **Bambu X1C ASA (home print):** **`$1.13`** of filament (`46.2 g` solid at `1.07 g/cm³`, ~`49 g` incl. purge) if you already own ASA, or **`$24.48`** for a new 1 kg Polymaker ASA spool (`B09DKPYYBP`).
- **Remaining owner hand-soldering (full 6-button build, v2.0b):** **`17` joints total — `0` on the carrier PCB** (`3` on the J1962M OBD-II plug: Pin 16 → `1 A` inline pico fuse → Red JST-GH wire, plus Black → Pin 4; and `14` JST-SH wire tips → donor fob PCB; `9` total if 2-button only).
- **All verification gates passed (`exit 0`):** KiCad 10.0.3 `ERC = 0`, `DRC = 0` (`--refill-zones`), `unconnected = 0`, `schematic parity = 0`; independent `F_Cu.gtl` (`151` `TO.P`) vs `CPL.csv` vs live EasyEDA `0°` (`0.00000 mm` centroid error and `pad 1 = K` at `−X` on v2.0b `D1`/`D2`, `pad_err ≤ 0.00071 mm` on all other checked parts; see §8 for `D1`/`D2` alternate EasyEDA template pitch note); `build123d` B-Rep **`0.000000 mm³`** across the `v1.1` `3 mm` and `12 mm` enclosure STEPs (static, KiCad STEP, `−15..0 mm` Z-sweep, mated plugs + wire bends, and `5.0 mm` `J1` `−Y` unplug sweep); `28/28` LCSC parts in stock (min `395`).

### All-In Project Cost Comparison (v2.0b, Full 6-Button Build, 2 Assembled Boards w/ XIAO, US Landed)

| Path | JLCPCB PCBA (incl. 35% DDP + $25.54 UPS DDP) | Enclosure (incl. 40% DDP, combined ship) | Amazon Remaining Parts (incl. $1.99 ship) | **All-In Total (pre-CA sales tax)** | Notes |
|---|---:|---:|---:|---:|---|
| **A. X1C ASA (already own ASA spool)** | $178.20 | $1.13 *(filament)* | $111.47 | **$289.67** *(+$1.13 fil.)* | Lowest cash outlay; tightest fit iteration |
| **B. JLC3DP SLS `3201PA-F` (Grayish Black)** | $178.20 | $15.58 | $111.47 | **$305.25** | **Cheapest max-turnkey** if no ASA on hand (`147 °C` HDT) |
| **C. JLC3DP MJF `PA12-HP` (Dyed Black)** | $178.20 | $23.02 | $111.47 | **$312.69** | Best OEM finish & `175 °C` HDT; still < buying ASA spool |
| **D. X1C ASA (buy new 1 kg spool)** | $178.20 | *(in Amazon: $24.48)* | $135.95 | **$314.15** | Leaves ~950 g ASA for spares/re-prints |

*(Excludes the mandatory loose `1 A` inline axial fuse — Littelfuse `0251001.NRT1L`, [LCSC `C178926`](https://www.lcsc.com/product-detail/C178926.html), `$0.2414/ea` on JLCPCB/LCSC plus any separate shipping — optional `$0.45` Confirm Parts Placement [`+$0.61` w/ DDP], optional `+$1.10` LeadFree HASL [`+$1.49` w/ DDP], locksmith/AlfaOBD fob programming if not already owned, and California sales tax on Amazon items. If JLC3DP is ordered separately instead of combined in one cart, add `$8.03` Global Standard Direct Line [8–10 bd, `0.20 kg`, `≤ $59`].)*

### Visuals & Packaged Artifacts

- **JLCPCB Upload Bundle (v2.0b):** [pacifica_obd_carrier_jlcpcb_upload.zip](../pcb/jlcpcb_upload/pacifica_obd_carrier_jlcpcb_upload.zip) (`75,443 B`, `6` entries: `gerbers.zip`, `BOM*.csv`, `CPL*.csv`, `README_ORDER_GUIDE.md`; `sha256: 6f377a2aacd616393c6e139f65a26bca3bba82aa676dbe843391988fb9d2e606`) — complete KiCad 10.0.3 source & board STEP in [`pcb/kicad/`](../pcb/kicad/)
- **Layer & Keepout Inspection (Fig 1):** [fig1_pcb_top_bottom_layers.png](images/fig1_pcb_top_bottom_layers.png) (`516,150 B`)
- **Assembly Callout, 3D & Z-Stack (Fig 2):** [fig2_pcb_callout_and_3d.png](images/fig2_pcb_callout_and_3d.png) (`488,118 B`)
- **Schematic PDF (v2.0b):** [pacifica_obd_carrier_schematic.pdf](../pcb/kicad/pacifica_obd_carrier_schematic.pdf) (`164,270 B`)

![Fig 2 — v2.0 Zero-Solder Assembly Callout, KiCad 3D & Z-Stack](images/fig2_pcb_callout_and_3d.png)

![Fig 1 — v2.0 2-Layer Copper, Courtyard & Keepout Inspection](images/fig1_pcb_top_bottom_layers.png)

---

## 2. Exact Itemized JLCPCB PCBA Pricing (Live, Dec 28, 2026 PT)

All tables quote **5 fabricated PCBs** (`40 × 37 mm`, 2-layer FR-4, `1.6 mm`, Green/White, `1 oz`, `HASL (with lead)`, tented vias, `Specify a location` for `JLCJLCJLCJLC`) with **2 or 5 boards assembled** (JLCPCB minimum PCBA qty = `2`, verified via `smt_least_paster = 2`), including **every part's JLCPCB attrition allowance (`loss_num`) and `min_buy`**. Primary fee schedule is JLCPCB's live [PCB Assembly Cost Guide](https://jlcpcb.com/help/article/pcb-assembly-price) (last updated **Oct 22, 2026**). Note that JLCPCB's live `calculationGoodsCostsNew` API returned **`$2.00`** (`specialMoney`, 5-pc `≤ 100 × 100 mm` promo; non-promo `originMoney.dummyMoney = $4.00` if the account has already used its promo slot), `pcbWeight = 0.03 kg`, `orderTotalWeight = 147.0 g`.

### 2.1 Primary Matrix — v2.0b Economic vs Standard PCBA (Oct 22, 2026 Official Fee Schedule)

| Configuration (5 PCBs, HASL) | Lines (B/P/E) | Joints | PCB | Setup | Stencil | Feeders | SMT | Pack | Parts (w/ loss) | **Subtotal** | **35% DDP** | **+UPS DDP ($25.54)** | +FedEx DDP ($28.26) | +DHL DDP ($29.39) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **Econ · 2 asm · w/ XIAO (REC)** | 28 (7B/4P/17E) | 302 | $2.00 | $8.18 | $1.53 | $52.19 | $0.48 | $0.00 | $48.70 | **$113.08** | $39.58 | **$178.20** | $180.92 | $182.05 |
| Econ · 5 asm · w/ XIAO | 28 (7B/4P/17E) | 755 | $2.00 | $8.18 | $1.53 | $52.19 | $1.21 | $0.00 | $113.80 | **$178.91** | $62.62 | **$267.07** | $269.79 | $270.92 |
| Econ · 2 asm · no-XIAO | 27 (7B/4P/16E) | 274 | $2.00 | $8.18 | $1.53 | $49.12 | $0.44 | $0.00 | $27.07 | **$88.34** | $30.92 | **$144.80** | $147.52 | $148.65 |
| Econ · 5 asm · no-XIAO | 27 (7B/4P/16E) | 685 | $2.00 | $8.18 | $1.53 | $49.12 | $1.10 | $0.00 | $59.73 | **$121.65** | $42.58 | **$189.77** | $192.49 | $193.62 |
| Std · 2 asm · w/ XIAO | 28 (7B/4P/17E) | 302 | $2.00 | $25.56 | $8.21 | $42.84 | $0.48 | $0.50 | $48.70 | **$128.29** | $44.90 | **$198.73** | $201.45 | $202.58 |
| Std · 5 asm · w/ XIAO | 28 (7B/4P/17E) | 755 | $2.00 | $25.56 | $8.21 | $42.84 | $1.21 | $0.50 | $113.80 | **$194.12** | $67.94 | **$287.60** | $290.32 | $291.45 |
| Std · 2 asm · no-XIAO | 27 (7B/4P/16E) | 274 | $2.00 | $25.56 | $8.21 | $41.31 | $0.44 | $0.50 | $27.07 | **$105.09** | $36.78 | **$167.41** | $170.13 | $171.26 |
| Std · 5 asm · no-XIAO | 27 (7B/4P/16E) | 685 | $2.00 | $25.56 | $8.21 | $41.31 | $1.10 | $0.50 | $59.73 | **$138.41** | $48.44 | **$212.39** | $215.11 | $216.24 |

#### 2.1a v2.0b BOM Delta — Option B (Selected) vs Option A vs v2.0 Baseline (Econ · 2 asm · w/ XIAO)

| Variant | Lines (B/P/E) | `D1` / `D2` / `F1` / Input MLCCs | Parts (2 asm) | Subtotal | Δ Sub vs v2.0 | UPS DDP Landed | Δ Landed vs v2.0 | `40 V / 400 ms` Pulse 5b |
|---|---|---|---:|---:|---:|---:|---:|---|
| v2.0 baseline *(superseded)* | 29 (11B/4P/14E) | `SS210` / `SMBJ24A` / `60 V` / `50 V` (`R4–R9 = 330 Ω`) | $48.60 | $103.77 | — | $165.63 | — | Fails (`P1-1`, `P1-2`) |
| Option A *(minimal alt.)* | 29 (10B/4P/15E) | `SS2200` (`C14332`) / `SMBJ28A` (`C178227`*) / `60 V` / `50 V` | $48.58 | $106.82 | `+$3.05` | $169.75 | `+$4.12` | Sacrificial crowbar (cleared by `1 A` fuse) |
| **Option B — v2.0b (SELECTED)** | **28 (7B/4P/17E)** | `SS2200` (`C14332`) / `SMBJ40A` (`C157525`) / `72 V` (`C42376300`) / `3× 2.2 µF` (`C577211`) + `100 nF` (`C15725`) `100 V` | **$48.70** | **$113.08** | **`+$9.31`** | **$178.20** | **`+$12.57`** | **Non-sacrificial** (`V_BR,min = 41.54 V @ −40 °C`) |

*\*Option A with MDD `SMBJ28A` (`C113997`, stock `63,982`) is `$106.73` subtotal / `$169.63` landed. Option B with separate `2× 4.7 µF 100 V` (`C2997285`) + `2.2 µF 100 V` (`C577211`) adds a 4th Extended feeder (`$117.59` subtotal, `+$13.82` vs v2.0) and is unnecessary because `3× 2.2 µF 100 V` keeps `14.4 V` hot-plug ringing at `14.28–20.74 V` nom (`21.24 V` at `−20%`, `22.16 V` at `−50%` DC-bias; `E_R10 ≤ 0.42 mJ`, `≪ 40.0 V` `V_RWM`). Option B is `+$6.26` subtotal (`+$8.45` landed) over Option A (`C178227`). Note: the 22 unchanged BOM lines carry their `6:21 PM PT` Dec 28, 2026 live prices; the 6 swapped lines were queried live at `10:45–10:46 PM PT` Dec 28, 2026.*

**Fee-schedule mechanics & add-ons** ([`pcb-assembly-price`](https://jlcpcb.com/help/article/pcb-assembly-price), live API):
- **Economic PCBA:** Setup `$8.18`, stencil `$1.53`, feeder loading **`$3.07` per Extended part** (`Basic` & `Preferred Extended` = `$0.00`), SMT `$0.0016/joint`, packing `Free`, min single-PCB size **`10 × 10 mm`** (live `size_1` API: `10×10` to `400×400 mm` — `40 × 37 mm` fits directly).
- **Standard PCBA (single-side):** Setup `$25.56`, stencil `$8.21`, feeder loading **`$1.53` on ALL lines** (Basic + Preferred + Extended), SMT `$0.0016/joint`, packing `$0.50 + $0.00003 × 49 cm² = $0.5015`. Min PCB size is **`70 × 70 mm`** (live `size_0` API: `70×70` to `500×460 mm`), so `40 × 37 mm` requires breakaway edge rails/panelization to `≥ 70 × 70 mm` (still `≤ 100 × 100 mm`, `$2.00` base). JLCPCB's **Handling Fee** rule requires `Standard − Economic ≥ $14.93`; here the gap is **`$15.21`** (w/ XIAO) and **`$16.75`** (no-XIAO), so the handling shortfall is **`$0.00`**. *(Note: Standard's `$0.48/board` minimum SMT surcharge is documented for bulk orders; even if applied to `2` or `5` boards, it would add at most `+$0.48` / `+$1.19`.)*
- **X-ray & special fees:** Verified **`xray_flag = false`** and **`special_fee = $0.00`** on all v2.0 baseline parts; all 6 v2.0b replacement lines are standard 2-pin SMD passives/diodes (`0603`/`1206`/`1812`/`SMA`/`SMB`, Economic PCBA eligible, no BGA/X-ray).
- **Optional PCB/PCBA add-ons (before 35% DDP):**
  - **Confirm Parts Placement** (recommended, [guide](https://jlcpcb.com/help/article/how-to-check-and-confirm-parts-placement-before-assembly)): **`+$0.45`** (`+$0.61` w/ DDP).
  - **LeadFree HASL-RoHS** (live API `$3.10` vs `$2.00`): **`+$1.10`** (`+$1.49` w/ DDP).
  - **ENIG-RoHS** (live API `$18.80` vs `$2.00`): **`+$16.80`** (`+$22.68` w/ DDP).
  - **Non-promo 5-pc PCB slot** (if `$2` promo already used): **`+$2.00`** (`+$2.70` w/ DDP).
  - **Optional `U1` reel swap (`C477928` `LM5164DDAR` vs `C2071198` `LM5164DDAT`):** Identical TI silicon, stock `1,680` vs `408`, `$4.1452` vs `$4.8330` — saves **`$1.38`** (2 asm) / **`$3.44`** (5 asm) before DDP if `C2071198` ever runs low.
- **Rounding note:** Subtotals are summed from exact 4-decimal component/SMT figures then rounded to `$0.01`; `35% DDP` is rounded half-up on the displayed subtotal (`$113.08 × 0.35 = $39.578 → $39.58`), and landed totals equal `Subtotal + DDP + Shipping` to the exact penny. *(On `Econ 5 no-XIAO`, displayed line items sum to `$121.66` vs exact `subtotal_exact = $121.6543 → $121.65` because `smt = $1.0960` and `parts = $59.7283` each round up by `< 0.5¢`.)*
- **Why `with XIAO` beats `no-XIAO`:** Pre-soldering `2×` XIAO adds `$24.74` subtotal (`$33.40` landed w/ 35% DDP) — vs buying just **1×** XIAO on Amazon for `$16.99` (or **2×** for `$33.98`) **plus** hand-soldering `14` castellated pads per board!

### 2.2 Parity Check — Sep 09, 2026 FAQ Nominal USD Rates vs v1.0

JLCPCB's [PCBA FAQs](https://jlcpcb.com/help/article/pcb-assembly-faqs) (updated Sep 09, 2026) still lists nominal `$8.00` setup / `$1.50` stencil / `$3.00` Extended feeder / `$0.0017/joint` (the table used in v1.0). JLCPCB notes live checkout fluctuates slightly with USD/CNY FX (about `+1.1%` between the two tables):

| Config (Economic, 5 PCBs, HASL) | v1.0 (FAQ rates) | v2.0 (FAQ rates) | v2.0 − v1.0 (pure upgrade) | v2.0 (Oct 2026 guide) | FX/table delta |
|---|---:|---:|---:|---:|---:|
| 2 asm, w/ XIAO | $94.86 | $102.61 | **+$7.75** | $103.77 | +$1.16 |
| 5 asm, w/ XIAO | $158.42 | $167.79 | **+$9.37** | $168.90 | +$1.11 |
| 2 asm, no-XIAO | $70.18 | $77.94 | **+$7.76** | $79.03 | +$1.09 |
| 5 asm, no-XIAO | $101.22 | $110.60 | **+$9.38** | $111.65 | +$1.05 |

*(Pure v2.0 upgrade cost at qty 2 = `2 × $3.00` Extended feeders [`J1` + `U5`] + `4 × $0.3348 = $1.3392` [`J1` incl. 2 loss] + `2 × $0.1860 = $0.3720` [`U5`] + `+$0.0408` [`+24` SMT joints: `139 → 151`/bd × 2] + live FX/unit-price rounding = `+$7.75`!)*

### 2.3 Live US Shipping Tiers & Weight Brackets (California / `countryCode=US`)

Queried live from `https://cart.jlcpcb.com/api/overseas-core-platform/shoppingCart/calculateGoodsFreight` and `https://jlc3dp.com/api/overseas3dpOrderPlatform/tdpCart/calculateShippingCost` on Dec 28, 2026 PT (JLCPCB prices US courier tiers flat by `countryCode=US` and chargeable weight bracket; remote-area surcharges do not apply to standard California metro ZIPs):

| Carrier / Service | Transit Time | `0.147 kg` (5 PCBs) | `0.20 kg` (PCBA or 3DP) | `0.35–0.50 kg` (PCBA + 3DP combined) | `0.60 kg` (next tier) | Limits & Eligibility |
|---|---|---:|---:|---:|---:|---|
| **UPS Express Saver (DDP)** | 2–4 bus. days | $25.54 | **$25.54** | **$25.54** | $30.43 | `≤ 10,000 kg`, no price cap — **lowest eligible for PCBA** |
| **FedEx Express (DDP)** | 3–5 bus. days | $28.26 | $28.26 | $28.26 | $39.17 | `≤ 10,000 kg`, no price cap |
| **DHL Express (DDP)** | 2–4 bus. days | $29.39 | $29.39 | $29.39 | $30.73 | `≤ 10,000 kg`, no price cap |
| DHL Express (non-DDP / CPT) | 2–4 bus. days | $29.39 | $29.39 | $29.39 | $30.73 | Company accounts only (individuals must use DDP) |
| Global Standard Direct Line | 8–10 bus. days | $6.90 | $8.03 *(`0.25 kg`: $8.87)* | — | — | **`≤ 1.5 kg`, `≤ $59` order value cap** — **3DP-only** (ineligible for PCBA ≥ `$88.34`) |

*(Combined parcel weight: 5 PCBs `30 g` + SMT parts `~15 g` + 3× `12 mm` 3DP parts `~56 g` + packaging `~150–200 g` ≈ **`0.25–0.35 kg`**, comfortably inside the flat `≤ 0.50 kg` `$25.54` UPS DDP bracket. Even if combined box volumetric weight ticked to `0.60 kg`, UPS DDP is only `+$4.89` [`$30.43`].)*

### 2.4 US Tariff / Import-Duty Disclosure (China-Origin PCBA & 3DP)

Verified directly from JLCPCB's [U.S. Tariff Policy FAQ](https://jlcpcb.com/help/article/us-tariff-policy-faq) (last updated **Dec 22, 2026**) and its embedded official DDP rate table:
- **No `$800` de minimis exemption** for China-origin imports (ended May 2, 2025). **Individual US customers are required to ship DDP** (Delivered Duty Paid — JLCPCB pre-collects duty at checkout and handles customs clearance; no surprise courier brokerage bill on delivery).
- **Rate breakdown:** Reciprocal & additional/fentanyl tariffs expired Feb 24, 2026 (`0%`); Section 301 = **`25%`**; Section 122 tariff effective Jul 24, 2026 (official `12.5%`, JLCPCB states its collected rate is set at **`10%`**); regular MFN HS duty = `0–7.5%`.
- **JLCPCB pre-collected DDP rates (flat, no after-delivery refund or surcharge for `35%–90%` tier):**
  - **`PCB`: `35.00%`** · **`SMT` (PCBA): `35.00%`**
  - **`3D` (`Resin, Nylon, PA12-CF, ABS, ASA, PLA, TPU Plastic`): `40.00%`**
  - *(Standalone steel `Stencil` is `90.00%` — not applicable here because the `$1.53` internal PCBA stencil stays at JLCPCB and is billed inside `SMT`.)*
- **Caveat:** Confirm the exact checkout DDP line item before paying, as JLCPCB could adjust its `10%` Section 122 component to `12.5%` (`+2.5%`, i.e. `+$2.83` on `$113.08`) or update rates on short notice.

---

## 3. Optional JLC3DP 3D-Printing Add-On (`12 mm` Enclosure) vs Bambu X1C ASA

Exact CAD volumes of the `v1.1` `12 mm` recessed-port neck enclosure ([`cad/stl/production_12mm/`](../cad/stl/production_12mm/)):
- `top_shell.stl`: `19.539 cm³` → JLC3DP billable weight `19.54 × 1.3 g/cm³ =` **`25.40 g`** *(**uploaded live** to `jlc3dp.com/3d-printing-quote`; all **9/9** materials below returned HTTP 200 live API quotes matching `max(startPrice, round(g × rate × colorCoeff, 2))` to the exact penny, `craftFee = $0.00`, `bigGoodFee = $0.00`!)*
- `bottom_lid.stl`: `21.258 cm³` → `21.26 × 1.3 =` **`27.64 g`** *(computed from the identical live-verified JLC3DP per-gram rate & formula; bbox/vol ratio `7.3 ≪ 55`, so `bigGoodFee = $0.00`)*
- `j1962_gate.stl`: `2.361 cm³` → `2.36 × 1.3 =` **`3.07 g`** *(hits per-part `startPrice` floor on MJF/SLS/FDM)*
- **Total:** `43.158 cm³` (`56.11 g` JLC3DP billable at `1.3 g/cm³`; `46.18 g` solid ASA at `1.07 g/cm³`, or `48.77 g` at `1.13 g/cm³` PolyLite ASA TDS density).

| Tech | Material (Color) | HDT (Primary Source) | vs `85 °C` Cabin | Tolerance | Live Rate (Min) | `top_shell` *(live)* | `bottom_lid` *(calc)* | `j1962_gate` *(calc)* | **3-Part Sub** | 40% DDP | **Combined w/ PCBA** | Standalone (+$8.03 GSDL) | Notes |
|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| MJF | [PA12-HP Nylon (Black)](https://jlc3dp.com/help/article/pa12-hp-nylon) | 175 °C (0.45 MPa) | PASS (+90 °C) | ±0.3 mm | $0.29/g (min $1.05) | $7.37 | $8.02 | $1.05 | **$16.44** | $6.58 | **$23.02** | $31.05 | Best OEM look & heat-set inserts; dyed black incl. |
| MJF | [PA12-HP Nylon (Natural Gray)](https://jlc3dp.com/help/article/pa12-hp-nylon) | 175 °C (0.45 MPa) | PASS (+90 °C) | ±0.3 mm | $0.29×0.9/g (min $1.05) | $6.63 | $7.21 | $1.05 | **$14.89** | $5.96 | **$20.85** | $28.88 | 0.9× color coeff; same PA12, undyed gray |
| SLS | [3201PA-F Nylon (Grayish Black)](https://jlc3dp.com/help/article/3201pa-f-nylon) | 147 °C (0.45 MPa) | PASS (+62 °C) | ±0.3 mm | $0.19/g (min $1.05) | $4.83 | $5.25 | $1.05 | **$11.13** | $4.45 | **$15.58** | $23.61 | **Best value JLC3DP**; matte charcoal, heat-set OK |
| SLS | [3301PA Nylon (White)](https://jlc3dp.com/help/article/3301pa-nylon) | 140–147 °C (0.45 MPa; 55 °C @ 1.8 MPa) | PASS (+55 °C) | ±0.3 mm | $0.22/g (min $1.05) | $5.59 | $6.08 | $1.05 | **$12.72** | $5.09 | **$17.81** | $25.84 | White PA12; note 1.8 MPa HDT is 55 °C |
| SLS | [1172Pro Nylon (White)](https://jlc3dp.com/help/article/precimid-1172-pro) | 179 °C (0.45 MPa) | PASS (+94 °C) | ±0.3 mm | $0.24/g (min $1.05) | $6.10 | $6.63 | $1.05 | **$13.78** | $5.51 | **$19.29** | $27.32 | Highest HDT; white grainy finish |
| SLA | [JLC Temp Resin (Faint Yellow)](https://jlc3dp.com/help/article/jlc-temp-resin) | 101 °C (0.45 MPa; Tg 130 °C) | PASS (+16 °C) | ±0.2 mm | $0.15/g (min $0.32) | $3.81 | $4.15 | $0.46 | **$8.42** | $3.37 | **$11.79** | $19.82 | Thermoset — **cannot** melt heat-set inserts (glue/tap) |
| SLA | [CBY Resin (Faint Yellow)](https://jlc3dp.com/help/article/cby-photosensitive-resin) | 72–80 °C (0.45 MPa; Tg 74–85 °C) | **FAIL** (−5 to −13 °C) | ±0.2 mm | $0.11/g (min $0.32) | $2.79 | $3.04 | $0.34 | **$6.17** | $2.47 | **$8.64** | $16.67 | Below 85 °C cabin spec — do not use |
| FDM | [ASA (Black)](https://jlc3dp.com/help/article/asa-plastic) | 97.8 °C | PASS (+12.8 °C) | ±0.3 mm | $0.28/g (min $3.16) | $7.11 | $7.74 | $3.16 | **$18.01** | $7.20 | **$25.21** | $33.24 | Min size 30×30×10 mm; $3.16/part min; pricier than MJF |
| **Home FDM** | **Bambu X1C · Polymaker ASA Black** | 103 °C (0.45 MPa; 100 °C @ 1.8 MPa) | PASS | ~±0.15 mm | $24.48 / 1 kg | — | — | — | **$1.13** *(fil.)* | $0.00 | **$1.13** *(or $24.48 spool)* | — | ~1.5 h print; zero wait; best if iterating |

**Practical JLC3DP notes** ([combine-orders guide](https://jlc3dp.com/help/article/how-to-combine-orders-for-jlc3dp-and-jlcpcb-products), [3DP capabilities](https://jlc3dp.com/capabilities/3d-printing-service)):
1. **Combined cart:** JLC3DP and JLCPCB share one shopping cart — select both to pay & ship together (est. 3DP ship date `Jan 2, 2027` for MJF/SLS/ASA, `Dec 31, 2026` for SLA — matches PCBA lead time). Note `PA12S-HP Nylon (Black)` quotes identically to `PA12-HP Nylon (Black)` (`$16.44`, est. ship `Jan 4, 2027`).
2. **Tolerance & `0.15 mm` locating ribs:** JLC3DP MJF/SLS typical tolerance is **`±0.3 mm`** (`< 100 mm`), while `v1.1` PCB locating ribs have `0.15 mm`/side clearance. If ordering MJF/SLS, expect either a light pass with a needle file/sandpaper on the 4 locating ribs (or bump rib clearance to `0.30 mm` before uploading). **Recommended workflow:** print the single-plate PLA fitment mockup (`.3mf`) on the X1C first to verify the Pacifica's recessed OBD-II port, then either print final ASA on X1C or add **SLS `3201PA-F` (`$15.58` w/ DDP)** / **MJF `PA12-HP Black` (`$23.02` w/ DDP)** to the JLCPCB cart.
3. **Heat-set inserts:** Both **MJF PA12** and **SLS PA12** are thermoplastics (melting point `~184 °C`) and accept the `4× M2×3×3` brass heat-set inserts cleanly (set iron `~220–240 °C`). **Do NOT use SLA `JLC Temp Resin` with a soldering iron** — it is a thermoset and chars instead of melting (and `CBY Resin` fails the `85 °C` cabin spec).

---

## 4. Max-Turnkey Boundary Audit (What JLCPCB Can & Cannot Do)

| Item | Can JLCPCB Do It? | Primary-Source Finding (Dec 28, 2026 PT) | Decision |
|---|---|---|---|
| **Carrier PCB + 47 SMT parts (incl. `U5`, `J1`, `J2`, `J3`)** | **YES — Economic PCBA** | `28/28` LCSC parts in stock (min `395`), `0` X-ray, `0` special fee, `100%` Top-side SMT, `40 × 37 mm ≥ 10 × 10 mm`. | **DONE in v2.0b** |
| **XIAO `nRF52840` (`C17209540`) pre-soldered** | **YES — Economic & Standard** | Live [partdetail page](https://jlcpcb.com/partdetail/Seeed-102010448/C17209540): `SMT Assembly`, **`PCBA Type: Economic and Standard`**, `MSL 1`, `SMD,21x17.8mm`, stock **`395`**, `$10.8146`/pc (`loss = 0`, `min = 1`). Add DFM remark: reflow XIAO board only (omit the 2 loose pin headers shipped in Seeed's kit; bottom pads `15–22` intentionally NC over soldermask). | **YES — include in `BOM.csv`** (`BOM_no_xiao.csv` fallback kept) |
| **Firmware pre-flashing** | **Partial — Standard PCBA only (not worth it)** | Live [PCBA Capabilities FAQ](https://jlcpcb.com/capabilities/pcb-assembly-capabilities): *"For standard assembly orders, we partially support this programming service"* — requires MPN, reserved programming interface, board image, `.hex` file, and engineering review (also listed under [PCBA landing](https://jlcpcb.com/pcb-assembly) `IC Programming`). **Not** available on Economic PCBA; forces **`+$15.21`** (`+$20.53` w/ DDP) Standard upgrade + custom quote/delay + would need SWD/USB handling (and each board is provisioned with a private 256-bit PSK at build time, plus `U4` bottom SWD pads are hidden). | **NO — use 10-sec USB-C UF2 drag-and-drop** (zero tools, zero soldering thanks to `U5`!) |
| **PCB-mount J1962M OBD-II plug** | **NO (not in stock / wrong geometry)** | Live JLCPCB parts API (`stockFlag=true`): **`J1962` = `0` in stock** (`90` total, all `0`-stock placeholders/resistors); **`OBD` = `1` in stock** — [`C46459580`](https://jlcpcb.com/partdetail/Antenk-OBD_FMB_16_SN_B_E_RV2/C46459580) (`Antenk OBD-FMB-16-SN-B-E-R-V2`, `SMD,P=4mm`, stock **`9`**, `$0.8039`), a 16-pin connector that would also force a full `98 × 68 mm` PCB + enclosure redesign (our `v1.1` box mounts a `90°` vertical J1962M in the `12 mm` neck at `Y = 0..24 mm`, orthogonal to the `40 × 37 mm` carrier). | **NO — keep `J1` JST-GH + `B0DHQTNH5G` `90°` J1962M** (`3` solder joints incl. `1 A` inline fuse) |
| **Custom wire-harness assembly (OBD-II / fob leads)** | **NO** | JLCPCB does not offer custom wire-harness/cable assembly (`/cable-assembly` and `/help/article/wire-harness` return 404; not in JLCPCB's service catalog — only PCB, PCBA, Stencil, PCB Layout, Flex Heater, JLC3DP, JLCCNC, JLCMC). `GHR-02V-S` search returns only bare un-crimped clone housings (`C339038` `A1257H-2P`, `$0.0197`, stock `12,995`), no pre-crimped J1962-to-GH leads. | **NO — use Amazon pre-crimped silicone kits** (`B07PBHN7TM` JST-GH + `B0DJWFB7LF` JST-SH; zero crimping!) |
| **3D-printed `12 mm` enclosure** | **YES — JLC3DP** | SLS `3201PA-F` **`$15.58`** w/ DDP or MJF `PA12-HP Black` **`$23.02`** w/ DDP, combined in same cart (`$0` extra ship inside `≤ 0.50 kg`). | **OPTIONAL** (great if no ASA spool on hand) |
| **Donor fob PCB soldering** | **NO** | Customer-supplied OEM/aftermarket Chrysler key fob (`B08V22CR4N`) cannot be shipped into JLCPCB Economic PCBA. | **Owner (or ~$25 local phone-repair shop)** — `14` wire tips for 6-btn |

---

## 5. PCB v2.0 Engineering & Trade-Offs

### 5.1 Eliminating `JP1` — Why `LM66100DCKR` Ideal Diode Beat Schottky Diodes

| Candidate | LCSC / Stock | `Vf` / Drop (`30 µA → 10 mA`) | Reverse Leakage (`USB-C → +3V3`) | `V_XIAO` Window (`−40..+85 °C`) | Verdict |
|---|---|---|---|---|---|
| `BAT54C` / `BAT54` (Schottky) | `C37704` / `C2135` (`122,903`) | `≤ 240 mV` @ `0.1 mA` → `≤ 400 mV` @ `10 mA` (`~160–250 mV` swing across load/temp!) | `≤ 2 µA` @ `25 V, 25 °C` (rises steeply at `85 °C`) | If `LM5164` raised to `3.50 V`, `V_XIAO` swings `~3.10–3.45 V` (fails `[3.15, 3.45] V` w/ `±1%` `R` + `VREF` tol!) + needs `RFB` re-trim | Rejected |
| `MBR0520` / `SS14` (Schottky) | `C23848` (`143,798`) / `C2480` (`2.43M`) | Lower `Vf` (`~150–250 mV`) | High `IR` (tens to hundreds of `µA` at `25–85 °C` — **fails `≤ 1 µA` / `< 10 µA`**) | Back-feeds `LM5164` & `U2` during USB-C flash | Rejected |
| **`LM66100DCKR` (TI Ideal Diode)** | **[`C2869734`](https://jlcpcb.com/partdetail/TexasInstruments-LM66100DCKR/C2869734) (`15,345`, Ext, `$0.186`)** | **`91 mΩ` typ** (`125 mΩ` max @ `3.6 V`, `210 mΩ` @ `1.8 V`) → **`0.82 mV` @ `9 mA`, `6.3 mV` worst @ `30 mA`** | **`0.2 µA` typ, `0.5 µA` max @ `25 °C`**, **`1.7 µA` max @ `−40..+85 °C`** (`VOUT − VIN ≤ 4.5 V`) | **`[3.193, 3.385] V`** (typ **`3.292 V`**) — **zero `LM5164` `RFB` change!** | **SELECTED** |

**`U5` (`LM66100DCKR`, TI `SLVSEZ8A`, SC-70-6) wiring & margins:**
- Pinout verified against `SLVSEZ8A` §5 & live EasyEDA `C2869734`: `1 = VIN (+3V3)`, `2 = GND`, `3 = ~CE (USB_VBUS, U4.14)`, `4 = N/C (NC)`, `5 = ST (GND, per datasheet "Connect to GND if not required")`, `6 = VOUT (+3V3_XIAO, U4.12)`.
- **USB-C unplugged (normal car operation):** `R15 = 100 kΩ` (in parallel with XIAO's onboard `R5 = 100 kΩ`) pulls `~CE` to `GND`. Even with `ICE = 300 nA` max and `R15` alone, `V_CE ≤ 30 mV` (`15 mV` w/ `R5`) `≪ VIN_min − 250 mV = 2.949 V` → `U5` solidly ON (`VON = −250..−80 mV`, `tON = 40 µs`).
- **USB-C plugged in (OBD unplugged OR accidentally connected):** `VBUS = 4.75–5.50 V` (within `VCE` recommended `0–5.5 V`, abs max `−0.3..6.0 V`) exceeds `VIN_max + 80 mV = 3.465 V` (`VOFF = 0..80 mV`) → `U5` turns OFF in **`2 µs`**. Reverse leakage into `+3V3` is `0.2 µA` typ / `0.5 µA` max @ `25 °C` / `1.7 µA` max @ `−40..+85 °C` (`< 10 µA` spec by `5.9×`; `5.1 µA` max even at `105 °C`).
- **`LM5164` `VOUT` & `U2` `MCP1700` dropout:** `LM5164` (`SNVSAU4D` `VREF = 1.181 / 1.200 / 1.218 V`, `R12 = 680 kΩ ±1%`, `R13 = 390 kΩ ±1%`) is untouched (`3.199 / 3.292 / 3.385 V`; Type-3 ripple & `411.5 kHz` unchanged). `U2` (`MCP1700T-3002E/TT`, `3.00 V ±2%`) stays directly on `+3V3` upstream of `U5`: headroom **`0.292 V` typ**, **`0.139 V` worst-case** (`3.199 − 3.06 V`) vs `~21 mV` max dropout @ `15 mA` fob TX (`~38 mV` @ `27 mA` inrush).

### 5.2 Updated Parasitic Sleep-Drain Budget (v2.0 vs v1.0)

`U5` adds `IQ,VIN + ICE = 0.15 + 0.16 = 0.31 µA` typ (`0.30 + 0.30 = 0.60 µA` worst-case, conservative sum) on `+3V3`; `R15` draws `0 µA` with USB-C unplugged:

| Mode | `I_12V` direct | `I_3V3` total | `U5` share | `η` | `I_12V` refl. | **v2.0 Total** | Δ vs v1.0 | 90-day Drain (`80 Ah` H7) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| BLE advertising sleep (typ, 12.6 V) | 16.04 µA | 35.00 µA | 0.31 µA | 65% | 14.10 µA | **30.15 µA** | +0.13 µA | 0.0651 Ah (0.081% H7) |
| BLE sleep (worst-case, 12.6 V, 85 °C) | 32.76 µA | 103.68 µA | 0.60 µA | 45% | 60.35 µA | **93.11 µA** | +0.35 µA | 0.2011 Ah (0.251% H7) |
| LVD cutoff (11.8 V, fob OFF) | 15.71 µA | 10.00 µA | 0.31 µA | 50% | 5.59 µA | **21.30 µA** | +0.17 µA | 0.0460 Ah (0.058% H7) |
| BLE connected idle (fob ON, 12.6 V) | 16.04 µA | 142.99 µA | 0.31 µA | 65% | 57.62 µA | **73.66 µA** | +0.12 µA | 0.1591 Ah (0.199% H7) |
| Active button pulse (1 LED + fob TX) | 16.04 µA | 23995.99 µA | 0.31 µA | 75% | 8379.55 µA | **8395.60 µA** | +0.11 µA | 18.1345 Ah (22.668% H7) |

### 5.3 Eliminating `J1` PTH — Why JST-GH `SM02B-GHS-TB(LF)(SN)`

| Candidate | Pitch / MPN | LCSC / Stock | Rating | HV Pad Gap | Mated Height / Latch | Verdict |
|---|---|---|---|---|---|---|
| JST-SH 2P | `1.0 mm` `SM02B-SRSS-TB` | `C160402` (`147,593`) | `1 A, 50 V` | `0.40 mm` **(< `0.50 mm` HV rule!)** | `2.95 mm`, friction only | Rejected (HV gap + no lock) |
| JST-PH 2P | `2.0 mm` `S2B-PH-SM4-TB` | `C54582899` (`229`, clone) | `2 A, 100 V` | `≥ 1.0 mm` | `4.8 mm`, `~7.9 mm` wide — crowds `X = 9.8` pillar & `F1/D1/D2` | Rejected (too wide, low stock) |
| JST-ZH 2P | `1.5 mm` `S2B-ZR-SM4A-TF` | `C265329` (`11,857`) | `1 A, 50 V, 85 °C` | `≥ 0.7 mm` | Friction only, `85 °C` max | Runner-up (no positive lock) |
| Molex PicoBlade 2P | `1.25 mm` `53261-0271` | `C177225` (`23,671`) | `1 A, 125 V, 85 °C` | `~0.45 mm` | Friction only, `85 °C` max | Rejected (no lock, tighter pad gap) |
| **JST-GH 2P (side-entry)** | **`1.25 mm` `SM02B-GHS-TB(LF)(SN)`** | **[`C189893`](https://jlcpcb.com/partdetail/JST-SM02B_GHS_TB_LF_SN/C189893) (`14,570`, Ext, `$0.3348`)** | **`1.0 A` (AWG #26), `50 V AC/DC`, `500 VAC/min`, `−40..+105 °C`** | **`0.65 mm` (≥ `0.50 mm`!)** | **`4.25 mm` hdr / `4.35 mm` mated, positive tactile lock** | **SELECTED** |

- **Placement & B-Rep clearances** (synced with `0` geometry/code diff against the single-plate fitment `.3mf`!): Board-local `(3.35, 3.50)`, `rot = 0°`, exits `−Y` (south). Header `bx = [0.475, 6.225], by = [0.625, 4.675], h = 4.25 mm` (`Z = 5.10..9.35 mm`). Mated `GHR-02V-S` plug (`3.75 mm` wide, `7.15 mm` total mated depth) sits at enclosure `X = [5.475, 9.225], Y = [24.525, 27.625], Z = [5.10, 9.45] mm`:
  - **`0.575 mm` `dX` / `0.775 mm` `dY`** clear of left J1962 pillar (`X = 9.8, Y = 23.75`).
  - **`2.775 mm` `dX`** clear of bottom locating rib (`X = 12.0`).
  - **`7.025 mm` `dY`** clear of `S1` screw boss (`Y_max = 17.5`) — accommodates both the **`5.5 mm` horizontal wire-bend envelope** (`3.0 mm` wide, covering `2× 28 AWG` OD `1.0 mm` or `2× 24 AWG` OD `1.4 mm`) AND a **`5.0 mm` straight `−Y` unplug sweep** (`0.000000 mm³`)!
  - **`3.55 mm`** vertical headroom below `Z = 13.0 mm` ceiling (`1.65 mm` below `Z = 11.1 mm` `6.0 mm` cap), and **`0.55 mm`** vertical clearance under the `top_shell` guide rail (`Z = 10.0 mm`, `X = [8.1, 9.3] mm`) along the `J1` `−Y` unplug/wire-exit corridor.
  - **Temperature-rating note:** Official JST GH datasheet specifies `−40..+105 °C`; JLCPCB's `C189893` parametric table still lists legacy `−25..+85 °C` (both meet the `85 °C` cabin spec).
  - **Polarity & mandatory inline fuse (`P1-3`):** When loading the `GHR-02V-S` `2P` housing (looking at the PCB top with **latch facing UP**), insert **Red = Pin 1 (left, `+12V` / OBD Pin 16)** and **Black = Pin 2 (right, `GND` / OBD Pin 4; Pin 5 NC)**. Solder a **fast-acting `1 A`, `≥ 60 VDC` axial/pico fuse** (Littelfuse `0251001.NRT1L`, [LCSC `C178926`](https://www.lcsc.com/product-detail/C178926.html), `125 VAC / 125 VDC`, `300 A @ 125 VDC`, `Ø2.8 × 7.11 mm`) directly onto J1962M Pin 16 inside the OBD-II plug housing upstream of the `28 AWG` pigtail and `J1`, and **insulate the fuse body and all three solder joints with heat-shrink** — the short `4–5 cm` `J1` pigtail sits upstream of `F1` on the vehicle's `10 A` Pin 16 circuit.
- **Wire-gauge honesty note:** Official JST-GH crimp contacts accept **`AWG #30 to AWG #26`** (insulation OD `Ø0.76–1.0 mm`), **not** `24 AWG`. Pre-crimped Amazon JST-GH silicone kits (`B07PBHN7TM`, `$18.99`, in stock; alt `B0CKZCFC54`, `$18.99`, explicitly `28 AWG`) use `28 AWG`-class silicone leads. This is electrically well-matched: our peak `12 V` draw is only **`8.40 mA`** (`30.15 µA` sleep), the upstream `1 A` fast-acting fuse protects the pigtail and `J1`, `F1` (`1812L050/72GR` in v2.0b) is **`500 mA` hold / `1.0 A` trip** (`72 V` max), and a `5 cm` `28 AWG` loop adds only `~0.02 Ω` (`~1.4 A` chassis rating). *(In v2.0b, `SMBJ40A` stands off `40 V` continuous/Pulse 5b `< 50 V` `J1` working rating and clamps fast surges at `64.5 V`, well within `J1`'s `500 VAC/min` dielectric withstand.)*
- **Note on `B.Cu` `+3V3` trace:** One `0.35 mm` `+3V3` trace runs on `B.Cu` at `bx = 30.85–30.90 mm` (left edge `30.675 mm`, strictly outside `ISO_KO = [26.2, 30.6] mm`, `0` vias in `ISO_KO`, separated from `K1–K6` `3.0 V` fob-side `F.Cu` pads by `1.6 mm` FR-4).

### 5.4 Updated Minimal-Soldering Count (v2.0b)

| Build | Carrier PCB Joints (v1.0 → **v2.0b**) | J1962M OBD-II Plug + `1 A` Fuse | Donor Fob PCB Wire Tips | **Total Owner Joints (v1.0 → v2.0b)** |
|---|---:|---:|---:|---:|
| **Full 6-button (TARGET)** | `3` → **`0`** *(−`JP1`, −`2× J1`)* | `3` *(Pin 16 → fuse → Red, Pin 4 Blk; Pin 5 NC)* | `14` *(`J2` 6P + `J3` 8P)* | `19` → **`17`** *(0 on carrier PCB!)* |
| 2-button subset (Unlock/Lock) | `3` → **`0`** | `3` | `6` *(`J2` 6P only)* | `11` → **`9`** *(0 on carrier PCB!)* |
| Full 6-button, `no-XIAO` fallback | `17` → **`14`** *(`U4` castellated)* | `3` | `14` | `33` → **`31`** |

*(Plus `4× M2×3×3` brass heat-set inserts pressed into `top_shell` with a soldering iron tip — zero solder. All `3` carrier-PCB connections click in via keyed JST; `J1` is positively latched.)*

---

## 6. Updated Amazon Remaining-Items Cart (Full 6-Button)

Replaces v1.0's `B01CQJF3BS` (`$6.98` `24 AWG` spool) with **`B07PBHN7TM`** (`$18.99`, live-verified **In Stock** Dec 28, 2026 PT, `180×` `15 cm` pre-crimped JST-GH silicone cables + `20×` `2P` housings + `100×` `Ø1 mm` heat-shrink tubes + tweezers; `+$12.01` vs v1.0). *(Other 7 ASINs carried from the v1.0 Dec 28, 2026 verification.)*

| # | ASIN | Item | Price | Notes |
|---:|---|---|---:|---|
| 1 | [`B08V22CR4N`](https://www.amazon.com/dp/B08V22CR4N) | Keyless2Go 7-btn donor fob (2017 Pacifica) | $31.45 | Required |
| 2 | [`B0DHQTNH5G`](https://www.amazon.com/dp/B0DHQTNH5G) | MeitrciL `90°` J1962M OBD-II plug 2-pk | $12.19 | `+$1.99` shipping |
| 3 | [`B0DJWFB7LF`](https://www.amazon.com/dp/B0DJWFB7LF) | JST-SH `1.0 mm` pre-crimped `30 AWG` silicone kit (`2–10P`) | $15.99 | For `J2` (6P) & `J3` (8P) |
| 4 | [`B07PBHN7TM`](https://www.amazon.com/dp/B07PBHN7TM) | **JST-GH `1.25 mm` pre-crimped silicone kit (`2–10P` + heat-shrink)** | **$18.99** | **NEW** — for `J1` (2P); alt [`B0CKZCFC54`](https://www.amazon.com/dp/B0CKZCFC54) (`$18.99`, `28 AWG`) |
| 5 | [`B09DKPYYBP`](https://www.amazon.com/dp/B09DKPYYBP) | Polymaker ASA Black `1 kg` (`PF01001`) | $24.48 | **Omit if using JLC3DP or already own ASA** |
| 6 | [`B0CS6XJSSL`](https://www.amazon.com/dp/B0CS6XJSSL) | HANGLIFE `M2×3×3` brass heat-set inserts (100-pk) | $8.99 | Uses `4` |
| 7 | [`B0GHYGPGTW`](https://www.amazon.com/dp/B0GHYGPGTW) | HEXPHANT `M2×8` SHCS (50-pk) | $6.69 | Uses `4` |
| 8 | [`B082F37WJH`](https://www.amazon.com/dp/B082F37WJH) | Yotache CR/neoprene foam `1/16 in` | $15.18 | For `HD1–HD4` & fob pads |

- **8 items (w/ XIAO on PCB, w/ ASA):** **`$133.96`** (`+$1.99` ship = **`$135.95`**)
- **7 items (w/ XIAO on PCB, NO ASA — JLC3DP or own spool):** **`$109.48`** (`+$1.99` ship = **`$111.47`**)
- **9 items (DIY `1×` XIAO `+$16.99`, w/ ASA):** **`$150.95`** (`+$1.99` ship = **`$152.94`**)
- **Plus mandatory `P1-3` inline harness fuse (separate loose part, not in Amazon total above):** **Littelfuse `0251001.NRT1L`** (PICO II 251 Series, Very Fast-Acting axial, `1 A`, `125 VAC / 125 VDC`, `300 A @ 125 VDC` / `50 A @ 125 VAC`, `Ø2.8 × 7.11 mm`, `0.256 A²s`) — [LCSC `C178926`](https://www.lcsc.com/product-detail/C178926.html) / [JLCPCB `C178926`](https://jlcpcb.com/partdetail/Littelfuse-0251001NRT1L/C178926) (`$0.2414/ea`, stock `640`, [datasheet](https://www.lcsc.com/datasheet/C178926.pdf)), or equivalent `1 A, ≥ 60 VDC` fast-acting axial/pico fuse (order `2–5` for spares).

---

## 7. Complete Live-Verified 28-Line JLCPCB SMT BOM — v2.0b (Dec 28, 2026 PT)

`7` Basic · `4` Preferred Extended (`$0` feeder on Economic) · `17` Extended · `47` placements · `151` SMT joints/board · `28/28` in stock (min **`395`**, `C17209540`). *(Omit row `U4` for `BOM_no_xiao.csv`: `27` lines, `7B/4P/16E`, `46` placements, `137` joints/board.)*

| # | Designators | LCSC | MPN | Tier | Stock | Qty/Bd | Loss | Billed (2 asm) | Billed (5 asm) |
|---:|---|---|---|---|---:|---:|---:|---:|---:|
| 1 | `C1, C7, C10` *(v2.0b)* | [C577211](https://jlcpcb.com/partdetail/YAGEO-CC1206KKX7R0BB225/C577211) | `CC1206KKX7R0BB225` | Extended | 1,932,421 | 3 | 4 | 10 × $0.1059 = $1.0590 | 19 × $0.1059 = $2.0121 |
| 2 | `C11, C12` | [C1604](https://jlcpcb.com/partdetail/1956-0603B222K500NT/C1604) | `0603B222K500NT` | Basic | 834,849 | 2 | 10 | 14 × $0.0043 = $0.0602 | 20 × $0.0043 = $0.0860 |
| 3 | `C13` | [C1671](https://jlcpcb.com/partdetail/2023-CL10C470JB8NNNC/C1671) | `CL10C470JB8NNNC` | Basic | 621,294 | 1 | 10 | 12 × $0.0057 = $0.0684 | 15 × $0.0057 = $0.0855 |
| 4 | `C2, C3` *(v2.0b)* | [C15725](https://jlcpcb.com/partdetail/16407-CL10B104KC8NNNC/C15725) | `CL10B104KC8NNNC` | Extended | 676,221 | 2 | 16 | 20 × $0.0070 = $0.1400 | 26 × $0.0070 = $0.1820 |
| 5 | `C4, C5` | [C28323](https://jlcpcb.com/partdetail/29074-CL21B105KBFNNNE/C28323) | `CL21B105KBFNNNE` | Basic | 3,973,012 | 2 | 10 | 14 × $0.0174 = $0.2436 | 20 × $0.0174 = $0.3480 |
| 6 | `C8, C9, C6` | [C95841](https://jlcpcb.com/partdetail/97045-CL21B106KOQNNNE/C95841) | `CL21B106KOQNNNE` | Extended | 529,728 | 3 | 8 | 14 × $0.0378 = $0.5292 | 23 × $0.0378 = $0.8694 |
| 7 | `D1` *(v2.0b)* | [C14332](https://jlcpcb.com/partdetail/MDD_Microdiode_Semiconductor-SS2200/C14332) | `SS2200` | Extended | 263,746 | 1 | 4 | 6 × $0.0540 = $0.3240 | 9 × $0.0540 = $0.4860 |
| 8 | `D2` *(v2.0b)* | [C157525](https://jlcpcb.com/partdetail/Littelfuse-SMBJ40A/C157525) | `SMBJ40A` | Extended | 2,050 | 1 | 2 | 4 × $0.1486 = $0.5944 | 7 × $0.1486 = $1.0402 |
| 9 | `D3` | [C12740](https://jlcpcb.com/partdetail/LRC-LBAV199LT1G/C12740) | `LBAV199LT1G` | Extended | 118,244 | 1 | 5 | 7 × $0.0355 = $0.2485 | 10 × $0.0355 = $0.3550 |
| 10 | `F1` *(v2.0b)* | [C42376300](https://jlcpcb.com/partdetail/LUTE-1812L05072GR/C42376300) | `1812L050/72GR` | Extended | 17,640 | 1 | 2 | 4 × $0.0894 = $0.3576 | 7 × $0.0894 = $0.6258 |
| 11 | `J1` *(v2.0)* | [C189893](https://jlcpcb.com/partdetail/JST-SM02B_GHS_TB_LF_SN/C189893) | `SM02B-GHS-TB(LF)(SN)` | Extended | 14,570 | 1 | 2 | 4 × $0.3348 = $1.3392 | 7 × $0.3348 = $2.3436 |
| 12 | `J2` | [C160392](https://jlcpcb.com/partdetail/JST-BM06B_SRSS_TB_LF_SN/C160392) | `BM06B-SRSS-TB(LF)(SN)` | Extended | 16,539 | 1 | 0 | 2 × $0.3513 = $0.7026 | 5 × $0.3513 = $1.7565 |
| 13 | `J3` | [C160394](https://jlcpcb.com/partdetail/JST-BM08B_SRSS_TB_LF_SN/C160394) | `BM08B-SRSS-TB(LF)(SN)` | Extended | 13,332 | 1 | 0 | 2 × $0.4175 = $0.8350 | 5 × $0.4175 = $2.0875 |
| 14 | `K2, K1, K6, K5, K4, K3` | [C2152276](https://jlcpcb.com/partdetail/TOSHIBA-TLP172AM_TPLE/C2152276) | `TLP172AM(TPL,E` | Extended | 14,548 | 6 | 0 | 12 × $0.6895 = $8.2740 | 30 × $0.5948 = $17.8440 |
| 15 | `L1` | [C44888](https://jlcpcb.com/partdetail/Sunlord-SWPA5040S150MT/C44888) | `SWPA5040S150MT` | Extended | 8,137 | 1 | 4 | 6 × $0.0764 = $0.4584 | 9 × $0.0764 = $0.6876 |
| 16 | `R1` | [C26113](https://jlcpcb.com/partdetail/26856-0805W8F2204T5E/C26113) | `0805W8F2204T5E` | Preferred | 99,491 | 1 | 10 | 12 × $0.0030 = $0.0360 | 15 × $0.0030 = $0.0450 |
| 17 | `R10` | [C17928](https://jlcpcb.com/partdetail/18616-1206W4F100KT5E/C17928) | `1206W4F100KT5E` | Basic | 276,393 | 1 | 4 | 6 × $0.0127 = $0.0762 | 9 × $0.0127 = $0.1143 |
| 18 | `R11` | [C4184](https://jlcpcb.com/partdetail/4591-0603WAF2002T5E/C4184) | `0603WAF2002T5E` | Basic | 7,817,202 | 1 | 10 | 12 × $0.0017 = $0.0204 | 15 × $0.0017 = $0.0255 |
| 19 | `R12` | [C25822](https://jlcpcb.com/partdetail/26565-0603WAF6803T5E/C25822) | `0603WAF6803T5E` | Preferred | 796,652 | 1 | 10 | 12 × $0.0015 = $0.0180 | 15 × $0.0015 = $0.0225 |
| 20 | `R13` | [C23150](https://jlcpcb.com/partdetail/23877-0603WAF3903T5E/C23150) | `0603WAF3903T5E` | Preferred | 85,519 | 1 | 10 | 12 × $0.0022 = $0.0264 | 15 × $0.0022 = $0.0330 |
| 21 | `R14, R3, R15` *(+R15)* | [C25803](https://jlcpcb.com/partdetail/26546-0603WAF1003T5E/C25803) | `0603WAF1003T5E` | Basic | 14,954,270 | 3 | 10 | 16 × $0.0015 = $0.0240 | 25 × $0.0015 = $0.0375 |
| 22 | `R2` | [C22827](https://jlcpcb.com/partdetail/23554-0603WAF1803T5E/C22827) | `0603WAF1803T5E` | Preferred | 295,610 | 1 | 10 | 12 × $0.0016 = $0.0192 | 15 × $0.0016 = $0.0240 |
| 23 | `R4, R5, R6, R7, R8, R9` *(v2.0b)* | [C22962](https://jlcpcb.com/partdetail/23689-0603WAF2200T5E/C22962) | `0603WAF2200T5E` | Basic | 2,679,789 | 6 | 10 | 22 × $0.0016 = $0.0352 | 40 × $0.0016 = $0.0640 |
| 24 | `U1` | [C2071198](https://jlcpcb.com/partdetail/TexasInstruments-LM5164DDAT/C2071198) | `LM5164DDAT` | Extended | 408 | 1 | 0 | 2 × $4.8330 = $9.6660 | 5 × $4.8330 = $24.1650 |
| 25 | `U2` | [C62244](https://jlcpcb.com/partdetail/MicrochipTech-MCP1700T_3002ETT/C62244) | `MCP1700T-3002E/TT` | Extended | 9,631 | 1 | 0 | 2 × $0.5098 = $1.0196 | 5 × $0.5098 = $2.5490 |
| 26 | `U3` | [C2149796](https://jlcpcb.com/partdetail/TexasInstruments-TPS22919DCKR/C2149796) | `TPS22919DCKR` | Extended | 62,583 | 1 | 2 | 4 × $0.1299 = $0.5196 | 7 × $0.1299 = $0.9093 |
| 27 | `U4` | [C17209540](https://jlcpcb.com/partdetail/Seeed-102010448/C17209540) | `102010448` | Extended | 395 | 1 | 0 | 2 × $10.8146 = $21.6292 | 5 × $10.8146 = $54.0730 |
| 28 | `U5` *(v2.0)* | [C2869734](https://jlcpcb.com/partdetail/TexasInstruments-LM66100DCKR/C2869734) | `LM66100DCKR` | Extended | 15,345 | 1 | 0 | 2 × $0.1860 = $0.3720 | 5 × $0.1860 = $0.9300 |
| | **TOTAL (w/ XIAO)** | | | **7B/4P/17E** | **min 395** | **47** | | **$48.6959** (`$48.70`) | **$113.8013** (`$113.80`) |

---

## 8. Verification Receipts & SHA-256 Manifest

| Gate | Tool / Scope | Result |
|---|---|---|
| Schematic ERC (extracted ZIP) | `kicad-cli sch erc --severity-all --exit-code-violations` | **`0` violations** (`exit 0`) |
| PCB DRC + parity (extracted ZIP) | `kicad-cli pcb drc --severity-all --schematic-parity --refill-zones --exit-code-violations` | **`0` violations, `0` unconnected, `0` parity** (`exit 0`) |
| Gerber & drill audit | `gerbers.zip` (12 files), `Edge_Cuts = [0, 0, 40, 37] mm` | `57` × `Ø0.30 mm` vias, **`0` PTH**, `F_Cu` `151` `TO.P`, **`B_Mask` `0` flashes**, `0` `F_Mask` inside `U4` |
| Keepouts & nets | `XIAO_NO_VIA`, `ANT_KO`, `ISO_KO`, KiCad netlist | **`0 / 0 / 0` vias**, `41` nets, `0` single-pin nets, `12` NC pins |
| Clearances | Automated Gerber/PCB geometry audit | Min trace `0.200 mm`, LV `0.225 mm`, HV **`0.5255 mm`**, HV–LVpwr `0.6146 mm`, HV–zone `0.5005 mm`, pad-to-edge **`0.323 mm`** (`J1.4` vs `R0.5` arc) |
| CPL vs EasyEDA `0°` | Independent `F_Cu.gtl` `TO.P` vs `CPL.csv` vs live EasyEDA | **v2.0 baseline: `109` pads, `max_err = 0.00071 mm`.** v2.0b swaps: `centroid_err = 0.00000 mm` & `cos(p1−p2) = +1.000000` on all 14 parts; `F1`/`C1,C7,C10`/`C2,C3`/`R4–R9` `pad_err ≤ 0.00044 mm`; `D1` (`C14332`) & `D2` (`C157525`) `pad 1 = K` at `−X` (symmetric EasyEDA template half-pitch Δ `0.3654 mm` / `0.2303 mm` for identical MDD `DO-214AC` & Littelfuse `DO-214AA` packages; `86.6%` / `91.7%` pad overlap) |
| B-Rep fitment (`3 mm` & `12 mm` STEPs) | `build123d` vs `pacifica_obd_fob_box_3mm.step` & `pacifica_obd_fob_box_12mm.step` | **`0.000000 mm³`** (static, KiCad STEP, Z-sweep, `5.0 mm` `J1` unplug, foam–comp, comp–comp) |
| Public-release hygiene scan | All repo files, `pacifica_obd_carrier_jlcpcb_upload.zip`, `gerbers.zip`, `.3mf`, & schematic PDF | **`0` hits** (no internal hostnames, usernames, local paths, or tracker IDs) |

*(Note: Local generation scripts and scratch verification JSONs are omitted from this repository; the complete KiCad 10.0.3 source lives in [`pcb/kicad/`](../pcb/kicad/) and the JLCPCB upload files live in [`pcb/jlcpcb_upload/`](../pcb/jlcpcb_upload/). Ignored KiCad DRC rules, identical to v1.0: `footprint_filters_mismatch`, `footprint_type_mismatch`, `track_not_centered_on_via`, `tuning_profile_track_geometries`.)*

### SHA-256 Manifest

```text
6f377a2aacd616393c6e139f65a26bca3bba82aa676dbe843391988fb9d2e606  pcb/jlcpcb_upload/pacifica_obd_carrier_jlcpcb_upload.zip
b33c33a986522399beec39d55dad9c5763e90f121c5c90a12f270b00ea5cb1d0  pcb/jlcpcb_upload/gerbers.zip
e12955870a2674bad9e3141edfa1b27fbc8afbad25de82e5c3a5c57c453eecad  pcb/jlcpcb_upload/BOM.csv
bdda843ff8a99bb19e7fdc27f74b21c52f611ff536648687fe8142ee8be8cde4  pcb/jlcpcb_upload/CPL.csv
9c01d8b5a31f17b608470dabefff764108ba6705120d830b9ce2bccb43490cc7  pcb/jlcpcb_upload/BOM_no_xiao.csv
8f6771788ed24aa04df817269bc4c20b9bc8d1168c44a559bde8b242ca5479bd  pcb/jlcpcb_upload/CPL_no_xiao.csv
c5ebe24f123553ed3cfd549b5b0c2315a3c64cbbd87a5ef3c9402fefd6d70feb  docs/images/fig1_pcb_top_bottom_layers.png
52ab2b2e990925744671f11dea16bd3c3afe7740a93dedf5abbb07272471879c  docs/images/fig2_pcb_callout_and_3d.png
ef13cd53b0106bce8bfbf78ae6a2c7123426c7901bd5de769e10c0a88975ee40  pcb/kicad/pacifica_obd_carrier_schematic.pdf
```

### Primary Sources
- JLCPCB PCB Assembly Cost Guide (Oct 22, 2026): https://jlcpcb.com/help/article/pcb-assembly-price
- JLCPCB PCB Assembly FAQs (Sep 09, 2026): https://jlcpcb.com/help/article/pcb-assembly-faqs
- JLCPCB PCB Assembly Capabilities (incl. MCU programming FAQ): https://jlcpcb.com/capabilities/pcb-assembly-capabilities
- JLCPCB PCBA Landing: https://jlcpcb.com/pcb-assembly
- JLCPCB U.S. Tariff Policy FAQ (Dec 22, 2026): https://jlcpcb.com/help/article/us-tariff-policy-faq
- JLCPCB Confirm Parts Placement: https://jlcpcb.com/help/article/how-to-check-and-confirm-parts-placement-before-assembly
- JLCPCB Part Pages: [`C17209540`](https://jlcpcb.com/partdetail/Seeed-102010448/C17209540), [`C189893`](https://jlcpcb.com/partdetail/JST-SM02B_GHS_TB_LF_SN/C189893), [`C2869734`](https://jlcpcb.com/partdetail/TexasInstruments-LM66100DCKR/C2869734), [`C477928`](https://jlcpcb.com/partdetail/TexasInstruments-LM5164DDAR/C477928), [`C46459580`](https://jlcpcb.com/partdetail/Antenk-OBD_FMB_16_SN_B_E_RV2/C46459580)
- JLC3DP Quote & Combine Orders: https://jlc3dp.com/3d-printing-quote · https://jlc3dp.com/help/article/how-to-combine-orders-for-jlc3dp-and-jlcpcb-products · https://jlc3dp.com/capabilities/3d-printing-service
- JLC3DP Materials: [PA12-HP](https://jlc3dp.com/help/article/pa12-hp-nylon), [3201PA-F](https://jlc3dp.com/help/article/3201pa-f-nylon), [3301PA](https://jlc3dp.com/help/article/3301pa-nylon), [1172Pro](https://jlc3dp.com/help/article/precimid-1172-pro), [JLC Temp Resin](https://jlc3dp.com/help/article/jlc-temp-resin), [CBY](https://jlc3dp.com/help/article/cby-photosensitive-resin), [ASA](https://jlc3dp.com/help/article/asa-plastic)
- Datasheets: TI `LM66100` (`SLVSEZ8A`, Jun 2019), TI `LM5164` (`SNVSAU4D`), JST `GH` series (`SM02B-GHS-TB` / `GHR-02V-S`), Nexperia `BAT54C` (`C37704`).
