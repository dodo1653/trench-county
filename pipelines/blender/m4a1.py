# M4A1 carbine (14.5" barrel, flat-top upper, RIS quad rail, A2 front sight base, red-dot, collapsible stock).
# Real dimensions in metres; +X = muzzle. Bore axis at z = 0.052.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gunlib as G

G.reset()
BLACK = G.mat("Receiver", (0.030, 0.031, 0.033), metal=0.55, rough=0.42)   # hard-anodised aluminium
POLY = G.mat("Polymer", (0.022, 0.022, 0.023), metal=0.0, rough=0.72)      # furniture
STEEL = G.mat("Steel", (0.050, 0.050, 0.052), metal=0.85, rough=0.38)      # parkerised steel
MAG = G.mat("Magazine", (0.045, 0.046, 0.048), metal=0.4, rough=0.55)      # aluminium STANAG
OPTIC = G.mat("Optic", (0.028, 0.029, 0.031), metal=0.5, rough=0.5)
GLASS = G.mat("Glass", (0.25, 0.32, 0.22), metal=0.0, rough=0.05, alpha=0.35)
BZ = 0.052  # bore height

# ---------------- lower receiver ----------------
# lower is a hair narrower than the upper so the forging seam reads like the real thing
G.profile("lower", [(-0.075, 0.030), (0.142, 0.030), (0.142, 0.004), (0.128, -0.003), (0.062, -0.003), (0.056, 0.001),
                    (-0.006, 0.001), (-0.026, -0.004), (-0.060, -0.004), (-0.075, 0.008)], -0.0124, 0.0124, BLACK, "Body", bevel=0.0018)
# rear buffer-tower boss (where the receiver extension threads in) and the front pivot lug
G.profile("lower_tower", [(-0.075, 0.006), (-0.075, 0.064), (-0.079, 0.067), (-0.085, 0.061), (-0.085, 0.030), (-0.081, 0.014)], -0.0135, 0.0135, BLACK, "Body", bevel=0.0022)
G.profile("pivot_lug", [(0.140, 0.008), (0.150, 0.014), (0.153, 0.024), (0.148, 0.030), (0.140, 0.030)], -0.0080, 0.0080, BLACK, "Body", bevel=0.0012)
# flared magwell
G.profile("magwell", [(0.060, 0.004), (0.141, 0.004), (0.141, -0.036), (0.134, -0.047), (0.066, -0.047), (0.059, -0.034)], -0.0165, 0.0165, BLACK, "Body", bevel=0.0018)
# trigger guard (folded loop) and trigger
G.profile("guard", [(0.060, -0.003), (0.060, -0.040), (0.050, -0.046), (0.000, -0.047), (-0.014, -0.034), (-0.010, -0.003),
                    (-0.004, -0.003), (-0.006, -0.028), (0.004, -0.038), (0.050, -0.037), (0.053, -0.003)], -0.006, 0.006, BLACK, "Body", bevel=0.0010)
G.profile("trigger", [(0.030, -0.002), (0.035, -0.002), (0.033, -0.018), (0.026, -0.030), (0.021, -0.028), (0.028, -0.016)], -0.0032, 0.0032, STEEL, "Steel", bevel=0.0006)
# pistol grip with finger groove and palm swell
G.profile("grip", [(-0.012, 0.001), (0.019, 0.001), (0.016, -0.014), (0.008, -0.030), (0.011, -0.041), (0.003, -0.056), (-0.003, -0.074),
                   (-0.009, -0.096), (-0.012, -0.108), (-0.046, -0.104), (-0.046, -0.094), (-0.040, -0.070), (-0.034, -0.044), (-0.026, -0.018), (-0.020, -0.004)],
          -0.0152, 0.0152, POLY, "Furniture", bevel=0.0035, segs=3)
# stippled grip panels (raised texture pads on both sides)
for side in (-1, 1):
    y0, y1 = (side * 0.0152, side * 0.0160) if side > 0 else (-0.0160, -0.0152)
    G.profile(f"grip_panel{side}", [(-0.006, -0.020), (0.004, -0.030), (-0.004, -0.088), (-0.036, -0.086), (-0.030, -0.040), (-0.022, -0.020)], y0, y1, POLY, "Furniture", bevel=0.0003, segs=1)
