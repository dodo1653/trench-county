# HALLORAN GARAGE (new town, NewTownAvenue west side, opposite MONARCH) - an old working garage cars drive into.
# bkit axes (X across, Y into the lot, street at y < 0, Z up), studs. 48 x 46, built into the slope:
#   street face: brick false front with a stepped parapet and the painted name, two timber barn doors slid open on an
#   iron track, a multi-pane transom over the opening, gooseneck lamps
#   shell: brick dwarf walls, corrugated-iron sides with steel multi-pane windows, pitched corrugated roof with skylight
#   sheets, timber king-post trusses, exposed wall studs; brick back wall into the hill
#   inside: plank-covered inspection pit (the left work spot) with a chain hoist on an I-beam over it, the paint corner
#   (right spot) with drop cloths on a pipe frame, an old tank compressor and a paint shelf, benches with vices, a tool
#   board, an engine on a stand, tyre stacks, drums, jerry cans, a trolley jack, oil stains; a timber-and-glass office
#   in the back corner (desk, till, filing cabinet) where the service counter is.
# Markers: "bay" (the whole floor is the service zone), "spotA"/"spotB", "desk", "post", light lists, "interior", "lot".
# run: blender --background --factory-startup --python garage.py
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bkit as K

K.reset()
K.group("Brick", "plaster", 6.0, (0.84, 0.80, 0.72))                   # lime render over the brick, cream
K.group("BrickDark", "brick", 6.0, (0.92, 0.80, 0.70))                 # bare brick trim: plinth, arches, soldier band
K.group("Concrete", "concrete", 8.0, (0.66, 0.64, 0.60))
K.group("Iron", "brushed", 3.0, (0.52, 0.52, 0.50), metal=0.6)       # galvanised corrugated roof
K.group("Steel", "paint", 2.0, (0.03, 0.03, 0.032))
K.group("Timber", "oak", 6.0, (1.0, 0.90, 0.74))                       # pale pine framing
K.group("Board", "plaster", 6.0, (0.78, 0.74, 0.66))                  # painted clapboard, faded by the sun
K.group("Wash", "plaster", 6.0, (0.88, 0.86, 0.80))                     # whitewashed board lining inside
K.group("Door", "oak", 6.0, (0.92, 0.84, 0.70))                        # weathered barn doors
K.group("Glass", None, 4.0, (0.05, 0.06, 0.065), rough=0.05, alpha=0.3)
K.group("Skylight", None, 4.0, (0.55, 0.58, 0.55), rough=0.3, alpha=0.55)
K.group("Canvas", "canvas", 4.0, (0.70, 0.66, 0.56))                  # old paint-spattered drop cloths
K.group("Green", "paint", 2.0, (0.05, 0.09, 0.06))
K.group("Rust", "paint", 2.0, (0.16, 0.07, 0.04))
K.group("Rubber", None, 4.0, (0.02, 0.02, 0.022), rough=0.9)
K.group("Enamel", "paint", 2.0, (0.84, 0.82, 0.74))                    # cream enamel pendant shades
K.group("Bulb", None, 4.0, (1.0, 0.86, 0.62), emit=(1.0, 0.82, 0.55))
K.group("Stain", None, 4.0, (0.05, 0.045, 0.04), rough=0.2, alpha=0.7)
K.group("Ref", None, 1.0, (1, 0, 1))

X0, X1, Y0, Y1 = -24.0, 24.0, 0.0, 46.0
FF, EAVE, RIDGE = 0.3, 16.0, 24.0
DOOR0, DOOR1, DOOR_H = -9.0, 9.0, 14.0


def B(g, x0, x1, y0, y1, z0, z1, n="b", bev=0.0):
    return K.box(g, min(x0, x1), max(x0, x1), min(y0, y1), max(y0, y1), z0, z1, n, bevel=bev)


def C(x0, x1, y0, y1, z0, z1, n="c"):
    K.collider(min(x0, x1), max(x0, x1), min(y0, y1), max(y0, y1), z0, z1, n)


def roof_z(x):
    return EAVE + (RIDGE - EAVE) * (1 - abs(x) / (X1 + 0.8))


B("Ref", -0.5, 0.5, -0.5, 0.5, -3.0, -2.0, "ref")                     # import reference: centre (0, 0, -2.5)

# ---------------------------------------------------------------- ground
B("Concrete", X0 - 0.5, X1 + 0.5, Y0, Y1, -4.0, FF, "slab")
B("Concrete", X0 - 4.0, X1 + 4.0, -21.5, Y0, -4.0, FF, "forecourt")
C(X0 - 4.0, X1 + 4.0, -21.5, Y1, -2.0, FF, "ground")
for x in (-20.0, -10.0, 0.0, 10.0, 20.0):
    B("Steel", x - 0.04, x + 0.04, -21.5, Y0, FF, FF + 0.01, "joint")
B("Steel", -1.5, 1.5, -8.0, -7.4, FF, FF + 0.02, "drain")                # forecourt drain grate
for i in range(7):
    B("Concrete", -1.4 + i * 0.42, -1.3 + i * 0.42, -7.95, -7.45, FF + 0.02, FF + 0.03, "drainBar")
