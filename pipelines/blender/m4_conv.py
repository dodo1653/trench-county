# Strada S (strada_s slot, 2026-10-18): converts the CC-BY G82 coupe base ("BMW M4 G82 Coupe ( Free + High-Detail )" by
# SLBofficial, see rbxfun-assets/CREDITS.md) into our car frame — x forward, +y left, ground z = 0, origin mid-length.
# The source is 1.5M triangles with anonymous materials and no AO, so: rescale/turn, remove badges, split the wheel
# corners, decimate, then (EXPORT=1) give every look its own unwrap, bake AO (and texture colour) and write Roblox parts.
# Run: blender --background --factory-startup --python m4_conv.py   (env: VIEWS, SAMPLES, EXPORT, PAINT)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
import surfkit as S

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "source", "m4_skf", "glb.bin")
EXPORTING = bool(os.environ.get("EXPORT"))
REAL_LENGTH = 4.794            # G82 length (m)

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
print("MIRRORED", len(MIRRORED), MIRRORED[:12])

# ----------------------------------------------------------------------------- our frame: source front is -y; turn so front = +x, scale to the real length
def bounds():
    mn = Vector((1e9, 1e9, 1e9)); mx = -mn
    for o in bpy.context.scene.objects:
        for v in o.data.vertices:
            mn = Vector(map(min, mn, v.co)); mx = Vector(map(max, mx, v.co))
    return mn, mx


mn, mx = bounds()
k = REAL_LENGTH / (mx.y - mn.y)
M = Matrix.Scale(k, 4) @ Matrix.Rotation(math.radians(90), 4, "Z") @ Matrix.Translation((-(mn.x + mx.x) / 2, -(mn.y + mx.y) / 2, -mn.z))
for o in bpy.context.scene.objects:
    o.data.transform(M)
mn, mx = bounds()
LENGTH = mx.x - mn.x
print("SCALE", round(k, 5), "LENGTH", round(LENGTH, 3), "WIDTH", round(mx.y - mn.y, 3), "HEIGHT", round(mx.z - mn.z, 3))

HUB_F, HUB_R = Vector((1.530, 0.790, 0.340)), Vector((-1.323, 0.788, 0.342))
TYRE_R = 0.340
SW_C = Vector((0.376, 0.393, 0.869))           # steering-wheel emblem (left-hand drive)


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


def weld(o, dist=0.000002):     # exact duplicates only: a looser weld fuses panel skins and flips faces
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=dist)
    loose = [v for v in bm.verts if not v.link_faces]          # the source carries stray points that belong to no face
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


# ----------------------------------------------------------------------------- weld everything (the source splits every vertex at every seam)
split_by_material()
for o in bpy.context.scene.objects:
    if o.type == "MESH":
        weld(o)

# ----------------------------------------------------------------------------- badges, logos, roundels out
NEAR = lambda c, p, r: (Vector(tuple(c)) - Vector(p)).length < r
BADGE_SPOTS = [((2.346, 0.228, 0.64), 0.07), ((-2.275, -0.39, 0.945), 0.08)]          # "M4" letters: grille, boot lid
dropped = 0
for o in list(bpy.context.scene.objects):
    if o.type != "MESH":
        continue
    m = mat_of(o)
    if m in ("Material.009", "Material.014"):                                    # roundel whites, M stripes (everywhere)
        dropped += len(o.data.polygons); bpy.data.objects.remove(o); continue
    if m in ("Material.015", "Material.013"):
        kill = []
        for comp, c, s in islands(o):
            if m == "Material.015" and max(s) < 0.04:                               # roundel blue quarters (keep the laser-light blue)
                kill += comp
            elif m == "Material.013" and any(NEAR(c, p, r) for p, r in BADGE_SPOTS):
                kill += comp
        dropped += len(kill); delete_faces(o, kill)
