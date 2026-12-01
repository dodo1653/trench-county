# Kaze RS (kaze_rs slot, 2026-10-18): converts the CC-BY R34 base ("GTR-r34" by ARjun.JS, see rbxfun-assets/CREDITS.md)
# into our car frame: x forward, +y left, ground z = 0, origin mid-length. Same route as m4_conv.py, minus the bakes:
# fragmented sources bake into noise, so every look is a flat tint with shared roughness/metal maps (CarLooksR34).
# Run: blender --background --factory-startup --python r34_conv.py   (env: VIEWS, SAMPLES, EXPORT, SKIP_RENDER)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
import surfkit as S

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "source", "r34b_skf", "glb.bin")
EXPORTING = bool(os.environ.get("EXPORT"))
REAL_LENGTH = 4.600            # BNR34 GT-R length (m)

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bpy.ops.import_scene.gltf(filepath=SRC)

# ----------------------------------------------------------------------------- flatten to world-space meshes
MIRRORED = []
for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    mw = o.matrix_world.copy()
    o.parent = None
    o.data = o.data.copy()
    o.data.transform(mw)
    if mw.determinant() < 0:            # a mirrored instance: baking the matrix leaves it inside out
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); bm.to_mesh(o.data); bm.free()
        MIRRORED.append(o.name)
    o.matrix_world = Matrix.Identity(4)
for o in list(bpy.context.scene.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o)
print("MIRRORED", len(MIRRORED))


def bounds(objs=None):
    objs = objs or [o for o in bpy.context.scene.objects if o.type == "MESH"]
    mn = Vector((1e9, 1e9, 1e9)); mx = -mn
    for o in objs:
        for v in o.data.vertices:
            mn = Vector(map(min, mn, v.co)); mx = Vector(map(max, mx, v.co))
    return mn, mx


# the showroom floor that ships with the model
mn, mx = bounds()
for o in list(bpy.context.scene.objects):
    a, b = bounds([o]); e = b - a
    if e.z < 0.01 * max(e.x, e.y) and max(e.x, e.y) > 0.8 * max((mx - mn).x, (mx - mn).y):
        print("DROP floor", o.name); bpy.data.objects.remove(o)

# ----------------------------------------------------------------------------- our frame: source length runs along y with the front at -y
mn, mx = bounds()
k = REAL_LENGTH / (mx.y - mn.y)
M = Matrix.Scale(k, 4) @ Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Translation((-(mn.x + mx.x) / 2, -(mn.y + mx.y) / 2, -mn.z))
for o in bpy.context.scene.objects:
    o.data.transform(M)
mn, mx = bounds()
LENGTH = mx.x - mn.x
print("SCALE", round(k, 5), "LENGTH", round(LENGTH, 3), "WIDTH", round(mx.y - mn.y, 3), "HEIGHT", round(mx.z - mn.z, 3))

HUB_F, HUB_R = Vector((1.387, 0.717, 0.347)), Vector((-1.294, 0.717, 0.347))
TYRE_R = 0.347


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


def weld(o, dist=0.000002):     # exact duplicates only: a looser weld fuses panel skins
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=dist)
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(o.data); bm.free()


def islands(o):
    """Connected pieces of a (welded) mesh: list of (face indices, centre, size)."""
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
    """Move faces into a new object."""
    dup = o.copy(); dup.data = o.data.copy(); bpy.context.scene.collection.objects.link(dup); dup.name = name
    keep = set(idx)
    delete_faces(dup, [i for i in range(len(dup.data.polygons)) if i not in keep])
    delete_faces(o, list(keep))
    return dup


split_by_material()
for o in bpy.context.scene.objects:
    if o.type == "MESH":
        weld(o)