# oil stains: where cars have stood for decades
for (cx, cy, r, k) in ((-10, 22, 3.4, 9), (-9, 31, 2.2, 7), (8, 24, 2.8, 8), (-11, -6, 2.0, 7), (14, 40, 1.6, 6), (-4, 12, 1.2, 6)):
    pts = [(cx + r * (0.7 + 0.3 * math.sin(a * 3.1 + cx)) * math.cos(a), cy + r * (0.7 + 0.3 * math.cos(a * 2.3 + cy)) * math.sin(a)) for a in [2 * math.pi * j / k for j in range(k)]]
    K.prism_xy("Stain", pts, FF + 0.012, FF + 0.02, "stain")

# ---------------------------------------------------------------- street face: brick false front with a stepped parapet
B("Brick", X0 - 0.5, DOOR0, Y0, Y0 + 1.2, FF, 22.0, "frontL")
B("Brick", DOOR1, X1 + 0.5, Y0, Y0 + 1.2, FF, 22.0, "frontR")
B("Brick", DOOR0, DOOR1, Y0, Y0 + 1.2, 18.0, 22.0, "frontHead")
B("Brick", -14.0, 14.0, Y0, Y0 + 1.2, 22.0, 25.0, "parapetStep")
B("Brick", -8.0, 8.0, Y0, Y0 + 1.2, 25.0, 27.0, "parapetTop")
C(X0 - 0.5, DOOR0, Y0, Y0 + 1.2, 0, 27, "front"); C(DOOR1, X1 + 0.5, Y0, Y0 + 1.2, 0, 27, "front"); C(DOOR0, DOOR1, Y0, Y0 + 1.2, 18, 27, "frontHead")
for (a, b, z) in ((X0 - 0.7, -14.0, 22.0), (14.0, X1 + 0.7, 22.0), (-14.2, -8.0, 25.0), (8.0, 14.2, 25.0), (-8.2, 8.2, 27.0)):
    B("Concrete", a, b, Y0 - 0.3, Y0 + 1.4, z, z + 0.45, "coping")
# pilasters, a dark brick plinth and a soldier band over the opening
for x in (X0 - 0.5, DOOR0 - 1.4, DOOR1 + 1.4, X1 + 0.5):
    B("Brick", x - 0.7, x + 0.7, Y0 - 0.5, Y0, FF, 21.6, "pilaster")
B("BrickDark", X0 - 0.6, X1 + 0.6, Y0 - 0.6, Y0 + 0.1, FF, FF + 2.0, "plinth")
B("BrickDark", DOOR0 - 0.4, DOOR1 + 0.4, Y0 - 0.25, Y0 + 0.1, DOOR_H + 3.6, DOOR_H + 4.0, "soldier")
K.point("sign", 0.0, Y0 - 0.06, 20.0, w=17.0, h=2.6)
# ghost of an old painted panel behind the name (the brick just a shade darker)
B("BrickDark", -9.6, 9.6, Y0 - 0.02, Y0 + 0.05, 18.4, 21.6, "signPanel")
# small multi-pane windows either side of the doors
for xc in (-17.0, 17.0):
    B("Glass", xc - 2.6, xc + 2.6, Y0 + 0.55, Y0 + 0.61, 6.0, 12.0, "frontWindow")
    B("Concrete", xc - 3.0, xc + 3.0, Y0 - 0.35, Y0 + 0.3, 5.6, 6.0, "sill")
    B("BrickDark", xc - 3.0, xc + 3.0, Y0 - 0.15, Y0 + 0.1, 12.0, 12.8, "arch")
    for k in range(5):
        x = xc - 2.6 + k * 1.3
        B("Steel", x - 0.05, x + 0.05, Y0 + 0.45, Y0 + 0.7, 6.0, 12.0, "glazingBar")
    for z in (7.5, 9.0, 10.5):
        B("Steel", xc - 2.6, xc + 2.6, Y0 + 0.45, Y0 + 0.7, z - 0.05, z + 0.05, "glazingBar")
    K.cutter(xc - 2.6, xc + 2.6, Y0 - 1.0, Y0 + 2.0, 6.0, 12.0)
for o in [o for o in bpy.data.objects if o.name.startswith("frontL") or o.name.startswith("frontR")]:
    K.cut(o, [c for c in bpy.data.objects if c.get("cutter")])
# multi-pane transom over the door opening
B("Timber", DOOR0, DOOR1, Y0 + 0.2, Y0 + 1.0, DOOR_H, DOOR_H + 0.5, "doorHead")
B("Glass", DOOR0, DOOR1, Y0 + 0.55, Y0 + 0.61, DOOR_H + 0.5, 18.0, "transom")
for k in range(10):
    x = DOOR0 + k * 1.8
    B("Steel", x - 0.05, x + 0.05, Y0 + 0.45, Y0 + 0.7, DOOR_H + 0.5, 18.0, "transomBar")
