# Toro 9 (toro_v12 slot): converts the CC-BY 992 Turbo S base ("Porsche 911 with interior" by n.brizitskaya,
# see rbxfun-assets/CREDITS.md) into our car frame — x forward, +y left, ground z = 0, origin mid-length.
# Steps: import, close the open door, flatten the hierarchy, remove every logo / lettering / plate texture, split
# the four wheel corners, repaint, then (EXPORT=1) bake per-material maps and write Roblox FBX parts + rig JSON.
# Run: blender --background --factory-startup --python p911_conv.py   (env: VIEWS, SAMPLES, EXPORT, PAINT)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
import surfkit as S

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "source", "p911_skf", "glb.bin")
EXPORTING = bool(os.environ.get("EXPORT"))

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bpy.ops.import_scene.gltf(filepath=SRC)

# ----------------------------------------------------------------------------- close door 2 (the source poses it open)
d1, d2 = bpy.data.objects["door_1"], bpy.data.objects["door_2"]
d2.location = d1.location.copy()
d2.rotation_mode = d1.rotation_mode
d2.rotation_quaternion = d1.rotation_quaternion.copy()
d2.rotation_euler = d1.rotation_euler.copy()
d2.scale = d1.scale.copy()
bpy.context.view_layer.update()

# ----------------------------------------------------------------------------- flatten: world-space meshes, no parents
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
for o in meshes:
    mw = o.matrix_world.copy()
    o.parent = None
    o.data = o.data.copy()
    o.data.transform(mw)
    o.matrix_world = Matrix.Identity(4)
for o in list(bpy.context.scene.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o)

# ----------------------------------------------------------------------------- our frame: x forward, ground at 0, centred on length
mn = Vector((1e9, 1e9, 1e9)); mx = -mn
for o in bpy.context.scene.objects:
    for v in o.data.vertices:
        mn = Vector(map(min, mn, v.co)); mx = Vector(map(max, mx, v.co))
shift = Matrix.Translation((-(mn.x + mx.x) / 2, 0.0, -mn.z))
for o in bpy.context.scene.objects:
    o.data.transform(shift)
LENGTH = mx.x - mn.x
print("LENGTH", round(LENGTH, 3), "WIDTH", round(mx.y - mn.y, 3), "HEIGHT", round(mx.z - mn.z, 3))

# ----------------------------------------------------------------------------- remove every badge, lettering and plate print
DROP = ("logo_", "steering_wheel_signs")      # the plate stays: the game prints the owner's name on it
IMPRINT = []          # where badges sat: the source AO maps carry their contact shadows, cleaned after baking
for o in list(bpy.context.scene.objects):
    if o.name.startswith(DROP):
        IMPRINT += [tuple(v.co) for v in o.data.vertices]
        bpy.data.objects.remove(o)


def drop_islands(name, keep_fn):
    """Delete connected pieces of a mesh whose (centroid, size) fail keep_fn — lettering welded into trim meshes."""
    o = bpy.data.objects.get(name)
    if not o:
        return 0
    bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table()
    seen, kill = set(), []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack, comp = [v], []
        seen.add(v.index)
        while stack:
            a = stack.pop(); comp.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b.index not in seen:
                    seen.add(b.index); stack.append(b)
        c = sum((q.co for q in comp), Vector()) / len(comp)
        size = Vector((max(q.co[i] for q in comp) - min(q.co[i] for q in comp) for i in range(3)))
        if not keep_fn(c, size):
            kill += comp
            IMPRINT.extend(tuple(q.co) for q in comp)
    bmesh.ops.delete(bm, geom=kill, context="VERTS")
    bm.to_mesh(o.data); bm.free()
    return len(kill)


# chrome "PORSCHE" letters under the light bar, model script on the bumper
print("DROP letters", drop_islands("metal_parts_rim_chrome_0", lambda c, s: not (c.x < -2.1 and 0.68 < c.z < 0.76 and abs(c.y) < 0.5)))
def fill_letter_holes(name, region):
    """The black tail band has letter-shaped holes where the chrome lettering sat: close every small boundary loop."""
    o = bpy.data.objects.get(name)
    bm = bmesh.new(); bm.from_mesh(o.data)
    bnd = [e for e in bm.edges if e.is_boundary and all(region(v.co) for v in e.verts)]
    left, loops = set(bnd), []
    while left:
        e = left.pop(); loop = {e}; stack = [e]
        while stack:
            a = stack.pop()
            for v in a.verts:
                for b in v.link_edges:
                    if b in left:
                        left.discard(b); loop.add(b); stack.append(b)
        loops.append(loop)
    small = [l for l in loops if max(v.co.y for e in l for v in e.verts) - min(v.co.y for e in l for v in e.verts) < 0.07]
    n = 0
    for l in small:
        res = bmesh.ops.holes_fill(bm, edges=list(l), sides=0)
        n += len(res["faces"])
    bm.normal_update()
    bm.to_mesh(o.data); bm.free()
    return len(small), n


