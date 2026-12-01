# Glock 17 (9mm): serrated slide, polymer frame with 22-degree grip angle, square trigger guard, accessory rail.
# Real dimensions in metres; +X = muzzle. Bore axis at z = 0.0.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gunlib as G

G.reset()
SLIDE = G.mat("Slide", (0.028, 0.029, 0.031), metal=0.65, rough=0.38)   # nitrided steel
POLY = G.mat("Polymer", (0.022, 0.022, 0.023), metal=0.0, rough=0.72)
STEEL = G.mat("Steel", (0.10, 0.10, 0.10), metal=0.85, rough=0.35)

# ---------------- slide ----------------
slide = G.profile("slide", [(-0.094, -0.010), (0.104, -0.010), (0.104, 0.014), (0.098, 0.020), (-0.090, 0.020), (-0.094, 0.016)], -0.01275, 0.01275, SLIDE, "Slide", bevel=0.0025, segs=2)
cuts = []
for i in range(7):  # rear cocking serrations, both sides
    x = -0.088 + i * 0.0048
    cuts.append(G.box(f"serr{i}", x, x + 0.0020, -0.020, 0.020, -0.006, 0.0165, SLIDE, "Cut", 0))
# ejection port opening on the right/top
cuts.append(G.box("port", -0.012, 0.030, 0.000, 0.020, 0.012, 0.030, SLIDE, "Cut", 0))
G.boolean_cut(slide, cuts)
G.box("barrel_hood", -0.012, 0.030, -0.0090, 0.0090, 0.004, 0.0185, STEEL, "Steel", 0.0008)
G.cyl("muzzle", (0.100, 0, 0.003), (0.1045, 0, 0.003), 0.0062, STEEL, "Steel", segs=20, bevel=0.0002)
G.cyl("bore", (0.1030, 0, 0.003), (0.1050, 0, 0.003), 0.0047, G.mat("Bore", (0.005, 0.005, 0.005), 0, 0.9), "Steel", segs=20, bevel=0)
G.box("rear_sight", -0.090, -0.078, -0.0085, 0.0085, 0.020, 0.0262, SLIDE, "Slide", 0.0008)
G.box("rear_notch", -0.0915, -0.0765, -0.0016, 0.0016, 0.0238, 0.0270, G.mat("Bore", (0.005, 0.005, 0.005), 0, 0.9), "Slide", 0)
G.box("front_sight", 0.086, 0.094, -0.0018, 0.0018, 0.020, 0.0262, SLIDE, "Slide", 0.0005)
G.box("front_dot", 0.0935, 0.0942, -0.0010, 0.0010, 0.0230, 0.0250, G.mat("Dot", (0.9, 0.9, 0.85), 0, 0.4), "Slide", 0)
G.box("extractor", -0.002, 0.012, 0.0125, 0.0133, 0.004, 0.009, STEEL, "Steel", 0.0003)

# ---------------- frame ----------------
G.profile("frame", [(-0.092, -0.010), (0.100, -0.010), (0.100, -0.026), (0.040, -0.028), (0.040, -0.034), (0.046, -0.054), (0.040, -0.060),
                    (-0.004, -0.060), (-0.012, -0.050), (-0.018, -0.068), (-0.032, -0.118), (-0.040, -0.128), (-0.078, -0.126), (-0.080, -0.116),
                    (-0.072, -0.074), (-0.068, -0.034), (-0.092, -0.022), (-0.096, -0.016)], -0.0140, 0.0140, POLY, "Frame", bevel=0.0030, segs=2)
G.boolean_cut(G.bpy.data.objects["frame"], [G.profile("guard_hole", [(0.000, -0.018), (0.036, -0.018), (0.040, -0.034), (0.034, -0.052), (0.000, -0.052), (-0.008, -0.040)], -0.03, 0.03, POLY, "Cut", bevel=0)])
for i in range(3):  # finger grooves on the front strap
    z = -0.074 - i * 0.016
    G.cyl(f"groove{i}", (-0.012 - i * 0.004, -0.02, z), (-0.012 - i * 0.004, 0.02, z), 0.0050, POLY, "Cut", segs=16, bevel=0)
G.boolean_cut(G.bpy.data.objects["frame"], [o for o in G.bpy.context.scene.objects if o.name.startswith("groove")])
for side in (-1, 1):  # grip texture panels
    y0, y1 = (0.0140, 0.0148) if side > 0 else (-0.0148, -0.0140)
    G.profile(f"stipple{side}", [(-0.030, -0.064), (-0.022, -0.066), (-0.036, -0.118), (-0.070, -0.116), (-0.064, -0.070)], y0, y1, POLY, "Frame", bevel=0.0003, segs=1)
for i in range(3):  # accessory rail slot
    G.box(f"rail{i}", 0.058 + i * 0.012, 0.064 + i * 0.012, -0.0110, 0.0110, -0.030, -0.026, POLY, "Frame", 0.0004)
G.profile("trigger", [(0.016, -0.018), (0.022, -0.018), (0.020, -0.034), (0.012, -0.046), (0.008, -0.044), (0.014, -0.032)], -0.0035, 0.0035, POLY, "Frame", bevel=0.0005)
G.box("trigger_safety", 0.013, 0.017, -0.0008, 0.0008, -0.040, -0.030, STEEL, "Steel", 0.0002)
G.box("slide_stop", -0.030, -0.006, -0.0150, -0.0138, -0.012, -0.006, STEEL, "Steel", 0.0004)
G.box("takedown", 0.004, 0.012, -0.0150, 0.0150, -0.016, -0.012, STEEL, "Steel", 0.0004)
G.cyl("mag_release", (0.000, -0.0150, -0.026), (0.000, 0.0150, -0.026), 0.0032, POLY, "Frame", segs=12)

# ---------------- magazine (base plate visible, body inside the grip) ----------------
G.profile("mag_base", [(-0.038, -0.124), (-0.002, -0.124), (-0.006, -0.134), (-0.044, -0.134), (-0.046, -0.128)], -0.0135, 0.0135, POLY, "Mag", bevel=0.0018)
G.profile("mag_body", [(-0.030, -0.040), (-0.014, -0.040), (-0.024, -0.124), (-0.040, -0.124)], -0.0110, 0.0110, POLY, "Mag", bevel=0.0010)

objs = G.merge_groups("Glock17")
print("TRIS", {o.name: G.tri_count([o]) for o in objs}, "TOTAL", G.tri_count(objs))
G.render_previews("Glock17", length=0.38)
print("FBX", G.export_fbx("Glock17", objs))
