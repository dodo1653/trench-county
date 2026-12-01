# Goteborg 240 GL / Turbo (2026-10-21): converts the CC-BY Volvo 240-style sedan ("Volvo 240 styled sedan car downloadable"
# by Libau Media / robinmikart, see rbxfun-assets/CREDITS.md) into our car frame: x forward, +y left, ground z = 0, origin
# mid-length. The source holds two cars side by side (GL with plastic wheel covers at x 0, Turbo with five-spoke wheels at
# x 319.5, in cm) and has no cabin, so the 80s cabin of our old Strada S (trim.py dash, door cards, seats, roof, fittings,
# out/StradaBody.fbx) is fitted inside. Flat looks only (CarLooksV240).
# Run: VARIANT=GL|TURBO blender -b --factory-startup --python v240_conv.py   (env: VIEWS, SAMPLES, EXPORT, SKIP_RENDER)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
import surfkit as S

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "source", "v240_skf", "scene.gltf")
EXPORTING = bool(os.environ.get("EXPORT"))
VARIANT = os.environ.get("VARIANT", "GL").upper()
PREFIX = "V240" if VARIANT == "GL" else "V240T"
REAL_LENGTH = 4.79              # 240 saloon length (m)
SRC_X = 0.0 if VARIANT == "GL" else 319.5

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bpy.ops.import_scene.gltf(filepath=SRC)


def wbounds(o):
    P = [o.matrix_world @ Vector(c) for c in o.bound_box]
    return Vector([min(p[i] for p in P) for i in range(3)]), Vector([max(p[i] for p in P) for i in range(3)])


# ----------------------------------------------------------------------------- one car of the pair, flattened
DROP_NAMES = ("Cube.018", "Cube.039",       # grille badge + the diagonal bar across the grille (maker's trade dress)
              "Cube.022", "Cube.042",       # boot-lid badge
              "Cube.019", "Cube.045")       # a black box filling the glasshouse (stood in for a cabin)
for o in list(bpy.context.scene.objects):
    if o.type != "MESH":
        continue
    a, b = wbounds(o)
    cx = (a.x + b.x) / 2
    mats = [m.name for m in o.data.materials if m]
    if abs(cx - SRC_X) > 160 or o.name.startswith(DROP_NAMES) or "plate_letters" in mats:
        bpy.data.objects.remove(o)
for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    mw = o.matrix_world.copy()
    o.parent = None
    o.data = o.data.copy()
    o.data.transform(mw)
    if mw.determinant() < 0:
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); bm.to_mesh(o.data); bm.free()
    o.matrix_world = Matrix.Identity(4)
for o in list(bpy.context.scene.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o)


def bounds(objs=None):
    objs = objs or [o for o in bpy.context.scene.objects if o.type == "MESH"]
    mn = Vector((1e9, 1e9, 1e9)); mx = -mn
    for o in objs:
        for v in o.data.vertices:
            mn = Vector(map(min, mn, v.co)); mx = Vector(map(max, mx, v.co))
    return mn, mx


# ----------------------------------------------------------------------------- our frame (source: length along y, front at -y)
mn, mx = bounds()
k = REAL_LENGTH / (mx.y - mn.y)
M = Matrix.Scale(k, 4) @ Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Translation((-(mn.x + mx.x) / 2, -(mn.y + mx.y) / 2, -mn.z))
for o in bpy.context.scene.objects:
    o.data.transform(M)
mn, mx = bounds()
LENGTH = mx.x - mn.x
print("SCALE", round(k, 5), "LENGTH", round(LENGTH, 3), "WIDTH", round(mx.y - mn.y, 3), "HEIGHT", round(mx.z - mn.z, 3))


def select_only(objs, active=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or (objs[0] if objs else None)


def mat_of(o):
    return o.data.materials[0].name if o.data.materials else ""


def delete_faces(o, idx):
    bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in idx], context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(o.data); bm.free()


def take_faces(o, idx, name):
    dup = o.copy(); dup.data = o.data.copy(); bpy.context.scene.collection.objects.link(dup); dup.name = name
    keep = set(idx)
    delete_faces(dup, [i for i in range(len(dup.data.polygons)) if i not in keep])
    delete_faces(o, list(keep))
    return dup


# ----------------------------------------------------------------------------- looks
LOOKS = {"main_body": "Paint", "body2": "Paint", "black": "Black", "glass": "Glass", "metal": "Chrome", "gray": "Cover",
         "unpolished_metal": "Rim", "headlights_texture": "Lens", "tail_lights": "Tail", "number_plate": "PlateF", "yellow": "Plate"}
