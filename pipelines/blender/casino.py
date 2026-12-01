# MONARCH casino (new town, MarketRow north side). bkit axes: X across the lot, Y into the lot (street at y < 0), Z up.
# 60 x 40 footprint, one tall gaming hall. Pale limestone, bronze-framed glazing, a drop-off canopy over the steps.
# Inside: burgundy carpet, dark green panelling, coffered ceiling, marble columns, a bar, a cashier cage.
# Game tables / slots / chandeliers are separate props (casino_props.py) placed at the markers.
# run: blender --background --factory-startup --python casino.py   (SKIP_RENDER=1 / VIEWS=a,b)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bkit as K

K.reset()
K.group("Stone", "stone", 4.0, (1.15, 1.1, 1.0))
K.group("StoneDark", "stone", 4.0, (0.5, 0.48, 0.45))
K.group("Bronze", "brushed", 2.0, (0.32, 0.22, 0.12), metal=1.0)
K.group("Glass", None, 4.0, (0.05, 0.06, 0.065), rough=0.05, alpha=0.35)
K.group("Carpet", "carpet", 6.0)
K.group("Panel", "paint", 2.0, (0.03, 0.07, 0.05))
K.group("WallUpper", "plaster", 8.0, (0.18, 0.15, 0.12))
K.group("Ceiling", "plaster", 8.0, (0.22, 0.2, 0.17))
K.group("Brass", "brushed", 2.0, (0.75, 0.55, 0.26), metal=1.0)
K.group("Marble", "marble", 4.0, (0.85, 0.85, 0.83))
K.group("MarbleDark", "marble", 4.0, (0.12, 0.12, 0.12))
K.group("Walnut", "walnut", 6.0, (0.7, 0.55, 0.45))
K.group("Felt", "felt", 8.0)
K.group("Bottle", None, 4.0, (0.3, 0.2, 0.1), alpha=0.75)
K.group("Led", None, 4.0, (1.0, 0.85, 0.6), emit=(1.0, 0.8, 0.55))
K.group("Runner", "canvas", 2.0, (0.25, 0.03, 0.04))

X0, X1, Y0, Y1, T = -30.0, 30.0, 0.0, 40.0, 1.4
FF, CEIL, TOP = 1.5, 19.0, 25.0
EX0, EX1 = -7.0, 7.0                     # entrance bay


def B(g, x0, x1, y0, y1, z0, z1, n="b", bev=0.0):
    return K.box(g, min(x0, x1), max(x0, x1), min(y0, y1), max(y0, y1), z0, z1, n, bevel=bev)


# ================================================================ podium, steps, floor
B("StoneDark", X0 - 0.3, X1 + 0.3, Y0 - 0.3, Y1 + 0.3, 0.0, FF, "podium")
for k in range(3):                        # three wide steps up to the doors
    B("StoneDark", EX0 - 6 + k * 0.8, EX1 + 6 - k * 0.8, -3.6 + k * 1.1, Y0 - 0.3, 0.0, (k + 1) * FF / 3, "step", bev=0.03)
B("Runner", EX0 + 1.5, EX1 - 1.5, -3.7, Y0, FF + 0.02, FF + 0.06, "runnerOut")
K.collider(X0, X1, Y0, Y1, -0.5, FF, "podium")
for k in range(3):
    K.collider(EX0 - 6 + k * 0.8, EX1 + 6 - k * 0.8, -3.6 + k * 1.1, Y0, 0, (k + 1) * FF / 3, "step")
B("Carpet", X0 + T, X1 - T, Y0 + T, Y1 - T, FF, FF + 0.06, "carpet")

# ================================================================ shell
# side + back walls (limestone outside, panelling / dark plaster inside)
B("Stone", X0, X0 + T, Y0 + T, Y1, FF, TOP, "wallW")
B("Stone", X1 - T, X1, Y0 + T, Y1, FF, TOP, "wallE")
B("Stone", X0 + T, X1 - T, Y1 - T, Y1, FF, TOP, "wallB")
K.collider(X0, X0 + T, Y0, Y1, 0, TOP, "wallW"); K.collider(X1 - T, X1, Y0, Y1, 0, TOP, "wallE"); K.collider(X0, X1, Y1 - T, Y1, 0, TOP, "wallB")
# front: limestone piers between five tall bronze-framed glazed bays; the middle bay is the entrance
bays = [(-28.6, -18.0), (-15.0, -9.5), (EX0, EX1), (9.5, 15.0), (18.0, 28.6)]
piers = [(-30.0, -28.6), (-18.0, -15.0), (-9.5, EX0), (EX1, 9.5), (15.0, 18.0), (28.6, 30.0)]
for a, b in piers:
    B("Stone", a, b, Y0, Y0 + T, FF, TOP, "pier")
    B("Stone", a - 0.15, b + 0.15, Y0 - 0.2, Y0 + T, FF, FF + 1.2, "pierBase", bev=0.04)
    K.collider(a, b, Y0, Y0 + T, 0, TOP, "pier")
