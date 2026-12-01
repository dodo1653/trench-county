# Strada GT: a mid-1990s twin-turbo grand-touring coupe (RBXfun's own design, in the spirit of the great 90s JDM GTs).
# Real dimensions (metres): 4.52 L x 1.81 W x 1.275 H, 2.55 m wheelbase, 235/45 R17 front, 255/40 R17 rear.
# Long rounded body, bubble glasshouse, strong rear haunches, hoop wing, quad round tail lamps, teardrop headlamps.
# Run: blender --background --factory-startup --python gt.py   (env as strada.py)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
import gunlib as G
import carkit as K
import trim as T

G.reset()
G._mats.clear()
PAINT = (0.42, 0.025, 0.02)        # deep red (the catalog recolours it)
G.mat("Paint", PAINT, metal=0.35, rough=0.22)
_pb = G._mats["Paint"].node_tree.nodes.get("Principled BSDF")
for _k, _v in (("Coat Weight", 1.0), ("Coat Roughness", 0.025)):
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
G.mat("Rim", (0.70, 0.71, 0.73), metal=1.0, rough=0.22)
G.mat("RimDark", (0.03, 0.03, 0.03), metal=0.6, rough=0.5)
G.mat("Lip", (0.85, 0.85, 0.86), metal=1.0, rough=0.06)
G.mat("Disc", (0.32, 0.32, 0.33), metal=0.9, rough=0.45)
G.mat("Caliper", (0.02, 0.02, 0.022), metal=0.3, rough=0.4)
_p = G._mats["Tail"].node_tree.nodes.get("Principled BSDF")
if "Emission Color" in _p.inputs:
    _p.inputs["Emission Color"].default_value = (1.0, 0.04, 0.03, 1); _p.inputs["Emission Strength"].default_value = 0.6

FRONT, REAR = 2.30, -2.21
AXF, AXR = 1.275, -1.275
TF, TR = 0.765, 0.775
RF, RR = 0.317, 0.325            # 235/45 R17, 255/40 R17
WF, WR = 0.235, 0.255
RIM = 0.216

# ----------------------------------------------------------------------------- sections
# x, zb, zTop, wMax, zMid, wSh, zSh, wDeck, zDeck, wFacet, zFacet, wGH, zGH, wRoof, zRoof, wSill
S = K.Sections([
    (2.30, 0.300, 0.560, 0.740, 0.420, 0.720, 0.500, 0.660, 0.550, 0.450, 0.560, 0.300, 0.562, 0.150, 0.563, 0.700),
    (2.15, 0.180, 0.630, 0.840, 0.440, 0.830, 0.560, 0.780, 0.620, 0.520, 0.632, 0.360, 0.634, 0.170, 0.635, 0.800),
    (1.85, 0.150, 0.690, 0.885, 0.460, 0.875, 0.655, 0.820, 0.690, 0.550, 0.700, 0.370, 0.700, 0.180, 0.700, 0.840),
    (1.275, 0.140, 0.755, 0.895, 0.480, 0.885, 0.712, 0.830, 0.755, 0.570, 0.762, 0.400, 0.764, 0.200, 0.765, 0.855),
    (0.90, 0.140, 0.840, 0.885, 0.480, 0.878, 0.715, 0.820, 0.800, 0.630, 0.830, 0.500, 0.838, 0.320, 0.840, 0.860),
    (0.80, 0.140, 0.875, 0.882, 0.480, 0.876, 0.712, 0.815, 0.810, 0.720, 0.850, 0.680, 0.860, 0.620, 0.875, 0.860),
    (0.45, 0.140, 1.050, 0.878, 0.480, 0.872, 0.710, 0.800, 0.820, 0.740, 0.860, 0.720, 0.875, 0.640, 1.030, 0.860),
    (0.05, 0.140, 1.245, 0.880, 0.480, 0.874, 0.712, 0.802, 0.825, 0.742, 0.865, 0.720, 0.880, 0.610, 1.220, 0.860),
    (-0.30, 0.140, 1.275, 0.885, 0.480, 0.878, 0.715, 0.808, 0.830, 0.738, 0.868, 0.720, 0.885, 0.600, 1.250, 0.860),
    (-0.80, 0.140, 1.200, 0.900, 0.480, 0.890, 0.720, 0.820, 0.840, 0.730, 0.870, 0.680, 0.890, 0.580, 1.180, 0.860),
    (-1.10, 0.140, 1.080, 0.905, 0.480, 0.895, 0.725, 0.830, 0.860, 0.720, 0.890, 0.640, 0.910, 0.580, 1.065, 0.860),
    (-1.275, 0.142, 1.000, 0.905, 0.480, 0.897, 0.730, 0.835, 0.875, 0.700, 0.905, 0.600, 0.930, 0.560, 0.990, 0.860),
    (-1.45, 0.145, 0.955, 0.900, 0.485, 0.893, 0.735, 0.830, 0.890, 0.620, 0.935, 0.450, 0.945, 0.250, 0.952, 0.858),
    (-1.85, 0.170, 0.945, 0.890, 0.495, 0.882, 0.740, 0.820, 0.900, 0.580, 0.940, 0.400, 0.943, 0.200, 0.944, 0.850),
    (-2.10, 0.220, 0.925, 0.870, 0.520, 0.865, 0.740, 0.800, 0.890, 0.560, 0.920, 0.380, 0.922, 0.190, 0.923, 0.820),
    (-2.21, 0.320, 0.880, 0.830, 0.550, 0.820, 0.720, 0.760, 0.860, 0.530, 0.875, 0.350, 0.877, 0.170, 0.878, 0.780),
])


