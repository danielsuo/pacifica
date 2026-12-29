# Single-Plate Support-Free Full Fitment Mockup (12 mm Neck, Bambu Lab X1C)

`pacifica_full_fitment_plate_x1c.3mf` packs the complete **12 mm-neck** 2017 Chrysler Pacifica Limited OBD-II BLE fob box fitment enclosure **plus 1:1 physical mockups of all inner parts** onto **one `256 × 256 mm` plate** (`11` parts, `Bambu PLA Basic @BBL X1C`, `0.20mm Standard @BBL X1C`, `enable_support = 0`, single color, zero AMS swaps).

- **Overhangs `> 45°`:** `0.000 mm²` on all `11/11` parts (max slope `40.40°`, zero supports, zero bridges).
- **Filament & time (analytical estimate, not pre-sliced in Bambu Studio CLI):** `60.68 cm³` (`76.46 g` at 100% solid, `1.26 g/cm³`); `~69 g` estimated sliced; `~71–97 min` including `~6 min` X1C prep.
- **Brim:** Only `j1962_gate_12mm` uses a `5 mm` outer brim (printed on its `-X` end for continuous `Y–Z` layers). All other 10 parts use `no_brim`.
- **Slice preview:** Always inspect the **Slice preview** in Bambu Studio before printing — especially the smaller `0.4 mm` recessed labels (`COIL` at `3.2 mm` and `CARRIER` at `3.4 mm`), which sit near the `0.4 mm` nozzle stroke threshold even with Arachne enabled (all other labels are `4.0–5.8 mm`).
- **Material note:** PLA is for **fitment testing only**. Print the final in-vehicle enclosure in neat **non-CF ASA**.

## Dry-Fit Assembly Order

1. **Attach the 12 mm neck:** Drop `top_shell_neck_12mm` into `top_shell_body_12mm` shifted `2.0 mm` toward `-Y` (clears across `dy = -2.2..-1.5 mm`), then slide `+Y` `2.0 mm` to engage the three `36.9°` dovetail wedges. Closing the bottom lid traps the neck against `-Y` backout; add an optional small dab of CA glue along the seam if you plan repeated car plug/unplug cycles (front-up tilt engagement on the two `1.9 mm` front wedges is modest).
2. **Assemble & seat the pin-free J1962 plug:** Press `j1962_tail_mockup` (`2× Ø3.0 mm` pegs, `0.10 mm/side` press-fit) into the underside of `j1962_plug_mockup`. Slide the plug into the neck C-slot from `-Y`, then slide `j1962_gate_12mm` in from `-Y` to lock the fourth side.
3. **Assemble the double-sided fob PCB mockup:** Press `fob_lf_coil_mockup` (`5.0 × 3.5 mm` peg, `COIL`) and `fob_cr2032_mockup` (`7.0 × 3.5 mm` peg, `BATT`) into the underside of `fob_pcb_mockup` (optional dab of glue or tape).
   - **Orientation check:** The two peg sizes prevent swapping `COIL` and `BATT`, but each rectangular peg is symmetric — **orient both blocks so the recessed `COIL` and `BATT` labels face inward toward the center of the fob PCB** (inserting either block `180°` reversed extends it past the cradle end wall).
   - Press both pegs completely flush with the top of `fob_pcb_mockup` (`Z = 7.70 mm`).
4. **Seat inner mockups in `bottom_lid_12mm`:** Drop in `carrier_pcb_mockup` (includes `J1` `SM02B-GHS-TB` + mated `GHR-02V-S` `-Y` plug tab, `J2` 6P & `J3` 8P mated JST-SH, `K1–K6`, `U1`, `L1`, `U5`, and XIAO `nRF52840` + USB-C), `fob_pcb_mockup` (6 raised `SW1–SW6` switches + recessed unwired `SW7` marker), and `foam_pad_mockup` (`3.0 mm` tile with 6 switch-clearance windows and two `1.0 mm` stepped pads under the fob hold-downs).
5. **Close the box:** Raise `bottom_lid_12mm` into `top_shell_body_12mm` (locks both `j1962_gate_12mm` and `top_shell_neck_12mm`).
   - **Rigid-PLA stackup note:** `foam_pad_mockup` has `0.000 mm` nominal Z clearance at its two `1.0 mm` stepped hold-down pads (and the fob underside pegs sit flush at `Z = 7.70 mm`), so expect a snug lid close in rigid PLA (even `+0.1 mm` print over-extrusion will feel firm). In the real build, `1/16 in` (`1.59 mm`) closed-cell neoprene foam compresses into that `1.0 mm` gap and never sits over the switches.

## Car Dry-Plug Safety & Depth-Stop Note

- `j1962_plug_mockup` is **100% plastic and pin-free**: SAE J1962 Fig. A2 hollow trapezoid shroud (`38.05 × 14.91 mm` inner, `40.45 × 17.31 mm` outer, `11.95 mm` cavity depth), `8.0 mm` open relief slot on the narrow (`+Y`) wall for the vehicle retaining tab, and a `2.50 mm` recessed pin-field floor (`J1962` label top stays `2.10 mm` below the depth stop).
- **Depth-stop offset:** To keep a `>= 1.20 mm` support-free shroud wall above the `38.5 × 16.5 mm` C-slot groove, the `38.9°` flare places the mating depth stop at `Z = 28.50 mm` (`+1.30 mm` vs the one-piece `dummy_gauge_12mm` at `27.20 mm`, and `-0.20 mm` vs the nominal production plug model cavity floor at `28.70 mm`). If your Pacifica's dash recess looks tight within `~1 mm`, double-check with `dummy_gauge_12mm` as well.
