# Healing items: Bandage (Israeli-style rolled pressure bandage) and Medkit (soft trauma pouch / IFAK).
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gunlib as G

# ---------------- Bandage ----------------
G.reset()
GAUZE = G.mat("Gauze", (0.78, 0.74, 0.64), metal=0.0, rough=0.95)
ELASTIC = G.mat("Elastic", (0.30, 0.31, 0.28), metal=0.0, rough=0.85)
PLASTIC = G.mat("Plastic", (0.06, 0.06, 0.065), metal=0.0, rough=0.5)
# the roll: gauze core with the elastic wrap visible as layered bands
G.cyl("roll", (0, -0.050, 0), (0, 0.050, 0), 0.034, GAUZE, "Gauze", segs=40, bevel=0.003)
for i, y in enumerate((-0.044, -0.020, 0.004, 0.028)):
    G.cyl(f"wrap{i}", (0, y, 0), (0, y + 0.016, 0), 0.0352, ELASTIC, "Elastic", segs=40, bevel=0.001)
# loose tail of the bandage hanging off the roll
G.profile("tail", [(0.030, 0.012), (0.050, -0.010), (0.062, -0.060), (0.050, -0.064), (0.040, -0.016), (0.024, 0.002)], -0.040, 0.040, ELASTIC, "Elastic", bevel=0.0010)
# pressure applicator bar + closure clip
G.profile("pressure_bar", [(-0.010, 0.030), (0.016, 0.030), (0.020, 0.040), (0.012, 0.046), (-0.006, 0.046), (-0.014, 0.040)], -0.042, 0.042, PLASTIC, "Plastic", bevel=0.0020)
G.box("clip", 0.046, 0.058, -0.030, 0.030, -0.064, -0.058, PLASTIC, "Plastic", 0.0010)
objs = G.merge_groups("Bandage")
print("TRIS", {o.name: G.tri_count([o]) for o in objs})
G.render_previews("Bandage")
print("FBX", G.export_fbx("Bandage", objs))

# ---------------- Medkit ----------------
G.reset()
G._mats.clear()
CORDURA = G.mat("Cordura", (0.26, 0.21, 0.14), metal=0.0, rough=0.92)   # coyote brown
WEB = G.mat("Webbing", (0.16, 0.13, 0.09), metal=0.0, rough=0.90)
ZIP = G.mat("Zip", (0.04, 0.04, 0.04), metal=0.4, rough=0.5)
RED = G.mat("Patch", (0.42, 0.03, 0.03), metal=0.0, rough=0.8)
WHITE = G.mat("Cross", (0.85, 0.85, 0.82), metal=0.0, rough=0.8)
# soft pouch body: rounded box, slightly domed lid
G.profile("pouch", [(-0.100, 0.000), (0.100, 0.000), (0.104, 0.110), (0.094, 0.126), (-0.094, 0.126), (-0.104, 0.110)], -0.042, 0.042, CORDURA, "Cordura", bevel=0.016, segs=4)
# zipper running around the lid seam + pull tabs
G.box("zip_front", -0.090, 0.090, -0.0435, -0.0418, 0.108, 0.114, ZIP, "Zip", 0.0004)
G.box("zip_back", -0.090, 0.090, 0.0418, 0.0435, 0.108, 0.114, ZIP, "Zip", 0.0004)
for x in (-0.020, 0.030):
    G.box(f"pull{x}", x, x + 0.010, -0.0470, -0.0435, 0.096, 0.112, ZIP, "Zip", 0.0006)
    G.box(f"pull_cord{x}", x + 0.002, x + 0.008, -0.0480, -0.0465, 0.074, 0.096, WEB, "Webbing", 0.0005)
# carry handle on top, MOLLE webbing rows on the back
G.cyl("handle", (-0.045, 0, 0.140), (0.045, 0, 0.140), 0.0055, WEB, "Webbing", segs=12)
for x in (-0.045, 0.045):
    G.box(f"handle_tab{x}", x - 0.008, x + 0.008, -0.006, 0.006, 0.124, 0.142, WEB, "Webbing", 0.001)
for i in range(3):
    G.box(f"molle{i}", -0.090, 0.090, 0.0420, 0.0450, 0.020 + i * 0.030, 0.042 + i * 0.030, WEB, "Webbing", 0.0008)
# velcro patch with a white cross on the front
G.box("patch", -0.032, 0.032, -0.0445, -0.0420, 0.034, 0.090, RED, "Patch", 0.0015)
G.box("cross_v", -0.0075, 0.0075, -0.0455, -0.0440, 0.042, 0.082, WHITE, "Cross", 0.0004)
G.box("cross_h", -0.020, 0.020, -0.0455, -0.0440, 0.0545, 0.0695, WHITE, "Cross", 0.0004)
objs = G.merge_groups("Medkit")
print("TRIS", {o.name: G.tri_count([o]) for o in objs})
G.render_previews("Medkit")
print("FBX", G.export_fbx("Medkit", objs))
