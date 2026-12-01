# MP5A2 (9mm): rounded stamped receiver, cocking tube, drum rear sight, hooded front, polymer trigger group, fixed stock.
# Real dimensions in metres; +X = muzzle. Bore axis at z = 0.042.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gunlib as G

G.reset()
STEEL = G.mat("Steel", (0.030, 0.031, 0.033), metal=0.75, rough=0.42)
POLY = G.mat("Polymer", (0.020, 0.020, 0.021), metal=0.0, rough=0.70)
MAGM = G.mat("Magazine", (0.040, 0.041, 0.043), metal=0.6, rough=0.45)
BZ = 0.042

# ---------------- receiver (stamped tube with flat sides) + cocking tube ----------------
# stamped receiver: flat sides below, a true round tube on top
G.profile("receiver", [(-0.092, 0.018), (0.100, 0.018), (0.100, 0.064), (-0.092, 0.064)], -0.0195, 0.0195, STEEL, "Steel", bevel=0.0018)
G.cyl("receiver_tube", (-0.092, 0, 0.0625), (0.100, 0, 0.0625), 0.0195, STEEL, "Steel", segs=40)
G.cyl("receiver_endcap", (-0.098, 0, 0.0625), (-0.092, 0, 0.0625), 0.0180, STEEL, "Steel", segs=40)
G.cyl("cocking_tube", (0.090, 0, 0.066), (0.300, 0, 0.066), 0.0130, STEEL, "Steel", segs=32)
G.cyl("tube_cap", (0.300, 0, 0.066), (0.306, 0, 0.066), 0.0122, STEEL, "Steel", segs=32)
# cocking handle: slot + knob angled up-left at the front of the tube
G.box("cocking_slot", 0.180, 0.262, -0.0140, -0.0120, 0.064, 0.068, G.mat("Bore", (0.005, 0.005, 0.005), 0, 0.9), "Steel", 0.0003)
G.cyl("cocking_arm", (0.255, -0.010, 0.068), (0.255, -0.030, 0.088), 0.0035, STEEL, "Steel", segs=12)
G.cyl("cocking_knob", (0.255, -0.030, 0.088), (0.255, -0.036, 0.094), 0.0060, POLY, "Polymer", segs=16)
# sights: rotary drum rear, hooded post front
G.box("rear_base", -0.078, -0.046, -0.0110, 0.0110, 0.080, 0.088, STEEL, "Steel", 0.0015)
G.cyl("rear_drum", (-0.062, -0.0115, 0.096), (-0.062, 0.0115, 0.096), 0.0118, STEEL, "Steel", segs=12, bevel=0.0010)
G.box("front_base", 0.276, 0.296, -0.0060, 0.0060, 0.076, 0.090, STEEL, "Steel", 0.0010)
hood = G.cyl("front_hood", (0.278, 0, 0.098), (0.294, 0, 0.098), 0.0130, STEEL, "Steel", segs=28)
G.boolean_cut(hood, [G.cyl("hood_hole", (0.270, 0, 0.100), (0.300, 0, 0.100), 0.0102, STEEL, "Cut", segs=28, bevel=0)])
G.box("front_post", 0.2845, 0.2875, -0.0011, 0.0011, 0.090, 0.103, STEEL, "Steel", 0.0002)
# ejection port + forward claw mount slots (welded-on scope base studs), selector on the left
G.box("ejection_port", 0.020, 0.060, 0.0192, 0.0202, 0.050, 0.070, G.mat("Bore", (0.005, 0.005, 0.005), 0, 0.9), "Steel", 0.0003)
for x in (-0.040, 0.050):
    G.box(f"claw_stud{x}", x, x + 0.010, -0.0145, 0.0145, 0.082, 0.0855, STEEL, "Steel", 0.0006)
G.profile("selector", [(-0.040, 0.010), (-0.020, 0.018), (-0.018, 0.013), (-0.038, 0.004)], -0.0215, -0.0195, STEEL, "Steel", bevel=0.0005)
G.cyl("selector_hub", (-0.036, -0.0215, 0.010), (-0.036, -0.0195, 0.010), 0.0060, STEEL, "Steel", segs=16)
# barrel and three-lug muzzle
G.cyl("barrel", (0.100, 0, BZ), (0.322, 0, BZ), 0.0088, STEEL, "Steel", segs=24)
G.cyl("muzzle_ring", (0.296, 0, BZ), (0.322, 0, BZ), 0.0110, STEEL, "Steel", segs=24)
for i in range(3):
    a = math.radians(90 + i * 120)
    cy, cz = math.cos(a) * 0.0118, math.sin(a) * 0.0118
    G.box(f"lug{i}", 0.302, 0.316, cy - 0.0025, cy + 0.0025, BZ + cz - 0.0025, BZ + cz + 0.0025, STEEL, "Steel", 0.0005)
G.cyl("bore", (0.318, 0, BZ), (0.324, 0, BZ), 0.0045, G.mat("Bore", (0.005, 0.005, 0.005), 0, 0.9), "Steel", segs=20, bevel=0)