def haunch(x):
    """The rear haunches swell over the rear wheels; the front fenders a touch over the fronts."""
    return 0.012 * (1 - K.smoothstep(0.25, 0.75, abs(x - AXR))) + 0.006 * (1 - K.smoothstep(0.25, 0.6, abs(x - AXF)))


def ring(x):
    zb, zTop, wMax, zMid, wSh, zSh, wDeck, zDeck, wFacet, zFacet, wGH, zGH, wRoof, zRoof, wSill = [S(c, x) for c in range(1, 16)]
    hw = haunch(x)
    wMax += hw; wSh += hw * 0.9
    # bonnet and boot lid: one smooth crown from the deck crease to the centre line (no trough)
    lid = K.smoothstep(0.80, 0.98, x) + (1 - K.smoothstep(-1.52, -1.40, x))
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


WIN = (-1.15, 0.78)
BPIL = (-0.62, -0.55)
WS = (0.06, 0.785)
RW = (-1.45, -0.82)
CABIN = (-1.45, 0.82)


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
        if BPIL[0] < x < BPIL[1] or x < WIN[0] + 0.03 or x > WIN[1] - 0.03:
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
    c = {1: 0.85, 2: 0.3, 5: 0.25}.get(kk, 0.0)
    if kk in (8, 9):
        c = 0.7 if CABIN[0] < x < CABIN[1] else 0.0
    return c


stations = []
x = FRONT
while x > REAR + 1e-6:
    stations.append(round(x, 4))
    x -= 0.035 if (x > 2.0 or x < -1.95) else 0.055
stations.append(REAR)
stations = sorted(set(stations), reverse=True)
materials = ["Paint", "Glass", "Trim", "Rubber", "Carbon", "Under"]
body = K.build_body(stations, ring, mat_for, materials, FRONT, REAR, crease_fn, subd=int(os.environ.get("SUBD", "2")),
                    nose=((0.02, 0.92), (0.035, 0.55)), tail=((0.012, 0.95), (0.022, 0.6)), end_crease=0.4)
tr0 = K.tree(body)


def top_z(tr, x, y):
    loc, _, _, _ = tr.ray_cast(Vector((x, y, 3)), Vector((0, 0, -1)))
    return loc.z if loc else 0.8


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


# teardrop headlamp outline on the front corner (x, y) — wide outboard, tapering inboard
LAMP = [(2.25, 0.48), (2.235, 0.66), (2.17, 0.765), (2.05, 0.785), (1.975, 0.74), (2.02, 0.60), (2.13, 0.50)]

# ----------------------------------------------------------------------------- openings
cutters = []
# big oval mouth in the front bumper + two corner intakes
mouth = [(math.cos(a) * 0.47, 0.30 + math.sin(a) * 0.105) for a in [2 * math.pi * i / 28 for i in range(28)]]
cutters.append(K.prism("mouth", mouth, "x", 2.10, 2.50, "Trim"))
for side in (1, -1):
    ci = K.mirror_outline([(0.56, 0.22), (0.76, 0.22), (0.79, 0.30), (0.62, 0.33)], side, 0)
    cutters.append(K.prism(f"corner{side}", ci, "x", 2.00, 2.50, "Trim"))
    # side duct ahead of the rear wheel
    duct = [(-0.78, 0.40), (-0.92, 0.40), (-0.95, 0.56), (-0.84, 0.58)]
    y0, y1 = (0.84, 1.3) if side > 0 else (-1.3, -0.84)
    cutters.append(K.prism(f"duct{side}", duct, "y", y0, y1, "Trim"))
