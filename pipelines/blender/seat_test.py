# quick look at one sculpted seat (BAKE=1 also bakes and renders the baked maps, the way Roblox will show them)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import gunlib as G
import carkit as K
import trim as T

G.reset(); G._mats.clear()
G.mat("Chrome", (0.85, 0.85, 0.87), metal=1.0, rough=0.08)
G.mat("Trim", (0.012, 0.012, 0.013), metal=0.1, rough=0.4)
G.mat("Metal", (0.55, 0.56, 0.58), metal=1.0, rough=0.25)
G.mat("Under", (0.02, 0.02, 0.02), rough=0.9)
T.leather("SeatLeather", (0.045, 0.040, 0.037), seams=None)
T.leather("SeatInsert", (0.030, 0.030, 0.032), stitch_rgb=(0.62, 0.10, 0.08), grain=900, rough=0.75, perforate=True, seams=None)
parts = T.sport_seat("seat", 0.0, 0.10, -0.42, 0.20, 0.39, 0.98, lean=0.20, w=0.52)
T.close_pillow_ends(parts[-1])
G.box("floor", -1.0, 0.6, -0.6, 0.6, 0.14, 0.20, G._mats["Under"], "Under", bevel=0)
if os.environ.get("BAKE"):
    jo, paths = T.bake_atlas("GT_SeatL", parts, os.path.join(os.path.dirname(__file__), "..", "out", "tex"), size=1024, samples=32, stitches=T.SEAT_STITCHES)
    pm = T.preview_material("baked", paths)
    jo.data.materials.clear(); jo.data.materials.append(pm)
    for poly in jo.data.polygons:
        poly.material_index = 0
    print("BAKED", paths, len(jo.data.polygons))
K.render_studio("SeatTest", {
    "q34": ((1.25, -0.95, 1.05), (-0.18, 0.0, 0.62), 50),
    "close": ((0.55, -0.42, 0.90), (-0.25, 0.05, 0.62), 45),
})
