# MERIDIAN (new town): a modern but grounded fuel station on the corner of Main Street's east end. Studs, bkit axes
# (X across the lot, Y into the lot with the street at y < 0, Z up). Lot 128 x 120 (x -92..36, y 0..120).
# Resized 2026-10-19 for our cars (1.65x real: ~22 x 10.4 studs with mirrors): 24-stud clear lanes either side of
# the islands (car + room to open the door and stand at the pump), dispensers 24 apart so two cars fill nose to tail,
# 18-stud canopy clearance, a 34-stud turning apron before the shop and 14 x 26 parking bays on the east strip.
# The shop and lounge are people-scale (avatar 5 studs = 1.75 m) and keep their size; they moved back / east.
#   - graphite flat canopy (timber-lined soffit, recessed lights) over two islands / three lanes, 4 double-sided
#     dispensers = 8 pumps (the pump contract parts are made in Roblox at the "pumps" markers)
#   - charcoal-brick shop with full glazing, deep timber-soffit overhang, counter, fridges, shelves, window bar
#   - west lounge deck under a slatted pergola (sofas, fire table), three flex parking bays on the east strip
# run: blender --background --factory-startup --python gas.py   (SKIP_RENDER=1 to skip previews)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix
import bkit as K

K.reset()
K.group("Concrete", "concrete", 12.0, (0.92, 0.92, 0.9))
K.group("Asphalt", "felt", 8.0, (1.6, 1.6, 1.6))
K.group("Line", None, 4.0, (0.62, 0.61, 0.57), rough=0.7)
K.group("Graphite", "paint", 2.0, (0.03, 0.032, 0.036))
K.group("Panel", "paint", 2.0, (0.5, 0.5, 0.49))
K.group("Steel", "brushed", 2.0, (0.42, 0.43, 0.45), metal=1.0)
K.group("Glass", None, 4.0, (0.05, 0.06, 0.065), rough=0.05, alpha=0.35)
K.group("Mullion", None, 4.0, (0.02, 0.02, 0.022), rough=0.4)
K.group("Brick", "brick", 4.0, (0.36, 0.33, 0.32))
K.group("Timber", "walnut", 6.0, (0.9, 0.85, 0.8))
K.group("Deck", "oak", 8.0, (0.75, 0.72, 0.7))
K.group("Led", None, 4.0, (1.0, 0.92, 0.8), emit=(1.0, 0.9, 0.75))
K.group("Screen", None, 4.0, (0.01, 0.012, 0.015), rough=0.2)
K.group("Rubber", None, 4.0, (0.015, 0.015, 0.015), rough=0.8)
K.group("Stone", "stone", 4.0, (0.45, 0.44, 0.42))
K.group("Floor", "marble", 4.0, (0.45, 0.45, 0.45))
K.group("Fridge", None, 4.0, (0.85, 0.88, 0.9), emit=(0.85, 0.9, 0.95))
K.group("GoodsA", "paint", 1.0, (0.35, 0.08, 0.06))
K.group("GoodsB", "paint", 1.0, (0.08, 0.14, 0.3))
K.group("GoodsC", "paint", 1.0, (0.62, 0.55, 0.38))
K.group("Cushion", "canvas", 1.0, (0.16, 0.15, 0.14))
K.group("Marble", "marble", 4.0, (0.9, 0.9, 0.88))
K.group("Ref", None, 4.0, (1, 0, 1))   # import reference: centre at (0, 0, -2.5)

X0, X1, Y0, Y1 = -92.0, 36.0, 0.0, 120.0


def shifted(dx, dy, build):
    """Build a section at its original coordinates, then move its meshes and markers by (dx, dy)."""
    before = {g: len(i["objs"]) for g, i in K.GROUPS.items()}
    nc = len(K.MARKERS["colliders"])
    lists = {k: len(v) for k, v in K.MARKERS["lists"].items()}
    pts = set(K.MARKERS["points"].keys())
    cut_before = set(o.name for o in bpy.data.objects if o.get("cutter"))
    build()
    from mathutils import Matrix as _M
    T = _M.Translation((dx, dy, 0))
    for g, i in K.GROUPS.items():
        for o in i["objs"][before.get(g, 0):]:
            o.data.transform(T)
    for o in bpy.data.objects:
        if o.get("cutter") and o.name not in cut_before:
            o.data.transform(T)
    for c in K.MARKERS["colliders"][nc:]:
        c["min"][0] += dx; c["min"][1] += dy; c["max"][0] += dx; c["max"][1] += dy
    for k, v in K.MARKERS["lists"].items():
        for e in v[lists.get(k, 0):]:
            e["pos"][0] += dx; e["pos"][1] += dy
    for k, e in K.MARKERS["points"].items():
        if k not in pts:
            e["pos"][0] += dx; e["pos"][1] += dy