# ----------------------------------------------------------------------------- badges, lettering, emblems out (whole materials)
DROP = {
    "Material.028": "GT-R boot emblem", "Material.025": "rear centre emblem", "Material.001": "boot-lid script",
    "Material.012": "grille emblem", "Material.013": "grille emblem", "Material.015": "grille emblem R",
    "Material.007": "front decal", "Material.031": "fender badge", "Material.032": "fender badge",
    "material": "wheel lettering (red)", "material01": "wheel lettering", "Dots Stroke": "frit",
}
dropped = 0
for o in list(bpy.context.scene.objects):
    if o.type == "MESH" and mat_of(o) in DROP:
        dropped += len(o.data.polygons); bpy.data.objects.remove(o)
print("BADGES dropped faces", dropped)

# ----------------------------------------------------------------------------- materials -> our looks
LOOKS = {
    "Main": "Paint", "Front_grills": "Black", "Front_grills.001": "Grille", "Crabon_Fiber": "Carbon", "Crabon_Fiber.001": "Carbon",
    "Nismo_alloy": "Rim", "Tire": "Tire", "Disc_Spiral": "Disc", "Disc_normal": "Disc", "material.001": "Caliper",
    "Material.021": "Satin", "Material.022": "Black", "Material.023": "Satin", "Material.003": "Grille", "Material.006": "Satin",
    "Material.002": "Tail", "Material.005": "Exhaust", "Material.009": "BlackTrim", "Material.027": "BlackTrim",
    "Material.010": "Under", "Material.014": "Mirror", "Material.011": "LampChrome", "SIDE_INDICATORS": "Amber",
    "Tranparent._orange": "Amber", "Tranparent.004": "TailLens", "Tranparent.005": "TailLens", "Windshield": "Glass", "Tranparent": "Glass",
    "Main_head_light_glass": "Lens", "Main_head_light_glass.001": "LampChrome", "Tranparent.002": "Lens",
    "Material": "Under", "Material.004": "Black",
}
for o in bpy.context.scene.objects:
    if o.type == "MESH":
        o["look"] = LOOKS.get(mat_of(o), "Under")
print("UNMAPPED", sorted({mat_of(o) for o in bpy.context.scene.objects if o.type == "MESH" and mat_of(o) not in LOOKS}))

# ----------------------------------------------------------------------------- cabin: the source paints door cards and the roof lining with the
# body material and builds the dash/seats from the black trim material. Faces inside the cabin box move to cabin looks.
CAB_LO, CAB_HI = Vector((-1.45, -0.82, 0.28)), Vector((1.00, 0.82, 1.27))
CAB_C = Vector((-0.30, 0.0, 0.78))


def in_cabin(p):
    return all(CAB_LO[i] < p[i] < CAB_HI[i] for i in range(3))


for o in list(bpy.context.scene.objects):
    if o.type != "MESH" or o["look"] not in ("Paint", "Black", "BlackTrim"):
        continue
    take = []
    for p in o.data.polygons:
        c = p.center
        if not in_cabin(c):
            continue
        if o["look"] == "Paint":
            if p.normal.dot((CAB_C - c).normalized()) > 0.2:           # faces the cabin: door card, headliner, pillar trim
                take.append(p.index)
        else:
            take.append(p.index)
    if take:
        lk = {"Paint": "CabinTrim", "Black": "CabinBlack", "BlackTrim": "CabinBlack"}[o["look"]]
        x = take_faces(o, take, "CAB_" + o.name); x["look"] = lk
print("CABIN", [(o.name, o["look"], len(o.data.polygons)) for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("CAB_")][:8])

# ----------------------------------------------------------------------------- wheel corners: everything inside a wheel's drum goes with that corner
NOT_WHEEL = ("Paint", "Glass", "Lens", "Under", "Carbon", "CabinTrim", "CabinBlack", "BlackTrim", "Grille")
corners = {}
for o in list(bpy.context.scene.objects):
    if o.type != "MESH" or o["look"] in NOT_WHEEL:
        continue
    for comp, c, s in islands(o):
        for tag, hub, dy in (("FL", HUB_F, 0.33), ("FR", Vector((HUB_F.x, -HUB_F.y, HUB_F.z)), 0.33),
                             ("RL", HUB_R, 0.2), ("RR", Vector((HUB_R.x, -HUB_R.y, HUB_R.z)), 0.2)):
            d = Vector((c[0], c[1], c[2])) - hub
            if math.hypot(d.x, d.z) < TYRE_R + 0.05 and abs(d.y) < dy and max(s) < 0.8:
                corners.setdefault((tag, o.name), []).extend(comp)
                break
