# Building kit for Trench County structures (run inside Blender). Units are STUDS (1 Blender unit = 1 stud).
# Axes while modelling: X = across the lot (left/right as seen from the street), Y = depth into the lot (street at y < 0),
# Z = up. Every piece belongs to a material group; export() merges each group into one mesh (= one MeshPart),
# box-projects world-space UVs at that material's tile size so the tiling PBR sets (rbxfun-assets/textures) line up,
# and writes FBX + a JSON of markers (spawns, stations, lights, colliders) for the Roblox build script.
import bpy, bmesh, math, os, json
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HERE, "..", "textures", "out")
OUT = os.path.join(HERE, "..", "out")
os.makedirs(OUT, exist_ok=True)

# material groups: texture set + tile size (studs) + preview tint (linear rgb) + roughness/metal hints
GROUPS = {}
MARKERS = {"colliders": [], "points": {}, "lists": {}}


def group(name, tex=None, tile=4.0, tint=(1, 1, 1), metal=0.0, rough=None, alpha=1.0, emit=None):
    GROUPS[name] = dict(tex=tex, tile=tile, tint=tint, metal=metal, rough=rough, alpha=alpha, emit=emit, objs=[])


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    GROUPS.clear()
    MARKERS["colliders"].clear(); MARKERS["points"].clear(); MARKERS["lists"].clear()


def _link(name, bm, grp):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob["group"] = grp
    GROUPS[grp]["objs"].append(ob)
    return ob


