# M60 (7.62 NATO, belt fed): box receiver, feed cover, barrel carry handle, gas cylinder + folded bipod,
# straight stock with shoulder rest, OD ammo box on the left with a linked brass belt into the feed tray.
# Real dimensions in metres; +X = muzzle. Bore axis at z = 0.062.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gunlib as G

G.reset()
STEEL = G.mat("Steel", (0.034, 0.035, 0.036), metal=0.75, rough=0.45)
POLY = G.mat("Polymer", (0.022, 0.022, 0.023), metal=0.0, rough=0.70)
OD = G.mat("OliveDrab", (0.075, 0.082, 0.045), metal=0.2, rough=0.65)
BRASS = G.mat("Brass", (0.55, 0.38, 0.12), metal=0.9, rough=0.30)
BZ = 0.062

# ---------------- receiver + feed cover ----------------
G.profile("receiver", [(-0.175, 0.016), (0.165, 0.016), (0.165, 0.094), (-0.170, 0.094), (-0.175, 0.086)], -0.0250, 0.0250, STEEL, "Steel", bevel=0.0020)
G.profile("feed_cover", [(-0.030, 0.094), (0.165, 0.094), (0.165, 0.108), (0.150, 0.118), (-0.020, 0.118), (-0.030, 0.110)], -0.0285, 0.0285, STEEL, "Steel", bevel=0.0035)
G.box("cover_latch", -0.046, -0.030, -0.014, 0.014, 0.094, 0.112, STEEL, "Steel", 0.0015)
for i in range(4):
    G.box(f"cover_rib{i}", 0.010 + i * 0.034, 0.016 + i * 0.034, -0.0290, 0.0290, 0.110, 0.1185, STEEL, "Steel", 0.0006)
# folding rear sight leaf and its base
G.box("rear_sight_base", -0.120, -0.070, -0.016, 0.016, 0.094, 0.102, STEEL, "Steel", 0.0015)
G.profile("rear_leaf", [(-0.112, 0.102), (-0.078, 0.102), (-0.080, 0.110), (-0.110, 0.110)], -0.012, 0.012, STEEL, "Steel", bevel=0.0008)
# charging handle (right) and the belt feed opening (left)
G.box("charging_slot", -0.030, 0.080, 0.0250, 0.0262, 0.044, 0.050, G.mat("Bore", (0.005, 0.005, 0.005), 0, 0.9), "Steel", 0.0002)
G.cyl("charging_handle", (0.060, 0.025, 0.047), (0.060, 0.050, 0.047), 0.0065, STEEL, "Steel", segs=16)
G.box("feed_tray_lip", 0.040, 0.150, -0.0300, -0.0250, 0.084, 0.096, STEEL, "Steel", 0.0006)
for x in (-0.140, -0.100, 0.120):
    G.cyl("rivet", (x, -0.026, 0.030), (x, 0.026, 0.030), 0.0032, STEEL, "Steel", segs=12)

# ---------------- trigger group + pistol grip ----------------
G.profile("guard", [(0.040, 0.016), (0.040, -0.034), (0.028, -0.044), (-0.026, -0.044), (-0.036, -0.032), (-0.036, 0.016),
                    (-0.030, 0.016), (-0.030, -0.028), (-0.022, -0.038), (0.026, -0.038), (0.034, -0.030), (0.034, 0.016)], -0.0070, 0.0070, STEEL, "Steel", bevel=0.0010)
G.profile("trigger", [(0.004, 0.016), (0.010, 0.016), (0.008, -0.004), (0.000, -0.018), (-0.004, -0.016), (0.003, -0.004)], -0.0035, 0.0035, STEEL, "Steel", bevel=0.0005)
G.profile("grip", [(-0.040, 0.016), (-0.010, 0.016), (-0.012, -0.006), (-0.024, -0.050), (-0.030, -0.092), (-0.036, -0.108), (-0.072, -0.104),
                   (-0.070, -0.088), (-0.060, -0.048), (-0.050, -0.010)], -0.0170, 0.0170, POLY, "Polymer", bevel=0.0045, segs=3)

# ---------------- stock with folding shoulder rest ----------------
G.profile("stock", [(-0.175, 0.090), (-0.440, 0.096), (-0.452, 0.090), (-0.452, -0.040), (-0.440, -0.050), (-0.380, -0.040),
                    (-0.260, -0.006), (-0.200, 0.010), (-0.175, 0.018)], -0.0215, 0.0215, POLY, "Polymer", bevel=0.0060, segs=3)
G.profile("buttplate", [(-0.452, 0.096), (-0.460, 0.094), (-0.462, 0.086), (-0.462, -0.042), (-0.456, -0.052), (-0.450, -0.050)], -0.0230, 0.0230, STEEL, "Steel", bevel=0.0020)
G.profile("shoulder_rest", [(-0.468, 0.106), (-0.462, 0.106), (-0.462, 0.090), (-0.470, 0.082), (-0.476, 0.090)], -0.0200, 0.0200, STEEL, "Steel", bevel=0.0012)
G.cyl("sling_rear", (-0.400, -0.024, 0.060), (-0.400, 0.024, 0.060), 0.0040, STEEL, "Steel", segs=12)

