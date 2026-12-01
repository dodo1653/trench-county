# AKM (7.62x39): stamped receiver, ribbed dust cover, wood furniture, slant brake, bakelite banana mag.
# Real dimensions in metres; +X = muzzle. Bore axis at z = 0.050.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gunlib as G

G.reset()
STEEL = G.mat("Steel", (0.035, 0.035, 0.038), metal=0.8, rough=0.40)     # blued / phosphated steel
WOOD = G.mat("Wood", (0.150, 0.048, 0.020), metal=0.0, rough=0.38)       # laminated birch, deep red-brown lacquer
BAKE = G.mat("Bakelite", (0.170, 0.055, 0.022), metal=0.0, rough=0.30)   # plum-brown bakelite mag
BZ = 0.050

# ---------------- receiver ----------------
G.profile("receiver", [(-0.100, 0.014), (0.168, 0.014), (0.168, 0.066), (-0.094, 0.066), (-0.100, 0.058)], -0.0135, 0.0135, STEEL, "Steel", bevel=0.0012)
# ribbed dust cover (rounded top) + rear latch button
G.profile("dust_cover", [(-0.098, 0.066), (0.150, 0.066), (0.150, 0.074), (0.140, 0.080), (-0.080, 0.080), (-0.096, 0.074)], -0.0132, 0.0132, STEEL, "Steel", bevel=0.0045, segs=3)
for i in range(6):
    x = -0.070 + i * 0.012
    G.box(f"cover_rib{i}", x, x + 0.004, -0.0136, 0.0136, 0.0745, 0.0790, STEEL, "Steel", 0.0008, 1)
G.cyl("cover_latch", (-0.106, 0, 0.068), (-0.098, 0, 0.068), 0.0045, STEEL, "Steel", segs=14)
# rear sight block + tangent leaf
G.profile("rear_sight_block", [(0.150, 0.066), (0.205, 0.066), (0.205, 0.078), (0.188, 0.086), (0.160, 0.084), (0.150, 0.078)], -0.0120, 0.0120, STEEL, "Steel", bevel=0.0018)
G.box("rear_leaf", 0.168, 0.200, -0.0090, 0.0090, 0.084, 0.0880, STEEL, "Steel", 0.0006)
G.box("rear_notch", 0.168, 0.172, -0.0060, 0.0060, 0.088, 0.0935, STEEL, "Steel", 0.0004)
# trunnion rivets (the AK's tell-tale rivet pattern)
for x, z in ((0.140, 0.024), (0.150, 0.024), (0.140, 0.034), (-0.070, 0.024), (-0.080, 0.024), (0.020, 0.020), (0.030, 0.020)):
    for y in (-0.0140, 0.0140):
        G.cyl("rivet", (x, y, z), (x, y * 1.07, z), 0.0028, STEEL, "Steel", segs=12, bevel=0.0004)
# safety lever (right side, long pressed-steel lever) and charging handle on the bolt carrier
G.profile("safety", [(-0.090, 0.050), (0.060, 0.056), (0.064, 0.050), (0.040, 0.046), (-0.086, 0.044)], 0.0135, 0.0158, STEEL, "Steel", bevel=0.0006)
G.profile("safety_tab", [(-0.090, 0.044), (-0.080, 0.044), (-0.082, 0.032), (-0.092, 0.034)], 0.0135, 0.0170, STEEL, "Steel", bevel=0.0006)
G.cyl("charging_stem", (0.112, 0.0135, 0.058), (0.112, 0.030, 0.058), 0.0040, STEEL, "Steel", segs=14)
G.cyl("charging_knob", (0.112, 0.030, 0.058), (0.112, 0.036, 0.058), 0.0068, STEEL, "Steel", segs=20)
# trigger guard, trigger, mag release paddle
G.profile("guard", [(0.050, 0.015), (0.050, -0.022), (0.040, -0.030), (-0.020, -0.030), (-0.030, -0.018), (-0.030, 0.015),
                    (-0.024, 0.015), (-0.024, -0.016), (-0.016, -0.024), (0.038, -0.024), (0.044, -0.018), (0.044, 0.015)], -0.0055, 0.0055, STEEL, "Steel", bevel=0.0008)
