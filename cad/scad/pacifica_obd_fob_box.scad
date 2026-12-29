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
