import bpy
from mathutils import Vector
for f in ("GT2Body", "GT2WheelF", "GT2WheelR", "GT2CaliperF", "GT2CaliperR"):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    bpy.ops.import_scene.fbx(filepath=rf"D:\cooks\rbxfun-assets\out\{f}.fbx", axis_forward="-Z", axis_up="Y")
    pts = []
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            pts += [o.matrix_world @ v.co for v in o.data.vertices]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    c = (mn + mx) / 2
    # roblox = (q.x, q.z, -q.y)
    print("BBOX", f, round(c.x, 4), round(c.z, 4), round(-c.y, 4), "size", round(mx.x - mn.x, 4), round(mx.z - mn.z, 4), round(mx.y - mn.y, 4))