G.profile("trigger", [(0.008, 0.015), (0.013, 0.015), (0.012, -0.004), (0.004, -0.016), (0.000, -0.014), (0.007, -0.002)], -0.0030, 0.0030, STEEL, "Steel", bevel=0.0005)
G.profile("mag_release", [(0.052, 0.012), (0.064, 0.012), (0.064, -0.006), (0.056, -0.010), (0.052, -0.006)], -0.0080, 0.0080, STEEL, "Steel", bevel=0.0010)

# ---------------- wood furniture ----------------
G.profile("pistol_grip", [(-0.028, 0.015), (0.002, 0.015), (-0.002, 0.000), (-0.012, -0.040), (-0.020, -0.080), (-0.024, -0.096), (-0.056, -0.094),
                          (-0.054, -0.080), (-0.046, -0.044), (-0.038, -0.012), (-0.034, 0.008)], -0.0150, 0.0150, WOOD, "Wood", bevel=0.0040, segs=3)
# AK stock: pronounced drop from the receiver to the butt, slim wrist, flaring heel
G.profile("stock", [(-0.100, 0.064), (-0.140, 0.058), (-0.250, 0.036), (-0.355, 0.016), (-0.368, 0.016), (-0.372, 0.006), (-0.372, -0.112), (-0.360, -0.122),
                    (-0.300, -0.090), (-0.220, -0.040), (-0.150, -0.008), (-0.112, 0.008), (-0.100, 0.016)], -0.0185, 0.0185, WOOD, "Wood", bevel=0.0060, segs=3)
G.profile("buttplate", [(-0.372, 0.018), (-0.378, 0.018), (-0.380, 0.010), (-0.380, -0.114), (-0.374, -0.124), (-0.370, -0.122)], -0.0200, 0.0200, STEEL, "Steel", bevel=0.0015)
G.profile("lower_handguard", [(0.205, 0.022), (0.372, 0.026), (0.375, 0.034), (0.372, 0.060), (0.205, 0.062), (0.200, 0.050), (0.200, 0.030)],
          -0.0200, 0.0200, WOOD, "Wood", bevel=0.0060, segs=3)
for i in range(3):  # finger grooves cut into the lower handguard sides
    x = 0.250 + i * 0.030
    g = G.box(f"hg_groove{i}", x, x + 0.010, -0.03, 0.03, 0.024, 0.030, WOOD, "Cut", 0)
    G.boolean_cut(G.bpy.data.objects["lower_handguard"], [g])
G.profile("hg_retainer", [(0.198, 0.016), (0.206, 0.016), (0.206, 0.066), (0.198, 0.066)], -0.0175, 0.0175, STEEL, "Steel", bevel=0.0010)
G.profile("hg_front_ferrule", [(0.372, 0.022), (0.384, 0.024), (0.384, 0.060), (0.372, 0.062)], -0.0165, 0.0165, STEEL, "Steel", bevel=0.0010)

