# Strada S: a late-1980s sport coupe (RBXfun's own model, in the spirit of the boxy touring-car homologation specials).
# Real dimensions (metres): 4.38 L x 1.68 W (over the box flares) x 1.37 H, 2.565 m wheelbase, 225/45 R17 on cross-spoke
# mesh wheels. +X forward, +Y left, +Z up, ground z = 0, origin at the centre of the wheelbase. Left-hand drive.
# Run: blender --background --factory-startup --python strada.py
#   env: SUBD (2), ENGINE (CYCLES|EEVEE), SAMPLES, VIEWS (comma list), SKIP_RENDER, EXPORT
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
import gunlib as G
import carkit as K
import trim as T

G.reset()
G._mats.clear()
PAINT = (0.16, 0.17, 0.18)        # graphite metallic (the catalog recolours it per car)
G.mat("Paint", PAINT, metal=0.5, rough=0.25)
_pb = G._mats["Paint"].node_tree.nodes.get("Principled BSDF")
for _k, _v in (("Coat Weight", 1.0), ("Coat Roughness", 0.03)):
    if _k in _pb.inputs:
        _pb.inputs[_k].default_value = _v
G.mat("Glass", (0.02, 0.025, 0.03), metal=0.0, rough=0.03, alpha=0.4)
G.mat("Trim", (0.012, 0.012, 0.013), metal=0.1, rough=0.45)        # satin black window frames, strips
G.mat("Rubber", (0.015, 0.015, 0.016), metal=0.0, rough=0.8)
G.mat("Carbon", (0.03, 0.03, 0.032), metal=0.1, rough=0.6)          # textured black plastics
G.mat("Under", (0.008, 0.008, 0.008), metal=0.0, rough=0.9)
G.mat("Interior", (0.035, 0.034, 0.033), metal=0.0, rough=0.85)
G.mat("Leather", (0.05, 0.035, 0.028), metal=0.0, rough=0.55)
G.mat("Lens", (0.75, 0.78, 0.82), metal=0.0, rough=0.02, alpha=0.25)
G.mat("Tail", (0.32, 0.01, 0.012), metal=0.0, rough=0.15)
G.mat("Reverse", (0.80, 0.81, 0.83), metal=0.0, rough=0.05, alpha=0.6)
G.mat("Plate", (0.72, 0.72, 0.69), metal=0.0, rough=0.5)
G.mat("Amber", (0.9, 0.42, 0.02), metal=0.0, rough=0.2)
G.mat("Metal", (0.55, 0.56, 0.58), metal=1.0, rough=0.25)
G.mat("Chrome", (0.85, 0.85, 0.87), metal=1.0, rough=0.08)
G.mat("Mirror", (0.30, 0.32, 0.35), metal=1.0, rough=0.02)
G.mat("Tire", (0.02, 0.02, 0.02), metal=0.0, rough=0.88)
G.mat("Rim", (0.62, 0.60, 0.55), metal=1.0, rough=0.25)
G.mat("RimDark", (0.03, 0.03, 0.03), metal=0.6, rough=0.5)
G.mat("Lip", (0.85, 0.85, 0.86), metal=1.0, rough=0.06)
G.mat("Disc", (0.32, 0.32, 0.33), metal=0.9, rough=0.45)
G.mat("Caliper", (0.02, 0.02, 0.022), metal=0.3, rough=0.4)
for _n, _c, _s in (("Tail", (1.0, 0.04, 0.03, 1), 0.6),):
    _p = G._mats[_n].node_tree.nodes.get("Principled BSDF")
    if "Emission Color" in _p.inputs:
        _p.inputs["Emission Color"].default_value = _c; _p.inputs["Emission Strength"].default_value = _s

FRONT, REAR = 2.10, -2.12
AXF, AXR = 1.2825, -1.2825
TF, TR = 0.718, 0.722                 # wheel centre y
RF = RR = 0.317                       # 225/45 R17
WF = WR = 0.225
RIM = 0.216                           # 17" rim radius