def flatten_zone(name, region):
    """Cut the faces in a zone (sunk lettering) out of a mesh and close the opening with one smooth fill."""
    o = bpy.data.objects.get(name)
    bm = bmesh.new(); bm.from_mesh(o.data)
    kill = [f for f in bm.faces if region(f.calc_center_median())]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bnd = [e for e in bm.edges if e.is_boundary and any(region(v.co) or True for v in e.verts)]
    # only the new opening: boundary edges whose verts sit on the zone's edge
    near = [e for e in bnd if all(abs(v.co.y) < 0.40 and 0.740 < v.co.z < 0.772 and v.co.x < -2.1 for v in e.verts)]
    res = bmesh.ops.holes_fill(bm, edges=near, sides=0)
    bmesh.ops.triangulate(bm, faces=res["faces"], quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.normal_update()
    bm.to_mesh(o.data); bm.free()
    return len(kill), len(res["faces"])


def cover_strip(y0, y1, z0, z1, mat_name, name, lift=0.0015):
    """A clean strip laid over the tail band (shape taken from the band itself by ray casts) — hides the sunk lettering."""
    dg = bpy.context.evaluated_depsgraph_get(); sc = bpy.context.scene
    ys = np.linspace(y0, y1, 75); zs = np.linspace(z0, z1, 6)
    surf = []
    for y in ys:
        col = []
        for z in zs:
            ok, loc, n, idx, ob, mat = sc.ray_cast(dg, Vector((-3.0, y, z)), Vector((1, 0, 0)))
            col.append(loc.x if ok else None)
        good = [c for c in col if c is not None]
        surf.append((float(np.median(good)) if good else np.nan, min(good) if good else np.nan))
    med = np.array([s[0] for s in surf]); outer = np.array([s[1] for s in surf])
    ok_ = ~np.isnan(med)
    # the band is a smooth curve across the car: fit it, then sit the strip just proud of the highest letter
    poly = np.polyfit(ys[ok_], med[ok_], 4)
    base = np.polyval(poly, ys)
    proud = float(np.nanmax(base - outer))
    surf = base - max(proud, 0.0)
    mb = S.MeshBuilder()
    ids = [[mb.add_vert((float(surf[i]) - lift, float(y), float(z)), (-1, 0, 0)) for z in zs] for i, y in enumerate(ys)]
    for i in range(len(ys) - 1):
        for k in range(len(zs) - 1):
            mb.add_face((ids[i][k], ids[i + 1][k], ids[i + 1][k + 1], ids[i][k + 1]))
    mb.orient_by_normals()
    o = mb.to_object(name, bpy.data.materials[mat_name])
    return o


_strip = cover_strip(-0.392, 0.392, 0.745, 0.7675, "bl_pl__GL_int_ext", "glossy_plastic_bandcover")
IMPRINT.extend((v.co.x - dx, v.co.y, v.co.z - dz) for v in _strip.data.vertices for dz in (0.0, 0.02, 0.04, 0.055) for dx in (0.0, 0.04, 0.08, 0.12))   # the sunk band letters shadowed the paint below
print("DROP script", drop_islands("body_circles_body_main_0", lambda c, s: not (c.x < -2.1 and abs(c.y + 0.395) < 0.06 and abs(c.z - 0.483) < 0.04)))

# ----------------------------------------------------------------------------- paint
PAINT = tuple(float(c) for c in os.environ.get("PAINT", "0.86,0.52,0.006").split(","))
body = bpy.data.materials.get("body_main")
if body:
    bsdf = next(n for n in body.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    for l in list(body.node_tree.links):
        if l.to_socket == bsdf.inputs["Base Color"]:
            body.node_tree.links.remove(l)
    bsdf.inputs["Base Color"].default_value = (*PAINT, 1)
    try:
        bsdf.inputs["Coat Weight"].default_value = 1.0
        bsdf.inputs["Coat Roughness"].default_value = 0.03
    except KeyError:
        pass

# ----------------------------------------------------------------------------- wheel corners: split the shared wheel meshes by position
WHEEL_OBJS = ("wheel_rim", "AO_tire", "discs", "brakes")


def split_loose(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.mesh.separate(type="LOOSE")
    return [x for x in bpy.context.selected_objects]


corners = {}
for o in list(bpy.context.scene.objects):
    if not o.name.startswith(WHEEL_OBJS):
        continue
    for part in split_loose(o):
        c = sum((v.co for v in part.data.vertices), Vector()) / max(len(part.data.vertices), 1)
        key = ("F" if c.x > 0 else "R") + ("L" if c.y > 0 else "R")
        corners.setdefault(key, []).append(part)
# hub centres from the tyres
HUBS = {}
for key, parts in corners.items():
    ty = [p for p in parts if p.name.startswith("AO_tire")]
    pts = [v.co for p in ty for v in p.data.vertices]
    lo = Vector(map(min, *pts)) if False else Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    HUBS[key] = ((lo + hi) / 2, (hi.z - lo.z) / 2, hi.y - lo.y)
    print("HUB", key, [round(v, 4) for v in HUBS[key][0]], "R", round(HUBS[key][1], 4), "W", round(HUBS[key][2], 4))
# join each corner's parts by material family
for key, parts in corners.items():
    fam = {}
    for p in parts:
        base = p.name.split("_0")[0]
        fam.setdefault(base, []).append(p)
    for base, ps in fam.items():
        bpy.ops.object.select_all(action="DESELECT")
        for p in ps:
            p.select_set(True)
        bpy.context.view_layer.objects.active = ps[0]
        if len(ps) > 1:
            bpy.ops.object.join()
        bpy.context.view_layer.objects.active.name = f"W{key}_{base}"

tot = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons)
print("TRIS", tot)

# ----------------------------------------------------------------------------- export (Roblox)
# Looks: every source material becomes one look (MeshParts are binned per look under the triangle limit). Textured
# materials get baked SurfaceAppearance maps on the UV their AO lives on: colour x AO, roughness, metalness, normal.
LOOK = {
    "body_main": "Paint", "bl_pl_M_ext": "TrimExt", "bl_pl_M_int": "TrimInt", "bl_pl__GL_int_ext": "Gloss",
    "black_metal": "BlackMetal", "chrom_int": "ChromeInt", "rim_chrome": "Chrome", "rim_black": "RimBlack", "tires": "Tire",
    "Discs": "Disc", "brakes": "Brakes", "pl_leather_int": "LeatherTrim", "leather_int": "Leather", "leather_perforated": "LeatherPerf",
    "leather_seam": "Seam", "upholstery": "Upholstery", "rug_interior": "Carpet", "belts": "Belts", "carbon_int": "CarbonInt",
    "dynamics": "Speaker", "reisin": "Seal", "invisible_all": "Under", "pipes_chrom": "Exhaust", "windows": "Glass",
    "windows_edge": "GlassEdge", "windows_dots": "Frit", "lights": "Lens", "red_light_main": "Tail", "reflectors": "Reflector",
    "headlights_pattern": "LampPattern", "headlights_plastic_ring": "LampRing", "hedlights_grid": "LampGrid",
    "interior_grid": "Grid", "monitor": "Screen", "Mirror": "Mirror", "Material": "Under", "Dots Stroke": "Frit", "number_plate1": "Plate",
}
# interior-only meshes get thinned (they are seen from close up only when seated, where Roblox shows full detail anyway)
DECIMATE = {"plastic_all": 0.40, "leather_all": 0.55, "plast_leather_all": 0.50, "black_metal_all": 0.50, "chrome_int": 0.60,
            "upholstery_all": 0.70, "rugs_all": 0.70, "WFL_discs": 0.5, "WRL_discs": 0.5, "WFL_brakes": 0.6, "WRL_brakes": 0.6}
MAPDIR = os.path.join(HERE, "..", "out", "t9maps")


def select_only(objs, active=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or (objs[0] if objs else None)


def split_by_material():
    for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and len(o.data.materials) > 1]:
        select_only([o])
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.separate(type="MATERIAL")
        bpy.ops.object.mode_set(mode="OBJECT")


def extract_near(centre, radius, names_prefix, new_name):
    """Move every connected piece lying fully inside a sphere into a new object (the steering wheel out of the cabin)."""
    out = []
    for o in [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith(names_prefix)]:
        bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table()
        seen, take = set(), set()
        for v in bm.verts:
            if v.index in seen:
                continue
            stack, comp = [v], []
            seen.add(v.index)
            while stack:
                a = stack.pop(); comp.append(a)
                for e in a.link_edges:
                    b = e.other_vert(a)
                    if b.index not in seen:
                        seen.add(b.index); stack.append(b)
            if all((q.co - centre).length < radius for q in comp):
                take.update(q.index for q in comp)
        bm.free()
        if not take:
            continue
        dup = o.copy(); dup.data = o.data.copy(); bpy.context.scene.collection.objects.link(dup)
        for ob, keep_taken in ((dup, True), (o, False)):
            bm = bmesh.new(); bm.from_mesh(ob.data); bm.verts.ensure_lookup_table()
            kill = [v for v in bm.verts if (v.index in take) != keep_taken]
            bmesh.ops.delete(bm, geom=kill, context="VERTS")
            bm.to_mesh(ob.data); bm.free()
        dup.name = new_name + "_" + o.name
        out.append(dup)
    return out


def ao_uv_of(mat):
    """The UV map the material's occlusion texture uses (its unique, non-overlapping layout)."""
    nt = mat.node_tree
    for n in nt.nodes:
        if n.type == "GROUP":
            sock = n.inputs.get("Occlusion")
            if sock and sock.is_linked:
                sep = sock.links[0].from_node
                img = sep.inputs[0].links[0].from_node if sep.inputs[0].is_linked else None
                if img and img.inputs[0].is_linked and img.inputs[0].links[0].from_node.type == "UVMAP":
                    return img.inputs[0].links[0].from_node.uv_map, img
                return None, img
    return None, None


def principled(mat):
    return next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def emit_from(mat, socket_name, ao_img=None, gray=False):
    """Route a BSDF input (and optionally x AO) to an emission shader for baking; returns a restore function."""
    nt = mat.node_tree
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output)
    bsdf = principled(mat)
    old = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].is_linked else None
    em = nt.nodes.new("ShaderNodeEmission"); em.inputs["Strength"].default_value = 1.0
    sock = bsdf.inputs[socket_name]
    src = sock.links[0].from_socket if sock.is_linked else None
    made = [em]
    if gray:
        comb = nt.nodes.new("ShaderNodeCombineColor"); made.append(comb)
        for k in range(3):
            if src:
                nt.links.new(src, comb.inputs[k])
            else:
                comb.inputs[k].default_value = sock.default_value
        col = comb.outputs[0]
    else:
        if src:
            col = src
        else:
            rgb = nt.nodes.new("ShaderNodeRGB"); made.append(rgb)
            rgb.outputs[0].default_value = sock.default_value
            col = rgb.outputs[0]
    if ao_img is not None:
        sep = nt.nodes.new("ShaderNodeSeparateColor"); made.append(sep)
        nt.links.new(ao_img.outputs[0], sep.inputs[0])
        mul = nt.nodes.new("ShaderNodeMix"); made.append(mul)
        mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1.0
        nt.links.new(col, mul.inputs[6])
        ao3 = nt.nodes.new("ShaderNodeCombineColor"); made.append(ao3)
        for k in range(3):
            nt.links.new(sep.outputs[0], ao3.inputs[k])
        nt.links.new(ao3.outputs[0], mul.inputs[7])
        col = mul.outputs[2]
    nt.links.new(col, em.inputs["Color"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])

    def restore():
        if old:
            nt.links.new(old, out.inputs["Surface"])
        for n in made:
            nt.nodes.remove(n)
    return restore


