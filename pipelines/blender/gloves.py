# Driving gloves gripping a steering-wheel rim, for the first-person view (organic metaball sculpt -> mesh).
# Local frame (studs): X = along the rim (tangent), Y = radially outward from the wheel centre, Z = toward the driver.
# The rim tube's centre line runs along X through the origin; RT = its radius.
# EXPORT=1 writes out/GloveL.fbx and out/GloveR.fbx (mirror), origin on the rim centre line.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix
import gunlib as G
import carkit as K

G.reset(); G._mats.clear()
G.mat("Glove", (0.022, 0.021, 0.021), metal=0.0, rough=0.55)
G.mat("Stitch", (0.20, 0.20, 0.21), metal=0.0, rough=0.6)
G.mat("RimPreview", (0.05, 0.045, 0.04), metal=0.0, rough=0.5)

RT = 0.10                     # rim tube radius the hand wraps
mb = bpy.data.metaballs.new("glove")
mb.resolution = 0.010; mb.render_resolution = 0.010; mb.threshold = 0.5
ob = bpy.data.objects.new("glove", mb); bpy.context.scene.collection.objects.link(ob)


def ball(p, r, stiff=2.0):
    e = mb.elements.new(); e.type = "BALL"; e.co = Vector(p); e.radius = r; e.stiffness = stiff
    return e


def ellip(p, size, stiff=2.0, rot=None):
    e = mb.elements.new(); e.type = "ELLIPSOID"; e.co = Vector(p); e.radius = 1.0; e.stiffness = stiff
    e.size_x, e.size_y, e.size_z = size
    if rot is not None:
        e.rotation = rot
    return e


def ring_point(x, ang, rad):
    """Point on a circle around the rim (X axis) at angle ang: 0 = driver side (+Z), 90 = outer (+Y)."""
    a = math.radians(ang)
    return (x, math.sin(a) * rad, math.cos(a) * rad)


# palm / back of the hand: a dense sheet of overlapping balls from the finger roots down to the wrist,
# so the metaball field merges into one solid hand (separate ellipsoids floated apart)
root_ang, root_rad = 22, RT + 0.07
wrist = Vector((0.015, -0.10, 0.42))
for xi in range(7):
    x = -0.11 + xi * 0.04
    base = Vector(ring_point(x, root_ang, root_rad))
    for k in range(7):
        t = k / 6
        p = base.lerp(Vector((x * (1 - 0.45 * t) + wrist.x * 0.45 * t, wrist.y, wrist.z)), t)
        ball(p, 0.066 - 0.012 * t)
# wrist and cuff
for k in range(6):
    t = k / 5
    ball(wrist.lerp(Vector((0.03, -0.17, 0.66)), t), 0.075 + 0.01 * t)
# four fingers curling over the top and round the front of the rim (index longest, little finger shortest)
for x, reach, thick in ((0.115, 250, 0.043), (0.04, 262, 0.046), (-0.035, 255, 0.045), (-0.105, 228, 0.038)):
    rad = RT + thick * 0.92
    a = 18
    while a <= reach:
        knuckle = 1.12 if abs(a - 70) < 8 or abs(a - 160) < 8 else 1.0      # knuckle bumps
        ball(ring_point(x, a, rad), thick * knuckle)
        a += 9
# thumb: from the palm's top edge, lying along the rim on the driver side
for k in range(8):
    t = k / 7
    p = Vector(ring_point(0.17 + 0.13 * t, 35 - 10 * t, RT + 0.05))
    ball(p, 0.047 - 0.008 * t)

# metaball -> mesh
bpy.context.view_layer.objects.active = ob; ob.select_set(True)
bpy.ops.object.convert(target="MESH")
gl = bpy.context.view_layer.objects.active
gl.name = "GloveL"
gl.data.materials.clear(); gl.data.materials.append(G._mats["Glove"])
for p in gl.data.polygons:
    p.use_smooth = True
gl["group"] = "Glove"
K.decimate_to(gl, 3000)
dg = bpy.context.evaluated_depsgraph_get()
me = bpy.data.meshes.new_from_object(gl.evaluated_get(dg))
gl.modifiers.clear(); old = gl.data; gl.data = me; bpy.data.meshes.remove(old)
for p in gl.data.polygons:
    p.use_smooth = True
print("GLOVE TRIS", sum(len(p.vertices) - 2 for p in gl.data.polygons))

# preview rim segment (not exported)
G.cyl("rim", (-0.5, 0, 0), (0.5, 0, 0), RT, G._mats["RimPreview"], "Preview", segs=40, bevel=0)

if os.environ.get("EXPORT"):
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out")
    # Roblox axes: our X/Y/Z are already the glove's own frame; export as-is (studs = units)
    for side, mirror in (("L", 1), ("R", -1)):
        c = gl.copy(); c.data = gl.data.copy(); bpy.context.scene.collection.objects.link(c)
        if mirror < 0:
            c.data.transform(Matrix.Scale(-1, 4, (1, 0, 0))); c.data.flip_normals()
        c.name = f"Glove{side}"
        bpy.ops.object.select_all(action="DESELECT"); c.select_set(True); bpy.context.view_layer.objects.active = c
        bpy.ops.export_scene.fbx(filepath=os.path.join(out, f"Glove{side}.fbx"), use_selection=True, apply_unit_scale=True,
                                 axis_forward="-Z", axis_up="Y", bake_space_transform=True, mesh_smooth_type="FACE")
        print("EXPORTED", c.name)
        bpy.data.objects.remove(c)

if not os.environ.get("SKIP_RENDER"):
    for o in bpy.context.scene.objects:
        o.location.z += 1.2            # lift clear of the studio floor
    K.render_studio("Glove", {"front": ((1.4, -0.6, 1.4), (0, 0.0, 1.35), 50), "driver": ((0.3, 0.5, 2.3), (0, 0.0, 1.35), 50)}, engine="EEVEE")
