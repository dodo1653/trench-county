# trim: realistic interior surfaces for RBXfun cars.
# Shapes are smooth subdivided panels sculpted by functions (no boxes); detail is baked into textures:
# leather grain, perforation, contrast stitching along the seams and ambient occlusion, exported as PBR maps
# (colour / normal / roughness) for Roblox SurfaceAppearance.
#
# Every panel carries a second UV map "P" holding its own (u, v) in 0..1. The shaders read P to draw stitching
# exactly along the seams (u = 0.25 / 0.75 insert borders), so stitches follow the shape, not the atlas.
import math, os
import bpy, bmesh
from mathutils import Vector, Matrix
import gunlib as G


def smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def bump(x, c, w):
    return math.exp(-((x - c) / w) ** 2)


# ----------------------------------------------------------------------------- shaders
def _nodes(m):
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.target = "ALL"; out.is_active_output = True
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs[0])
    return nt, bsdf


def _sock(sockets, name):
    """The enabled socket called `name` (Mix nodes keep hidden float/vector twins with the same names)."""
    for x in sockets:
        if x.name == name and x.enabled:
            return x
    return sockets[name]


def _mix_rgba(nt):
    n = nt.nodes.new("ShaderNodeMix"); n.data_type = "RGBA"
    return n, _sock(n.inputs, "Factor"), _sock(n.inputs, "A"), _sock(n.inputs, "B"), _sock(n.outputs, "Result")


def _p_uv(nt):
    uv = nt.nodes.new("ShaderNodeUVMap"); uv.uv_map = "P"
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(uv.outputs[0], sep.inputs[0])
    return sep


def _math(nt, op, a, b=None, clamp=False):
    n = nt.nodes.new("ShaderNodeMath"); n.operation = op; n.use_clamp = clamp
    for k, v in enumerate((a, b)):
        if v is None:
            continue
        if isinstance(v, (int, float)):
            n.inputs[k].default_value = v
        else:
            nt.links.new(v, n.inputs[k])
    return n.outputs[0]


def stitch_mask(nt, seams=(0.25, 0.75), offset=0.012, along_scale=60.0, width=0.0035, axis="u"):
    """1 on the stitch dashes: two rows either side of each seam line, dashed along the other axis."""
    sep = _p_uv(nt)
    a, b = (sep.outputs[0], sep.outputs[1]) if axis == "u" else (sep.outputs[1], sep.outputs[0])
    total = None
    for s in seams:
        for side in (-1, 1):
            d = _math(nt, "ABSOLUTE", _math(nt, "SUBTRACT", a, s + side * offset))
            line = _math(nt, "LESS_THAN", d, width)
            dash = _math(nt, "GREATER_THAN", _math(nt, "SINE", _math(nt, "MULTIPLY", b, along_scale * 6.283)), -0.2)
            m = _math(nt, "MULTIPLY", line, dash)
            total = m if total is None else _math(nt, "MAXIMUM", total, m)
    return total