B("Steel", DOOR0, DOOR1, Y0 + 0.45, Y0 + 0.7, 16.2, 16.3, "transomBar")
# barn doors slid open on an iron track (the doors hang outside, over the brick)
B("Steel", DOOR0 - 10.2, DOOR1 + 10.2, Y0 - 0.9, Y0 - 0.5, DOOR_H + 0.6, DOOR_H + 1.0, "track")
for x in (DOOR0 - 9.6, DOOR0 - 1.0, DOOR1 + 1.0, DOOR1 + 9.6):
    B("Steel", x - 0.15, x + 0.15, Y0 - 0.5, Y0, DOOR_H + 0.5, DOOR_H + 1.1, "trackBracket")
for (a, b) in ((DOOR0 - 9.2, DOOR0 - 0.2), (DOOR1 + 0.2, DOOR1 + 9.2)):
    B("Door", a, b, Y0 - 1.2, Y0 - 0.8, FF + 0.4, DOOR_H + 0.4, "doorLeaf")
    for z in (FF + 0.4, (FF + DOOR_H) / 2, DOOR_H - 0.2):
        B("Door", a, b, Y0 - 1.35, Y0 - 1.2, z, z + 0.6, "doorRail")
    B("Door", a, a + 0.6, Y0 - 1.35, Y0 - 1.2, FF + 0.4, DOOR_H + 0.4, "doorStile")
    B("Door", b - 0.6, b, Y0 - 1.35, Y0 - 1.2, FF + 0.4, DOOR_H + 0.4, "doorStile")
    # the brace (a Z): one diagonal plank between the rails
    K.prism_xz("Door", [(a + 0.6, FF + 1.0), (a + 1.4, FF + 1.0), (b - 0.6, (FF + DOOR_H) / 2), (b - 1.4, (FF + DOOR_H) / 2)], Y0 - 1.35, Y0 - 1.2, "doorBrace")
    for x in (a + 1.5, b - 1.5):
        K.cyl("Steel", (x, Y0 - 0.9, DOOR_H + 0.4), (x, Y0 - 0.9, DOOR_H + 0.95), 0.25, 10, "roller")
    C(a, b, Y0 - 1.4, Y0 - 0.8, 0, DOOR_H + 0.4, "doorLeaf")
# gooseneck lamps over the name
for x in (-6.0, 6.0):
    K.cyl("Steel", (x, Y0 - 0.3, 22.6), (x, Y0 - 1.6, 22.6), 0.08, 6, "gooseArm")
    K.lathe("Enamel", [(0.75, 21.9), (0.6, 22.3), (0.0, 22.65)], (x, Y0 - 1.8, 0.0), 14, "gooseShade")
    K.cyl("Bulb", (x, Y0 - 1.8, 21.95), (x, Y0 - 1.8, 21.9), 0.5, 12, "gooseBulb")
    K.add_to("outsideLights", x, Y0 - 1.8, 21.7)

# ---------------------------------------------------------------- sides: brick dwarf wall, weathered clapboard, steel windows, whitewashed lining
WIN_Y = (10.0, 23.0, 36.0)
for side, xw in ((-1, X0), (1, X1)):
    xo, xi = (xw - 0.4, xw + 0.4) if side < 0 else (xw - 0.4, xw + 0.4)
    B("Brick", xw - 0.6, xw + 0.6, Y0 + 1.2, Y1, FF, 3.0, "dwarf")
    B("Concrete", xw - 0.75, xw + 0.75, Y0 + 1.2, Y1, 3.0, 3.3, "dwarfCap")
    C(xw - 0.6, xw + 0.6, Y0, Y1, 0, EAVE, "side")
    # sheet in panels around the windows (below, above, between)
    ys = [Y0 + 1.2] + [v for y in WIN_Y for v in (y - 3.0, y + 3.0)] + [Y1]
    for i in range(0, len(ys) - 1):
        a, b = ys[i], ys[i + 1]
        if i % 2 == 0:
            B("Board", xw - 0.1, xw + 0.1, a, b, 3.3, EAVE, "sheet")
            B("Wash", xw - side * 0.1 - (0.0 if side < 0 else 0.08), xw - side * 0.1 + (0.08 if side < 0 else 0.0), a, b, 3.3, EAVE, "lining")
        else:
            B("Board", xw - 0.1, xw + 0.1, a, b, 3.3, 6.0, "sheet")
            B("Board", xw - 0.1, xw + 0.1, a, b, 12.0, EAVE, "sheet")
            for z0, z1 in ((3.3, 6.0), (12.0, EAVE)):
                B("Wash", xw - side * 0.1 - (0.0 if side < 0 else 0.08), xw - side * 0.1 + (0.08 if side < 0 else 0.0), a, b, z0, z1, "lining")
            B("Glass", xw - 0.03, xw + 0.03, a, b, 6.0, 12.0, "sideWindow")
            for k in range(6):
                y = a + k * 1.2
                B("Steel", xw - 0.12, xw + 0.12, y - 0.05, y + 0.05, 6.0, 12.0, "glazingBar")
            for z in (6.0, 8.0, 10.0, 12.0):
                B("Steel", xw - 0.12, xw + 0.12, a, b, z - 0.06, z + 0.06, "glazingBar")
            B("Concrete", xw - 0.4, xw + 0.4, a - 0.2, b + 0.2, 5.6, 6.0, "sideSill")
    # clapboard laps: a board edge every 0.9 up the wall (the shadow line under each lap), skipping the windows
    z = 3.3
    while z < EAVE - 0.3:
        for i in range(0, len(ys) - 1):
            a, b = ys[i], ys[i + 1]
            if i % 2 == 1 and 6.0 - 0.2 < z < 12.0:
                continue
            B("Board", xw + side * 0.1 - (0.0 if side > 0 else 0.12), xw + side * 0.1 + (0.12 if side > 0 else 0.0), a, b, z, z + 0.16, "lap")
        z += 0.9
    # timber studs and a girt on the inside face
    for yy in range(4, int(Y1), 4):
        B("Timber", xw - side * 0.1 - (0.0 if side < 0 else 0.6), xw - side * 0.1 + (0.6 if side < 0 else 0.0), yy - 0.3, yy + 0.3, 3.3, EAVE, "stud")
    B("Timber", xw - side * 0.1 - (0.0 if side < 0 else 0.6), xw - side * 0.1 + (0.6 if side < 0 else 0.0), Y0 + 1.2, Y1, 12.6, 13.2, "girt")