# ----------------------------------------------------------------------------- sections
# x, zb, zTop, wMax, zMid, wSh, zSh, wDeck, zDeck, wFacet, zFacet, wGH, zGH, wRoof, zRoof, wSill
S = K.Sections([
    (2.10, 0.260, 0.735, 0.800, 0.450, 0.800, 0.640, 0.785, 0.730, 0.550, 0.735, 0.360, 0.736, 0.160, 0.737, 0.760),
    (1.95, 0.200, 0.780, 0.815, 0.460, 0.820, 0.675, 0.790, 0.775, 0.550, 0.780, 0.360, 0.782, 0.160, 0.783, 0.790),
    (1.60, 0.170, 0.810, 0.820, 0.470, 0.825, 0.690, 0.795, 0.800, 0.560, 0.808, 0.370, 0.810, 0.170, 0.812, 0.800),
    (1.28, 0.165, 0.835, 0.822, 0.480, 0.826, 0.700, 0.795, 0.820, 0.570, 0.832, 0.380, 0.835, 0.180, 0.836, 0.805),
    (0.95, 0.160, 0.868, 0.818, 0.480, 0.822, 0.712, 0.790, 0.845, 0.590, 0.862, 0.430, 0.866, 0.270, 0.868, 0.805),
    (0.88, 0.160, 0.885, 0.816, 0.480, 0.820, 0.715, 0.788, 0.850, 0.660, 0.872, 0.580, 0.880, 0.500, 0.885, 0.805),
    (0.84, 0.160, 0.910, 0.815, 0.480, 0.820, 0.717, 0.786, 0.852, 0.720, 0.880, 0.700, 0.893, 0.660, 0.905, 0.805),
    (0.50, 0.160, 1.105, 0.815, 0.480, 0.820, 0.720, 0.785, 0.855, 0.735, 0.885, 0.715, 0.900, 0.630, 1.085, 0.805),
    (0.17, 0.160, 1.330, 0.815, 0.480, 0.820, 0.722, 0.785, 0.857, 0.735, 0.888, 0.710, 0.905, 0.600, 1.300, 0.805),
    (-0.10, 0.160, 1.370, 0.815, 0.480, 0.820, 0.723, 0.785, 0.858, 0.735, 0.890, 0.705, 0.908, 0.590, 1.340, 0.805),
    (-0.80, 0.160, 1.365, 0.816, 0.480, 0.821, 0.724, 0.786, 0.862, 0.733, 0.894, 0.700, 0.912, 0.585, 1.335, 0.805),
    (-1.05, 0.160, 1.250, 0.818, 0.480, 0.823, 0.725, 0.788, 0.866, 0.732, 0.898, 0.700, 0.915, 0.600, 1.225, 0.805),
    (-1.28, 0.165, 1.070, 0.822, 0.480, 0.826, 0.727, 0.790, 0.870, 0.730, 0.905, 0.700, 0.925, 0.640, 1.050, 0.805),
    (-1.45, 0.168, 0.985, 0.822, 0.482, 0.826, 0.729, 0.790, 0.880, 0.720, 0.930, 0.690, 0.945, 0.660, 0.970, 0.803),
    (-1.60, 0.170, 0.990, 0.820, 0.484, 0.825, 0.730, 0.785, 0.935, 0.580, 0.985, 0.380, 0.988, 0.170, 0.990, 0.800),
    (-1.95, 0.210, 0.995, 0.815, 0.490, 0.818, 0.732, 0.780, 0.945, 0.560, 0.990, 0.360, 0.993, 0.160, 0.995, 0.790),
    (-2.12, 0.280, 0.985, 0.800, 0.500, 0.800, 0.720, 0.770, 0.940, 0.550, 0.982, 0.350, 0.984, 0.160, 0.985, 0.760),
])


def flare(x):
    """Box flares over both axles: 1 within 0.33 m of an axle, easing out by 0.62 m."""
    return max(1 - K.smoothstep(0.33, 0.62, abs(x - AXF)), 1 - K.smoothstep(0.33, 0.62, abs(x - AXR)))


def ring(x):
    zb, zTop, wMax, zMid, wSh, zSh, wDeck, zDeck, wFacet, zFacet, wGH, zGH, wRoof, zRoof, wSill = [S(c, x) for c in range(1, 16)]
    f = flare(x)
    wMax += 0.03 * f; wSh += 0.026 * f; wSill += 0.012 * f
    return [
        (0.0, zb),                                        # P0 bottom centre
        (wSill - 0.06, zb),                               # P1 floor edge
        (wSill, zb + 0.06),                               # P2 sill
        ((wSill + wMax) / 2 + 0.012 + 0.02 * f, zb + (zMid - zb) * 0.55),   # P3 lower body / flare foot
        (wMax, zMid),                                     # P4 max width
        (wSh, zSh),                                       # P5 shoulder crease
        (wDeck, zDeck),                                   # P6 belt / hood edge
        (wFacet, zFacet),                                 # P7 window seal / hood facet
        (wGH, zGH),                                       # P8 window bottom
        (wRoof, zRoof),                                   # P9 roof rail / A-pillar
        (max(wRoof - 0.06, 0.04), zRoof + (zTop - zRoof) * 0.4),   # P10 pillar inner
        (wRoof * 0.5, zTop - 0.003),                      # P11 roof facet
        (0.0, zTop),                                      # P12 top centre
    ]


WIN = (-1.12, 0.84)         # side glass (door + quarter window)
BPIL = (-0.42, -0.33)       # B-pillar
WS = (0.17, 0.845)          # windshield
RW = (-1.47, -0.82)         # rear window
CABIN = (-1.47, 0.88)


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
        return "Trim" if inwin else "Paint"      # shadow-line black window frames
    for lo, hi in (WS, RW):
        if lo + 0.035 < x < hi - 0.03:
            return "Glass"
        if lo < x < hi:
            return "Trim"
    return "Paint"


def crease_fn(kk, x):
    c = {1: 0.9, 2: 0.6, 5: 1.0, 6: 0.85}.get(kk, 0.0)
    if kk in (8, 9):
        c = 0.9 if CABIN[0] < x < CABIN[1] else 0.0
    return c


stations = []
x = FRONT
while x > REAR + 1e-6:
    stations.append(round(x, 4))
    x -= 0.035 if (x > 1.9 or x < -1.9) else 0.055
stations.append(REAR)
stations = sorted(set(stations), reverse=True)
materials = ["Paint", "Glass", "Trim", "Rubber", "Carbon", "Under"]
body = K.build_body(stations, ring, mat_for, materials, FRONT, REAR, crease_fn, subd=int(os.environ.get("SUBD", "2")),
                    nose=((0.012, 0.95), (0.02, 0.62)), tail=((0.012, 0.95), (0.02, 0.62)), end_crease=0.95)
tr0 = K.tree(body)