taken = {}
for oname in {k[1] for k in corners}:
    o = bpy.data.objects[oname]
    tag_faces = {tag: idx for (tag, on), idx in corners.items() if on == oname}
    owner = {i: tag for tag, idx in tag_faces.items() for i in idx}
    for tag in tag_faces:
        dup = o.copy(); dup.data = o.data.copy(); bpy.context.scene.collection.objects.link(dup)
        dup.name = f"W{tag}_{o['look']}"; dup["look"] = o["look"]
        delete_faces(dup, [i for i in range(len(dup.data.polygons)) if owner.get(i) != tag])
        taken.setdefault(tag, []).append(dup)
    delete_faces(o, list(owner))
for tag, objs in sorted(taken.items()):
    print("CORNER", tag, [(x.name, len(x.data.polygons)) for x in objs])
# the left corners are the templates; the right ones go
for tag in ("FR", "RR"):
    for x in taken.get(tag, []):
        bpy.data.objects.remove(x)


def axle_of(objs, hub):
    """The tyre's spin axis (smallest spread of its vertices)."""
    pts = np.array([tuple(v.co) for o in objs for v in o.data.vertices]) - np.array(tuple(hub))
    w, V = np.linalg.eigh(np.cov(pts.T))
    a = V[:, 0]
    return a if a[1] > 0 else -a


# the source front wheels are steered: turn the front corner back straight about the hub's vertical
tyres = [x for x in taken.get("FL", []) if x["look"] == "Tire"]
if tyres:
    a = axle_of(tyres, HUB_F)
    ang = math.atan2(a[0], a[1])                 # 0 when the axle points along +y
    print("FRONT STEER (deg)", round(math.degrees(ang), 2))
    straight = Matrix.Translation(HUB_F) @ Matrix.Rotation(ang, 4, "Z") @ Matrix.Translation(-HUB_F)
    for x in taken["FL"]:
        x.data.transform(straight)
# lettering on the wheels: the caliper script is the corner's satin pieces, the wheel maker's name an 8 cm rim island out on
# a spoke (the lug nuts sit within 0.1 m of the hub and stay)
for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith(("WFL_", "WRL_"))]:
    if o["look"] == "Satin":
        bpy.data.objects.remove(o); continue
    if o["look"] == "Rim":
        hub = HUB_F if o.name.startswith("WFL_") else HUB_R
        kill = [i for comp, c, s in islands(o) if max(s) < 0.12 and math.hypot(c[0] - hub.x, c[2] - hub.z) > 0.10 for i in comp]
        if kill:
            print("RIM lettering", o.name, len(kill))
            delete_faces(o, kill)
for o in bpy.context.scene.objects:
    if o.type == "MESH" and o.name.startswith(("WFL_", "WRL_")) and o["look"] == "Caliper":
        o.name = o.name.replace("WFL_", "CFL_").replace("WRL_", "CRL_")
        kill = [i for comp, c, s in islands(o) if max(s) < 0.03 for i in comp]      # the raised caliper script
        if kill:
            print("CALIPER lettering", o.name, len(kill))
            delete_faces(o, kill)

# ----------------------------------------------------------------------------- steering wheel: the ring in the cabin's black trim
ring = None
for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o["look"] == "CabinBlack"]:
    for comp, c, s in islands(o):
        dims = sorted(s)
        if 0.30 < dims[2] < 0.44 and dims[1] > 0.28 and 0.0 < c[0] < 0.9 and 0.65 < c[2] < 1.05 and 0.15 < abs(c[1]) < 0.55:
            if ring is None or dims[2] > ring[1]:
                ring = (Vector(tuple(c)), dims[2])