# controls: takedown pins, selector, mag release, bolt catch
for x, z in ((-0.062, 0.020), (0.131, 0.020)):
    G.cyl("pin", (x, -0.0145, z), (x, 0.0145, z), 0.0034, STEEL, "Steel", segs=16)
G.profile("selector", [(-0.050, 0.010), (-0.028, 0.016), (-0.026, 0.012), (-0.048, 0.005)], -0.0172, -0.0130, STEEL, "Steel", bevel=0.0004)
G.cyl("selector_hub", (-0.046, -0.0150, 0.010), (-0.046, -0.0130, 0.010), 0.0055, STEEL, "Steel", segs=16)
G.cyl("mag_release", (0.072, 0.0130, 0.012), (0.072, 0.0175, 0.012), 0.0050, STEEL, "Steel", segs=16)
G.profile("bolt_catch", [(0.040, 0.016), (0.056, 0.016), (0.056, 0.026), (0.040, 0.026)], -0.0170, -0.0130, BLACK, "Body", bevel=0.0005)

# ---------------- upper receiver ----------------
G.profile("upper", [(-0.072, 0.030), (0.152, 0.030), (0.152, 0.075), (-0.066, 0.075), (-0.072, 0.067)], -0.0138, 0.0138, BLACK, "Body")
G.box("rail_base", -0.066, 0.152, -0.0108, 0.0108, 0.075, 0.0815, BLACK, "Body", 0.0006)
G.rails("upper_rail", -0.062, 0.150, 0.0815, 0.0212, BLACK, "Body")
# ejection port + dust cover with hinge rod, brass deflector, forward assist
G.box("dust_cover", 0.004, 0.072, 0.0138, 0.0158, 0.040, 0.062, BLACK, "Body", 0.0005)
G.cyl("dust_rod", (0.002, 0.0158, 0.040), (0.074, 0.0158, 0.040), 0.0016, STEEL, "Steel", segs=10)
G.profile("deflector", [(-0.010, 0.040), (0.004, 0.040), (0.004, 0.068), (-0.006, 0.068)], 0.0138, 0.0215, BLACK, "Body", bevel=0.0018)
G.cyl("forward_assist", (-0.030, 0.012, 0.052), (-0.050, 0.034, 0.056), 0.0085, BLACK, "Body", segs=20)
G.cyl("fa_button", (-0.050, 0.034, 0.056), (-0.054, 0.039, 0.057), 0.0068, STEEL, "Steel", segs=20)
# charging handle (T latch at the rear)
G.profile("charging", [(-0.084, 0.068), (-0.066, 0.068), (-0.066, 0.075), (-0.084, 0.075)], -0.006, 0.006, BLACK, "Body", bevel=0.0006)
G.box("charging_wings", -0.088, -0.080, -0.020, 0.020, 0.067, 0.076, BLACK, "Body", 0.0012)

# ---------------- buffer tube + collapsible stock ----------------
G.cyl("castle_nut", (-0.084, 0, BZ - 0.004), (-0.074, 0, BZ - 0.004), 0.0175, STEEL, "Steel", segs=12)
G.cyl("buffer_tube", (-0.074, 0, BZ - 0.004), (-0.262, 0, BZ - 0.004), 0.0146, BLACK, "Body")
# skeletonised telescoping stock: tube housing on top, sloped lower strut, open lightening window
G.profile("stock", [(-0.178, 0.068), (-0.300, 0.073), (-0.322, 0.076), (-0.331, 0.066), (-0.334, -0.050), (-0.327, -0.063), (-0.305, -0.058),
                    (-0.275, -0.032), (-0.240, 0.004), (-0.205, 0.026), (-0.185, 0.030), (-0.176, 0.044)], -0.0185, 0.0185, POLY, "Furniture", bevel=0.004, segs=3)
_win = G.profile("stock_window", [(-0.236, 0.026), (-0.300, 0.030), (-0.312, 0.022), (-0.312, -0.030), (-0.300, -0.036)], -0.03, 0.03, POLY, "Cut", bevel=0)
G.boolean_cut(G.bpy.data.objects["stock"], [_win])
G.profile("buttpad", [(-0.331, 0.068), (-0.339, 0.068), (-0.343, 0.060), (-0.343, -0.054), (-0.338, -0.066), (-0.330, -0.064)], -0.0215, 0.0215, POLY, "Furniture", bevel=0.003)
G.profile("stock_latch", [(-0.214, 0.020), (-0.180, 0.026), (-0.180, 0.020), (-0.212, 0.012)], -0.006, 0.006, STEEL, "Steel", bevel=0.0008)
G.cyl("sling_loop", (-0.300, -0.012, -0.040), (-0.300, 0.012, -0.040), 0.0045, STEEL, "Steel", segs=12)