def leather(name, rgb, stitch_rgb=(0.55, 0.52, 0.48), grain=420.0, rough=0.42, seams=(0.25, 0.75), perforate=False):
    """Leather (or alcantara when perforate/rough) with grain bump and contrast stitching on the seams."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    nt, bsdf = _nodes(m)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    # grain: fine voronoi crackle + soft noise
    vor = nt.nodes.new("ShaderNodeTexVoronoi"); vor.feature = "DISTANCE_TO_EDGE"; vor.inputs["Scale"].default_value = grain
    nt.links.new(tc.outputs["Object"], vor.inputs["Vector"])
    noi = nt.nodes.new("ShaderNodeTexNoise"); noi.inputs["Scale"].default_value = grain * 0.25; noi.inputs["Detail"].default_value = 6
    nt.links.new(tc.outputs["Object"], noi.inputs["Vector"])
    h = _math(nt, "ADD", _math(nt, "MULTIPLY", vor.outputs["Distance"], 0.6), _math(nt, "MULTIPLY", noi.outputs["Fac"], 0.4))
    if perforate:
        dots = nt.nodes.new("ShaderNodeTexVoronoi"); dots.inputs["Scale"].default_value = 160.0; dots.feature = "F1"
        dots.voronoi_dimensions = "3D"; dots.inputs["Randomness"].default_value = 0.0
        nt.links.new(tc.outputs["Object"], dots.inputs["Vector"])
        hole = _math(nt, "LESS_THAN", dots.outputs["Distance"], 0.16)
        h = _math(nt, "SUBTRACT", h, _math(nt, "MULTIPLY", hole, 0.8))
    bmp = nt.nodes.new("ShaderNodeBump"); bmp.inputs["Strength"].default_value = 0.35; bmp.inputs["Distance"].default_value = 0.0006
    nt.links.new(h, bmp.inputs["Height"])
    nt.links.new(bmp.outputs[0], bsdf.inputs["Normal"])
    # colour: base with a little mottling, stitches on top
    mix, fa, ia, ib, res = _mix_rgba(nt)
    ia.default_value = (*[c * 0.85 for c in rgb], 1); ib.default_value = (*rgb, 1)
    nt.links.new(noi.outputs["Fac"], fa)
    col = res
    if seams:
        st = stitch_mask(nt, seams)
        mix2, fa2, ia2, ib2, res2 = _mix_rgba(nt)
        nt.links.new(st, fa2); nt.links.new(col, ia2)
        ib2.default_value = (*stitch_rgb, 1)
        col = res2
        rgh = _math(nt, "ADD", _math(nt, "MULTIPLY", st, 0.25), rough)
        nt.links.new(rgh, bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = rough
    nt.links.new(col, bsdf.inputs["Base Color"])
    m["tex_kind"] = "leather"
    G._mats[name] = m
    return m


def soft_plastic(name, rgb, rough=0.6, grain=900.0):
    """Moulded soft-touch dash plastic: very fine stipple."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    nt, bsdf = _nodes(m)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    noi = nt.nodes.new("ShaderNodeTexNoise"); noi.inputs["Scale"].default_value = grain; noi.inputs["Detail"].default_value = 2
    nt.links.new(tc.outputs["Object"], noi.inputs["Vector"])
    bmp = nt.nodes.new("ShaderNodeBump"); bmp.inputs["Strength"].default_value = 0.25; bmp.inputs["Distance"].default_value = 0.0004
    nt.links.new(noi.outputs["Fac"], bmp.inputs["Height"]); nt.links.new(bmp.outputs[0], bsdf.inputs["Normal"])
    bsdf.inputs["Base Color"].default_value = (*rgb, 1); bsdf.inputs["Roughness"].default_value = rough
    G._mats[name] = m
    return m


# ----------------------------------------------------------------------------- panels
def panel(name, nu, nv, pos, mats, mat_fn=None, thick=0.0, front=None, crease=None, subd=2, closed_u=False, pid=0.0):
    """Smooth surface from a (u, v) grid. pos(u, v) -> Vector. mats: material names; mat_fn(u, v) -> index.
    crease(u0, v0, u1, v1) -> 0..1 for the edge between two grid points (seams). front: a point the surface faces."""
    bm = bmesh.new()
    pl = bm.loops.layers.uv.new("P")
    pc = bm.loops.layers.float_color.new("Pc")
    cl = bm.edges.layers.float.get("crease_edge") or bm.edges.layers.float.new("crease_edge")
    U = nu if closed_u else nu + 1
    grid = [[bm.verts.new(pos(i / nu, j / nv)) for j in range(nv + 1)] for i in range(U)]
    for i in range(nu):
        for j in range(nv):
            i2 = (i + 1) % U if closed_u else i + 1
            f = bm.faces.new((grid[i][j], grid[i2][j], grid[i2][j + 1], grid[i][j + 1]))
            for lp, (a, b) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                lp[pl].uv = (a / nu, b / nv)
                lp[pc] = (a / nu, b / nv, pid, 1.0)
            if mat_fn:
                f.material_index = mat_fn((i + 0.5) / nu, (j + 0.5) / nv)
    if crease:
        for i in range(U):
            for j in range(nv + 1):
                if j < nv:
                    c = crease(i / nu, j / nv, i / nu, (j + 1) / nv)
                    if c:
                        e = bm.edges.get((grid[i][j], grid[i][j + 1])); e[cl] = c
                ip = (i + 1) % U if closed_u else i + 1
                if ip < U and (closed_u or i < nu):
                    c = crease(i / nu, j / nv, ip / nu, j / nv)
                    if c:
                        e = bm.edges.get((grid[i][j], grid[ip][j]))
                        if e: e[cl] = c
    bm.normal_update()
    if front is not None:
        fr = Vector(front)
        votes = sum(1 if f.normal.dot(fr - f.calc_center_median()) > 0 else -1 for f in bm.faces)
        if votes < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for mn in mats:
        o.data.materials.append(G._mats[mn])
    o["group"] = name
    if thick:
        s = o.modifiers.new("thick", "SOLIDIFY"); s.thickness = thick; s.offset = -1; s.use_even_offset = True; s.use_rim = True
    if subd:
        d = o.modifiers.new("subd", "SUBSURF"); d.levels = subd; d.render_levels = subd
    return o