def B(g, x0, x1, y0, y1, z0, z1, n="b", bev=0.0):
    return K.box(g, min(x0, x1), max(x0, x1), min(y0, y1), max(y0, y1), z0, z1, n, bevel=bev)


# ================================================================ ground: concrete forecourt, asphalt bays, markings
PX0, PX1 = -92.0, -60.0                                  # parking strip (east): bays 14 wide, 26 deep, nose to the east
B("Concrete", PX1, X1, Y0, Y1, -0.3, 0.12, "slab")
B("Asphalt", PX0, PX1, Y0, Y1, -0.3, 0.11, "bays")
BAYS = [6.0 + 14.0 * k for k in range(9)]                  # bay lines at y 6 .. 118 (8 bays)
for y in BAYS:
    B("Line", PX0 + 4.0, PX1 - 1.0, y - 0.15, y + 0.15, 0.11, 0.135, "bayLine")
for k in range(len(BAYS) - 1):
    yc = (BAYS[k] + BAYS[k + 1]) / 2
    B("Concrete", PX0 + 1.6, PX0 + 3.0, yc - 3.2, yc + 3.2, 0.11, 0.55, "wheelStop", bev=0.06)
    K.collider(PX0 + 1.6, PX0 + 3.0, yc - 3.2, yc + 3.2, 0, 0.55, "wheelStop")
# lane arrows / stop bars stay out (no painted text); a single edge line where the bays meet the forecourt
B("Line", PX1 - 0.1, PX1 + 0.1, 2.0, Y1 - 2.0, 0.12, 0.14, "edge")

# ================================================================ canopy
CX0, CX1, CY0, CY1 = -54.0, 30.0, 6.0, 62.0
UZ, TZ = 18.0, 20.6                        # underside / top (18 studs = 6.3 m: clears our cars with room to spare)
B("Graphite", CX0, CX1, CY0, CY1, UZ + 0.35, TZ, "canopy")
B("Graphite", CX0 + 0.6, CX1 - 0.6, CY0 + 0.6, CY1 - 0.6, TZ, TZ + 0.18, "canopyCap")
# brushed reveal lines round the fascia
for (a, b, c, d) in ((CX0 - 0.04, CX1 + 0.04, CY0 - 0.04, CY0 + 0.2), (CX0 - 0.04, CX1 + 0.04, CY1 - 0.2, CY1 + 0.04),
                     (CX0 - 0.04, CX0 + 0.2, CY0, CY1), (CX1 - 0.2, CX1 + 0.04, CY0, CY1)):
    B("Steel", a, b, c, d, UZ + 1.5, UZ + 1.62, "reveal")
# timber-lined soffit with recessed light panels
B("Timber", CX0 + 0.3, CX1 - 0.3, CY0 + 0.3, CY1 - 0.3, UZ + 0.15, UZ + 0.36, "soffit")
for (a, b, c, d) in ((CX0, CX1, CY0, CY0 + 0.35), (CX0, CX1, CY1 - 0.35, CY1), (CX0, CX0 + 0.35, CY0 + 0.35, CY1 - 0.35), (CX1 - 0.35, CX1, CY0 + 0.35, CY1 - 0.35)):
    B("Graphite", a, b, c, d, UZ, UZ + 0.4, "soffitRim")        # fascia lip round the timber soffit
for x in (-46.0, -36.0, -26.0, -14.0, -2.0, 10.0, 22.0):
    for y in (14.0, 26.0, 38.0, 50.0):
        B("Led", x - 1.6, x + 1.6, y - 0.7, y + 0.7, UZ + 0.09, UZ + 0.18, "ledPanel")
        K.add_to("canopyLights", x, y, UZ + 0.04)
K.point("fasciaSign", (CX0 + CX1) / 2, CY0 - 0.05, UZ + 1.0, w=26.0, h=1.6)

