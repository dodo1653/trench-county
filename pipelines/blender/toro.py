# Toro V12 (RBXfun's own marque): mid-engine V12 wedge supercar, hard-surface body.
# Real dimensions (metres): 4.80 L x 2.04 W x 1.14 H, 2.70 m wheelbase. +X = forward, +Y = left, +Z = up, ground at z = 0,
# origin at the centre of the wheelbase. Left-hand drive (driver at +Y).
# Body = faceted cross-sections lofted along X (no subdivision blur), creased character lines, boolean openings,
# details projected onto the real surface (lights, shut lines, grilles), solidified shell with an interior lining.
# Run: blender --background --factory-startup --python toro.py   (SKIP_RENDER=1 to skip previews)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon
import gunlib as G
import carlib as C

G.reset()
G._mats.clear()
PAINT = (0.62, 0.40, 0.02)
G.mat("Paint", PAINT, metal=0.55, rough=0.22)
_pb = G._mats["Paint"].node_tree.nodes.get("Principled BSDF")
for _k, _v in (("Coat Weight", 1.0), ("Coat Roughness", 0.03)):
    if _k in _pb.inputs:
        _pb.inputs[_k].default_value = _v
G.mat("Glass", (0.02, 0.025, 0.03), metal=0.0, rough=0.03, alpha=0.45)
G.mat("Trim", (0.010, 0.010, 0.011), metal=0.3, rough=0.25)         # gloss black
G.mat("Carbon", (0.025, 0.025, 0.027), metal=0.2, rough=0.45)       # carbon / satin black
G.mat("Under", (0.008, 0.008, 0.008), metal=0.0, rough=0.9)
G.mat("Interior", (0.03, 0.028, 0.027), metal=0.0, rough=0.85)     # alcantara
G.mat("Leather", (0.045, 0.030, 0.024), metal=0.0, rough=0.55)
G.mat("Lens", (0.55, 0.58, 0.62), metal=0.0, rough=0.02, alpha=0.22)
G.mat("DRL", (1.0, 0.96, 0.9), metal=0.0, rough=0.2)
G.mat("Tail", (0.9, 0.04, 0.03), metal=0.0, rough=0.25)
for _n, _c, _s in (("DRL", (1.0, 0.95, 0.88, 1), 12.0), ("Tail", (1.0, 0.05, 0.03, 1), 8.0)):
    _p = G._mats[_n].node_tree.nodes.get("Principled BSDF")
    if "Emission Color" in _p.inputs:
        _p.inputs["Emission Color"].default_value = _c; _p.inputs["Emission Strength"].default_value = _s
G.mat("Metal", (0.55, 0.56, 0.58), metal=1.0, rough=0.25)
G.mat("Tire", (0.02, 0.02, 0.02), metal=0.0, rough=0.88)
G.mat("Rim", (0.55, 0.56, 0.58), metal=1.0, rough=0.22)         # brushed forged aluminium
G.mat("RimDark", (0.03, 0.03, 0.03), metal=0.6, rough=0.5)
G.mat("Disc", (0.32, 0.32, 0.33), metal=0.9, rough=0.45)
G.mat("Caliper", (0.02, 0.02, 0.022), metal=0.3, rough=0.4)
G.mat("Chrome", (0.8, 0.8, 0.82), metal=1.0, rough=0.1)
G.mat("RimDarkStub", (0.03, 0.03, 0.03), metal=0.5, rough=0.5)

FRONT, REAR = 2.43, -2.37
AXF, AXR = 1.35, -1.35
TF, TR = 0.86, 0.84                  # wheel centre y (half track)
RF, RR = 0.335, 0.355                 # tyre radius
WF, WR = 0.255, 0.355                 # tyre width

# ----------------------------------------------------------------------------- body sections
# keys: x, zb, zTop, wMax, zMid, wSh, zSh, wDeck, zDeck, wFacet, zFacet, wGH, zGH, wRoof, zRoof, wSill
K = [
    (2.43, 0.150, 0.400, 0.80, 0.300, 0.78, 0.390, 0.74, 0.430, 0.48, 0.415, 0.32, 0.405, 0.16, 0.402, 0.70),
    (2.30, 0.120, 0.500, 0.92, 0.330, 0.91, 0.470, 0.86, 0.555, 0.56, 0.530, 0.38, 0.515, 0.18, 0.505, 0.82),
    (2.05, 0.110, 0.595, 0.97, 0.360, 0.965, 0.550, 0.88, 0.675, 0.57, 0.640, 0.40, 0.615, 0.20, 0.600, 0.86),
    (1.70, 0.110, 0.665, 0.985, 0.380, 0.98, 0.600, 0.89, 0.760, 0.59, 0.715, 0.42, 0.685, 0.20, 0.670, 0.87),
    (1.35, 0.110, 0.715, 0.99, 0.400, 0.985, 0.625, 0.89, 0.800, 0.60, 0.755, 0.43, 0.728, 0.20, 0.718, 0.88),
    (1.00, 0.110, 0.772, 0.975, 0.400, 0.97, 0.630, 0.87, 0.800, 0.63, 0.786, 0.50, 0.778, 0.33, 0.774, 0.89),
    (0.92, 0.110, 0.795, 0.972, 0.400, 0.967, 0.630, 0.865, 0.798, 0.67, 0.796, 0.56, 0.797, 0.44, 0.797, 0.89),
    (0.85, 0.110, 0.825, 0.970, 0.400, 0.965, 0.630, 0.86, 0.795, 0.71, 0.805, 0.62, 0.815, 0.55, 0.825, 0.89),
    (0.50, 0.110, 0.975, 0.965, 0.400, 0.960, 0.630, 0.87, 0.755, 0.80, 0.790, 0.76, 0.810, 0.58, 0.955, 0.89),
    (0.15, 0.110, 1.120, 0.960, 0.400, 0.955, 0.635, 0.865, 0.760, 0.80, 0.800, 0.765, 0.830, 0.55, 1.095, 0.89),
    (-0.10, 0.110, 1.140, 0.970, 0.405, 0.965, 0.640, 0.88, 0.770, 0.80, 0.810, 0.76, 0.850, 0.55, 1.115, 0.89),
    (-0.55, 0.110, 1.105, 1.000, 0.420, 0.995, 0.660, 0.93, 0.800, 0.78, 0.860, 0.70, 0.900, 0.52, 1.085, 0.90),
    (-0.90, 0.110, 1.045, 1.020, 0.430, 1.015, 0.690, 0.97, 0.860, 0.74, 0.930, 0.60, 0.970, 0.40, 1.035, 0.90),
    (-1.35, 0.110, 1.000, 1.025, 0.440, 1.020, 0.710, 0.99, 0.900, 0.75, 0.955, 0.55, 0.970, 0.35, 0.990, 0.90),
    (-1.80, 0.120, 0.975, 1.020, 0.450, 1.015, 0.720, 0.985, 0.920, 0.74, 0.955, 0.52, 0.960, 0.32, 0.970, 0.89),
    (-2.15, 0.200, 0.965, 1.000, 0.460, 0.995, 0.730, 0.965, 0.930, 0.72, 0.950, 0.50, 0.955, 0.30, 0.960, 0.86),
    (-2.32, 0.300, 0.965, 0.970, 0.470, 0.965, 0.730, 0.94, 0.930, 0.70, 0.950, 0.50, 0.955, 0.30, 0.960, 0.82),
    (-2.37, 0.320, 0.940, 0.935, 0.470, 0.930, 0.720, 0.91, 0.910, 0.68, 0.928, 0.48, 0.933, 0.29, 0.937, 0.79),
]
KX = [k[0] for k in K]


