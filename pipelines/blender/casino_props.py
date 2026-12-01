# MONARCH casino props, each in its own frame at the origin (studs, Z up, -Y = the side the player stands on):
#   Slot*   upright slot cabinet; the player sits at y < 0 facing +y
#   Rou*    roulette table (long axis X); the wheel rotor (RouRotor / pockets) is separate so Roblox can spin it
#   Bj*     half-moon blackjack table, players on the curved side (y < 0), dealer at y > 0
#   Chand*  brass ring chandelier, origin = ceiling point
# A "Ref" cube marks the shared origin.
# run: blender --background --factory-startup --python casino_props.py
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Matrix, Vector
import bkit as K

K.reset()
K.group("Ref", None, 4.0, (1, 0, 1))
K.group("SlotBody", "paint", 1.0, (0.02, 0.02, 0.024))
K.group("SlotTrim", "brushed", 1.0, (0.75, 0.55, 0.26), metal=1.0)
K.group("SlotScreen", None, 4.0, (0.01, 0.012, 0.015), rough=0.15)
K.group("SlotButton", None, 4.0, (0.85, 0.7, 0.4), emit=(0.9, 0.7, 0.4))
K.group("SlotStool", "canvas", 1.0, (0.18, 0.03, 0.04))
K.group("SlotStoolBase", "brushed", 1.0, (0.08, 0.08, 0.085), metal=1.0)
K.group("RouFelt", "canvas", 1.2, (0.03, 0.14, 0.07))
K.group("RouWood", "walnut", 6.0, (0.6, 0.45, 0.38))
K.group("RouLeather", "canvas", 1.0, (0.05, 0.03, 0.025))
K.group("RouBowl", "walnut", 3.0, (0.45, 0.32, 0.25))
K.group("RouRotor", "brushed", 1.0, (0.7, 0.52, 0.24), metal=1.0)
K.group("RouPocketRed", None, 4.0, (0.42, 0.03, 0.04), rough=0.4)
K.group("RouPocketBlack", None, 4.0, (0.02, 0.02, 0.02), rough=0.4)
K.group("RouPocketGreen", None, 4.0, (0.02, 0.25, 0.08), rough=0.4)
K.group("BjFelt", "canvas", 1.2, (0.03, 0.14, 0.07))
K.group("BjWood", "walnut", 6.0, (0.6, 0.45, 0.38))
K.group("BjLeather", "canvas", 1.0, (0.05, 0.03, 0.025))
K.group("BjChrome", "brushed", 1.0, (0.55, 0.56, 0.58), metal=1.0)
K.group("ChandBrass", "brushed", 1.0, (0.75, 0.55, 0.26), metal=1.0)
K.group("ChandGlass", None, 4.0, (0.95, 0.92, 0.86), alpha=0.5)
K.group("ChandBulb", None, 4.0, (1.0, 0.85, 0.6), emit=(1.0, 0.8, 0.55))

K.box("Ref", -0.03, 0.03, -0.03, 0.03, -0.03, 0.03, "ref")


def xf(ob, m):
    ob.matrix_world = m @ ob.matrix_world
    return ob


def torus(grp, R, r, segR=24, segr=8, name="torus"):
    bm = bmesh.new()
    rings = []
    for i in range(segR):
        a = 2 * math.pi * i / segR
        ring = []
        for j in range(segr):
            b = 2 * math.pi * j / segr
            ring.append(bm.verts.new(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b))))
        rings.append(ring)
    for i in range(segR):
        for j in range(segr):
            i2, j2 = (i + 1) % segR, (j + 1) % segr
            bm.faces.new((rings[i][j], rings[i2][j], rings[i2][j2], rings[i][j2]))
    return K._link(name, bm, grp)


# ================================================================ slot machine (cabinet 2.6 wide, player at y < 0)
W, D = 2.6, 2.4
K.box("SlotBody", -W / 2, W / 2, -D / 2, D / 2, 0.0, 3.0, "base", bevel=0.05)
K.box("SlotTrim", -W / 2 - 0.02, W / 2 + 0.02, -D / 2 - 0.02, D / 2 + 0.02, 0.0, 0.18, "kick")
# sloped button deck
K.prism_yz("SlotBody", [(-D / 2 - 0.35, 3.0), (-D / 2 + 0.6, 3.0), (-D / 2 + 0.6, 3.55), (-D / 2 - 0.35, 3.2)], -W / 2, W / 2, "deck", bevel=0.03)
for i, x in enumerate((-0.8, -0.4, 0.0, 0.4)):
    K.box("SlotButton", x - 0.14, x + 0.14, -D / 2 - 0.1, -D / 2 + 0.12, 3.22 + 0.02, 3.3 + 0.02, "btn")