# ================================================================ islands, columns, dispensers
ISL = (2.0, -26.0)                       # 28 apart: 24 clear between the islands, and 24+ in each outer lane
IY0, IY1 = 12.0, 56.0
DISP = (22.0, 46.0)                      # two dispensers per island, 24 apart (two cars nose to tail)
for ix in ISL:
    B("Concrete", ix - 2.0, ix + 2.0, IY0, IY1, 0.0, 0.55, "island", bev=0.08)
    B("Steel", ix - 2.06, ix + 2.06, IY0 - 0.06, IY0 + 0.25, 0.0, 0.58, "islandNose")
    B("Steel", ix - 2.06, ix + 2.06, IY1 - 0.25, IY1 + 0.06, 0.0, 0.58, "islandNose")
    for y in (IY0 + 1.6, (IY0 + IY1) / 2, IY1 - 1.6):
        B("Steel", ix - 0.65, ix + 0.65, y - 0.65, y + 0.65, 0.55, UZ, "column")
        B("Stone", ix - 0.85, ix + 0.85, y - 0.85, y + 0.85, 0.55, 1.6, "columnBase", bev=0.05)
        K.collider(ix - 0.85, ix + 0.85, y - 0.85, y + 0.85, 0, UZ, "column")
    for y in (IY0 - 1.2, IY1 + 1.2):
        K.cyl("Steel", (ix, y, 0.0), (ix, y, 3.2), 0.32, segs=20, name="bollard")
        K.cyl("Steel", (ix, y, 3.2), (ix, y, 3.3), 0.26, segs=20, name="bollardCap")
        K.collider(ix - 0.35, ix + 0.35, y - 0.35, y + 0.35, 0, 3.3, "bollard")
    K.collider(ix - 2.0, ix + 2.0, IY0, IY1, 0, 0.55, "island")

pid = 0
for ix in ISL:
    for dy in DISP:
        Z0 = 0.55
        B("Steel", ix - 0.85, ix + 0.85, dy - 1.75, dy + 1.75, Z0, Z0 + 0.4, "dispBase", bev=0.04)
        B("Panel", ix - 0.7, ix + 0.7, dy - 1.55, dy + 1.55, Z0 + 0.4, Z0 + 4.6, "dispBody", bev=0.05)
        B("Graphite", ix - 0.78, ix + 0.78, dy - 1.62, dy + 1.62, Z0 + 4.6, Z0 + 6.6, "dispHead", bev=0.06)
        B("Steel", ix - 0.8, ix + 0.8, dy - 1.64, dy + 1.64, Z0 + 6.6, Z0 + 6.75, "dispCap")
        for side in (-1, 1):
            fx = ix + side * 0.78
            # inset lower panel, screen, nozzle boot, hose outlet
            B("Graphite", fx - side * 0.02, fx + side * 0.02, dy - 1.25, dy + 1.25, Z0 + 0.8, Z0 + 3.3, "dispPanel")
            B("Screen", fx, fx + side * 0.03, dy - 1.2, dy + 0.35, Z0 + 4.95, Z0 + 6.25, "dispScreen")
            B("Rubber", fx, fx + side * 0.4, dy + 0.75, dy + 1.35, Z0 + 3.4, Z0 + 4.3, "boot", bev=0.05)
            B("Led", fx, fx + side * 0.025, dy - 1.4, dy + 1.4, Z0 + 6.42, Z0 + 6.5, "headStrip")
            pid += 1
            K.add_to("pumps", ix, dy, Z0, side=side, id=pid)
        K.collider(ix - 0.85, ix + 0.85, dy - 1.75, dy + 1.75, 0, Z0 + 6.75, "dispenser")