def top_z(tr, x, y):
    loc, _, _, _ = tr.ray_cast(Vector((x, y, 3)), Vector((0, 0, -1)))
    return loc.z if loc else 0.8


# ----------------------------------------------------------------------------- openings: round wheel arches
cutters = []
for ax, r in ((AXF, RF + 0.036), (AXR, RR + 0.036)):
    for side in (1, -1):
        y0, y1 = (0.58, 1.3) if side > 0 else (-1.3, -0.58)
        cutters.append(K.prism(f"arch{ax}{side}", K.circle(ax, RF, r, 40), "y", y0, y1, "Under"))
K.cut(body, cutters)
tr = K.tree(body)


def arch_lip(ax, r, zc, side, name):
    """Rolled lip following the cut edge of a wheel arch (hides the raw cut and catches a highlight)."""
    bm = bmesh.new()
    U, V, tube = 48, 8, 0.016
    rows = []
    for i in range(U + 1):
        a = math.radians(-8 + 196 * i / U)
        c = Vector((ax + math.cos(a) * r, 0, zc + math.sin(a) * r))
        # find the skin's outer face at this point of the arch
        loc, nrm, _, _ = tr0.ray_cast(Vector((c.x, side * 2.0, c.z + 0.035 * math.sin(a))), Vector((0, -side, 0)))
        y = (loc.y if loc else side * 0.84) - side * 0.006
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


for ax in (AXF, AXR):
    for side in (1, -1):
        arch_lip(ax, RF + 0.036, RF, side, f"lip{ax}{side}")

# ----------------------------------------------------------------------------- front: black lamp band, quad round lamps, slim grille
K.project_poly(tr, "lampband", [(-0.775, 0.505), (0.775, 0.505), (0.775, 0.705), (-0.775, 0.705)], "x", -1, 0.002, "Carbon", "Carbon", cuts=6)
for side in (1, -1):
    for (ly, lr) in ((0.60, 0.084), (0.405, 0.074)):
        y = side * ly
        G.cyl(f"bezel{side}{ly}", (2.095, y, 0.605), (2.118, y, 0.605), lr + 0.012, G._mats["Chrome"], "Chrome", segs=36, bevel=0.003)
        G.cyl(f"reflector{side}{ly}", (2.10, y, 0.605), (2.117, y, 0.605), lr - 0.004, G._mats["Chrome"], "Chrome", segs=36, bevel=0)
        G.cyl(f"lamplens{side}{ly}", (2.117, y, 0.605), (2.124, y, 0.605), lr, G._mats["Lens"], "Lens", segs=36, bevel=0.002)
G.box("grilleframe", 2.096, 2.118, -0.15, 0.15, 0.515, 0.695, G._mats["Chrome"], "Chrome", bevel=0.01)
G.box("grillehole", 2.110, 2.122, -0.135, 0.135, 0.53, 0.68, G._mats["Under"], "Under", bevel=0.004)
for i in range(9):
    y = -0.12 + i * 0.03
    G.box(f"grillebar{i}", 2.112, 2.123, y - 0.004, y + 0.004, 0.53, 0.68, G._mats["Chrome"], "Chrome", bevel=0.001)
G.box("badge", 2.10, 2.125, -0.035, 0.035, 0.72, 0.745, G._mats["Chrome"], "Chrome", bevel=0.006)

# bumpers: body-coloured, wrapping round the corners, with a black rubbing strip; black air dam below the front one
FB = [(1.92, 0.835), (2.10, 0.82), (2.185, 0.75), (2.205, 0.0), (2.185, -0.75), (2.10, -0.82), (1.92, -0.835),
      (1.92, -0.79), (2.07, -0.77), (2.085, 0.0), (2.07, 0.77), (1.92, 0.79)]
K.rounded(K.prism("frontbumper", FB, "z", 0.255, 0.49, "Paint", "Paint"), 0.03, 4)
FS = [(1.95, 0.842), (2.11, 0.828), (2.196, 0.755), (2.216, 0.0), (2.196, -0.755), (2.11, -0.828), (1.95, -0.842),
      (1.95, -0.80), (2.10, -0.79), (2.19, 0.0), (2.10, 0.79), (1.95, 0.80)]
K.rounded(K.prism("frontstrip", FS, "z", 0.395, 0.43, "Carbon", "Carbon"), 0.008, 2)
K.rounded(K.prism("airdam", [(1.95, 0.80), (2.19, 0.74), (2.20, 0.0), (2.19, -0.74), (1.95, -0.80)], "z", 0.13, 0.26, "Carbon", "Carbon"), 0.02, 3)
for side in (1, -1):
    y0, y1 = sorted((side * 0.63, side * 0.76))
    G.box(f"indicator{side}", 2.17, 2.215, y0, y1, 0.44, 0.475, G._mats["Amber"], "Amber", bevel=0.006)
    y0, y1 = sorted((side * 0.30, side * 0.44))
    G.cyl(f"fog{side}", (2.17, side * 0.37, 0.20), (2.20, side * 0.37, 0.20), 0.045, G._mats["Lens"], "Lens", segs=24, bevel=0.003)
RB = [(-1.92, 0.835), (-2.10, 0.82), (-2.19, 0.75), (-2.21, 0.0), (-2.19, -0.75), (-2.10, -0.82), (-1.92, -0.835),
      (-1.92, -0.79), (-2.08, -0.77), (-2.095, 0.0), (-2.08, 0.77), (-1.92, 0.79)]
