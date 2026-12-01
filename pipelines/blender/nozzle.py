# Fuel nozzle kit (2026-10-19): a real automatic pump nozzle (cast aluminium body, black grip cover, stainless spout
# with a 20-degree bend, hold-open ring, rubber splash guard, swivel + hose ferrule, lever and guard), the pump boot it
# hangs in, and per-car open-flap pieces (pocket floor, rim, filler neck, the open door + its cap) that follow each car's
# real body surface (sampled in Studio -> out/flaps.json).
#   blender -b --python nozzle.py            -> renders out/Nozzle_*.png
#   EXPORT=1 blender -b --python nozzle.py   -> out/Nozzle.fbx + out/Nozzle.json (frames for FuelService)
# Scale: 1.65x real like the cars (1 cm real = 0.04714 studs). Every piece is modelled around the origin in ITS OWN
# frame (Roblox axes: X right, Y up, -Z forward). A tiny Ref cube at the origin gives Studio the shared frame, so
# each MeshPart's offset is Ref:ToObjectSpace(part).
#   nozzle : origin = centre of the handle (where the fist closes), -Z = towards the spout
#   boot   : origin = centre of the boot mouth, -Z = down into the boot
#   flaps  : origin = centre of the flap on the body skin, +Z = out of the body (FuelCap frame), Y = up
import bpy, bmesh, math, os, sys, json
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bkit as K

S = 0.04714          # studs per real cm at 1.65x
OUT = K.OUT
EXPORT = os.environ.get("EXPORT") == "1"


def P(f, u, r=0.0):
    """Nozzle-frame point in cm (f forward, u up, r right) -> Blender studs (Roblox X=-bx, Y=bz, Z=by)."""
    return Vector((-r * S, -f * S, u * S))


def Q(x, y, z):
    """Roblox-axes point in studs -> Blender."""
    return Vector((-x, z, y))


# ---------------------------------------------------------------- groups (preview tints in linear rgb)
K.reset()
K.group("Ref", None, 4.0, (1, 0, 1))
K.group("NzBody", None, 4.0, (0.50, 0.52, 0.55), metal=1.0, rough=0.42)    # cast aluminium
K.group("NzGrip", None, 4.0, (0.018, 0.018, 0.02), rough=0.75)            # black grip cover
K.group("NzSteel", None, 4.0, (0.62, 0.63, 0.66), metal=1.0, rough=0.25)  # stainless spout, lever
K.group("NzRubber", None, 4.0, (0.012, 0.012, 0.013), rough=0.9)          # splash guard, hose ferrule
K.group("Boot", None, 4.0, (0.03, 0.032, 0.035), rough=0.6)               # pump boot
K.group("NeckCollar", None, 4.0, (0.012, 0.012, 0.013), rough=0.85)
K.group("NeckRing", None, 4.0, (0.55, 0.56, 0.58), metal=1.0, rough=0.3)
K.group("NeckHole", None, 4.0, (0.004, 0.004, 0.004), rough=0.9)
K.group("FlapCap", None, 4.0, (0.02, 0.02, 0.022), rough=0.6)


def link(name, bm, grp, smooth=True):
    ob = K._link(name, bm, grp)
    ob["smooth"] = smooth
    return ob


# ---------------------------------------------------------------- primitives
def superellipse(hw, hh, n, t):
    c, s = math.cos(t), math.sin(t)
    sc = lambda x: math.copysign(abs(x) ** (2.0 / n), x)
    return hw * sc(c), hh * sc(s)