# ----------------------------------------------------------------------------- seats
def sport_seat(name, y, x_front, x_back, z_floor, z_cush, z_top, lean=0.20, w=0.52, bolster=0.105, head="separate",
               leather_mat="SeatLeather", insert_mat="SeatInsert"):
    """A sculpted sport seat: back + cushion as smooth panels with raised bolsters, a sewn seam groove around the
    perforated insert (u 0.25..0.75), pleat grooves, lumbar swell, and a head restraint."""
    mats = [leather_mat, insert_mat]

    def seam(u):     # groove at the insert border
        return -0.010 * (bump(u, 0.25, 0.018) + bump(u, 0.75, 0.018))

    def bol(u):      # bolsters rise toward the sides
        a = abs(2 * u - 1)
        return bolster * smooth(0.55, 0.95, a) - 0.02 * smooth(0.97, 1.0, a)

    # backrest: u across (left..right), v up. Forward (+x) is toward the occupant.
    xb0 = x_back + 0.02
    zb0 = z_cush - 0.02
    H = z_top - zb0

    def back_pos(u, v):
        wid = w * (1 - 0.18 * smooth(0.75, 1.0, v))              # narrower shoulders
        yy = y + (u - 0.5) * wid
        z = zb0 + v * H
        x = xb0 - lean * v
        f = bol(u) * (0.5 + 0.5 * math.sin(math.pi * min(v / 0.85, 1.0)))   # bolsters strongest mid-back
        f += seam(u) * (1 if 0.06 < v < 0.84 else 0)
        f += 0.022 * bump(v, 0.28, 0.12) * (1 - smooth(0.4, 0.6, abs(2 * u - 1)))   # lumbar
        if abs(2 * u - 1) < 0.48:
            for pv in (0.42, 0.56, 0.70):
                f -= 0.006 * bump(v, pv, 0.012)                  # pleats across the insert
        f -= 0.03 * smooth(0.9, 1.0, v)                           # roll over the top
        return Vector((x + f, yy, z))

    def back_mat(u, v):
        return 1 if (0.25 < u < 0.75 and 0.06 < v < 0.84) else 0

    back = panel(name + "_back", 28, 34, back_pos, mats, back_mat, thick=0.09, front=(x_front + 0.5, y, (zb0 + z_top) / 2), subd=2, pid=0.25)

    # cushion: u across, v from the back (0) to the front edge (1)
    D = x_front - x_back

    def cush_pos(u, v):
        yy = y + (u - 0.5) * w
        x = x_back + v * D
        z = z_cush + bol(u) * 0.8 * (0.4 + 0.6 * math.sin(math.pi * v))
        z += seam(u) * (1 if 0.12 < v < 0.9 else 0)
        z += 0.018 * bump(v, 0.75, 0.15) * (1 - smooth(0.4, 0.6, abs(2 * u - 1)))     # thigh support
        z -= 0.035 * smooth(0.92, 1.0, v)                                             # roll over the front edge
        if abs(2 * u - 1) < 0.48:
            for pv in (0.38, 0.55):
                z -= 0.005 * bump(v, pv, 0.012)
        return Vector((x, yy, z))

    def cush_mat(u, v):
        return 1 if (0.25 < u < 0.75 and 0.12 < v < 0.9) else 0

    cush = panel(name + "_cush", 28, 22, cush_pos, mats, cush_mat, thick=0.10, front=((x_front + x_back) / 2, y, z_cush + 1), subd=2, pid=0.5)

    # head restraint: a soft rounded pillow on two posts
    top = Vector((xb0 - lean, y, z_top))

    def head_pos(u, v):
        a = 2 * math.pi * u
        ry, rz = 0.13, 0.085
        yy = y + math.cos(a) * ry * (1 - 0.15 * v)
        zz = top.z + 0.07 + 0.13 + math.sin(a) * rz
        x = top.x - 0.02 - lean * 0.15 + (v - 0.5) * 0.10
        return Vector((x - 0.01 * math.sin(a), yy, zz))
    parts = [back, cush]
    if head == "separate":
        hd = panel(name + "_head", 32, 4, head_pos, [leather_mat], None, thick=0.0, subd=2, closed_u=True, pid=0.75)
        # cap the pillow ends by solidifying a closed loop lofted front-to-back
        parts.append(hd)
        for s in (-1, 1):
            G.cyl(f"{name}_post{s}", (top.x - 0.03, y + s * 0.06, top.z - 0.02), (top.x - 0.03, y + s * 0.06, top.z + 0.13), 0.0055,
                  G._mats["Chrome"], "Chrome", segs=12, bevel=0)
    # seat frame and runners
    G.box(f"{name}_frame", x_back + 0.04, x_front - 0.05, y - w * 0.42, y + w * 0.42, z_floor + 0.05, z_cush - 0.05, G._mats["Trim"], "Trim", bevel=0.012)
    for s in (-1, 1):
        G.box(f"{name}_rail{s}", x_back - 0.05, x_front + 0.06, y + s * w * 0.32 - 0.012, y + s * w * 0.32 + 0.012, z_floor, z_floor + 0.035, G._mats["Metal"], "Metal", bevel=0.003)
    return parts