for o in bpy.context.scene.objects:
    o["look"] = LOOKS.get(mat_of(o), "Black")
    if o.name.startswith("Cylinder"):
        o["look"] = "Tire"
print("UNMAPPED", sorted({mat_of(o) for o in bpy.context.scene.objects if mat_of(o) not in LOOKS}))

# one headlamp of each pair is modelled inside out (Roblox culls back faces): the lenses ship two-sided
for o in [o for o in bpy.context.scene.objects if o["look"] in ("Lens", "Tail")]:
    bm = bmesh.new(); bm.from_mesh(o.data)
    dup = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])
    bmesh.ops.reverse_faces(bm, faces=[g for g in dup["geom"] if isinstance(g, bmesh.types.BMFace)])
    bm.to_mesh(o.data); bm.free()

# a hanger strut under the floor reached the ground
for o in [o for o in bpy.context.scene.objects if o["look"] == "Black"]:
    low = [p.index for p in o.data.polygons if p.center.z < 0.12]
    if low:
        delete_faces(o, low)

# ----------------------------------------------------------------------------- wheel corners (tyres = Cylinder*, wheel covers / rims = Circle*)
tyres = [o for o in bpy.context.scene.objects if o["look"] == "Tire"]
tmn, tmx = bounds(tyres)
TYRE_R = (tmx.z - tmn.z) / 2
fronts = [o for o in tyres if sum(v.co.x for v in o.data.vertices) > 0]
rears = [o for o in tyres if o not in fronts]
cx = lambda objs: float(np.mean([v.co.x for o in objs for v in o.data.vertices]))
ty = lambda objs: float(np.mean([abs(v.co.y) for o in objs for v in o.data.vertices]))
HUB_F = Vector((cx(fronts), ty(fronts), TYRE_R))
HUB_R = Vector((cx(rears), ty(rears), TYRE_R))
print("HUBS", np.round(HUB_F, 3), np.round(HUB_R, 3), "TYRE_R", round(TYRE_R, 3))
for o in list(bpy.context.scene.objects):
    if not o.name.startswith(("Cylinder", "Circle")):
        continue
    a, b = bounds([o]); c = (a + b) / 2
    tag = ("F" if c.x > 0 else "R") + ("L" if c.y > 0 else "R")
    if tag[1] == "R":
        bpy.data.objects.remove(o); continue
    o.name = f"W{tag}_{o['look']}"


# brake disc + caliper behind the wheel (the source has none; they show through the Turbo's spokes)
def disc_and_caliper(tag, hub):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=40, radius1=0.125, radius2=0.125, depth=0.022)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "X"))
    bmesh.ops.translate(bm, verts=bm.verts, vec=(hub.x, hub.y - 0.075, hub.z))
    me = bpy.data.meshes.new("disc"); bm.to_mesh(me); bm.free()
    d = bpy.data.objects.new(f"W{tag}_Disc", me); bpy.context.scene.collection.objects.link(d); d["look"] = "Disc"
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(0.07, 0.05, 0.11), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(hub.x - 0.10, hub.y - 0.06, hub.z + 0.03), verts=bm.verts)
    me = bpy.data.meshes.new("cal"); bm.to_mesh(me); bm.free()
    c = bpy.data.objects.new(f"C{tag}_Caliper", me); bpy.context.scene.collection.objects.link(c); c["look"] = "Caliper"


disc_and_caliper("FL", HUB_F)
disc_and_caliper("RL", HUB_R)

# ----------------------------------------------------------------------------- probes for the cabin fit
dg = bpy.context.evaluated_depsgraph_get()


def ray(o, d):
    ok, loc, n, idx, ob, _ = bpy.context.scene.ray_cast(dg, Vector(o), Vector(d))
    return (loc, ob.name) if ok else (None, None)


CAB_C = Vector((-0.30, 0.0, 0.85))
win_base, _ = ray((0.0, 0.36, 0.92), (1, 0, 0))
door_in, dn = ray((0.0, 0.0, 0.70), (0, 1, 0))
roof_in, rn = ray((-0.30, 0.36, 0.90), (0, 0, 1))
floor_in, fn = ray((-0.30, 0.36, 0.60), (0, 0, -1))
for xx in np.arange(1.4, -1.8, -0.2):
    top, tn = ray((xx, 0.36, 2.5), (0, 0, -1))
    up, un = ray((xx, 0.36, 0.5), (0, 0, 1))
    print("PROFILE x", round(xx, 2), "top", top and round(top.z, 3), tn, "inner-up", up and round(up.z, 3), un)
