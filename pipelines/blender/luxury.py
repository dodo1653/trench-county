# Trench County luxury goods (sold in the new town): neck chains worn on the R6 Torso and cases carried in the right hand.
# Every item is modelled in its attachment frame (studs, Z up, -Y = the avatar's front):
#   chains : origin = Torso centre (Torso is 2 x 2 x 1; its front face is y = -0.5, the neck is at z = +1)
#   cases  : origin = Right Arm centre (arm is 1 x 2 x 1; the hand is at z = -1, the case hangs below it, long side along y)
# Groups are prefixed by item id; a "Ref" cube at the origin recovers the frame in Roblox.
# run: blender --background --factory-startup --python luxury.py
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
import bkit as K

K.reset()
GOLD = (0.95, 0.66, 0.24)
K.group("Ref", None, 4.0, (1, 0, 1))
# chains
K.group("CubanGold", "brushed", 0.4, GOLD, metal=1.0)
K.group("RopeGold", "brushed", 0.4, (0.92, 0.68, 0.3), metal=1.0)
K.group("TennisSilver", "brushed", 0.4, (0.82, 0.83, 0.86), metal=1.0)
K.group("TennisStone", None, 4.0, (0.95, 0.97, 1.0), rough=0.02)
K.group("CoinChain", "brushed", 0.4, GOLD, metal=1.0)
K.group("CoinGold", "brushed", 0.6, (0.98, 0.72, 0.26), metal=1.0)
K.group("CoinFace", "brushed", 0.6, (0.7, 0.48, 0.16), metal=1.0)
# cases
K.group("LeatherBody", "canvas", 0.8, (0.16, 0.08, 0.04))
K.group("LeatherTrim", "brushed", 0.6, (0.85, 0.65, 0.3), metal=1.0)
K.group("AluBody", "brushed", 1.0, (0.7, 0.71, 0.73), metal=1.0)
K.group("AluTrim", "brushed", 0.6, (0.28, 0.28, 0.3), metal=1.0)
K.group("VaultBody", "paint", 1.0, (0.02, 0.02, 0.022))
K.group("VaultTrim", "brushed", 0.6, GOLD, metal=1.0)
K.group("CaseGrip", None, 4.0, (0.015, 0.015, 0.016), rough=0.6)

K.box("Ref", -0.02, 0.02, -0.02, 0.02, -0.02, 0.02, "ref")


def torus(grp, R, r, segR=10, segr=5, name="torus"):
    bm = bmesh.new()
    rings = []
    for i in range(segR):
        a = 2 * math.pi * i / segR
        ring = []
        for j in range(segr):
            b = 2 * math.pi * j / segr
            x = (R + r * math.cos(b)) * math.cos(a)
            y = (R + r * math.cos(b)) * math.sin(a)
            z = r * math.sin(b)
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)
    for i in range(segR):
        for j in range(segr):
            i2, j2 = (i + 1) % segR, (j + 1) % segr
            bm.faces.new((rings[i][j], rings[i2][j], rings[i2][j2], rings[i][j2]))
    return K._link(name, bm, grp)


def chain_path(drop=0.95, spread=0.5, front=-0.56, n=96, back=0.42, lift=0.0):
    """Necklace on an R6 avatar: lies on top of the shoulders just outside the head (|x| ~ spread > 0.6), passes
    behind the head at y = back, comes over the front edge of the torso and hangs down the chest in a soft U that
    stays `front` (< -0.5, the chest plane) clear of the shirt."""
    pts = []
    for k in range(n + 1):
        a = 2 * math.pi * k / n                    # a = 0 at the back of the neck, pi at the front
        fw = max(0.0, -math.cos(a)) ** 0.6         # 0 behind the neck .. 1 at the front centre
        x = spread * math.sin(a) * (1 - 0.25 * fw ** 3)
        y = (1 - fw) * back * math.cos(a) + fw * front
        z = 1.0 + lift + 0.035 - drop * fw ** 2.4
        # over the shoulder edge: never below the torso top while still on it, never inside the chest
        if y > -0.5 and z < 1.035:
            z = 1.035
        if z < 0.99 and y > front:
            y = front
        pts.append(Vector((x, y, z)))
    return pts