# brick back wall (into the hill) + brick gable
B("Brick", X0 - 0.6, X1 + 0.6, Y1 - 1.0, Y1, FF, EAVE, "backWall")
K.prism_xz("Brick", [(X0 - 0.6, EAVE), (X1 + 0.6, EAVE), (0.0, RIDGE + 0.3)], Y1 - 1.0, Y1, "backGable")
C(X0, X1, Y1 - 1.0, Y1, 0, RIDGE, "back")
B("Wash", X0 + 0.6, X1 - 0.6, Y1 - 1.08, Y1 - 1.0, FF, EAVE, "backLining")
# front gable behind the false front (whitewashed boarding, only seen from inside)
K.prism_xz("Wash", [(X0 - 0.4, EAVE), (X1 + 0.4, EAVE), (0.0, RIDGE + 0.2)], Y0 + 1.2, Y0 + 1.5, "frontGable")

# ---------------------------------------------------------------- roof: corrugated sheets, skylights, ridge cap, trusses
for side in (-1, 1):
    xe = side * (X1 + 0.8)
    K.prism_xz("Iron", [(0.0, RIDGE + 0.15), (xe, EAVE - 0.05), (xe, EAVE + 0.15), (0.0, RIDGE + 0.35)], Y0 + 1.0, Y1 + 0.6, "roofSheet")
    # ribs down the slope
    y = Y0 + 1.4
    while y < Y1 + 0.4:
        K.prism_xz("Iron", [(0.0, RIDGE + 0.35), (xe, EAVE + 0.15), (xe, EAVE + 0.3), (0.0, RIDGE + 0.5)], y - 0.15, y + 0.15, "roofRib")
        y += 0.9
    # skylight sheets (two per side) let grey daylight in
    for yc in (7.0, 17.0, 27.0, 37.0):
        xa, xb = side * 6.0, side * 14.0
        K.prism_xz("Skylight", [(xa, roof_z(xa) + 0.42), (xb, roof_z(xb) + 0.42), (xb, roof_z(xb) + 0.48), (xa, roof_z(xa) + 0.48)], yc - 3.0, yc + 3.0, "skylight")
    B("Steel", xe - 0.15 if side > 0 else xe, xe if side > 0 else xe + 0.15, Y0 + 1.0, Y1 + 0.6, EAVE - 0.6, EAVE + 0.2, "gutter")
B("Iron", -0.6, 0.6, Y0 + 1.0, Y1 + 0.6, RIDGE + 0.3, RIDGE + 0.6, "ridgeCap")
C(X0 - 1, X1 + 1, Y0, Y1 + 1, EAVE, RIDGE + 1, "roof")
for yt in (5.0, 12.5, 20.0, 27.5, 35.0, 42.0):
    B("Timber", X0 + 0.6, X1 - 0.6, yt - 0.35, yt + 0.35, EAVE - 0.9, EAVE - 0.2, "tieBeam")
    for side in (-1, 1):
        xe = side * (X1 - 0.6)
        K.prism_xz("Timber", [(0.0, RIDGE - 0.4), (xe, EAVE - 0.2), (xe, EAVE - 0.9), (0.0, RIDGE - 1.1)], yt - 0.3, yt + 0.3, "rafter")
        K.prism_xz("Timber", [(side * 0.3, EAVE - 0.2), (side * 0.9, EAVE - 0.2), (side * 9.0, roof_z(9.0) - 1.0), (side * 8.4, roof_z(8.4) - 0.9)], yt - 0.22, yt + 0.22, "strut")
    B("Timber", -0.4, 0.4, yt - 0.3, yt + 0.3, EAVE - 0.9, RIDGE - 0.9, "kingPost")
    B("Steel", -0.5, 0.5, yt - 0.42, yt + 0.42, EAVE - 1.0, EAVE - 0.6, "strap")