# ---------------- forend, barrel, gas system, sights, flash hider, carry handle ----------------
G.profile("forend", [(0.165, 0.010), (0.320, 0.016), (0.326, 0.024), (0.326, 0.050), (0.320, 0.056), (0.165, 0.058)], -0.0300, 0.0300, POLY, "Polymer", bevel=0.0060, segs=3)
for i in range(6):
    x = 0.185 + i * 0.022
    g = G.box(f"forend_slot{i}", x, x + 0.008, -0.04, 0.04, 0.020, 0.048, POLY, "Cut", 0)
    G.boolean_cut(G.bpy.data.objects["forend"], [g])
G.cyl("barrel", (0.165, 0, BZ), (0.610, 0, BZ), 0.0120, STEEL, "Steel", segs=28)
G.cyl("barrel_ring", (0.165, 0, BZ), (0.190, 0, BZ), 0.0170, STEEL, "Steel", segs=28)
G.cyl("gas_cylinder", (0.240, 0, BZ - 0.032), (0.520, 0, BZ - 0.032), 0.0140, STEEL, "Steel", segs=24)
G.profile("gas_block", [(0.500, BZ - 0.050), (0.530, BZ - 0.050), (0.530, BZ + 0.016), (0.500, BZ + 0.016)], -0.0160, 0.0160, STEEL, "Steel", bevel=0.0025)
G.profile("front_sight", [(0.560, BZ + 0.008), (0.580, BZ + 0.008), (0.576, BZ + 0.048), (0.568, BZ + 0.048)], -0.0040, 0.0040, STEEL, "Steel", bevel=0.0008)
G.cyl("front_sight_band", (0.560, 0, BZ), (0.580, 0, BZ), 0.0145, STEEL, "Steel", segs=24)
G.cyl("flash_hider", (0.610, 0, BZ), (0.668, 0, BZ), 0.0130, STEEL, "Steel", r1=0.0175, segs=32)
G.cyl("bore", (0.660, 0, BZ), (0.670, 0, BZ), 0.0062, G.mat("Bore", (0.005, 0.005, 0.005), 0, 0.9), "Steel", segs=20, bevel=0)
# carry handle on the barrel
G.cyl("handle_post_f", (0.300, 0, BZ + 0.012), (0.300, 0, BZ + 0.060), 0.0060, STEEL, "Steel", segs=14)
G.cyl("handle_post_r", (0.215, 0, BZ + 0.012), (0.215, 0, BZ + 0.060), 0.0060, STEEL, "Steel", segs=14)
G.cyl("handle_grip", (0.200, 0, BZ + 0.064), (0.315, 0, BZ + 0.064), 0.0110, POLY, "Polymer", segs=24, bevel=0.0015)
G.box("handle_clamp", 0.205, 0.310, -0.014, 0.014, BZ + 0.008, BZ + 0.018, STEEL, "Steel", 0.0015)
# bipod: yoke on the gas cylinder, legs folded back along it, feet
G.cyl("bipod_yoke", (0.488, 0, BZ - 0.046), (0.502, 0, BZ - 0.046), 0.0180, STEEL, "Steel", segs=24)
for y in (-0.015, 0.015):
    G.cyl(f"bipod_leg{y}", (0.490, y, BZ - 0.046), (0.215, y * 1.2, BZ - 0.052), 0.0055, STEEL, "Steel", segs=14)
    G.cyl(f"bipod_foot{y}", (0.215, y * 1.2, BZ - 0.052), (0.200, y * 1.2, BZ - 0.052), 0.0090, STEEL, "Steel", segs=14)

# ---------------- 100-round ammo box (left side) + linked belt into the feed tray ----------------
G.profile("ammo_box", [(0.030, -0.110), (0.150, -0.110), (0.150, 0.040), (0.030, 0.040)], -0.110, -0.040, OD, "Ammo", bevel=0.0040, segs=2)
G.box("ammo_lid", 0.026, 0.154, -0.114, -0.036, 0.040, 0.050, OD, "Ammo", 0.0030)
G.box("ammo_latch", 0.140, 0.156, -0.112, -0.090, 0.010, 0.032, STEEL, "Steel", 0.0010)
G.box("ammo_bracket", 0.050, 0.130, -0.042, -0.025, 0.010, 0.060, STEEL, "Steel", 0.0015)
# belt: rounds side by side along X (each lying across Y, nose toward the feed tray),
# the strip curving up out of the box mouth into the tray
for i in range(10):
    t = i / 9
    x = 0.040 + i * 0.0120
    z = 0.046 + 0.044 * t * t
    y = -0.060 + 0.034 * t
    G.cyl(f"case{i}", (x, y - 0.026, z), (x, y + 0.010, z), 0.0060, BRASS, "Brass", segs=12, bevel=0.0003)
    G.cyl(f"bullet{i}", (x, y + 0.010, z), (x, y + 0.026, z), 0.0042, BRASS, "Brass", r1=0.0012, segs=12, bevel=0.0002)
    G.box(f"link{i}", x - 0.0058, x + 0.0058, y - 0.020, y - 0.004, z - 0.0068, z - 0.0050, STEEL, "Steel", 0.0003)

objs = G.merge_groups("M60")
print("TRIS", {o.name: G.tri_count([o]) for o in objs}, "TOTAL", G.tri_count(objs))
G.render_previews("M60", length=1.15)
print("FBX", G.export_fbx("M60", objs))
