# AUREUM (new town, MarketRow north side): jeweller + leather goods. bkit axes (X across, Y into the lot, Z up).
# 30 x 24 single storey: warm travertine, black steel shopfront, bronze trim. Inside: walnut wall cabinets
# (cases on lit shelves), glass-topped counters with velvet busts for the chains, a velvet bench, a mirror.
# Display markers ("chains", "cases") are where Roblox puts the items + their buy prompts.
# run: blender --background --factory-startup --python aureum.py
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bkit as K

K.reset()
K.group("Travertine", "stone", 4.0, (1.0, 0.96, 0.88))
K.group("Joint", None, 4.0, (0.16, 0.15, 0.13), rough=0.9)
K.group("Steel", "paint", 2.0, (0.02, 0.02, 0.022))
K.group("Bronze", "brushed", 2.0, (0.32, 0.22, 0.12), metal=1.0)
K.group("Glass", None, 4.0, (0.05, 0.06, 0.065), rough=0.05, alpha=0.3)
K.group("Floor", "marble", 4.0, (0.75, 0.73, 0.7))
K.group("Walnut", "walnut", 6.0, (0.6, 0.45, 0.38))
K.group("Velvet", "canvas", 0.8, (0.05, 0.06, 0.05))
K.group("Plaster", "plaster", 8.0, (0.55, 0.5, 0.45))
K.group("Led", None, 4.0, (1.0, 0.88, 0.7), emit=(1.0, 0.85, 0.65))
K.group("Mirror", None, 4.0, (0.6, 0.62, 0.64), metal=1.0, rough=0.02)
K.group("Felt", "felt", 8.0)

X0, X1, Y0, Y1, T = -15.0, 15.0, 0.0, 24.0, 1.0
FF, CEIL, TOP = 0.8, 12.5, 15.0


def B(g, x0, x1, y0, y1, z0, z1, n="b", bev=0.0):
    return K.box(g, min(x0, x1), max(x0, x1), min(y0, y1), max(y0, y1), z0, z1, n, bevel=bev)


B("Travertine", X0 - 0.2, X1 + 0.2, Y0 - 0.2, Y1 + 0.2, 0.0, FF, "plinth")
B("Travertine", -3.5, 3.5, -1.6, Y0, 0.0, FF * 0.5, "step", bev=0.03)
K.collider(X0, X1, Y0, Y1, -0.5, FF, "floor")
B("Floor", X0 + T, X1 - T, Y0 + T, Y1 - T, FF, FF + 0.05, "floor")
# walls
B("Travertine", X0, X0 + T, Y0 + T, Y1, FF, TOP, "wallW")
B("Travertine", X1 - T, X1, Y0 + T, Y1, FF, TOP, "wallE")
B("Travertine", X0 + T, X1 - T, Y1 - T, Y1, FF, TOP, "wallB")
K.collider(X0, X0 + T, Y0, Y1, 0, TOP, "w"); K.collider(X1 - T, X1, Y0, Y1, 0, TOP, "e"); K.collider(X0, X1, Y1 - T, Y1, 0, TOP, "b")
# front: travertine end piers, black steel shopfront with two display windows and a central door bay
for a, b in ((X0, X0 + 2.4), (X1 - 2.4, X1)):
    B("Travertine", a, b, Y0, Y0 + T, FF, TOP, "pier")
    K.collider(a, b, Y0, Y0 + T, 0, TOP, "pier")
B("Travertine", X0, X1, Y0, Y0 + T, 11.0, TOP, "fascia")
K.collider(X0, X1, Y0, Y0 + T, 11.0, TOP, "fascia")
K.point("sign", 0.0, Y0 - 0.06, 13.0, w=14.0, h=2.0)
B("Bronze", X0 - 0.2, X1 + 0.2, Y0 - 0.25, Y0 + 0.2, 10.8, 11.05, "bronzeBand")
B("Travertine", X0 - 0.35, X1 + 0.35, Y0 - 0.35, Y1 + 0.35, TOP, TOP + 0.5, "coping", bev=0.05)
B("Felt", X0 + 0.5, X1 - 0.5, Y0 + 0.5, Y1 - 0.5, TOP - 0.2, TOP + 0.05, "roof")
SX0, SX1 = X0 + 2.4, X1 - 2.4
DX0, DX1 = -2.6, 2.6
B("Steel", SX0, SX1, Y0 + 0.3, Y0 + 0.75, 10.4, 10.8, "head")
for x in (SX0, DX0 - 0.2, DX1 + 0.2, SX1):
    B("Steel", x - 0.2, x + 0.2, Y0 + 0.3, Y0 + 0.75, FF, 10.4, "post")