for xp in (-18.0, -12.0, -6.0, 6.0, 12.0, 18.0):
    B("Timber", xp - 0.3, xp + 0.3, Y0 + 1.2, Y1 - 1.0, roof_z(xp) - 1.2, roof_z(xp) - 0.6, "purlin")

# ---------------------------------------------------------------- spot A: plank-covered inspection pit, chain hoist over it
PX = -10.0
B("Steel", PX - 2.2, PX + 2.2, 14.0, 36.0, FF, FF + 0.12, "pitFrame")
for k in range(22):
    y = 14.15 + k * 0.995
    B("Timber", PX - 2.05, PX + 2.05, y, y + 0.92, FF + 0.06, FF + 0.16, "pitPlank")
B("Steel", PX - 1.6, PX - 0.9, 35.2, 36.0, FF + 0.12, FF + 0.4, "pitLiftRing")
B("Steel", PX - 0.25, PX + 0.25, 6.0, 44.0, 15.2, 15.7, "iBeam")
B("Steel", PX - 0.05, PX + 0.05, 6.0, 44.0, 14.6, 15.2, "iBeamWeb")
B("Steel", PX - 0.25, PX + 0.25, 6.0, 44.0, 14.4, 14.6, "iBeamFlange")
# the hoist trolley is parked at the back of the beam, clear of the two-post lift (lift.py, 2026-10-19) and a raised car
HY = 40.6
B("Steel", PX - 0.7, PX + 0.7, HY - 0.6, HY + 0.6, 13.6, 14.4, "trolley")
K.cyl("Steel", (PX, HY, 13.6), (PX, HY, 9.4), 0.07, 6, "chain")
K.cyl("Steel", (PX + 0.4, HY, 13.6), (PX + 0.4, HY, 8.0), 0.05, 6, "handChain")
B("Rust", PX - 0.6, PX + 0.6, HY - 0.6, HY + 0.6, 8.6, 9.4, "hoistBlock")
K.cyl("Steel", (PX, HY, 8.6), (PX, HY, 7.8), 0.12, 8, "hook")
K.point("spotA", PX, 25.0, FF, w=10.0, d=22.0)

# ---------------------------------------------------------------- spot B: the paint corner, drop cloths on a pipe frame
QX = 9.0
# the corner is screened at the back and half the side, so the office behind stays in view
CB = 32.5                                                                  # back cloth line
for (xa, ya, xb, yb) in ((QX - 6.5, CB, QX + 6.5, CB), (QX + 6.5, 23.0, QX + 6.5, CB)):
    K.cyl("Steel", (xa, ya, 9.2), (xb, yb, 9.2), 0.12, 8, "clothPipe")
for (x, y) in ((QX - 6.5, CB), (QX + 6.5, CB), (QX + 6.5, 23.0)):
    K.cyl("Steel", (x, y, FF), (x, y, 9.2), 0.12, 8, "clothPost")
for (x0, x1, y0, y1) in ((QX - 6.3, QX + 6.3, CB - 0.1, CB + 0.05), (QX + 6.35, QX + 6.5, 23.3, CB - 0.2)):
    B("Canvas", x0, x1, y0, y1, FF + 1.4, 9.1, "dropCloth")
    # folds: soft vertical pleats
    if y1 - y0 < 1:
        for k in range(8):
            x = x0 + 0.8 + k * 1.5
            B("Canvas", x - 0.12, x + 0.12, y0 - 0.12, y0, FF + 1.4, 9.1, "pleat")
    else:
        for k in range(5):
            y = y0 + 0.8 + k * 1.65
            B("Canvas", x0 - 0.12, x0, y - 0.12, y + 0.12, FF + 1.4, 9.1, "pleat")
C(QX - 6.5, QX + 6.5, CB - 0.2, CB + 0.2, 0, 9.2, "dropCloth"); C(QX + 6.3, QX + 6.7, 23.0, CB, 0, 9.2, "dropCloth")
B("Canvas", QX - 5.0, QX + 5.0, 12.0, CB - 1.0, FF + 0.01, FF + 0.03, "floorSheet")
# old tank compressor: horizontal tank on wheels, motor and belt guard
TX, TY = 20.5, 9.0
K.cyl("Rust", (TX, TY - 2.6, 1.6), (TX, TY + 2.6, 1.6), 1.1, 18, "compTank")
for y in (TY - 2.0, TY + 2.0):
    K.cyl("Rubber", (TX - 0.9, y, 0.55), (TX + 0.9, y, 0.55), 0.3, 10, "compWheel")