B("Stone", X0, X1, Y0, Y0 + T, 16.0, TOP, "frieze")
K.collider(X0, X1, Y0, Y0 + T, 16.0, TOP, "frieze")
for a, b in bays:
    door = (a, b) == (EX0, EX1)
    B("Bronze", a, b, Y0 + 0.5, Y0 + 0.9, 15.6, 16.0, "bayHead")
    B("Bronze", a, a + 0.25, Y0 + 0.5, Y0 + 0.9, FF, 15.6, "bayJamb")
    B("Bronze", b - 0.25, b, Y0 + 0.5, Y0 + 0.9, FF, 15.6, "bayJamb")
    B("Bronze", a, b, Y0 + 0.5, Y0 + 0.9, 11.0, 11.3, "transom")
    B("Glass", a + 0.25, b - 0.25, Y0 + 0.66, Y0 + 0.74, 11.3, 15.6, "transomGlass")
    n = max(2, round((b - a) / 3.2))
    for k in range(1, n):
        x = a + (b - a) * k / n
        B("Bronze", x - 0.08, x + 0.08, Y0 + 0.55, Y0 + 0.85, FF if not door else 11.0, 15.6, "mullion")
    if door:
        # doors pinned open: glass leaves folded back against the reveals
        for x0, x1 in ((a + 0.3, a + 0.45), (b - 0.45, b - 0.3)):
            B("Glass", x0, x1, Y0 + 0.9, Y0 + 3.6, FF + 0.1, 10.8, "leaf")
            B("Bronze", x0 - 0.04, x1 + 0.04, Y0 + 0.9, Y0 + 3.6, 10.6, 10.85, "leafRail")
        B("Runner", a + 1.5, b - 1.5, Y0 - 0.1, Y0 + 10.0, FF + 0.06, FF + 0.1, "runnerIn")
    else:
        B("Bronze", a, b, Y0 + 0.5, Y0 + 0.9, FF, FF + 0.8, "sill")
        B("Glass", a + 0.25, b - 0.25, Y0 + 0.66, Y0 + 0.74, FF + 0.8, 11.0, "glass")
        K.collider(a, b, Y0, Y0 + T, 0, 11.0, "glazing")
# facade articulation: piers carried up as projecting pilasters, moulded bands framing the frieze
for a, b in piers:
    B("Stone", a + 0.1, b - 0.1, Y0 - 0.4, Y0, FF + 1.2, TOP - 0.3, "pilaster")
    B("Stone", a - 0.05, b + 0.05, Y0 - 0.55, Y0, TOP - 1.1, TOP - 0.3, "pilasterCap", bev=0.04)
for z0, z1 in ((16.0, 16.5), (23.3, 23.7)):
    B("Stone", X0 - 0.2, X1 + 0.2, Y0 - 0.3, Y0 + 0.1, z0, z1, "band", bev=0.04)
for (a, b) in ((-28.6, -18.0), (-15.0, -9.5), (9.5, 15.0), (18.0, 28.6)):
    B("StoneDark", a + 0.6, b - 0.6, Y0 - 0.06, Y0 + 0.1, 17.6, 22.6, "friezePanel")
# side walls: pilasters every 8 studs
for x, s in ((X0, -1), (X1, 1)):
    for y in (8.0, 16.0, 24.0, 32.0):
        B("Stone", x + (0 if s < 0 else -0.0) - (0.4 if s < 0 else 0), x + (0.4 if s > 0 else 0), y - 0.7, y + 0.7, FF + 0.4, TOP - 0.3, "sidePilaster")