K.rounded(K.prism("rearbumper", list(reversed(RB)), "z", 0.25, 0.50, "Paint", "Paint"), 0.03, 4)
RS = [(-1.95, 0.842), (-2.11, 0.828), (-2.20, 0.755), (-2.22, 0.0), (-2.20, -0.755), (-2.11, -0.828), (-1.95, -0.842),
      (-1.95, -0.80), (-2.10, -0.79), (-2.195, 0.0), (-2.10, 0.79), (-1.95, 0.80)]
K.rounded(K.prism("rearstrip", list(reversed(RS)), "z", 0.40, 0.435, "Carbon", "Carbon"), 0.008, 2)
K.rounded(K.prism("diffuser", list(reversed([(-1.95, 0.78), (-2.19, 0.72), (-2.20, 0.0), (-2.19, -0.72), (-1.95, -0.78)])), "z", 0.15, 0.255, "Carbon", "Carbon"), 0.02, 3)
# number plate in a black surround, set into the bumper; red reflectors at the bumper corners
G.box("platesurround", -2.213, -2.199, -0.268, 0.268, 0.272, 0.393, G._mats["Trim"], "Trim", bevel=0.004)
G.box("plate", -2.2165, -2.2125, -0.255, 0.255, 0.282, 0.383, G._mats["Plate"], "Plate", bevel=0.003)
for side in (1, -1):
    y0, y1 = sorted((side * 0.64, side * 0.73))
    G.box(f"reflector{side}", -2.200, -2.185, y0, y1, 0.300, 0.335, G._mats["Tail"], "Tail", bevel=0.004)
for k, y in enumerate((0.42, 0.54)):
    G.cyl(f"exhaust{k}", (-2.05, y, 0.21), (-2.25, y, 0.21), 0.038, G._mats["Chrome"], "Chrome", segs=24, bevel=0.004)
    G.cyl(f"exhaustin{k}", (-2.20, y, 0.21), (-2.255, y, 0.21), 0.030, G._mats["Under"], "Under", segs=24, bevel=0)

# ----------------------------------------------------------------------------- tail lights: full-width style units either side of the boot lid
# real units, not decals: a black bezel standing proud of the panel, lenses raised again inside it
# (amber indicator band on top, red tail lamp, clear reverse lamp inboard), with raised ribs across the red
for side in (1, -1):
    s = side
    box = lambda y0, z0, y1, z1: K.mirror_outline([(y0, z0), (y1, z0), (y1, z1), (y0, z1)], s, 0)
    K.project_slab(tr, f"tailbezel{s}", box(0.383, 0.693, 0.792, 0.892), "x", 1, 0.0, 0.010, "Trim", "Trim")
    K.project_slab(tr, f"tailamber{s}", box(0.398, 0.848, 0.778, 0.879), "x", 1, 0.008, 0.008, "Amber", "Amber")
    K.project_slab(tr, f"tailred{s}", box(0.532, 0.707, 0.778, 0.840), "x", 1, 0.008, 0.008, "Tail", "Tail")
    K.project_slab(tr, f"tailredin{s}", box(0.398, 0.780, 0.524, 0.840), "x", 1, 0.008, 0.008, "Tail", "Tail")
    K.project_slab(tr, f"reverse{s}", box(0.398, 0.707, 0.524, 0.772), "x", 1, 0.008, 0.008, "Reverse", "Reverse")
    for zz in (0.735, 0.765, 0.795, 0.822):        # ribbed lens
        K.project_slab(tr, f"rib{s}{zz}", box(0.536, zz - 0.0035, 0.774, zz + 0.0035), "x", 1, 0.016, 0.003, "Trim", "Trim")
    # the boot lid drops between the lamps to the bumper: its shut line on the rear face
    for q in K.strip([(0.75 * s, 0.975), (0.75 * s, 0.897), (0.381 * s, 0.897), (0.381 * s, 0.512)], 0.005):
        K.project_poly(tr, f"bootshut{s}", q if s > 0 else list(reversed(q)), "x", 1, 0.0015, "Under", "Under", cuts=1)
for q in K.strip([(-0.381, 0.512), (0.381, 0.512)], 0.005):
    K.project_poly(tr, "bootshutlow", q, "x", 1, 0.0015, "Under", "Under", cuts=1)
# chrome finisher across the lid at lamp height, and a small badge on the right of the lid
K.project_slab(tr, "bootlip", [(-0.355, 0.861), (0.355, 0.861), (0.355, 0.871), (-0.355, 0.871)], "x", 1, 0.0, 0.005, "Chrome", "Chrome")
K.project_slab(tr, "badge_r", [(-0.33, 0.80), (-0.21, 0.80), (-0.21, 0.822), (-0.33, 0.822)], "x", 1, 0.0, 0.004, "Chrome", "Chrome")
# a lock barrel under the finisher
K.project_slab(tr, "bootlock", [(p[0], p[1]) for p in K.circle(0.0, 0.835, 0.016, 16)], "x", 1, 0.0, 0.006, "Chrome", "Chrome")
# rear lip spoiler on the boot lid
G.profile("spoiler", [(-1.90, 0.995), (-2.12, 0.99), (-2.135, 1.045), (-2.05, 1.05)], -0.70, 0.70, G._mats["Paint"], "Paint", bevel=0.008, segs=3)