B("Steel", TX - 0.7, TX + 0.7, TY - 1.8, TY - 0.2, 2.6, 3.9, "compMotor")
B("Steel", TX - 0.5, TX + 0.5, TY + 0.2, TY + 1.8, 2.6, 4.4, "compPump")
B("Green", TX - 0.8, TX + 0.8, TY - 0.4, TY + 0.4, 2.7, 4.1, "beltGuard")
K.cyl("Rubber", (TX - 0.9, TY + 2.4, 1.0), (TX - 3.0, TY + 4.0, FF + 0.1), 0.08, 6, "hose")
C(TX - 1.2, TX + 1.2, TY - 2.7, TY + 2.7, 0, 4.4, "compressor")
# spray gun on a stand + paint shelf
B("Steel", QX + 4.6, QX + 5.2, CB - 2.2, CB - 1.6, FF, FF + 4.2, "gunStand")
K.cyl("Steel", (QX + 4.9, CB - 1.9, FF + 4.2), (QX + 4.9, CB - 2.5, FF + 4.6), 0.12, 8, "sprayGun")
K.cyl("Rust", (QX + 4.9, CB - 1.9, FF + 4.6), (QX + 4.9, CB - 1.9, FF + 5.2), 0.28, 10, "gunCup")
B("Timber", X1 - 2.4, X1 - 0.8, 13.0, 21.0, FF, FF + 7.2, "paintShelf")
for z in (FF + 1.8, FF + 3.6, FF + 5.4):
    B("Timber", X1 - 2.4, X1 - 0.8, 13.0, 21.0, z - 0.1, z, "paintShelfBoard")
    for k in range(6):
        y = 13.6 + k * 1.25
        g = "Rust" if (k + int(z)) % 3 == 0 else ("Green" if (k + int(z)) % 3 == 1 else "Steel")
        K.cyl(g, (X1 - 1.6, y, z), (X1 - 1.6, y, z + 0.9), 0.4, 12, "paintCan")
C(X1 - 2.4, X1 - 0.8, 13.0, 21.0, 0, FF + 7.2, "paintShelf")
K.point("spotB", QX, 21.5, FF, w=12.0, d=19.0)

# ---------------------------------------------------------------- benches, tools, engine, tyres, drums
B("Timber", -22.8, -4.0, Y1 - 3.6, Y1 - 1.0, FF + 3.3, FF + 3.7, "benchTop")
for x in (-22.4, -13.4, -4.4):
    B("Timber", x - 0.3, x + 0.3, Y1 - 3.4, Y1 - 1.2, FF, FF + 3.3, "benchLeg")
B("Timber", -22.8, -4.0, Y1 - 3.4, Y1 - 1.2, FF + 0.8, FF + 1.0, "benchShelf")
C(-22.8, -4.0, Y1 - 3.6, Y1 - 1.0, 0, FF + 3.7, "bench")
for x in (-19.0, -9.0):
    B("Steel", x - 0.6, x + 0.6, Y1 - 4.2, Y1 - 3.2, FF + 3.7, FF + 4.4, "vise")
    K.cyl("Steel", (x, Y1 - 4.6, FF + 4.1), (x, Y1 - 2.8, FF + 4.1), 0.1, 8, "viseBar")
# tool board on the back wall: the tools hang on nails over painted outlines
B("Timber", -22.5, -4.5, Y1 - 1.05, Y1 - 0.95, FF + 5.0, FF + 10.0, "toolBoard")
for k in range(14):
    x = -21.8 + k * 1.25
    ln = 1.2 + (k % 4) * 0.45
    B("Steel", x - 0.1, x + 0.1, Y1 - 1.15, Y1 - 1.05, FF + 9.4 - ln, FF + 9.4, "tool")
    B("Steel", x - 0.25, x + 0.25, Y1 - 1.15, Y1 - 1.05, FF + 9.4 - ln - 0.3, FF + 9.4 - ln, "toolHead")
# engine block on a stand
EX, EY = -19.0, 34.0
B("Rust", EX - 1.0, EX + 1.0, EY - 1.6, EY + 1.6, FF + 2.2, FF + 4.0, "engineBlock")
B("Steel", EX - 0.8, EX + 0.8, EY - 1.5, EY + 1.5, FF + 4.0, FF + 4.5, "rockerCover")
B("Steel", EX - 0.2, EX + 0.2, EY - 0.2, EY + 0.2, FF + 0.4, FF + 2.2, "standPost")
for a in range(4):
    ang = a * math.pi / 2 + math.pi / 4
    K.cyl("Steel", (EX, EY, FF + 0.4), (EX + 1.6 * math.cos(ang), EY + 1.6 * math.sin(ang), FF + 0.2), 0.12, 6, "standLeg")
C(EX - 1.6, EX + 1.6, EY - 1.6, EY + 1.6, 0, FF + 4.5, "engine")
# tyre stacks
for (tx, ty, n) in ((-21.2, 6.0, 4), (-21.2, 9.6, 3), (20.6, 26.0, 5)):
    for k in range(n):
        K.cyl("Rubber", (tx, ty, FF + k * 0.95), (tx, ty, FF + k * 0.95 + 0.9), 1.6, 18, "tyre")
    C(tx - 1.6, tx + 1.6, ty - 1.6, ty + 1.6, 0, FF + n * 0.95, "tyres")