K.cut(body, cutters if not os.environ.get("SKIPCUT") else [])
K.arch_cut(body, [(AXF, RF, RF + 0.04), (AXR, RR, RR + 0.04)], ymin=0.62)
tr = K.tree(body)


def arch_lip(ax, r, zc, side, name):
    bm = bmesh.new()
    U, V, tube = 56, 10, 0.017
    rows = []
    for i in range(U + 1):
        a = math.radians(-10 + 200 * i / U)
        c = Vector((ax + math.cos(a) * r, 0, zc + math.sin(a) * r))
        loc, nrm, _, _ = tr0.ray_cast(Vector((c.x, side * 2.0, c.z + 0.03 * math.sin(a))), Vector((0, -side, 0)))
        y = (loc.y if loc else side * 0.88) - side * 0.006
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



for ax, r, zc in ((AXF, RF + 0.04, RF), (AXR, RR + 0.04, RR)):
    for side in (1, -1):
        arch_lip(ax, r, zc, side, f"lip{ax}{side}")

# ----------------------------------------------------------------------------- headlamps: flush teardrop unit (black bezel, chrome projectors, clear cover)
def shrink(outline, f):
    cx = sum(p[0] for p in outline) / len(outline); cy = sum(p[1] for p in outline) / len(outline)
    return [(cx + (u - cx) * f, cy + (v - cy) * f) for (u, v) in outline]


for side in (1, -1):
    s = side
    K.project_poly(tr, f"headbezel{s}", K.mirror_outline(LAMP, s, 1), "z", -1, 0.002, "Trim", "Trim", cuts=6)
    K.project_poly(tr, f"headinner{s}", K.mirror_outline(shrink(LAMP, 0.86), s, 1), "z", -1, 0.0035, "Under", "Under", cuts=6)
    for (px, py, pr) in ((2.165, 0.70, 0.048), (2.095, 0.62, 0.044), (2.05, 0.725, 0.034)):
        K.project_poly(tr, f"projring{s}{px}", [(px + math.cos(a) * pr, s * py + math.sin(a) * pr) for a in [2 * math.pi * i / 32 for i in range(32)]][::s], "z", -1, 0.005, "Chrome", "Chrome", cuts=1)
        K.project_poly(tr, f"projlens{s}{px}", [(px + math.cos(a) * pr * 0.68, s * py + math.sin(a) * pr * 0.68) for a in [2 * math.pi * i / 32 for i in range(32)]][::s], "z", -1, 0.0065, "Lens", "Lens", cuts=1)
    K.project_poly(tr, f"headlens{s}", K.mirror_outline(LAMP, s, 1), "z", -1, 0.010, "Glass", "Glass", cuts=6)
    for q in K.strip([(0.53 * s, 0.50), (0.68 * s, 0.50)], 0.03):
        K.project_poly(tr, f"amberfront{s}", q if s > 0 else list(reversed(q)), "x", -1, 0.003, "Amber", "Amber", cuts=2)
# mouth grille bars and a splitter lip
for i in range(6):
    z = 0.225 + i * 0.03
    G.box(f"mouthbar{i}", 2.16, 2.18, -0.42, 0.42, z - 0.004, z + 0.004, G._mats["Carbon"], "Carbon", bevel=0.002)
K.rounded(K.prism("splitter", [(2.08, 0.80), (2.28, 0.70), (2.31, 0.0), (2.28, -0.70), (2.08, -0.80)], "z", 0.125, 0.15, "Carbon", "Carbon"), 0.01, 2)
for side in (1, -1):
    G.cyl(f"fog{side}", (2.20, side * 0.67, 0.27), (2.25, side * 0.67, 0.27), 0.04, G._mats["Lens"], "Lens", segs=24, bevel=0.003)