print("RING", ring)
SW_C = ring[0] if ring else Vector((0.45, -0.37, 0.88))
DRIVER_Y = SW_C.y
sw_objs = []
for o in list(bpy.context.scene.objects):
    if o.type != "MESH" or o["look"] in ("Paint", "Glass", "Lens") or o.name.startswith(("WFL_", "WRL_", "CFL_", "CRL_")):
        continue
    take = [i for comp, c, s in islands(o) if (Vector(tuple(c)) - SW_C).length < 0.14 and max(s) < 0.44 for i in comp]
    if take:
        x = take_faces(o, take, "SW_" + o.name); x["look"] = o["look"]; sw_objs.append(x)
rim_pts = np.array([tuple(v.co) for o in sw_objs for v in o.data.vertices])
SW_CEN = rim_pts.mean(axis=0)
_w, _V = np.linalg.eigh(np.cov((rim_pts - SW_CEN).T))
SW_AXIS = _V[:, 0] if _V[0, 0] > 0 else -_V[:, 0]
SW_RIM = float(np.percentile(np.linalg.norm((rim_pts - SW_CEN) - np.outer((rim_pts - SW_CEN) @ SW_AXIS, SW_AXIS), axis=1), 98))
print("STEER", np.round(SW_CEN, 3), np.round(SW_AXIS, 3), round(SW_RIM, 3), [o.name for o in sw_objs])

# ----------------------------------------------------------------------------- cabin materials
# One black material made the cabin a void in the game's gloom: islands and faces go to real looks: cloth seats,
# carpet, headliner, door cards, dash plastic, the gauge face (the cluster is drawn on it), a leather wheel.
for o in sw_objs:
    o["look"] = "Wheel"


def split_labels(o, label_of):
    """label_of: face index -> look. Faces with a label move into one new object per look; the rest stay."""
    groups = {}
    for i, lk in label_of.items():
        groups.setdefault(lk, []).append(i)
    for lk, idx in groups.items():
        keep = set(idx)
        dup = o.copy(); dup.data = o.data.copy(); bpy.context.scene.collection.objects.link(dup)
        dup.name = f"CAB_{lk}_{o.name}"; dup["look"] = lk
        delete_faces(dup, [i for i in range(len(dup.data.polygons)) if i not in keep])
    if groups:
        delete_faces(o, list(label_of))


GAUGE_C, GAUGE_N = Vector((0.537, -0.325, 0.852)), Vector((-0.94, 0.0, 0.33)).normalized()
for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o["look"] in ("CabinBlack", "CabinTrim") and not o.name.startswith("SW_")]:
    lab = {}
    for comp, c, s in islands(o):
        cv = Vector(tuple(c))
        if o["look"] == "CabinBlack":
            if (cv - GAUGE_C).length < 0.05 and min(s) < 0.07 and 0.3 < max(s) < 0.45:
                for i in comp: lab[i] = "GaugeFace"
                continue
            if cv.x < 0.05 and cv.z > 0.22 and 0.08 < abs(cv.y) < 0.72 and max(s) < 1.0:
                for i in comp: lab[i] = "Seat"
                continue
    for p in o.data.polygons:
        if p.index in lab:
            continue
        if p.center.z < 0.24 and p.normal.z > 0.6:
            lab[p.index] = "Carpet"
        elif o["look"] == "CabinTrim":
            lab[p.index] = "Headliner" if p.normal.z < -0.5 else "DoorCard"
        else:
            lab[p.index] = "Dash"
    split_labels(o, lab)
    bpy.data.objects.remove(o) if not o.data.polygons else None
print("CABIN LOOKS", sorted({o["look"] for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("CAB_")}))