# whatever is left at the badge spots (roundel bases and rings, the grille badge plate, the boot-lid script), any material
SPOTS = [((2.312, 0.0, 0.716), 0.06), ((-2.317, 0.0, 0.944), 0.065), ((2.346, 0.228, 0.64), 0.07), ((-2.272, -0.39, 0.945), 0.11)]
for o in list(bpy.context.scene.objects):
    if o.type != "MESH" or mat_of(o) in ("Material.001", "Material.016", "Material.025"):     # never cut paint or glass
        continue
    kill = [i for comp, c, s in islands(o) if max(s) < 0.16 and any(NEAR(c, p, r) for p, r in SPOTS) for i in comp]
    if kill:
        dropped += len(kill); delete_faces(o, kill)
print("BADGES dropped faces", dropped)

# ----------------------------------------------------------------------------- materials -> our looks
# (look, colour override or None, roughness, metalness, plain look kind)
LOOKS = {
    "Material.001": ("Paint", None), "Material.002": ("GlossBlack", (0.012, 0.012, 0.013)), "Material.003": ("Satin", None),
    "Material.004": ("Under", None), "Material.005": ("CabinBlack", None), "Material.006": ("Accent", None), "Material.007": ("Leather", None),
    "Material.008": ("CabinMetal", None), "Material.010": ("CabinGrey", None), "Material.011": ("GlossBlack", (0.012, 0.012, 0.013)),
    "Material.012": ("BlackTrim", None), "Material.013": ("Chrome", None), "Material.015": ("LaserBlue", None), "Material.016": ("Glass", None),
    "Material.017": ("Carbon", None), "Material.018": ("TailLens", None), "Material.019": ("Plate", None), "Material.020": ("TailRed", None),
    "Material.021": ("LampChrome", None), "Material.022": ("Tail", None), "Material.023": ("TailDark", None), "Material.024": ("Tire", None),
    "Material.025": ("Lens", None), "Material.026": ("Disc", None), "Material.027": ("Cap", (0.02, 0.02, 0.022)), "Material.028": ("Caliper", None),
    "Material.029": ("Grille", None), "Material.030": ("SeatShell", (0.03, 0.03, 0.032)), "Material.031": ("Display", None),
    "Material.032": ("Rim", None), "model_19__0": ("DRL", None), "Material": ("Under", None), "Dots Stroke": ("Frit", None),
}
PAINT = tuple(float(c) for c in os.environ.get("PAINT", "0.80,0.84,0.0").split(","))
for m in bpy.data.materials:
    spec = LOOKS.get(m.name)
    if not spec or not m.use_nodes:
        continue
    b = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if b and spec[1] is not None:
        for l in list(m.node_tree.links):
            if l.to_socket == b.inputs["Base Color"]:
                m.node_tree.links.remove(l)
        b.inputs["Base Color"].default_value = (*spec[1], 1)
for o in bpy.context.scene.objects:
    if o.type == "MESH":
        o["look"] = LOOKS.get(mat_of(o), ("Under",))[0]

# ----------------------------------------------------------------------------- wheel corners: everything inside a wheel's drum goes with that corner
corners = {}
for o in list(bpy.context.scene.objects):
    if o.type != "MESH" or o["look"] in ("Paint", "Glass", "Lens"):
        continue
    for comp, c, s in islands(o):
        for tag, hub in (("FL", HUB_F), ("FR", Vector((HUB_F.x, -HUB_F.y, HUB_F.z))), ("RL", HUB_R), ("RR", Vector((HUB_R.x, -HUB_R.y, HUB_R.z)))):
            d = Vector((c[0], c[1], c[2])) - hub
            if math.hypot(d.x, d.z) < TYRE_R + 0.03 and abs(d.y) < 0.17 and max(s) < 0.75:
                corners.setdefault((tag, o.name), []).extend(comp)
                break
parts = {}
for (tag, oname), idx in corners.items():
    o = bpy.data.objects[oname]
    parts.setdefault((tag, oname), idx)
taken = {}
for oname in {k[1] for k in parts}:
    o = bpy.data.objects[oname]
    # take each corner's faces out in one pass per object (indices shift after every delete)
    tag_faces = {tag: idx for (tag, on), idx in parts.items() if on == oname}
    bm_faces = {i: tag for tag, idx in tag_faces.items() for i in idx}
    for tag in tag_faces:
        dup = o.copy(); dup.data = o.data.copy(); bpy.context.scene.collection.objects.link(dup)
        dup.name = f"W{tag}_{o['look']}"
        delete_faces(dup, [i for i in range(len(dup.data.polygons)) if bm_faces.get(i) != tag])
        taken.setdefault(tag, []).append(dup)
    delete_faces(o, list(bm_faces))