def resample(pts, step):
    out = [pts[0]]
    acc = 0.0
    for a, b in zip(pts, pts[1:]):
        seg = (b - a).length
        d = 0.0
        while acc + seg - d >= step:
            d += step - acc
            out.append(a + (b - a) * (d / seg))
            acc = 0.0
        acc += seg - d
    return out


def link_chain(grp, pts, R, r, flat=0.55, step=None, segR=10, segr=5):
    step = step or R * 1.55
    pts = resample(pts, step)
    obs = []
    for i in range(len(pts) - 1):
        p, q = pts[i], pts[i + 1]
        tan = (q - p).normalized()
        ob = torus(grp, R, r, segR, segr, "link")
        # torus axis is +Z; stretch along X (link length), flatten across, then orient X along the tangent
        S = Matrix.Diagonal((1.25, 1.0, flat, 1.0))
        up = Vector((0, 0, 1))
        side = tan.cross(up)
        if side.length < 1e-4:
            side = Vector((1, 0, 0))
        side.normalize()
        nrm = side.cross(tan).normalized()
        if i % 2 == 1:                       # alternate links turn 90 degrees about the chain
            side, nrm = nrm, -side
        Rm = Matrix((tan, side, nrm)).transposed().to_4x4()
        ob.matrix_world = Matrix.Translation((p + q) / 2) @ Rm @ S
        obs.append(ob)
    return obs


# ================================================================ chains (Torso space)
link_chain("CubanGold", chain_path(drop=0.95, spread=0.70, front=-0.66), 0.1, 0.042, flat=0.45, segR=16, segr=6)
# rope chain: finer, twisted look from tightly packed small links
link_chain("RopeGold", chain_path(drop=1.1, spread=0.68, front=-0.62), 0.065, 0.03, flat=0.8, step=0.075, segR=12, segr=5)
# tennis chain: a row of set stones in a silver channel
tp = resample(chain_path(drop=0.85, spread=0.69, front=-0.62), 0.105)
for i, p in enumerate(tp):
    K.box("TennisSilver", p.x - 0.05, p.x + 0.05, p.y - 0.05, p.y + 0.05, p.z - 0.05, p.z + 0.05, "setting")
    if p.y < -0.45:   # stones only where they show (front of the chest)
        K.sphere("TennisStone", (p.x, p.y - 0.045, p.z), 0.045, segs=8, name="stone")
# coin pendant: long chain + a big gold coin with a raised rim and face
cp = chain_path(drop=1.2, spread=0.68, front=-0.64)
link_chain("CoinChain", cp, 0.075, 0.032, flat=0.5)
low = min(cp, key=lambda v: v.z)
cz = low.z - 0.42
K.cyl("CoinGold", (0, low.y - 0.02, cz), (0, low.y - 0.1, cz), 0.36, segs=36, name="coin")
K.cyl("CoinFace", (0, low.y - 0.1, cz), (0, low.y - 0.115, cz), 0.29, segs=36, name="coinFace")
K.cyl("CoinGold", (0, low.y - 0.105, cz), (0, low.y - 0.125, cz), 0.33, segs=36, name="coinRim", r1=0.33)
# a small raised inner disc on the face (reads as a struck coin)
K.cyl("CoinGold", (0, low.y - 0.115, cz), (0, low.y - 0.135, cz), 0.16, segs=28, name="coinBoss")
bail = torus("CoinGold", 0.07, 0.025, 10, 5, "bail")
bail.matrix_world = Matrix.Translation((0, low.y - 0.06, cz + 0.4)) @ Matrix.Rotation(math.pi / 2, 4, "Y")

