# Bowling Green C7 Stingray (2026-10-21): converts the CC-BY "(FREE) Chevrolet Corvette C7 Stingray '14" by dgknuldg (see
# rbxfun-assets/CREDITS.md) into our car frame: x forward, +y left, ground z = 0, origin mid-length. Same route as r34_conv.py:
# badges out (whole objects / materials), wheel corners and calipers split by name, the steering wheel found as an island
# in the cabin tub, 4.06M triangles decimated to ~300k with the full-detail normals transferred back (smooth paint).
# Flat looks only (CarLooksC7). Run: blender -b --factory-startup --python c7_conv.py  (env: VIEWS, SAMPLES, EXPORT, SKIP_RENDER)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
import surfkit as S

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "source", "c7_skf", "scene.gltf")
EXPORTING = bool(os.environ.get("EXPORT"))
REAL_LENGTH = 4.495             # C7 Stingray coupe length (m)

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bpy.ops.import_scene.gltf(filepath=SRC)


def mats(o):
    return [m.name for m in o.data.materials if m]


# ----------------------------------------------------------------------------- badges, lettering, hidden fasteners out (before anything heavy)
DROP_PREFIX = ("Screws", "Caliper_Screws", "Caliper_Nuts", "Air_Stem", "Corvette_Logo", "Corvette_Text", "Stingray_Logo",
               "Flag", "Logo_", "Intake_Shadow_Planes",
               "Chrome_Parts")         # the crossed-flags emblems: nose, tail and the four centre caps
DROP_MATS = ("Amblem_Red", "Amblem_Black", "Amblem_Bronze")
dropped = []
for o in list(bpy.context.scene.objects):
    if o.type != "MESH":
        continue
    if o.name.startswith(DROP_PREFIX) and not o.name.startswith("Screws_Holder"):
        dropped.append(o.name); bpy.data.objects.remove(o); continue
    if any(m in DROP_MATS for m in mats(o)):
        dropped.append(o.name); bpy.data.objects.remove(o)
print("DROPPED", len(dropped), sorted({d.split(".")[0][:24] for d in dropped}))

MIRRORED = 0
for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    mw = o.matrix_world.copy()
    o.parent = None
    o.data = o.data.copy()
    o.data.transform(mw)
    if mw.determinant() < 0:
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); bm.to_mesh(o.data); bm.free()
        MIRRORED += 1
    o.matrix_world = Matrix.Identity(4)
for o in list(bpy.context.scene.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o)
print("MIRRORED", MIRRORED)


def bounds(objs=None):
    objs = objs or [o for o in bpy.context.scene.objects if o.type == "MESH"]
    mn = Vector((1e9, 1e9, 1e9)); mx = -mn
    for o in objs:
        if not o.data.vertices:
            continue
        P = np.array([tuple(v.co) for v in o.data.vertices])
        mn = Vector(map(min, mn, P.min(0))); mx = Vector(map(max, mx, P.max(0)))
    return mn, mx


def select_only(objs, active=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or (objs[0] if objs else None)


def mat_of(o):
    return o.data.materials[0].name if o.data.materials else ""


def split_by_material():
    for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and len(o.data.materials) > 1]:
        select_only([o])
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.separate(type="MATERIAL"); bpy.ops.object.mode_set(mode="OBJECT")


def weld(o, dist=0.000002):
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=dist)
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(o.data); bm.free()


def islands(o):
    bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
    seen, out = set(), []
    for f in bm.faces:
        if f.index in seen:
            continue
        stack, comp = [f], []
        seen.add(f.index)
        while stack:
            a = stack.pop(); comp.append(a.index)
            for e in a.edges:
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index); stack.append(g)
        P = np.array([tuple(v.co) for i in comp for v in bm.faces[i].verts])
        out.append((comp, (P.min(0) + P.max(0)) / 2, P.max(0) - P.min(0)))
    bm.free()
    return out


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


split_by_material()