for tag, objs in taken.items():
    print("CORNER", tag, [(x.name, len(x.data.polygons)) for x in objs])
# keep the dark-rim corners as templates: front right (turned to the left side), rear left
for tag in ("FL", "RR"):
    for x in taken.get(tag, []):
        bpy.data.objects.remove(x)
turn = Matrix.Translation((HUB_F.x, 0, 0)) @ Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Translation((-HUB_F.x, 0, 0))
for x in taken.get("FR", []):
    x.data.transform(turn)                       # 180 degrees about the hub's vertical: a right wheel becomes a left one
    x.name = x.name.replace("WFR_", "WFL_")
# the caliper sits in front of / behind the axle; the spin parts go with the hub, the caliper with the upright
for o in bpy.context.scene.objects:
    if o.type == "MESH" and o.name.startswith(("WFL_", "WRL_")) and o["look"] == "Caliper":
        o.name = o.name.replace("WFL_", "CFL_").replace("WRL_", "CRL_")

# ----------------------------------------------------------------------------- windscreen: keep the full-width layer only (the partial
# overlapping layers stack into a white patch)
for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o["look"] == "Glass"]:
    kill = [i for comp, c, s in islands(o) if 0.55 < c[0] < 0.7 and c[2] > 1.0 and 1.15 < s[1] < 1.42 for i in comp]
    # the frit's dot gradient is modelled as ~300 loose glass squares (4-7 cm) over the glasshouse: a checker in any renderer
    kill += [i for comp, c, s in islands(o) if max(s) < 0.1 and c[2] > 0.85 for i in comp]
    if kill:
        delete_faces(o, kill)

# the dotted frit layers (an alpha-textured dot matrix) turn into a checker once decimated: drop them
for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and mat_of(o) == "Dots Stroke"]:
    bpy.data.objects.remove(o)
# the quarter glass has a square hole under every frit dot: close the small holes so the pane is whole again
for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o["look"] == "Glass"]:
    bm = bmesh.new(); bm.from_mesh(o.data)
    edges = [e for e in bm.edges if e.is_boundary]
    n0 = len(bm.faces)
    bmesh.ops.holes_fill(bm, edges=edges, sides=12)
    print("GLASS holes filled", o.name, len(bm.faces) - n0)
    bm.to_mesh(o.data); bm.free()
# the windscreen's dotted frit is one sheet across the whole screen: it reads as a checker pattern in Roblox
for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o["look"] == "BlackTrim"]:
    kill = [i for comp, c, s in islands(o) if 0.5 < c[0] < 0.75 and c[2] > 1.0 and abs(c[1]) < 0.1 and s[1] > 1.2 for i in comp]
    if kill:
        delete_faces(o, kill)

# ----------------------------------------------------------------------------- inside-out parts
# Roblox culls back faces; the source relies on double-sided materials and has parts modelled inside out (the rims,
# lamp internals, grille bars). For every island, rays from sample faces go out along +normal and -normal: the side
# that sees open space is the side people look at. An island whose back sees much more room than its front is flipped.
from mathutils.bvhtree import BVHTree
import random
random.seed(7)