for a, b in ((SX0 + 0.2, DX0 - 0.4), (DX1 + 0.4, SX1 - 0.2)):
    B("Steel", a, b, Y0 + 0.3, Y0 + 0.75, FF, FF + 1.6, "stallriser")
    B("Glass", a, b, Y0 + 0.5, Y0 + 0.56, FF + 1.6, 10.4, "window")
    B("Steel", a, b, Y0 + 0.3, Y0 + 0.75, FF + 1.6, FF + 1.75, "sill")
    K.collider(a, b, Y0, Y0 + 1, 0, 10.4, "window")
    # window display plinths with a single case/chain each
    B("Velvet", (a + b) / 2 - 1.4, (a + b) / 2 + 1.4, Y0 + 1.2, Y0 + 3.4, FF, FF + 2.2, "windowPlinth", bev=0.05)
    K.collider((a + b) / 2 - 1.4, (a + b) / 2 + 1.4, Y0 + 1.2, Y0 + 3.4, 0, FF + 2.2, "windowPlinth")
# travertine panel joints on the fascia, piers and side walls (large-format cladding)
for z in (12.3, 13.7):
    B("Joint", X0 - 0.02, X1 + 0.02, Y0 - 0.03, Y0 + 0.02, z, z + 0.06, "jointH")
for x in (-9.0, -3.0, 3.0, 9.0):
    B("Joint", x, x + 0.06, Y0 - 0.03, Y0 + 0.02, 11.05, TOP, "jointV")
for xw, s in ((X0, -1), (X1, 1)):
    for z in (4.0, 7.5, 11.0):
        B("Joint", xw + (s * 0.02 if s > 0 else -0.02) - (0.0 if s > 0 else 0.0) - (0.03 if s < 0 else 0), xw + (0.03 if s > 0 else 0.02), Y0, Y1, z, z + 0.06, "sideJointH")
    for y in (6.0, 12.0, 18.0):
        B("Joint", xw - (0.03 if s < 0 else -0.0), xw + (0.03 if s > 0 else 0.0), y, y + 0.06, FF, TOP, "sideJointV")
# slim black steel canopy over the shopfront
B("Steel", SX0 - 0.6, SX1 + 0.6, Y0 - 3.4, Y0 + 0.3, 10.95, 11.3, "canopy")
B("Led", SX0 - 0.3, SX1 + 0.3, Y0 - 3.1, Y0 - 2.9, 10.9, 10.95, "canopyLed")
for x in (-9.0, -3.0, 3.0, 9.0):
    K.add_to("canopyLights", x, Y0 - 1.8, 10.9)
# door bay: glass doors pinned open, transom
B("Steel", DX0, DX1, Y0 + 0.3, Y0 + 0.75, 8.6, 8.8, "doorHead")
B("Glass", DX0, DX1, Y0 + 0.5, Y0 + 0.56, 8.8, 10.4, "transom")
for x0, x1 in ((DX0 + 0.05, DX0 + 0.15), (DX1 - 0.15, DX1 - 0.05)):
    B("Glass", x0, x1, Y0 + 0.75, Y0 + 3.2, FF + 0.05, 8.5, "doorLeaf")
    B("Bronze", x0 - 0.03, x1 + 0.03, Y0 + 2.6, Y0 + 2.75, FF + 3.0, FF + 5.0, "pull")
K.collider(DX0, DX1, Y0, Y0 + 1, 8.6, 11, "doorHead")
# ceiling with recessed light strips
B("Plaster", X0 + T, X1 - T, Y0 + T, Y1 - T, CEIL, CEIL + 0.3, "ceiling")
for y in (6.0, 12.0, 18.0):
    B("Led", -8.0, 8.0, y - 0.15, y + 0.15, CEIL - 0.05, CEIL, "strip")
    K.add_to("lights", 0.0, y, CEIL - 0.1)