print("PROBE windscreen", win_base and round(win_base.x, 3), "door", door_in and round(door_in.y, 3), dn,
      "roof", roof_in and round(roof_in.z, 3), rn, "floor", floor_in and round(floor_in.z, 3), fn)

# ----------------------------------------------------------------------------- the Strada S 80s cabin, fitted
# exported in Roblox studs/axes: undo that, keep the cabin groups and the fittings inside the Strada's cabin box
STUD = 0.35 / 1.65
before = set(bpy.data.objects)
bpy.ops.import_scene.fbx(filepath=os.path.join(HERE, "..", "out", "StradaBody.fbx"), axis_forward="-Z", axis_up="Y")
imp = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
for o in imp:
    mw = o.matrix_world.copy(); o.parent = None; o.data = o.data.copy(); o.data.transform(mw); o.matrix_world = Matrix.Identity(4)
for o in [o for o in bpy.data.objects if o not in before and o.type != "MESH"]:
    bpy.data.objects.remove(o)
a, b = bounds(imp)
f = 20.931 / max(b - a)
f = 10 ** round(math.log10(f))
U = Matrix.Rotation(math.radians(-90), 4, "Z") @ Matrix.Scale(STUD * f, 4)
for o in imp:
    o.data.transform(U)
a, b = bounds(imp)
print("STRADA import", [o.name for o in imp], "box", np.round(a, 2), np.round(b, 2))
SLO, SHI = Vector((-1.46, -0.745, 0.15)), Vector((0.90, 0.745, 1.30))
WHOLE = ("CabinDash", "CabinDoorL", "CabinDoorR", "CabinRoof", "CabinSeatL", "CabinSeatR")
CABIN_GROUP_LOOK = {"Leather": "SeatRear", "Interior": "Parcel", "Trim": "CabTrim", "Metal": "CabMetal", "Carbon": "Carpet",
                    "Button": "Button", "Screen": "Screen", "Stitch": "CabMetal", "Chrome": "CabMetal", "Tail": "CabMetal"}
# fit: dash to the windscreen base, door cards to the door skins, a little higher (the 240 sits taller)
FIT_DX = float(os.environ.get("FIT_DX", "0.06"))
FIT_DZ = float(os.environ.get("FIT_DZ", "0.08"))
FIT_SY = float(os.environ.get("FIT_SY", "1.025"))
FIT_SX = float(os.environ.get("FIT_SX", "1.0"))
FIT = Matrix.Translation((FIT_DX, 0, FIT_DZ)) @ Matrix.Diagonal((FIT_SX, FIT_SY, 1.0, 1.0))
cabin_objs = []
for o in imp:
    base = o.name.split(".")[0]
    if base in WHOLE:
        o.name = "CAB_" + base; o["look"] = base; cabin_objs.append(o)
    elif base in CABIN_GROUP_LOOK:
        keep = [p.index for p in o.data.polygons if all(SLO[i] < p.center[i] < SHI[i] for i in range(3))]
        if keep:
            x = take_faces(o, keep, "CAB_" + base + "_" + CABIN_GROUP_LOOK[base]); x["look"] = CABIN_GROUP_LOOK[base]
            cabin_objs.append(x)
        bpy.data.objects.remove(o)
    else:
        bpy.data.objects.remove(o)
for o in cabin_objs:
    o.data.transform(FIT)
    if o["look"] in ("CabinSeatL", "CabinSeatR"):    # hip point 0.41 m behind the wheel (every car): the buckets come forward
        o.data.transform(Matrix.Translation((0.15, 0, 0)))
    if o["look"] == "CabinRoof":                      # the headliner sits just under the 240's taller roof skin
        a_, b_ = bounds([o]); o.data.transform(Matrix.Translation((0, 0, 1.405 - b_.z)))
    low = [p.index for p in o.data.polygons if p.center.z < 0.24]      # nothing under the 240's floor pan
    if low:
        delete_faces(o, low)
SW_STRADA = Vector((0.36, 0.36, 0.80))
SW_CEN = FIT @ SW_STRADA
for o in cabin_objs:
    a_, b_ = bounds([o]); print("CABBOX", o.name, np.round(a_, 3), np.round(b_, 3))