# oil drums, jerry cans, trolley jack, creeper
for (dx, dy, g) in ((-21.6, 40.0, "Rust"), (-19.3, 41.2, "Green"), (21.2, 41.0, "Rust")):
    K.cyl(g, (dx, dy, FF), (dx, dy, FF + 3.4), 1.05, 16, "drum")
    for z in (FF + 1.1, FF + 2.3):
        K.cyl(g, (dx, dy, z), (dx, dy, z + 0.12), 1.1, 16, "drumHoop")
    C(dx - 1.1, dx + 1.1, dy - 1.1, dy + 1.1, 0, FF + 3.4, "drum")
for (jx, jy) in ((-22.6, 14.0), (-22.6, 15.3)):
    B("Green", jx - 0.35, jx + 0.35, jy - 0.55, jy + 0.55, FF, FF + 1.6, "jerryCan", bev=0.05)
B("Rust", -4.0, -2.6, 9.0, 12.0, FF + 0.2, FF + 0.7, "jackBody")
K.cyl("Steel", (-3.3, 12.0, FF + 0.7), (-3.3, 15.0, FF + 2.6), 0.08, 6, "jackHandle")
for (wx, wy) in ((-3.9, 9.3), (-2.7, 9.3), (-3.9, 11.7), (-2.7, 11.7)):
    K.cyl("Rubber", (wx - 0.1, wy, FF + 0.2), (wx + 0.1, wy, FF + 0.2), 0.2, 8, "jackWheel")
B("Timber", -16.4, -15.2, 18.0, 21.0, FF + 0.35, FF + 0.5, "creeper")

# ---------------------------------------------------------------- the office: timber lower panels, glazing above, back corner
OX0, OX1, OY0, OY1 = 12.0, X1 - 0.6, 37.5, Y1 - 1.0
for (a, b, c0, c1) in ((OX0, OX0 + 0.3, OY0, OY1), (OX0, OX1, OY0, OY0 + 0.3)):
    B("Timber", a, b, c0, c1, FF, FF + 3.6, "officePanel")
    B("Glass", a + (0.12 if b - a < 1 else 0), b - (0.12 if b - a < 1 else 0), c0 + (0.12 if c1 - c0 < 1 else 0), c1 - (0.12 if c1 - c0 < 1 else 0), FF + 3.6, 10.4, "officeGlass")
    B("Timber", a, b, c0, c1, 10.4, 11.0, "officeHead")
C(OX0, OX0 + 0.3, OY0, OY1, 0, 11, "office"); C(OX0 + 3.6, OX1, OY0, OY0 + 0.3, 0, 11, "office")
for y in (OY0, OY0 + 2.6, OY0 + 5.2, OY1):
    B("Timber", OX0 - 0.05, OX0 + 0.35, y - 0.15, y + 0.15, FF, 11.0, "officeMullion")
for x in (OX0, OX0 + 3.6, OX0 + 7.0, OX1):
    B("Timber", x - 0.15, x + 0.15, OY0 - 0.05, OY0 + 0.35, FF, 11.0, "officeMullion")
K.cutter(OX0 + 0.3, OX0 + 3.5, OY0 - 0.5, OY0 + 0.8, FF, 8.5)       # doorway into the office
for o in [o for o in bpy.data.objects if o.name.startswith("officePanel") or o.name.startswith("officeGlass")]:
    K.cut(o, [c for c in bpy.data.objects if c.get("cutter") and c.dimensions.x < 4])
B("Timber", OX0, OX1, OY0, OY1, 11.0, 11.3, "officeRoof")
B("Timber", 17.0, 22.6, 41.0, 43.6, FF + 2.9, FF + 3.3, "desk")
B("Timber", 17.2, 18.0, 41.2, 43.4, FF, FF + 2.9, "deskPedestal"); B("Timber", 21.6, 22.4, 41.2, 43.4, FF, FF + 2.9, "deskPedestal")
B("Steel", 20.4, 22.0, 41.4, 42.8, FF + 3.3, FF + 4.6, "till")
B("Steel", 20.6, 21.8, 41.0, 41.4, FF + 3.3, FF + 3.8, "tillKeys")
B("Green", X1 - 2.0, X1 - 0.7, 39.0, 41.0, FF, FF + 5.2, "filingCabinet")
for z in (FF + 1.3, FF + 2.6, FF + 3.9):
    B("Steel", X1 - 2.05, X1 - 1.95, 39.6, 40.4, z, z + 0.15, "drawerPull")
B("Timber", 18.5, 20.5, 38.8, 40.4, FF + 1.8, FF + 2.1, "chairSeat")
B("Timber", 18.5, 20.5, 38.6, 38.9, FF + 2.1, FF + 4.0, "chairBack")
for (cx, cy) in ((18.7, 39.0), (20.3, 39.0), (18.7, 40.2), (20.3, 40.2)):
    B("Timber", cx - 0.1, cx + 0.1, cy - 0.1, cy + 0.1, FF, FF + 1.8, "chairLeg")