# cornice + parapet
B("Stone", X0 - 0.6, X1 + 0.6, Y0 - 0.6, Y1 + 0.6, TOP, TOP + 0.6, "cornice", bev=0.08)
B("Stone", X0 - 0.3, X1 + 0.3, Y0 - 0.3, Y1 + 0.3, TOP + 0.6, TOP + 1.6, "parapet")
B("Felt", X0 + 0.5, X1 - 0.5, Y0 + 0.5, Y1 - 0.5, TOP + 0.4, TOP + 0.62, "roof")
B("StoneDark", X0 + 1, X1 - 1, Y0 - 0.25, Y0 + 0.2, 17.0, 17.15, "stringCourse")
K.point("sign", 0.0, Y0 - 0.06, 20.5, w=30.0, h=4.0)
# drop-off canopy over the steps, bronze edge, warm downlights
B("Bronze", -13.0, 13.0, -10.0, Y0, 13.2, 14.4, "canopy")
B("Walnut", -12.7, 12.7, -9.7, Y0, 13.1, 13.2, "canopySoffit")
for x in (-12.4, 12.4):
    B("Bronze", x - 0.25, x + 0.25, -9.75, -9.25, 0.0, 13.2, "canopyPost")
    K.collider(x - 0.25, x + 0.25, -9.75, -9.25, 0, 13.2, "canopyPost")
for x in (-9.0, -3.0, 3.0, 9.0):
    for y in (-7.0, -3.0):
        K.cyl("Led", (x, y, 13.05), (x, y, 13.1), 0.35, segs=16, name="dl")
        K.add_to("canopyLights", x, y, 13.0)
# uplights washing the facade
for a, b in piers[1:-1]:
    K.add_to("uplights", (a + b) / 2, Y0 - 0.8, FF + 0.2)

# ================================================================ interior
IX0, IX1, IY0, IY1 = X0 + T, X1 - T, Y0 + T, Y1 - T
WAIN = FF + 4.5
for (a, b, c, d) in ((IX0, IX0 + 0.12, IY0, IY1), (IX1 - 0.12, IX1, IY0, IY1), (IX0, IX1, IY1 - 0.12, IY1)):
    B("Panel", a, b, c, d, FF, WAIN, "wainscot")
    B("WallUpper", a, b, c, d, WAIN, CEIL, "wallUpper")
    B("Brass", a - 0.02, b + 0.02, c - 0.02 if c != IY1 - 0.12 else c - 0.02, d + 0.02 if d != IY1 else d, WAIN, WAIN + 0.12, "chairRail")
# front inside face above the doors
B("WallUpper", IX0, IX1, IY0, IY0 + 0.12, 16.0, CEIL, "wallFront")
# coffered ceiling: flat ceiling + a grid of deep beams with brass edges
B("Ceiling", IX0, IX1, IY0, IY1, CEIL, CEIL + 0.3, "ceiling")
K.collider(X0, X1, Y0, Y1, CEIL, CEIL + 1, "ceiling")
for x in [IX0 + k * (IX1 - IX0) / 6 for k in range(1, 6)]:
    B("Ceiling", x - 0.45, x + 0.45, IY0, IY1, CEIL - 1.0, CEIL, "beamX")
    B("Brass", x - 0.47, x + 0.47, IY0, IY1, CEIL - 1.05, CEIL - 0.98, "beamTrim")
for y in [IY0 + k * (IY1 - IY0) / 4 for k in range(1, 4)]:
    B("Ceiling", IX0, IX1, y - 0.45, y + 0.45, CEIL - 1.0, CEIL, "beamY")
    B("Brass", IX0, IX1, y - 0.47, y + 0.47, CEIL - 1.06, CEIL - 0.99, "beamTrimY")
# marble columns (two rows)
for x in (-12.0, 12.0):
    for y in (13.0, 26.0):
        K.cyl("Marble", (x, y, FF), (x, y, CEIL - 1.0), 1.0, segs=28, name="column")
        K.cyl("Brass", (x, y, FF), (x, y, FF + 0.6), 1.2, segs=28, name="columnBase")
        K.cyl("Brass", (x, y, CEIL - 1.6), (x, y, CEIL - 1.0), 1.25, segs=28, name="columnCap")
        K.collider(x - 1.2, x + 1.2, y - 1.2, y + 1.2, 0, CEIL, "column")