print("CABIN objs", [(o.name, len(o.data.polygons)) for o in cabin_objs])
print("SW_CEN", np.round(SW_CEN, 3))

# ----------------------------------------------------------------------------- the 240's own body faces inside the cabin
# paint faces facing the cabin (inner door skins, pillar backs) become trim; single-skin faces get a reversed trim copy
ENV_LO, ENV_HI = Vector((-1.55, -0.86, 0.15)), Vector((1.0, 0.86, 1.46))
for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o.get("look") in ("Paint",) and not o.name.startswith(("WFL_", "WRL_", "CFL_", "CRL_", "CAB_"))]:
    take = [p.index for p in o.data.polygons if all(ENV_LO[i] < p.center[i] < ENV_HI[i] for i in range(3))
            and p.normal.dot((CAB_C - p.center).normalized()) > 0.3 and abs(p.center.y) < 0.84]
    if take:
        x = take_faces(o, take, "CAB_IN_" + o.name); x["look"] = "DoorCard"
inner = 0
for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o.get("look") in ("Paint", "Black") and not o.name.startswith(("WFL_", "WRL_", "CFL_", "CRL_", "CAB_"))]:
    idx = [p.index for p in o.data.polygons if all(ENV_LO[i] < p.center[i] < ENV_HI[i] for i in range(3))
           and p.normal.dot((p.center - CAB_C).normalized()) > 0.3]
    if not idx:
        continue
    keep = set(idx)
    dup = o.copy(); dup.data = o.data.copy(); bpy.context.scene.collection.objects.link(dup)
    dup.name = "CAB_SKIN_" + o.name; dup["look"] = "Headliner" if o["look"] == "Paint" else "DoorCard"
    delete_faces(dup, [i for i in range(len(dup.data.polygons)) if i not in keep])
    bm = bmesh.new(); bm.from_mesh(dup.data); bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    for v in bm.verts:
        v.co -= (v.co - CAB_C).normalized() * 0.01
    bm.to_mesh(dup.data); bm.free()
    for p in dup.data.polygons:
        pass
    inner += len(idx)
print("INNER skin faces", inner)

CABIN_LOOKS = ("CabinDash", "CabinDoorL", "CabinDoorR", "CabinRoof", "CabinSeatL", "CabinSeatR", "SeatRear", "Parcel", "CabTrim",
               "CabMetal", "Carpet", "Button", "Screen", "DoorCard", "Headliner")
for o in bpy.context.scene.objects:
    if o.type == "MESH":
        select_only([o])
        try:
            bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
        except Exception:
            bpy.ops.object.shade_smooth()
tot = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons)
print("TRIS", tot)