def _shop():
    # ================================================================ shop (charcoal brick box, full glazing to the forecourt)
    SX0, SX1, SY0, SY1 = -10.0, 30.0, 46.0, 63.0
    T, FF, H, PAR = 1.0, 0.45, 13.0, 15.0
    B("Concrete", SX0 - 0.3, SX1 + 0.3, SY0 - 0.3, SY1 + 0.3, 0.0, FF, "shopPlinth")
    B("Floor", SX0 + T, SX1 - T, SY0 + 0.4, SY1 - T, FF, FF + 0.05, "shopFloor")
    B("Brick", SX0, SX0 + T, SY0, SY1, FF, PAR, "wallW")
    B("Brick", SX1 - T, SX1, SY0, SY1, FF, PAR, "wallE")
    wb = B("Brick", SX0 + T, SX1 - T, SY1 - T, SY1, FF, PAR, "wallB")
    K.cut(wb, [K.cutter(22.0, 26.0, SY1 - T - 1, SY1 + 1, FF, FF + 8.5)])     # staff door
    B("Brick", SX0 + T, SX1 - T, SY0, SY0 + T, 11.2, PAR, "frontHead")
    # front: brick piers at the ends + 4 glazed bays with slim black mullions, entrance bay at x 8..14
    for x0, x1 in ((SX0 + T, SX0 + T + 1.2), (SX1 - T - 1.2, SX1 - T)):
        B("Brick", x0, x1, SY0, SY0 + T, FF, 11.2, "pier")
    B("Glass", SX0 + T + 1.2, SX1 - T - 1.2, SY0 + 0.45, SY0 + 0.55, FF + 0.6, 11.2, "glazing")
    K.cut(bpy.data.objects["glazing"], [K.cutter(8.0, 14.0, SY0, SY0 + 1, FF - 1, FF + 8.6)])
    B("Mullion", SX0 + T + 1.2, SX1 - T - 1.2, SY0 + 0.35, SY0 + 0.65, FF, FF + 0.6, "sill")
    B("Mullion", SX0 + T + 1.2, SX1 - T - 1.2, SY0 + 0.35, SY0 + 0.65, 11.0, 11.2, "head")
    for x in (-1.6, 3.7, 8.0, 14.0, 19.0, 24.4):
        B("Mullion", x - 0.12, x + 0.12, SY0 + 0.35, SY0 + 0.65, FF, 11.0, "mullion")
    B("Mullion", 8.0, 14.0, SY0 + 0.35, SY0 + 0.65, FF + 8.6, FF + 8.8, "doorHead")
    # sliding leaves parked open behind the fixed glass either side of the entrance
    for x0, x1 in ((5.2, 8.3), (13.7, 16.8)):
        B("Glass", x0, x1, SY0 + 0.8, SY0 + 0.86, FF + 0.1, FF + 8.5, "leaf")
        B("Mullion", x0, x1, SY0 + 0.76, SY0 + 0.9, FF + 8.4, FF + 8.6, "leafRail")
    # roof + parapet coping
    B("Graphite", SX0 + T, SX1 - T, SY0 + T, SY1 - T, H, H + 0.6, "roof")
    B("Steel", SX0 - 0.1, SX1 + 0.1, SY0 - 0.1, SY1 + 0.1, PAR, PAR + 0.25, "coping")
    # deep overhang over the shop front, timber soffit, downlights
    B("Graphite", SX0 - 0.5, SX1 + 0.5, SY0 - 5.0, SY0, 11.2, 12.6, "overhang")
    B("Timber", SX0 - 0.2, SX1 + 0.2, SY0 - 4.7, SY0, 11.1, 11.2, "overhangSoffit")
    for x in (-6.0, 1.0, 11.0, 19.0, 26.0):
        K.cyl("Led", (x, SY0 - 2.4, 11.06), (x, SY0 - 2.4, 11.1), 0.35, segs=16, name="downlight")
        K.add_to("overhangLights", x, SY0 - 2.4, 11.05)
    K.point("shopSign", 10.0, SY0 - 5.05, 11.9, w=12.0, h=1.0)
    # interior: ceiling, fridges along the back wall, shelving, counter, coffee, window bar
    IX0, IX1, IY0, IY1 = SX0 + T, SX1 - T, SY0 + T, SY1 - T
    B("Panel", IX0, IX1, IY0 - 0.4, IY1, H - 0.2, H, "ceiling")
    for x in (-4.0, 5.0, 14.0, 23.0):
        B("Led", x - 3.0, x + 3.0, 51.0, 51.6, H - 0.25, H - 0.2, "ceilingLed")
        B("Led", x - 3.0, x + 3.0, 57.0, 57.6, H - 0.25, H - 0.2, "ceilingLed")
        K.add_to("shopLights", x, 54.3, H - 0.3)
    for k in range(5):
        x0 = IX0 + 0.4 + k * 4.2
        B("Graphite", x0, x0 + 4.0, IY1 - 2.4, IY1, FF, FF + 8.4, "fridgeCase")
        B("Fridge", x0 + 0.25, x0 + 3.75, IY1 - 2.0, IY1 - 1.9, FF + 0.6, FF + 7.8, "fridgeBack")
        for z in (2.4, 4.2, 6.0):
            B("Steel", x0 + 0.25, x0 + 3.75, IY1 - 2.3, IY1 - 1.95, FF + z - 0.05, FF + z, "fridgeShelf")
            for q in range(6):
                g = ("GoodsA", "GoodsB", "GoodsC")[(k + q + int(z)) % 3]
                K.cyl(g, (x0 + 0.6 + q * 0.55, IY1 - 2.15, FF + z), (x0 + 0.6 + q * 0.55, IY1 - 2.15, FF + z + 1.1), 0.2, segs=10, name="bottle")
        B("Glass", x0 + 0.1, x0 + 3.9, IY1 - 2.45, IY1 - 2.4, FF + 0.3, FF + 8.1, "fridgeDoor")
        B("Mullion", x0 + 1.96, x0 + 2.04, IY1 - 2.5, IY1 - 2.4, FF + 0.3, FF + 8.1, "fridgeStile")
    K.collider(IX0, IX0 + 21.4, IY1 - 2.5, IY1, 0, FF + 8.4, "fridges")
    for gx in (-3.5, 3.5):
        B("Graphite", gx - 0.9, gx + 0.9, 49.5, 57.5, FF, FF + 0.4, "gondolaBase")
        B("Graphite", gx - 0.1, gx + 0.1, 49.5, 57.5, FF + 0.4, FF + 5.2, "gondolaSpine")
        for z in (1.4, 2.8, 4.2):
            for s in (-1, 1):
                B("Steel", gx + s * 0.1, gx + s * 0.9, 49.6, 57.4, FF + z - 0.06, FF + z, "gondolaShelf")
                for q in range(10):
                    g = ("GoodsA", "GoodsB", "GoodsC")[(q + int(z * 2) + (1 if s > 0 else 0)) % 3]
                    y = 50.0 + q * 0.75
                    B(g, gx + s * 0.2, gx + s * 0.75, y, y + 0.55, FF + z, FF + z + 0.75 + 0.15 * (q % 3), "box")
        K.collider(gx - 0.9, gx + 0.9, 49.5, 57.5, 0, FF + 5.2, "gondola")
    # counter (east), with a marble top, timber front, register screen and a coffee machine behind
    B("Timber", 17.0, 27.5, 50.5, 52.5, FF, FF + 3.4, "counter", bev=0.04)
    B("Marble", 16.8, 27.7, 50.3, 52.7, FF + 3.4, FF + 3.65, "counterTop", bev=0.03)
    B("Screen", 21.0, 22.6, 51.6, 51.7, FF + 3.65, FF + 4.7, "register")
    B("Graphite", 21.5, 22.1, 51.65, 52.1, FF + 3.65, FF + 3.8, "registerFoot")
    B("Graphite", 18.0, 28.0, IY1 - 6.5, IY1 - 4.5, FF, FF + 3.4, "backCounter")
    B("Marble", 17.9, 28.1, IY1 - 6.6, IY1 - 4.4, FF + 3.4, FF + 3.6, "backTop")
    B("Steel", 19.0, 21.4, IY1 - 6.2, IY1 - 4.7, FF + 3.6, FF + 5.4, "coffeeMachine", bev=0.05)
    K.collider(16.8, 27.7, 50.3, 52.7, 0, FF + 3.65, "counter")
    # window bar inside the glazing (west bays) + stools
    B("Timber", IX0 + 1.4, 7.0, SY0 + 1.0, SY0 + 2.6, FF + 3.4, FF + 3.6, "windowBar", bev=0.03)
    for x in (IX0 + 2.0, 6.4):
        B("Steel", x - 0.08, x + 0.08, SY0 + 1.6, SY0 + 2.2, FF, FF + 3.4, "barLeg")
    for x in (-6.0, -2.6, 0.8, 4.2):
        K.add_to("stools", x, SY0 + 3.6, FF)
    K.collider(SX0, SX0 + T, SY0, SY1, 0, PAR, "wallW"); K.collider(SX1 - T, SX1, SY0, SY1, 0, PAR, "wallE")
    K.collider(SX0, 22.0, SY1 - T, SY1, 0, PAR, "wallB1"); K.collider(26.0, SX1, SY1 - T, SY1, 0, PAR, "wallB2")
    K.collider(22.0, 26.0, SY1 - T, SY1, FF + 8.5, PAR, "wallB3"); K.collider(22.0, 26.0, SY1 - T, SY1, 0, FF + 8.5, "staffDoor")
    K.collider(SX0, 8.0, SY0, SY0 + T, 0, PAR, "frontW"); K.collider(14.0, SX1, SY0, SY0 + T, 0, PAR, "frontE")
    K.collider(8.0, 14.0, SY0, SY0 + T, FF + 8.6, PAR, "frontDoorHead")
    K.collider(SX0, SX1, SY0, SY1, H, H + 0.6, "roof")
    K.collider(SX0, SX1, SY0, SY1, -0.5, FF + 0.05, "shopFloor")
    B("Graphite", 22.0, 26.0, SY1 - 0.6, SY1 - 0.5, FF, FF + 8.5, "staffDoorLeaf")
    K.point("shopInterior", (IX0 + IX1) / 2, (IY0 + IY1) / 2, (FF + H) / 2, w=IX1 - IX0, d=IY1 - IY0, h=H - FF)