def has_normal_map(mat):
    return any(n.type == "NORMAL_MAP" for n in mat.node_tree.nodes)


def box_blur(a, r):
    """Separable box blur (edge-clamped) over the first two axes."""
    k = 2 * r + 1
    for ax in (0, 1):
        pad = [(0, 0)] * a.ndim; pad[ax] = (r + 1, r)
        c = np.cumsum(np.pad(a, pad, mode="edge"), axis=ax)
        hi = np.take(c, range(k, c.shape[ax]), axis=ax); lo = np.take(c, range(0, c.shape[ax] - k), axis=ax)
        a = (hi - lo) / k
    return a


def inpaint(px, mask, rounds=4):
    """Fill masked texels from their unmasked surroundings on the same UV islands (normalised blur, widening each round)."""
    mask, filled = mask
    out = px.copy()
    known = (filled & ~mask).astype(float)[..., None]
    for r in (6, 12, 24, 48)[:rounds]:
        num = box_blur(out * known, r); den = box_blur(known, r)
        fill = num / np.maximum(den, 1e-6)
        out = np.where(mask[..., None], fill, out)
    return out


def inpaint_bright(px, mask, reach=14):
    """Paint AO: fill imprints from the brightest nearby texels on the island (letter shadows must not bleed back in)."""
    m, filled = mask
    known = filled & ~m
    val = np.where(known[..., None], px, 0.0)
    for k in range(200):                                   # spread until the whole masked area has a value
        val = np.maximum.reduce([val, np.roll(val, 1, 0), np.roll(val, -1, 0), np.roll(val, 1, 1), np.roll(val, -1, 1)])
        if k >= reach and not np.any(m & (val.max(2) <= 0)):
            break
    val = box_blur(val, 3)
    return np.where(m[..., None], np.maximum(val, px), px)


