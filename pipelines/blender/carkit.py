# carkit: shared machinery for RBXfun car bodies (Blender, headless).
# A car script supplies its sections (keys), materials and details; carkit builds the subdivided body,
# cuts openings, projects details onto the surface, finishes the shell, renders studio previews and exports
# FBX pieces + a rig json in Roblox studs/axes.
# Conventions: metres, +X forward, +Y left, +Z up, ground z = 0, origin at the centre of the wheelbase.
import bpy, bmesh, math, os, json
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon
import gunlib as G

OUT = G.OUT


# ----------------------------------------------------------------------------- sections
class Sections:
    """Key sections [(x, v1, v2, ...)] front -> rear, interpolated with monotone (PCHIP) cubics: no overshoot, no ripples."""
    def __init__(self, keys):
        self.K = keys
        self._s = {}

    def _slopes(self, col):
        if col in self._s:
            return self._s[col]
        xs = [-k[0] for k in self.K]
        ys = [k[col] for k in self.K]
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
        self._s[col] = (xs, ys, h, m)
        return self._s[col]

    def __call__(self, col, x):
        xs, ys, h, m = self._slopes(col)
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


def smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


# ----------------------------------------------------------------------------- body
def build_body(stations, ring_fn, mat_for, materials, front, rear, crease_fn, subd=2,
               nose=((0.022, 0.9), (0.032, 0.55)), tail=((0.012, 0.93), (0.02, 0.6)), end_crease=0.8, name="Body"):
    """Quad cage lofted through ring_fn(x) at each station, closed by shrinking rings at both ends,
    creased by crease_fn(ring_index, x) (0..1), subdivided and baked."""
    bm = bmesh.new()
    crease = bm.edges.layers.float.get("crease_edge") or bm.edges.layers.float.new("crease_edge")
    rings, xs = [], []
    nhalf = len(ring_fn(0.0))

    def add_ring(x, half):
        pts = [(x, y, z) for (y, z) in half] + [(x, -y, z) for (y, z) in reversed(half[1:-1])]
        rings.append([bm.verts.new(p) for p in pts]); xs.append(x)

    def shrunk(x, f):
        half = ring_fn(x)
        zc = (half[0][1] + half[-1][1]) / 2
        return [(y * f, zc + (z - zc) * f) for (y, z) in half]

    for dx, f in reversed(nose):
        add_ring(front + dx, shrunk(front, f))
    for x in stations:
        add_ring(x, ring_fn(x))
    for dx, f in tail:
        add_ring(rear - dx, shrunk(rear, f))
    n = len(rings[0])
    mi = {m: i for i, m in enumerate(materials)}
    first_real, last_real = len(nose), len(nose) + len(stations) - 1
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        xm = (xs[i] + xs[i + 1]) / 2
        cap = i < first_real or i >= last_real
        for k in range(n):
            k2 = (k + 1) % n
            f = bm.faces.new((a[k], a[k2], b[k2], b[k]))
            seg = k if k < nhalf - 1 else (n - 1 - k)
            f.material_index = mi["Paint"] if (cap and seg >= 1) else mi[mat_for(min(max(xm, rear), front), seg)]
    f0 = bm.faces.new(list(reversed(rings[0]))); f0.material_index = mi["Paint"]
    f1 = bm.faces.new(rings[-1]); f1.material_index = mi["Paint"]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.index_update()
    for e in bm.edges:
        i0, i1 = e.verts[0].index, e.verts[1].index
        a, b = (i0 // n, i0 % n), (i1 // n, i1 % n)
        if a[1] == b[1]:
            kk = a[1] if a[1] < nhalf else n - a[1]
            c = crease_fn(kk, (xs[a[0]] + xs[b[0]]) / 2)
            if c > 0:
                e[crease] = c
        elif a[0] == b[0] and a[0] in (first_real, last_real):
            e[crease] = end_crease
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for m in materials:
        o.data.materials.append(G._mats[m])
    for p in o.data.polygons:
        p.use_smooth = True
    sd = o.modifiers.new("subd", "SUBSURF"); sd.levels = subd; sd.render_levels = subd; sd.boundary_smooth = "PRESERVE_CORNERS"
    bake(o)
    return o


def bake(o):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    o.modifiers.clear()
    old = o.data; o.data = me; bpy.data.meshes.remove(old)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def tree(o):
    return BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())