# ----------------------------------------------------------------------------- our frame: length along y, front at -y; ground under the tyres
paint = [o for o in bpy.context.scene.objects if o.type == "MESH" and mat_of(o) == "Crysal_Red"]
pmn, pmx = bounds(paint)
tyres = [o for o in bpy.context.scene.objects if o.type == "MESH" and mat_of(o) == "Tire"]
tmn, tmx = bounds(tyres)
k = REAL_LENGTH / (pmx.y - pmn.y)
M = Matrix.Scale(k, 4) @ Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Translation((-(pmn.x + pmx.x) / 2, -(pmn.y + pmx.y) / 2, -tmn.z))
for o in bpy.context.scene.objects:
    o.data.transform(M)
# strays far outside the body (a shadow plane, loose verts) go
for o in list(bpy.context.scene.objects):
    a, b = bounds([o])
    if a.z < -0.05 or b.z > 1.4 or max(abs(a.x), abs(b.x)) > 2.4:
        bad = [p.index for p in o.data.polygons if p.center.z < -0.05 or p.center.z > 1.4 or abs(p.center.x) > 2.4]
        if bad:
            print("STRAY faces", o.name, len(bad)); delete_faces(o, bad)
mn, mx = bounds(paint)
LENGTH = mx.x - mn.x
print("SCALE", round(k, 5), "LENGTH", round(LENGTH, 3), "WIDTH", round(mx.y - mn.y, 3), "HEIGHT", round(mx.z, 3))
for o in bpy.context.scene.objects:
    weld(o)

# ----------------------------------------------------------------------------- looks
LOOKS = {
    "Crysal_Red": "Paint", "Metallic_Black": "Black", "Chrome": "Chrome", "Glass_Dark": "Glass", "Glass_Light": "Lens",
    "Bump_Headlight": "LampChrome", "Light_Source": "LampChrome", "Headlight_Lens": "Lens", "Led_Glass": "Lens",
    "Aluminium": "Satin", "Plastic_Black": "BlackTrim", "Black": "Under", "Window_Defrost_Lines": "BlackTrim",
    "Red_Glass": "Tail", "Bump_Taillight": "TailDark", "Bump_Taillight_Glass": "TailLens", "Plate": "Plate",
    "Intercooler": "Grille", "Bump_Reflectors": "TailDark", "Blinker_Orange": "Amber", "Tire": "Tire",
    "Metallic_Matte_Black": "Rim", "Caliper": "Caliper", "Ceramic_Brake": "Disc", "Brake_Rotor": "Hat", "Interior": "Cabin",
}
for o in bpy.context.scene.objects:
    o["look"] = LOOKS.get(mat_of(o), "Black")
print("UNMAPPED", sorted({mat_of(o) for o in bpy.context.scene.objects if mat_of(o) not in LOOKS}))

# ----------------------------------------------------------------------------- wheel corners by name
WHEEL = ("Tire", "Rim", "Brake_Disc", "Connection_Part", "Screws_Holder", "Wheel_Nut", "Chrome_Parts")
CALIPER = ("Caliper", "Brake_Pad")
corner_objs = {}
for o in list(bpy.context.scene.objects):
    base = o.name.split(".")[0]
    kind = "W" if base.startswith(WHEEL) else "C" if base.startswith(CALIPER) else None
    if not kind:
        continue
    a, b = bounds([o]); c = (a + b) / 2
    if abs(c.x) < 0.8 or abs(c.y) < 0.5:          # the Chrome_Parts at the nose / tail are not wheel parts
        continue
    tag = ("F" if c.x > 0 else "R") + ("L" if c.y > 0 else "R")
    if tag[1] == "R":
        bpy.data.objects.remove(o); continue
    o.name = f"{kind}{tag}_{o['look']}"
    corner_objs.setdefault(tag, []).append(o)
HUBS = {}
for tag in ("FL", "RL"):
    ty = [o for o in corner_objs[tag] if o["look"] == "Tire"]
    a, b = bounds(ty)
    HUBS[tag] = ((a + b) / 2, (b.z - a.z) / 2)
HUB_F, TYRE_RF = HUBS["FL"]
HUB_R, TYRE_RR = HUBS["RL"]
print("HUBS", np.round(HUB_F, 3), round(TYRE_RF, 3), np.round(HUB_R, 3), round(TYRE_RR, 3))
print("CORNERS", {t: [o.name for o in v] for t, v in corner_objs.items()})

