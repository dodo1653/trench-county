# Shared helpers for building RBXfun weapons in Blender (run headless: blender --background --python <gun>.py)
# Units: metres while modelling (real-world dimensions). Axes: +X = muzzle direction, +Z = up, Y = lateral.
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out")
os.makedirs(OUT, exist_ok=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


# ---------- materials ----------
_mats = {}
def mat(name, rgb, metal=0.0, rough=0.5, alpha=1.0):
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    if alpha < 1:
        bsdf.inputs["Alpha"].default_value = alpha
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            pass
    _mats[name] = m
    return m


def _new_obj(name, mesh, material, group):
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(material)
    o["group"] = group
    return o


def _bevel(o, width, segs=2, angle=40):
    if width <= 0:
        return
    b = o.modifiers.new("bevel", "BEVEL")
    b.width = width
    b.segments = segs
    b.limit_method = "ANGLE"
    b.angle_limit = math.radians(angle)
    b.harden_normals = True


# ---------- primitives ----------
def profile(name, pts, y0, y1, material, group, bevel=0.0012, segs=2):
    """Side-view silhouette (x,z) extruded across Y from y0 to y1. Handles concave outlines."""
    cu = bpy.data.curves.new(name + "_c", "CURVE")
    cu.dimensions = "2D"
    cu.fill_mode = "BOTH"
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for i, (x, z) in enumerate(pts):
        sp.points[i].co = (x, z, 0, 1)
    sp.use_cyclic_u = True
    half = (y1 - y0) / 2
    if bevel > 0:
        # true rounded edges: curve bevel, pulled inward so the silhouette keeps its exact size
        b = min(bevel, half * 0.9)
        cu.bevel_depth = b
        cu.bevel_resolution = max(1, segs)
        cu.offset = -b
        cu.extrude = max(half - b, 0.00005)
    else:
        cu.extrude = half
    co = bpy.data.objects.new(name + "_tmp", cu)
    bpy.context.scene.collection.objects.link(co)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(co.evaluated_get(dg))
    bpy.data.objects.remove(co)
    # curve plane is XY with extrude along Z -> rotate so outline is XZ and thickness is Y
    me.transform(Matrix.Rotation(math.radians(90), 4, "X"))
    me.transform(Matrix.Translation((0, (y0 + y1) / 2, 0)))
    for f in me.polygons:
        f.use_smooth = False
    o = _new_obj(name, me, material, group)
    return o


def box(name, x0, x1, y0, y1, z0, z1, material, group, bevel=0.0008, segs=2):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=(x1 - x0, y1 - y0, z1 - z0), verts=bm.verts)
    bmesh.ops.translate(bm, vec=((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), verts=bm.verts)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    o = _new_obj(name, me, material, group)
    _bevel(o, bevel, segs)
    return o


def cyl(name, p0, p1, r0, material, group, r1=None, segs=28, bevel=0.0006):
    """Cylinder (or cone) between two points."""
    r1 = r0 if r1 is None else r1
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r0, radius2=r1, depth=d.length)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    me.transform(Matrix.Translation((p0 + p1) / 2) @ rot)
    for f in me.polygons:
        f.use_smooth = True
    o = _new_obj(name, me, material, group)
    _bevel(o, bevel, 2, 50)
    return o


def boolean_cut(target, cutters):
    for c in cutters:
        m = target.modifiers.new("cut", "BOOLEAN")
        m.operation = "DIFFERENCE"
        m.object = c
        m.solver = "EXACT"
        c.hide_render = True
        c.hide_viewport = True
        c["cutter"] = True
    # make sure bevel runs after the cuts
    bev = target.modifiers.get("bevel")
    if bev:
        target.modifiers.move(target.modifiers.find("bevel"), len(target.modifiers) - 1)


def rails(prefix, x0, x1, base_z, width, material, group, axis="top", pitch=0.0100, center=(0, 0)):
    """Picatinny rail: a base strip plus ribs. axis = top/bottom/left/right around center (y,z)."""
    cy, cz = center
    parts = []
    n = int((x1 - x0) / pitch)
    for i in range(n):
        x = x0 + i * pitch + pitch * 0.25
        if axis == "top":
            parts.append(box(f"{prefix}_rib{i}", x, x + pitch * 0.52, cy - width / 2, cy + width / 2, base_z, base_z + 0.0045, material, group, 0.0004, 1))
        elif axis == "bottom":
            parts.append(box(f"{prefix}_rib{i}", x, x + pitch * 0.52, cy - width / 2, cy + width / 2, base_z - 0.0045, base_z, material, group, 0.0004, 1))
        elif axis == "left":
            parts.append(box(f"{prefix}_rib{i}", x, x + pitch * 0.52, base_z - 0.0045, base_z, cz - width / 2, cz + width / 2, material, group, 0.0004, 1))
        elif axis == "right":
            parts.append(box(f"{prefix}_rib{i}", x, x + pitch * 0.52, base_z, base_z + 0.0045, cz - width / 2, cz + width / 2, material, group, 0.0004, 1))
    return parts


