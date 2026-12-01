# GT cabin built from sculpted panels + baked maps (BAKE=1 bakes the atlases and renders them as the game sees them)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import gunlib as G
import carkit as K
import trim as T
import cabin as C

G.reset(); G._mats.clear()
for n, rgb, mt, r in (("Chrome", (0.85, 0.85, 0.87), 1.0, 0.08), ("Trim", (0.012, 0.012, 0.013), 0.1, 0.4), ("Metal", (0.55, 0.56, 0.58), 1.0, 0.25),
                      ("Under", (0.02, 0.02, 0.02), 0.0, 0.9), ("Leather", (0.04, 0.035, 0.032), 0.0, 0.5), ("Interior", (0.03, 0.03, 0.03), 0.0, 0.8),
                      ("Carbon", (0.03, 0.03, 0.032), 0.1, 0.6), ("Rubber", (0.015, 0.015, 0.016), 0.0, 0.8), ("Lens", (0.75, 0.78, 0.82), 0.0, 0.02),
                      ("Tail", (0.32, 0.01, 0.012), 0.0, 0.15), ("Amber", (0.9, 0.42, 0.02), 0.0, 0.2)):
    G.mat(n, rgb, metal=mt, rough=r)
C.materials()
T.leather("SeatLeather", (0.045, 0.040, 0.037), seams=None)
T.leather("SeatInsert", (0.030, 0.030, 0.032), grain=900, rough=0.75, perforate=True, seams=None)
T.soft_plastic("DashPlastic", (0.028, 0.028, 0.03), rough=0.65)
T.leather("DashLeather", (0.04, 0.036, 0.034), seams=None, rough=0.5)
T.soft_plastic("DoorPlastic", (0.03, 0.03, 0.032), rough=0.6)
T.leather("DoorLeather", (0.045, 0.040, 0.037), seams=None)
T.soft_plastic("Headliner", (0.10, 0.10, 0.105), rough=0.95, grain=1400)

DY = 0.37
SW = (0.33, DY, 0.74, math.radians(24))     # column rakes DOWN into the dash: the wheel faces the driver
PROFILE = [(0.80, 0.835), (0.70, 0.85), (0.60, 0.852), (0.53, 0.835), (0.495, 0.79), (0.49, 0.71), (0.50, 0.63), (0.54, 0.555), (0.64, 0.51), (0.78, 0.50)]
dash = T.dash("dash", PROFILE, -0.80, 0.80, DY)
doors = [T.door(f"door{s}", s, s * 0.795, -0.58, 0.78, 0.22, 0.80) for s in (1, -1)]
cons = T.console("console", 0.46, -0.70, 0.13, 0.46)
head = T.headliner("headliner", -0.75, 0.05, 0.56, 1.215)
seats = []
for s in (1, -1):
    parts = T.sport_seat(f"seat{s}", s * DY, 0.10, -0.42, 0.20, 0.39, 0.98, lean=0.20, w=0.52)
    T.close_pillow_ends(parts[-1])
    seats.append(parts)
G.box("floor", -1.30, 0.90, -0.80, 0.80, 0.14, 0.20, G._mats["Carbon"], "Carbon", bevel=0)
C.steering_wheel(SW, "90s", accent="Tail")
C.column("column", SW)
C.gear_lever("shift", 0.08, 0.0, 0.47, "90s")
SCREEN = C.head_unit("radio", 0.425, 0.03, 0.655, 0.18, 0.10, "90s")
C.climate("climate", 0.43, 0.03, 0.565, 0.20, 0.06)
for vy in (0.70, -0.70):
    C.vent_round(f"vent{vy}", (0.488, vy, 0.73), 0.042)

if os.environ.get("BAKE"):
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out", "tex")
    results = []
    for i, parts in enumerate(seats):
        results.append(T.bake_atlas(f"GT_Seat{'LR'[i]}", parts, out, size=1024, samples=24, stitches=T.SEAT_STITCHES))
    results.append(T.bake_atlas("GT_Dash", [dash, cons], out, size=1024, samples=24, stitches=T.CABIN_STITCHES))
    results.append(T.bake_atlas("GT_Doors", doors, out, size=1024, samples=24, stitches=T.CABIN_STITCHES))
    results.append(T.bake_atlas("GT_Roof", [head], out, size=512, samples=24, low=False))
    for jo, paths in results:
        pm = T.preview_material(jo.name + "_pv", paths)
        jo.data.materials.clear(); jo.data.materials.append(pm)
        for poly in jo.data.polygons:
            poly.material_index = 0
        print("BAKED", jo.name, len(jo.data.polygons))
# previews: lift the roof off so the studio lights reach in, and add a soft fill at eye height
for o in bpy.context.scene.objects:
    if o.name.startswith("GT_Roof") or o.name.startswith("headliner"):
        o.hide_render = True
fill = bpy.data.lights.new("fill", "AREA"); fill.energy = 120; fill.size = 2.5
fo = bpy.data.objects.new("fill", fill); bpy.context.scene.collection.objects.link(fo)
fo.location = (-1.6, 0.0, 1.6); fo.rotation_euler = (0, math.radians(-60), 0)
K.render_studio("GTCabin", {
    "driver": ((-0.20, DY, 1.08), (1.2, 0.30, 0.80), 22),
    "passenger": ((-0.35, -0.55, 1.05), (0.55, 0.25, 0.62), 24),
    "doorside": ((-0.10, -0.25, 0.95), (0.20, 0.79, 0.55), 24),
}, engine=os.environ.get("ENGINE", "EEVEE"))