# ----------------------------------------------------------------------------- tail: black panel with quad round lamps, hoop wing, big exhaust
K.project_poly(tr, "tailpanel", [(-0.84, 0.66), (0.84, 0.66), (0.83, 0.835), (-0.83, 0.835)], "x", 1, 0.003, "Carbon", "Carbon", cuts=8)
for side in (1, -1):
    for (ly, kind) in ((0.69, "Tail"), (0.47, "Tail")):
        y = side * ly
        G.cyl(f"tailring{side}{ly}", (-2.24, y, 0.75), (-2.205, y, 0.75), 0.082, G._mats["Chrome"], "Chrome", segs=36, bevel=0.003)
        G.cyl(f"taillamp{side}{ly}", (-2.245, y, 0.75), (-2.215, y, 0.75), 0.072, G._mats["Tail"], "Tail", segs=36, bevel=0.004)
        G.cyl(f"tailcentre{side}{ly}", (-2.248, y, 0.75), (-2.24, y, 0.75), 0.03 if ly < 0.6 else 0.024, G._mats["Lens"] if ly < 0.6 else G._mats["Tail"], "Lens" if ly < 0.6 else "Tail", segs=24, bevel=0.002)
K.project_poly(tr, "rearvalance", [(-0.86, 0.15), (0.86, 0.15), (0.86, 0.33), (0.6, 0.355), (-0.6, 0.355), (-0.86, 0.33)], "x", 1, 0.003, "Under", "Under", cuts=8)
K.project_poly(tr, "platerecess", [(-0.27, 0.40), (0.27, 0.40), (0.27, 0.55), (-0.27, 0.55)], "x", 1, 0.0025, "Under", "Under", cuts=4)
K.project_slab(tr, "plate", [(-0.25, 0.415), (0.25, 0.415), (0.25, 0.535), (-0.25, 0.535)], "x", 1, 0.003, 0.004, "Plate", "Plate")
for q in K.strip([(-0.70, 0.36), (0.70, 0.36)], 0.012):
    K.project_poly(tr, "bumperline", q, "x", 1, 0.003, "Under", "Under", cuts=2)
for k, y in enumerate((-0.20, -0.04, 0.12, 0.28)):
    G.profile(f"diffin{k}", [(-1.95, 0.15), (-2.24, 0.30), (-2.24, 0.15)], y - 0.006, y + 0.006, G._mats["Carbon"], "Carbon", bevel=0.002)
G.cyl("exhaust", (-2.0, 0.55, 0.24), (-2.25, 0.55, 0.24), 0.055, G._mats["Chrome"], "Chrome", segs=32, bevel=0.005)
G.cyl("exhaustin", (-2.2, 0.55, 0.24), (-2.255, 0.55, 0.24), 0.045, G._mats["Under"], "Under", segs=32, bevel=0)


def hoop_wing():
    """Aerofoil swept along a hoop: uprights rise from the deck and roll over into the blade."""
    path = []
    for i in range(41):
        t = i / 40
        u = (t - 0.5) * 2               # -1..1 across the car
        y = u * 0.74
        lift = 1 - abs(u) ** 6           # flat across the top, rolling down at the ends
        z = 0.93 + 0.175 * lift ** 0.6
        path.append(Vector((-1.97, y, z)))
    chord, thick = 0.26, 0.032
    foil = [(-chord * 0.5, 0.0), (-chord * 0.25, thick * 0.55), (0.0, thick * 0.6), (chord * 0.3, thick * 0.4), (chord * 0.5, 0.004),
            (chord * 0.3, -thick * 0.15), (0.0, -thick * 0.25), (-chord * 0.3, -thick * 0.25)]
    bm = bmesh.new()
    rings = []
    for i, p in enumerate(path):
        tgt = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        up = Vector((0, 0, 1)) - tgt * tgt.z
        up = up.normalized() if up.length > 1e-4 else Vector((0, 0, 1))
        fwd = Vector((1, 0, 0))
        rings.append([bm.verts.new(p + fwd * fx + up.cross(tgt).normalized() * 0 + up * fz) for (fx, fz) in foil])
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
    o.data.materials.append(G._mats["Paint"]); o["group"] = "Paint"
    sd = o.modifiers.new("sd", "SUBSURF"); sd.levels = 1
    # high-level brake light strip in the blade
    G.box("thirdbrake", -2.085, -2.075, -0.32, 0.32, 1.085, 1.10, G._mats["Tail"], "Tail", bevel=0.002)


hoop_wing()

