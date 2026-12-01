# RBXfun game icon (square): the Strada GT low and close at golden hour, a neon "number go up" arrow rising
# behind it, gold coins in the air. Builds the real car from blender/gt.py, then stages and renders 1024x1024.
# run: blender --background --factory-startup --python icon.py      (post: python icon_post.py)
import os, sys, math, random
HERE = os.path.dirname(os.path.abspath(__file__))
BL = os.path.join(HERE, "..", "blender")
os.environ["SKIP_RENDER"] = "1"
os.environ.setdefault("REUSE_BAKE", "1")
sys.path.insert(0, BL)
gt_path = os.path.join(BL, "gt.py")
exec(compile(open(gt_path, encoding="utf-8").read(), gt_path, "exec"), {"__file__": gt_path, "__name__": "__main__"})

import bpy, bmesh
from mathutils import Vector, Matrix
import gunlib as G
import carkit as K

K.mirror_wheels_for_preview(("GT_WheelF", "GT_WheelR", "GT_Caliper"))
sc = bpy.context.scene
random.seed(7)


def emission_mat(name, rgb, strength):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    em = nt.nodes.new("ShaderNodeEmission"); em.inputs[0].default_value = (*rgb, 1); em.inputs[1].default_value = strength
    out = nt.nodes.new("ShaderNodeOutputMaterial"); nt.links.new(em.outputs[0], out.inputs[0])
    return m


def principled(name, rgb, metal, rough):
    m = bpy.data.materials.new(name); m.use_nodes = True
    p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = (*rgb, 1)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    return m


# ---- camera: low, close front three-quarter, slightly wide for drama
cam_d = bpy.data.cameras.new("iconcam"); cam_d.lens = 30
cam = bpy.data.objects.new("iconcam", cam_d); sc.collection.objects.link(cam); sc.camera = cam
cam_loc = Vector((4.15, -3.55, 0.55))
target = Vector((0.15, 0.1, 0.62))
cam.location = cam_loc
cam.rotation_euler = (target - cam_loc).to_track_quat("-Z", "Y").to_euler()
cam_d.dof.use_dof = True
cam_d.dof.focus_distance = (target - cam_loc).length - 0.9
cam_d.dof.aperture_fstop = 3.2
fwd = (target - cam_loc).normalized()
right = fwd.cross(Vector((0, 0, 1))).normalized()
up = right.cross(fwd).normalized()

# ---- world: deep teal-navy dusk
world = bpy.data.worlds.new("icon"); sc.world = world; world.use_nodes = True
bg = world.node_tree.nodes["Background"]
bg.inputs[0].default_value = (0.012, 0.03, 0.045, 1); bg.inputs[1].default_value = 1.0

# ---- wet dark floor (reflections sell it)
bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=40)
fm = bpy.data.meshes.new("floor"); bm.to_mesh(fm); bm.free()
floor = bpy.data.objects.new("floor", fm); sc.collection.objects.link(floor)
floor.data.materials.append(principled("WetFloor", (0.018, 0.02, 0.026), 0.0, 0.16))

# ---- backdrop: big soft gradient card far behind (teal glow behind the car)
bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=1)
bd = bpy.data.meshes.new("backdrop"); bm.to_mesh(bd); bm.free()
back = bpy.data.objects.new("backdrop", bd); sc.collection.objects.link(back)
bpos = target + fwd * 11 + up * 2.2
back.matrix_world = Matrix.LocRotScale(bpos, (fwd).to_track_quat("Z", "Y"), Vector((26, 16, 1)))
bmat = bpy.data.materials.new("BackGlow"); bmat.use_nodes = True
nt = bmat.node_tree; nt.nodes.clear()
tc = nt.nodes.new("ShaderNodeTexCoord"); grad = nt.nodes.new("ShaderNodeTexGradient"); grad.gradient_type = "SPHERICAL"
mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Location"].default_value = (0.5, 0.35, 0); mp.inputs["Scale"].default_value = (1.4, 1.9, 1)
ramp = nt.nodes.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1); ramp.color_ramp.elements[1].color = (0.05, 0.38, 0.26, 1)
ramp.color_ramp.elements[1].position = 0.85
em = nt.nodes.new("ShaderNodeEmission"); em.inputs[1].default_value = 1.6
out = nt.nodes.new("ShaderNodeOutputMaterial")
nt.links.new(tc.outputs["UV"], mp.inputs["Vector"]); nt.links.new(mp.outputs[0], grad.inputs[0])
nt.links.new(grad.outputs["Fac"], ramp.inputs[0]); nt.links.new(ramp.outputs[0], em.inputs[0]); nt.links.new(em.outputs[0], out.inputs[0])
back.data.materials.append(bmat)