# ================================================================ cases (Right Arm space: hand at z = -1)
def case(prefix, body, trim, L=1.7, H=1.2, T=0.42, bev=0.06, corners=True):
    top = -1.25                         # case top just under the hand
    z0, z1 = top - H, top
    K.box(body, -T / 2, T / 2, -L / 2, L / 2, z0, z1, prefix + "Body", bevel=bev)
    # seam band round the middle of the thickness
    K.box(trim, -T / 2 - 0.01, T / 2 + 0.01, -L / 2 + 0.06, L / 2 - 0.06, z1 - 0.06, z1 - 0.02, prefix + "Seam")
    # handle: two posts + grip
    for y in (-0.22, 0.22):
        K.box(trim, -0.05, 0.05, y - 0.04, y + 0.04, z1, z1 + 0.12, prefix + "Post")
    K.box("CaseGrip", -0.06, 0.06, -0.26, 0.26, z1 + 0.1, z1 + 0.2, prefix + "Grip", bevel=0.03)
    # latches
    for y in (-0.5, 0.5):
        K.box(trim, -T / 2 - 0.03, T / 2 + 0.03, y - 0.09, y + 0.09, z1 - 0.2, z1 - 0.04, prefix + "Latch", bevel=0.01)
    if corners:
        for y in (-L / 2, L / 2):
            for z in (z0, z1):
                K.box(trim, -T / 2 - 0.015, T / 2 + 0.015, y - 0.1 if y > 0 else y, y if y > 0 else y + 0.1,
                      z - (0 if z == z0 else 0.1), z + (0.1 if z == z0 else 0), prefix + "Corner")


case("Leather", "LeatherBody", "LeatherTrim", L=1.6, H=1.15, T=0.4, bev=0.08, corners=False)
case("Alu", "AluBody", "AluTrim", L=1.7, H=1.2, T=0.46, bev=0.05)
# aluminium case ribs
for z in (-1.55, -1.8, -2.05):
    K.box("AluTrim", -0.25, 0.25, -0.84, 0.84, z - 0.015, z + 0.015, "AluRib")
case("Vault", "VaultBody", "VaultTrim", L=1.75, H=1.25, T=0.48, bev=0.04)

objs = K.merge("Lux")
print("TRIS", K.tri_count(objs))
print("FBX", K.export("Lux", objs))
sys.stdout.flush()
if not os.environ.get("SKIP_RENDER"):
    offs = {"Cuban": (-3.0, 0, 0), "Rope": (-1.5, 0, 0), "Tennis": (0, 0, 0), "Coin": (1.5, 0, 0),
            "Leather": (-2.0, 0, 3.0), "Alu": (0, 0, 3.0), "Vault": (2.0, 0, 3.0)}
    for o in objs:
        for k, v in offs.items():
            if o.name.startswith("Lux_" + k):
                o.location = v
    K.render("Lux", {"items": ((0.5, -9.0, 1.2), (0, 0, 0.6), 40)}, sun=2.4, world_strength=1.0)

if os.environ.get("FIT"):
    # fit check on a stand-in R6 torso (2 x 1 x 2) + head (1.2 round): chains only
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH" and not any(o.name.startswith("Lux_" + k) for k in ("Cuban",)):
            o.hide_render = True
    K.group("Suit", None, 4.0, (0.02, 0.02, 0.025), rough=0.7)
    K.group("Skin", None, 4.0, (0.8, 0.6, 0.45), rough=0.6)
    K.box("Suit", -1, 1, -0.5, 0.5, -1, 1, "torso")
    K.box("Suit", -2, -1, -0.5, 0.5, -1, 1, "armL"); K.box("Suit", 1, 2, -0.5, 0.5, -1, 1, "armR")
    K.cyl("Skin", (0, 0, 1.0), (0, 0, 2.2), 0.6, segs=32, name="head")
    K.render("LuxFit", {"front": ((0.0, -6.0, 1.3), (0, 0, 0.7), 50), "side": ((-5.0, -3.5, 1.6), (0, 0, 0.8), 50)}, sun=2.4, world_strength=1.0)