# ----------------------------------------------------------------------------- shut lines, handles, mirrors, wipers
for side in (1, -1):
    s = side
    for k, pl in enumerate(([(0.80, 0.18), (0.80, 0.56), (0.76, 0.84)], [(-0.58, 0.18), (-0.58, 0.55), (-0.55, 0.88)], [(0.80, 0.19), (-0.58, 0.19)])):
        for q in K.strip(pl, 0.005):
            K.project_poly(tr, f"shut{s}{k}", q if s > 0 else list(reversed(q)), "y", -s, 0.0015, "Under", "Under", cuts=1)
    hy0, hy1 = sorted((s * 0.858, s * 0.882))
    G.box(f"handle{s}", -0.50, -0.36, hy0, hy1, 0.75, 0.775, G._mats["Paint"], "Paint", bevel=0.006)
    T.door_mirror(f"mirror{s}", s, (0.68, s * 0.80, 0.875), length=0.20, height=0.105, depth=0.12, paint="Paint", glass="Mirror", stalk="Carbon")
for k, pl in enumerate(([(2.20, 0.62), (0.86, 0.62)], [(2.20, -0.62), (0.86, -0.62)], [(0.86, 0.62), (0.86, -0.62)],
                        [(-1.48, 0.70), (-2.12, 0.70)], [(-1.48, -0.70), (-2.12, -0.70)], [(-1.48, 0.70), (-1.48, -0.70)])):
    for q in K.strip(pl, 0.005):
        K.project_poly(tr, f"lid{k}", q, "z", -1, 0.0015, "Under", "Under", cuts=1)
for k, wy in enumerate((0.32, -0.28)):
    z = top_z(tr, 0.78, wy) + 0.012
    o = G.box(f"wiper{k}", -0.32, 0.32, -0.009, 0.009, -0.006, 0.006, G._mats["Carbon"], "Carbon", bevel=0.002)
    o.data.transform(Matrix.Translation((0.78, wy, z)) @ Matrix.Rotation(math.radians(82), 4, "Z"))
K.project_poly(tr, "fuelflap", [(p[0], p[1]) for p in K.circle(-1.62, 0.78, 0.07, 24)], "y", 1, 0.0015, "Paint", "Paint", cuts=2)

for ax, zc in ((AXF, RF), (AXR, RR)):
    for side in (1, -1):
        y0, y1 = (0.52, 0.86) if side > 0 else (-0.86, -0.52)
        K.liner(ax, zc + 0.025, zc, y0, y1, f"liner{ax}{side}")


# ----------------------------------------------------------------------------- five-spoke wheels
def tyre(prefix, centre, radius, width, rim_r, side):
    cx, cy, cz = centre
    w = width / 2
    prof = [(rim_r + 0.01, -w * 0.92), (radius - 0.05, -w), (radius - 0.015, -w * 0.96), (radius, -w * 0.80), (radius, w * 0.80),
            (radius - 0.015, w * 0.96), (radius - 0.05, w), (rim_r + 0.01, w * 0.92)]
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