K.box("SlotButton", 0.62, 1.05, -D / 2 - 0.12, -D / 2 + 0.2, 3.24, 3.36, "spinBtn")
# main screen housing, tilted back
hous = K.box("SlotBody", -W / 2, W / 2, -0.25, 0.35, 0.0, 2.6, "housing", bevel=0.04)
xf(hous, Matrix.Translation((0, -D / 2 + 0.75, 3.55)) @ Matrix.Rotation(math.radians(-10), 4, "X"))
scr = K.box("SlotScreen", -0.95, 0.95, -0.27, -0.24, 0.35, 2.25, "screen")
xf(scr, Matrix.Translation((0, -D / 2 + 0.75, 3.55)) @ Matrix.Rotation(math.radians(-10), 4, "X"))
bez = K.box("SlotTrim", -1.02, 1.02, -0.26, -0.22, 0.28, 2.32, "bezel")
xf(bez, Matrix.Translation((0, -D / 2 + 0.75, 3.55)) @ Matrix.Rotation(math.radians(-10), 4, "X"))
K.point("slotScreen", 0.0, -D / 2 + 0.75 - 0.27 - 1.3 * math.sin(math.radians(10)) * 0.0, 3.55 + 1.3, w=1.9, h=1.9, tilt=-10)
# topper box + crown trim
K.box("SlotBody", -W / 2, W / 2, -0.3, 0.6, 6.15, 7.3, "topper", bevel=0.05)
K.box("SlotScreen", -1.1, 1.1, -0.32, -0.29, 6.3, 7.15, "topScreen")
K.box("SlotTrim", -W / 2 - 0.03, W / 2 + 0.03, -0.33, 0.63, 7.3, 7.42, "crown")
K.point("slotTop", 0.0, -0.32, 6.725, w=2.2, h=0.85)
K.box("SlotTrim", -W / 2 - 0.02, W / 2 + 0.02, -D / 2 - 0.37, -D / 2 - 0.33, 3.0, 3.22, "deckEdge")
# stool
K.cyl("SlotStoolBase", (0, -D / 2 - 1.6, 0.0), (0, -D / 2 - 1.6, 0.08), 0.75, segs=24, name="stoolFoot")
K.cyl("SlotStoolBase", (0, -D / 2 - 1.6, 0.08), (0, -D / 2 - 1.6, 2.4), 0.14, segs=16, name="stoolPost")
K.cyl("SlotStool", (0, -D / 2 - 1.6, 2.4), (0, -D / 2 - 1.6, 2.75), 0.75, segs=28, name="stoolSeat")
K.lathe("SlotStool", [(0.75, 2.75), (0.68, 2.83), (0.0, 2.86)], (0, -D / 2 - 1.6, 0), segs=28, name="stoolTop")
K.box("SlotStoolBase", -0.5, 0.5, -D / 2 - 1.66, -D / 2 - 1.54, 1.1, 1.18, "footRest")
K.point("slotSeat", 0.0, -D / 2 - 1.6, 2.86)

# ================================================================ roulette table (long axis X; players along y < 0 and the far end)
RX0, RX1, RY0, RY1, RH = -4.6, 4.6, -2.3, 2.3, 3.1
K.box("RouWood", RX0 + 0.3, RX1 - 0.3, RY0 + 0.3, RY1 - 0.3, 0.0, RH - 0.5, "pedestal", bevel=0.06)
K.box("RouWood", RX0, RX1, RY0, RY1, RH - 0.5, RH - 0.12, "apron", bevel=0.05)
K.box("RouFelt", RX0 + 0.35, RX1 - 0.35, RY0 + 0.35, RY1 - 0.35, RH - 0.12, RH - 0.06, "felt")
for (a, b, c, d) in ((RX0, RX1, RY0, RY0 + 0.38), (RX0, RX1, RY1 - 0.38, RY1), (RX0, RX0 + 0.38, RY0 + 0.38, RY1 - 0.38), (RX1 - 0.38, RX1, RY0 + 0.38, RY1 - 0.38)):
    K.box("RouLeather", a, b, c, d, RH - 0.12, RH + 0.12, "rail", bevel=0.08)