def loft(grp, secs, segs=28, caps=True, name="loft"):
    """Sections across the forward axis: (f, uc, hw, hh, n) in cm, superellipse in the r-u plane."""
    bm = bmesh.new()
    rings = []
    for (f, uc, hw, hh, n) in secs:
        ring = []
        for k in range(segs):
            r, u = superellipse(hw, hh, n, 2 * math.pi * k / segs)
            ring.append(bm.verts.new(P(f, uc + u, r)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
    if caps:
        for ring, f, uc in ((rings[0], secs[0][0], secs[0][1]), (rings[-1], secs[-1][0], secs[-1][1])):
            c = bm.verts.new(P(f, uc))
            for k in range(segs):
                bm.faces.new((ring[k], ring[(k + 1) % segs], c))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return link(name, bm, grp)


def catmull(pts, steps=6):
    pts = [Vector(p) for p in pts]
    out = []
    for i in range(len(pts) - 1):
        p0 = pts[max(i - 1, 0)]; p1 = pts[i]; p2 = pts[i + 1]; p3 = pts[min(i + 2, len(pts) - 1)]
        for s in range(steps):
            t = s / steps
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(pts[-1])
    return out


def tube(grp, path, rad, segs=16, caps=True, name="tube"):
    """Sweep a circle along a polyline of Blender points (parallel transport). rad: number or per-point list (studs)."""
    path = [Vector(p) for p in path]
    radii = rad if isinstance(rad, (list, tuple)) else [rad] * len(path)
    bm = bmesh.new()
    tangents = []
    for i in range(len(path)):
        a = path[max(i - 1, 0)]; b = path[min(i + 1, len(path) - 1)]
        tangents.append((b - a).normalized())
    ref = Vector((0, 0, 1)) if abs(tangents[0].z) < 0.9 else Vector((1, 0, 0))
    nrm = (ref - tangents[0] * ref.dot(tangents[0])).normalized()
    rings = []
    for i, (p, t) in enumerate(zip(path, tangents)):
        if i > 0:
            nrm = (nrm - t * nrm.dot(t)).normalized()
        bi = t.cross(nrm)
        ring = []
        for k in range(segs):
            a = 2 * math.pi * k / segs
            ring.append(bm.verts.new(p + (nrm * math.cos(a) + bi * math.sin(a)) * radii[i]))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
    if caps:
        for ring, p in ((rings[0], path[0]), (rings[-1], path[-1])):
            c = bm.verts.new(p)
            for k in range(segs):
                bm.faces.new((ring[k], ring[(k + 1) % segs], c))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return link(name, bm, grp)


def torus(grp, centre, axis, R, r, segs=24, rsegs=10, name="torus"):
    axis = Vector(axis).normalized()
    ref = Vector((0, 0, 1)) if abs(axis.z) < 0.9 else Vector((1, 0, 0))
    e1 = (ref - axis * ref.dot(axis)).normalized(); e2 = axis.cross(e1)
    pts = [Vector(centre) + (e1 * math.cos(2 * math.pi * k / segs) + e2 * math.sin(2 * math.pi * k / segs)) * R for k in range(segs + 1)]
    bm = bmesh.new()
    rings = []
    for i in range(segs):
        p = pts[i]
        radial = (p - Vector(centre)).normalized()
        ring = []
        for k in range(rsegs):
            a = 2 * math.pi * k / rsegs
            ring.append(bm.verts.new(p + (radial * math.cos(a) + axis * math.sin(a)) * r))
        rings.append(ring)
    for i in range(segs):
        i2 = (i + 1) % segs
        for k in range(rsegs):
            k2 = (k + 1) % rsegs
            bm.faces.new((rings[i][k], rings[i][k2], rings[i2][k2], rings[i2][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return link(name, bm, grp)


# ---------------------------------------------------------------- the nozzle (cm, nozzle frame)
FRAMES = {}

# body casting: swivel housing at the back, the handle, the valve head, the nose
loft("NzBody", [
    (-8.6, 0.0, 1.75, 1.75, 2.0), (-8.2, 0.05, 1.95, 1.95, 2.1), (-7.0, 0.1, 2.15, 2.25, 2.3),
    (-3.0, 0.25, 2.05, 2.15, 2.4), (3.0, 0.35, 2.1, 2.25, 2.4), (5.2, 0.55, 2.6, 2.9, 2.8),
    (7.2, 0.85, 2.95, 3.6, 3.2), (11.4, 0.95, 3.0, 3.75, 3.2), (13.2, 0.6, 2.65, 3.05, 2.9),
    (14.3, 0.1, 2.0, 2.2, 2.3), (14.7, -0.1, 1.6, 1.7, 2.1)], segs=32, name="body")
# raised casting rib along the top of the valve head
loft("NzBody", [(6.4, 4.3, 0.35, 0.25, 2.4), (7.4, 4.55, 0.45, 0.32, 2.4), (11.6, 4.7, 0.45, 0.32, 2.4), (12.8, 3.9, 0.35, 0.25, 2.4)], segs=12, name="rib")
# black grip cover over the handle (what the palm closes on), with three shallow ribs
loft("NzGrip", [
    (-6.9, 0.15, 2.2, 2.3, 2.4), (-6.5, 0.2, 2.45, 2.55, 2.5), (-6.0, 0.22, 2.5, 2.6, 2.5),
    (3.4, 0.36, 2.55, 2.68, 2.5), (3.9, 0.38, 2.5, 2.62, 2.5), (4.3, 0.4, 2.3, 2.45, 2.4)], segs=32, name="grip")
for f in (-3.5, -0.5, 2.5):
    loft("NzGrip", [(f - 0.35, 0.3, 2.56, 2.68, 2.5), (f, 0.3, 2.66, 2.78, 2.5), (f + 0.35, 0.3, 2.56, 2.68, 2.5)], segs=32, caps=False, name="gripRib")

# swivel: angled back and down out of the housing, hex nut, black hose ferrule
sw_dir = Vector((-math.cos(math.radians(42)), -math.sin(math.radians(42))))     # (f, u)
def SW(t):
    return (-8.0 + sw_dir.x * t, -0.4 + sw_dir.y * t)
tube("NzBody", [P(*SW(0.0)), P(*SW(2.6))], 1.62 * S, segs=24, name="swivel")
tube("NzBody", [P(*SW(2.6)), P(*SW(4.2))], 2.0 * S, segs=6, name="hex")
tube("NzBody", [P(*SW(4.2)), P(*SW(4.8))], 1.7 * S, segs=24, name="collar")
tube("NzRubber", [P(*SW(4.8)), P(*SW(7.6))], [1.6 * S, 1.5 * S], segs=24, name="ferrule")
he = SW(7.6)
FRAMES["HoseEnd"] = dict(pos=[0.0, he[1] * S, -he[0] * S], axis=[0.0, sw_dir.y, -sw_dir.x])

# trigger lever under the handle and the hand guard loop
loft("NzSteel", [(8.6, -3.2, 0.7, 0.34, 4), (6.0, -3.7, 0.78, 0.36, 4), (1.0, -4.2, 0.78, 0.34, 4),
                 (-4.5, -4.5, 0.74, 0.32, 4), (-5.8, -4.35, 0.6, 0.3, 4)], segs=20, name="lever")
tube("NzBody", catmull([P(10.2, -2.6), P(9.6, -5.6), P(8.0, -7.2), P(3.0, -7.7), P(-4.0, -7.4), P(-7.6, -6.3), P(-9.0, -4.4), P(-8.8, -1.6)], 6),
     0.55 * S, segs=12, name="guard")
# lever pivot boss on each side of the head
for r in (-3.05, 3.05):
    tube("NzBody", [P(8.6, -2.2, r - 0.25 * math.copysign(1, r)), P(8.6, -2.2, r + 0.25 * math.copysign(1, r))], 0.75 * S, segs=16, name="boss")

# spout: straight out of the nose, 20-degree bend, 11 cm leg; hold-open ring near the tip
BEND = math.radians(20)
R_BEND = 4.0
spout = []
f0, u0 = 14.4, -0.25
for i in range(5):
    spout.append((f0 + i * 1.0, u0))
fb, ub = spout[-1]
for i in range(1, 9):
    a = BEND * i / 8
    spout.append((fb + R_BEND * math.sin(a), ub - R_BEND * (1 - math.cos(a))))
fe, ue = spout[-1]
d = (math.cos(BEND), -math.sin(BEND))
LEG = 11.0
for i in range(1, 12):
    spout.append((fe + d[0] * LEG * i / 11, ue + d[1] * LEG * i / 11))
tip_f, tip_u = spout[-1]
rads = [1.05 * S] * (len(spout) - 1) + [0.88 * S]
tube("NzSteel", [P(f, u) for f, u in spout], rads, segs=20, name="spout")
ring_at = (tip_f - d[0] * 3.2, tip_u - d[1] * 3.2)
torus("NzSteel", P(*ring_at), Vector((0, -d[0], d[1])), 1.25 * S, 0.22 * S, segs=24, rsegs=8, name="holdring")
# spring wire coils just behind the ring (the anti-drip spring on real spouts)
coil = []
for i in range(0, 121):
    a = i / 120 * 2 * math.pi * 5
    t = 4.0 + i / 120 * 3.0
    cf, cu = tip_f - d[0] * t, tip_u - d[1] * t
    nrm = Vector((0, -d[1], -d[0]))   # (f,u) normal
    v = P(cf, cu) + (Vector((-1, 0, 0)) * math.cos(a) + Vector((0, -d[1] * -1, 0)) * 0) * 0
    # local frame around the spout leg
    ax = Vector((0, -d[0], d[1])).normalized()
    e1 = Vector((1, 0, 0)); e2 = ax.cross(e1)
    coil.append(P(cf, cu) + (e1 * math.cos(a) + e2 * math.sin(a)) * 1.2 * S)
tube("NzSteel", coil, 0.12 * S, segs=6, name="spring")
# rubber splash guard around the root of the spout
loft("NzRubber", [(14.0, -0.2, 2.25, 2.25, 2), (14.6, -0.22, 2.35, 2.35, 2), (15.4, -0.24, 1.9, 1.9, 2), (16.6, -0.25, 1.3, 1.3, 2)], segs=28, name="splash")

# insertion frame: 6.5 cm of the spout goes down the filler neck
INS = 6.5
tp = (tip_f - d[0] * INS, tip_u - d[1] * INS)
FRAMES["Tip"] = dict(pos=[0.0, tp[1] * S, -tp[0] * S], look=[0.0, d[1], -d[0]], up=[0.0, math.cos(BEND), -math.sin(BEND)])
FRAMES["TipEnd"] = dict(pos=[0.0, tip_u * S, -tip_f * S])

# ---------------------------------------------------------------- pump boot (cm, boot frame: -Z = into the boot)
def boot():
    segs = 32
    bm = bmesh.new()
    def ring(f, hw, hh, n=3.2):
        return [bm.verts.new(P(f, superellipse(hw, hh, n, 2 * math.pi * k / segs)[1], superellipse(hw, hh, n, 2 * math.pi * k / segs)[0])) for k in range(segs)]
    outer = [ring(-0.6, 3.9, 3.5), ring(0.4, 3.7, 3.3), ring(11.0, 3.4, 3.0), ring(12.0, 3.1, 2.7)]
    inner = [ring(-0.6, 3.1, 2.7), ring(0.6, 2.75, 2.4), ring(10.4, 2.6, 2.25)]
    def bridge(a, b):
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    for i in range(len(outer) - 1):
        bridge(outer[i], outer[i + 1])
    bridge(inner[0], outer[0])                    # lip
    for i in range(len(inner) - 1):
        bridge(inner[i + 1], inner[i])
    c = bm.verts.new(P(12.0, 0)); ci = bm.verts.new(P(10.4, 0))
    for k in range(segs):
        bm.faces.new((outer[-1][k], outer[-1][(k + 1) % segs], c))
        bm.faces.new((inner[-1][(k + 1) % segs], inner[-1][k], ci))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    link("boot", bm, "Boot")
boot()

# ---------------------------------------------------------------- filler neck (studs, flap frame: +Z out of the body)
def disc_ring(grp, r0, r1, z0, z1, segs=40, name="ring"):
    """Annulus solid between radii r0..r1 from z0 to z1 (flap frame, studs)."""
    bm = bmesh.new()
    def circ(r, z):
        return [bm.verts.new(Q(r * math.cos(2 * math.pi * k / segs), r * math.sin(2 * math.pi * k / segs), z)) for k in range(segs)]
    rings = [circ(r1, z0), circ(r1, z1), circ(r0, z1), circ(r0, z0)] if r0 > 0 else [circ(r1, z0), circ(r1, z1)]
    for i in range(len(rings) - (0 if r0 > 0 else 1)):
        a, b = rings[i], rings[(i + 1) % len(rings)]
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    if r0 <= 0:
        c = bm.verts.new(Q(0, 0, z1))
        for k in range(segs):
            bm.faces.new((rings[1][k], rings[1][(k + 1) % segs], c))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return link(name, bm, grp)

# relative to the pocket floor at the neck (Studio adds the floor height there)
disc_ring("NeckCollar", 0.082, 0.150, 0.0, 0.034, name="collar")
torus("NeckCollar", Q(0, 0, 0.034), Q(0, 0, 1), 0.116, 0.034, segs=40, rsegs=10, name="collarRoll")
disc_ring("NeckRing", 0.070, 0.086, -0.02, 0.040, name="neckring")
disc_ring("NeckHole", 0.0, 0.072, -0.06, 0.004, name="hole")
# the filler cap, clipped to the inside of the open door (ribbed grip, tether lug)
disc_ring("FlapCap", 0.0, 0.118, 0.0, 0.050, segs=40, name="capbase")
disc_ring("FlapCap", 0.0, 0.092, 0.050, 0.082, segs=40, name="captop")
for k in range(12):
    a = 2 * math.pi * k / 12
    c = Q(0.106 * math.cos(a), 0.106 * math.sin(a), 0)
    tube("FlapCap", [c + Q(0, 0, 0.052), c + Q(0, 0, 0.078)], 0.012, segs=6, name="caprib")

# ---------------------------------------------------------------- per-car flap pieces
BODY = {"toro_v12": "Toro9", "strada_s": "M4", "strada_gt": "GT", "kaze_rs": "R34", "bowling_c7": "C7", "goteborg_gl": "V240", "goteborg_turbo": "V240T"}
flaps = json.load(open(os.path.join(OUT, "flaps.json")))
FLAPS = {}


def heightfield(fd):
    nu, nv, z = fd["nu"], fd["nv"], fd["z"]
    g = [[z[j * nu + i] for i in range(nu)] for j in range(nv)]
    # drop spikes (rays that slipped between triangles): replace by the median of the 3x3 neighbourhood
    out = [row[:] for row in g]
    for j in range(nv):
        for i in range(nu):
            nb = sorted(g[jj][ii] for jj in range(max(0, j - 1), min(nv, j + 2)) for ii in range(max(0, i - 1), min(nu, i + 2)))
            m = nb[len(nb) // 2]
            if abs(g[j][i] - m) > 0.012:
                out[j][i] = m
    u0, v0, st = fd["u0"], fd["v0"], fd["step"]
    def H(u, v):
        x = min(max((u - u0) / st, 0), nu - 1.001); y = min(max((v - v0) / st, 0), nv - 1.001)
        i, j = int(x), int(y); fx, fy = x - i, y - j
        return (out[j][i] * (1 - fx) * (1 - fy) + out[j][i + 1] * fx * (1 - fy) + out[j + 1][i] * (1 - fx) * fy + out[j + 1][i + 1] * fx * fy)
    return H


def patch(grp, H, hw, hh, n, s0, s1, dz, name, segs=72, rings=8, skirt=None, thick=None):
    """Conforming patch between outline scales s0..s1 (0 = full disc), lifted dz off the skin. skirt: depth of an edge
    wall down into the body; thick: make a closed slab of this thickness (the door)."""
    bm = bmesh.new()
    def V(s, k, extra=0.0):
        u, v = superellipse(hw * s, hh * s, n, 2 * math.pi * k / segs)
        return Q(u, v, H(u, v) + dz + extra)
    scales = [s0 + (s1 - s0) * i / rings for i in range(rings + 1)]
    def sheet(extra, flip):
        grid = []
        centre = None
        for s in scales:
            if s <= 1e-6:
                centre = bm.verts.new(Q(0, 0, H(0, 0) + dz + extra)); grid.append(None)
            else:
                grid.append([bm.verts.new(V(s, k, extra)) for k in range(segs)])
        for i in range(len(grid) - 1):
            a, b = grid[i], grid[i + 1]
            for k in range(segs):
                k2 = (k + 1) % segs
                if a is None:
                    f = (centre, b[k], b[k2])
                else:
                    f = (a[k], b[k], b[k2], a[k2])
                bm.faces.new(f[::-1] if flip else f)
        return grid
    top = sheet(0.0, True)
    if thick:
        bot = sheet(-thick, False)
        for gi in ([0] if s0 > 1e-6 else []) + [len(scales) - 1]:
            a, b = top[gi], bot[gi]
            for k in range(segs):
                k2 = (k + 1) % segs
                bm.faces.new((a[k], a[k2], b[k2], b[k]))
    if skirt:
        e = top[-1]
        low = [bm.verts.new(V(scales[-1], k, -skirt)) for k in range(segs)]
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((e[k], e[k2], low[k2], low[k]))
    if thick:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    else:
        # open sheet: faces look out of the body (+Z flap = +Y Blender); the skirt wall looks away from the centre
        bm.normal_update()
        for f in bm.faces:
            c = f.calc_center_median()
            want = Vector((0, 1, 0)) if abs(f.normal.y) > 0.5 else Vector((c.x, 0, c.z)).normalized()
            if f.normal.dot(want) < 0:
                f.normal_flip()
    return link(name, bm, grp)


for cid, fd in flaps.items():
    b = BODY[cid]
    H = heightfield(fd)
    hw, hh, n = fd["w"] / 2, fd["h"] / 2, fd["n"]
    for g, tint, metal, rough in ((f"Floor{b}", (0.016, 0.016, 0.017), 0, 0.7), (f"Rim{b}", (0.05, 0.05, 0.053), 0, 0.55), (f"Door{b}", (0.5, 0.5, 0.5), 0, 0.3)):
        K.group(g, None, 4.0, tint, metal=metal, rough=rough)
    patch(f"Floor{b}", H, hw, hh, n, 0.0, 0.93, 0.010, f"floor{b}", skirt=0.05)
    patch(f"Rim{b}", H, hw, hh, n, 0.86, 1.0, 0.016, f"rim{b}", rings=3, skirt=0.06)
    patch(f"Door{b}", H, hw * 0.985, hh * 0.985, n, 0.0, 1.0, 0.0, f"door{b}", thick=0.03)
    hinge = 1 if True else -1
    FLAPS[b] = dict(cf=fd["cf"], w=fd["w"], h=fd["h"], neckZ=H(0, 0), hingeZ_pos=H(hw, 0), hingeZ_neg=H(-hw, 0), side=fd["side"])

K.box("Ref", -0.05, 0.05, -0.05, 0.05, -0.05, 0.05, "ref")


# ---------------------------------------------------------------- finish: one smooth-shaded mesh per group
def finish():
    merged = []
    for g, info in K.GROUPS.items():
        objs = [o for o in info["objs"] if o.name in bpy.context.scene.objects]
        if not objs:
            continue
        bm = bmesh.new()
        for o in objs:
            me = K._bake_modifiers(o)
            bm.from_mesh(me)
            bpy.data.meshes.remove(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.00005)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        me = bpy.data.meshes.new(f"Nozzle_{g}")
        bm.to_mesh(me); bm.free()
        mo = bpy.data.objects.new(f"Nozzle_{g}", me)
        bpy.context.scene.collection.objects.link(mo)
        mo.data.materials.append(K._material(g, info))
        for o in objs:
            bpy.data.objects.remove(o)
        info["objs"] = []
        bpy.ops.object.select_all(action="DESELECT")
        mo.select_set(True); bpy.context.view_layer.objects.active = mo
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40), keep_sharp_edges=True)
        merged.append(mo)
    return merged


objs = finish()
print("TRIS", {o.name: len(o.data.polygons) for o in objs})
if EXPORT:
    K.export("Nozzle", objs)
    with open(os.path.join(OUT, "Nozzle.json"), "w") as f:
        json.dump(dict(frames=FRAMES, flaps=FLAPS), f, indent=1)
    print("EXPORTED")
if os.environ.get("SKIP_RENDER") != "1":
    # only the nozzle in the studio shots, lifted off the ground plane
    for o in objs:
        if not o.name.startswith("Nozzle_Nz"):
            o.hide_render = True
        o.location.z += 1.0
    c = P(4, -1) + Vector((0, 0, 1.0))
    K.render("Nozzle", {
        "side": (c + Vector((-4.5, 0, 0.3)), c, 60),
        "three": (c + Vector((-3.0, -2.6, 1.4)), c, 60),
        "top": (c + Vector((-1.2, 0.8, 3.8)), c, 60),
    }, size=(1200, 800), samples=64)