def close_pillow_ends(o):
    """Fill the open ends of a tube panel (head restraint) with n-gons so it reads closed."""
    bm = bmesh.new(); bm.from_mesh(o.data)
    edges = [e for e in bm.edges if e.is_boundary]
    bmesh.ops.holes_fill(bm, edges=edges, sides=0)
    bm.to_mesh(o.data); bm.free()


SEAT_STITCHES = {
    0.25: [("u", 0.25, 0.06, 0.84), ("u", 0.75, 0.06, 0.84), ("v", 0.06, 0.25, 0.75), ("v", 0.84, 0.25, 0.75)],
    0.5: [("u", 0.25, 0.12, 0.90), ("u", 0.75, 0.12, 0.90), ("v", 0.12, 0.25, 0.75), ("v", 0.90, 0.25, 0.75)],
}


def paint_stitches(color, pmap, rules, thread=(0.62, 0.10, 0.08), offset=0.010, width=0.0032, pitch=110.0):
    """Twin-needle stitching drawn into a baked colour map. pmap holds each texel's panel (u, v, id)."""
    import numpy as np
    u, v, pid = pmap[..., 0], pmap[..., 1], pmap[..., 2]
    ink = np.zeros(u.shape, bool)
    for key, rs in rules.items():
        sel = np.abs(pid - key) < 0.05
        for rule in rs:
            axis, pos, lo, hi = rule[:4]
            p_run = rule[4] if len(rule) > 4 else pitch
            a, b = (u, v) if axis == "u" else (v, u)
            d = np.abs(a - pos)
            row = (np.abs(d - offset) < width) & (b > lo) & (b < hi)
            dash = np.mod(b * p_run, 1.0) < 0.58
            ink |= sel & row & dash
    out = color.copy()
    out[ink, :3] = np.array(thread) * (0.6 + 0.4 * out[ink, :3].mean(axis=1, keepdims=True) / max(out[..., :3].mean(), 1e-3)).clip(0.6, 1.2)
    return out


