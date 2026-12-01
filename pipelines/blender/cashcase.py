# Open cash case (thumbnail / flex prop): black hard case with gold trim, grey foam lining, lid open ~105 degrees,
# 3 x 5 banded bundles of Trench County 100s, two layers. Bundles sit on the note grid (1.1 x 0.47 studs) so each
# bundle top shows exactly one whole note with bkit's world-space UVs (Note group tile = (1.1, 0.47)).
# A "Ref" cube marks the case's floor centre (the prop origin in Roblox).
# run: blender --background --factory-startup --python cashcase.py
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix
import bkit as K

K.reset()
NW, NH = 1.1, 0.47                 # note (bundle) footprint
K.group("Ref", None, 4.0, (1, 0, 1))
K.group("CaseBody", "paint", 1.0, (0.02, 0.02, 0.022))
K.group("CaseTrim", "brushed", 0.6, (0.95, 0.66, 0.24), metal=1.0)
K.group("Foam", "canvas", 0.5, (0.07, 0.07, 0.075))
K.group("Note", "note", (NW, NH))
K.group("Paper", "canvas", 0.3, (0.62, 0.64, 0.52))
K.group("Band", "canvas", 0.3, (0.72, 0.58, 0.32))
K.group("Grip", None, 4.0, (0.015, 0.015, 0.016), rough=0.6)

COLS, ROWS = 3, 5
X0, Y0 = -2 * NW, 0.0             # bundle grid origin (multiples of the note size)
IX0, IX1 = X0, X0 + COLS * NW
IY0, IY1 = Y0, Y0 + ROWS * NH
CX, CY = (IX0 + IX1) / 2, (IY0 + IY1) / 2
WALL, BASE_H, LID_H = 0.12, 0.62, 0.42
OX0, OX1, OY0, OY1 = IX0 - WALL - 0.04, IX1 + WALL + 0.04, IY0 - WALL - 0.04, IY1 + WALL + 0.04
K.box("Ref", CX - 0.02, CX + 0.02, CY - 0.02, CY + 0.02, -0.02, 0.02, "ref")


def tray(z0, h, open_up=True, name="tray"):
    """Open box (floor + 4 walls) in the case body material, with a foam lining inside."""
    obs = []
    obs.append(K.box("CaseBody", OX0, OX1, OY0, OY1, z0, z0 + 0.06, name + "Floor", bevel=0.03))
    obs.append(K.box("CaseBody", OX0, OX1, OY0, OY0 + WALL, z0, z0 + h, name + "WallF", bevel=0.03))
    obs.append(K.box("CaseBody", OX0, OX1, OY1 - WALL, OY1, z0, z0 + h, name + "WallB", bevel=0.03))
    obs.append(K.box("CaseBody", OX0, OX0 + WALL, OY0, OY1, z0, z0 + h, name + "WallL", bevel=0.03))
    obs.append(K.box("CaseBody", OX1 - WALL, OX1, OY0, OY1, z0, z0 + h, name + "WallR", bevel=0.03))
    obs.append(K.box("Foam", OX0 + WALL, OX1 - WALL, OY0 + WALL, OY1 - WALL, z0 + 0.06, z0 + 0.1, name + "Foam"))
    # gold edge trim along the rim
    for (a, b, c, d) in ((OX0 - 0.01, OX1 + 0.01, OY0 - 0.01, OY0 + 0.04), (OX0 - 0.01, OX1 + 0.01, OY1 - 0.04, OY1 + 0.01),
                         (OX0 - 0.01, OX0 + 0.04, OY0, OY1), (OX1 - 0.04, OX1 + 0.01, OY0, OY1)):
        obs.append(K.box("CaseTrim", a, b, c, d, z0 + h - 0.05, z0 + h + 0.01, name + "Rim"))
    for x in (OX0, OX1):
        for y in (OY0, OY1):
            obs.append(K.box("CaseTrim", x - 0.03 if x == OX0 else x - 0.12, x + 0.12 if x == OX0 else x + 0.03,
                             y - 0.03 if y == OY0 else y - 0.12, y + 0.12 if y == OY0 else y + 0.03, z0, z0 + 0.14, name + "Corner"))
    return obs


tray(0.0, BASE_H, name="base")
# latches + handle on the front
for x in (CX - 1.0, CX + 1.0):
    K.box("CaseTrim", x - 0.14, x + 0.14, OY0 - 0.05, OY0, BASE_H - 0.22, BASE_H - 0.02, "latch", bevel=0.01)
for x in (CX - 0.38, CX + 0.38):
    K.box("CaseTrim", x - 0.05, x + 0.05, OY0 - 0.12, OY0, BASE_H * 0.5 - 0.05, BASE_H * 0.5 + 0.05, "handlePost")
K.box("Grip", CX - 0.45, CX + 0.45, OY0 - 0.2, OY0 - 0.1, BASE_H * 0.5 - 0.07, BASE_H * 0.5 + 0.07, "handle", bevel=0.03)

# lid: built closed on top of the base, then hinged open about the back edge
lid = tray(BASE_H, LID_H, name="lid")
hinge = Matrix.Translation((0, OY1, BASE_H)) @ Matrix.Rotation(math.radians(-105), 4, "X") @ Matrix.Translation((0, -OY1, -BASE_H))
for ob in lid:
    ob.matrix_world = hinge @ ob.matrix_world
for x in (CX - 1.1, CX + 1.1):
    K.cyl("CaseTrim", (x - 0.2, OY1 + 0.02, BASE_H), (x + 0.2, OY1 + 0.02, BASE_H), 0.05, segs=10, name="hinge")

# bundles: two layers on the note grid, a paper band round each
FLOOR = 0.1
BH = 0.2
for layer in range(2):
    z0 = FLOOR + layer * BH
    for i in range(COLS):
        for j in range(ROWS):
            x0, y0 = X0 + i * NW, Y0 + j * NH
            K.box("Paper", x0 + 0.01, x0 + NW - 0.01, y0 + 0.01, y0 + NH - 0.01, z0, z0 + BH - 0.006, "bundle")
            K.box("Note", x0 + 0.01, x0 + NW - 0.01, y0 + 0.01, y0 + NH - 0.01, z0 + BH - 0.006, z0 + BH, "top")
            bx = x0 + NW * 0.5
            K.box("Band", bx - 0.09, bx + 0.09, y0 + 0.004, y0 + NH - 0.004, z0 - 0.002, z0 + BH + 0.004, "band")

objs = K.merge("Cash")
print("TRIS", K.tri_count(objs))
print("FBX", K.export("Cash", objs))
sys.stdout.flush()
if not os.environ.get("SKIP_RENDER"):
    K.render("Cash", {"hero": ((CX + 2.6, CY - 5.0, 3.4), (CX, CY + 0.2, 0.4), 40)}, sun=2.4, world_strength=1.0)