# ----------------------------------------------------------------------------- inner skins
# The body is single-skinned (doors, roof, floor are one outward-facing sheet) and Roblox culls back faces, so from
# inside you looked straight through the doors. Every body face around the cabin that faces away from it gets a
# reversed copy in interior trim: door card on the sides, headliner on the roof, carpet on the floor.
ENV_LO, ENV_HI = Vector((-1.55, -0.97, 0.10)), Vector((1.05, 0.97, 1.40))
inner = 0
for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o["look"] in ("Paint", "Under", "BlackTrim", "Carbon", "Black")
          and not o.name.startswith(("W", "C", "SW_"))]:
    lab = {}
    for p in o.data.polygons:
        c = p.center
        if all(ENV_LO[i] < c[i] < ENV_HI[i] for i in range(3)) and p.normal.dot((c - CAB_C).normalized()) > 0.25:
            if c.z > 1.12 and p.normal.z > 0.45:
                lab[p.index] = "Headliner"
            elif c.z < 0.45 and p.normal.z < -0.45:
                lab[p.index] = "Carpet"
            else:
                lab[p.index] = "DoorCard"
    groups = {}
    for i, lk in lab.items():
        groups.setdefault(lk, []).append(i)
    for lk, idx in groups.items():
        keep = set(idx)
        dup = o.copy(); dup.data = o.data.copy(); bpy.context.scene.collection.objects.link(dup)
        dup.name = f"CAB_IN{lk}_{o.name}"; dup["look"] = lk
        delete_faces(dup, [i for i in range(len(dup.data.polygons)) if i not in keep])
        bm = bmesh.new(); bm.from_mesh(dup.data); bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
        # pull the copy 1 cm inward so it never fights the skin it lines
        for v in bm.verts:
            v.co -= (v.co - CAB_C).normalized() * 0.01
        bm.to_mesh(dup.data); bm.free()
        inner += len(idx)
print("INNER skin faces", inner)

# ----------------------------------------------------------------------------- seat cushion (driver side)
dg = bpy.context.evaluated_depsgraph_get()
best = None
for x in np.linspace(-0.85, 0.0, 35):
    ok, loc, n, idx, ob, _ = bpy.context.scene.ray_cast(dg, Vector((x, DRIVER_Y, 1.20)), Vector((0, 0, -1)))
    if ok and 0.15 < loc.z < 0.6 and (best is None or loc.z < best[2]):
        best = (x, DRIVER_Y, loc.z)
SEAT = (best[0], best[1], best[2] + 0.03) if best else (-0.30, DRIVER_Y, 0.33)
print("SEAT", np.round(SEAT, 3))

# ----------------------------------------------------------------------------- our number plate (the source has none): JDM size on the boot panel
ok, loc, n, idx, ob, _ = bpy.context.scene.ray_cast(dg, Vector((-3.5, 0.0, 0.56)), Vector((1, 0, 0)))
PLATE_X = (loc.x - 0.012) if ok else -2.28
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
bmesh.ops.scale(bm, vec=(0.008, 0.33, 0.165), verts=bm.verts)
bmesh.ops.translate(bm, vec=(PLATE_X, 0.0, 0.56), verts=bm.verts)
me = bpy.data.meshes.new("R34_Plate"); bm.to_mesh(me); bm.free()
plate = bpy.data.objects.new("R34_Plate", me); bpy.context.scene.collection.objects.link(plate)
plate["look"] = "Plate"
pm = bpy.data.materials.new("Plate"); pm.use_nodes = True; plate.data.materials.append(pm)
print("PLATE x", round(PLATE_X, 3))

# ----------------------------------------------------------------------------- decimate
CABIN_LOOKS = ("CabinBlack", "CabinTrim", "Dash", "Seat", "Carpet", "Headliner", "DoorCard", "GaugeFace")