# ----------------------------------------------------------------------------- shut lines, rubbing strips, handles, mirrors, wipers, aerial, fuel flap
for side in (1, -1):
    s = side
    lines = [
        [(0.86, 0.20), (0.865, 0.55), (0.86, 0.85)],       # front of the door
        [(-0.52, 0.20), (-0.52, 0.55), (-0.50, 0.86)],      # rear of the door
        [(0.86, 0.205), (-0.52, 0.205)],                    # door bottom
        [(2.05, 0.735), (1.88, 0.775), (1.40, 0.82)],       # bonnet edge front
    ]
    for k, pl in enumerate(lines[:3]):
        for q in K.strip(pl, 0.005):
            K.project_poly(tr, f"shut{s}{k}", q if s > 0 else list(reversed(q)), "y", -s, 0.0015, "Under", "Under", cuts=1)
    # rubbing strip along the waist, broken by the wheel arches
    for k, seg in enumerate(([(2.05, 0.50), (1.68, 0.50)], [(0.90, 0.50), (-0.90, 0.50)], [(-1.68, 0.50), (-2.08, 0.50)])):
        for q in K.strip(seg, 0.032):
            K.project_poly(tr, f"rub{s}{k}", q if s > 0 else list(reversed(q)), "y", -s, 0.008, "Carbon", "Carbon", cuts=2)
    # flush door handle
    hy0, hy1 = sorted((s * 0.812, s * 0.835))
    G.box(f"handle{s}", -0.44, -0.30, hy0, hy1, 0.79, 0.815, G._mats["Carbon"], "Carbon", bevel=0.005)
    # door mirror: a smooth black 80s pod on a short stalk from the sail
    T.door_mirror(f"mirror{s}", s, (0.71, s * 0.815, 0.88), length=0.18, height=0.10, depth=0.11, paint="Carbon", glass="Mirror", stalk="Carbon")
# bonnet and boot shut lines (from above)
for k, pl in enumerate(([(2.06, 0.765), (0.90, 0.765)], [(2.06, -0.765), (0.90, -0.765)], [(0.90, 0.765), (0.90, -0.765)],
                        [(-1.50, 0.75), (-2.08, 0.75)], [(-1.50, -0.75), (-2.08, -0.75)], [(-1.50, 0.75), (-1.50, -0.75)])):
    for q in K.strip(pl, 0.005):
        K.project_poly(tr, f"lid{k}", q, "z", -1, 0.0015, "Under", "Under", cuts=1)
# fuel flap on the right rear quarter
K.project_poly(tr, "fuelflap", [(p[0], p[1]) for p in K.circle(-1.50, 0.80, 0.075, 24)], "y", 1, 0.0015, "Paint", "Paint", cuts=2)
for q in K.strip([(p[0], p[1]) for p in K.circle(-1.50, 0.80, 0.078, 24)] + [(-1.50 + 0.078, 0.80)], 0.004):
    K.project_poly(tr, "fuelline", list(reversed(q)), "y", 1, 0.002, "Under", "Under", cuts=0)
# wipers on the cowl, aerial on the rear wing
for k, (wy, ang) in enumerate(((0.30, 8), (-0.25, 8))):
    z = top_z(tr, 0.80, wy) + 0.012
    o = G.box(f"wiper{k}", -0.33, 0.33, -0.009, 0.009, -0.006, 0.006, G._mats["Carbon"], "Carbon", bevel=0.002)
    o.data.transform(Matrix.Translation((0.80, wy, z)) @ Matrix.Rotation(math.radians(90 - ang), 4, "Z"))
G.cyl("aerial", (-1.60, -0.74, 0.96), (-1.78, -0.74, 1.62), 0.004, G._mats["Chrome"], "Chrome", segs=8, bevel=0)

# ----------------------------------------------------------------------------- wheel wells
for ax in (AXF, AXR):
    for side in (1, -1):
        y0, y1 = (0.50, 0.80) if side > 0 else (-0.80, -0.50)
        K.liner(ax, RF + 0.045, RF, y0, y1, f"liner{ax}{side}")


# ----------------------------------------------------------------------------- cross-spoke mesh wheels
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


def spoke(name, p0, p1, y, width, depth, mat, group):
    """Flat blade between two points in the wheel plane (x,z) at depth y."""
    d = Vector((p1[0] - p0[0], p1[1] - p0[1]))
    L = d.length
    o = G.box(name, 0, L, -depth / 2, depth / 2, -width / 2, width / 2, mat, group, bevel=0.0015)
    th = math.atan2(d.y, d.x)
    o.data.transform(Matrix.Translation((p0[0], y, p0[1])) @ Matrix.Rotation(-th, 4, "Y"))
    return o