# bar along the back wall
BX0, BX1, BY0, BY1 = 4.0, 24.0, IY1 - 7.0, IY1 - 5.0
B("Walnut", BX0, BX1, BY0, BY1, FF, FF + 3.6, "barFront", bev=0.05)
B("MarbleDark", BX0 - 0.3, BX1 + 0.3, BY0 - 0.4, BY1 + 0.2, FF + 3.6, FF + 3.85, "barTop", bev=0.04)
B("Brass", BX0, BX1, BY0 - 0.25, BY0 - 0.15, FF + 0.4, FF + 0.55, "footRail")
K.collider(BX0 - 0.3, BX1 + 0.3, BY0 - 0.4, BY1 + 0.2, 0, FF + 3.85, "bar")
B("Walnut", BX0, BX1, IY1 - 1.6, IY1 - 0.12, FF, FF + 3.4, "backBar")
B("MarbleDark", BX0, BX1, IY1 - 1.7, IY1 - 0.12, FF + 3.4, FF + 3.6, "backBarTop")
for z in (FF + 5.2, FF + 7.0, FF + 8.8):
    B("Walnut", BX0, BX1, IY1 - 0.9, IY1 - 0.12, z - 0.12, z, "shelf")
    B("Led", BX0, BX1, IY1 - 0.5, IY1 - 0.3, z - 0.15, z - 0.12, "shelfLed")
    for k in range(int((BX1 - BX0) / 0.7)):
        x = BX0 + 0.4 + k * 0.7
        K.cyl("Bottle", (x, IY1 - 0.5, z), (x, IY1 - 0.5, z + 0.85 + 0.25 * (k % 3)), 0.17, segs=10, name="bottle")
K.collider(BX0, BX1, IY1 - 1.7, IY1, 0, FF + 3.6, "backBar")
for x in [BX0 + 1.5 + k * 2.6 for k in range(8)]:
    K.add_to("barStools", x, BY0 - 1.6, FF)
# cashier cage on the east wall: marble counter with a brass grille
CY0, CY1 = 6.0, 16.0
B("Walnut", IX1 - 4.0, IX1 - 0.12, CY0, CY1, FF, FF + 3.8, "cageCounter")
B("MarbleDark", IX1 - 4.2, IX1 - 0.12, CY0 - 0.2, CY1 + 0.2, FF + 3.8, FF + 4.0, "cageTop")
for y in [CY0 + k * 0.5 for k in range(int((CY1 - CY0) / 0.5) + 1)]:
    K.cyl("Brass", (IX1 - 4.05, y, FF + 4.0), (IX1 - 4.05, y, FF + 9.5), 0.04, segs=6, name="grille")
B("Brass", IX1 - 4.15, IX1 - 3.95, CY0, CY1, FF + 9.5, FF + 9.8, "grilleHead")
K.collider(IX1 - 4.2, IX1, CY0 - 0.2, CY1 + 0.2, 0, FF + 9.8, "cage")
K.point("cashier", IX1 - 4.3, (CY0 + CY1) / 2, FF)
# wall sconces between bays inside
for y in (8.0, 17.0, 25.0, 33.0):
    K.add_to("sconces", IX0 + 0.3, y, FF + 7.5, facing="+x")
# markers: slots along the west wall, tables on the floor, chandeliers over the tables
for y in [6.0 + k * 3.2 for k in range(10)]:
    K.add_to("slots", IX0 + 2.4, y, FF, facing="-x")
K.add_to("roulette", 0.0, 12.0, FF)
K.add_to("roulette", 0.0, 26.0, FF)
K.add_to("blackjack", 17.0, 22.5, FF)
K.add_to("blackjack", -17.0, 30.0, FF, rot=90)
for x, y in ((0.0, 12.0), (0.0, 26.0), (-15.0, 19.5), (15.0, 19.5)):
    K.add_to("chandeliers", x, y, CEIL - 1.0)
K.point("interior", 0.0, (IY0 + IY1) / 2, (FF + CEIL) / 2, w=IX1 - IX0, d=IY1 - IY0, h=CEIL - FF)
K.point("lot", 0.0, 0.0, 0.0, w=X1 - X0, d=Y1 - Y0)

objs = K.merge("Casino")
print("TRIS", K.tri_count(objs))
print("FBX", K.export("Casino", objs))
sys.stdout.flush()
VIEWS = os.environ.get("VIEWS")
if not os.environ.get("SKIP_RENDER"):
    K.render("Casino", {k: v for k, v in {
        "front34": ((-58, -52, 26), (0, 12, 10), 26),
        "interior": ((-20, 4, 9), (14, 34, 6), 18),
    }.items() if not VIEWS or k in VIEWS.split(",")}, sun=1.8)