def orient_by_visibility(cap=3.0):
    vs, ps, off = [], [], 0
    for o in bpy.context.scene.objects:
        if o.type != "MESH" or o["look"] in ("Glass", "Lens", "TailLens"):
            continue
        vs += [v.co.copy() for v in o.data.vertices]
        ps += [[off + i for i in p.vertices] for p in o.data.polygons]
        off += len(o.data.vertices)
    tree = BVHTree.FromPolygons(vs, ps)

    def reach(p, d):
        hit = tree.ray_cast(p + d * 2e-4, d, cap)
        return hit[3] if hit[0] is not None else cap

    total = 0
    for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o["look"] not in ("Glass", "Lens", "TailLens")]:
        bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
        seen = set(); flip = []
        for f in bm.faces:
            if f.index in seen:
                continue
            comp = []; st = [f]; seen.add(f.index)
            while st:
                g = st.pop(); comp.append(g)
                for e in g.edges:
                    for h in e.link_faces:
                        if h.index not in seen:
                            seen.add(h.index); st.append(h)
            sample = [g for g in random.sample(comp, min(12, len(comp))) if g.calc_area() > 1e-9]
            if not sample:
                continue
            fwd = sum(reach(g.calc_center_median(), g.normal) for g in sample) / len(sample)
            back = sum(reach(g.calc_center_median(), -g.normal) for g in sample) / len(sample)
            if back > 2.0 * fwd and back - fwd > 0.05:
                flip += comp
        if flip:
            bmesh.ops.reverse_faces(bm, faces=flip); total += len(flip)
            bm.to_mesh(o.data)
        bm.free()
    print("FLIPPED faces", total)


# ----------------------------------------------------------------------------- steering wheel out of the cabin
sw_objs = []
for o in list(bpy.context.scene.objects):
    if o.type != "MESH" or o["look"] in ("Paint", "Glass", "Lens") or o.name.startswith(("WFL_", "WRL_", "CFL_", "CRL_")):
        continue
    take = [i for comp, c, s in islands(o) if (Vector(tuple(c)) - SW_C).length < 0.12 and max(s) < 0.42 for i in comp]
    if take:
        sw_objs.append(take_faces(o, take, "SW_" + o.name))
rim_pts = None
for o in sw_objs:
    for comp, c, s in islands(o):
        if max(s) > 0.30:                                    # the rim
            bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
            pts = np.array([tuple(v.co) for i in comp for v in bm.faces[i].verts]); bm.free()
            rim_pts = pts if rim_pts is None else np.vstack([rim_pts, pts])
if rim_pts is None:
    rim_pts = np.array([tuple(v.co) for o in sw_objs for v in o.data.vertices])
SW_CEN = rim_pts.mean(axis=0)
_w, _V = np.linalg.eigh(np.cov((rim_pts - SW_CEN).T))
SW_AXIS = _V[:, 0] if _V[0, 0] > 0 else -_V[:, 0]
SW_RIM = float(np.percentile(np.linalg.norm((rim_pts - SW_CEN) - np.outer((rim_pts - SW_CEN) @ SW_AXIS, SW_AXIS), axis=1), 98))
print("STEER", np.round(SW_CEN, 3), np.round(SW_AXIS, 3), round(SW_RIM, 3), len(sw_objs))

# ----------------------------------------------------------------------------- seat cushion (driver side)
dg = bpy.context.evaluated_depsgraph_get()
best = None
for x in np.linspace(-0.75, 0.05, 33):
    ok, loc, n, idx, ob, _ = bpy.context.scene.ray_cast(dg, Vector((x, SW_C.y, 1.25)), Vector((0, 0, -1)))
    if ok and 0.15 < loc.z < 0.6 and (best is None or loc.z < best[2]):
        best = (x, SW_C.y, loc.z)
SEAT = (best[0], best[1], best[2] + 0.03) if best else (-0.25, SW_C.y, 0.33)
print("SEAT", np.round(SEAT, 3))

# ----------------------------------------------------------------------------- decimate
CABIN_LOOKS = ("CabinBlack", "Leather", "CabinMetal", "CabinGrey", "Accent", "SeatShell", "Display")
LAMP_LOOKS = ("LampChrome", "TailRed", "TailDark", "Tail", "TailLens", "Lens", "LaserBlue", "DRL")


def ratio_for(o):
    lk = o["look"]
    if o.name.startswith(("WFL_", "WRL_", "CFL_", "CRL_")):
        return 0.5 if lk == "Tire" else 0.22
    if o.name.startswith("SW_"):
        return 0.35
    if lk == "Plate":
        return 1.0
    if lk == "Paint":
        return 0.5
    if lk in CABIN_LOOKS:
        return 0.25
    if lk in LAMP_LOOKS:
        return 0.4
    if lk in ("Glass", "Carbon"):
        return 1.0
    return 0.35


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