def ratio_for(o):
    lk = o["look"]
    if o.name.startswith(("WFL_", "WRL_", "CFL_", "CRL_")):
        return {"Tire": 0.4, "Rim": 0.1, "Caliper": 0.1, "Disc": 0.2}.get(lk, 0.3)
    if o.name.startswith("SW_"):
        return 0.4
    if lk in ("Plate", "Glass"):
        return 1.0
    if lk == "Paint":
        return 0.5
    if lk == "Grille":
        return 0.12
    if lk in CABIN_LOOKS:
        return 0.35
    if lk == "Carbon":
        return 0.6
    return 0.4


for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    if not o.data.polygons:
        bpy.data.objects.remove(o); continue
    r = ratio_for(o)
    if r < 1.0:
        # decimating and then re-deriving normals made the paint lumpy and "distorted" next to the Toro 9 (whose shell was
        # never decimated): the full-detail mesh is kept as a reference and its smooth normals go onto the decimated one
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
print("TRIS", tot)
by_look = {}
for o in bpy.context.scene.objects:
    if o.type == "MESH":
        by_look[o["look"]] = by_look.get(o["look"], 0) + sum(len(p.vertices) - 2 for p in o.data.polygons)
print("BY LOOK", sorted(by_look.items(), key=lambda kv: -kv[1]))