# ----------------------------------------------------------------------------- baking
def _join(name, objs, drop_subd=False):
    """Evaluate (optionally without subdivision) and join objects into one mesh, keeping their materials."""
    sc = bpy.context.scene
    bm = bmesh.new()
    mats = []
    for o in objs:
        saved = []
        if drop_subd:
            for md in o.modifiers:
                if md.type == "SUBSURF":
                    saved.append((md, md.show_viewport, md.show_render)); md.show_viewport = False; md.show_render = False
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(o.matrix_world)
        for md, v, r in saved:
            md.show_viewport, md.show_render = v, r
        off = len(mats)
        for m in me.materials:
            mats.append(m)
        for p in me.polygons:
            p.material_index += off
        bm.from_mesh(me); bpy.data.meshes.remove(me)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in mats:
        me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me); sc.collection.objects.link(o)
    return o, mats


def bake_atlas(name, objs, out_dir, size=1024, samples=48, stitches=None, thread=(0.62, 0.10, 0.08), low=True):
    """Bake a set of sculpted panels into one game mesh + PBR maps.
    low=True: the game mesh is the panels' cage without subdivision (light), and every map is baked from the
    full-detail subdivided surface onto it (selected-to-active), so grooves and roll-overs survive in the normal map.
    Writes <name>_color/_normal/_rough.png (colour has the baked AO and the stitching in it)."""
    sc = bpy.context.scene
    jo, mats = _join(name, objs, drop_subd=low)
    # REUSE_BAKE=1: the panels are unchanged, so keep the maps already on disk (same geometry -> same atlas UVs)
    done = {k: os.path.join(out_dir, f"{name}_{k}.png") for k in ("color", "normal", "rough")}
    reuse = bool(os.environ.get("REUSE_BAKE")) and all(os.path.exists(v) for v in done.values())
    jh = None
    if low and not reuse:
        jh, _ = _join(name + "_hi", objs, drop_subd=False)
    for o in objs:
        bpy.data.objects.remove(o)
    me = jo.data
    # atlas UVs (the "P" layer stays for the stitch shader)
    if "UVMap" not in me.uv_layers:
        me.uv_layers.new(name="UVMap")
    me.uv_layers.active = me.uv_layers["UVMap"]
    me.uv_layers["UVMap"].active_render = False
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = jo; jo.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    if not reuse:
        # bake targets
        try:
            sc.render.engine = "CYCLES"
        except TypeError:
            pass
        sc.cycles.samples = samples
        sc.render.bake.margin = 6
        bk = sc.render.bake
        bk.use_selected_to_active = jh is not None
        if jh is not None:
            bk.cage_extrusion = 0.02
            bk.max_ray_distance = 0.08
            bpy.ops.object.select_all(action="DESELECT")
            jh.select_set(True); jo.select_set(True); bpy.context.view_layer.objects.active = jo
        imgs = {}
        for kind in ("color", "ao", "normal", "rough"):
            im = bpy.data.images.new(f"{name}_{kind}", size, size, alpha=False, float_buffer=(kind == "normal"))
            im.colorspace_settings.name = "sRGB" if kind == "color" else "Non-Color"
            imgs[kind] = im
        def target(im):
            for m in mats:
                nt = m.node_tree
                n = nt.nodes.get("_bake") or nt.nodes.new("ShaderNodeTexImage")
                n.name = "_bake"; n.image = im
                nt.nodes.active = n
        target(imgs["ao"]); bpy.ops.object.bake(type="AO", margin=6)
        target(imgs["normal"]); bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", margin=6)
        target(imgs["rough"]); bpy.ops.object.bake(type="ROUGHNESS", margin=6)
        target(imgs["color"]); bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, margin=6)
        # colour x AO (soft) -> the final colour map
        import numpy as np
        c = np.array(imgs["color"].pixels[:]).reshape(-1, 4)
        a = np.array(imgs["ao"].pixels[:]).reshape(-1, 4)[:, :1]
        c[:, :3] *= (0.35 + 0.65 * a) ** 0.9
        if stitches:
            # bake each texel's panel coordinates (Pc colour attribute) with a temporary emission material
            # (an emission bake crashed Blender 5 here; the diffuse-colour bake path is solid)
            pm = bpy.data.materials.new("_pcbake"); pnt, pb = _nodes(pm)
            ca = pnt.nodes.new("ShaderNodeAttribute"); ca.attribute_name = "Pc"
            pnt.links.new(ca.outputs["Color"], pb.inputs["Base Color"])
            pim = bpy.data.images.new(f"{name}_pc", size, size, alpha=False, float_buffer=True); pim.colorspace_settings.name = "Non-Color"
            tn = pnt.nodes.new("ShaderNodeTexImage"); tn.image = pim; pnt.nodes.active = tn
            src = jh if jh is not None else jo
            saved = [s.material for s in src.material_slots]
            for sl in src.material_slots:
                sl.material = pm
            # the bake target image must be active in the receiving mesh's materials too
            if jh is not None:
                for m in mats:
                    m.node_tree.nodes["_bake"].image = pim
            bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, margin=2)
            for sl, m0 in zip(src.material_slots, saved):
                sl.material = m0
            pc = np.array(pim.pixels[:]).reshape(size, size, 4)
            c = paint_stitches(c.reshape(size, size, 4), pc, stitches, thread).reshape(-1, 4)
        imgs["color"].pixels[:] = c.ravel()
        if jh is not None:
            bpy.data.objects.remove(jh)
            bk.use_selected_to_active = False
    # the atlas becomes the only UV map (Roblox reads the first channel) and the helper attributes go
    if "P" in me.uv_layers:
        me.uv_layers.remove(me.uv_layers["P"])
    me.uv_layers["UVMap"].active = True; me.uv_layers["UVMap"].active_render = True
    if "Pc" in me.color_attributes:
        me.color_attributes.remove(me.color_attributes["Pc"])
    if reuse:
        print("REUSED BAKE", name)
        return jo, done
    os.makedirs(out_dir, exist_ok=True)
    paths = {}
    for kind in ("color", "normal", "rough"):
        p = os.path.join(out_dir, f"{name}_{kind}.png")
        imgs[kind].filepath_raw = p; imgs[kind].file_format = "PNG"; imgs[kind].save()
        paths[kind] = p
    return jo, paths