# ---------- output ----------
def merge_groups(gun):
    """Bake modifiers and merge objects into one mesh per group (= one MeshPart per material in Roblox)."""
    dg = bpy.context.evaluated_depsgraph_get()
    groups = {}
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH" or o.get("cutter"):
            continue
        groups.setdefault(o["group"], []).append(o)
    merged = []
    for g, objs in groups.items():
        bm = bmesh.new()
        material = objs[0].data.materials[0]
        for o in objs:
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
            me.transform(o.matrix_world)
            bm.from_mesh(me)
            bpy.data.meshes.remove(me)
        me = bpy.data.meshes.new(f"{gun}_{g}")
        bm.to_mesh(me); bm.free()
        mo = bpy.data.objects.new(f"{gun}_{g}", me)
        bpy.context.scene.collection.objects.link(mo)
        mo.data.materials.append(material)
        merged.append(mo)
    for o in list(bpy.context.scene.objects):
        if o not in merged and o.type == "MESH":
            bpy.data.objects.remove(o)
    return merged


def tri_count(objs):
    return sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs)


def export_fbx(gun, objs, stud=0.35):
    """Export in studs (1 stud = 0.35 m: an R6 character is 5 studs ~ 1.75 m) so real-world sizes read true in game."""
    for o in objs:
        o.data.transform(Matrix.Scale(1 / stud, 4))
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    path = os.path.join(OUT, f"{gun}.fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, mesh_smooth_type="FACE",
                             apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", axis_forward="-Z", axis_up="Y",
                             bake_space_transform=True)
    for o in objs:
        o.data.transform(Matrix.Scale(stud, 4))
    return path


def render_previews(gun, length=0.9):
    if os.environ.get("SKIP_RENDER"):
        return []
    sc = bpy.context.scene
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = eng
            break
        except Exception:
            continue
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    sc.render.film_transparent = False
    world = bpy.data.worlds.new("w"); sc.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.20, 0.21, 0.22, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.35
    try:
        sc.view_settings.view_transform = "AgX"
    except Exception:
        pass
    # key / fill / rim
    for nm, loc, energy, size in (("key", (0.3, -1.4, 1.2), 70, 1.2), ("fill", (-0.8, 1.2, 0.5), 25, 2.0), ("rim", (-1.2, 0.2, 1.4), 60, 0.8)):
        ld = bpy.data.lights.new(nm, "AREA"); ld.energy = energy; ld.size = size
        lo = bpy.data.objects.new(nm, ld); sc.collection.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = (Vector((0.2, 0, 0.03)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam_d = bpy.data.cameras.new("cam"); cam_d.lens = 70
    cam = bpy.data.objects.new("cam", cam_d); sc.collection.objects.link(cam); sc.camera = cam
    # frame every view from the real bounding box of the gun
    lo = Vector((1e9, 1e9, 1e9)); hi = Vector((-1e9, -1e9, -1e9))
    for o in sc.objects:
        if o.type == "MESH":
            for v in o.data.vertices:
                w = o.matrix_world @ v.co
                lo = Vector((min(lo.x, w.x), min(lo.y, w.y), min(lo.z, w.z)))
                hi = Vector((max(hi.x, w.x), max(hi.y, w.y), max(hi.z, w.z)))
    c = (lo + hi) / 2
    L = max(hi.x - lo.x, (hi.z - lo.z) * 1.6)
    views = {
        "side": ((c.x, -L * 2.4, c.z), (c.x, 0, c.z)),
        "right": ((c.x, L * 2.4, c.z), (c.x, 0, c.z)),
        "three_quarter": ((c.x + L * 0.85, -L * 1.30, c.z + L * 0.50), (c.x + L * 0.05, 0, c.z)),
        "detail": ((c.x - L * 0.05, -L * 0.70, c.z + L * 0.30), (c.x - L * 0.12, 0, c.z + L * 0.03)),
    }
    paths = []
    for vname, (loc, tgt) in views.items():
        cam.location = loc
        cam.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        p = os.path.join(OUT, f"{gun}_{vname}.png")
        sc.render.filepath = p
        bpy.ops.render.render(write_still=True)
        paths.append(p)
    return paths