C(17.0, 22.6, 41.0, 43.6, 0, FF + 3.3, "desk"); C(X1 - 2.0, X1 - 0.7, 39.0, 41.0, 0, FF + 5.2, "cabinet")
K.point("desk", 19.6, 39.6, 4.4)
K.add_to("seats", 19.5, 39.6, FF + 2.1, facing="+y")
K.lathe("Enamel", [(1.0, 9.6), (0.8, 10.0), (0.0, 10.4)], (19.5, 41.0, 0.0), 16, "officeShade")
K.cyl("Bulb", (19.5, 41.0, 9.65), (19.5, 41.0, 9.6), 0.7, 12, "officeBulb")
K.add_to("officeLights", 19.5, 41.0, 9.4)

# ---------------------------------------------------------------- a post by the door with the work board (service prompt) and pendant lamps
B("Timber", -14.4, -13.6, 4.0, 4.8, FF, EAVE - 0.9, "post")
B("Timber", -14.4, -13.6, 4.0, 5.4, EAVE - 2.6, EAVE - 0.9, "postBrace")
B("Timber", -13.6, -13.5, 3.9, 5.0, 4.0, 6.2, "workBoard")
C(-14.4, -13.6, 4.0, 4.8, 0, EAVE, "post")
K.point("post", -13.2, 4.4, 5.0)
for (lx, ly) in ((PX, 16.0), (PX, 33.0), (QX, 15.0), (QX, 27.0), (-13.0, Y1 - 3.0), (0.0, 7.0), (14.0, 35.0)):
    K.cyl("Steel", (lx, ly, EAVE - 0.9), (lx, ly, 11.6), 0.05, 6, "pendantCord")
    K.lathe("Enamel", [(1.3, 10.8), (1.1, 11.2), (0.25, 11.6)], (lx, ly, 0.0), 18, "pendantShade")
    K.cyl("Bulb", (lx, ly, 10.85), (lx, ly, 10.8), 0.45, 10, "pendantBulb")
    K.add_to("pendants", lx, ly, 10.6)
K.add_to("pitLight", PX, 25.0, 1.2)

K.point("bay", 0.0, 24.0, FF, w=X1 - X0 - 2.0, d=Y1 - Y0 - 4.0)
K.point("interior", 0.0, (Y0 + Y1) / 2, (FF + RIDGE) / 2, w=X1 - X0 - 1.2, d=Y1 - Y0 - 2.2, h=RIDGE - FF)
K.point("lot", 0.0, 0.0, 0.0, w=X1 - X0, d=Y1 - Y0)

# 2026-10-21 (user: "too small, I can't even get out of my car"): the whole build 1.3x wider and deeper (same heights),
# about the front centre (the door line stays at y 0); markers scale with it, the Ref block stays put
GS = [float(v) for v in os.environ.get("GSCALE", "1.3,1.3,1.0").split(",")]
if GS != [1.0, 1.0, 1.0]:
    from mathutils import Matrix
    M = Matrix.Diagonal((GS[0], GS[1], GS[2], 1.0))
    for g, info in K.GROUPS.items():
        if g == "Ref":
            continue
        for o in info["objs"]:
            if o.name in bpy.context.scene.objects:
                o.matrix_world = M @ o.matrix_world
    def _sc(e):
        for k in ("pos", "min", "max"):
            if isinstance(e.get(k), list) and len(e[k]) == 3:
                e[k] = [e[k][0] * GS[0], e[k][1] * GS[1], e[k][2] * GS[2]]
        for k, i in (("w", 0), ("d", 1), ("h", 2)):
            if isinstance(e.get(k), (int, float)):
                e[k] = e[k] * GS[i]
    for c in K.MARKERS["colliders"]:
        _sc(c)
    for e in K.MARKERS["points"].values():
        _sc(e)
    for lst in K.MARKERS["lists"].values():
        for e in lst:
            _sc(e)

if os.environ.get("ONLY"):
    # re-export just some groups (e.g. ONLY=Steel,Rust after moving the hoist) to swap those MeshParts in place
    keep = set(os.environ["ONLY"].split(","))
    for g, info in K.GROUPS.items():
        if g not in keep and g != "Ref":
            info["objs"] = []
    part = K.merge("GarageOnly")
    print("TRIS", K.tri_count(part))
    print("FBX", K.export("GarageOnly", part))
    sys.exit(0)
objs = K.merge("Garage")
print("TRIS", K.tri_count(objs))
print("FBX", K.export("Garage", objs))
sys.stdout.flush()
if not os.environ.get("SKIP_RENDER"):
    K.render("Garage", {"front34": ((-46, -52, 22), (-2, 14, 9), 30), "inside": ((14, 5, 9), (-12, 32, 5), 18),
                        "paint": ((-6, 8, 9), (12, 30, 4), 18), "office": ((6, 30, 8), (19, 42, 4), 22)}, sun=1.8)