shifted(0.0, 55.0, _shop)      # shop behind a 34-stud turning apron


def _lounge():
    # ================================================================ lounge deck + pergola (west), fire table, sofas
    DX0, DX1, DY0, DY1 = -35.0, -13.0, 42.0, 62.0
    B("Deck", DX0, DX1, DY0, DY1, 0.0, 0.6, "deck")
    B("Steel", DX0 - 0.05, DX1 + 0.05, DY0 - 0.05, DY0 + 0.15, 0.0, 0.62, "deckNose")
    K.collider(DX0, DX1, DY0, DY1, -0.5, 0.6, "deck")
    for x in (DX0 + 0.6, DX1 - 0.6):
        for y in (DY0 + 0.6, DY1 - 0.6):
            B("Graphite", x - 0.3, x + 0.3, y - 0.3, y + 0.3, 0.6, 10.6, "post")
            K.collider(x - 0.3, x + 0.3, y - 0.3, y + 0.3, 0, 10.6, "post")
    for y in (DY0 + 0.6, DY1 - 0.6):
        B("Graphite", DX0 + 0.3, DX1 - 0.3, y - 0.3, y + 0.3, 10.0, 10.6, "beam")
    for x in [DX0 + 0.8 + k * 0.9 for k in range(24)]:
        if x < DX1 - 0.6:
            B("Timber", x - 0.18, x + 0.18, DY0 + 0.2, DY1 - 0.2, 10.6, 11.0, "slat")
    K.add_to("deckLights", (DX0 + DX1) / 2, (DY0 + DY1) / 2, 9.9)
    # fire table: honed stone block with a steel burner tray
    FX, FY = (DX0 + DX1) / 2, 52.0
    B("Stone", FX - 2.2, FX + 2.2, FY - 1.3, FY + 1.3, 0.6, 2.4, "fireTable", bev=0.06)
    B("Steel", FX - 1.5, FX + 1.5, FY - 0.5, FY + 0.5, 2.4, 2.46, "burner")
    K.point("fire", FX, FY, 2.5)
    K.collider(FX - 2.2, FX + 2.2, FY - 1.3, FY + 1.3, 0, 2.4, "fireTable")


    def sofa(cx, cy, facing):
        """3-seat outdoor sofa; facing = +1 (sitter looks +y) or -1."""
        f = facing
        B("Graphite", cx - 4.0, cx + 4.0, cy - 1.5, cy + 1.5, 0.6, 1.6, "sofaFrame", bev=0.05)
        B("Cushion", cx - 3.8, cx + 3.8, cy - 1.4, cy + 1.3 * 1.0, 1.6, 2.3, "seatCushion", bev=0.12)
        B("Graphite", cx - 4.0, cx + 4.0, cy - f * 1.5, cy - f * 1.0, 0.6, 3.9, "sofaBack", bev=0.05)
        B("Cushion", cx - 3.7, cx + 3.7, cy - f * 1.0, cy - f * 0.45, 2.2, 3.8, "backCushion", bev=0.12)
        for sx in (-1, 1):
            B("Graphite", cx + sx * 4.0 - 0.5, cx + sx * 4.0, cy - 1.5, cy + 1.5, 0.6, 3.0, "sofaArm", bev=0.05)
        for k in (-2.5, 0.0, 2.5):
            K.add_to("sofaSeats", cx + k, cy + f * 0.15, 2.3, facing=f)
        K.collider(cx - 4.0, cx + 4.0, cy - 1.5, cy + 1.5, 0, 1.6, "sofa")


    sofa(FX, FY - 5.0, 1)
    sofa(FX, FY + 5.0, -1)
    # stone benches with timber tops along the deck front (face the forecourt: sitters look -y)
    for x in (DX0 + 4.0, DX1 - 4.0):
        B("Stone", x - 3.2, x - 2.4, DY0 - 2.4, DY0 - 0.8, 0.0, 1.7, "benchFoot", bev=0.04)
        B("Stone", x + 2.4, x + 3.2, DY0 - 2.4, DY0 - 0.8, 0.0, 1.7, "benchFoot", bev=0.04)
        B("Timber", x - 3.4, x + 3.4, DY0 - 2.5, DY0 - 0.7, 1.7, 2.05, "benchTop", bev=0.04)
        K.collider(x - 3.4, x + 3.4, DY0 - 2.5, DY0 - 0.7, 0, 2.05, "bench")
        for k in (-1.7, 1.7):
            K.add_to("benchSeats", x + k, DY0 - 1.6, 2.05, facing=-1)