def preview_material(name, paths):
    """A plain material that shows the baked maps (for checking renders the way Roblox will see them)."""
    m = bpy.data.materials.new(name)
    nt, bsdf = _nodes(m)
    def tex(p, cs):
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(p); n.image.colorspace_settings.name = cs; return n
    nt.links.new(tex(paths["color"], "sRGB").outputs[0], bsdf.inputs["Base Color"])
    nt.links.new(tex(paths["rough"], "Non-Color").outputs[0], bsdf.inputs["Roughness"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex(paths["normal"], "Non-Color").outputs[0], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    return m


# ----------------------------------------------------------------------------- dash, doors, console, headliner
def _spline(pts, t):
    """Catmull-Rom through pts (list of tuples) at t in 0..1 (uniform by index)."""
    n = len(pts) - 1
    f = min(max(t, 0.0), 1.0) * n
    i = min(int(f), n - 1)
    s = f - i
    P = [Vector(pts[max(0, min(n, k))]) for k in (i - 1, i, i + 1, i + 2)]
    return 0.5 * ((2 * P[1]) + (-P[0] + P[2]) * s + (2 * P[0] - 5 * P[1] + 4 * P[2] - P[3]) * s * s + (-P[0] + 3 * P[1] - 3 * P[2] + P[3]) * s * s * s)


def plateau(x, c, half, soft):
    return 1 - smooth(half, half + soft, abs(x - c))


def dash(name, profile, y0, y1, DY, hood=(0.06, 0.07, 0.05), stack=(0.03, 0.15, 0.07), plastic="DashPlastic", wrap="DashLeather"):
    """One moulded dashboard surface. profile: (x, z) points from the windscreen base over the top, down the face to
    the underside. The driver's instrument hood rises over a gauge pocket at y = DY; the centre stack swells out
    toward the cabin at y = stack[0]. The top is leather-wrapped (stitched along its rear edge)."""
    hz, hx, pocket = hood
    sy, sw, sx = stack
    n = len(profile) - 1
    top_i = 3 / n                   # profile index 3 = rear edge of the top

    def pos(u, v):
        y = y0 + (y1 - y0) * u
        p = _spline(profile, v)
        x, z = p.x, p.y
        h = plateau(y, DY, 0.17, 0.07)
        ti = v * n
        if ti <= 3.4:                                   # hood over the gauges
            z += hz * h * smooth(0.6, 1.6, ti) * (1 - smooth(3.0, 3.4, ti))
            x -= hx * h * smooth(2.2, 3.0, ti) * (1 - smooth(3.0, 3.6, ti))
        if 3.4 < ti < 6.5:                              # gauge pocket under the hood
            x += pocket * h * smooth(3.4, 4.0, ti) * (1 - smooth(5.6, 6.4, ti))
        st = plateau(y, sy, sw, 0.06)
        x -= sx * st * smooth(4.4, 5.4, ti)              # centre stack bulges out low down
        e = smooth(0.70, 0.98, abs(y - (y0 + y1) / 2) / ((y1 - y0) / 2))
        z -= 0.03 * e * (1 - smooth(4, 6, ti))            # the ends roll down into the doors
        return Vector((x, y, z))

    def mat(u, v):
        return 1 if v * n < 3.2 else 0                  # leather wrapped top
    return panel(name, 64, 40, pos, [plastic, wrap], mat, thick=0.012, front=(-1.0, DY, 0.7), subd=2, pid=0.6)


def door(name, side, y_card, x0, x1, z0, z1, plastic="DoorPlastic", leather="DoorLeather", nu=56, nv=44):
    """Door card as one sculpted surface: top roll, armrest, raised stitched leather insert, map-pocket lip,
    pull-handle cup and speaker pocket. y_card: the card's face; it bulges toward the cabin (-side)."""
    s = side

    def pos(u, v):
        x = x0 + (x1 - x0) * u
        z = z0 + (z1 - z0) * v
        d = 0.025 * bump(v, 0.93, 0.05)                                         # roll at the top
        d += 0.07 * plateau(v, 0.47, 0.035, 0.03) * plateau(u, 0.55, 0.30, 0.10)  # armrest
        d += 0.008 * plateau(v, 0.70, 0.13, 0.02) * plateau(u, 0.50, 0.32, 0.03)  # leather insert
        d += 0.03 * bump(v, 0.27, 0.025) * plateau(u, 0.42, 0.30, 0.06)         # map-pocket lip
        d -= 0.022 * math.exp(-(((u - 0.80) * (x1 - x0)) ** 2 + ((v - 0.66) * (z1 - z0)) ** 2) / 0.0012)   # pull cup
        r = math.hypot((u - 0.86) * (x1 - x0), (v - 0.20) * (z1 - z0))
        d -= 0.016 * (1 - smooth(0.07, 0.09, r))                                 # speaker pocket
        return Vector((x, y_card - s * d, z))

    def mat(u, v):
        if 0.57 < v < 0.83 and 0.18 < u < 0.82:
            return 1
        if 0.42 < v < 0.52 and 0.25 < u < 0.85:
            return 1
        return 0
    return panel(name, nu, nv, pos, [plastic, leather], mat, thick=0.02, front=(x0 + 0.5, 0.0, (z0 + z1) / 2), subd=2, pid=0.7)


def console(name, x_front, x_back, half, z_top, plastic="DashPlastic", leather="DoorLeather"):
    """Centre console over the tunnel: rounded shoulders, rising into the stack at the front, cupholder recesses,
    and a stitched leather armrest at the back."""
    def pos(u, v):
        y = (u - 0.5) * 2 * half
        x = x_front + (x_back - x_front) * v
        a = abs(2 * u - 1)
        z = z_top - 0.16 * smooth(0.55, 1.0, a) ** 1.6                       # rounded shoulders
        z += 0.10 * (1 - smooth(0.0, 0.12, v))                                 # rises into the stack
        z += 0.09 * plateau(v, 0.86, 0.10, 0.04) * (1 - smooth(0.6, 0.95, a))  # armrest
        for cx in (-0.045, 0.045):                                            # cupholders
            r = math.hypot(x - (x_front - 0.15), y - cx)
            z -= 0.045 * (1 - smooth(0.030, 0.038, r))
        return Vector((x, y, z))

    def mat(u, v):
        return 1 if v > 0.74 else 0
    return panel(name, 24, 48, pos, [plastic, leather], mat, thick=0.02, front=((x_front + x_back) / 2, 0.0, z_top + 1), subd=2, pid=0.8)


def headliner(name, x0, x1, half, z, fabric="Headliner"):
    def pos(u, v):
        y = (u - 0.5) * 2 * half
        x = x0 + (x1 - x0) * v
        return Vector((x, y, z + 0.025 * (1 - (2 * u - 1) ** 2) * math.sin(math.pi * v)))
    return panel(name, 20, 20, pos, [fabric], None, thick=0.01, front=((x0 + x1) / 2, 0, z - 1), subd=1, pid=0.0)


CABIN_STITCHES = {      # (axis, seam, lo, hi, stitches per unit along the run): ~5 mm stitches
    0.6: [("v", 3.2 / 9, 0.02, 0.98, 300)],                                                  # dash top wrap edge (1.6 m)
    0.7: [("v", 0.57, 0.18, 0.82, 260), ("v", 0.83, 0.18, 0.82, 260), ("u", 0.18, 0.57, 0.83, 110), ("u", 0.82, 0.57, 0.83, 110),
          ("v", 0.52, 0.25, 0.85, 260)],                                                     # door insert + armrest
    0.8: [("v", 0.74, 0.1, 0.9, 50), ("u", 0.25, 0.74, 1.0, 220), ("u", 0.75, 0.74, 1.0, 220)],  # console armrest
}


# ----------------------------------------------------------------------------- door mirrors
def door_mirror(name, side, anchor, length=0.20, height=0.11, depth=0.10, paint="Paint", glass="Mirror", stalk="Trim"):
    """Aerodynamic door mirror: a smooth subdivided pod (rounded nose facing forward, flat back carrying the glass),
    on a tapered stalk from the door's sail panel. anchor = (x, y, z) where the stalk meets the door."""
    ax, ay, az = anchor
    s = side
    cy = ay + s * (0.07 + length / 2)                 # pod centre, out from the door
    cz = az + 0.035
    cx = ax - 0.02
    # pod cage: a box whose front is pulled forward and rounded, back kept flat
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        x, y, z = v.co
        v.co = Vector((cx + (depth * 0.55 if x > 0 else -depth * 0.10), cy + y * length, cz + z * height))
        if x > 0:
            v.co.z += -0.012 * z            # nose slightly drooped
            v.co.y += -s * 0.02 * (y * 2)   # inner edge tucked toward the window
    # crisp flat back (where the glass sits), rounded everywhere else
    cl = bm.edges.layers.float.get("crease_edge") or bm.edges.layers.float.new("crease_edge")
    for e in bm.edges:
        if all(v.co.x < cx for v in e.verts):
            e[cl] = 1.0
    me = bpy.data.meshes.new(name + "_pod"); bm.to_mesh(me); bm.free()
    pod = bpy.data.objects.new(name + "_pod", me); bpy.context.scene.collection.objects.link(pod)
    pod.data.materials.append(G._mats[paint]); pod["group"] = paint
    sd = pod.modifiers.new("subd", "SUBSURF"); sd.levels = 3; sd.render_levels = 3
    for p in pod.data.polygons:
        p.use_smooth = True
    # the glass: a rounded rectangle set just proud of the flat back
    bm = bmesh.new()
    pts = []
    rw, rh, rc = length * 0.40, height * 0.36, 0.02
    for qx, qz in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
        ccx, ccz = qx * (rw - rc), qz * (rh - rc)
        a0 = math.atan2(qz, qx) - math.pi / 4
        for k in range(6):
            a = a0 + (math.pi / 2) * k / 5
            pts.append((ccx + math.cos(a) * rc, ccz + math.sin(a) * rc))
    gx = cx - depth * 0.10 - 0.004
    vs = [bm.verts.new((gx, cy + px, cz + pz)) for (px, pz) in pts]
    bm.faces.new(vs)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.normal_update()
    for f in bm.faces:
        if f.normal.x > 0:
            f.normal_flip()
    me = bpy.data.meshes.new(name + "_glass"); bm.to_mesh(me); bm.free()
    gl = bpy.data.objects.new(name + "_glass", me); bpy.context.scene.collection.objects.link(gl)
    gl.data.materials.append(G._mats[glass]); gl["group"] = glass
    # tapered stalk from the sail to the pod
    G.cyl(name + "_stalk", (ax, ay, az), (cx + 0.01, ay + s * 0.09, cz - 0.01), 0.022, G._mats[stalk], stalk, r1=0.016, segs=16, bevel=0.003)
    return pod, gl
