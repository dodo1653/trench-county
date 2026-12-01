# inspect a downloaded car: objects, materials, sizes, triangle counts, bounding box, axes
# run: CAR=source/c7_skf blender -b --factory-startup --python inspect_car.py
import bpy, os, sys
from mathutils import Vector
src = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", os.environ["CAR"], "scene.gltf")
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
mats, total = {}, 0
lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
for o in objs:
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    total += n
    for c in o.bound_box:
        w = o.matrix_world @ Vector(c)
        lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    for m in o.data.materials:
        if m:
            mats.setdefault(m.name, [0, 0]); mats[m.name][0] += n; mats[m.name][1] += 1
print("OBJECTS", len(objs), "TRIS", total)
print("BBOX", tuple(round(v, 3) for v in lo), tuple(round(v, 3) for v in hi), "size", tuple(round(v, 3) for v in hi - lo))
for k, v in sorted(mats.items(), key=lambda kv: -kv[1][0]):
    print("MAT", k, v[0], "tris in", v[1], "objs")
names = sorted(set(o.name.rsplit(".", 1)[0] for o in objs))
print("NAMES", len(names), names[:200])
