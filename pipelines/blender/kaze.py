# Kaze RS: a mid-2000s rally-bred four-door turbo sedan in widebody time-attack trim (RBXfun's own design, in the
# spirit of the great Japanese homologation sedans). Real dimensions (metres): 4.50 L x 1.86 W (over the bolt-on
# flares) x 1.42 H, 2.625 m wheelbase, 265/35 R18 on forged six-spoke wheels. AWD, 2.0 turbo four.
# Upright glasshouse, wedge nose with a huge mesh mouth and visible intercooler, vented bonnet, riveted box flares,
# pedestal GT wing, finned diffuser, clear tail lamps with round elements.
# +X forward, +Y left, +Z up, ground z = 0, origin at the centre of the wheelbase. Left-hand drive.
# Run: blender --background --factory-startup --python kaze.py   (env as strada.py; NO_BAKE=1 skips the cabin bake)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
import gunlib as G
import carkit as K
import trim as T
import cabin as C

G.reset()
G._mats.clear()
PAINT = (0.62, 0.63, 0.65)        # cool silver (the catalog recolours it)
G.mat("Paint", PAINT, metal=0.6, rough=0.22)
_pb = G._mats["Paint"].node_tree.nodes.get("Principled BSDF")
for _k, _v in (("Coat Weight", 1.0), ("Coat Roughness", 0.03)):
    if _k in _pb.inputs:
        _pb.inputs[_k].default_value = _v
G.mat("Glass", (0.02, 0.025, 0.03), metal=0.0, rough=0.03, alpha=0.4)
G.mat("Trim", (0.012, 0.012, 0.013), metal=0.1, rough=0.4)
G.mat("Rubber", (0.015, 0.015, 0.016), metal=0.0, rough=0.8)
G.mat("Carbon", (0.03, 0.03, 0.032), metal=0.1, rough=0.6)
G.mat("Under", (0.008, 0.008, 0.008), metal=0.0, rough=0.9)
G.mat("Interior", (0.035, 0.034, 0.033), metal=0.0, rough=0.85)
G.mat("Leather", (0.04, 0.035, 0.032), metal=0.0, rough=0.55)
G.mat("Lens", (0.75, 0.78, 0.82), metal=0.0, rough=0.02, alpha=0.25)
G.mat("Tail", (0.32, 0.01, 0.012), metal=0.0, rough=0.15)
G.mat("Plate", (0.72, 0.72, 0.69), metal=0.0, rough=0.5)
G.mat("Mirror", (0.30, 0.32, 0.35), metal=1.0, rough=0.02)
G.mat("Reverse", (0.80, 0.81, 0.83), metal=0.0, rough=0.05, alpha=0.6)
G.mat("Amber", (0.9, 0.42, 0.02), metal=0.0, rough=0.2)
G.mat("Metal", (0.55, 0.56, 0.58), metal=1.0, rough=0.25)
G.mat("Chrome", (0.85, 0.85, 0.87), metal=1.0, rough=0.08)
G.mat("Tire", (0.02, 0.02, 0.02), metal=0.0, rough=0.88)
G.mat("Rim", (0.42, 0.31, 0.15), metal=1.0, rough=0.3)          # bronze forged wheels
G.mat("RimDark", (0.03, 0.03, 0.03), metal=0.6, rough=0.5)
G.mat("Lip", (0.85, 0.85, 0.86), metal=1.0, rough=0.06)
G.mat("Disc", (0.32, 0.32, 0.33), metal=0.9, rough=0.45)
G.mat("Caliper", (0.55, 0.40, 0.05), metal=0.3, rough=0.35)      # gold four-pot calipers
_p = G._mats["Tail"].node_tree.nodes.get("Principled BSDF")
if "Emission Color" in _p.inputs:
    _p.inputs["Emission Color"].default_value = (1.0, 0.04, 0.03, 1); _p.inputs["Emission Strength"].default_value = 0.6

FRONT, REAR = 2.27, -2.23
AXF, AXR = 1.3125, -1.3125
TF, TR = 0.785, 0.79
RF, RR = 0.322, 0.322            # 265/35 R18
WF, WR = 0.265, 0.265
RIM = 0.2286
ARCH = 0.05                      # wheel opening clearance over the tyre

# ----------------------------------------------------------------------------- sections
# x, zb, zTop, wMax, zMid, wSh, zSh, wDeck, zDeck, wFacet, zFacet, wGH, zGH, wRoof, zRoof, wSill
S = K.Sections([
    (2.27, 0.250, 0.620, 0.810, 0.420, 0.795, 0.540, 0.730, 0.590, 0.500, 0.610, 0.330, 0.615, 0.160, 0.618, 0.770),
    (2.15, 0.150, 0.690, 0.875, 0.440, 0.865, 0.610, 0.815, 0.665, 0.560, 0.680, 0.380, 0.685, 0.180, 0.688, 0.835),
    (1.90, 0.150, 0.745, 0.890, 0.460, 0.880, 0.680, 0.835, 0.730, 0.580, 0.742, 0.400, 0.744, 0.190, 0.745, 0.855),
    (1.3125, 0.150, 0.825, 0.895, 0.480, 0.885, 0.750, 0.845, 0.810, 0.600, 0.822, 0.420, 0.824, 0.210, 0.825, 0.860),
    (0.90, 0.150, 0.885, 0.893, 0.480, 0.884, 0.780, 0.842, 0.870, 0.640, 0.880, 0.500, 0.883, 0.320, 0.885, 0.860),
    (0.82, 0.150, 0.905, 0.893, 0.480, 0.884, 0.785, 0.836, 0.900, 0.790, 0.935, 0.765, 0.945, 0.710, 0.950, 0.860),
    (0.45, 0.150, 1.130, 0.895, 0.500, 0.884, 0.795, 0.832, 0.920, 0.800, 0.955, 0.785, 0.968, 0.700, 1.120, 0.860),
    (0.05, 0.150, 1.370, 0.897, 0.510, 0.885, 0.800, 0.832, 0.928, 0.800, 0.960, 0.785, 0.975, 0.655, 1.330, 0.860),
    (-0.25, 0.150, 1.415, 0.898, 0.520, 0.886, 0.800, 0.833, 0.930, 0.800, 0.962, 0.785, 0.977, 0.640, 1.365, 0.860),
    (-0.80, 0.150, 1.405, 0.899, 0.520, 0.887, 0.805, 0.834, 0.935, 0.800, 0.968, 0.783, 0.983, 0.635, 1.360, 0.860),
    (-1.10, 0.150, 1.360, 0.900, 0.520, 0.888, 0.810, 0.834, 0.940, 0.795, 0.975, 0.775, 0.990, 0.630, 1.310, 0.860),
    (-1.3125, 0.152, 1.280, 0.900, 0.520, 0.888, 0.815, 0.835, 0.945, 0.780, 0.985, 0.740, 1.000, 0.600, 1.240, 0.860),
    (-1.58, 0.160, 1.105, 0.896, 0.520, 0.884, 0.820, 0.830, 0.950, 0.700, 1.030, 0.500, 1.050, 0.300, 1.070, 0.858),
    (-1.85, 0.180, 1.075, 0.888, 0.530, 0.876, 0.820, 0.820, 0.950, 0.620, 1.045, 0.420, 1.052, 0.200, 1.055, 0.850),
    (-2.10, 0.220, 1.050, 0.875, 0.550, 0.864, 0.805, 0.808, 0.935, 0.580, 1.028, 0.400, 1.033, 0.190, 1.037, 0.838),
    (-2.23, 0.300, 1.010, 0.850, 0.570, 0.840, 0.790, 0.780, 0.910, 0.550, 0.990, 0.360, 0.995, 0.170, 0.998, 0.810),
])