# ---- lights: warm golden-hour key from the front-left, green rim from behind, soft top
def area(name, loc, aim, energy, size, rgb):
    ld = bpy.data.lights.new(name, "AREA"); ld.energy = energy; ld.size = size; ld.color = rgb
    lo = bpy.data.objects.new(name, ld); sc.collection.objects.link(lo)
    lo.location = loc; lo.rotation_euler = (Vector(aim) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
area("key", (5.5, 2.8, 3.2), (0.5, 0, 0.6), 2600, 3.5, (1.0, 0.66, 0.36))
area("fill", (3.0, -6.0, 1.6), (0.5, 0, 0.6), 500, 4.0, (0.55, 0.7, 1.0))
area("rimG", (-4.5, 1.5, 2.2), (0.3, 0, 0.8), 2200, 3.0, (0.25, 1.0, 0.55))
area("top", (0.3, 0.0, 5.0), (0.3, 0, 0.6), 900, 6.0, (1.0, 0.95, 0.9))

# ---- neon chart arrow behind the car, rising left to right in frame
NEON = emission_mat("Neon", (0.18, 1.0, 0.45), 22.0)
plane_c = target + fwd * 5.0 + up * 0.6
pts_uv = [(-3.6, -0.3), (-2.4, 0.5), (-1.5, 0.05), (-0.4, 1.2), (0.5, 0.75), (1.7, 2.3), (2.7, 3.3)]
pts = [plane_c + right * u + up * v for u, v in pts_uv]
cu = bpy.data.curves.new("chart", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = 0.075; cu.bevel_resolution = 6
sp = cu.splines.new("POLY"); sp.points.add(len(pts) - 1)
for i, p in enumerate(pts):
    sp.points[i].co = (p.x, p.y, p.z, 1)
co = bpy.data.objects.new("chart", cu); sc.collection.objects.link(co); co.data.materials.append(NEON)
# arrow head: a flat triangle along the last segment, facing the camera
d = (pts[-1] - pts[-2]).normalized(); n = d.cross(-fwd).normalized()
tip = pts[-1] + d * 0.62
a1 = pts[-1] - d * 0.05 + n * 0.42; a2 = pts[-1] - d * 0.05 - n * 0.42
bm = bmesh.new()
v = [bm.verts.new(x) for x in (tip, a1, a2)]
bm.faces.new(v)
bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.06)
am = bpy.data.meshes.new("arrow"); bm.to_mesh(am); bm.free()
ao = bpy.data.objects.new("arrow", am); sc.collection.objects.link(ao); ao.data.materials.append(NEON)
# node dots at the chart corners
for p in pts[1:-1]:
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.13, location=p, segments=24, ring_count=12)
    bpy.context.active_object.data.materials.append(NEON)

# ---- gold coins in the air (a few close to the lens go soft with depth of field)
GOLD = principled("Gold", (1.0, 0.70, 0.22), 1.0, 0.18)
GOLD_DK = principled("GoldDark", (0.85, 0.52, 0.10), 1.0, 0.3)


def coin(loc, r, rot):
    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=r, depth=r * 0.16, location=loc, rotation=rot)
    c = bpy.context.active_object; c.data.materials.append(GOLD)
    bev = c.modifiers.new("b", "BEVEL"); bev.width = r * 0.05; bev.segments = 3
    # raised inner ring + face
    bpy.ops.mesh.primitive_torus_add(major_radius=r * 0.78, minor_radius=r * 0.045, location=loc, rotation=rot)
    t = bpy.context.active_object; t.data.materials.append(GOLD_DK)
    for side in (1, -1):
        off = Matrix.Rotation(rot[0], 4, "X") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[2], 4, "Z")
        t2 = t.copy(); t2.data = t.data.copy(); sc.collection.objects.link(t2)
        t2.location = Vector(loc) + (off.to_3x3() @ Vector((0, 0, side * r * 0.08)))
    return c


coins = [
    (target + right * -2.1 + up * 2.3 + fwd * 1.8, 0.42),
    (target + right * 0.6 + up * 2.6 + fwd * 3.2, 0.36),
    (target + right * 2.7 + up * 1.35 + fwd * 2.4, 0.40),
    (target + right * -3.0 + up * 0.9 + fwd * 3.8, 0.34),
    (target + right * 1.75 + up * 3.15 + fwd * 1.0, 0.30),
    (cam_loc + fwd * 1.6 + right * -0.95 + up * 0.75, 0.24),   # near the lens, soft
    (cam_loc + fwd * 2.0 + right * 1.05 + up * 0.95, 0.20),
]
for loc, r in coins:
    coin(loc, r, (random.uniform(0.6, 1.3), random.uniform(-0.6, 0.6), random.uniform(0, 3.1)))

# ---- render
sc.render.engine = "CYCLES"
sc.cycles.samples = int(os.environ.get("SAMPLES", "160"))
sc.cycles.use_denoising = True
try:
    sc.cycles.device = "GPU"
except Exception:
    pass
sc.render.resolution_x = sc.render.resolution_y = 1024
try:
    sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Medium High Contrast"
except Exception:
    pass
sc.render.filepath = os.path.join(HERE, "icon_raw.png")
bpy.ops.render.render(write_still=True)
print("ICON", sc.render.filepath)