K.collider(X0, X1, Y0, Y1, CEIL, CEIL + 1, "ceiling")
# walnut wall cabinets on both side walls (cases on lit shelves)
for side, xw in ((-1, X0 + T), (1, X1 - T)):
    xi = xw + side * -1.6          # cabinet front
    B("Walnut", min(xw, xi), max(xw, xi), 5.0, 20.0, FF, FF + 9.0, "cabinet")
    for z in (FF + 3.0, FF + 6.0):
        B("Walnut", min(xw, xi), max(xw, xi), 5.0, 20.0, z - 0.12, z, "cabShelf")
        B("Led", min(xw, xi) + 0.2, max(xw, xi) - 0.2, 5.2, 19.8, z + 2.75, z + 2.8, "cabLed")
    B("Glass", xi - 0.03, xi + 0.03, 5.2, 19.8, FF + 0.4, FF + 8.8, "cabGlass")
    K.collider(min(xw, xi), max(xw, xi), 5.0, 20.0, 0, FF + 9.0, "cabinet")
# the three cases sit on the east cabinet's middle shelf, behind open glass (prompts in front)
for y in (8.0, 12.5, 17.0):
    K.add_to("cases", X1 - T - 0.85, y, FF + 3.0, facing="-x")
# two glass-topped counters down the middle with velvet busts for the chains
for cx in (-4.2, 4.2):
    B("Walnut", cx - 1.6, cx + 1.6, 7.0, 18.0, FF, FF + 3.0, "counter", bev=0.04)
    B("Glass", cx - 1.7, cx + 1.7, 6.9, 18.1, FF + 3.0, FF + 3.12, "counterGlass")
    B("Bronze", cx - 1.72, cx + 1.72, 6.88, 18.12, FF + 2.95, FF + 3.0, "counterTrim")
    K.collider(cx - 1.7, cx + 1.7, 6.9, 18.1, 0, FF + 3.12, "counter")
for i, (cx, y) in enumerate(((-4.2, 9.5), (-4.2, 15.0), (4.2, 9.5), (4.2, 15.0))):
    # velvet bust standing in for an R6 torso (2 x 2 x 1), on a short neck block
    B("Velvet", cx - 1.0, cx + 1.0, y - 0.5, y + 0.5, FF + 3.12 + 0.3, FF + 3.12 + 2.3, "bust", bev=0.06)
    B("Velvet", cx - 0.35, cx + 0.35, y - 0.3, y + 0.3, FF + 3.12 + 2.3, FF + 3.12 + 2.8, "bustNeck", bev=0.05)
    B("Bronze", cx - 0.4, cx + 0.4, y - 0.4, y + 0.4, FF + 3.12, FF + 3.12 + 0.3, "bustStand")
    K.add_to("chains", cx, y, FF + 3.12 + 1.3, facing="-y")
# velvet bench, mirror, pay counter at the back
B("Velvet", -4.0, 4.0, 2.6, 4.0, FF + 0.6, FF + 1.8, "bench", bev=0.12)
B("Bronze", -3.8, 3.8, 2.7, 3.9, FF, FF + 0.6, "benchBase")
K.collider(-4.0, 4.0, 2.6, 4.0, 0, FF + 1.8, "bench")
for x in (-2.5, 0.0, 2.5):
    K.add_to("benchSeats", x, 3.3, FF + 1.8, facing="+y")
B("Bronze", X0 + T, X0 + T + 0.08, 20.5, 22.4, FF + 0.5, FF + 8.5, "mirrorFrame")
B("Mirror", X0 + T + 0.08, X0 + T + 0.12, 20.7, 22.2, FF + 0.7, FF + 8.3, "mirror")
B("Walnut", -5.0, 5.0, Y1 - T - 3.0, Y1 - T - 1.6, FF, FF + 3.6, "payCounter", bev=0.04)
B("Travertine", -5.2, 5.2, Y1 - T - 3.2, Y1 - T - 1.4, FF + 3.6, FF + 3.8, "payTop")
K.collider(-5.2, 5.2, Y1 - T - 3.2, Y1 - T - 1.4, 0, FF + 3.8, "pay")
K.point("interior", 0.0, (Y0 + Y1) / 2, (FF + CEIL) / 2, w=X1 - X0 - 2 * T, d=Y1 - Y0 - 2 * T, h=CEIL - FF)
K.point("lot", 0.0, 0.0, 0.0, w=X1 - X0, d=Y1 - Y0)

objs = K.merge("Aureum")
print("TRIS", K.tri_count(objs))
print("FBX", K.export("Aureum", objs))
sys.stdout.flush()
if not os.environ.get("SKIP_RENDER"):
    K.render("Aureum", {"front34": ((-30, -30, 14), (0, 10, 6), 28), "interior": ((-9, 2, 7), (6, 18, 4), 18)}, sun=1.8)