# ---------------- RIS quad-rail handguard ----------------
HX0, HX1 = 0.152, 0.372
G.profile("handguard", [(HX0, BZ - 0.026), (HX1, BZ - 0.026), (HX1, BZ + 0.026), (HX0, BZ + 0.026)], -0.0225, 0.0225, BLACK, "Body", bevel=0.006, segs=3)
G.box("hg_top_base", HX0, HX1, -0.0108, 0.0108, BZ + 0.024, BZ + 0.0295, BLACK, "Body", 0.0005)
G.rails("hg_top", HX0 + 0.004, HX1 - 0.006, BZ + 0.0295, 0.0212, BLACK, "Body")
G.box("hg_bot_base", HX0, HX1, -0.0108, 0.0108, BZ - 0.0295, BZ - 0.024, BLACK, "Body", 0.0005)
G.rails("hg_bot", HX0 + 0.004, HX1 - 0.006, BZ - 0.0295, 0.0212, BLACK, "Body", axis="bottom")
for side, y in (("l", -0.0225), ("r", 0.0225)):
    y0, y1 = (y - 0.0055, y) if y < 0 else (y, y + 0.0055)
    G.box("hg_side_base_" + side, HX0, HX1, y0, y1, BZ - 0.0106, BZ + 0.0106, BLACK, "Body", 0.0005)
    G.rails("hg_side_" + side, HX0 + 0.004, HX1 - 0.006, (y - 0.0055 if y < 0 else y + 0.0055), 0.0212, BLACK, "Body", axis="left" if y < 0 else "right", center=(0, BZ))
G.cyl("delta_ring", (HX0 - 0.006, 0, BZ), (HX0 + 0.004, 0, BZ), 0.031, BLACK, "Body", segs=32)
# vertical foregrip (left hand anchor)
G.cyl("foregrip", (0.300, 0, BZ - 0.034), (0.300, 0, BZ - 0.126), 0.0165, POLY, "Furniture", r1=0.0150, segs=24, bevel=0.003)
G.box("foregrip_clamp", 0.282, 0.318, -0.013, 0.013, BZ - 0.040, BZ - 0.030, BLACK, "Body", 0.0015)
G.cyl("foregrip_cap", (0.300, 0, BZ - 0.126), (0.300, 0, BZ - 0.131), 0.0158, POLY, "Furniture", r1=0.012, segs=24)

# ---------------- barrel, front sight base, birdcage ----------------
G.cyl("barrel", (HX1, 0, BZ), (0.535, 0, BZ), 0.0095, STEEL, "Steel", segs=24)
G.cyl("gas_block", (0.388, 0, BZ), (0.414, 0, BZ), 0.0128, STEEL, "Steel", segs=24)
G.profile("fsb", [(0.386, BZ + 0.004), (0.416, BZ + 0.004), (0.411, BZ + 0.030), (0.405, BZ + 0.058), (0.397, BZ + 0.058), (0.391, BZ + 0.030)], -0.0090, 0.0090, STEEL, "Steel", bevel=0.0015)
for y in (-0.0062, 0.0062):
    G.box("fsb_ear", 0.398, 0.404, y - 0.0018, y + 0.0018, BZ + 0.058, BZ + 0.071, STEEL, "Steel", 0.0004)
G.box("fsb_post", 0.3995, 0.4025, -0.0012, 0.0012, BZ + 0.058, BZ + 0.067, STEEL, "Steel", 0.0002)
G.profile("bayonet_lug", [(0.392, BZ - 0.010), (0.410, BZ - 0.010), (0.410, BZ - 0.022), (0.396, BZ - 0.022)], -0.004, 0.004, STEEL, "Steel", bevel=0.0006)
hider = G.cyl("birdcage", (0.535, 0, BZ), (0.580, 0, BZ), 0.0112, STEEL, "Steel", segs=32)
cuts = []
for i, ang in enumerate((90, 30, 150)):  # A2 birdcage: closed bottom, slots up and to the sides
    a = math.radians(ang)
    cy, cz = math.cos(a) * 0.011, math.sin(a) * 0.011
    cuts.append(G.box(f"slot{i}", 0.543, 0.574, cy - 0.0022, cy + 0.0022, BZ + cz - 0.006, BZ + cz + 0.006, STEEL, "Cut", 0))