# ----------------------------------------------------------------------------- export (Roblox): no bakes, flat looks (CarLooksR34)
if EXPORTING:
    import json
    import carkit as K
    SCALE = 1.65
    X = K.Exporter("R34", SCALE)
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
            joined[(key, lk)] = join(os_, f"R34_{key}_{lk}")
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
            p.name = (lk if lk != "Plate" else "Plate") + ("" if i == 0 else str(i + 1))
        out.setdefault(key, []).extend(pieces)
    for key, objs in out.items():
        print("SET", key, [(p.name, S.tri_count([p])) for p in objs])
    hubF, hubR = HUB_F, HUB_R
    ax = Vector(tuple(SW_AXIS)); up = Vector((0, 0, 1)); up = (up - ax * up.dot(ax)).normalized(); side = up.cross(ax)
    R_sw = Matrix(((ax.x, ax.y, ax.z, 0), (side.x, side.y, side.z, 0), (up.x, up.y, up.z, 0), (0, 0, 0, 1)))
    plates = [o for o in out["Body"] if o["look"] == "Plate"]
    body = [o for o in out["Body"] if o["look"] != "Plate"]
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
        X.fbx(f"R34{nm}.fbx", ch)
        BODY_FILES[nm] = ch
    X.fbx("R34Cabin.fbx", out["Cabin"])
    X.fbx("R34Plate.fbx", plates)
    X.fbx("R34WheelF.fbx", out["WheelF"], pivot=tuple(hubF))
    X.fbx("R34WheelR.fbx", out["WheelR"], pivot=tuple(hubR))
    X.fbx("R34CaliperF.fbx", out["CaliperF"], pivot=tuple(hubF))
    X.fbx("R34CaliperR.fbx", out["CaliperR"], pivot=tuple(hubR))
    X.fbx("R34Steering.fbx", out["Steering"], pivot=tuple(SW_CEN), pre=R_sw)

    def bbox_of(objs, pivot=(0, 0, 0), pre=None):
        pts = []
        M_ = Matrix.Translation((-pivot[0], -pivot[1], -pivot[2]))
        if pre is not None:
            M_ = pre @ M_
        for o in objs:
            for v in o.data.vertices:
                pts.append(M_ @ v.co)
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        return X.r(tuple((lo + hi) / 2))

    r = X.r
    # hip point 0.41 m behind the steering-wheel centre, as on the Toro 9 (the lowest-cushion probe sat people in the back)
    seat = (float(SW_CEN[0]) - 0.41, SEAT[1], SEAT[2])
    hw = 0.89                                    # half body width at the doors (m)
    rig = {
        "scale": SCALE, "stud_m": X.stud,
        "hubs": {"FL": r(tuple(hubF)), "FR": r((hubF.x, -hubF.y, hubF.z)), "RL": r(tuple(hubR)), "RR": r((hubR.x, -hubR.y, hubR.z))},
        "tyre_radius": {"F": round(TYRE_R / X.stud, 4), "R": round(TYRE_R / X.stud, 4)},
        "steering": {"centre": r(tuple(SW_CEN)), "axis": [round(-SW_AXIS[1], 4), round(SW_AXIS[2], 4), round(-SW_AXIS[0], 4)], "rim": round(SW_RIM / X.stud, 4)},
        "eye": r((seat[0] + 0.02, seat[1], seat[2] + 0.74)),
        "seats": {"driver": r(seat), "passenger": r((seat[0], -seat[1], seat[2]))},
        "doors": {"L": r((0.10, hw + 0.12, 0.50)), "R": r((0.10, -hw - 0.12, 0.50))},
        "exits": {"L": r((0.10, hw + 0.60, 0.60)), "R": r((0.10, -hw - 0.60, 0.60))},
        # the cluster sits on the binnacle's own gauge face (0.40 x 0.18 m, tilted 19 deg to the driver); the builder's
        # panel is gs[2] * 1.6 tall. The radio display goes on the DIN face in the centre stack (tilted 27 deg)
        "gauges": {"centre": r(tuple(GAUGE_C + GAUGE_N * 0.004)), "size": [round(0.40 / X.stud, 4), round(0.18 / 1.6 / X.stud, 4)], "tilt": 19},
        "screen": {"centre": r((0.436, 0.020, 0.751)), "size": [round(0.20 / X.stud, 4), round(0.062 / X.stud, 4)], "tilt": 27},
        "headlights": [r((2.05, 0.62, 0.62)), r((2.05, -0.62, 0.62))],
        "taillights": [r((-2.20, 0.66, 0.85)), r((-2.20, -0.66, 0.85))],
        "exhaust": r((-2.30, 0.42, 0.32)),
        "fuelcap": r((-1.40, 0.87, 0.90)),
        "hull": {"min": r((2.25, 0.86, 0.15)), "max": r((-2.28, -0.86, 0.80))},
        "cabin": {"min": r((0.85, 0.70, 0.80)), "max": r((-1.30, -0.70, 1.30))},
        "length_studs": round(LENGTH / X.stud, 3),
        "bbox": {**{k_: bbox_of(v) for k_, v in BODY_FILES.items()}, "Cabin": bbox_of(out["Cabin"]), "Plate": bbox_of(plates),
                 "WheelF": bbox_of(out["WheelF"], tuple(hubF)), "WheelR": bbox_of(out["WheelR"], tuple(hubR)),
                 "CaliperF": bbox_of(out["CaliperF"], tuple(hubF)), "CaliperR": bbox_of(out["CaliperR"], tuple(hubR)),
                 "Steering": bbox_of(out["Steering"], tuple(SW_CEN), R_sw)},
    }
    with open(os.path.join(HERE, "..", "out", "R34Rig.json"), "w") as f:
        json.dump(rig, f, indent=1)
    print("RIG written", json.dumps(rig["bbox"]))

# ----------------------------------------------------------------------------- preview renders
if not EXPORTING and not os.environ.get("SKIP_RENDER"):
    S.studio()
    S.shoot("R34", {
        "front34": ((5.4, -4.2, 1.4), (0.2, 0, 0.55), 55),
        "rear34": ((-5.2, -4.0, 1.5), (-0.3, 0, 0.55), 55),
        "side": ((0.0, 7.5, 0.7), (0.0, 0.0, 0.6), 40),
        "cabin": ((-0.40, 0.60, 1.10), (0.60, -0.40, 0.80), 26),
        "wheelF": ((2.5, 2.2, 0.5), (1.387, 0.72, 0.35), 32),
        "wheelR": ((-2.4, 2.2, 0.5), (-1.294, 0.72, 0.35), 32),
    }, samples=int(os.environ.get("SAMPLES", "16")), size=(1600, 900))