# wheel at the +X end: wooden bowl, brass rotor with pockets (rotor parts separate for spinning)
WX, WY, WZ = RX1 - 2.1, 0.0, RH - 0.06
K.lathe("RouBowl", [(1.55, 0.0), (1.6, 0.25), (1.45, 0.3), (1.2, 0.18), (1.12, 0.1)], (WX, WY, WZ), segs=48, name="bowl")
K.lathe("RouRotor", [(1.1, 0.1), (0.95, 0.12), (0.62, 0.2), (0.25, 0.32), (0.12, 0.5), (0.04, 0.62), (0.0, 0.64)], (WX, WY, WZ), segs=48, name="rotor")
order_red = {1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36}
wheel = [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26]
for i, num in enumerate(wheel):
    a = 2 * math.pi * i / 37
    grp = "RouPocketGreen" if num == 0 else ("RouPocketRed" if num in order_red else "RouPocketBlack")
    ob = K.prism_xy(grp, [(0.98, -0.075), (1.1, -0.085), (1.1, 0.085), (0.98, 0.075)], WZ + 0.1, WZ + 0.14, "pocket")
    xf(ob, Matrix.Translation((WX, WY, 0)) @ Matrix.Rotation(a, 4, "Z"))
K.point("rouWheel", WX, WY, WZ)
K.point("rouLayout", -1.5, 0.0, RH - 0.05, w=5.2, h=3.2)
for x in (-3.4, -1.6, 0.2):
    K.add_to("rouSeats", x, RY0 - 1.3, 0.0)

# ================================================================ blackjack table (half moon, dealer at y > 0)
BR = 3.6
pts = [(BR * math.cos(math.radians(a)), -BR * math.sin(math.radians(a)) * 0.78 + 0.6) for a in range(0, 181, 10)]
K.prism_xy("BjWood", [(x * 0.9, y * 0.9 + 0.06) for x, y in pts], 0.0, 2.6, "bjBase", bevel=0.05)
K.prism_xy("BjFelt", pts, 2.6, 2.95, "bjTop")
K.prism_xy("BjWood", [(x * 1.03, y * 1.03 - 0.02) for x, y in pts], 2.5, 2.62, "bjApron")
rail = []
for a in range(0, 181, 6):
    rail.append((BR * 1.02 * math.cos(math.radians(a)), -BR * 1.02 * math.sin(math.radians(a)) * 0.78 + 0.6))
for p, q in zip(rail, rail[1:]):
    K.cyl("BjLeather", (p[0], p[1], 3.0), (q[0], q[1], 3.0), 0.2, segs=10, name="bjRail")
K.box("BjChrome", -1.2, 1.2, 0.2, 0.7, 2.95, 3.08, "chipTray")
K.box("BjWood", 1.6, 2.3, 0.15, 0.75, 2.95, 3.45, "shoe", bevel=0.04)
for a in (25, 60, 90, 120, 155):
    K.add_to("bjSeats", 4.9 * math.cos(math.radians(a)), -4.9 * math.sin(math.radians(a)) * 0.78 + 0.6, 0.0, ang=a)
K.point("bjDealer", 0.0, 1.6, 0.0)

# ================================================================ chandelier (origin = ceiling, hangs 3.4)
K.cyl("ChandBrass", (0, 0, -0.1), (0, 0, 0.0), 0.5, segs=24, name="canopy")
K.cyl("ChandBrass", (0, 0, -2.6), (0, 0, -0.1), 0.05, segs=8, name="rod")
r1 = torus("ChandBrass", 2.0, 0.07, 48, 8, "ring")
xf(r1, Matrix.Translation((0, 0, -2.9)))
r2 = torus("ChandBrass", 1.2, 0.05, 36, 8, "ring2")
xf(r2, Matrix.Translation((0, 0, -3.3)))
for k in range(6):
    a = 2 * math.pi * k / 6
    K.cyl("ChandBrass", (0, 0, -2.6), (2.0 * math.cos(a), 2.0 * math.sin(a), -2.9), 0.03, segs=6, name="spoke")
for k in range(12):
    a = 2 * math.pi * k / 12
    x, y = 2.0 * math.cos(a), 2.0 * math.sin(a)
    K.sphere("ChandGlass", (x, y, -3.25), 0.26, segs=12, name="globe")
    K.sphere("ChandBulb", (x, y, -3.25), 0.11, segs=8, name="bulb")
    K.cyl("ChandBrass", (x, y, -2.95), (x, y, -3.02), 0.06, segs=8, name="cup")
K.point("chandLight", 0, 0, -3.1)

objs = K.merge("Cas")
print("TRIS", K.tri_count(objs))
print("FBX", K.export("Cas", objs))
sys.stdout.flush()
if not os.environ.get("SKIP_RENDER"):
    offs = {"Slot": (-9.0, 0, 0), "Rou": (0, 0, 0), "Bj": (9.0, 0, 0), "Chand": (0, 6, 11)}
    for o in objs:
        for k, v in offs.items():
            if o.name.startswith("Cas_" + k):
                o.location = v
    K.render("Cas", {"set": ((0, -22, 9), (0, 0, 3), 32)}, sun=2.2, world_strength=0.9)
