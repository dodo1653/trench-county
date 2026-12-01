# Car building helpers: lofted subdivision body from parametric cross-sections, wheels, export, previews.
# Units: metres. Axes: +X = forward, +Y = left, +Z = up; origin on the ground at the centre of the wheelbase.
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
import gunlib as G

OUT = G.OUT


def lerp_table(table, x):
    """Piecewise-linear lookup in [(x, value), ...] sorted by descending x (front -> rear) or ascending."""
    t = sorted(table, key=lambda p: p[0])
    if x <= t[0][0]:
        return t[0][1]
    if x >= t[-1][0]:
        return t[-1][1]
    for (x0, v0), (x1, v1) in zip(t, t[1:]):
        if x0 <= x <= x1:
            f = (x - x0) / (x1 - x0)
            if isinstance(v0, tuple):
                return tuple(a + (b - a) * f for a, b in zip(v0, v1))
            return v0 + (v1 - v0) * f


def loft(name, stations, ring_fn, mat_fn, materials, subdiv=2, crease_rings=(), cap=True):
    """stations: list of x (front -> rear). ring_fn(x) -> list of (y, z) half-ring points from bottom centre to top centre.
    The half ring is mirrored to a closed ring. mat_fn(x_mid, seg_index) -> material name (seg_index on the half ring)."""
    bm = bmesh.new()
    rings = []
    nhalf = None
    for x in stations:
        half = ring_fn(x)
        nhalf = len(half)
        pts = [(x, y, z) for (y, z) in half] + [(x, -y, z) for (y, z) in reversed(half[1:-1])]
        rings.append([bm.verts.new(p) for p in pts])
    n = len(rings[0])
    mat_index = {m: i for i, m in enumerate(materials)}
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        xm = (stations[i] + stations[i + 1]) / 2
        for k in range(n):
            k2 = (k + 1) % n
            f = bm.faces.new((a[k], a[k2], b[k2], b[k]))
            seg = k if k < nhalf - 1 else (n - 1 - k)  # mirror segment index for the left side
            f.material_index = mat_index[mat_fn(xm, seg)]
    if cap:
        f0 = bm.faces.new(list(reversed(rings[0])))
        f0.material_index = mat_index[mat_fn(stations[0], 0)]
        f1 = bm.faces.new(rings[-1])
        f1.material_index = mat_index[mat_fn(stations[-1], 0)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    for m in materials:
        o.data.materials.append(G._mats[m])
    for p in o.data.polygons:
        p.use_smooth = True
    # crease the chosen longitudinal edges (character lines) so subdivision keeps them crisp
    if crease_rings:
        try:
            cr = o.data.attributes.get("crease_edge") or o.data.attributes.new("crease_edge", "FLOAT", "EDGE")
            for e in o.data.edges:
                v0, v1 = e.vertices
                k0, k1 = v0 % n, v1 % n
                if k0 == k1:
                    kk = k0 if k0 < nhalf else n - k0
                    if kk in crease_rings:
                        cr.data[e.index].value = 0.85
        except Exception as ex:
            print("crease skipped", ex)
    if subdiv:
        s = o.modifiers.new("subd", "SUBSURF")
        s.levels = subdiv
        s.render_levels = subdiv
    o["group"] = "__multi__"
    return o


def tire_and_rim(prefix, centre, radius, width, rim_r, side, spokes=5, mats=("Tire", "Rim", "Disc", "Caliper")):
    """Builds tyre (revolved profile), multi-spoke rim, brake disc and caliper for one wheel. side = +1 left / -1 right."""
    cx, cy, cz = centre
    out = []
    # tyre: revolve a rounded profile around the axle (Y axis)
    prof = []
    w = width / 2
    for (rr, yy) in [(rim_r + 0.01, -w * 0.92), (radius - 0.06, -w), (radius - 0.02, -w * 0.97), (radius, -w * 0.82), (radius, w * 0.82),
                     (radius - 0.02, w * 0.97), (radius - 0.06, w), (rim_r + 0.01, w * 0.92)]:
        prof.append((rr, yy))
    bm = bmesh.new()
    segs = 56
    rings = []
    for s in range(segs):
        a = 2 * math.pi * s / segs
        ring = [bm.verts.new((cx + math.cos(a) * r, cy + yy * side, cz + math.sin(a) * r)) for (r, yy) in prof]
        rings.append(ring)
    for s in range(segs):
        r0, r1 = rings[s], rings[(s + 1) % segs]
        for k in range(len(prof) - 1):
            bm.faces.new((r0[k], r0[k + 1], r1[k + 1], r1[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(prefix + "_tire"); bm.to_mesh(me); bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(prefix + "_tire", me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(G._mats[mats[0]]); o["group"] = prefix + "_Tire"
    out.append(o)
    # rim: barrel + outer lip + spokes + centre lock
    face_y = cy + side * (w * 0.70)
    G.cyl(prefix + "_barrel", (cx, cy - side * w * 0.85, cz), (cx, face_y, cz), rim_r, G._mats[mats[1]], prefix + "_Rim", segs=48, bevel=0.002)
    lip = G.cyl(prefix + "_lip", (cx, face_y - side * 0.004, cz), (cx, face_y + side * 0.012, cz), rim_r + 0.012, G._mats[mats[1]], prefix + "_Rim", segs=48, bevel=0.003)
    G.boolean_cut(lip, [G.cyl(prefix + "_lip_hole", (cx, face_y - side * 0.03, cz), (cx, face_y + side * 0.03, cz), rim_r - 0.010, G._mats[mats[1]], "Cut", segs=48, bevel=0)])
    G.cyl(prefix + "_dish", (cx, face_y - side * 0.16, cz), (cx, face_y - side * 0.14, cz), rim_r - 0.005, G._mats["RimDark"], prefix + "_Rim", segs=48, bevel=0)
    for i in range(spokes):
        for twin in (-1, 1):  # Y-spokes: each spoke splits into two arms toward the lip
            a = 2 * math.pi * i / spokes + twin * math.radians(9)
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=1)
            bmesh.ops.scale(bm, vec=(rim_r - 0.055, 0.034, 0.046), verts=bm.verts)
            bmesh.ops.translate(bm, vec=(0.055 + (rim_r - 0.055) / 2, 0, 0), verts=bm.verts)
            me = bpy.data.meshes.new(prefix + f"_spoke{i}{twin}"); bm.to_mesh(me); bm.free()
            # taper: pull the outer end thinner, dish the spoke inward at the hub
            for v in me.vertices:
                f = (v.co.x - 0.055) / (rim_r - 0.055)
                v.co.z *= 1.0 - 0.45 * f
                v.co.y += -side * 0.012 * (1 - f)
            me.transform(Matrix.Translation((cx, face_y - side * 0.006, cz)) @ Matrix.Rotation(-a, 4, "Y"))
            so = bpy.data.objects.new(prefix + f"_spoke{i}{twin}", me); bpy.context.scene.collection.objects.link(so)
            so.data.materials.append(G._mats[mats[1]]); so["group"] = prefix + "_Rim"
            b = so.modifiers.new("bevel", "BEVEL"); b.width = 0.004; b.segments = 2
    G.cyl(prefix + "_hub", (cx, face_y - side * 0.03, cz), (cx, face_y + side * 0.004, cz), 0.060, G._mats[mats[1]], prefix + "_Rim", segs=32, bevel=0.004)
    G.cyl(prefix + "_lock", (cx, face_y, cz), (cx, face_y + side * 0.016, cz), 0.034, G._mats["Chrome"], prefix + "_Rim", segs=6, bevel=0.002)
    # brake disc (spins) + caliper (fixed, on the body)
    disc = G.cyl(prefix + "_disc", (cx, face_y - side * 0.075, cz), (cx, face_y - side * 0.055, cz), rim_r - 0.035, G._mats[mats[2]], prefix + "_Disc", segs=48, bevel=0.001)
    holes = []
    for ring_r, cnt in ((rim_r - 0.075, 18), (rim_r - 0.105, 18)):
        for j in range(cnt):
            a = 2 * math.pi * (j + (0.5 if ring_r < rim_r - 0.09 else 0)) / cnt
            holes.append(G.cyl(prefix + f"_dh{ring_r}{j}", (cx + math.cos(a) * ring_r, face_y - side * 0.09, cz + math.sin(a) * ring_r),
                               (cx + math.cos(a) * ring_r, face_y - side * 0.04, cz + math.sin(a) * ring_r), 0.0055, G._mats[mats[2]], "Cut", segs=8, bevel=0))
    G.boolean_cut(disc, holes)
    G.cyl(prefix + "_disc_hat", (cx, face_y - side * 0.080, cz), (cx, face_y - side * 0.050, cz), 0.085, G._mats["RimDark"], prefix + "_Disc", segs=32, bevel=0.002)
    ca = math.radians(35 if cx > 0 else 145)  # caliper toward the rear of the front wheels / front of the rear wheels
    ccx, ccz = cx + math.cos(ca) * (rim_r - 0.085), cz + math.sin(ca) * (rim_r - 0.085)
    # caliper: a rounded block straddling the disc edge, rotated to sit on the disc circumference
    bmc = bmesh.new()
    bmesh.ops.create_cube(bmc, size=1)
    bmesh.ops.scale(bmc, vec=(0.075, 0.052, 0.13), verts=bmc.verts)
    mec = bpy.data.meshes.new(prefix + "_caliper"); bmc.to_mesh(mec); bmc.free()
    mec.transform(Matrix.Translation((ccx, face_y - side * 0.065, ccz)) @ Matrix.Rotation(-(ca - math.pi / 2), 4, "Y"))
    cal = bpy.data.objects.new(prefix + "_caliper", mec); bpy.context.scene.collection.objects.link(cal)
    cal.data.materials.append(G._mats[mats[3]]); cal["group"] = "Caliper"
    b = cal.modifiers.new("bevel", "BEVEL"); b.width = 0.010; b.segments = 3
    return out


def split_by_material(obj, prefix):
    """Bake modifiers on a multi-material object and split it into one object per material."""
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    me.transform(obj.matrix_world)
    result = []
    for mi, m in enumerate(obj.data.materials):
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index != mi], context="FACES")
        if len(bm.faces) == 0:
            bm.free()
            continue
        nm = bpy.data.meshes.new(f"{prefix}_{m.name}")
        bm.to_mesh(nm); bm.free()
        for p in nm.polygons:
            p.material_index = 0
        nm.materials.clear(); nm.materials.append(m)
        o = bpy.data.objects.new(f"{prefix}_{m.name}", nm)
        bpy.context.scene.collection.objects.link(o)
        o["group"] = m.name
        result.append(o)
    bpy.data.meshes.remove(me)
    bpy.data.objects.remove(obj)
    return result


def render_car(name, paint_rgb=(0.8, 0.6, 0.05)):
    sc = bpy.context.scene
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = eng; break
        except Exception:
            continue
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    world = bpy.data.worlds.new("w"); sc.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes["Background"]
    # simple gradient sky so the paint has something to reflect
    tex = nt.nodes.new("ShaderNodeTexGradient")
    mp = nt.nodes.new("ShaderNodeMapping")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.05, 0.05, 0.06, 1)
    ramp.color_ramp.elements[1].color = (0.75, 0.78, 0.82, 1)
    mp.inputs["Rotation"].default_value = (0, math.radians(-90), 0)
    nt.links.new(tc.outputs["Generated"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], tex.inputs["Vector"])
    nt.links.new(tex.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.9
    try:
        sc.view_settings.view_transform = "AgX"
    except Exception:
        pass
    # ground plane
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=12)
    gm = bpy.data.meshes.new("ground"); bm.to_mesh(gm); bm.free()
    go = bpy.data.objects.new("ground", gm); sc.collection.objects.link(go)
    go.data.materials.append(G.mat("Ground", (0.12, 0.12, 0.13), 0, 0.6))
    for nm, loc, energy, size in (("key", (3, -5, 6), 1600, 5), ("fill", (-5, 4, 3), 500, 6), ("top", (0, 0, 8), 900, 6)):
        ld = bpy.data.lights.new(nm, "AREA"); ld.energy = energy; ld.size = size
        lo = bpy.data.objects.new(nm, ld); sc.collection.objects.link(lo); lo.location = loc
        lo.rotation_euler = (Vector((0, 0, 0.5)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cd = bpy.data.cameras.new("cam"); cd.lens = 50
    cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
    views = {
        "front34": ((5.6, -4.4, 1.5), (0.3, 0, 0.45)),
        "rear34": ((-5.4, -4.2, 1.6), (-0.3, 0, 0.5)),
        "side": ((0.0, -8.5, 0.9), (0.0, 0, 0.55)),
        "front": ((7.5, 0.0, 0.9), (0, 0, 0.5)),
        "top": ((0.01, 0, 9), (0, 0, 0)),
    }
    out = []
    for v, (loc, tgt) in views.items():
        cam.location = loc
        cam.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        p = os.path.join(OUT, f"{name}_{v}.png")
        sc.render.filepath = p
        bpy.ops.render.render(write_still=True)
        out.append(p)
    bpy.data.objects.remove(go)
    return out