# ---------------- slim tapered handguard ----------------
G.profile("handguard", [(0.100, 0.014), (0.212, 0.020), (0.218, 0.028), (0.218, 0.054), (0.212, 0.058), (0.100, 0.060)], -0.0215, 0.0215, POLY, "Polymer", bevel=0.0085, segs=3)
for i in range(5):
    x = 0.120 + i * 0.018
    g = G.box(f"hg_slot{i}", x, x + 0.007, -0.03, 0.03, 0.024, 0.050, POLY, "Cut", 0)
    G.boolean_cut(G.bpy.data.objects["handguard"], [g])

# ---------------- magazine housing, polymer trigger group with integral grip ----------------
G.profile("magwell", [(0.052, 0.020), (0.100, 0.020), (0.100, -0.010), (0.094, -0.022), (0.056, -0.022), (0.050, -0.008)], -0.0150, 0.0150, STEEL, "Steel", bevel=0.0020)
G.profile("mag_release", [(0.040, 0.004), (0.050, 0.004), (0.050, -0.016), (0.042, -0.020)], -0.0100, 0.0100, STEEL, "Steel", bevel=0.0010)
G.profile("trigger_group", [(-0.084, 0.020), (0.040, 0.020), (0.040, 0.006), (0.034, -0.030), (0.024, -0.040), (-0.012, -0.040),
                            (-0.014, -0.052), (-0.024, -0.084), (-0.032, -0.108), (-0.066, -0.104), (-0.066, -0.088), (-0.056, -0.050), (-0.064, -0.020), (-0.084, 0.004)],
          -0.0160, 0.0160, POLY, "Polymer", bevel=0.0040, segs=3)
guard_hole = G.profile("guard_hole", [(-0.006, 0.004), (0.028, 0.004), (0.024, -0.026), (0.016, -0.032), (-0.004, -0.032)], -0.03, 0.03, POLY, "Cut", bevel=0)
G.boolean_cut(G.bpy.data.objects["trigger_group"], [guard_hole])
G.profile("trigger", [(0.008, 0.004), (0.013, 0.004), (0.012, -0.012), (0.004, -0.022), (0.001, -0.020), (0.007, -0.010)], -0.0030, 0.0030, STEEL, "Steel", bevel=0.0005)
G.cyl("tg_pin_f", (0.030, -0.0170, 0.012), (0.030, 0.0170, 0.012), 0.0030, STEEL, "Steel", segs=12)
G.cyl("tg_pin_r", (-0.074, -0.0170, 0.012), (-0.074, 0.0170, 0.012), 0.0030, STEEL, "Steel", segs=12)

# ---------------- fixed A2 stock ----------------
# A2 fixed stock: straight comb, slim wrist, stepped toe
G.profile("stock", [(-0.098, 0.074), (-0.328, 0.076), (-0.340, 0.072), (-0.342, -0.034), (-0.332, -0.042), (-0.296, -0.036),
                    (-0.262, -0.014), (-0.236, -0.014), (-0.170, 0.018), (-0.120, 0.030), (-0.098, 0.034)], -0.0175, 0.0175, POLY, "Polymer", bevel=0.0050, segs=3)
G.profile("buttplate", [(-0.340, 0.076), (-0.348, 0.074), (-0.350, 0.066), (-0.350, -0.036), (-0.344, -0.044), (-0.338, -0.042)], -0.0185, 0.0185, POLY, "Polymer", bevel=0.0025)
G.cyl("sling_rear", (-0.320, -0.020, 0.040), (-0.320, 0.020, 0.040), 0.0035, STEEL, "Steel", segs=12)
G.cyl("sling_front", (0.240, -0.015, 0.066), (0.240, 0.015, 0.066), 0.0030, STEEL, "Steel", segs=12)

# ---------------- 30-round curved 9mm magazine ----------------
front, rear = [], []
N = 12
for i in range(N + 1):
    t = i / N
    z = 0.016 - 0.210 * t
    front.append((0.0935 + 0.030 * t * t, z))
    rear.append((0.0565 + 0.034 * t * t, z))
G.profile("mag_body", front + list(reversed(rear)), -0.0110, 0.0110, MAGM, "Mag", bevel=0.0012)
for side, (y0, y1) in (("l", (-0.0120, -0.0106)), ("r", (0.0106, 0.0120))):
    G.profile(f"mag_rib_{side}", [(p[0] - 0.010, p[1]) for p in front[2:10]] + [(p[0] + 0.010, p[1]) for p in reversed(rear[2:10])], y0, y1, MAGM, "Mag", bevel=0.0005)
G.profile("mag_floor", [(0.0870, -0.192), (0.1270, -0.191), (0.1290, -0.202), (0.0860, -0.204)], -0.0128, 0.0128, POLY, "Mag", bevel=0.0015)

objs = G.merge_groups("MP5")
print("TRIS", {o.name: G.tri_count([o]) for o in objs}, "TOTAL", G.tri_count(objs))
G.render_previews("MP5", length=0.75)
print("FBX", G.export_fbx("MP5", objs))