def mesh_wheel(prefix, centre, radius, width, rim_r, side=1, n=15):
    cx, cy, cz = centre
    w = width / 2
    face = cy + side * (w * 0.72)
    tyre(prefix, centre, radius, width, rim_r, side)
    # barrel stops behind the dark dish so the mesh spokes stand in front of it
    G.cyl(prefix + "_barrel", (cx, cy - side * w * 0.85, cz), (cx, face - side * 0.115, cz), rim_r, G._mats["Rim"], prefix + "_Rim", segs=56, bevel=0.002)
    lip = G.cyl(prefix + "_lip", (cx, face - side * 0.012, cz), (cx, face + side * 0.006, cz), rim_r + 0.014, G._mats["Lip"], prefix + "_Lip", segs=56, bevel=0.003)
    G.boolean_cut(lip, [G.cyl(prefix + "_liphole", (cx, face - side * 0.03, cz), (cx, face + side * 0.03, cz), rim_r - 0.022, G._mats["Lip"], "Cut", segs=56, bevel=0)])
    G.cyl(prefix + "_dish", (cx, face - side * 0.11, cz), (cx, face - side * 0.10, cz), rim_r - 0.004, G._mats["RimDark"], prefix + "_RimDark", segs=48, bevel=0)
    # the mesh: two crossing sets of thin spokes from the hub ring to the rim, standing slightly proud at the rim
    r_in, r_out = 0.072, rim_r - 0.018
    dl = 2 * math.pi / n * 0.95
    for i in range(n):
        a = 2 * math.pi * i / n
        p0 = (cx + math.cos(a) * r_in, cz + math.sin(a) * r_in)
        for sgn in (1, -1):
            b = a + sgn * dl
            p1 = (cx + math.cos(b) * r_out, cz + math.sin(b) * r_out)
            spoke(f"{prefix}_sp{i}{sgn}", p0, p1, face - side * (0.022 if sgn > 0 else 0.03), 0.011, 0.016, G._mats["Rim"], prefix + "_Rim")
    # hub with five nuts and a centre cap; little bolts round the lip
    G.cyl(prefix + "_hub", (cx, face - side * 0.04, cz), (cx, face - side * 0.012, cz), 0.085, G._mats["Rim"], prefix + "_Rim", segs=36, bevel=0.006)
    for k in range(5):
        a = 2 * math.pi * k / 5
        G.cyl(f"{prefix}_nut{k}", (cx + math.cos(a) * 0.052, face - side * 0.014, cz + math.sin(a) * 0.052),
              (cx + math.cos(a) * 0.052, face - side * 0.002, cz + math.sin(a) * 0.052), 0.011, G._mats["Lip"], prefix + "_Lip", segs=6, bevel=0.001)
    G.cyl(prefix + "_cap", (cx, face - side * 0.016, cz), (cx, face + side * 0.002, cz), 0.032, G._mats["Lip"], prefix + "_Lip", segs=28, bevel=0.004)
    for k in range(24):
        a = 2 * math.pi * k / 24
        rr = rim_r - 0.004
        G.cyl(f"{prefix}_bolt{k}", (cx + math.cos(a) * rr, face - side * 0.004, cz + math.sin(a) * rr),
              (cx + math.cos(a) * rr, face + side * 0.004, cz + math.sin(a) * rr), 0.0045, G._mats["Lip"], prefix + "_Lip", segs=6, bevel=0)
    # brake disc and caliper
    G.cyl(prefix + "_disc", (cx, face - side * 0.085, cz), (cx, face - side * 0.06, cz), rim_r - 0.045, G._mats["Disc"], prefix + "_Disc", segs=48, bevel=0.001)
    G.cyl(prefix + "_dischat", (cx, face - side * 0.09, cz), (cx, face - side * 0.055, cz), 0.09, G._mats["RimDark"], prefix + "_RimDark", segs=32, bevel=0.002)
    ca = math.radians(30 if cx > 0 else 150)
    rr = rim_r - 0.085
    bmc = bmesh.new(); bmesh.ops.create_cube(bmc, size=1); bmesh.ops.scale(bmc, vec=(0.07, 0.05, 0.12), verts=bmc.verts)
    mec = bpy.data.meshes.new(prefix + "_caliper"); bmc.to_mesh(mec); bmc.free()
    mec.transform(Matrix.Translation((cx + math.cos(ca) * rr, face - side * 0.072, cz + math.sin(ca) * rr)) @ Matrix.Rotation(-(ca - math.pi / 2), 4, "Y"))
    cal = bpy.data.objects.new(prefix + "_caliper", mec); bpy.context.scene.collection.objects.link(cal)
    cal.data.materials.append(G._mats["Caliper"]); cal["group"] = "Caliper"
    K.rounded(cal, 0.012, 3)


WHEELS = []
for tag, ax, ty, rad in (("F", AXF, TF, RF), ("R", AXR, TR, RR)):
    mesh_wheel(f"Wheel{tag}", (ax, ty, rad), rad, WF, RIM, 1)
    WHEELS.append((tag, ax, ty, rad))

# ----------------------------------------------------------------------------- interior: sculpted late-80s cockpit
# Smooth panels (trim.py) baked onto light game meshes: grained black leather, grey cloth seat inserts, grey stitching,
# a hooded binnacle over the dials, a cassette head unit on the stack, rectangular vents.
import cabin as C
C.materials()
T.leather("SeatLeather", (0.040, 0.038, 0.037), seams=None)
T.leather("SeatInsert", (0.060, 0.060, 0.064), grain=1600, rough=0.95, seams=None)        # 80s cloth insert
T.soft_plastic("DashPlastic", (0.030, 0.030, 0.031), rough=0.75, grain=1100)               # grained hard plastic
T.leather("DashLeather", (0.034, 0.033, 0.033), seams=None, rough=0.7)
T.soft_plastic("DoorPlastic", (0.032, 0.032, 0.033), rough=0.7)
T.leather("DoorLeather", (0.055, 0.055, 0.058), grain=1600, rough=0.95, seams=None)         # cloth door insert
T.soft_plastic("Headliner", (0.11, 0.11, 0.105), rough=0.95, grain=1400)
DY = 0.36
SW = (0.36, DY, 0.80, math.radians(22))     # column rakes DOWN into the dash: the wheel faces the driver
THREAD = (0.30, 0.30, 0.29)
G.box("floor", -1.40, 0.95, -0.76, 0.76, 0.16, 0.22, G._mats["Carbon"], "Carbon", bevel=0.01)
PROFILE = [(0.88, 0.875), (0.76, 0.885), (0.64, 0.885), (0.57, 0.875), (0.535, 0.835), (0.525, 0.76), (0.53, 0.68),
           (0.555, 0.60), (0.65, 0.545), (0.80, 0.53)]