# ---------------- gas system, barrel, sights, brake ----------------
G.cyl("gas_tube", (0.205, 0, 0.080), (0.400, 0, 0.080), 0.0095, STEEL, "Steel", segs=24)
G.cyl("upper_handguard", (0.212, 0, 0.081), (0.372, 0, 0.081), 0.0175, WOOD, "Wood", r1=0.0160, segs=32, bevel=0.0015)
G.cyl("barrel", (0.168, 0, BZ), (0.585, 0, BZ), 0.0085, STEEL, "Steel", segs=24)
G.profile("gas_block", [(0.392, BZ - 0.012), (0.425, BZ - 0.012), (0.425, 0.090), (0.402, 0.090), (0.392, 0.078)], -0.0110, 0.0110, STEEL, "Steel", bevel=0.0020)
G.profile("front_sight_base", [(0.528, BZ - 0.014), (0.560, BZ - 0.014), (0.560, BZ + 0.012), (0.552, BZ + 0.030), (0.536, BZ + 0.030), (0.528, BZ + 0.012)], -0.0105, 0.0105, STEEL, "Steel", bevel=0.0018)
hood = G.cyl("sight_hood", (0.536, 0, BZ + 0.036), (0.552, 0, BZ + 0.036), 0.0110, STEEL, "Steel", segs=28)
G.boolean_cut(hood, [G.cyl("hood_hole", (0.530, 0, BZ + 0.036), (0.560, 0, BZ + 0.036), 0.0088, STEEL, "Cut", segs=28, bevel=0)])
G.box("front_post", 0.5425, 0.5455, -0.0012, 0.0012, BZ + 0.024, BZ + 0.040, STEEL, "Steel", 0.0002)
G.cyl("cleaning_rod", (0.205, 0, BZ - 0.021), (0.560, 0, BZ - 0.021), 0.0030, STEEL, "Steel", segs=12)
G.cyl("rod_head", (0.552, 0, BZ - 0.021), (0.564, 0, BZ - 0.021), 0.0042, STEEL, "Steel", segs=12)
brake = G.cyl("slant_brake", (0.585, 0, BZ), (0.628, 0, BZ), 0.0105, STEEL, "Steel", segs=28)
cut = G.box("brake_slant", 0.600, 0.660, -0.03, 0.03, BZ - 0.022, BZ - 0.006, STEEL, "Cut", 0)
cut.rotation_euler = (0, math.radians(-18), 0)
G.boolean_cut(brake, [cut])
G.cyl("bore", (0.620, 0, BZ), (0.630, 0, BZ), 0.0048, G.mat("Bore", (0.005, 0.005, 0.005), 0, 0.9), "Steel", segs=20, bevel=0)
# sling loops
G.cyl("sling_front", (0.400, -0.010, BZ - 0.020), (0.400, 0.010, BZ - 0.020), 0.0040, STEEL, "Steel", segs=12)
G.cyl("sling_rear", (-0.300, -0.020, -0.092), (-0.300, 0.020, -0.092), 0.0040, STEEL, "Steel", segs=12)

# ---------------- 30-round bakelite banana magazine (separate for reload) ----------------
front, rear = [], []
N = 16
for i in range(N + 1):
    t = i / N
    z = 0.014 - 0.215 * t
    front.append((0.1230 + 0.080 * t ** 1.6, z))
    rear.append((0.0610 + 0.088 * t ** 1.6, z))
G.profile("mag_body", front + list(reversed(rear)), -0.0128, 0.0128, BAKE, "Mag", bevel=0.0020)
for side, (y0, y1) in (("l", (-0.0140, -0.0124)), ("r", (0.0124, 0.0140))):  # pressed reinforcing ribs
    G.profile(f"mag_rib_{side}", [(p[0] - 0.016, p[1]) for p in front[2:14]] + [(p[0] + 0.016, p[1]) for p in reversed(rear[2:14])], y0, y1, BAKE, "Mag", bevel=0.0006)
G.profile("mag_lip", [(0.061, 0.014), (0.123, 0.014), (0.123, 0.020), (0.061, 0.020)], -0.0110, 0.0110, STEEL, "Mag", bevel=0.0008)
G.profile("mag_floor", [(0.146, -0.198), (0.208, -0.196), (0.212, -0.208), (0.144, -0.211)], -0.0145, 0.0145, STEEL, "Mag", bevel=0.0015)

objs = G.merge_groups("AKM")
print("TRIS", {o.name: G.tri_count([o]) for o in objs}, "TOTAL", G.tri_count(objs))
G.render_previews("AKM", length=1.0)
print("FBX", G.export_fbx("AKM", objs))