# ----------------------------------------------------------------------------- solids & cutters
def prism(name, outline, axis, a0, a1, mat, group="Cut"):
    """Prism from a 2D outline. axis 'x': (y,z) extruded in x. 'y': (x,z) in y. 'z': (x,y) in z."""
    bm = bmesh.new()

    def P(u, v, w):
        if axis == "x": return (w, u, v)
        if axis == "y": return (u, w, v)
        return (u, v, w)
    lo = [bm.verts.new(P(u, v, a0)) for (u, v) in outline]
    hi = [bm.verts.new(P(u, v, a1)) for (u, v) in outline]
    n = len(outline)
    bm.faces.new(lo); bm.faces.new(list(reversed(hi)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(G._mats[mat]); o["group"] = group
    return o


def circle(cx, cz, r, n=32, start=0.0):
    return [(cx + math.cos(start + 2 * math.pi * i / n) * r, cz + math.sin(start + 2 * math.pi * i / n) * r) for i in range(n)]


def rounded(o, width, segs=3, angle=40):
    b = o.modifiers.new("bevel", "BEVEL"); b.width = width; b.segments = segs
    b.limit_method = "ANGLE"; b.angle_limit = math.radians(angle); b.harden_normals = True
    return o


def cut(body, cutters, transfer=("Under", "Trim")):
    for c in cutters:
        m = body.modifiers.new("cut", "BOOLEAN")
        m.operation = "DIFFERENCE"; m.object = c; m.solver = "EXACT"
        try:
            m.material_mode = "TRANSFER"
        except Exception:
            pass
        c.hide_render = True; c.hide_viewport = True; c["cutter"] = True
    for mname in transfer:
        if G._mats[mname].name not in [m.name for m in body.data.materials]:
            body.data.materials.append(G._mats[mname])
    bake(body)


def arch_cut(body, arches, ymin=0.5):
    """Wheel openings without boolean slivers: delete the skin inside each circle (in x/z, beyond |y| > ymin),
    then snap the hole's boundary onto the exact circle."""
    bm = bmesh.new(); bm.from_mesh(body.data)
    inside = lambda co, ax, zc, r: (co.x - ax) ** 2 + (co.z - zc) ** 2 < r * r
    # refine the skin in a band around each circle so the snapped edge only moves vertices by millimetres
    band = set()
    for f in bm.faces:
        c = f.calc_center_median()
        for (ax, zc, r) in arches:
            if abs(c.y) > ymin and abs(math.hypot(c.x - ax, c.z - zc) - r) < 0.06:
                band.add(f)
    edges = list({e for f in band for e in f.edges})
    bmesh.ops.subdivide_edges(bm, edges=edges, cuts=3, use_grid_fill=True, smooth=0.0)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    kill = set()
    for f in bm.faces:
        c = f.calc_center_median()
        for (ax, zc, r) in arches:
            if abs(c.y) > ymin and inside(c, ax, zc, r):
                kill.add(f)
    bmesh.ops.delete(bm, geom=list(kill), context="FACES")
    for v in bm.verts:
        if abs(v.co.y) <= ymin or not any(len(e.link_faces) == 1 for e in v.link_edges):
            continue
        for (ax, zc, r) in arches:
            d = Vector((v.co.x - ax, 0, v.co.z - zc))
            if d.length < r + 0.02 and v.co.z > 0.02:
                d.normalize()
                v.co.x, v.co.z = ax + d.x * r, zc + d.z * r
                break
    bm.to_mesh(body.data); bm.free()
    return body


# ----------------------------------------------------------------------------- projected details
def project_poly(tr, name, outline, axis, sign, offset, mat, group, cuts=3):
    """Lay a flat 2D outline onto the surface held by BVH `tr`. axis/sign = ray direction
    ('z',-1 from above; 'x',-1 from the front; 'x',+1 from behind; 'y',-1 from the left; 'y',+1 from the right)."""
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
    miss = []
    for v in bm.verts:
        u, w = v.co.x, v.co.y
        if axis == "z": origin = Vector((u, w, 3.0 * -sign))
        elif axis == "x": origin = Vector((3.5 * -sign, u, w))
        else: origin = Vector((u, 3.0 * -sign, w))
        loc, nrm, idx, dist = tr.ray_cast(origin, d)
        if loc is None:
            miss.append(v)
            continue
        v.co = loc + nrm * offset
    if miss:
        bmesh.ops.delete(bm, geom=miss, context="VERTS")
    # Roblox only draws front faces: every decal must face back toward where the rays came from (outward)
    flip = [f for f in bm.faces if f.normal.dot(-d) < 0]
    if flip:
        bmesh.ops.reverse_faces(bm, faces=flip)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(G._mats[mat]); o["group"] = group
    return o


def project_slab(tr, name, outline, axis, sign, base, height, mat, group, step=0.015):
    """A raised piece on the surface (lamp lens, bezel, badge): the outline is resampled every `step`, projected
    onto the skin, then given a front face `height` proud of it (offset `base`) and real side walls."""
    pts = []
    n = len(outline)
    for i in range(n):
        a, b = Vector(outline[i]), Vector(outline[(i + 1) % n])
        k = max(1, int((b - a).length / step))
        pts += [tuple(a + (b - a) * (j / k)) for j in range(k)]
    d = Vector({"x": (sign, 0, 0), "y": (0, sign, 0), "z": (0, 0, sign)}[axis])

    def hit(u, w):
        if axis == "z": o = Vector((u, w, 3.0 * -sign))
        elif axis == "x": o = Vector((3.5 * -sign, u, w))
        else: o = Vector((u, 3.0 * -sign, w))
        loc, nrm, _, _ = tr.ray_cast(o, d)
        return loc, nrm
    low, high = [], []
    for (u, w) in pts:
        loc, nrm = hit(u, w)
        if loc is None:
            return None
        low.append(loc - d * 0.004 + (-d) * base)
        high.append(loc + (-d) * (base + height))
    bm = bmesh.new()
    lv = [bm.verts.new(p) for p in low]
    hv = [bm.verts.new(p) for p in high]
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((lv[i], lv[j], hv[j], hv[i]))
    sides = list(bm.faces)
    for t in tessellate_polygon([[Vector((u, w, 0)) for (u, w) in pts]]):
        try:
            bm.faces.new((hv[t[0]], hv[t[1]], hv[t[2]]))
        except ValueError:
            pass
    # open shell: orient by hand (Roblox draws front faces only): the face looks back along the ray, walls look outward
    bm.normal_update()
    centre = sum(high, Vector()) / len(high)
    for f in bm.faces:
        if f in sides:
            out = f.calc_center_median() - centre
            out -= d * out.dot(d)
            if f.normal.dot(out) < 0: f.normal_flip()
        elif f.normal.dot(-d) < 0:
            f.normal_flip()
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(G._mats[mat]); o["group"] = group
    return o


def mirror_outline(outline, side, index=1):
    """Mirror an outline across y (index = which coordinate is y) and keep its winding."""
    pts = [tuple(c * side if i == index else c for i, c in enumerate(p)) for p in outline]
    return pts if side > 0 else list(reversed(pts))


def strip(points, width):
    quads = []
    for (a, b) in zip(points, points[1:]):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        n = Vector((-d.y, d.x)) * width / 2
        quads.append([tuple(a + n), tuple(b + n), tuple(b - n), tuple(a - n)])
    return quads


def liner(ax, r, zc, y0, y1, name="liner"):
    """Open half tube inside a wheel arch (dark wheel well)."""
    bm = bmesh.new()
    segs = 24
    rows = []
    for i in range(segs + 1):
        a = math.radians(-12 + 204 * i / segs)
        rows.append((bm.verts.new((ax + math.cos(a) * r, y0, zc + math.sin(a) * r)), bm.verts.new((ax + math.cos(a) * r, y1, zc + math.sin(a) * r))))
    for i in range(segs):
        bm.faces.new((rows[i][0], rows[i + 1][0], rows[i + 1][1], rows[i][1]))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(G._mats["Under"]); o["group"] = "Under"
    m = o.modifiers.new("solid", "SOLIDIFY"); m.thickness = 0.01
    return o


# ----------------------------------------------------------------------------- shell finishing
def finish_shell(body, prefix, thickness=0.012, bevel=0.003, weighted=True):
    """Glass leaves the shell single-sided; everything else is thickened with an interior lining,
    gets a tiny edge bevel on creases and weighted normals; then the body is split by material."""
    import carlib as C
    gi = [m.name for m in body.data.materials].index(G._mats["Glass"].name)
    bm = bmesh.new(); bm.from_mesh(body.data)
    gbm = bm.copy()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == gi], context="FACES")
    bmesh.ops.delete(gbm, geom=[f for f in gbm.faces if f.material_index != gi], context="FACES")
    bm.to_mesh(body.data); bm.free()
    gme = bpy.data.meshes.new(prefix + "_GlassBody"); gbm.to_mesh(gme); gbm.free()
    for p in gme.polygons:
        p.material_index = 0; p.use_smooth = True
    gme.materials.append(G._mats["Glass"])
    gob = bpy.data.objects.new(prefix + "_GlassBody", gme); bpy.context.scene.collection.objects.link(gob); gob["group"] = "Glass"
    # the inside of the shell gets its own material so it can be decimated without touching the cabin pieces
    ic = G._mats["Interior"].node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value
    body.data.materials.append(G.mat("Lining", tuple(ic[:3]), metal=0.0, rough=0.9))
    sol = body.modifiers.new("shell", "SOLIDIFY")
    sol.thickness = thickness; sol.offset = -1; sol.material_offset = 99; sol.material_offset_rim = 99
    if bevel > 0:
        bv = body.modifiers.new("bevel", "BEVEL")
        bv.limit_method = "ANGLE"; bv.angle_limit = math.radians(30); bv.width = bevel; bv.segments = 2; bv.harden_normals = True
    if weighted:
        wn = body.modifiers.new("wn", "WEIGHTED_NORMAL"); wn.keep_sharp = True
    return C.split_by_material(body, prefix)


