# Trench Cafe loose props, each modelled in its own frame at the origin (studs, Z up, +Y = the prop's "front"):
#   Table*   marble bistro table on a cast-iron pedestal (top at 2.9)
#   Bent*    bentwood (Thonet No.14 style) cafe chair, seat top 2.1, faces +Y
#   Stool*   counter stool, seat top 2.75
#   Pend*    enamel pendant: origin = ceiling point, hangs down
#   Sconce*  brass wall light: backplate on y = 0, sticks out toward -Y
# Groups are prefixed by prop; a tiny "Ref" cube at the origin lets the Roblox side recover the shared frame.
# run: blender --background --factory-startup --python props.py
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix, Vector
import bkit as K

K.reset()
K.group("Ref", None, 4.0, (1, 0, 1))
K.group("TableTop", "marble", 4.0, (0.95, 0.94, 0.92))
K.group("TableIron", "brushed", 4.0, (0.03, 0.03, 0.032), metal=0.6)
K.group("TableBrass", "brushed", 2.0, (0.75, 0.55, 0.26), metal=1.0)
K.group("BentWood", "walnut", 6.0, (0.55, 0.45, 0.4))
K.group("BentCane", "canvas", 0.35, (0.55, 0.42, 0.26))
K.group("StoolWood", "walnut", 6.0, (0.7, 0.6, 0.55))
K.group("StoolIron", "brushed", 4.0, (0.03, 0.03, 0.032), metal=0.6)
K.group("StoolLeather", "canvas", 3.0, (0.09, 0.05, 0.03))
K.group("PendShade", "paint", 2.0, (0.05, 0.11, 0.08))
K.group("PendInner", None, 4.0, (0.85, 0.83, 0.78))
K.group("PendBrass", "brushed", 2.0, (0.75, 0.55, 0.26), metal=1.0)
K.group("PendBulb", None, 4.0, (1.0, 0.8, 0.55), emit=(1.0, 0.75, 0.45))
K.group("SconceBrass", "brushed", 2.0, (0.75, 0.55, 0.26), metal=1.0)
K.group("SconceGlass", None, 4.0, (0.95, 0.9, 0.8), alpha=0.6)
K.group("SconceBulb", None, 4.0, (1.0, 0.8, 0.55), emit=(1.0, 0.75, 0.45))

K.box("Ref", -0.05, 0.05, -0.05, 0.05, -0.05, 0.05, "ref")


def xf(ob, m):
    ob.matrix_world = m @ ob.matrix_world
    return ob


def tube(grp, pts, r, name="tube", segs=10):
    for a, b in zip(pts, pts[1:]):
        K.cyl(grp, a, b, r, segs=segs, name=name)
    for p in pts[1:-1]:
        K.sphere(grp, p, r, segs=segs, name=name + "J")


def arc_pts(c, r, a0, a1, n, plane="xz"):
    out = []
    for k in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * k / n)
        if plane == "xz":
            out.append((c[0] + r * math.cos(a), c[1], c[2] + r * math.sin(a)))
        elif plane == "yz":
            out.append((c[0], c[1] + r * math.cos(a), c[2] + r * math.sin(a)))
        else:
            out.append((c[0] + r * math.cos(a), c[1] + r * math.sin(a), c[2]))
    return out


# ================================================================ bistro table
TT = 2.9
K.cyl("TableTop", (0, 0, TT - 0.1), (0, 0, TT), 1.15, segs=40, name="top")
K.cyl("TableBrass", (0, 0, TT - 0.12), (0, 0, TT - 0.02), 1.17, segs=40, name="band", cap=False)
K.lathe("TableIron", [(0.0, TT - 0.12), (0.35, TT - 0.12), (0.35, TT - 0.2), (0.12, TT - 0.3), (0.09, TT - 0.6), (0.075, 1.2), (0.11, 0.95), (0.13, 0.85), (0.1, 0.7), (0.16, 0.45), (0.0, 0.45)], (0, 0, 0), segs=20, name="column")
for k in range(3):
    a = math.radians(90 + k * 120)
    foot = K.prism_xz("TableIron", [(0.05, 0.0), (0.9, 0.0), (0.95, 0.07), (0.85, 0.12), (0.12, 0.55), (0.05, 0.6)], -0.06, 0.06, "foot", bevel=0.02)
    xf(foot, Matrix.Rotation(a, 4, "Z"))
    K.cyl("TableIron", (0.88 * math.cos(a), 0.88 * math.sin(a), 0.0), (0.88 * math.cos(a), 0.88 * math.sin(a), 0.03), 0.09, segs=12, name="pad")

# ================================================================ bentwood chair (faces +Y; sitter's back toward -Y)
SZ = 2.1
R = 0.055
K.cyl("BentWood", (0, 0, SZ - 0.16), (0, 0, SZ - 0.06), 0.82, segs=36, name="seatRing")
K.cyl("BentCane", (0, 0, SZ - 0.09), (0, 0, SZ - 0.0), 0.74, segs=36, name="cane")
legs = [(-0.52, 0.5), (0.52, 0.5), (-0.5, -0.45), (0.5, -0.45)]
for (x, y) in legs:
    sx, sy = (1 if x > 0 else -1), (1 if y > 0 else -1)
    tube("BentWood", [(x, y, SZ - 0.12), (x + sx * 0.04, y + sy * 0.05, SZ * 0.55), (x + sx * 0.14, y + sy * 0.16, 0.02)], R, "leg")