def five_spoke(prefix, centre, radius, width, rim_r, side=1):
    cx, cy, cz = centre
    w = width / 2
    face = cy + side * (w * 0.7)
    tyre(prefix, centre, radius, width, rim_r, side)
    G.cyl(prefix + "_barrel", (cx, cy - side * w * 0.85, cz), (cx, face - side * 0.12, cz), rim_r, G._mats["Rim"], prefix + "_Rim", segs=56, bevel=0.002)
    lip = G.cyl(prefix + "_lip", (cx, face - side * 0.012, cz), (cx, face + side * 0.004, cz), rim_r + 0.012, G._mats["Rim"], prefix + "_Rim", segs=56, bevel=0.003)
    G.boolean_cut(lip, [G.cyl(prefix + "_liphole", (cx, face - side * 0.03, cz), (cx, face + side * 0.03, cz), rim_r - 0.018, G._mats["Rim"], "Cut", segs=56, bevel=0)])
    G.cyl(prefix + "_dish", (cx, face - side * 0.11, cz), (cx, face - side * 0.10, cz), rim_r - 0.004, G._mats["RimDark"], prefix + "_RimDark", segs=48, bevel=0)
    # five broad spokes, each tapering toward the rim and dished back toward the hub
    for i in range(5):
        a = 2 * math.pi * i / 5 + math.pi / 2
        bm = bmesh.new()
        inner, outer = 0.07, rim_r - 0.012
        wi, wo = 0.062, 0.040
        prof = [(inner, -wi / 2), (outer, -wo / 2), (outer, wo / 2), (inner, wi / 2)]
        lo = [bm.verts.new((r * math.cos(a) - t * math.sin(a), 0, r * math.sin(a) + t * math.cos(a))) for (r, t) in prof]
        hi = [bm.verts.new((v.co.x, -0.026, v.co.z)) for v in lo]
        bm.faces.new(lo); bm.faces.new(list(reversed(hi)))
        for k in range(4):
            j = (k + 1) % 4
            bm.faces.new((lo[k], lo[j], hi[j], hi[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(f"{prefix}_spoke{i}"); bm.to_mesh(me); bm.free()
        # dish: the hub end sits deeper than the rim end
        for v in me.vertices:
            r = math.hypot(v.co.x, v.co.z)
            v.co.y -= 0.035 * (1 - (r - inner) / (outer - inner))
        me.transform(Matrix.Translation((cx, face - side * 0.004, cz)) @ (Matrix.Scale(-1, 4, (0, 1, 0)) if side < 0 else Matrix.Identity(4)))
        o = bpy.data.objects.new(f"{prefix}_spoke{i}", me); bpy.context.scene.collection.objects.link(o)
        o.data.materials.append(G._mats["Rim"]); o["group"] = prefix + "_Rim"
        K.rounded(o, 0.006, 3, 30)
    G.cyl(prefix + "_hub", (cx, face - side * 0.05, cz), (cx, face - side * 0.02, cz), 0.085, G._mats["Rim"], prefix + "_Rim", segs=36, bevel=0.008)
    for k in range(5):
        a = 2 * math.pi * k / 5 + math.pi / 2 + math.pi / 5
        G.cyl(f"{prefix}_nut{k}", (cx + math.cos(a) * 0.052, face - side * 0.024, cz + math.sin(a) * 0.052),
              (cx + math.cos(a) * 0.052, face - side * 0.012, cz + math.sin(a) * 0.052), 0.011, G._mats["Lip"], prefix + "_Lip", segs=6, bevel=0.001)
    G.cyl(prefix + "_cap", (cx, face - side * 0.022, cz), (cx, face - side * 0.008, cz), 0.03, G._mats["Lip"], prefix + "_Lip", segs=28, bevel=0.004)
    G.cyl(prefix + "_disc", (cx, face - side * 0.09, cz), (cx, face - side * 0.064, cz), rim_r - 0.04, G._mats["Disc"], prefix + "_Disc", segs=48, bevel=0.001)
    G.cyl(prefix + "_dischat", (cx, face - side * 0.095, cz), (cx, face - side * 0.06, cz), 0.09, G._mats["RimDark"], prefix + "_RimDark", segs=32, bevel=0.002)
    ca = math.radians(30 if cx > 0 else 150)
    rr = rim_r - 0.08
    bmc = bmesh.new(); bmesh.ops.create_cube(bmc, size=1); bmesh.ops.scale(bmc, vec=(0.075, 0.055, 0.13), verts=bmc.verts)
    mec = bpy.data.meshes.new(prefix + "_caliper"); bmc.to_mesh(mec); bmc.free()
    mec.transform(Matrix.Translation((cx + math.cos(ca) * rr, face - side * 0.077, cz + math.sin(ca) * rr)) @ Matrix.Rotation(-(ca - math.pi / 2), 4, "Y"))
    cal = bpy.data.objects.new(prefix + "_caliper", mec); bpy.context.scene.collection.objects.link(cal)
    cal.data.materials.append(G._mats["Caliper"]); cal["group"] = "Caliper"
    K.rounded(cal, 0.012, 3)


WHEELS = []
for tag, ax, ty, rad, wid in (("F", AXF, TF, RF, WF), ("R", AXR, TR, RR, WR)):
    five_spoke(f"Wheel{tag}", (ax, ty, rad), rad, wid, RIM, 1)
    WHEELS.append((tag, ax, ty, rad))

# ----------------------------------------------------------------------------- interior: sculpted 90s cockpit
# Smooth panels (trim.py) baked onto light game meshes with leather grain, stitching and AO in the maps.
import cabin as C
C.materials()
T.leather("SeatLeather", (0.045, 0.040, 0.037), seams=None)
T.leather("SeatInsert", (0.030, 0.030, 0.032), grain=900, rough=0.75, perforate=True, seams=None)
T.soft_plastic("DashPlastic", (0.028, 0.028, 0.03), rough=0.65)
T.leather("DashLeather", (0.04, 0.036, 0.034), seams=None, rough=0.5)
T.soft_plastic("DoorPlastic", (0.03, 0.03, 0.032), rough=0.6)
T.leather("DoorLeather", (0.045, 0.040, 0.037), seams=None)
T.soft_plastic("Headliner", (0.10, 0.10, 0.105), rough=0.95, grain=1400)
DY = 0.37
SW = (0.33, DY, 0.74, math.radians(24))     # column rakes DOWN into the dash: the wheel faces the driver
G.box("floor", -1.30, 0.90, -0.80, 0.80, 0.14, 0.20, G._mats["Carbon"], "Carbon", bevel=0.01)
PROFILE = [(0.80, 0.835), (0.70, 0.85), (0.60, 0.852), (0.53, 0.835), (0.495, 0.79), (0.49, 0.71), (0.50, 0.63), (0.54, 0.555), (0.64, 0.51), (0.78, 0.50)]
CABIN = {
    "CabinDash": [T.dash("dash", PROFILE, -0.80, 0.80, DY), T.console("console", 0.46, -0.70, 0.13, 0.46)],
    "CabinDoors": [T.door(f"door{s2}", s2, s2 * 0.795, -0.58, 0.78, 0.22, 0.80) for s2 in (1, -1)],
    "CabinRoof": [T.headliner("headliner", -0.75, 0.05, 0.56, 1.215)],
}
for k, s2 in (("CabinSeatL", 1), ("CabinSeatR", -1)):
    parts = T.sport_seat(f"seat{s2}", s2 * DY, 0.10, -0.42, 0.20, 0.39, 0.98, lean=0.20, w=0.52)
    T.close_pillow_ends(parts[-1])
    CABIN[k] = parts
C.column("column", SW)
C.gear_lever("shift", 0.08, 0.0, 0.47, "90s")
SCREEN = C.head_unit("radio", 0.425, 0.03, 0.655, 0.18, 0.10, "90s")
C.climate("climate", 0.43, 0.03, 0.565, 0.20, 0.06)
for vy in (0.70, -0.70):
    C.vent_round(f"vent{vy}", (0.488, vy, 0.73), 0.042)
G.profile("rearcushion", [(-0.85, 0.22), (-1.18, 0.22), (-1.20, 0.34), (-0.88, 0.36)], -0.60, 0.60, G._mats["Leather"], "Leather", bevel=0.04, segs=3)
G.profile("rearback", [(-1.16, 0.32), (-1.26, 0.34), (-1.36, 0.80), (-1.26, 0.82)], -0.60, 0.60, G._mats["Leather"], "Leather", bevel=0.04, segs=3)
C.steering_wheel(SW, "90s", accent="Tail")
TEX_OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out", "tex")
for k, objs in CABIN.items():
    st = T.SEAT_STITCHES if "Seat" in k else (None if k == "CabinRoof" else T.CABIN_STITCHES)
    jo, paths = T.bake_atlas("GT_" + k, objs, TEX_OUT, size=1024 if k != "CabinRoof" else 512, samples=int(os.environ.get("BAKE_SAMPLES", "24")),
                             stitches=st, low=(k != "CabinRoof"))
    # one material on the game mesh (the look comes from the baked maps in Roblox)
    keep = jo.data.materials[0]
    jo.data.materials.clear(); jo.data.materials.append(keep)
    for poly in jo.data.polygons:
        poly.material_index = 0
    jo["group"] = k
    print("CABIN", k, len(jo.data.polygons), paths["color"])

parts = K.finish_shell(body, "GT", thickness=float(os.environ.get("SHELL_T", "0.012")), bevel=0.0, weighted=bool(os.environ.get("WN")))
K.smooth_pieces("GT_")
objs = G.merge_groups("GT")
print("TRIS", {o.name: G.tri_count([o]) for o in objs}, "TOTAL", G.tri_count(objs))

SCALE = 1.65
X = K.Exporter("GT", SCALE)
if os.environ.get("EXPORT"):
    scene = {o.name: o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("GT_")}
    for name, o in list(scene.items()):
        for key, b in {"Lining": 9000, "Interior": 19000, "Leather": 19000, "Carbon": 9000, "Under": 12000, "Trim": 12000, "Glass": 6000, "Disc": 2400}.items():
            if key in name:
                K.decimate_to(o, b)
    paint = next(o for n, o in scene.items() if n.startswith("GT_Paint"))
    K.split_by_x(paint, [1.55, 0.80, 0.0, -0.58, -1.27, -1.75], "PaintPart")
    scene = {o.name: o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("GT_")}
    wheel = {"F": [], "R": []}
    body_parts, steer = [], []
    calipers = None
    for name, o in scene.items():
        if name.startswith("GT_WheelF"): wheel["F"].append(o)
        elif name.startswith("GT_WheelR"): wheel["R"].append(o)
        elif name.startswith("GT_Steering"): steer.append(o)
        elif name == "GT_Caliper": calipers = o
        else: body_parts.append(o)
    X.fbx("GTBody.fbx", body_parts)
    for tag, ax, ty, rad in WHEELS:
        X.fbx(f"GTWheel{tag}.fbx", wheel[tag], pivot=(ax, ty, rad))
    if calipers:
        for tag, ax, ty, rad in WHEELS:
            bm = bmesh.new(); bm.from_mesh(calipers.data)
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if (f.calc_center_median().x > 0) != (ax > 0)], context="FACES")
            me = bpy.data.meshes.new(f"Caliper{tag}"); bm.to_mesh(me); bm.free()
            me.materials.append(G._mats["Caliper"])
            co = bpy.data.objects.new(f"GT_Caliper{tag}", me); bpy.context.scene.collection.objects.link(co)
            X.fbx(f"GTCaliper{tag}.fbx", [co], pivot=(ax, ty, rad))
    sx, sy, sz, tilt = SW
    X.fbx("GTSteering.fbx", steer, pivot=(sx, sy, sz), pre=Matrix.Rotation(-tilt, 4, "Y"))
    axis = Matrix.Rotation(tilt, 4, "Y") @ Vector((1, 0, 0))
    r = X.r
    X.rig({
        "scale": SCALE, "stud_m": X.stud,
        "hubs": {"FL": r((AXF, TF, RF)), "FR": r((AXF, -TF, RF)), "RL": r((AXR, TR, RR)), "RR": r((AXR, -TR, RR))},
        "tyre_radius": {"F": round(RF / X.stud, 4), "R": round(RR / X.stud, 4)},
        "steering": {"centre": r((sx, sy, sz)), "axis": [round(-axis.y, 4), round(axis.z, 4), round(-axis.x, 4)]},
        "eye": r((-0.22, DY, 1.07)),
        "seats": {"driver": r((-0.24, DY, 0.37)), "passenger": r((-0.24, -DY, 0.37))},
        "doors": {"L": r((0.10, 1.12, 0.50)), "R": r((0.10, -1.12, 0.50))},
        "exits": {"L": r((0.10, 1.60, 0.60)), "R": r((0.10, -1.60, 0.60))},
        "gauges": {"centre": r((0.535, DY, 0.76)), "size": [round(0.36 / X.stud, 4), round(0.075 / X.stud, 4)]},
        "screen": {"centre": r(tuple(SCREEN[0])), "size": [round(SCREEN[1][0] / X.stud, 4), round(SCREEN[1][1] / X.stud, 4)]},
        "headlights": [r((2.20, 0.70, 0.58)), r((2.20, -0.70, 0.58))],
        "taillights": [r((-2.25, 0.58, 0.75)), r((-2.25, -0.58, 0.75))],
        "exhaust": r((-2.26, 0.55, 0.24)),
        "fuelcap": r((-1.62, -0.90, 0.78)),
        "hull": {"min": r((2.26, 0.86, 0.16)), "max": r((-2.20, -0.86, 0.80))},
        "cabin": {"min": r((0.78, 0.70, 0.80)), "max": r((-1.40, -0.70, 1.24))},
        "length_studs": round((2.31 + 2.25) / X.stud, 3),
    })

if not os.environ.get("SKIP_RENDER"):
    K.mirror_wheels_for_preview(("GT_WheelF", "GT_WheelR", "GT_Caliper"))
    K.render_studio("GT", {
        "front34": ((5.0, -4.3, 1.15), (0.25, 0, 0.55), 55),
        "rear34": ((-4.9, -4.1, 1.3), (-0.3, 0, 0.6), 55),
        "side": ((0.0, -8.6, 0.75), (0.0, 0, 0.6), 55),
        "rear": ((-7.4, 0.0, 1.0), (0, 0, 0.6), 55),
        "front": ((7.6, 0.0, 1.1), (0, 0, 0.55), 55),
        "archdetail": ((0.6, -2.4, 0.8), (0.95, -0.88, 0.62), 50),
        "mirror": ((0.25, -1.75, 1.05), (0.62, -0.95, 0.90), 45),
        "wheel": ((1.6, -1.95, 0.45), (1.275, -0.76, 0.32), 55),
        "cockpit": ((-0.22, 0.37, 1.07), (1.2, 0.37, 0.88), 20),
        "cabin": ((-0.36, -0.05, 1.02), (0.55, 0.15, 0.66), 24),
    })