G.boolean_cut(hider, cuts)
G.cyl("bore", (0.570, 0, BZ), (0.582, 0, BZ), 0.0052, G.mat("Bore", (0.005, 0.005, 0.005), 0, 0.9), "Steel", segs=20, bevel=0)

# ---------------- compact micro red-dot on a 1.93" riser (ADS point = rear lens centre) ----------------
OZ = 0.1300
G.profile("optic_riser", [(0.002, 0.0860), (0.062, 0.0860), (0.060, 0.1000), (0.052, 0.1040), (0.012, 0.1040), (0.004, 0.1000)], -0.0115, 0.0115, OPTIC, "Optic", bevel=0.0015)
G.box("riser_knob", 0.024, 0.040, 0.0115, 0.0200, 0.0880, 0.0960, OPTIC, "Optic", 0.0015)
G.profile("optic_base", [(0.008, 0.1040), (0.056, 0.1040), (0.054, 0.1150), (0.010, 0.1150)], -0.0130, 0.0130, OPTIC, "Optic", bevel=0.0018)
G.cyl("optic_body", (0.010, 0, OZ), (0.056, 0, OZ), 0.0158, OPTIC, "Optic", segs=40, bevel=0.0014)
G.cyl("optic_hood_r", (0.004, 0, OZ), (0.010, 0, OZ), 0.0150, OPTIC, "Optic", segs=40)
G.cyl("optic_hood_f", (0.056, 0, OZ), (0.064, 0, OZ), 0.0164, OPTIC, "Optic", segs=40)
G.cyl("turret_top", (0.033, 0, OZ + 0.014), (0.033, 0, OZ + 0.023), 0.0078, OPTIC, "Optic", segs=24)
G.cyl("turret_side", (0.033, 0.014, OZ), (0.033, 0.023, OZ), 0.0078, OPTIC, "Optic", segs=24)
G.cyl("lens_rear", (0.0055, 0, OZ), (0.0070, 0, OZ), 0.0128, GLASS, "Glass", segs=40, bevel=0)
G.cyl("lens_front", (0.060, 0, OZ), (0.0615, 0, OZ), 0.0142, GLASS, "Glass", segs=40, bevel=0)
# folded rear back-up iron sight
G.profile("buis", [(-0.060, 0.0865), (-0.030, 0.0865), (-0.032, 0.0925), (-0.058, 0.0925)], -0.0105, 0.0105, BLACK, "Body", bevel=0.0012)

# ---------------- 30-round STANAG magazine (separate part for reload animation) ----------------
front, rear = [], []
N = 14
for i in range(N + 1):
    t = i / N
    z = -0.002 - 0.188 * t
    front.append((0.1335 + 0.034 * t * t, z))
    rear.append((0.0665 + 0.040 * t * t, z))
G.profile("mag_body", front + list(reversed(rear)), -0.0112, 0.0112, MAG, "Mag", bevel=0.0012)
G.profile("mag_rib_l", [(p[0] - 0.012, p[1]) for p in front[2:12]] + [(p[0] + 0.012, p[1]) for p in reversed(rear[2:12])], -0.0124, -0.0108, MAG, "Mag", bevel=0.0006)
G.profile("mag_rib_r", [(p[0] - 0.012, p[1]) for p in front[2:12]] + [(p[0] + 0.012, p[1]) for p in reversed(rear[2:12])], 0.0108, 0.0124, MAG, "Mag", bevel=0.0006)
G.profile("mag_base", [(0.1015, -0.186), (0.1735, -0.184), (0.1755, -0.198), (0.1000, -0.200)], -0.0135, 0.0135, POLY, "Mag", bevel=0.002)

objs = G.merge_groups("M4A1")
print("TRIS", {o.name: G.tri_count([o]) for o in objs}, "TOTAL", G.tri_count(objs))
G.render_previews("M4A1", length=0.92)
print("FBX", G.export_fbx("M4A1", objs))