shifted(-23.0, 56.0, _lounge)  # lounge beside the shop, east


# ================================================================ light poles on the forecourt edge
for (x, y) in ((35.0, 3.0), (35.0, 86.0), (-62.0, 3.0), (-62.0, 66.0), (-91.0, 118.0)):
    PH = 26.0                            # 26 studs: a 7.5 m forecourt pole at our 1.65x car scale (2026-10-19)
    K.cyl("Graphite", (x, y, 0.12), (x, y, PH), 0.34, segs=16, name="pole")
    K.cyl("Stone", (x, y, 0.0), (x, y, 0.9), 0.7, segs=16, name="poleBase")
    B("Graphite", x - 0.4, x + 0.4, y - 2.2, y + 0.4, PH - 0.4, PH + 0.2, "poleHead")
    B("Led", x - 0.32, x + 0.32, y - 2.1, y + 0.3, PH - 0.45, PH - 0.4, "poleLed")
    K.add_to("poleLights", x, y - 0.9, PH - 0.5)
    K.collider(x - 0.7, x + 0.7, y - 0.7, y + 0.7, 0, PH, "pole")

K.collider(CX0, CX1, CY0, CY1, UZ, TZ + 0.2, "canopyRoof")
K.box("Ref", -0.5, 0.5, -0.5, 0.5, -3.0, -2.0, "ref")
K.point("lot", 0.0, 0.0, 0.0, w=X1 - X0, d=Y1 - Y0, x0=X0, x1=X1)