# ----------------------------------------------------------------------------- plates: rear one carries the owner's name
for o in [o for o in bpy.context.scene.objects if o["look"] == "Plate"]:
    a, b = bounds([o])
    o["look"] = "Plate" if (a.x + b.x) < 0 else "PlateF"

# ----------------------------------------------------------------------------- cabin: steering ring, seats, dash, headliner, carpet
ring = None
cab = [o for o in bpy.context.scene.objects if o["look"] == "Cabin"]
for o in cab:
    for comp, c, s in islands(o):
        dims = sorted(s)
        if 0.30 < dims[2] < 0.46 and dims[1] > 0.28 and 0.0 < c[0] < 1.0 and 0.55 < c[2] < 1.05 and 0.15 < abs(c[1]) < 0.6:
            if ring is None or dims[2] > ring[1]:
                ring = (Vector(tuple(c)), dims[2], o.name)
print("RING", ring)
SW_C = ring[0] if ring else Vector((0.55, 0.37, 0.80))
sw_objs = []
for o in list(cab):
    take = [i for comp, c, s in islands(o) if (Vector(tuple(c)) - SW_C).length < 0.14 and max(s) < 0.46 for i in comp]
    if take:
        x = take_faces(o, take, "SW_" + o.name); x["look"] = "Wheel"; sw_objs.append(x)
rim_pts = np.array([tuple(v.co) for o in sw_objs for v in o.data.vertices])
SW_CEN = rim_pts.mean(axis=0)
_w, _V = np.linalg.eigh(np.cov((rim_pts - SW_CEN).T))
SW_AXIS = _V[:, 0] if _V[0, 0] > 0 else -_V[:, 0]
SW_RIM = float(np.percentile(np.linalg.norm((rim_pts - SW_CEN) - np.outer((rim_pts - SW_CEN) @ SW_AXIS, SW_AXIS), axis=1), 98))
print("STEER", np.round(SW_CEN, 3), np.round(SW_AXIS, 3), round(SW_RIM, 3), [o.name for o in sw_objs])
for o in [o for o in bpy.context.scene.objects if o["look"] == "Cabin"]:
    seats = o.name.startswith("Seats_and_Rest")
    lab = {}
    for p in o.data.polygons:
        c = p.center
        if c.z < 0.30 and p.normal.z > 0.6:
            lab[p.index] = "Carpet"
        elif c.z > 1.0 and p.normal.z < -0.5:
            lab[p.index] = "Headliner"
        elif seats:
            lab[p.index] = "Seat"
        elif c.x < SW_CEN[0] - 0.25 and abs(c.y) > 0.62:
            lab[p.index] = "DoorCard"
        else:
            lab[p.index] = "Dash"
    groups = {}
    for i, lk in lab.items():
        groups.setdefault(lk, []).append(i)
    for lk, idx in groups.items():
        keep = set(idx)
        dup = o.copy(); dup.data = o.data.copy(); bpy.context.scene.collection.objects.link(dup)
        dup.name = f"CAB_{lk}_{o.name}"; dup["look"] = lk
        delete_faces(dup, [i for i in range(len(dup.data.polygons)) if i not in keep])
    bpy.data.objects.remove(o)
CABIN_LOOKS = ("Dash", "Seat", "Carpet", "Headliner", "DoorCard")

# ----------------------------------------------------------------------------- probes: seat, dash top, roof, gauge face, centre stack
dg = bpy.context.evaluated_depsgraph_get()


def ray(o, d):
    ok, loc, n, idx, ob, _ = bpy.context.scene.ray_cast(dg, Vector(o), Vector(d))
    return (loc, ob.name) if ok else (None, None)