if os.environ.get("ORIENT"):          # heuristic fallback, off: it misreads tubes (exhaust tips)
    orient_by_visibility()

# the source was built for double-sided rendering: these looks are partly inside out (rims, kidney slats, honeycomb,
# lamp internals). Roblox culls back faces, so they ship two-sided (a reversed copy; culling means the copies never fight)
TWO_SIDED = ("Rim", "Grille", "LampChrome", "GlossBlack", "Disc")
for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o["look"] in TWO_SIDED]:
    select_only([o])
    if o.data.has_custom_normals:                 # transferred normals don't survive the reversed copy: plain smooth here
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
    bm = bmesh.new(); bm.from_mesh(o.data)
    dup = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])
    bmesh.ops.reverse_faces(bm, faces=[g for g in dup["geom"] if isinstance(g, bmesh.types.BMFace)])
    bm.to_mesh(o.data); bm.free()
tot = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons)
print("TRIS", tot)

# ----------------------------------------------------------------------------- export (Roblox)
MAPDIR = os.path.join(HERE, "..", "out", "m4maps")
TEXTURED = ("Tire", "Disc", "Carbon", "Display")


def join(objs, name):
    select_only(objs)
    if len(objs) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    return o


def unwrap(o):
    """A fresh non-overlapping layout for baking (the source layout is kept for sampling textures)."""
    uvl = o.data.uv_layers
    src = uvl[0].name if len(uvl) else None
    if src is None:
        uvl.new(name="UVMap"); src = "UVMap"
    bake = uvl.new(name="BakeUV")
    uvl.active = bake
    select_only([o])
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004, area_weight=0.0, scale_to_bounds=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    return src


def pin_texture_uvs(mat, src):
    """Texture nodes without a vector input would follow the render UV: tie them to the source layout."""
    nt = mat.node_tree
    for n in list(nt.nodes):
        if n.type == "TEX_IMAGE" and not n.inputs[0].is_linked:
            uv = nt.nodes.new("ShaderNodeUVMap"); uv.uv_map = src
            nt.links.new(uv.outputs[0], n.inputs[0])


def bake(o, kind, size, samples=48):
    mat = o.data.materials[0]
    nt = mat.node_tree
    img = bpy.data.images.new(f"{o.name}_{kind}", size, size, alpha=False)
    if kind == "ao":
        img.colorspace_settings.name = "Non-Color"
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
    for n in nt.nodes:
        n.select = False
    tex.select = True; nt.nodes.active = tex
    o.data.uv_layers["BakeUV"].active = True
    o.data.uv_layers["BakeUV"].active_render = True
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"; sc.cycles.samples = samples
    select_only([o])
    restore = None
    if kind == "ao":
        bpy.ops.object.bake(type="AO", margin=16, use_clear=True)
    else:
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output)
        b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        old = out.inputs["Surface"].links[0].from_socket
        em = nt.nodes.new("ShaderNodeEmission")
        src = b.inputs["Base Color"].links[0].from_socket if b.inputs["Base Color"].is_linked else None
        if src:
            nt.links.new(src, em.inputs["Color"])
        else:
            em.inputs["Color"].default_value = b.inputs["Base Color"].default_value
        nt.links.new(em.outputs[0], out.inputs["Surface"])
        bpy.ops.object.bake(type="EMIT", margin=16, use_clear=True)
        nt.links.new(old, out.inputs["Surface"]); nt.nodes.remove(em)
    nt.nodes.remove(tex)
    px = np.array(img.pixels[:]).reshape(size, size, 4)[..., :3].copy()
    bpy.data.images.remove(img)
    return px


def save_png(px, path):
    size = px.shape[0]
    img = bpy.data.images.new("tmp", size, size, alpha=False)
    full = np.concatenate([np.clip(px, 0, 1), np.ones((size, size, 1))], axis=2)
    img.pixels.foreach_set(full.ravel().astype(np.float32))
    img.filepath_raw = path; img.file_format = "PNG"; img.save()
    bpy.data.images.remove(img)