dash = T.dash("dash", PROFILE, -0.76, 0.76, DY, hood=(0.065, 0.075, 0.05), stack=(0.03, 0.15, 0.07))


def dash_x(y, z):
    """Where the (subdivided) dash face is at (y, z), probing forward from the cabin."""
    dg = bpy.context.evaluated_depsgraph_get()
    ok, loc, n, idx, ob, mw = bpy.context.scene.ray_cast(dg, Vector((0.0, y, z)), Vector((1, 0, 0)))
    assert ok and ob.name == "dash", (y, z, ob.name if ob else None)
    return loc.x


CABIN = {
    "CabinDash": [dash, T.console("console", 0.50, -0.66, 0.12, 0.44)],
    "CabinDoorL": [T.door("door1", 1, 0.765, -0.50, 0.84, 0.24, 0.84)],
    "CabinDoorR": [T.door("door-1", -1, -0.765, -0.50, 0.84, 0.24, 0.84)],
    "CabinRoof": [T.headliner("headliner", -0.80, 0.10, 0.53, 1.285)],
}
for k, s2 in (("CabinSeatL", 1), ("CabinSeatR", -1)):
    parts = T.sport_seat(f"seat{s2}", s2 * DY, 0.12, -0.42, 0.22, 0.42, 1.02, lean=0.18, w=0.48)
    T.close_pillow_ends(parts[-1])
    CABIN[k] = parts
# fittings placed on the sculpted dash face
GAUGE_X = dash_x(DY, 0.80) - 0.004
xr = dash_x(0.03, 0.665)
SCREEN = C.head_unit("radio", xr - 0.004, 0.03, 0.665, 0.18, 0.05, "80s")
xc = dash_x(0.03, 0.59)
C.climate("climate", xc - 0.004, 0.03, 0.59, 0.20, 0.06)
for vy0, vy1 in ((-0.07, 0.02), (0.04, 0.13)):
    vx = dash_x((vy0 + vy1) / 2, 0.76)
    C.vent_rect(f"ventc{vy0}", vx - 0.004, vy0, vy1, 0.735, 0.78, vanes=4)
for vy in (0.66, -0.66):
    vx = dash_x(vy, 0.76)
    C.vent_rect(f"vento{vy}", vx - 0.004, vy - 0.05, vy + 0.05, 0.735, 0.78, vanes=4)
C.hazard("hazard", dash_x(0.03, 0.715) - 0.002, 0.03, 0.715)
C.column("column", SW)
C.gear_lever("shift", 0.08, 0.0, 0.44, "80s")
C.handbrake("handbrake", -0.08, 0.0, 0.47, length=0.24)
C.steering_wheel(SW, "80s", accent="Tail")
# rear bench and parcel shelf (rarely seen; plain leather)
G.profile("rearcushion", [(-0.80, 0.26), (-1.22, 0.26), (-1.24, 0.40), (-0.82, 0.42)], -0.62, 0.62, G._mats["Leather"], "Leather", bevel=0.04, segs=3)
G.profile("rearback", [(-1.20, 0.38), (-1.30, 0.40), (-1.42, 0.90), (-1.32, 0.92)], -0.62, 0.62, G._mats["Leather"], "Leather", bevel=0.04, segs=3)
G.box("parcelshelf", -1.62, -1.38, -0.66, 0.66, 0.90, 0.93, G._mats["Interior"], "Interior", bevel=0.01)
print("STRADA FIT gauge_x", round(GAUGE_X, 4), "radio_x", round(xr, 4), "climate_x", round(xc, 4))
TEX_OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out", "tex")
if not os.environ.get("NO_BAKE"):
    for k, objs in CABIN.items():
        st = T.SEAT_STITCHES if "Seat" in k else (None if k == "CabinRoof" else T.CABIN_STITCHES)
        jo, paths = T.bake_atlas("Strada_" + k, objs, TEX_OUT, size=1024 if k != "CabinRoof" else 512,
                                 samples=int(os.environ.get("BAKE_SAMPLES", "24")), stitches=st, thread=THREAD, low=(k != "CabinRoof"))
        # one material on the game mesh (the look comes from the baked maps in Roblox)
        keep = jo.data.materials[0]
        jo.data.materials.clear(); jo.data.materials.append(keep)
        for poly in jo.data.polygons:
            poly.material_index = 0
        jo["group"] = k
        print("CABIN", k, len(jo.data.polygons), paths["color"])

# ----------------------------------------------------------------------------- shell, shading, merge
parts = K.finish_shell(body, "Strada", thickness=0.012, bevel=0.0)
K.smooth_pieces("Strada_")
objs = G.merge_groups("Strada")
print("TRIS", {o.name: G.tri_count([o]) for o in objs}, "TOTAL", G.tri_count(objs))