DRIVER_Y = float(SW_CEN[1])
HIP_X = float(SW_CEN[0]) - 0.41
cush, _ = ray((HIP_X, DRIVER_Y, 1.0), (0, 0, -1))
SEAT_Z = (cush.z - 0.02) if cush and cush.z < 0.6 else 0.30     # hips settle a little into the cushion: heads clear the low roof
roof, _ = ray((HIP_X, DRIVER_Y, 0.6), (0, 0, 1))
gface, gn = ray((float(SW_CEN[0]) - 0.3, DRIVER_Y, float(SW_CEN[2]) + 0.10), (1, 0, 0))
stack, sn = ray((float(SW_CEN[0]) - 0.3, 0.0, float(SW_CEN[2]) - 0.08), (1, 0, 0))
dash_top = max([v.co.z for o in bpy.context.scene.objects if o["look"] == "Dash" for v in o.data.vertices if v.co.x > SW_CEN[0] + 0.1] or [0])
for xx in np.arange(0.0, -0.95, -0.08):
    h, hn = ray((xx, DRIVER_Y, 1.0), (0, 0, -1))
    print("CUSHION x", round(xx, 2), h and round(h.z, 3), hn)
print("SEAT z", round(SEAT_Z, 3), "roof", roof and round(roof.z, 3), "gauge face", gface and np.round(gface, 3), gn,
      "stack", stack and np.round(stack, 3), sn, "dash top", round(dash_top, 3))
GAUGE_C = (gface - Vector((0.004, 0, 0))) if gface and gface.x < SW_CEN[0] + 0.45 else Vector((SW_CEN[0] + 0.22, DRIVER_Y, SW_CEN[2] + 0.10))
SCREEN_C = (stack - Vector((0.004, 0, 0))) if stack and stack.x < SW_CEN[0] + 0.6 else Vector((SW_CEN[0] + 0.25, 0.0, SW_CEN[2] - 0.08))

# ----------------------------------------------------------------------------- decimate: ~300k for the whole car
before = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects for p in o.data.polygons)


def ratio_for(o):
    lk, n = o["look"], sum(len(p.vertices) - 2 for p in o.data.polygons)
    if lk in ("Plate", "Glass"):
        return 1.0
    if lk == "Paint":
        return 0.3
    if o.name.startswith("SW_"):
        return 0.4
    if lk in CABIN_LOOKS:
        return 0.4
    if lk == "Tire":
        return 0.45
    if n < 2000:
        return 1.0
    return float(np.clip(2000.0 / n, 0.04, 0.5))


for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    if not o.data.polygons:
        bpy.data.objects.remove(o); continue
    r = ratio_for(o)
    if r < 1.0:
        ref = o.copy(); ref.data = o.data.copy(); bpy.context.scene.collection.objects.link(ref)
        select_only([ref]); bpy.ops.object.shade_smooth()
        m = o.modifiers.new("dec", "DECIMATE"); m.ratio = r; m.use_collapse_triangulate = True
        select_only([o]); bpy.ops.object.modifier_apply(modifier="dec")
        bpy.ops.object.shade_smooth()
        t = o.modifiers.new("nrm", "DATA_TRANSFER"); t.object = ref
        t.use_loop_data = True; t.data_types_loops = {"CUSTOM_NORMAL"}; t.loop_mapping = "POLYINTERP_NEAREST"
        bpy.ops.object.modifier_apply(modifier="nrm")
        bpy.data.objects.remove(ref)
    else:
        select_only([o])
        try:
            bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
        except Exception:
            bpy.ops.object.shade_smooth()
TWO_SIDED = tuple(t for t in os.environ.get("TWO_SIDED", "").split(",") if t)
for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o["look"] in TWO_SIDED]:
    bm = bmesh.new(); bm.from_mesh(o.data)
    dup = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])
    bmesh.ops.reverse_faces(bm, faces=[g for g in dup["geom"] if isinstance(g, bmesh.types.BMFace)])
    bm.to_mesh(o.data); bm.free()
tot = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons)
print("TRIS", before, "->", tot)
by_look = {}
for o in bpy.context.scene.objects:
    by_look[o["look"]] = by_look.get(o["look"], 0) + sum(len(p.vertices) - 2 for p in o.data.polygons)
print("BY LOOK", sorted(by_look.items(), key=lambda kv: -kv[1]))