def smooth_pieces(skip_prefix):
    bpy.ops.object.select_all(action="DESELECT")
    any_ = False
    for o in bpy.context.scene.objects:
        if o.type == "MESH" and not o.get("cutter") and not o.name.startswith(skip_prefix):
            o.select_set(True); bpy.context.view_layer.objects.active = o; any_ = True
    if any_:
        try:
            bpy.ops.object.shade_smooth_by_angle(angle=math.radians(32), keep_sharp_edges=True)
        except Exception as ex:
            print("smooth-by-angle skipped:", ex)


# ----------------------------------------------------------------------------- studio renders
def render_studio(name, views=None, samples=None, engine=None):
    sc = bpy.context.scene
    eng = engine or os.environ.get("ENGINE", "CYCLES")
    if eng == "CYCLES":
        sc.render.engine = "CYCLES"
        sc.cycles.samples = samples or int(os.environ.get("SAMPLES", "32"))
        sc.cycles.use_denoising = True
    else:
        for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
            try:
                sc.render.engine = e; break
            except Exception:
                continue
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    try:
        sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    world = bpy.data.worlds.new("studio"); sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.03, 0.032, 0.036, 1); bg.inputs[1].default_value = 1.0
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=30)
    gm = bpy.data.meshes.new("floor"); bm.to_mesh(gm); bm.free()
    fl = bpy.data.objects.new("floor", gm); sc.collection.objects.link(fl)
    fl.data.materials.append(G.mat("Floor", (0.06, 0.06, 0.065), 0.0, 0.4))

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
    softbox("top", (0, 0, 4.2), (9, 2.2, 1), (math.pi, 0, 0), 8)
    softbox("stripL", (0, 4.5, 2.6), (10, 0.8, 1), (math.radians(115), 0, 0), 12)
    softbox("stripR", (0, -4.5, 2.6), (10, 0.8, 1), (math.radians(-115), 0, 0), 12)
    softbox("back", (-7, 0, 2.0), (0.8, 6, 1), (0, math.radians(-110), 0), 6)
    softbox("front", (7, 0, 2.0), (0.8, 6, 1), (0, math.radians(110), 0), 5)
    sun = bpy.data.lights.new("sun", "SUN"); sun.energy = 1.2
    so = bpy.data.objects.new("sun", sun); sc.collection.objects.link(so); so.rotation_euler = (math.radians(40), 0, math.radians(35))
    cd = bpy.data.cameras.new("cam"); cd.lens = 55
    cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
    only = os.environ.get("VIEWS")
    for v, (loc, tgt, lens) in views.items():
        if only and v not in only.split(","):
            continue
        cam.location = loc
        cam.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        cd.lens = lens
        sc.render.filepath = os.path.join(OUT, f"{name}_{v}.png")
        bpy.ops.render.render(write_still=True)