# ----------------------------------------------------------------------------- export (Roblox)
if EXPORTING:
    import json
    import carkit as K
    SCALE = 1.65
    X = K.Exporter(PREFIX, SCALE)

    def join(objs, name):
        select_only(objs)
        if len(objs) > 1:
            bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        o.name = name
        return o

    sets = {"Body": [], "Cabin": [], "WheelF": [], "WheelR": [], "CaliperF": [], "CaliperR": []}
    for o in bpy.context.scene.objects:
        if o.type != "MESH" or not o.data.polygons:
            continue
        n = o.name
        key = ("WheelF" if n.startswith("WFL_") else "WheelR" if n.startswith("WRL_") else "CaliperF" if n.startswith("CFL_")
               else "CaliperR" if n.startswith("CRL_") else "Cabin" if o["look"] in CABIN_LOOKS else "Body")
        sets[key].append(o)
    out = {}
    for key, objs in sets.items():
        by = {}
        for o in objs:
            by.setdefault(o["look"], []).append(o)
        for lk, os_ in by.items():
            m0 = os_[0].data.materials[0] if os_[0].data.materials else None
            for o in os_:
                o.data.materials.clear()
                if m0:
                    o.data.materials.append(m0)
            j = join(os_, lk); j["look"] = lk
            out.setdefault(key, []).append(j)
    for key, objs in out.items():
        print("SET", key, [(p.name, S.tri_count([p])) for p in objs])
    X.fbx(f"{PREFIX}Body.fbx", out["Body"])
    X.fbx(f"{PREFIX}Cabin.fbx", out["Cabin"])
    X.fbx(f"{PREFIX}WheelF.fbx", out["WheelF"], pivot=tuple(HUB_F))
    X.fbx(f"{PREFIX}WheelR.fbx", out["WheelR"], pivot=tuple(HUB_R))
    X.fbx(f"{PREFIX}CaliperF.fbx", out["CaliperF"], pivot=tuple(HUB_F))
    X.fbx(f"{PREFIX}CaliperR.fbx", out["CaliperR"], pivot=tuple(HUB_R))

    def bbox_of(objs, pivot=(0, 0, 0)):
        pts = [v.co - Vector(pivot) for o in objs for v in o.data.vertices]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        return X.r(tuple((lo + hi) / 2))

    r = X.r
    tilt = math.radians(22)
    axis = Vector((math.cos(tilt), 0, -math.sin(tilt)))         # column rakes forward and DOWN into the dash
    seat = (SW_CEN.x - 0.41, SW_CEN.y, FIT_DZ + 0.42 + 0.03)
    hw = 0.86
    rig = {
        "scale": SCALE, "stud_m": X.stud,
        "hubs": {"FL": r(tuple(HUB_F)), "FR": r((HUB_F.x, -HUB_F.y, HUB_F.z)), "RL": r(tuple(HUB_R)), "RR": r((HUB_R.x, -HUB_R.y, HUB_R.z))},
        "tyre_radius": {"F": round(TYRE_R / X.stud, 4), "R": round(TYRE_R / X.stud, 4)},
        "steering": {"centre": r(tuple(SW_CEN)), "axis": [round(-axis.y, 4), round(axis.z, 4), round(-axis.x, 4)]},
        "eye": r((seat[0] + 0.02, seat[1], seat[2] + 0.74)),
        "seats": {"driver": r(seat), "passenger": r((seat[0], -seat[1], seat[2]))},
        "doors": {"L": r((0.25, hw + 0.12, 0.50)), "R": r((0.25, -hw - 0.12, 0.50))},
        "exits": {"L": r((0.25, hw + 0.60, 0.60)), "R": r((0.25, -hw - 0.60, 0.60))},
        "gauges": {"centre": r((SW_CEN.x + 0.2137, SW_CEN.y, SW_CEN.z)), "size": [1.6971, 0.3536]},
        "screen": {"centre": r((FIT @ Vector((0.4488, 0.030, 0.674))).to_tuple()), "size": [0.3564, 0.0754]},
        "headlights": [r((2.22, 0.55, 0.685)), r((2.22, -0.55, 0.685))],
        "taillights": [r((-2.30, 0.62, 0.673)), r((-2.30, -0.62, 0.673))],
        "exhaust": r((-2.38, -0.45, 0.22)),
        "fuelcap": r((-1.55, -0.86, 0.80)),
        "hull": {"min": r((2.38, 0.85, 0.15)), "max": r((-2.40, -0.85, 0.85))},
        "cabin": {"min": r((0.85, 0.72, 0.85)), "max": r((-1.45, -0.72, 1.42))},
        "length_studs": round(LENGTH / X.stud, 3),
        "bbox": {"Body": bbox_of(out["Body"]), "Cabin": bbox_of(out["Cabin"]),
                 "WheelF": bbox_of(out["WheelF"], tuple(HUB_F)), "WheelR": bbox_of(out["WheelR"], tuple(HUB_R)),
                 "CaliperF": bbox_of(out["CaliperF"], tuple(HUB_F)), "CaliperR": bbox_of(out["CaliperR"], tuple(HUB_R))},
    }
    with open(os.path.join(HERE, "..", "out", f"{PREFIX}Rig.json"), "w") as fh:
        json.dump(rig, fh, indent=1)
    print("RIG written", json.dumps(rig["bbox"]))

# ----------------------------------------------------------------------------- preview renders
if not EXPORTING and not os.environ.get("SKIP_RENDER"):
    S.studio()
    S.shoot(PREFIX, {
        "front34": ((5.4, -4.2, 1.4), (0.2, 0, 0.6), 55),
        "rear34": ((-5.2, 4.0, 1.5), (-0.3, 0, 0.6), 55),
        "side": ((0.0, 7.5, 0.8), (0.0, 0.0, 0.7), 40),
        "cabin": ((-0.55, 0.36, 1.12), (0.60, 0.36, 0.80), 22),
        "cabinside": ((-0.2, -0.62, 1.05), (0.4, 0.5, 0.75), 18),
        "wheelF": ((HUB_F.x + 1.2, 2.2, 0.5), tuple(HUB_F), 32),
    }, samples=int(os.environ.get("SAMPLES", "16")), size=(1280, 720))