# ----------------------------------------------------------------------------- export (Roblox)
if EXPORTING:
    import json
    import carkit as K
    SCALE = 1.65
    X = K.Exporter("C7", SCALE)
    LIMIT = 19000

    def join(objs, name):
        select_only(objs)
        if len(objs) > 1:
            bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        o.name = name
        return o

    sets = {"Body": [], "Cabin": [], "WheelF": [], "WheelR": [], "CaliperF": [], "CaliperR": [], "Steering": []}
    for o in bpy.context.scene.objects:
        if o.type != "MESH" or not o.data.polygons:
            continue
        n = o.name
        key = ("Steering" if n.startswith("SW_") else "WheelF" if n.startswith("WFL_") else "WheelR" if n.startswith("WRL_")
               else "CaliperF" if n.startswith("CFL_") else "CaliperR" if n.startswith("CRL_")
               else "Cabin" if o["look"] in CABIN_LOOKS else "Body")
        sets[key].append(o)
    joined = {}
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
            joined[(key, lk)] = join(os_, f"C7_{key}_{lk}")
            joined[(key, lk)]["look"] = lk

    def split_big(o):
        if S.tri_count([o]) <= LIMIT:
            return [o]
        pts = np.array([tuple(p.center) for p in o.data.polygons])
        ax_ = int(np.argmax(pts.max(0) - pts.min(0)))
        cut = float(np.median(pts[:, ax_]))
        dup = o.copy(); dup.data = o.data.copy(); bpy.context.scene.collection.objects.link(dup)
        for ob, lower in ((o, True), (dup, False)):
            bm = bmesh.new(); bm.from_mesh(ob.data)
            kill = [f for f in bm.faces if (f.calc_center_median()[ax_] < cut) != lower]
            bmesh.ops.delete(bm, geom=kill, context="FACES")
            bm.to_mesh(ob.data); bm.free()
        dup["look"] = o["look"]
        return split_big(o) + split_big(dup)

    out = {}
    for (key, lk), o in joined.items():
        pieces = split_big(o)
        for i, p in enumerate(pieces):
            p.name = lk + ("" if i == 0 else str(i + 1))
        out.setdefault(key, []).extend(pieces)
    for key, objs in out.items():
        print("SET", key, [(p.name, S.tri_count([p])) for p in objs])
    ax = Vector(tuple(SW_AXIS)); up = Vector((0, 0, 1)); up = (up - ax * up.dot(ax)).normalized(); side = up.cross(ax)
    R_sw = Matrix(((ax.x, ax.y, ax.z, 0), (side.x, side.y, side.z, 0), (up.x, up.y, up.z, 0), (0, 0, 0, 1)))
    body = out["Body"]
    chunks, cur, n = [], [], 0
    for o in sorted(body, key=lambda o: -S.tri_count([o])):
        t = S.tri_count([o])
        if cur and n + t > 75000:
            chunks.append(cur); cur, n = [], 0
        cur.append(o); n += t
    if cur:
        chunks.append(cur)
    BODY_FILES = {}
    for i, ch in enumerate(chunks):
        nm = "Body" if i == 0 else f"Body{i + 1}"
        X.fbx(f"C7{nm}.fbx", ch)
        BODY_FILES[nm] = ch
    X.fbx("C7Cabin.fbx", out["Cabin"])
    X.fbx("C7WheelF.fbx", out["WheelF"], pivot=tuple(HUB_F))
    X.fbx("C7WheelR.fbx", out["WheelR"], pivot=tuple(HUB_R))
    X.fbx("C7CaliperF.fbx", out["CaliperF"], pivot=tuple(HUB_F))
    X.fbx("C7CaliperR.fbx", out["CaliperR"], pivot=tuple(HUB_R))
    X.fbx("C7Steering.fbx", out["Steering"], pivot=tuple(SW_CEN), pre=R_sw)

    def bbox_of(objs, pivot=(0, 0, 0), pre=None):
        M_ = Matrix.Translation((-pivot[0], -pivot[1], -pivot[2]))
        if pre is not None:
            M_ = pre @ M_
        pts = [M_ @ v.co for o in objs for v in o.data.vertices]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        return X.r(tuple((lo + hi) / 2))

    r = X.r
    seat = (HIP_X, DRIVER_Y, SEAT_Z)
    hw = 0.98
    rig = {
        "scale": SCALE, "stud_m": X.stud,
        "hubs": {"FL": r(tuple(HUB_F)), "FR": r((HUB_F.x, -HUB_F.y, HUB_F.z)), "RL": r(tuple(HUB_R)), "RR": r((HUB_R.x, -HUB_R.y, HUB_R.z))},
        "tyre_radius": {"F": round(TYRE_RF / X.stud, 4), "R": round(TYRE_RR / X.stud, 4)},
        "steering": {"centre": r(tuple(SW_CEN)), "axis": [round(-SW_AXIS[1], 4), round(SW_AXIS[2], 4), round(-SW_AXIS[0], 4)], "rim": round(SW_RIM / X.stud, 4)},
        "eye": r((seat[0] + 0.02, seat[1], seat[2] + 0.70)),
        "seats": {"driver": r(seat), "passenger": r((seat[0], -seat[1], seat[2]))},
        "doors": {"L": r((-0.05, hw + 0.12, 0.45)), "R": r((-0.05, -hw - 0.12, 0.45))},
        "exits": {"L": r((-0.05, hw + 0.60, 0.55)), "R": r((-0.05, -hw - 0.60, 0.55))},
        "gauges": {"centre": r(tuple(GAUGE_C)), "size": [round(0.36 / X.stud, 4), round(0.11 / 1.6 / X.stud, 4)], "tilt": 19},
        "screen": {"centre": r(tuple(SCREEN_C)), "size": [round(0.20 / X.stud, 4), round(0.11 / X.stud, 4)], "tilt": 20},
        "headlights": [r((2.08, 0.62, 0.64)), r((2.08, -0.62, 0.64))],
        "taillights": [r((-2.22, 0.60, 0.80)), r((-2.22, -0.60, 0.80))],
        "exhaust": r((-2.24, 0.0, 0.30)),
        "fuelcap": r((-0.80, 0.97, 0.78)),
        "hull": {"min": r((2.20, 0.94, 0.13)), "max": r((-2.22, -0.94, 0.70))},
        "cabin": {"min": r((0.55, 0.70, 0.70)), "max": r((-0.95, -0.70, 1.16))},
        "length_studs": round(LENGTH / X.stud, 3),
        "bbox": {**{k_: bbox_of(v) for k_, v in BODY_FILES.items()}, "Cabin": bbox_of(out["Cabin"]),
                 "WheelF": bbox_of(out["WheelF"], tuple(HUB_F)), "WheelR": bbox_of(out["WheelR"], tuple(HUB_R)),
                 "CaliperF": bbox_of(out["CaliperF"], tuple(HUB_F)), "CaliperR": bbox_of(out["CaliperR"], tuple(HUB_R)),
                 "Steering": bbox_of(out["Steering"], tuple(SW_CEN), R_sw)},
    }
    with open(os.path.join(HERE, "..", "out", "C7Rig.json"), "w") as f:
        json.dump(rig, f, indent=1)
    print("RIG written", json.dumps(rig["bbox"]))

# ----------------------------------------------------------------------------- preview renders
if not EXPORTING and not os.environ.get("SKIP_RENDER"):
    S.studio()
    S.shoot("C7", {
        "front34": ((5.4, -4.2, 1.4), (0.2, 0, 0.5), 50),
        "rear34": ((-5.2, 4.0, 1.5), (-0.3, 0, 0.5), 50),
        "side": ((0.0, 7.5, 0.7), (0.0, 0.0, 0.55), 40),
        "cabin": ((HIP_X - 0.05, DRIVER_Y, SEAT_Z + 0.74), (1.5, DRIVER_Y, SEAT_Z + 0.55), 24),
        "wheelF": ((HUB_F.x + 1.1, 2.2, 0.5), tuple(HUB_F), 32),
    }, samples=int(os.environ.get("SAMPLES", "16")), size=(1280, 720))