# ----------------------------------------------------------------------------- export (EXPORT=1)
SCALE = 1.65
X = K.Exporter("Strada", SCALE)
if os.environ.get("EXPORT"):
    scene = {o.name: o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("Strada_")}
    for name, o in list(scene.items()):
        for key, b in {"Lining": 9000, "Interior": 19000, "Leather": 19000, "Carbon": 9000, "Under": 12000, "Trim": 12000, "Glass": 6000, "Disc": 2400}.items():
            if key in name:
                K.decimate_to(o, b)
    paint = scene.get("Strada_Paint") or next(o for n, o in scene.items() if n.startswith("Strada_Paint"))
    pieces = K.split_by_x(paint, [0.70, -0.70], "PaintPart")
    scene = {o.name: o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("Strada_")}
    wheel = {"F": [], "R": []}
    body_parts, steer = [], []
    calipers = None
    for name, o in scene.items():
        if name.startswith("Strada_WheelF"): wheel["F"].append(o)
        elif name.startswith("Strada_WheelR"): wheel["R"].append(o)
        elif name.startswith("Strada_Steering"): steer.append(o)
        elif name == "Strada_Caliper": calipers = o
        else: body_parts.append(o)
    X.fbx("StradaBody.fbx", body_parts)
    for tag, ax, ty, rad in WHEELS:
        X.fbx(f"StradaWheel{tag}.fbx", wheel[tag], pivot=(ax, ty, rad))
    if calipers:
        for tag, ax, ty, rad in WHEELS:
            bm = bmesh.new(); bm.from_mesh(calipers.data)
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if (f.calc_center_median().x > 0) != (ax > 0)], context="FACES")
            me = bpy.data.meshes.new(f"Caliper{tag}"); bm.to_mesh(me); bm.free()
            me.materials.append(G._mats["Caliper"])
            co = bpy.data.objects.new(f"Strada_Caliper{tag}", me); bpy.context.scene.collection.objects.link(co)
            X.fbx(f"StradaCaliper{tag}.fbx", [co], pivot=(ax, ty, rad))
    sx, sy, sz, tilt = SW
    X.fbx("StradaSteering.fbx", steer, pivot=(sx, sy, sz), pre=Matrix.Rotation(-tilt, 4, "Y"))
    axis = Matrix.Rotation(tilt, 4, "Y") @ Vector((1, 0, 0))
    r = X.r
    X.rig({
        "scale": SCALE, "stud_m": X.stud,
        "hubs": {"FL": r((AXF, TF, RF)), "FR": r((AXF, -TF, RF)), "RL": r((AXR, TR, RR)), "RR": r((AXR, -TR, RR))},
        "tyre_radius": {"F": round(RF / X.stud, 4), "R": round(RR / X.stud, 4)},
        "steering": {"centre": r((sx, sy, sz)), "axis": [round(-axis.y, 4), round(axis.z, 4), round(-axis.x, 4)]},
        "eye": r((-0.16, DY, 1.15)),
        "seats": {"driver": r((-0.20, DY, 0.42)), "passenger": r((-0.20, -DY, 0.42))},
        "doors": {"L": r((0.10, 1.10, 0.50)), "R": r((0.10, -1.10, 0.50))},
        "exits": {"L": r((0.10, 1.55, 0.60)), "R": r((0.10, -1.55, 0.60))},
        "gauges": {"centre": r((GAUGE_X, DY, 0.80)), "size": [round(0.36 / X.stud, 4), round(0.075 / X.stud, 4)]},
        "screen": {"centre": r(tuple(SCREEN[0])), "size": [round(SCREEN[1][0] / X.stud, 4), round(SCREEN[1][1] / X.stud, 4)]},
        "headlights": [r((2.12, 0.50, 0.605)), r((2.12, -0.50, 0.605))],
        "taillights": [r((-2.13, 0.60, 0.79)), r((-2.13, -0.60, 0.79))],
        "exhaust": r((-2.25, 0.48, 0.21)),
        "fuelcap": r((-1.50, -0.86, 0.80)),
        "hull": {"min": r((2.18, 0.83, 0.17)), "max": r((-2.18, -0.83, 0.86))},
        "cabin": {"min": r((0.84, 0.70, 0.86)), "max": r((-1.45, -0.70, 1.33))},
        "length_studs": round((2.22 - -2.22) / X.stud, 3),
    })

# ----------------------------------------------------------------------------- previews
if not os.environ.get("SKIP_RENDER"):
    K.mirror_wheels_for_preview(("Strada_WheelF", "Strada_WheelR", "Strada_Caliper"))
    K.render_studio("Strada", {
        "front34": ((4.9, -4.2, 1.15), (0.25, 0, 0.55), 55),
        "rear34": ((-4.8, -4.0, 1.35), (-0.3, 0, 0.6), 55),
        "rear": ((-6.6, 0.0, 0.95), (0, 0, 0.62), 55),
        "taildetail": ((-3.4, -1.3, 0.95), (-2.15, -0.55, 0.72), 45),
        "cabin": ((-0.30, -0.05, 1.10), (0.6, 0.15, 0.70), 24),
        "side": ((0.0, -8.4, 0.75), (0.0, 0, 0.6), 55),
        "front": ((7.6, 0.0, 0.85), (0, 0, 0.6), 55),
        "wheel": ((1.6, -1.9, 0.45), (1.28, -0.72, 0.32), 55),
        "cockpit": ((-0.16, 0.36, 1.15), (1.2, 0.36, 0.95), 20),
    })