if EXPORTING:
    import json
    import carkit as K
    os.makedirs(MAPDIR, exist_ok=True)
    S._gpu(bpy.context.scene)
    SCALE = 1.65
    X = K.Exporter("M4", SCALE)
    LIMIT = 19000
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
            # one material per look: make every object in the group use the first one
            m0 = os_[0].data.materials[0]
            for o in os_:
                o.data.materials.clear(); o.data.materials.append(m0)
                while len(o.data.uv_layers) > 1:
                    o.data.uv_layers.remove(o.data.uv_layers[-1])
            joined[(key, lk)] = join(os_, f"M4_{key}_{lk}")
            joined[(key, lk)]["look"] = lk
    MAPS = {}
    for (key, lk), o in joined.items():
        mat = o.data.materials[0]
        b = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        base = [round(c, 4) for c in b.inputs["Base Color"].default_value[:3]] if b else [0.5, 0.5, 0.5]
        info = {"base": base, "rough": round(b.inputs["Roughness"].default_value, 3) if b else 0.5,
                "metal": round(b.inputs["Metallic"].default_value, 3) if b else 0.0, "alpha": round(b.inputs["Alpha"].default_value, 3) if b else 1.0}
        # only true texture maps are used in game (m4looks.mjs KEEP_MAP): every other look ships flat, so it isn't baked
        plain = lk not in ("Tire", "Disc", "Display", "Carbon", "Cap")
        if not plain:
            src = unwrap(o)
            pin_texture_uvs(mat, src)
            n_tri = sum(len(p.vertices) - 2 for p in o.data.polygons)
            size = 2048 if lk == "Paint" else (1024 if n_tri > 4000 else 512)
            ao = bake(o, "ao", size)
            if lk in TEXTURED:
                col = bake(o, "color", size, samples=1)
                px = col * ao
                info["textured"] = True
            else:
                px = ao
            path = os.path.join(MAPDIR, f"{key}_{lk}_color.png")
            save_png(px, path)
            info["color"] = path
            # keep only the bake layout
            uvl = o.data.uv_layers
            for u in [u for u in uvl if u.name != "BakeUV"]:
                uvl.remove(u)
            uvl[0].name = "UVMap"
        MAPS[f"{key}/{lk}"] = info
        print("LOOK", key, lk, "plain" if plain else "baked")
    with open(os.path.join(MAPDIR, "looks.json"), "w") as f:
        json.dump(MAPS, f, indent=1)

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
            p.name = f"M4_{lk}" + ("" if i == 0 else str(i + 1))
        out.setdefault(key, []).extend(pieces)
    for key, objs in out.items():
        print("SET", key, [(p.name, S.tri_count([p])) for p in objs])
    hubF, hubR = HUB_F, HUB_R
    ax = Vector(tuple(SW_AXIS)); up = Vector((0, 0, 1)); up = (up - ax * up.dot(ax)).normalized(); side = up.cross(ax)
    R_sw = Matrix(((ax.x, ax.y, ax.z, 0), (side.x, side.y, side.z, 0), (up.x, up.y, up.z, 0), (0, 0, 0, 1)))
    plates = [o for o in out["Body"] if o["look"] == "Plate"]
    body = [o for o in out["Body"] if o["look"] != "Plate"]
    # the upload API refuses files over ~8 MB: the shell goes up in chunks of at most 75k triangles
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
        X.fbx(f"M4{nm}.fbx", ch)
        BODY_FILES[nm] = ch
    X.fbx("M4Cabin.fbx", out["Cabin"])
    X.fbx("M4Plate.fbx", plates)
    X.fbx("M4WheelF.fbx", out["WheelF"], pivot=tuple(hubF))
    X.fbx("M4WheelR.fbx", out["WheelR"], pivot=tuple(hubR))
    X.fbx("M4CaliperF.fbx", out["CaliperF"], pivot=tuple(hubF))
    X.fbx("M4CaliperR.fbx", out["CaliperR"], pivot=tuple(hubR))
    X.fbx("M4Steering.fbx", out["Steering"], pivot=tuple(SW_CEN), pre=R_sw)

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
    rig = {
        "scale": SCALE, "stud_m": X.stud,
        "hubs": {"FL": r(tuple(hubF)), "FR": r((hubF.x, -hubF.y, hubF.z)), "RL": r(tuple(hubR)), "RR": r((hubR.x, -hubR.y, hubR.z))},
        "tyre_radius": {"F": round(TYRE_R / X.stud, 4), "R": round(TYRE_R / X.stud, 4)},
        "steering": {"centre": r(tuple(SW_CEN)), "axis": [round(-SW_AXIS[1], 4), round(SW_AXIS[2], 4), round(-SW_AXIS[0], 4)], "rim": round(SW_RIM / X.stud, 4)},
        "eye": r((seat[0] + 0.02, seat[1], seat[2] + 0.74)),
        "seats": {"driver": r(seat), "passenger": r((seat[0], -seat[1], seat[2]))},
        "doors": {"L": r((0.05, 1.12, 0.50)), "R": r((0.05, -1.12, 0.50))},
        "exits": {"L": r((0.05, 1.60, 0.60)), "R": r((0.05, -1.60, 0.60))},
        "gauges": {"centre": r((0.62, SW_C.y, 0.93)), "size": [round(0.30 / X.stud, 4), round(0.10 / X.stud, 4)]},
        "screen": {"centre": r((0.62, 0.02, 0.90)), "size": [round(0.26 / X.stud, 4), round(0.10 / X.stud, 4)]},
        "headlights": [r((2.02, 0.65, 0.68)), r((2.02, -0.65, 0.68))],
        "taillights": [r((-2.22, 0.62, 0.86)), r((-2.22, -0.62, 0.86))],
        "exhaust": r((-2.32, -0.50, 0.30)),
        "fuelcap": r((-1.45, -0.89, 0.92)),
        "hull": {"min": r((2.25, 0.88, 0.15)), "max": r((-2.30, -0.88, 0.80))},
        "cabin": {"min": r((0.80, 0.70, 0.82)), "max": r((-1.20, -0.70, 1.30))},
        "length_studs": round(LENGTH / X.stud, 3),
        "bbox": {**{k: bbox_of(v) for k, v in BODY_FILES.items()}, "Cabin": bbox_of(out["Cabin"]), "Plate": bbox_of(plates),
                 "WheelF": bbox_of(out["WheelF"], tuple(hubF)), "WheelR": bbox_of(out["WheelR"], tuple(hubR)),
                 "CaliperF": bbox_of(out["CaliperF"], tuple(hubF)), "CaliperR": bbox_of(out["CaliperR"], tuple(hubR)),
                 "Steering": bbox_of(out["Steering"], tuple(SW_CEN), R_sw)},
    }
    with open(os.path.join(HERE, "..", "out", "M4Rig.json"), "w") as f:
        json.dump(rig, f, indent=1)
    print("RIG written", json.dumps(rig["bbox"]))