# The Roblox builder maps blender +x to world EAST, and the free land is east of the old lot: mirror the whole layout
# in x so the canopy sits at the end of Main Street (west) and the parking / lounge go east. (Lot becomes x -36..92.)
def mirror_x():
    from mathutils import Matrix as _M
    S = _M.Scale(-1.0, 4, (1.0, 0.0, 0.0))
    seen = set()
    for g, i in K.GROUPS.items():
        for o in i["objs"]:
            if o.name in seen:
                continue
            seen.add(o.name)
            o.data.transform(S); o.data.flip_normals()
    for o in bpy.data.objects:
        if o.get("cutter") and o.name not in seen:
            o.data.transform(S); o.data.flip_normals()
    for c in K.MARKERS["colliders"]:
        a0, a1 = -c["max"][0], -c["min"][0]
        c["min"][0], c["max"][0] = a0, a1
    for v in K.MARKERS["lists"].values():
        for e in v:
            e["pos"][0] = -e["pos"][0]
            if "side" in e:
                e["side"] = -e["side"]
    for k, e in K.MARKERS["points"].items():
        e["pos"][0] = -e["pos"][0]
    L = K.MARKERS["points"]["lot"]
    L["x0"], L["x1"] = -X1, -X0


mirror_x()
objs = K.merge("Gas")
print("TRIS", K.tri_count(objs))
print("FBX", K.export("Gas", objs))
sys.stdout.flush()
VIEWS = os.environ.get("VIEWS")
if not os.environ.get("SKIP_RENDER"):
    K.render("Gas", {k: v for k, v in {
        "front34": ((-90, -70, 40), (-25, 55, 6), 30),
        "forecourt": ((40, -10, 9), (-20, 40, 6), 24),
        "lounge": ((-30, 80, 8), (-48, 110, 3), 22),
        "shop": ((12, 89, 6), (12, 113, 5), 22),
    }.items() if not VIEWS or k in VIEWS.split(",")}, sun=1.8)