def box(grp, x0, x1, y0, y1, z0, z1, name="box", bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector(((x0 + x1) / 2 + v.co.x * abs(x1 - x0), (y0 + y1) / 2 + v.co.y * abs(y1 - y0), (z0 + z1) / 2 + v.co.z * abs(z1 - z0)))
    ob = _link(name, bm, grp)
    if bevel > 0:
        m = ob.modifiers.new("bev", "BEVEL"); m.width = bevel; m.segments = 2; m.limit_method = "ANGLE"
    return ob


def cutter(x0, x1, y0, y1, z0, z1):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector(((x0 + x1) / 2 + v.co.x * abs(x1 - x0), (y0 + y1) / 2 + v.co.y * abs(y1 - y0), (z0 + z1) / 2 + v.co.z * abs(z1 - z0)))
    me = bpy.data.meshes.new("cut"); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new("cut", me)
    bpy.context.scene.collection.objects.link(ob)
    ob["cutter"] = True
    ob.display_type = "WIRE"; ob.hide_render = True
    return ob


def cut(target, cutters):
    for c in cutters:
        m = target.modifiers.new("cut", "BOOLEAN"); m.object = c; m.operation = "DIFFERENCE"; m.solver = "EXACT"
    return target


def prism_xz(grp, pts, y0, y1, name="prism", bevel=0.0):
    """Polygon in the X-Z plane (side profile), extruded along Y from y0 to y1."""
    bm = bmesh.new()
    vs0 = [bm.verts.new((x, y0, z)) for x, z in pts]
    vs1 = [bm.verts.new((x, y1, z)) for x, z in pts]
    bm.faces.new(vs0[::-1]); bm.faces.new(vs1)
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((vs0[i], vs0[j], vs1[j], vs1[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = _link(name, bm, grp)
    if bevel > 0:
        m = ob.modifiers.new("bev", "BEVEL"); m.width = bevel; m.segments = 2; m.limit_method = "ANGLE"
    return ob


def prism_yz(grp, pts, x0, x1, name="prism", bevel=0.0):
    """Polygon in the Y-Z plane, extruded along X."""
    bm = bmesh.new()
    vs0 = [bm.verts.new((x0, y, z)) for y, z in pts]
    vs1 = [bm.verts.new((x1, y, z)) for y, z in pts]
    bm.faces.new(vs0[::-1]); bm.faces.new(vs1)
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((vs0[i], vs0[j], vs1[j], vs1[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = _link(name, bm, grp)
    if bevel > 0:
        m = ob.modifiers.new("bev", "BEVEL"); m.width = bevel; m.segments = 2; m.limit_method = "ANGLE"
    return ob


def prism_xy(grp, pts, z0, z1, name="prism", bevel=0.0):
    """Polygon in plan (X-Y), extruded up from z0 to z1."""
    bm = bmesh.new()
    vs0 = [bm.verts.new((x, y, z0)) for x, y in pts]
    vs1 = [bm.verts.new((x, y, z1)) for x, y in pts]
    bm.faces.new(vs0[::-1]); bm.faces.new(vs1)
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((vs0[i], vs0[j], vs1[j], vs1[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = _link(name, bm, grp)
    if bevel > 0:
        m = ob.modifiers.new("bev", "BEVEL"); m.width = bevel; m.segments = 2; m.limit_method = "ANGLE"
    return ob


def cyl(grp, p0, p1, r, segs=20, name="cyl", r1=None, cap=True):
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    L = d.length
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=segs, radius1=r, radius2=r if r1 is None else r1, depth=L)
    rot = d.normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation((p0 + p1) / 2) @ rot, verts=bm.verts)
    return _link(name, bm, grp)


def sphere(grp, c, r, segs=16, name="sph"):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=max(6, segs // 2), radius=r)
    bmesh.ops.translate(bm, vec=Vector(c), verts=bm.verts)
    return _link(name, bm, grp)


def lathe(grp, prof, c, segs=24, name="lathe", caps=True, flip=False):
    """Surface of revolution about a vertical axis through c; prof = [(radius, z), ...] bottom to top."""
    bm = bmesh.new()
    rings = []
    for (r, z) in prof:
        ring = []
        for k in range(segs):
            a = 2 * math.pi * k / segs
            ring.append(bm.verts.new((c[0] + r * math.cos(a), c[1] + r * math.sin(a), c[2] + z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
    if caps and prof[0][0] > 1e-4:
        bm.faces.new(rings[0][::-1])
    if caps and prof[-1][0] > 1e-4:
        bm.faces.new(rings[-1])
    if caps:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)      # closed solid: let Blender orient it
    elif flip:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)            # open shell seen from inside (e.g. a lamp shade lining)
    # open shells otherwise keep the winding above: faces point away from the axis
    return _link(name, bm, grp)


def collider(x0, x1, y0, y1, z0, z1, name="wall"):
    MARKERS["colliders"].append({"name": name, "min": [x0, y0, z0], "max": [x1, y1, z1]})


def point(key, x, y, z, **extra):
    MARKERS["points"][key] = dict(pos=[x, y, z], **extra)


def add_to(listname, x, y, z, **extra):
    MARKERS["lists"].setdefault(listname, []).append(dict(pos=[x, y, z], **extra))


# ---------------------------------------------------------------- finishing
def _bake_modifiers(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    me.transform(ob.matrix_world)
    return me


def merge(prefix):
    merged = []
    for g, info in GROUPS.items():
        objs = [o for o in info["objs"] if o.name in bpy.context.scene.objects]
        if not objs:
            continue
        bm = bmesh.new()
        for o in objs:
            me = _bake_modifiers(o)
            bm.from_mesh(me)
            bpy.data.meshes.remove(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        me = bpy.data.meshes.new(f"{prefix}_{g}")
        bm.to_mesh(me); bm.free()
        mo = bpy.data.objects.new(f"{prefix}_{g}", me)
        bpy.context.scene.collection.objects.link(mo)
        mo["group"] = g
        uv_box(mo, info["tile"])
        mo.data.materials.append(_material(g, info))
        for poly in mo.data.polygons:
            poly.use_smooth = False
        merged.append(mo)
    for info in GROUPS.values():
        for o in info["objs"]:
            if o.name in bpy.context.scene.objects:
                bpy.data.objects.remove(o)
        info["objs"] = []
    for o in list(bpy.context.scene.objects):
        if o.get("cutter"):
            bpy.data.objects.remove(o)
    return merged


def uv_box(ob, tile):
    """World-space box projection: each face takes the plane of its dominant normal axis, scaled by the tile size."""
    me = ob.data
    tu, tv = (tile, tile) if not isinstance(tile, (tuple, list)) else tile   # per-axis tiles (e.g. one banknote per bundle top)
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv = me.uv_layers.active.data
    for poly in me.polygons:
        n = poly.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if ax == 0:
                u, v = co.y * (1 if n.x > 0 else -1), co.z
            elif ax == 1:
                u, v = co.x * (-1 if n.y > 0 else 1), co.z
            else:
                u, v = co.x, co.y * (1 if n.z > 0 else -1)
            uv[li].uv = (u / tu, v / tv)


def _material(g, info):
    m = bpy.data.materials.new(g)
    m.use_nodes = True
    nt = m.node_tree
    p = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Metallic"].default_value = info["metal"]
    if info["rough"] is not None:
        p.inputs["Roughness"].default_value = info["rough"]
    tint = (*info["tint"], 1)
    if info["tex"]:
        def img(kind, noncolor):
            path = os.path.join(TEX, f"{info['tex']}_{kind}.png")
            if not os.path.exists(path):
                return None
            n = nt.nodes.new("ShaderNodeTexImage")
            n.image = bpy.data.images.load(path, check_existing=True)
            if noncolor:
                n.image.colorspace_settings.name = "Non-Color"
            return n
        col = img("color", False)
        if col:
            mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            nt.links.new(col.outputs["Color"], mix.inputs["A"])
            mix.inputs["B"].default_value = tint
            nt.links.new(mix.outputs["Result"], p.inputs["Base Color"])
        nrm = img("normal", True)
        if nrm:
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(nrm.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], p.inputs["Normal"])
        rgh = img("rough", True)
        if rgh and info["rough"] is None:
            nt.links.new(rgh.outputs["Color"], p.inputs["Roughness"])
    else:
        p.inputs["Base Color"].default_value = tint
    if info["alpha"] < 1:
        p.inputs["Alpha"].default_value = info["alpha"]
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            pass
    if info["emit"]:
        p.inputs["Emission Color"].default_value = (*info["emit"], 1)
        p.inputs["Emission Strength"].default_value = 3.0
    return m


def tri_count(objs):
    return {o.name: len(o.data.polygons) for o in objs}


def export(prefix, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    path = os.path.join(OUT, f"{prefix}.fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, mesh_smooth_type="FACE",
                             apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y",
                             bake_space_transform=True)
    groups = {g: dict(tex=i["tex"], tile=i["tile"], tint=list(i["tint"]), metal=i["metal"], alpha=i["alpha"], emit=i["emit"]) for g, i in GROUPS.items()}
    with open(os.path.join(OUT, f"{prefix}.json"), "w") as f:
        json.dump(dict(groups=groups, markers=MARKERS), f, indent=1)
    return path


def render(prefix, views, size=(1600, 900), samples=48, world_strength=0.6, sun=1.6):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = samples; sc.cycles.use_denoising = True
    try:
        cp = bpy.context.preferences.addons["cycles"].preferences
        for kind in ("OPTIX", "CUDA", "HIP", "ONEAPI", "METAL"):
            try:
                cp.compute_device_type = kind
                cp.get_devices()
                if any(d.type == kind for d in cp.devices):
                    for d in cp.devices:
                        d.use = d.type == kind
                    print("GPU", kind)
                    break
            except Exception:
                continue
        sc.cycles.device = "GPU"
    except Exception:
        pass
    sc.render.resolution_x, sc.render.resolution_y = size
    try:
        sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    bg = w.node_tree.nodes["Background"]; bg.inputs[0].default_value = (0.42, 0.46, 0.52, 1); bg.inputs[1].default_value = world_strength
    ld = bpy.data.lights.new("sun", "SUN"); ld.energy = sun; ld.angle = math.radians(8)
    lo = bpy.data.objects.new("sun", ld); sc.collection.objects.link(lo); lo.rotation_euler = (math.radians(52), math.radians(8), math.radians(-35))
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=200)
    gm = bpy.data.meshes.new("ground"); bm.to_mesh(gm); bm.free()
    gro = bpy.data.objects.new("ground", gm); sc.collection.objects.link(gro); gro.location.z = -0.02
    gmat = bpy.data.materials.new("ground"); gmat.use_nodes = True
    next(n for n in gmat.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.08, 0.08, 0.085, 1)
    gro.data.materials.append(gmat)
    cd = bpy.data.cameras.new("cam")
    cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
    paths = []
    for v, (loc, tgt, lens) in views.items():
        cam.location = loc
        cam.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        cd.lens = lens
        p = os.path.join(OUT, f"{prefix}_{v}.png")
        sc.render.filepath = p
        bpy.ops.render.render(write_still=True)
        paths.append(p)
    return paths