# ----------------------------------------------------------------------------- preview renders
if not EXPORTING and not os.environ.get("SKIP_RENDER"):
    S.studio()
    S.shoot("M4", {
        "front34": ((5.6, -4.4, 1.4), (0.2, 0, 0.6), 55),
        "rear34": ((-5.4, -4.2, 1.5), (-0.3, 0, 0.6), 55),
        "front": ((6.5, 0.0, 1.0), (0.0, 0, 0.6), 50),
        "rear": ((-6.5, 0.0, 1.1), (0.0, 0, 0.6), 50),
        "cabin": ((-0.40, -1.10, 1.20), (0.50, 0.30, 0.80), 24),
        "side": ((0.0, 7.5, 0.7), (0.0, 0.0, 0.6), 40),
        "grille": ((3.7, 0.9, 0.95), (2.3, 0.05, 0.62), 32),
        "boot": ((-3.9, -1.0, 1.25), (-2.25, -0.25, 0.9), 32),
        "wheelF": ((2.7, 2.3, 0.55), (1.53, 0.79, 0.34), 32),
        "wheelR": ((-2.5, 2.3, 0.55), (-1.323, 0.79, 0.34), 32),
        "close": ((1.40, 1.85, 1.35), (0.40, 0.75, 1.0), 40),
    }, samples=int(os.environ.get("SAMPLES", "24")), size=(1600, 900))