# leg hoop
hz = SZ * 0.42
pts = arc_pts((0, 0.02, hz), 0.66, 0, 360, 28, "xy")
tube("BentWood", pts, 0.035, "hoop")
# back: the two rear legs continue up and bend into a hoop, with an inner loop
for x in (-0.5, 0.5):
    tube("BentWood", [(x, -0.45, SZ - 0.12), (x * 1.0, -0.58, SZ + 0.7), (x * 0.96, -0.66, SZ + 1.35)], R, "post")
top = []
for k in range(17):
    t = math.radians(180 * k / 16)
    top.append((0.48 * math.cos(t), -0.66 - 0.02 * math.sin(t), SZ + 1.35 + 0.38 * math.sin(t)))
tube("BentWood", top, R, "crest")
loop = []
for k in range(25):
    t = math.radians(360 * k / 24)
    loop.append((0.24 * math.cos(t), -0.6 - 0.04 * (1 + math.sin(t)), SZ + 0.95 + 0.42 * math.sin(t)))
tube("BentWood", loop, 0.03, "loop")
K.point("bentSeat", 0, 0, SZ)

# ================================================================ counter stool (seat top 2.75)
ST = 2.75
K.cyl("StoolLeather", (0, 0, ST - 0.16), (0, 0, ST), 0.62, segs=32, name="cushion")
K.lathe("StoolLeather", [(0.62, ST), (0.6, ST + 0.04), (0.5, ST + 0.07), (0.0, ST + 0.08)], (0, 0, 0), segs=32, name="dome")
K.cyl("StoolWood", (0, 0, ST - 0.26), (0, 0, ST - 0.16), 0.6, segs=32, name="seatBoard")
for k in range(4):
    a = math.radians(45 + k * 90)
    c, s = math.cos(a), math.sin(a)
    tube("StoolIron", [(0.4 * c, 0.4 * s, ST - 0.27), (0.62 * c, 0.62 * s, 0.03)], 0.045, "sleg")
    K.cyl("StoolIron", (0.62 * c, 0.62 * s, 0.0), (0.62 * c, 0.62 * s, 0.04), 0.07, segs=10, name="sfoot")
ring = arc_pts((0, 0, 0.95), 0.53, 0, 360, 28, "xy")
tube("StoolIron", ring, 0.035, "footRing")
K.lathe("StoolIron", [(0.0, ST - 0.36), (0.42, ST - 0.36), (0.44, ST - 0.27), (0.0, ST - 0.27)], (0, 0, 0), segs=24, name="spider")
K.point("stoolSeat", 0, 0, ST)

# ================================================================ pendant (origin = ceiling; drops 3.2)
K.cyl("PendBrass", (0, 0, 0.92), (0, 0, 1.0), 0.28, segs=24, name="canopy")
K.cyl("PendBrass", (0, 0, -2.2), (0, 0, 0.92), 0.03, segs=8, name="rod")
K.lathe("PendBrass", [(0.0, -2.36), (0.16, -2.36), (0.16, -2.2), (0.1, -2.12), (0.0, -2.1)], (0, 0, 0), segs=20, name="gallery")
shade = [(0.16, -2.36), (0.3, -2.44), (0.58, -2.64), (0.82, -2.92), (0.92, -3.12), (0.95, -3.2)]
K.lathe("PendShade", [(r, z) for r, z in reversed(shade)] + [(0.0, -2.36)], (0, 0, 0), segs=32, name="shadeOuter", caps=False)
K.lathe("PendInner", [(r - 0.03, z + 0.015) for r, z in reversed(shade)] + [(0.0, -2.38)], (0, 0, 0), segs=32, name="shadeInner", caps=False, flip=True)
K.cyl("PendBrass", (0, 0, -3.24), (0, 0, -3.18), 0.96, segs=32, name="rim", cap=False)
K.sphere("PendBulb", (0, 0, -2.75), 0.2, segs=16, name="bulb")
K.point("pendLight", 0, 0, -2.75)

# ================================================================ wall sconce (plate on y = 0, sticks out to -Y)
K.cyl("SconceBrass", (0, 0, 0), (0, -0.06, 0), 0.32, segs=24, name="plate")
tube("SconceBrass", [(0, -0.06, 0.0), (0, -0.45, -0.05), (0, -0.62, 0.2)], 0.035, "arm")
K.lathe("SconceBrass", [(0.0, 0.15), (0.12, 0.15), (0.13, 0.25), (0.0, 0.27)], (0, -0.62, 0), segs=16, name="cup")
K.lathe("SconceGlass", [(0.12, 0.25), (0.2, 0.35), (0.3, 0.6), (0.34, 0.75), (0.32, 0.78), (0.28, 0.63), (0.19, 0.38), (0.11, 0.28)], (0, -0.62, 0), segs=24, name="tulip", caps=False)
K.sphere("SconceBulb", (0, -0.62, 0.48), 0.11, segs=12, name="sbulb")
K.point("sconceLight", 0, -0.62, 0.48)

objs = K.merge("Prop")
print("TRIS", K.tri_count(objs))
print("FBX", K.export("Prop", objs))
sys.stdout.flush()
if not os.environ.get("SKIP_RENDER"):
    # lay the props out side by side for the preview only (after export)
    offs = {"Table": (-3.2, 0, 0), "Bent": (-0.6, 1.8, 0), "Stool": (1.6, 0, 0), "Pend": (-3.2, 0, 4.4), "Sconce": (3.4, 0.6, 2.4)}
    for o in objs:
        for k, v in offs.items():
            if o.name.startswith("Prop_" + k):
                o.location = v
    K.render("Prop", {"set": ((1.5, -10.5, 4.5), (0, 0.5, 2.3), 30)}, sun=2.2, world_strength=0.9)