# whole zones that carried lettering (x, y, z ranges): the rear panel between the plate and the light-bar band
ZONES = {"Paint": [((-2.40, -2.05), (-0.45, 0.45), (0.585, 0.765))]}


def imprint_mask(look, objs, mat, size):
    """Texels whose surface lies within 2.5 cm of where a badge sat, or inside a lettering zone (world-position bake)."""
    if not IMPRINT:
        return None
    from mathutils.kdtree import KDTree
    pts = IMPRINT[::2]
    kd = KDTree(len(pts))
    for i, q in enumerate(pts):
        kd.insert(q, i)
    kd.balance()
    near = any(kd.find(o.matrix_world @ o.data.vertices[i].co)[2] < 0.03 for o in objs for i in range(0, len(o.data.vertices), 7))
    if not near and look not in ZONES:
        return None
    nt = mat.node_tree
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output)
    old = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].is_linked else None
    geo = nt.nodes.new("ShaderNodeNewGeometry"); em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(geo.outputs["Position"], em.inputs["Color"]); nt.links.new(em.outputs[0], out.inputs["Surface"])
    img = bpy.data.images.new(f"{look}_pos", size, size, alpha=True, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
    for n in nt.nodes:
        n.select = False
    tex.select = True; nt.nodes.active = tex
    select_only(objs)
    bpy.ops.object.bake(type="EMIT", margin=0, use_clear=True)
    if old:
        nt.links.new(old, out.inputs["Surface"])
    for n in (geo, em, tex):
        nt.nodes.remove(n)
    P = np.array(img.pixels[:]).reshape(size, size, 4)
    bpy.data.images.remove(img)
    filled = P[..., 3] > 0.5
    mask = np.zeros((size, size), bool)
    ys, xs = np.nonzero(filled)
    for y, x in zip(ys, xs):
        if kd.find(tuple(P[y, x, :3]))[2] < 0.025:
            mask[y, x] = True
    for (x0, x1), (y0, y1), (z0, z1) in ZONES.get(look, []):
        Q = P[..., :3]
        mask |= filled & (Q[..., 0] > x0) & (Q[..., 0] < x1) & (Q[..., 1] > y0) & (Q[..., 1] < y1) & (Q[..., 2] > z0) & (Q[..., 2] < z1)
    # grow a little so blurred shadow edges go too
    m = mask.copy()
    for dy in (-2, -1, 0, 1, 2):
        for dx in (-2, -1, 0, 1, 2):
            m |= np.roll(np.roll(mask, dy, 0), dx, 1)
    m &= filled
    print("IMPRINT", look, int(m.sum()), "texels")
    return (m, filled) if m.any() else None


def bake_look(look, objs, mat, size=1024):
    """Bake colour x AO, roughness, metalness (+ normal) for one look onto its AO UV; returns {kind: path or const}."""
    uvname, ao_img = ao_uv_of(mat)
    for o in objs:
        uvl = o.data.uv_layers
        target = uvl.get(uvname) if uvname else uvl[0]
        if target is None:
            target = uvl[0]
        uvl.active = target
        target.active_render = True
        # some layouts sit wholly in another UDIM tile (u 1..2): move them into 0..1 or the bake writes nothing
        n = len(target.data)
        if n:
            co = np.empty(n * 2, dtype=np.float32); target.data.foreach_get("uv", co)
            co = co.reshape(n, 2)
            off = np.floor(co.min(axis=0) + 1e-4)
            if np.all(co.max(axis=0) - off <= 1.0 + 1e-4) and np.any(off != 0):
                co -= off
                target.data.foreach_set("uv", co.ravel())
                print("UV tile shift", o.name, target.name, off.tolist())
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 1
    sc.render.bake.margin = 8
    res = {}
    nt = mat.node_tree
    kinds = [("color", "Base Color", False, "EMIT"), ("rough", "Roughness", True, "EMIT"), ("metal", "Metallic", True, "EMIT")]
    if has_normal_map(mat):
        kinds.append(("normal", None, False, "NORMAL"))
    os.makedirs(MAPDIR, exist_ok=True)
    bsdf = principled(mat)
    keep_base = tuple(bsdf.inputs["Base Color"].default_value)
    if look == "Paint":
        bsdf.inputs["Base Color"].default_value = (1, 1, 1, 1)      # paint map = AO only; the game tints it (SurfaceAppearance.Color)
    mask = imprint_mask(look, objs, mat, size)
    for kind, sock, gray, btype in kinds:
        img = bpy.data.images.new(f"{look}_{kind}", size, size, alpha=False, float_buffer=False)
        if kind == "normal":
            img.colorspace_settings.name = "Non-Color"
        elif kind != "color":
            img.colorspace_settings.name = "Non-Color"
        tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
        for n in nt.nodes:
            n.select = False
        tex.select = True; nt.nodes.active = tex
        restore = emit_from(mat, sock, ao_img if kind == "color" else None, gray) if btype == "EMIT" else (lambda: None)
        select_only(objs)
        if btype == "NORMAL":
            bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", margin=8, use_clear=True)
        else:
            bpy.ops.object.bake(type="EMIT", margin=8, use_clear=True)
        restore()
        nt.nodes.remove(tex)
        px = np.array(img.pixels[:]).reshape(size, size, 4)[..., :3]
        if mask is not None:
            px = inpaint_bright(px, mask) if (look == "Paint" and kind == "color") else inpaint(px, mask)
            full = np.concatenate([px, np.ones((size, size, 1))], axis=2)
            img.pixels.foreach_set(full.ravel().astype(np.float32))
        if kind in ("rough", "metal") and float(px.std()) < 0.02:
            res[kind] = round(float(px.mean()), 3)            # flat: use a stock constant map in Roblox
        else:
            path = os.path.join(MAPDIR, f"{look}_{kind}.png")
            img.filepath_raw = path; img.file_format = "PNG"; img.save()
            res[kind] = path
        bpy.data.images.remove(img)
    bsdf.inputs["Base Color"].default_value = keep_base
    # every object now carries only the baked UV (renamed UVMap) so the FBX has one UV set
    for o in objs:
        uvl = o.data.uv_layers
        keep = uvl.active.name
        for u in [u for u in uvl if u.name != keep]:
            uvl.remove(u)
        uvl[0].name = "UVMap"
    return res


if EXPORTING:
    import json
    import carkit as K
    SCALE = 1.65
    X = K.Exporter("T9", SCALE)
    LIMIT = 19000
    # drop the right-hand wheel corners (the builder mirrors the left ones)
    for o in list(bpy.context.scene.objects):
        if o.name.startswith(("WFR_", "WRR_")):
            bpy.data.objects.remove(o)
    split_by_material()
    # steering wheel out of the cabin meshes
    SW_C = Vector((0.228, 0.34, 0.775))
    sw_objs = extract_near(SW_C, 0.215, ("plastic_all", "leather_all", "plast_leather_all", "chrome_int", "black_metal_all",
                                         "carbon_all", "glossy_plastic", "leather_door", "reisin_all"), "SW")
    rim = [v.co for o in sw_objs if "leather" in o.name and "plast" not in o.name for v in o.data.vertices]
    P_ = np.array([tuple(v) for v in rim]) if rim else np.array([tuple(v.co) for o in sw_objs for v in o.data.vertices])
    cen = P_.mean(axis=0)
    w, V = np.linalg.eigh(np.cov((P_ - cen).T))
    axis = V[:, 0]
    if axis[0] < 0:
        axis = -axis                                       # along the column, into the dash
    rimR = float(np.percentile(np.linalg.norm((P_ - cen) - np.outer((P_ - cen) @ axis, axis), axis=1), 98))
    print("STEER centre", np.round(cen, 4), "axis", np.round(axis, 4), "rim r", round(rimR, 4), "parts", [o.name for o in sw_objs])
    # local steering frame: column axis -> +x (Roblox -Z), up stays up
    ax = Vector(tuple(axis)); up = Vector((0, 0, 1)); up = (up - ax * up.dot(ax)).normalized(); side = up.cross(ax)
    R_sw = Matrix(((ax.x, ax.y, ax.z, 0), (side.x, side.y, side.z, 0), (up.x, up.y, up.z, 0), (0, 0, 0, 1)))   # world -> local
    # decimate the heavy interior meshes
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH":
            continue
        r = next((v for k, v in DECIMATE.items() if o.name.startswith(k)), None)
        if r:
            m = o.modifiers.new("dec", "DECIMATE"); m.ratio = r; m.use_collapse_triangulate = True
            select_only([o]); bpy.ops.object.modifier_apply(modifier="dec")
    # sets
    sets = {"Body": [], "WheelF": [], "WheelR": [], "CaliperF": [], "CaliperR": [], "Steering": []}
    for o in bpy.context.scene.objects:
        if o.type != "MESH" or not o.data.polygons:
            continue
        n = o.name
        key = ("Steering" if n.startswith("SW_") else "CaliperF" if n.startswith("WFL_brakes") else "CaliperR" if n.startswith("WRL_brakes")
               else "WheelF" if n.startswith("WFL_") else "WheelR" if n.startswith("WRL_") else "Body")
        sets[key].append(o)
    # bake every textured look once (all its objects across sets share one map)
    by_mat = {}
    for objs in sets.values():
        for o in objs:
            by_mat.setdefault(o.data.materials[0].name, []).append(o)
    MAPS = {}
    for mname, objs in by_mat.items():
        mat = bpy.data.materials[mname]
        look = LOOK.get(mname, "Under")
        textured = any(n.type == "TEX_IMAGE" for n in mat.node_tree.nodes)
        b = principled(mat)
        info = {"look": look, "base": [round(c, 4) for c in b.inputs["Base Color"].default_value[:3]],
                "rough": round(b.inputs["Roughness"].default_value, 3), "metal": round(b.inputs["Metallic"].default_value, 3),
                "alpha": round(b.inputs["Alpha"].default_value, 3)}
        if textured and look not in ("Frit", "Speaker", "Grid", "Plate"):
            info["maps"] = bake_look(look, objs, mat)
        MAPS[look] = info
        for o in objs:
            o["look"] = look
        print("LOOK", mname, "->", look, info.get("maps"))
    with open(os.path.join(MAPDIR, "looks.json"), "w") as f:
        json.dump(MAPS, f, indent=1)

    def join(objs, name):
        select_only(objs)
        if len(objs) > 1:
            bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        o.name = name
        return o

    def split_big(o):
        """Halve a mesh along its longest axis (by face centre) until every piece fits one MeshPart."""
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

    def pack(objs, look):
        objs = [q for o in objs for q in split_big(o)]
        bins, cur, n = [], [], 0
        for o in sorted(objs, key=lambda o: -S.tri_count([o])):
            t = S.tri_count([o])
            if cur and n + t > LIMIT:
                bins.append(cur); cur, n = [], 0
            cur.append(o); n += t
        if cur:
            bins.append(cur)
        return [join(b, f"T9_{look}" + ("" if i == 0 else str(i + 1))) for i, b in enumerate(bins)]

    out = {}
    for key, objs in sets.items():
        looks = {}
        for o in objs:
            looks.setdefault(o["look"], []).append(o)
        parts = []
        for lk, os_ in looks.items():
            parts += pack(os_, ("Steering" if lk == "Leather" else "Steer" + lk) if key == "Steering" else lk)
        out[key] = parts
        print("SET", key, [(p.name, S.tri_count([p])) for p in parts])
    hubF, hubR = HUBS["FL"][0], HUBS["RL"][0]
    # the upload API refuses ~9 MB files: the shell and the cabin go up as two models (one Body folder in Studio)
    CABIN_LOOKS = ("TrimInt", "LeatherTrim", "Leather", "Seam", "LeatherPerf", "Upholstery", "Carpet", "Belts", "CarbonInt",
                   "ChromeInt", "Speaker", "Grid", "Screen", "BlackMetal")
    body_cabin = [o for o in out["Body"] if o["look"] in CABIN_LOOKS]
    body_plate = [o for o in out["Body"] if o["look"] == "Plate"]
    body_shell = [o for o in out["Body"] if o["look"] not in CABIN_LOOKS and o["look"] != "Plate"]
    X.fbx("T9Plate.fbx", body_plate)
    X.fbx("T9Body.fbx", body_shell)
    X.fbx("T9Cabin.fbx", body_cabin)
    X.fbx("T9WheelF.fbx", out["WheelF"], pivot=tuple(hubF))
    X.fbx("T9WheelR.fbx", out["WheelR"], pivot=tuple(hubR))
    X.fbx("T9CaliperF.fbx", out["CaliperF"], pivot=tuple(hubF))
    X.fbx("T9CaliperR.fbx", out["CaliperR"], pivot=tuple(hubR))
    X.fbx("T9Steering.fbx", out["Steering"], pivot=tuple(cen), pre=R_sw)

    def bbox_of(objs, pivot=(0, 0, 0), pre=None):
        """FBX-space box centre in Roblox studs (what CarMeshImport.place re-centres on)."""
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
    seat = (-0.16, 0.34, 0.30)
    rig = {
        "scale": SCALE, "stud_m": X.stud,
        "hubs": {"FL": r(hubF), "FR": r((hubF.x, -hubF.y, hubF.z)), "RL": r(hubR), "RR": r((hubR.x, -hubR.y, hubR.z))},
        "tyre_radius": {"F": round(HUBS["FL"][1] / X.stud, 4), "R": round(HUBS["RL"][1] / X.stud, 4)},
        "steering": {"centre": r(tuple(cen)), "axis": [round(-axis[1], 4), round(axis[2], 4), round(-axis[0], 4)], "rim": round(rimR / X.stud, 4)},
        "eye": r((seat[0] + 0.02, seat[1], seat[2] + 0.70)),
        "seats": {"driver": r(seat), "passenger": r((seat[0], -seat[1], seat[2]))},
        "doors": {"L": r((0.10, 1.12, 0.50)), "R": r((0.10, -1.12, 0.50))},
        "exits": {"L": r((0.10, 1.60, 0.60)), "R": r((0.10, -1.60, 0.60))},
        "gauges": {"centre": r((0.47, 0.34, 0.885)), "size": [round(0.30 / X.stud, 4), round(0.075 / X.stud, 4)]},
        "screen": {"centre": r((0.452, 0.0, 0.82)), "size": [round(0.24 / X.stud, 4), round(0.10 / X.stud, 4)]},
        "headlights": [r((1.86, 0.63, 0.70)), r((1.86, -0.63, 0.70))],
        "taillights": [r((-2.16, 0.60, 0.78)), r((-2.16, -0.60, 0.78))],
        "exhaust": r((-2.25, -0.48, 0.31)),
        "fuelcap": r((0.94, -0.88, 0.80)),
        "hull": {"min": r((2.20, 0.86, 0.15)), "max": r((-2.20, -0.86, 0.78))},
        "cabin": {"min": r((0.75, 0.66, 0.80)), "max": r((-1.30, -0.66, 1.20))},
        "length_studs": round(LENGTH / X.stud, 3),
        "bbox": {"Body": bbox_of(body_shell), "Cabin": bbox_of(body_cabin), "Plate": bbox_of(body_plate), "WheelF": bbox_of(out["WheelF"], tuple(hubF)), "WheelR": bbox_of(out["WheelR"], tuple(hubR)),
                 "CaliperF": bbox_of(out["CaliperF"], tuple(hubF)), "CaliperR": bbox_of(out["CaliperR"], tuple(hubR)),
                 "Steering": bbox_of(out["Steering"], tuple(cen), R_sw)},
    }
    with open(os.path.join(HERE, "..", "out", "T9Rig.json"), "w") as f:
        json.dump(rig, f, indent=1)
    print("RIG written", json.dumps(rig["bbox"]))

# ----------------------------------------------------------------------------- preview renders
if not EXPORTING and not os.environ.get("SKIP_RENDER"):
    S.studio()
    S.shoot("T9", {
        "front34": ((5.4, -4.2, 1.3), (0.2, 0, 0.55), 55),
        "rear34": ((-5.2, -4.0, 1.45), (-0.3, 0, 0.6), 55),
        "cabin": ((-0.35, -1.05, 1.15), (0.45, 0.25, 0.75), 24),
        "side": ((0.0, 7.5, 0.7), (0.0, 0.0, 0.6), 40),
        "tail": ((-4.4, -0.9, 0.85), (-2.2, 0.0, 0.62), 40),
        "band": ((-3.4, -0.25, 0.80), (-2.25, 0.0, 0.75), 30),
        "wheel": ((2.6, 2.3, 0.6), (1.25, 0.78, 0.36), 40),
    }, samples=int(os.environ.get("SAMPLES", "32")), size=(1600, 900))

if os.environ.get("DEBUG_BAKE"):
    # bake one material alone and report what Cycles wrote (diagnostics)
    mname = os.environ["DEBUG_BAKE"]
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.data.materials and o.data.materials[0].name == mname]
    mat = bpy.data.materials[mname]
    print("DBG objs", [(o.name, len(o.data.polygons), [u.name for u in o.data.uv_layers]) for o in objs], "ao_uv", ao_uv_of(mat)[0])
    MAPDIR = os.path.join(HERE, "..", "out", "t9dbg")
    res = bake_look("DBG_" + mname, objs, mat, 256)
    print("DBG res", res)
    for o in objs:
        uv = o.data.uv_layers[0].data
        us = np.array([d.uv[0] for d in uv]); vs = np.array([d.uv[1] for d in uv])
        print("DBG uv range", o.name, round(float(us.min()), 3), round(float(us.max()), 3), round(float(vs.min()), 3), round(float(vs.max()), 3))