_slopes = {}


def _pchip_slopes(col):
    """Fritsch-Carlson monotone slopes: the curve never overshoots the keys, so surfaces don't ripple."""
    if col in _slopes:
        return _slopes[col]
    xs = [-k[0] for k in K]                       # ascending
    ys = [k[col] for k in K]
    n = len(xs)
    h = [xs[i + 1] - xs[i] for i in range(n - 1)]
    d = [(ys[i + 1] - ys[i]) / h[i] for i in range(n - 1)]
    m = [0.0] * n
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, n - 1):
        if d[i - 1] * d[i] <= 0:
            m[i] = 0.0
        else:
            w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
    _slopes[col] = (xs, ys, h, m)
    return _slopes[col]


def interp(col, x):
    xs, ys, h, m = _pchip_slopes(col)
    u = -x
    if u <= xs[0]:
        return ys[0]
    if u >= xs[-1]:
        return ys[-1]
    for i in range(len(xs) - 1):
        if xs[i] <= u <= xs[i + 1]:
            t = (u - xs[i]) / h[i]
            t2, t3 = t * t, t * t * t
            return ((2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * h[i] * m[i]
                    + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * h[i] * m[i + 1])


def ring(x):
    zb, zTop, wMax, zMid, wSh, zSh, wDeck, zDeck, wFacet, zFacet, wGH, zGH, wRoof, zRoof, wSill = [interp(c, x) for c in range(1, 16)]
    return [
        (0.0, zb),                                   # P0 bottom centre
        (wSill - 0.07, zb),                          # P1 floor edge
        (wSill, zb + 0.07),                          # P2 sill
        ((wSill + wMax) / 2 + 0.02, zb + (zMid - zb) * 0.5),  # P3 lower crease
        (wMax, zMid),                                # P4 max width
        (wSh, zSh),                                  # P5 shoulder crease
        (wDeck, zDeck),                              # P6 deck edge / belt
        (wFacet, zFacet),                            # P7 facet / window seal
        (wGH, zGH),                                  # P8 greenhouse base
        (wRoof, zRoof),                              # P9 roof edge / A-pillar
        (max(wRoof - 0.07, 0.04), zRoof + (zTop - zRoof) * 0.35),  # P10 pillar inner
        (wRoof * 0.45, zTop - 0.004),                # P11 roof facet
        (0.0, zTop),                                 # P12 top centre
    ]


WIN = (-0.78, 0.80)       # side window x range
WS = (0.17, 0.845)        # windshield x range
ENG = (-1.92, -0.62)      # engine cover x range
SKIRT = (-0.95, 1.0)


def mat_for(x, seg):
    if seg == 0:
        return "Under"
    if seg == 1:
        return "Carbon"
    if seg == 2:
        return "Carbon" if SKIRT[0] < x < SKIRT[1] else "Paint"
    if seg in (3, 4, 5, 6):
        return "Paint"
    if seg == 7:
        return "Trim" if WIN[0] < x < WIN[1] else "Paint"
    if seg == 8:
        if WIN[0] + 0.03 < x < WIN[1] - 0.03:
            return "Glass"
        return "Trim" if WIN[0] < x < WIN[1] else "Paint"
    if seg == 9:
        return "Paint"
    # seg 10, 11: centre panels
    if WS[0] + 0.035 < x < WS[1] - 0.025:
        return "Glass"
    if WS[0] < x < WS[1]:
        return "Trim"
    if ENG[0] < x < ENG[1]:
        return "Carbon"
    return "Paint"


stations = []
x = FRONT
while x > REAR + 1e-6:
    stations.append(round(x, 4))
    x -= 0.05 if (x > 2.2 or x < -2.15) else 0.075
stations.append(REAR)
stations = sorted(set(stations), reverse=True)

# character lines: ring point index -> crease along the length (1 = razor sharp after subdivision)
CREASE = {1: 0.9, 2: 0.7, 5: 1.0, 6: 1.0, 8: 0.85, 9: 0.9}
materials = ["Paint", "Glass", "Trim", "Carbon", "Under"]


def build_body():
    """Quad cage lofted through the sections, nose and tail closed by shrinking rings, creased lines, subdivided."""
    bm = bmesh.new()
    crease = bm.edges.layers.float.get("crease_edge") or bm.edges.layers.float.new("crease_edge")
    rings, xs = [], []
    nhalf = len(ring(0.0))

    def add_ring(x, half):
        pts = [(x, y, z) for (y, z) in half] + [(x, -y, z) for (y, z) in reversed(half[1:-1])]
        rings.append([bm.verts.new(p) for p in pts]); xs.append(x)

    def shrunk(x, f, dz=0.0):
        half = ring(x)
        zc = (half[0][1] + half[-1][1]) / 2
        return [(y * f, zc + (z - zc) * f + dz) for (y, z) in half]

    add_ring(FRONT + 0.035, shrunk(FRONT, 0.55))
    add_ring(FRONT + 0.022, shrunk(FRONT, 0.86))
    for x in stations:
        add_ring(x, ring(x))
    add_ring(REAR - 0.012, shrunk(REAR, 0.93))
    add_ring(REAR - 0.02, shrunk(REAR, 0.6))
    n = len(rings[0])
    mi = {m: i for i, m in enumerate(materials)}
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        xm = (xs[i] + xs[i + 1]) / 2
        cap = xs[i] > FRONT + 0.001 or xs[i + 1] < REAR - 0.001
        for k in range(n):
            k2 = (k + 1) % n
            f = bm.faces.new((a[k], a[k2], b[k2], b[k]))
            seg = k if k < nhalf - 1 else (n - 1 - k)
            f.material_index = mi["Paint"] if (cap and seg >= 2) else mi[mat_for(min(max(xm, REAR), FRONT), seg)]
    # end caps (small after the shrink rings)
    f0 = bm.faces.new(list(reversed(rings[0]))); f0.material_index = mi["Paint"]
    f1 = bm.faces.new(rings[-1]); f1.material_index = mi["Paint"]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.index_update()
    # creases along the length
    for e in bm.edges:
        i0, i1 = e.verts[0].index, e.verts[1].index
        a, b = (i0 // n, i0 % n), (i1 // n, i1 % n)
        if a[1] == b[1]:
            k = a[1]
            kk = k if k < nhalf else n - k
            ex = (xs[a[0]] + xs[b[0]]) / 2
            c = CREASE.get(kk, 0.0)
            if kk in (8, 9) and ex > 0.86:
                c = 0.0                     # window-line creases stop at the cowl: the hood flows clean
            if c > 0:
                e[crease] = c
        elif a[0] == b[0] and a[0] in (2, len(rings) - 3):
            e[crease] = 0.8          # the nose edge and the tail edge stay crisp
    me = bpy.data.meshes.new("Body"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("Body", me); bpy.context.scene.collection.objects.link(o)
    for m in materials:
        o.data.materials.append(G._mats[m])
    for p in o.data.polygons:
        p.use_smooth = True
    lv = int(os.environ.get("SUBD", "1"))      # 1 keeps every body panel under Roblox's triangle limit without decimation
    sd = o.modifiers.new("subd", "SUBSURF"); sd.levels = lv; sd.render_levels = lv; sd.boundary_smooth = "PRESERVE_CORNERS"
    # bake the subdivision so the openings cut a smooth surface
    dg = bpy.context.evaluated_depsgraph_get()
    baked = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    o.modifiers.clear()
    old = o.data; o.data = baked; bpy.data.meshes.remove(old)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


body = build_body()

# ----------------------------------------------------------------------------- openings (boolean, cut faces become black trim)
def prism(name, outline, axis, a0, a1, mat):
    """Prism from a 2D outline. axis 'x': outline is (y,z), extruded a0..a1 in x. axis 'y': (x,z) in y. axis 'z': (x,y) in z."""
    bm = bmesh.new()
    def P(u, v, w):
        if axis == "x": return (w, u, v)
        if axis == "y": return (u, w, v)
        return (u, v, w)
    lo = [bm.verts.new(P(u, v, a0)) for (u, v) in outline]
    hi = [bm.verts.new(P(u, v, a1)) for (u, v) in outline]
    n = len(outline)
    bm.faces.new(lo)
    bm.faces.new(list(reversed(hi)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(G._mats[mat]); o["group"] = "Cut"
    return o


def arch_cutter(name, ax, r, side):
    # angular (octagonal, flat-topped) arch like the real car, slightly taller than wide
    pts = []
    for i in range(8):
        a = math.radians(22.5 + i * 45)
        pts.append((ax + math.cos(a) * r, 0.0 + r * 0.04 + math.sin(a) * r * 1.02))
    zc = RF if ax > 0 else RR
    pts = [(u, v + zc) for (u, v) in pts]
    y0, y1 = (0.62, 1.4) if side > 0 else (-1.4, -0.62)
    return prism(name, pts, "y", y0, y1, "Under")


bvh0 = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())   # the clean surface, before any cuts


def surface0(x, y):
    loc, _, _, _ = bvh0.ray_cast(Vector((x, y, 3)), Vector((0, 0, -1)))
    return loc.z if loc else 0.6


LENS = [(2.37, 0.60), (2.29, 0.86), (2.10, 0.91), (1.98, 0.87), (2.05, 0.66), (2.22, 0.58)]


def pocket(name, outline, depth):
    """Cutter that follows the surface: its floor sits `depth` below the skin everywhere."""
    bm = bmesh.new()
    lo = [bm.verts.new((u, v, surface0(u, v) - depth)) for (u, v) in outline]
    hi = [bm.verts.new((u, v, surface0(u, v) + 0.4)) for (u, v) in outline]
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


cutters = []
for side in (1, -1):
    shrink = [(u, v * side) for (u, v) in LENS]
    cutters.append(pocket(f"lamppocket{side}", shrink if side > 0 else list(reversed(shrink)), 0.045))
for ax, r in ((AXF, RF + 0.05), (AXR, RR + 0.055)):
    for side in (1, -1):
        cutters.append(arch_cutter(f"arch{ax}{side}", ax, r, side))
# front intakes: two hexagonal corner intakes + a central slot
for side in (1, -1):
    o = [(0.46, 0.15), (0.90, 0.15), (0.94, 0.25), (0.86, 0.36), (0.58, 0.33), (0.44, 0.24)]
    cutters.append(prism(f"intake{side}", [(u * side, v) for (u, v) in (o if side > 0 else list(reversed(o)))], "x", 2.30, 2.60, "Trim"))
cutters.append(prism("intakeC", [(-0.36, 0.15), (0.36, 0.15), (0.32, 0.27), (-0.32, 0.27)], "x", 2.35, 2.60, "Trim"))
# side scoop on the rear haunch (behind the door)
for side in (1, -1):
    o = [(-0.30, 0.47), (-1.05, 0.47), (-1.05, 0.80), (-0.62, 0.80), (-0.36, 0.62)]
    y0, y1 = (0.86, 1.3) if side > 0 else (-1.3, -0.86)
    cutters.append(prism(f"scoop{side}", o, "y", y0, y1, "Trim"))
for c in cutters:
    m = body.modifiers.new("cut", "BOOLEAN")
    m.operation = "DIFFERENCE"; m.object = c; m.solver = "EXACT"
    try:
        m.material_mode = "TRANSFER"
    except Exception:
        pass
    c.hide_render = True; c.hide_viewport = True; c["cutter"] = True
# make sure the cutters' materials exist on the body for the transfer
for mname in ("Under", "Trim"):
    if G._mats[mname].name not in [m.name for m in body.data.materials]:
        body.data.materials.append(G._mats[mname])

# apply booleans now so details can be projected onto the final surface
dg = bpy.context.evaluated_depsgraph_get()
me = bpy.data.meshes.new_from_object(body.evaluated_get(dg))
body.modifiers.clear()
old = body.data
body.data = me
bpy.data.meshes.remove(old)
for p in body.data.polygons:
    p.use_smooth = True
bvh = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())

# ----------------------------------------------------------------------------- projected details
def project_poly(name, outline, axis, sign, offset, mat, group, cuts=3, tree=None):
    """Lay a flat 2D outline onto the body. axis/sign = ray direction ('z',-1 = from above; 'x',+1 = from behind; 'y',-1 = from the left)."""
    tree = tree or bvh
    tris = tessellate_polygon([[Vector((u, v, 0)) for (u, v) in outline]])
    bm = bmesh.new()
    vs = [bm.verts.new((u, v, 0)) for (u, v) in outline]
    for t in tris:
        try:
            bm.faces.new((vs[t[0]], vs[t[1]], vs[t[2]]))
        except ValueError:
            pass
    if cuts:
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
    d = Vector({"x": (sign, 0, 0), "y": (0, sign, 0), "z": (0, 0, sign)}[axis])
    keep = []
    for v in bm.verts:
        u, w = v.co.x, v.co.y
        if axis == "z": origin = Vector((u, w, 3.0 * -sign))
        elif axis == "x": origin = Vector((3.5 * -sign, u, w))
        else: origin = Vector((u, 3.0 * -sign, w))
        loc, nrm, idx, dist = tree.ray_cast(origin, d)
        if loc is None:
            keep.append(v)
            continue
        v.co = loc + nrm * offset
    if keep:
        bmesh.ops.delete(bm, geom=keep, context="VERTS")
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(G._mats[mat]); o["group"] = group
    return o


def strip(points, width):
    """Polyline -> list of quad outlines (one per segment)."""
    quads = []
    for (a, b) in zip(points, points[1:]):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        n = Vector((-d.y, d.x)) * width / 2
        quads.append([tuple(a + n), tuple(b + n), tuple(b - n), tuple(a - n)])
    return quads


for side in (1, -1):
    s = side
    # headlight: clear lens flush with the original skin over a black pocket holding a Y daytime light and two projectors
    lens = [(u, v * s) for (u, v) in LENS]
    if s < 0: lens = list(reversed(lens))
    project_poly(f"headlens{s}", lens, "z", -1, 0.001, "Lens", "Lens", cuts=5, tree=bvh0)
    for q in strip([(2.31, 0.66 * s), (2.17, 0.80 * s), (2.30, 0.89 * s)], 0.018) + strip([(2.17, 0.80 * s), (2.02, 0.86 * s)], 0.018):
        project_poly(f"drl{s}", q if s > 0 else list(reversed(q)), "z", -1, 0.004, "DRL", "DRL", cuts=2)
    for (px, py) in ((2.26, 0.74), (2.12, 0.86)):
        z = surface0(px, py * s) - 0.045
        G.cyl(f"proj{s}{px}", (px, py * s, z), (px, py * s, z + 0.03), 0.034, G._mats["Chrome"], "Chrome", segs=24, bevel=0.002)
        G.cyl(f"projlens{s}{px}", (px, py * s, z + 0.03), (px, py * s, z + 0.036), 0.025, G._mats["Lens"], "Lens", segs=24, bevel=0)
    # taillight: Y-shaped light bars on the tail, dark lens behind them
    tl = [(0.52 * s, 0.73), (0.95 * s, 0.72), (0.95 * s, 0.88), (0.56 * s, 0.89)]
    if s < 0: tl = list(reversed(tl))
    project_poly(f"taillens{s}", tl, "x", 1, 0.004, "Lens", "Lens", cuts=4)
    for q in strip([(0.92 * s, 0.84), (0.76 * s, 0.79), (0.59 * s, 0.85)], 0.018) + strip([(0.76 * s, 0.79), (0.71 * s, 0.74)], 0.018):
        project_poly(f"tail{s}", q if s > 0 else list(reversed(q)), "x", 1, 0.007, "Tail", "Tail", cuts=2)
    # door shut lines (thin dark grooves) on the flank
    door = [(0.79, 0.25), (0.78, 0.60), (0.74, 0.79)]
    rear = [(-0.27, 0.25), (-0.24, 0.55), (-0.18, 0.80)]
    bottom = [(0.79, 0.25), (-0.27, 0.25)]
    for k, pl in enumerate((door, rear, bottom)):
        for q in strip(pl, 0.006):
            project_poly(f"shut{s}{k}", q if s > 0 else list(reversed(q)), "y", -s, 0.002, "Trim", "Trim", cuts=1)
# rear: black grille panel across the tail between the lights, number-plate recess below it
rearpanel = [(-0.52, 0.48), (0.52, 0.48), (0.50, 0.70), (-0.50, 0.70)]
project_poly("reargrille", rearpanel, "x", 1, 0.003, "Carbon", "Carbon", cuts=4)
# front: carbon splitter lip along the bottom of the nose
project_poly("splitter", [(-0.95, 0.10), (0.95, 0.10), (0.92, 0.14), (-0.92, 0.14)], "x", -1, 0.004, "Carbon", "Carbon", cuts=4)

# ----------------------------------------------------------------------------- engine cover louvres, scoop slats, diffuser, exhaust, mirrors
def surface_z(x, y):
    loc, nrm, _, _ = bvh.ray_cast(Vector((x, y, 3)), Vector((0, 0, -1)))
    return loc.z if loc else 1.0


for i in range(9):
    x = -0.75 - i * 0.13
    z = surface_z(x, 0.0)
    G.box(f"louvre{i}", x - 0.035, x + 0.035, -0.36, 0.36, z - 0.03, z + 0.006, G._mats["Carbon"], "Carbon", bevel=0.004)
for side in (1, -1):
    for i in range(5):
        x = -0.45 - i * 0.12
        G.box(f"slat{side}{i}", x - 0.012, x + 0.012, side * 0.86 - 0.08, side * 0.86 + 0.08, 0.50, 0.78, G._mats["Carbon"], "Carbon", bevel=0.003)
for i in range(6):
    y = -0.55 + i * 0.22
    G.profile(f"fin{i}", [(-1.85, 0.115), (-2.30, 0.27), (-2.30, 0.12)], y - 0.006, y + 0.006, G._mats["Carbon"], "Carbon", bevel=0.002)
G.box("diffuser", -2.28, -1.80, -0.80, 0.80, 0.105, 0.115, G._mats["Under"], "Under", bevel=0)
for k, y in enumerate((-0.11, 0.0, 0.11)):
    G.cyl(f"exhaust{k}", (-2.28, y, 0.43), (-2.385, y, 0.43), 0.042, G._mats["Metal"], "Metal", segs=6, bevel=0.003)
    G.cyl(f"exhaustin{k}", (-2.33, y, 0.43), (-2.39, y, 0.43), 0.033, G._mats["Under"], "Under", segs=6, bevel=0)
for side in (1, -1):
    # door mirror: a teardrop pod on a slim blade stalk from the top of the door
    pod = [(0.62, 0.95), (0.555, 0.935), (0.50, 0.96), (0.485, 1.01), (0.505, 1.06), (0.565, 1.075), (0.62, 1.05), (0.64, 1.00)]
    pod = [(px, side * py) for (px, py) in pod]
    if side < 0: pod = list(reversed(pod))
    mo = prism(f"mirror{side}", pod, "z", 0.815, 0.885, "Paint"); mo["group"] = "Paint"; mo["cutter"] = False
    b = mo.modifiers.new("bevel", "BEVEL"); b.width = 0.016; b.segments = 4; b.limit_method = "ANGLE"
    G.box(f"mirrorglass{side}", 0.481, 0.486, min(side * 0.975, side * 1.045), max(side * 0.975, side * 1.045), 0.825, 0.877, G._mats["Chrome"], "Chrome", bevel=0)
    sy0, sy1 = sorted((side * 0.84, side * 0.96))
    G.box(f"mirrorstalk{side}", 0.58, 0.62, sy0, sy1, 0.775, 0.83, G._mats["Carbon"], "Carbon", bevel=0.006)

# ----------------------------------------------------------------------------- wheel well liners (open half tubes, facing inward)
def liner(ax, r, side):
    bm = bmesh.new()
    segs = 20
    y0, y1 = (0.58, 0.92) if side > 0 else (-0.92, -0.58)
    zc = RF if ax > 0 else RR
    rows = []
    for i in range(segs + 1):
        a = math.radians(-10 + 200 * i / segs)
        rows.append((bm.verts.new((ax + math.cos(a) * r, y0, zc + math.sin(a) * r)), bm.verts.new((ax + math.cos(a) * r, y1, zc + math.sin(a) * r))))
    for i in range(segs):
        bm.faces.new((rows[i][0], rows[i + 1][0], rows[i + 1][1], rows[i][1]))
    me = bpy.data.meshes.new("liner"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("liner", me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(G._mats["Under"]); o["group"] = "Under"
    m = o.modifiers.new("solid", "SOLIDIFY"); m.thickness = 0.01


for ax, r in ((AXF, RF + 0.06), (AXR, RR + 0.065)):
    for side in (1, -1):
        liner(ax, r, side)

# ----------------------------------------------------------------------------- interior (seen through the glass and from the cockpit camera)
DY = 0.37           # driver centreline (left-hand drive)
G.box("tub", -0.50, 0.95, -0.80, 0.80, 0.14, 0.20, G._mats["Carbon"], "Carbon", bevel=0.01)
G.box("firewall", -0.56, -0.48, -0.82, 0.82, 0.18, 0.86, G._mats["Carbon"], "Carbon", bevel=0.01)
G.box("tunnel", -0.45, 0.70, -0.11, 0.11, 0.18, 0.40, G._mats["Carbon"], "Carbon", bevel=0.03)
G.box("console", 0.25, 0.70, -0.10, 0.10, 0.40, 0.56, G._mats["Interior"], "Interior", bevel=0.03)
# dashboard: one sweep across the car under the windshield, a hooded binnacle in front of the driver
G.profile("dash", [(0.86, 0.80), (0.60, 0.78), (0.50, 0.74), (0.47, 0.62), (0.52, 0.52), (0.70, 0.48), (0.86, 0.58)], -0.82, 0.82, G._mats["Interior"], "Interior", bevel=0.025, segs=3)
G.profile("binnacle", [(0.60, 0.79), (0.47, 0.84), (0.42, 0.83), (0.46, 0.76), (0.56, 0.75)], DY - 0.17, DY + 0.17, G._mats["Interior"], "Interior", bevel=0.02, segs=3)
G.box("gaugeface", 0.462, 0.47, DY - 0.15, DY + 0.15, 0.755, 0.815, G._mats["Under"], "Under", bevel=0)
for side in (1, -1):
    G.box(f"doorcard{side}", -0.40, 0.75, side * 0.84 - 0.03, side * 0.84 + 0.03, 0.22, 0.74, G._mats["Interior"], "Interior", bevel=0.02)
    G.box(f"armrest{side}", -0.25, 0.35, side * 0.80 - 0.04, side * 0.80 + 0.04, 0.46, 0.52, G._mats["Leather"], "Leather", bevel=0.02)
G.box("headliner", -0.52, 0.22, -0.66, 0.66, 1.035, 1.06, G._mats["Interior"], "Interior", bevel=0.02)
# dash detail: carbon strip across the fascia, round chrome vents, centre stack with switches, starter button
G.profile("dashstrip", [(0.505, 0.70), (0.475, 0.69), (0.47, 0.655), (0.50, 0.66)], -0.80, 0.80, G._mats["Carbon"], "Carbon", bevel=0.004)
for vy in (0.70, 0.12, -0.12, -0.70):
    G.cyl(f"vent{vy}", (0.49, vy, 0.715), (0.462, vy, 0.715), 0.042, G._mats["Chrome"], "Chrome", segs=24, bevel=0.003)
    G.cyl(f"ventin{vy}", (0.465, vy, 0.715), (0.458, vy, 0.715), 0.032, G._mats["Under"], "Under", segs=24, bevel=0)
    for k in range(3):
        G.box(f"ventvane{vy}{k}", 0.456, 0.462, vy - 0.03, vy + 0.03, 0.703 + k * 0.012, 0.706 + k * 0.012, G._mats["Chrome"], "Chrome", bevel=0)
G.box("stack", 0.48, 0.62, -0.10, 0.10, 0.48, 0.66, G._mats["Carbon"], "Carbon", bevel=0.012)
for r in range(2):
    for c in range(4):
        G.box(f"switch{r}{c}", 0.470, 0.482, -0.075 + c * 0.05, -0.045 + c * 0.05, 0.56 + r * 0.04, 0.585 + r * 0.04, G._mats["Metal"], "Metal", bevel=0.002)
G.cyl("starter", (0.49, 0.0, 0.515), (0.468, 0.0, 0.515), 0.022, G._mats["Tail"], "Tail", segs=20, bevel=0.003)   # red flip-cover starter
for side in (1, -1):
    y = side * DY
    # bucket seat: cushion, reclined back, tall bolsters, integrated head rest
    G.profile(f"cushion{side}", [(0.20, 0.22), (-0.28, 0.22), (-0.32, 0.30), (0.18, 0.33), (0.24, 0.28)], y - 0.21, y + 0.21, G._mats["Leather"], "Leather", bevel=0.03, segs=3)
    G.profile(f"back{side}", [(-0.30, 0.28), (-0.42, 0.30), (-0.52, 0.86), (-0.44, 0.98), (-0.36, 0.95), (-0.26, 0.34)], y - 0.20, y + 0.20, G._mats["Leather"], "Leather", bevel=0.035, segs=3)
    for b in (-1, 1):
        G.profile(f"bolster{side}{b}", [(-0.30, 0.30), (-0.45, 0.32), (-0.50, 0.70), (-0.40, 0.72), (-0.30, 0.40)], y + b * 0.20 - 0.04, y + b * 0.20 + 0.04, G._mats["Leather"], "Leather", bevel=0.03, segs=3)
        G.profile(f"sbolster{side}{b}", [(0.18, 0.30), (-0.28, 0.30), (-0.28, 0.38), (0.15, 0.37)], y + b * 0.19 - 0.035, y + b * 0.19 + 0.035, G._mats["Leather"], "Leather", bevel=0.025, segs=3)
    G.box(f"harnesscut{side}", -0.52, -0.47, y - 0.03, y + 0.03, 0.88, 0.92, G._mats["Under"], "Under", bevel=0.01)

# ----------------------------------------------------------------------------- steering wheel (separate group: it turns in the game)
def steering_wheel(cx, cy, cz, tilt):
    bm = bmesh.new()
    R, r, U, V = 0.180, 0.019, 48, 10
    grid = []
    for i in range(U):
        a = 2 * math.pi * i / U
        cr = Vector((0, math.cos(a) * R, math.sin(a) * R))
        if cr.z < -0.13:                       # flat bottom
            cr.z = -0.13
        out = Vector((0, math.cos(a), math.sin(a)))
        row = []
        for j in range(V):
            b = 2 * math.pi * j / V
            off = out * math.cos(b) * r * (1.25 if math.sin(a) < -0.6 else 1.0) + Vector((1, 0, 0)) * math.sin(b) * r * 1.2
            row.append(bm.verts.new(cr + off))
        grid.append(row)
    for i in range(U):
        for j in range(V):
            bm.faces.new((grid[i][j], grid[(i + 1) % U][j], grid[(i + 1) % U][(j + 1) % V], grid[i][(j + 1) % V]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("swrim"); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new("swrim", me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(G._mats["Leather"]); o["group"] = "Steering"
    G.cyl("swhub", (-0.04, 0, 0), (0.02, 0, 0), 0.062, G._mats["Interior"], "SteeringHub", segs=24, bevel=0.012)
    for a in (90, 210, 330):
        aa = math.radians(a)
        G.box(f"swspoke{a}", -0.012, 0.012, -0.010, 0.010, 0.0, 0.16, G._mats["Carbon"], "SteeringCarbon", bevel=0.004)
        ob = bpy.data.objects[f"swspoke{a}"]
        ob.data.transform(Matrix.Rotation(aa - math.pi / 2, 4, "X"))
    # yellow 12 o'clock stripe, carbon shift paddles behind the rim
    G.box("swstripe", -0.022, 0.022, -0.012, 0.012, R - 0.024, R + 0.024, G._mats["Paint"], "SteeringPaint", bevel=0.006)
    for s2 in (1, -1):
        py0, py1 = sorted((s2 * 0.10, s2 * 0.20))
        G.box(f"paddle{s2}", 0.03, 0.04, py0, py1, 0.02, 0.10, G._mats["Carbon"], "SteeringCarbon", bevel=0.006)
    for ob in [o for o in bpy.context.scene.objects if str(o.get("group", "")).startswith("Steering")]:
        ob.data.transform(Matrix.Translation((cx, cy, cz)) @ Matrix.Rotation(tilt, 4, "Y"))


SW = (0.40, DY, 0.66, math.radians(-24))
steering_wheel(*SW)

# ----------------------------------------------------------------------------- wheels: one front-left and one rear-left, each at its hub
WHEELS = []
for tag, ax, ty, rad, wid, rim in (("F", AXF, TF, RF, WF, 0.254), ("R", AXR, TR, RR, WR, 0.267)):
    C.tire_and_rim(f"Wheel{tag}", (ax, ty, rad), rad, wid, rim, 1, spokes=5, mats=("Tire", "Rim", "Disc", "Caliper"))
    WHEELS.append((tag, ax, ty, rad))
# the rest of the corners are mirrored copies (visual only, for the preview renders)

# ----------------------------------------------------------------------------- finish the shell: solidify (inner lining = interior), bevel creases, weighted normals
# glass stays single-sided (clear from inside), so it leaves the shell before the shell is thickened
gi = [m.name for m in body.data.materials].index(G._mats["Glass"].name)
bm = bmesh.new(); bm.from_mesh(body.data)
gbm = bm.copy()
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == gi], context="FACES")
bmesh.ops.delete(gbm, geom=[f for f in gbm.faces if f.material_index != gi], context="FACES")
bm.to_mesh(body.data); bm.free()
gme = bpy.data.meshes.new("Toro_GlassBody"); gbm.to_mesh(gme); gbm.free()
for p in gme.polygons:
    p.material_index = 0; p.use_smooth = True
gme.materials.append(G._mats["Glass"])
gob = bpy.data.objects.new("Toro_GlassBody", gme); bpy.context.scene.collection.objects.link(gob); gob["group"] = "Glass"
body.data.materials.append(G._mats["Interior"])
sol = body.modifiers.new("shell", "SOLIDIFY")
sol.thickness = 0.012; sol.offset = -1; sol.material_offset = 99; sol.material_offset_rim = 99
bev = body.modifiers.new("bevel", "BEVEL")
bev.limit_method = "ANGLE"; bev.angle_limit = math.radians(28); bev.width = 0.004; bev.segments = 2; bev.harden_normals = True
wn = body.modifiers.new("wn", "WEIGHTED_NORMAL"); wn.keep_sharp = True
parts = C.split_by_material(body, "Toro")

# sharp-by-angle shading on the separate pieces (the body already carries weighted custom normals)
bpy.ops.object.select_all(action="DESELECT")
for o in bpy.context.scene.objects:
    if o.type == "MESH" and not o.get("cutter") and not o.name.startswith("Toro_"):
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
try:
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(32), keep_sharp_edges=True)
except Exception as ex:
    print("smooth-by-angle skipped:", ex)

objs = G.merge_groups("Toro")
print("TRIS", {o.name: G.tri_count([o]) for o in objs}, "TOTAL", G.tri_count(objs))


# ----------------------------------------------------------------------------- studio renders
def render_studio(name, views=None, samples=None):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = samples or int(os.environ.get("SAMPLES", "48"))
    sc.cycles.use_denoising = True
    try:
        sc.cycles.device = "GPU"
    except Exception:
        pass
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    try:
        sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    world = bpy.data.worlds.new("studio"); sc.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.012, 0.012, 0.014, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    # dark, slightly glossy floor
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=30)
    gm = bpy.data.meshes.new("floor"); bm.to_mesh(gm); bm.free()
    fl = bpy.data.objects.new("floor", gm); sc.collection.objects.link(fl)
    fl.data.materials.append(G.mat("Floor", (0.05, 0.05, 0.055), 0.0, 0.35))
    # long strip softboxes: they draw the clean reflections that show a car's surfaces
    def softbox(nm, loc, size, rot, strength):
        bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.5)
        me = bpy.data.meshes.new(nm); bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new(nm, me); sc.collection.objects.link(ob)
        ob.location = loc; ob.scale = (size[0], size[1], 1); ob.rotation_euler = rot
        m = bpy.data.materials.new(nm); m.use_nodes = True
        nt = m.node_tree; nt.nodes.clear()
        em = nt.nodes.new("ShaderNodeEmission"); em.inputs[1].default_value = strength
        out = nt.nodes.new("ShaderNodeOutputMaterial"); nt.links.new(em.outputs[0], out.inputs[0])
        ob.data.materials.append(m)
        ob.visible_camera = False
    softbox("top", (0, 0, 4.2), (9, 2.2, 1), (math.pi, 0, 0), 9)
    softbox("stripL", (0, 4.5, 2.6), (10, 0.8, 1), (math.radians(115), 0, 0), 14)
    softbox("stripR", (0, -4.5, 2.6), (10, 0.8, 1), (math.radians(-115), 0, 0), 14)
    softbox("back", (-7, 0, 2.0), (0.8, 6, 1), (0, math.radians(-110), 0), 6)
    softbox("front", (7, 0, 2.0), (0.8, 6, 1), (0, math.radians(110), 0), 5)
    if os.environ.get("VIEWS", "").find("cockpit") >= 0:
        # daylight through the glass for the interior shot
        sun = bpy.data.lights.new("sun", "SUN"); sun.energy = 3.0
        so = bpy.data.objects.new("sun", sun); sc.collection.objects.link(so); so.rotation_euler = (math.radians(50), 0, math.radians(30))
        world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.55, 0.6, 1)
    cd = bpy.data.cameras.new("cam"); cd.lens = 55
    cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
    views = views or {
        "front34": ((5.4, -4.6, 1.25), (0.25, 0, 0.5)),
        "rear34": ((-5.2, -4.4, 1.5), (-0.3, 0, 0.55)),
        "side": ((0.0, -8.8, 0.75), (0.0, 0, 0.55)),
        "front": ((7.8, 0.0, 0.85), (0, 0, 0.55)),
        "cockpit": ((-0.02, 0.37, 0.98), (1.2, 0.37, 0.80)),
    }
    only = os.environ.get("VIEWS")
    for v, (loc, tgt) in views.items():
        if only and v not in only.split(","):
            continue
        cam.location = loc
        cam.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        cd.lens = 18 if v == "cockpit" else 55
        sc.render.filepath = os.path.join(OUT, f"{name}_{v}.png")
        bpy.ops.render.render(write_still=True)


OUT = G.OUT
# ----------------------------------------------------------------------------- export for Roblox (EXPORT=1)
# Roblox axes: x = right, y = up, -z = forward. Blender here: x = forward, y = left, z = up.
# Rotating +90 deg about Z before a Y-up FBX export lands the car exactly that way round.
SCALE = 1.45                     # cars are built 1.45x real size so they read right next to Roblox avatars
STUD = 0.35 / SCALE              # metres per stud for this car


def to_roblox(p):
    x, y, z = p
    return [round(-y / STUD, 4), round(z / STUD, 4), round(-x / STUD, 4)]


def decimate_to(o, budget):
    t = G.tri_count([o])
    if t <= budget:
        return
    m = o.modifiers.new("dec", "DECIMATE"); m.ratio = budget / t; m.use_collapse_triangulate = True
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    o.modifiers.clear()
    old = o.data; o.data = me; bpy.data.meshes.remove(old)
    bm = bmesh.new(); bm.from_mesh(o.data)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = not (e.is_manifold and e.calc_face_angle(0) > math.radians(38))
    bm.to_mesh(o.data); bm.free()


def export_set(fname, objs, pivot=(0, 0, 0), pre=None):
    """Copy the pieces, move the pivot to the origin, rotate into Roblox axes, scale to studs, write one FBX."""
    copies = []
    for o in objs:
        me = o.data.copy()
        M = Matrix.Translation((-pivot[0], -pivot[1], -pivot[2]))
        if pre is not None:
            M = pre @ M
        M = Matrix.Scale(1 / STUD, 4) @ Matrix.Rotation(math.radians(90), 4, "Z") @ M
        me.transform(M)
        c = bpy.data.objects.new(o.name.replace("Toro_", ""), me)
        bpy.context.scene.collection.objects.link(c)
        copies.append(c)
    bpy.ops.object.select_all(action="DESELECT")
    for c in copies:
        c.select_set(True)
    path = os.path.join(OUT, fname)
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, mesh_smooth_type="FACE",
                             apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y",
                             bake_space_transform=True)
    for c in copies:
        bpy.data.objects.remove(c)
    print("FBX", path, sum(G.tri_count([o]) for o in objs), "tris")


if os.environ.get("EXPORT"):
    import json
    scene_objs = {o.name: o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("Toro_")}
    budgets = {"Paint": 18000, "Interior": 9000, "Carbon": 8000, "Under": 5000, "Trim": 5000, "Glass": 4000, "Disc": 2200}
    for name, o in scene_objs.items():
        for key, b in budgets.items():
            if key in name:
                decimate_to(o, b)
    wheel = {"F": [], "R": []}
    body_parts, steer = [], []
    calipers = None
    for name, o in scene_objs.items():
        if name.startswith("Toro_WheelF"): wheel["F"].append(o)
        elif name.startswith("Toro_WheelR"): wheel["R"].append(o)
        elif name.startswith("Toro_Steering"): steer.append(o)
        elif name == "Toro_Caliper": calipers = o
        else: body_parts.append(o)
    export_set("ToroBody.fbx", body_parts)
    for tag, ax, ty, rad in WHEELS:
        export_set(f"ToroWheel{tag}.fbx", wheel[tag], pivot=(ax, ty, rad))
    # calipers: split the front and rear ones, each exported about its own hub (they steer but do not spin)
    if calipers:
        for tag, ax, ty, rad in WHEELS:
            bm = bmesh.new(); bm.from_mesh(calipers.data)
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if (f.calc_center_median().x > 0) != (ax > 0)], context="FACES")
            me = bpy.data.meshes.new(f"Caliper{tag}"); bm.to_mesh(me); bm.free()
            me.materials.append(G._mats["Caliper"])
            co = bpy.data.objects.new(f"Toro_Caliper{tag}", me); bpy.context.scene.collection.objects.link(co)
            export_set(f"ToroCaliper{tag}.fbx", [co], pivot=(ax, ty, rad))
    sx, sy, sz, tilt = SW
    export_set("ToroSteering.fbx", steer, pivot=(sx, sy, sz), pre=Matrix.Rotation(-tilt, 4, "Y"))
    axis = Matrix.Rotation(tilt, 4, "Y") @ Vector((1, 0, 0))
    rig = {
        "scale": SCALE, "stud_m": STUD,
        "hubs": {"FL": to_roblox((AXF, TF, RF)), "FR": to_roblox((AXF, -TF, RF)), "RL": to_roblox((AXR, TR, RR)), "RR": to_roblox((AXR, -TR, RR))},
        "tyre_radius": {"F": round(RF / STUD, 4), "R": round(RR / STUD, 4)},
        "steering": {"centre": to_roblox((sx, sy, sz)), "axis": [round(-axis.y, 4), round(axis.z, 4), round(-axis.x, 4)]},
        "eye": to_roblox((0.02, DY, 0.985)),
        "seats": {"driver": to_roblox((-0.06, DY, 0.31)), "passenger": to_roblox((-0.06, -DY, 0.31))},
        "doors": {"L": to_roblox((0.15, 1.25, 0.45)), "R": to_roblox((0.15, -1.25, 0.45))},
        "exits": {"L": to_roblox((0.15, 1.75, 0.6)), "R": to_roblox((0.15, -1.75, 0.6))},
        "gauges": {"centre": to_roblox((0.458, DY, 0.785)), "size": [round(0.30 / STUD, 4), round(0.06 / STUD, 4)]},
        "headlights": [to_roblox((2.22, 0.76, 0.60)), to_roblox((2.22, -0.76, 0.60))],
        "taillights": [to_roblox((-2.37, 0.75, 0.80)), to_roblox((-2.37, -0.75, 0.80))],
        "exhaust": to_roblox((-2.39, 0.0, 0.43)),
        "fuelcap": to_roblox((-1.55, -0.93, 0.93)),
        "hull": {"min": to_roblox((2.30, 0.92, 0.14)), "max": to_roblox((-2.30, -0.92, 0.72))},
        "cabin": {"min": to_roblox((0.85, 0.72, 0.72)), "max": to_roblox((-0.60, -0.72, 1.10))},
        "length_studs": round((FRONT - REAR) / STUD, 3),
    }
    with open(os.path.join(OUT, "ToroRig.json"), "w") as f:
        json.dump(rig, f, indent=2)
    print("RIG written")


# ----------------------------------------------------------------------------- previews (right-side wheels are mirrored copies, photos only)
if not os.environ.get("SKIP_RENDER"):
    if os.environ.get("DECPREVIEW"):
        for _n, _o in [(o.name, o) for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("Toro_")]:
            for _k, _b in {"Paint": 18000, "Interior": 9000, "Carbon": 8000, "Under": 5000, "Trim": 5000, "Glass": 4000, "Disc": 2200}.items():
                if _k in _n: decimate_to(_o, _b)
    # put a wheel at each corner: left side is real, right side mirrored
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH" and (o.name.startswith("Toro_WheelF") or o.name.startswith("Toro_WheelR") or o.name == "Toro_Caliper"):
            c = o.copy(); c.data = o.data.copy()
            c.data.transform(Matrix.Scale(-1, 4, (0, 1, 0)))
            c.data.flip_normals()
            bpy.context.scene.collection.objects.link(c)
    render_studio("Toro")