def flare(x):
    """Bolt-on box flares: flat-topped swell over each axle with a quick roll-off at the ends."""
    return 0.045 * (1 - K.smoothstep(0.36, 0.52, abs(x - AXF))) + 0.048 * (1 - K.smoothstep(0.36, 0.52, abs(x - AXR)))


def ring(x):
    zb, zTop, wMax, zMid, wSh, zSh, wDeck, zDeck, wFacet, zFacet, wGH, zGH, wRoof, zRoof, wSill = [S(c, x) for c in range(1, 16)]
    fl = flare(x)
    wMax += fl; wSh += fl * 0.85; wSill += fl * 0.6
    # bonnet and boot lid: one smooth crown from the deck crease to the centre line
    lid = K.smoothstep(0.84, 1.0, x) + (1 - K.smoothstep(-1.62, -1.50, x))
    if lid > 0:
        crown = max(zTop, zDeck + 0.03)
        def cz(w, z0):
            t = min(w / wDeck, 1.0)
            return z0 + lid * ((zDeck + (crown - zDeck) * (1 - t * t)) - z0)
        zFacet, zGH, zRoof = cz(wFacet, zFacet), cz(wGH, zGH), cz(wRoof, zRoof)
        zTop = zTop + lid * (crown - zTop)
        r2 = max(wRoof - 0.07, 0.04)
        mid = (r2, cz(r2, zRoof + (zTop - zRoof) * 0.45)); cen = (wRoof * 0.5, cz(wRoof * 0.5, zTop - 0.004))
    else:
        mid = (max(wRoof - 0.07, 0.04), zRoof + (zTop - zRoof) * 0.45); cen = (wRoof * 0.5, zTop - 0.004)
    return [
        (0.0, zb),
        (wSill - 0.07, zb),
        (wSill, zb + 0.07),
        ((wSill + wMax) / 2 + 0.01, zb + (zMid - zb) * 0.55),
        (wMax, zMid),
        (wSh, zSh),
        (wDeck, zDeck),
        (wFacet, zFacet),
        (wGH, zGH),
        (wRoof, zRoof),
        mid,
        cen,
        (0.0, zTop),
    ]


WIN = (-1.30, 0.80)               # side glass from the A-pillar to the C-pillar
PILLARS = ((-0.25, -0.16), (-1.02, -0.985))   # B-pillar, rear door / fixed quarter divider
WS = (0.02, 0.84)
RW = (-1.60, -1.12)
CABIN = (-1.60, 0.84)


def mat_for(x, seg):
    if seg in (0, 1):
        return "Under"
    if seg in (2, 3, 4, 5, 6):
        return "Paint"
    inwin = WIN[0] < x < WIN[1]
    if seg == 7:
        return "Rubber" if inwin else "Paint"
    if seg == 8:
        if not inwin:
            return "Paint"
        if any(lo < x < hi for lo, hi in PILLARS) or x < WIN[0] + 0.03 or x > WIN[1] - 0.03:
            return "Trim"
        return "Glass"
    if seg == 9:
        return "Trim" if inwin else "Paint"
    for lo, hi in (WS, RW):
        if lo + 0.035 < x < hi - 0.03:
            return "Glass"
        if lo < x < hi:
            return "Trim"
    return "Paint"


def crease_fn(kk, x):
    c = {1: 0.85, 2: 0.3, 3: 0.15, 5: 0.65, 6: 0.25}.get(kk, 0.0)      # crisp shoulder line, the sedan's one hard edge
    if kk in (8, 9):
        c = 0.7 if CABIN[0] < x < CABIN[1] else 0.0
    return c


stations = []
x = FRONT
while x > REAR + 1e-6:
    stations.append(round(x, 4))
    x -= 0.035 if (x > 2.0 or x < -1.95) else 0.05
stations.append(REAR)
stations = sorted(set(stations), reverse=True)
materials = ["Paint", "Glass", "Trim", "Rubber", "Carbon", "Under"]
body = K.build_body(stations, ring, mat_for, materials, FRONT, REAR, crease_fn, subd=int(os.environ.get("SUBD", "2")),
                    nose=((0.012, 0.95), (0.022, 0.78)), tail=((0.008, 0.96), (0.015, 0.8)), end_crease=0.8)
tr0 = K.tree(body)


def top_z(tr, x, y):
    loc, _, _, _ = tr.ray_cast(Vector((x, y, 3)), Vector((0, 0, -1)))
    return loc.z if loc else 0.8


def side_hit(tr, x, z, s):
    """Point and normal on the body side (s = +1 left, -1 right) at (x, z)."""
    loc, nrm, _, _ = tr.ray_cast(Vector((x, s * 2.0, z)), Vector((0, -s, 0)))
    return loc, nrm


def rear_x(tr, y, z):
    loc, _, _, _ = tr.ray_cast(Vector((-3.5, y, z)), Vector((1, 0, 0)))
    return loc.x if loc else REAR