def mirror_wheels_for_preview(prefixes):
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH" and any(o.name.startswith(p) for p in prefixes):
            c = o.copy(); c.data = o.data.copy()
            c.data.transform(Matrix.Scale(-1, 4, (0, 1, 0)))
            c.data.flip_normals()
            bpy.context.scene.collection.objects.link(c)


# ----------------------------------------------------------------------------- export
def decimate_to(o, budget):
    t = G.tri_count([o])
    if t <= budget:
        return
    m = o.modifiers.new("dec", "DECIMATE"); m.ratio = budget / t; m.use_collapse_triangulate = True
    bake(o)
    bm = bmesh.new(); bm.from_mesh(o.data)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = not (e.is_manifold and e.calc_face_angle(0) > math.radians(38))
    bm.to_mesh(o.data); bm.free()


def split_by_x(o, cuts, prefix):
    """Split one mesh into chunks along x (keeps each Roblox MeshPart under its triangle limit)."""
    bounds = [math.inf] + sorted(cuts, reverse=True) + [-math.inf]
    parts = []
    for i in range(len(bounds) - 1):
        hi, lo = bounds[i], bounds[i + 1]
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if not (lo <= f.calc_center_median().x < hi)], context="FACES")
        me = bpy.data.meshes.new(f"{prefix}{i}"); bm.to_mesh(me); bm.free()
        me.materials.append(o.data.materials[0])
        nm = o.name if i == 0 else f"{o.name}{i + 1}"
        c = bpy.data.objects.new(nm, me); bpy.context.scene.collection.objects.link(c)
        parts.append(c)
    bpy.data.objects.remove(o)
    return parts


class Exporter:
    def __init__(self, prefix, scale):
        self.prefix, self.scale = prefix, scale
        self.stud = 0.35 / scale

    def r(self, p):
        x, y, z = p
        return [round(-y / self.stud, 4), round(z / self.stud, 4), round(-x / self.stud, 4)]

    def fbx(self, fname, objs, pivot=(0, 0, 0), pre=None):
        copies = []
        for o in objs:
            me = o.data.copy()
            M = Matrix.Translation((-pivot[0], -pivot[1], -pivot[2]))
            if pre is not None:
                M = pre @ M
            M = Matrix.Scale(1 / self.stud, 4) @ Matrix.Rotation(math.radians(90), 4, "Z") @ M
            me.transform(M)
            c = bpy.data.objects.new(o.name.replace(self.prefix + "_", ""), me)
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
        print("FBX", path, sum(G.tri_count([o]) for o in objs), "tris", [(o.name, G.tri_count([o])) for o in objs])

    def rig(self, data):
        with open(os.path.join(OUT, f"{self.prefix}Rig.json"), "w") as f:
            json.dump(data, f, indent=2)
        print("RIG written")