def surface_pocket(name, outline, depth, tr):
    """Cutter that follows the skin from above; its floor sits `depth` below it."""
    bm = bmesh.new()
    lo = [bm.verts.new((u, v, top_z(tr, u, v) - depth)) for (u, v) in outline]
    hi = [bm.verts.new((u, v, top_z(tr, u, v) + 0.4)) for (u, v) in outline]
    n = len(outline)
    bm.faces.new(lo); bm.faces.new(list(reversed(hi)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(G._mats["Trim"]); o["group"] = "Cut"
    return o


# ----------------------------------------------------------------------------- openings
VENT = [(1.62, -0.27), (1.62, 0.27), (1.36, 0.33), (1.36, -0.33)]          # bonnet extractor (x, y)
cutters = []
# the big trapezoid mouth, an upper grille slot and corner intakes
cutters.append(K.prism("mouth", [(-0.52, 0.27), (0.52, 0.27), (0.58, 0.50), (-0.58, 0.50)], "x", 2.08, 2.60, "Trim"))
cutters.append(K.prism("uppergrille", [(-0.22, 0.565), (0.22, 0.565), (0.20, 0.625), (-0.20, 0.625)], "x", 2.12, 2.60, "Trim"))
for side in (1, -1):
    # fender vent behind the front wheel
    fv = [(0.83, 0.46), (0.95, 0.46), (0.98, 0.62), (0.87, 0.62)]
    y0, y1 = (0.84, 1.3) if side > 0 else (-1.3, -0.84)
    cutters.append(K.prism(f"fendervent{side}", fv, "y", y0, y1, "Trim"))
cutters.append(surface_pocket("bonnetvent", VENT, 0.045, tr0))
# rear: the diffuser tunnel through the bottom of the bumper
K.cut(body, cutters if not os.environ.get("SKIPCUT") else [])
K.arch_cut(body, [(AXF, RF, RF + ARCH), (AXR, RR, RR + ARCH)], ymin=0.62)
tr = K.tree(body)


def arch_lip(ax, r, zc, side, name):
    bm = bmesh.new()
    U, V, tube = 56, 10, 0.017
    rows = []
    for i in range(U + 1):
        a = math.radians(-10 + 200 * i / U)
        c = Vector((ax + math.cos(a) * r, 0, zc + math.sin(a) * r))
        loc, nrm, _, _ = tr0.ray_cast(Vector((c.x, side * 2.0, c.z + 0.03 * math.sin(a))), Vector((0, -side, 0)))
        y = (loc.y if loc else side * 0.92) - side * 0.006
        radial = Vector((math.cos(a), 0, math.sin(a)))
        rows.append([bm.verts.new(Vector((c.x, y, c.z)) + radial * (math.cos(2 * math.pi * j / V) * tube) + Vector((0, side, 0)) * (math.sin(2 * math.pi * j / V) * tube * 0.7)) for j in range(V)])
    for i in range(U):
        for j in range(V):
            bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][(j + 1) % V], rows[i][(j + 1) % V]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(G._mats["Paint"]); o["group"] = "Paint"


for ax, zc in ((AXF, RF), (AXR, RR)):
    for side in (1, -1):
        arch_lip(ax, RF + ARCH, zc, side, f"lip{ax}{side}")
        # bolt-on flare: a seam where it meets the body, and a ring of rivets along the lip
        seam = [(ax + math.cos(math.radians(a)) * (RF + ARCH + 0.09), zc + math.sin(math.radians(a)) * (RF + ARCH + 0.09)) for a in range(6, 175, 6)]
        seam = [(ax - (RF + ARCH + 0.09), 0.20)] + list(reversed(seam)) + [(ax + RF + ARCH + 0.09, 0.20)]
        for k, q in enumerate(K.strip(seam, 0.005)):
            K.project_poly(tr, f"flareseam{ax}{side}{k}", q if side > 0 else list(reversed(q)), "y", -side, 0.0015, "Under", "Under", cuts=1)
        for a in range(12, 171, 13):
            px = ax + math.cos(math.radians(a)) * (RF + ARCH + 0.045)
            pz = zc + math.sin(math.radians(a)) * (RF + ARCH + 0.045)
            loc, nrm = side_hit(tr, px, pz, side)
            if loc is None:
                continue
            G.cyl(f"rivet{ax}{side}{a}", loc - nrm * 0.002, loc + nrm * 0.0055, 0.0085, G._mats["Metal"], "Metal", segs=10, bevel=0.002)


def shrink(outline, f):
    cx = sum(p[0] for p in outline) / len(outline); cy = sum(p[1] for p in outline) / len(outline)
    return [(cx + (u - cx) * f, cy + (v - cy) * f) for (u, v) in outline]


# ----------------------------------------------------------------------------- front: swept headlamps, mesh mouth with intercooler, canards, splitter
LAMP = [(2.235, 0.27), (2.225, 0.62), (2.16, 0.80), (2.00, 0.865), (1.91, 0.84), (1.98, 0.68), (2.12, 0.33)]
for side in (1, -1):
    s = side
    K.project_poly(tr, f"headbezel{s}", K.mirror_outline(LAMP, s, 1), "z", -1, 0.002, "Trim", "Trim", cuts=6)
    K.project_poly(tr, f"headinner{s}", K.mirror_outline(shrink(LAMP, 0.86), s, 1), "z", -1, 0.0035, "Under", "Under", cuts=6)
    for (px, py, pr) in ((2.165, 0.68, 0.052), (2.12, 0.53, 0.046), (2.03, 0.78, 0.034)):
        K.project_poly(tr, f"projring{s}{px}", [(px + math.cos(a) * pr, s * py + math.sin(a) * pr) for a in [2 * math.pi * i / 32 for i in range(32)]][::s], "z", -1, 0.005, "Chrome", "Chrome", cuts=1)
        K.project_poly(tr, f"projlens{s}{px}", [(px + math.cos(a) * pr * 0.68, s * py + math.sin(a) * pr * 0.68) for a in [2 * math.pi * i / 32 for i in range(32)]][::s], "z", -1, 0.0065, "Lens", "Lens", cuts=1)
    # amber strip along the inner edge of the lamp, and a side marker on the bumper corner
    K.project_poly(tr, f"headamber{s}", K.mirror_outline([(2.225, 0.30), (2.225, 0.40), (2.17, 0.41), (2.15, 0.33)], s, 1), "z", -1, 0.006, "Amber", "Amber", cuts=2)
    K.project_poly(tr, f"headlens{s}", K.mirror_outline(LAMP, s, 1), "z", -1, 0.010, "Glass", "Glass", cuts=6)
    K.project_slab(tr, f"sidemarker{s}", [(2.00, 0.47), (2.11, 0.47), (2.11, 0.50), (2.00, 0.50)], "y", -s, 0.0, 0.004, "Amber", "Amber")
    # canards: two carbon blades on each bumper corner
    for z0 in (0.36, 0.43):
        K.rounded(K.prism(f"canard{s}{z0}", K.mirror_outline([(2.22, 0.66), (2.24, 0.70), (2.12, 0.885), (2.06, 0.885), (2.06, 0.84)], s, 1), "z", z0, z0 + 0.008, "Carbon", "Carbon"), 0.003, 2)
    # fog lamp in each corner intake, behind a grille of three bars
    K.project_poly(tr, f"cornerintake{s}", K.mirror_outline([(0.63, 0.27), (0.79, 0.27), (0.81, 0.39), (0.66, 0.41)], s, 0), "x", -1, 0.002, "Under", "Under", cuts=3)
    for k in range(3):
        z = 0.29 + k * 0.035
        K.project_slab(tr, f"cornerbar{s}{k}", K.mirror_outline([(0.645, z), (0.79, z), (0.79, z + 0.008), (0.645, z + 0.008)], s, 0), "x", -1, 0.002, 0.006, "Carbon", "Carbon")
    fx = tr.ray_cast(Vector((3.5, s * 0.725, 0.335)), Vector((-1, 0, 0)))[0].x
    G.cyl(f"fog{s}", (fx - 0.01, s * 0.725, 0.335), (fx + 0.012, s * 0.725, 0.335), 0.040, G._mats["Lens"], "Lens", segs=28, bevel=0.003)
    G.cyl(f"fogring{s}", (fx - 0.012, s * 0.725, 0.335), (fx + 0.008, s * 0.725, 0.335), 0.048, G._mats["Chrome"], "Chrome", segs=28, bevel=0.003)
# intercooler core seen through the mesh: alloy end tanks, finned core, mesh in front
G.box("intercooler", 2.00, 2.05, -0.50, 0.50, 0.28, 0.49, G._mats["Metal"], "Metal", bevel=0.004)
for k in range(17):
    z = 0.29 + k * 0.012
    G.box(f"icfin{k}", 2.049, 2.053, -0.48, 0.48, z, z + 0.0035, G._mats["Under"], "Under", bevel=0)
for k in range(13):
    yy = -0.54 + k * 0.09
    G.box(f"meshv{k}", 2.135, 2.145, yy - 0.004, yy + 0.004, 0.27, 0.50, G._mats["Carbon"], "Carbon", bevel=0.001)
for k in range(6):
    z = 0.29 + k * 0.042
    G.box(f"meshh{k}", 2.13, 2.15, -0.58, 0.58, z - 0.004, z + 0.004, G._mats["Carbon"], "Carbon", bevel=0.001)
for k in range(4):
    z = 0.575 + k * 0.014
    G.box(f"upperbar{k}", 2.16, 2.18, -0.21, 0.21, z - 0.003, z + 0.003, G._mats["Carbon"], "Carbon", bevel=0.001)
# maker's badge on the upper grille: a chrome oval with a raised centre
G.cyl("frontbadge", (2.19, 0, 0.596), (2.205, 0, 0.596), 0.034, G._mats["Chrome"], "Chrome", segs=32, bevel=0.003)
bpy.data.objects["frontbadge"].data.transform(Matrix.Translation((2.2, 0, 0.596)) @ Matrix.Diagonal(Vector((1, 1.6, 0.75, 1))) @ Matrix.Translation((-2.2, 0, -0.596)))
K.rounded(K.prism("splitter", [(2.04, 0.86), (2.25, 0.76), (2.30, 0.0), (2.25, -0.76), (2.04, -0.86)], "z", 0.205, 0.23, "Carbon", "Carbon"), 0.01, 2)
C.materials()
C.torus("towfront", (2.255, -0.50, 0.29), (1, 0, 0), 0.03, 0.007, "Tail", "Tail", U=24, V=6)
# bonnet extractor: louvres across the recess, and a NACA-style duct ahead of it
for k in range(8):
    xk = 1.385 + k * 0.03
    yw = 0.27 + (0.33 - 0.27) * (1.62 - xk) / 0.26 - 0.02
    zk = top_z(tr0, xk, 0.0) - 0.012
    o = G.box(f"louvre{k}", -0.008, 0.008, -yw, yw, -0.003, 0.003, G._mats["Carbon"], "Carbon", bevel=0.001)
    o.data.transform(Matrix.Translation((xk, 0, zk)) @ Matrix.Rotation(math.radians(-28), 4, "Y"))
K.project_poly(tr, "naca", [(1.86, -0.07), (1.86, 0.07), (1.70, 0.11), (1.70, -0.11)], "z", -1, 0.002, "Under", "Under", cuts=4)
# windscreen wipers
for k, wy in enumerate((0.34, -0.30)):
    z = top_z(tr, 0.80, wy) + 0.012
    o = G.box(f"wiper{k}", -0.34, 0.34, -0.009, 0.009, -0.006, 0.006, G._mats["Carbon"], "Carbon", bevel=0.002)
    o.data.transform(Matrix.Translation((0.80, wy, z)) @ Matrix.Rotation(math.radians(82), 4, "Z"))

# ----------------------------------------------------------------------------- sides: four doors, handles, mirrors, skirts, fuel flap
for side in (1, -1):
    s = side
    rr = RR + ARCH + 0.03
    rear_edge = [(-0.975, 0.935), (-0.975, 0.72)] + [(AXR + math.cos(math.radians(a)) * rr, RR + math.sin(math.radians(a)) * rr) for a in (55, 40, 25, 10)] + [(AXR + rr, 0.19)]
    lines = [
        [(0.82, 0.18), (0.835, 0.60), (0.80, 0.95)],              # front door, leading edge
        [(-0.205, 0.18), (-0.205, 0.95)],                         # front door, trailing edge (B-pillar)
        [(0.82, 0.19), (-0.205, 0.19)],                           # front door, bottom
        [(-0.235, 0.18), (-0.235, 0.95)],                         # rear door, leading edge
        rear_edge,                                                # rear door, trailing edge round the arch
        [(-0.235, 0.19), (AXR + rr, 0.19)],                       # rear door, bottom
        [(2.18, 0.72), (1.95, 0.78), (1.55, 0.84)],               # bonnet edge on the wing
    ]
    for k, pl in enumerate(lines):
        for q in K.strip(pl, 0.005):
            K.project_poly(tr, f"shut{s}{k}", q if s > 0 else list(reversed(q)), "y", -s, 0.0015, "Under", "Under", cuts=1)
    for hx in (-0.08, -0.84):                                     # pull handles, set into a recess
        loc, nrm = side_hit(tr, hx, 0.875, s)
        if loc is not None:
            K.project_poly(tr, f"handlecup{s}{hx}", [(hx - 0.085, 0.86), (hx + 0.085, 0.86), (hx + 0.085, 0.895), (hx - 0.085, 0.895)], "y", -s, 0.0015, "Under", "Under", cuts=2)
            o = G.box(f"handle{s}{hx}", -0.075, 0.075, -0.007, 0.012, -0.011, 0.011, G._mats["Paint"], "Paint", bevel=0.006)
            o.data.transform(Matrix.Translation(loc) @ Matrix.Scale(s, 4, (0, 1, 0)))
    T.door_mirror(f"mirror{s}", s, (0.70, s * 0.815, 0.965), length=0.20, height=0.11, depth=0.12, paint="Paint", glass="Mirror", stalk="Carbon")
    # carbon side skirt between the arches
    y0, y1 = sorted((s * 0.80, s * 0.905))
    G.profile(f"skirt{s}", [(0.93, 0.115), (-0.93, 0.115), (-0.93, 0.165), (0.93, 0.165)], y0, y1, G._mats["Carbon"], "Carbon", bevel=0.01, segs=2)
K.project_poly(tr, "fuelflap", [(p[0], p[1]) for p in K.circle(-1.66, 0.86, 0.072, 24)], "y", 1, 0.0015, "Paint", "Paint", cuts=2)
for q in K.strip([(p[0], p[1]) for p in K.circle(-1.66, 0.86, 0.075, 24)] + [(-1.66 + 0.075, 0.86)], 0.004):
    K.project_poly(tr, "fuelring", list(reversed(q)), "y", 1, 0.0015, "Under", "Under", cuts=1)
# bonnet and boot shut lines (from above)
for k, pl in enumerate(([(2.18, 0.70), (0.90, 0.75)], [(2.18, -0.70), (0.90, -0.75)], [(0.90, 0.75), (0.90, -0.75)],
                        [(-1.62, 0.72), (-2.14, 0.70)], [(-1.62, -0.72), (-2.14, -0.70)], [(-1.62, 0.72), (-1.62, -0.72)])):
    for q in K.strip(pl, 0.005):
        K.project_poly(tr, f"lid{k}", q, "z", -1, 0.0015, "Under", "Under", cuts=1)
# roof: vortex generator fins along the trailing edge, and a short antenna
for k in range(9):
    yy = -0.48 + k * 0.12
    zr = top_z(tr, -1.06, yy)
    G.profile(f"vg{k}", [(-1.03, zr - 0.006), (-1.10, zr - 0.010), (-1.10, zr + 0.018)], yy - 0.004, yy + 0.004, G._mats["Paint"], "Paint", bevel=0.002)
za = top_z(tr, -0.95, 0.0)
G.cyl("antennabase", (-0.93, 0, za - 0.01), (-0.98, 0, za + 0.02), 0.014, G._mats["Carbon"], "Carbon", r1=0.008, segs=14, bevel=0.003)
G.cyl("antenna", (-0.975, 0, za + 0.015), (-1.20, 0, za + 0.15), 0.003, G._mats["Carbon"], "Carbon", segs=6, bevel=0)

for ax, zc in ((AXF, RF), (AXR, RR)):
    for side in (1, -1):
        y0, y1 = (0.52, 0.90) if side > 0 else (-0.90, -0.52)
        K.liner(ax, zc + ARCH - 0.01, zc, y0, y1, f"liner{ax}{side}")

# ----------------------------------------------------------------------------- rear: clear tail lamps, wing, diffuser, exhaust, plate, lettering
TL_OUT = [(0.42, 0.80), (0.78, 0.80), (0.83, 0.84), (0.825, 0.93), (0.42, 0.945)]
for side in (1, -1):
    s = side
    box = lambda y0, z0, y1, z1: K.mirror_outline([(y0, z0), (y1, z0), (y1, z1), (y0, z1)], s, 0)
    K.project_slab(tr, f"tailbezel{s}", K.mirror_outline(TL_OUT, s, 0), "x", 1, 0.0, 0.010, "Trim", "Trim")
    K.project_slab(tr, f"tailclear{s}", K.mirror_outline([(0.435, 0.81), (0.77, 0.81), (0.815, 0.845), (0.81, 0.92), (0.435, 0.932)], s, 0), "x", 1, 0.008, 0.006, "Reverse", "Reverse")
    # round red elements and their chrome rings, set into the clear lens
    for (cy, cz, cr) in ((0.70, 0.866, 0.046), (0.585, 0.866, 0.046)):
        K.project_slab(tr, f"tailring{s}{cy}", [(s * cy + math.cos(a) * cr, cz + math.sin(a) * cr) for a in [2 * math.pi * i / 36 for i in range(36)]][::s], "x", 1, 0.012, 0.004, "Chrome", "Chrome", step=0.01)
        K.project_slab(tr, f"tailred{s}{cy}", [(s * cy + math.cos(a) * cr * 0.80, cz + math.sin(a) * cr * 0.80) for a in [2 * math.pi * i / 36 for i in range(36)]][::s], "x", 1, 0.014, 0.004, "Tail", "Tail", step=0.01)
    # amber indicator band and the reverse lamp inboard
    K.project_slab(tr, f"tailamber{s}", box(0.46, 0.82, 0.53, 0.86), "x", 1, 0.012, 0.004, "Amber", "Amber")
    K.project_slab(tr, f"tailrev{s}", box(0.46, 0.873, 0.53, 0.912), "x", 1, 0.012, 0.004, "Lens", "Lens")
    # bumper reflectors
    K.project_slab(tr, f"reflector{s}", box(0.69, 0.46, 0.80, 0.485), "x", 1, 0.0, 0.004, "Tail", "Tail")
# boot shut lines on the rear face, a chrome finisher, the lock
for q in K.strip([(0.40, 0.95), (0.40, 0.62), (-0.40, 0.62), (-0.40, 0.95)], 0.005):
    K.project_poly(tr, "bootshut", q, "x", 1, 0.0015, "Under", "Under", cuts=1)
K.project_slab(tr, "bootfinisher", [(-0.38, 0.80), (0.38, 0.80), (0.38, 0.815), (-0.38, 0.815)], "x", 1, 0.0, 0.005, "Chrome", "Chrome")
K.project_slab(tr, "bootlock", [(p[0], p[1]) for p in K.circle(0.0, 0.775, 0.015, 16)], "x", 1, 0.0, 0.006, "Chrome", "Chrome")
# plate recess on the bootlid with two plate lamps above it
K.project_poly(tr, "platerecess", [(-0.28, 0.63), (0.28, 0.63), (0.28, 0.785), (-0.28, 0.785)], "x", 1, 0.0025, "Under", "Under", cuts=4)
K.project_slab(tr, "plate", [(-0.255, 0.645), (0.255, 0.645), (0.255, 0.765), (-0.255, 0.765)], "x", 1, 0.003, 0.004, "Plate", "Plate")
for py in (-0.12, 0.12):
    K.project_slab(tr, f"platelamp{py}", [(py - 0.03, 0.772), (py + 0.03, 0.772), (py + 0.03, 0.781), (py - 0.03, 0.781)], "x", 1, 0.003, 0.004, "Lens", "Lens")
# bumper split line and the tow strap
for q in K.strip([(-0.84, 0.58), (0.84, 0.58)], 0.006):
    K.project_poly(tr, "bumperline", q, "x", 1, 0.0025, "Under", "Under", cuts=2)
C.torus("towrear", (-2.276, 0.55, 0.33), (1, 0, 0), 0.032, 0.008, "Tail", "Tail", U=24, V=6)
# diffuser: a ramp roof inside the tunnel and five fins
G.profile("diffbody", [(-1.90, 0.13), (-2.15, 0.20), (-2.268, 0.235), (-2.268, 0.405), (-2.14, 0.405), (-1.95, 0.22)], -0.845, 0.845, G._mats["Carbon"], "Carbon", bevel=0.002)
for k, yy in enumerate((-0.52, -0.26, 0.0, 0.26, 0.52)):
    G.profile(f"difffin{k}", [(-1.95, 0.15), (-2.265, 0.225), (-2.265, 0.10), (-2.08, 0.10)], yy - 0.006, yy + 0.006, G._mats["Carbon"], "Carbon", bevel=0.002)
# one big titanium-look exhaust through the diffuser
G.cyl("exhaust", (-1.95, -0.39, 0.175), (-2.27, -0.39, 0.175), 0.058, G._mats["Chrome"], "Chrome", segs=40, bevel=0.006)
G.cyl("exhaustin", (-2.20, -0.39, 0.175), (-2.275, -0.39, 0.175), 0.048, G._mats["Under"], "Under", segs=40, bevel=0)
G.cyl("exhaustbaffle", (-2.10, -0.39, 0.175), (-2.12, -0.39, 0.175), 0.048, G._mats["Metal"], "Metal", segs=40, bevel=0)


def lettering(name, text, y_centre, z, size, mat="Chrome"):
    """Raised chrome letters on the rear face, readable from behind (reading toward -y)."""
    bpy.ops.object.text_add()
    t = bpy.context.active_object
    t.data.body = text
    t.data.size = size
    t.data.extrude = 0.0018
    t.data.align_x = "CENTER"; t.data.align_y = "CENTER"
    t.data.space_character = 1.15
    bpy.ops.object.convert(target="MESH")
    o = bpy.context.active_object
    o.name = name
    xr = rear_x(tr, y_centre, z)
    M = Matrix(((0, 0, -1, 0), (-1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    o.data.transform(Matrix.Translation((xr - 0.003, y_centre, z)) @ M)
    o.matrix_world = Matrix.Identity(4)
    o.data.materials.clear(); o.data.materials.append(G._mats[mat]); o["group"] = mat
    return o


lettering("badge_name", "KAZE", 0.25, 0.855, 0.040)
lettering("badge_rs", "RS", -0.30, 0.855, 0.044)


def gt_wing():
    """Pedestal GT wing: an inverted aerofoil blade at ~10 degrees, gurney flap, carbon end plates, two uprights."""
    chord, thick, aoa = 0.30, 0.045, math.radians(10)
    xc, zc = -2.06, 1.31
    foil = [(0.5, 0.0), (0.42, -0.45), (0.25, -0.85), (0.0, -1.0), (-0.25, -0.8), (-0.45, -0.35), (-0.5, -0.02),
            (-0.42, 0.06), (-0.2, 0.12), (0.1, 0.12), (0.35, 0.07)]
    bm = bmesh.new()
    rings = []
    for i in range(33):
        y = -0.86 + 1.72 * i / 32
        rr = []
        for (fx, fz) in foil:
            px, pz = fx * chord, fz * thick
            rx = px * math.cos(aoa) + pz * math.sin(aoa)
            rz = -px * math.sin(aoa) + pz * math.cos(aoa)
            rr.append(bm.verts.new((xc + rx, y, zc + rz)))
        rings.append(rr)
    n = len(foil)
    for i in range(len(rings) - 1):
        for k in range(n):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % n], rings[i + 1][(k + 1) % n], rings[i + 1][k]))
    bm.faces.new(list(reversed(rings[0]))); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("wing"); bm.to_mesh(me); bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new("wing", me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(G._mats["Carbon"]); o["group"] = "Carbon"
    sd = o.modifiers.new("sd", "SUBSURF"); sd.levels = 1
    # gurney flap on the trailing edge
    te_x = xc - 0.5 * chord * math.cos(aoa)
    te_z = zc + 0.5 * chord * math.sin(aoa)
    G.box("gurney", te_x - 0.004, te_x + 0.002, -0.86, 0.86, te_z - 0.002, te_z + 0.022, G._mats["Carbon"], "Carbon", bevel=0.001)
    for s in (1, -1):
        y0, y1 = sorted((s * 0.86, s * 0.872))
        G.profile(f"endplate{s}", [(-1.89, 1.255), (-1.89, 1.33), (-1.94, 1.355), (-2.20, 1.375), (-2.245, 1.35), (-2.24, 1.255), (-2.06, 1.235)],
                  y0, y1, G._mats["Carbon"], "Carbon", bevel=0.003)
        yu0, yu1 = sorted((s * 0.40, s * 0.413))
        zt = top_z(tr, -2.0, s * 0.40)
        G.profile(f"upright{s}", [(-1.94, zt - 0.02), (-2.08, zt - 0.02), (-2.12, 1.29), (-2.10, 1.315), (-2.00, 1.30), (-1.97, 1.27)],
                  yu0, yu1, G._mats["Carbon"], "Carbon", bevel=0.003)
        # base plate where the upright bolts to the boot lid
        G.box(f"wingfoot{s}", -2.09, -1.93, s * 0.4065 - 0.025, s * 0.4065 + 0.025, zt - 0.006, zt + 0.006, G._mats["Carbon"], "Carbon", bevel=0.003)
    # high-level brake lamp under the blade's leading edge
    G.box("thirdbrake", -1.93, -1.92, -0.22, 0.22, 1.255, 1.27, G._mats["Tail"], "Tail", bevel=0.002)


gt_wing()


# ----------------------------------------------------------------------------- forged six-spoke wheels
def tyre(prefix, centre, radius, width, rim_r, side):
    cx, cy, cz = centre
    w = width / 2
    prof = [(rim_r + 0.01, -w * 0.92), (radius - 0.045, -w), (radius - 0.014, -w * 0.96), (radius, -w * 0.82), (radius, w * 0.82),
            (radius - 0.014, w * 0.96), (radius - 0.045, w), (rim_r + 0.01, w * 0.92)]
    bm = bmesh.new()
    segs = 64
    rings = [[bm.verts.new((cx + math.cos(2 * math.pi * s / segs) * r, cy + yy * side, cz + math.sin(2 * math.pi * s / segs) * r)) for (r, yy) in prof] for s in range(segs)]
    for s in range(segs):
        r0, r1 = rings[s], rings[(s + 1) % segs]
        for k in range(len(prof) - 1):
            bm.faces.new((r0[k], r0[k + 1], r1[k + 1], r1[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(prefix + "_tire"); bm.to_mesh(me); bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(prefix + "_tire", me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(G._mats["Tire"]); o["group"] = prefix + "_Tire"


def six_spoke(prefix, centre, radius, width, rim_r, side=1):
    """Forged six-spoke: straight narrow spokes running to a machined lip, deep concave toward the hub."""
    cx, cy, cz = centre
    w = width / 2
    face = cy + side * (w * 0.7)
    tyre(prefix, centre, radius, width, rim_r, side)
    G.cyl(prefix + "_barrel", (cx, cy - side * w * 0.85, cz), (cx, face - side * 0.12, cz), rim_r, G._mats["Rim"], prefix + "_Rim", segs=56, bevel=0.002)
    lip = G.cyl(prefix + "_lip", (cx, face - side * 0.012, cz), (cx, face + side * 0.004, cz), rim_r + 0.012, G._mats["Lip"], prefix + "_Lip", segs=56, bevel=0.003)
    G.boolean_cut(lip, [G.cyl(prefix + "_liphole", (cx, face - side * 0.03, cz), (cx, face + side * 0.03, cz), rim_r - 0.014, G._mats["Rim"], "Cut", segs=56, bevel=0)])
    G.cyl(prefix + "_dish", (cx, face - side * 0.12, cz), (cx, face - side * 0.11, cz), rim_r - 0.004, G._mats["RimDark"], prefix + "_RimDark", segs=48, bevel=0)
    for i in range(6):
        a = 2 * math.pi * i / 6 + math.pi / 2
        bm = bmesh.new()
        inner, outer = 0.075, rim_r - 0.010
        wi, wo = 0.058, 0.034
        prof = [(inner, -wi / 2), (outer, -wo / 2), (outer, wo / 2), (inner, wi / 2)]
        lo = [bm.verts.new((r * math.cos(a) - t * math.sin(a), 0, r * math.sin(a) + t * math.cos(a))) for (r, t) in prof]
        hi = [bm.verts.new((v.co.x, -0.036, v.co.z)) for v in lo]
        bm.faces.new(lo); bm.faces.new(list(reversed(hi)))
        for k in range(4):
            j = (k + 1) % 4
            bm.faces.new((lo[k], lo[j], hi[j], hi[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(f"{prefix}_spoke{i}"); bm.to_mesh(me); bm.free()
        for v in me.vertices:                # deep concave: the hub end sits well back
            r = math.hypot(v.co.x, v.co.z)
            v.co.y -= 0.05 * max(0.0, 1 - (r - inner) / (outer - inner)) ** 1.4
        me.transform(Matrix.Translation((cx, face - side * 0.004, cz)) @ (Matrix.Scale(-1, 4, (0, 1, 0)) if side < 0 else Matrix.Identity(4)))
        o = bpy.data.objects.new(f"{prefix}_spoke{i}", me); bpy.context.scene.collection.objects.link(o)
        o.data.materials.append(G._mats["Rim"]); o["group"] = prefix + "_Rim"
        K.rounded(o, 0.005, 3, 30)
    G.cyl(prefix + "_hub", (cx, face - side * 0.07, cz), (cx, face - side * 0.04, cz), 0.088, G._mats["Rim"], prefix + "_Rim", segs=36, bevel=0.008)
    for k in range(5):
        a = 2 * math.pi * k / 5 + math.pi / 2
        G.cyl(f"{prefix}_nut{k}", (cx + math.cos(a) * 0.055, face - side * 0.044, cz + math.sin(a) * 0.055),
              (cx + math.cos(a) * 0.055, face - side * 0.030, cz + math.sin(a) * 0.055), 0.011, G._mats["Lip"], prefix + "_Lip", segs=6, bevel=0.001)
    G.cyl(prefix + "_cap", (cx, face - side * 0.042, cz), (cx, face - side * 0.030, cz), 0.03, G._mats["RimDark"], prefix + "_RimDark", segs=28, bevel=0.004)
    # drilled two-piece disc with a dark bell, and a big four-pot caliper
    G.cyl(prefix + "_disc", (cx, face - side * 0.10, cz), (cx, face - side * 0.072, cz), rim_r - 0.035, G._mats["Disc"], prefix + "_Disc", segs=48, bevel=0.001)
    G.cyl(prefix + "_dischat", (cx, face - side * 0.105, cz), (cx, face - side * 0.068, cz), 0.095, G._mats["RimDark"], prefix + "_RimDark", segs=32, bevel=0.002)
    ca = math.radians(30 if cx > 0 else 150)
    rr = rim_r - 0.075
    bmc = bmesh.new(); bmesh.ops.create_cube(bmc, size=1); bmesh.ops.scale(bmc, vec=(0.085, 0.06, 0.15), verts=bmc.verts)
    mec = bpy.data.meshes.new(prefix + "_caliper"); bmc.to_mesh(mec); bmc.free()
    mec.transform(Matrix.Translation((cx + math.cos(ca) * rr, face - side * 0.086, cz + math.sin(ca) * rr)) @ Matrix.Rotation(-(ca - math.pi / 2), 4, "Y"))
    cal = bpy.data.objects.new(prefix + "_caliper", mec); bpy.context.scene.collection.objects.link(cal)
    cal.data.materials.append(G._mats["Caliper"]); cal["group"] = "Caliper"
    K.rounded(cal, 0.014, 3)


WHEELS = []
for tag, ax, ty, rad, wid in (("F", AXF, TF, RF, WF), ("R", AXR, TR, RR, WR)):
    six_spoke(f"Wheel{tag}", (ax, ty, rad), rad, wid, RIM, 1)
    WHEELS.append((tag, ax, ty, rad))

# ----------------------------------------------------------------------------- interior: sculpted 2000s rally-sedan cockpit
# Smooth panels (trim.py) baked onto light game meshes. Deep-bolstered buckets with dark red cloth inserts and red stitching.
T.leather("SeatLeather", (0.040, 0.038, 0.037), seams=None)
T.leather("SeatInsert", (0.075, 0.012, 0.012), grain=1600, rough=0.95, seams=None)
T.soft_plastic("DashPlastic", (0.028, 0.028, 0.030), rough=0.7, grain=1100)
T.leather("DashLeather", (0.034, 0.033, 0.033), seams=None, rough=0.65)
T.soft_plastic("DoorPlastic", (0.030, 0.030, 0.032), rough=0.65)
T.leather("DoorLeather", (0.045, 0.042, 0.041), grain=1600, rough=0.9, seams=None)
T.soft_plastic("Headliner", (0.10, 0.10, 0.105), rough=0.95, grain=1400)
DY = 0.38
SW = (0.34, DY, 0.83, math.radians(23))     # column rakes DOWN into the dash: the wheel faces the driver
THREAD = (0.62, 0.10, 0.08)
G.box("floor", -1.60, 0.90, -0.82, 0.82, 0.16, 0.24, G._mats["Carbon"], "Carbon", bevel=0.01)
PROFILE = [(0.82, 0.885), (0.72, 0.90), (0.62, 0.902), (0.55, 0.885), (0.515, 0.84), (0.51, 0.76), (0.52, 0.68), (0.56, 0.605),
           (0.66, 0.56), (0.80, 0.55)]
dash = T.dash("dash", PROFILE, -0.80, 0.80, DY, hood=(0.06, 0.07, 0.05), stack=(0.02, 0.15, 0.07))


def dash_x(y, z):
    dg = bpy.context.evaluated_depsgraph_get()
    ok, loc, n, idx, ob, mw = bpy.context.scene.ray_cast(dg, Vector((0.0, y, z)), Vector((1, 0, 0)))
    assert ok and ob.name == "dash", (y, z, ob.name if ob else None)
    return loc.x


CABIN = {
    "CabinDash": [dash, T.console("console", 0.48, -0.66, 0.13, 0.50)],
    "CabinDoorL": [T.door("doorF1", 1, 0.795, -0.20, 0.78, 0.27, 0.92), T.door("doorR1", 1, 0.80, -0.98, -0.25, 0.27, 0.92, nu=36, nv=30)],
    "CabinDoorR": [T.door("doorF-1", -1, -0.795, -0.20, 0.78, 0.27, 0.92), T.door("doorR-1", -1, -0.80, -0.98, -0.25, 0.27, 0.92, nu=36, nv=30)],
    "CabinRoof": [T.headliner("headliner", -1.05, -0.02, 0.60, 1.355)],
}
for k, s2 in (("CabinSeatL", 1), ("CabinSeatR", -1)):
    parts = T.sport_seat(f"seat{s2}", s2 * DY, 0.12, -0.42, 0.25, 0.46, 1.10, lean=0.17, w=0.52, bolster=0.14)
    T.close_pillow_ends(parts[-1])
    CABIN[k] = parts
GAUGE_X = dash_x(DY, 0.80) - 0.004
xr = dash_x(0.02, 0.70)
SCREEN = C.head_unit("radio", xr - 0.004, 0.02, 0.70, 0.18, 0.10, "00s")
xc = dash_x(0.02, 0.615)
C.climate("climate", xc - 0.004, 0.02, 0.615, 0.20, 0.06)
for vy in (0.70, -0.70, 0.10, -0.06):
    vz = 0.80 if abs(vy) > 0.5 else 0.775
    C.vent_round(f"vent{vy}", (dash_x(vy, vz) - 0.004, vy, vz), 0.042)
C.hazard("hazard", dash_x(0.02, 0.755) - 0.002, 0.02, 0.755)
C.column("column", SW)
C.gear_lever("shift", 0.08, 0.0, 0.50, "00s")
C.handbrake("handbrake", -0.10, 0.0, 0.53, length=0.24)
C.steering_wheel(SW, "90s", accent="Tail")
# rear bench and parcel shelf
G.profile("rearcushion", [(-0.92, 0.28), (-1.30, 0.28), (-1.32, 0.42), (-0.95, 0.45)], -0.66, 0.66, G._mats["Leather"], "Leather", bevel=0.04, segs=3)
G.profile("rearback", [(-1.28, 0.40), (-1.38, 0.42), (-1.52, 0.98), (-1.42, 1.00)], -0.66, 0.66, G._mats["Leather"], "Leather", bevel=0.04, segs=3)
G.box("parcelshelf", -1.75, -1.50, -0.70, 0.70, 0.98, 1.01, G._mats["Interior"], "Interior", bevel=0.01)
print("KAZE FIT gauge_x", round(GAUGE_X, 4), "radio_x", round(xr, 4), "climate_x", round(xc, 4))
TEX_OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out", "tex")
if not os.environ.get("NO_BAKE"):
    for k, objs in CABIN.items():
        st = T.SEAT_STITCHES if "Seat" in k else (None if k == "CabinRoof" else T.CABIN_STITCHES)
        jo, paths = T.bake_atlas("Kaze_" + k, objs, TEX_OUT, size=1024 if k != "CabinRoof" else 512,
                                 samples=int(os.environ.get("BAKE_SAMPLES", "24")), stitches=st, thread=THREAD, low=(k != "CabinRoof"))
        keep = jo.data.materials[0]
        jo.data.materials.clear(); jo.data.materials.append(keep)
        for poly in jo.data.polygons:
            poly.material_index = 0
        jo["group"] = k
        print("CABIN", k, len(jo.data.polygons), paths["color"])

# ----------------------------------------------------------------------------- shell, shading, merge
parts = K.finish_shell(body, "Kaze", thickness=0.012, bevel=0.0, weighted=False)
K.smooth_pieces("Kaze_")
objs = G.merge_groups("Kaze")
print("TRIS", {o.name: G.tri_count([o]) for o in objs}, "TOTAL", G.tri_count(objs))

# ----------------------------------------------------------------------------- export (EXPORT=1)
SCALE = 1.65
X = K.Exporter("Kaze", SCALE)
if os.environ.get("EXPORT"):
    scene = {o.name: o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("Kaze_")}
    for name, o in list(scene.items()):
        for key, b in {"Lining": 9000, "Interior": 19000, "Leather": 19000, "Carbon": 19000, "Under": 18000, "Trim": 12000, "Glass": 6000, "Disc": 2400, "Metal": 19000, "Chrome": 19000}.items():
            if key in name:
                K.decimate_to(o, b)
    paint = next(o for n, o in scene.items() if n.startswith("Kaze_Paint"))
    K.split_by_x(paint, [float(v) for v in os.environ.get("PAINT_CUTS", "1.70,1.10,0.50,-0.10,-0.70,-1.30,-1.85").split(",")], "PaintPart")
    scene = {o.name: o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("Kaze_")}
    wheel = {"F": [], "R": []}
    body_parts, steer = [], []
    calipers = None
    for name, o in scene.items():
        if name.startswith("Kaze_WheelF"): wheel["F"].append(o)
        elif name.startswith("Kaze_WheelR"): wheel["R"].append(o)
        elif name.startswith("Kaze_Steering"): steer.append(o)
        elif name == "Kaze_Caliper": calipers = o
        else: body_parts.append(o)
    X.fbx("KazeBody.fbx", body_parts)
    for tag, ax, ty, rad in WHEELS:
        X.fbx(f"KazeWheel{tag}.fbx", wheel[tag], pivot=(ax, ty, rad))
    if calipers:
        for tag, ax, ty, rad in WHEELS:
            bm = bmesh.new(); bm.from_mesh(calipers.data)
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if (f.calc_center_median().x > 0) != (ax > 0)], context="FACES")
            me = bpy.data.meshes.new(f"Caliper{tag}"); bm.to_mesh(me); bm.free()
            me.materials.append(G._mats["Caliper"])
            co = bpy.data.objects.new(f"Kaze_Caliper{tag}", me); bpy.context.scene.collection.objects.link(co)
            X.fbx(f"KazeCaliper{tag}.fbx", [co], pivot=(ax, ty, rad))
    sx, sy, sz, tilt = SW
    X.fbx("KazeSteering.fbx", steer, pivot=(sx, sy, sz), pre=Matrix.Rotation(-tilt, 4, "Y"))
    axis = Matrix.Rotation(tilt, 4, "Y") @ Vector((1, 0, 0))
    r = X.r
    X.rig({
        "scale": SCALE, "stud_m": X.stud,
        "hubs": {"FL": r((AXF, TF, RF)), "FR": r((AXF, -TF, RF)), "RL": r((AXR, TR, RR)), "RR": r((AXR, -TR, RR))},
        "tyre_radius": {"F": round(RF / X.stud, 4), "R": round(RR / X.stud, 4)},
        "steering": {"centre": r((sx, sy, sz)), "axis": [round(-axis.y, 4), round(axis.z, 4), round(-axis.x, 4)]},
        "eye": r((-0.24, DY, 1.17)),
        "seats": {"driver": r((-0.26, DY, 0.45)), "passenger": r((-0.26, -DY, 0.45))},
        "doors": {"L": r((0.25, 1.15, 0.55)), "R": r((0.25, -1.15, 0.55))},
        "exits": {"L": r((0.25, 1.62, 0.65)), "R": r((0.25, -1.62, 0.65))},
        "gauges": {"centre": r((GAUGE_X, DY, 0.80)), "size": [round(0.36 / X.stud, 4), round(0.075 / X.stud, 4)]},
        "screen": {"centre": r(tuple(SCREEN[0])), "size": [round(SCREEN[1][0] / X.stud, 4), round(SCREEN[1][1] / X.stud, 4)]},
        "headlights": [r((2.18, 0.66, 0.62)), r((2.18, -0.66, 0.62))],
        "taillights": [r((-2.25, 0.64, 0.87)), r((-2.25, -0.64, 0.87))],
        "exhaust": r((-2.28, -0.39, 0.175)),
        "fuelcap": r((-1.66, -0.93, 0.86)),
        "hull": {"min": r((2.27, 0.90, 0.16)), "max": r((-2.23, -0.90, 0.90))},
        "cabin": {"min": r((0.82, 0.78, 0.90)), "max": r((-1.58, -0.78, 1.40))},
        "length_studs": round((2.30 + 2.28) / X.stud, 3),
    })

# ----------------------------------------------------------------------------- previews
if not os.environ.get("SKIP_RENDER"):
    K.mirror_wheels_for_preview(("Kaze_WheelF", "Kaze_WheelR", "Kaze_Caliper"))
    K.render_studio("Kaze", {
        "front34": ((5.0, -4.3, 1.25), (0.25, 0, 0.6), 55),
        "rear34": ((-4.9, -4.1, 1.45), (-0.3, 0, 0.65), 55),
        "side": ((0.0, -8.8, 0.8), (0.0, 0, 0.65), 55),
        "rear": ((-7.4, 0.0, 1.1), (0, 0, 0.7), 55),
        "front": ((7.6, 0.0, 1.1), (0, 0, 0.6), 55),
        "reardetail": ((-3.6, -1.4, 1.0), (-2.2, -0.45, 0.65), 40),
        "frontdetail": ((3.8, -1.4, 0.8), (2.15, -0.35, 0.45), 40),
        "wheel": ((1.7, -2.0, 0.45), (1.3125, -0.78, 0.32), 55),
        "cockpit": ((-0.24, DY, 1.17), (1.2, DY, 0.95), 20),
        "cabin": ((-0.40, -0.05, 1.12), (0.55, 0.15, 0.72), 24),
    })
