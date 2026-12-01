# cabin: the shared interior kit for RBXfun cars (sculpted pieces that read as a real cabin from the driver's seat).
# Coordinates as in the car scripts: metres, x forward, y left (left-hand drive: the driver sits at +DY), z up.
# Every builder takes explicit positions, so each car keeps its own dash shape and packaging.
# Materials it adds: Alcantara, Stitch, Button, Carpet, Glow, Screen (the car script defines the rest).
import math
import bpy, bmesh
from mathutils import Vector, Matrix
import gunlib as G
import carkit as K


def materials():
    G.mat("Alcantara", (0.028, 0.028, 0.030), metal=0.0, rough=0.95)
    G.mat("Stitch", (0.42, 0.40, 0.37), metal=0.0, rough=0.6)
    G.mat("Button", (0.018, 0.018, 0.020), metal=0.15, rough=0.35)
    G.mat("Carpet", (0.016, 0.016, 0.017), metal=0.0, rough=1.0)
    G.mat("Screen", (0.004, 0.005, 0.006), metal=0.0, rough=0.04)
    m = G.mat("Glow", (0.10, 0.30, 1.0), metal=0.0, rough=0.5)
    p = m.node_tree.nodes.get("Principled BSDF")
    if "Emission Color" in p.inputs:
        p.inputs["Emission Color"].default_value = (0.15, 0.4, 1.0, 1); p.inputs["Emission Strength"].default_value = 3.0


M = lambda n: G._mats[n]


def xf(o, mat4):
    o.data.transform(mat4)
    return o


def torus(name, centre, normal, R, r, mat, group, U=48, V=8, a0=0.0, a1=2 * math.pi, rfun=None, pfun=None):
    """Tube around a circle of radius R (in the plane normal to `normal`). rfun(a) scales the tube, pfun(a, p) can bend the path."""
    n = Vector(normal).normalized()
    # a fixed basis: angle 0 points along the horizontal (y for a wheel facing x), pi/2 straight up
    u = Vector((0, 0, 1)).cross(n) if abs(n.z) < 0.9 else Vector((1, 0, 0))
    u.normalize()
    v = n.cross(u)
    closed = abs((a1 - a0) - 2 * math.pi) < 1e-6
    bm = bmesh.new()
    rings = []
    steps = U if closed else U + 1
    for i in range(steps):
        a = a0 + (a1 - a0) * i / U
        c = u * math.cos(a) * R + v * math.sin(a) * R
        if pfun:
            c = pfun(a, c)
        radial = c.normalized() if c.length > 1e-6 else u
        rr = r * (rfun(a) if rfun else 1.0)
        rings.append([bm.verts.new(Vector(centre) + c + radial * math.cos(2 * math.pi * j / V) * rr + n * math.sin(2 * math.pi * j / V) * rr) for j in range(V)])
    for i in range(len(rings) - (0 if closed else 1)):
        A, B = rings[i], rings[(i + 1) % len(rings)]
        for j in range(V):
            bm.faces.new((A[j], B[j], B[(j + 1) % V], A[(j + 1) % V]))
    if not closed:
        bm.faces.new(list(reversed(rings[0]))); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(M(mat)); o["group"] = group
    return o


def line(name, p0, p1, r, mat="Stitch", group="Stitch", segs=6):
    return G.cyl(name, p0, p1, r, M(mat), group, segs=segs, bevel=0)


# ----------------------------------------------------------------------------- vents
def vent_round(name, c, r, facing=(-1, 0, 0)):
    """Eyeball vent on a face looking along `facing` (toward the cabin): bezel ring, dark throat, eyeball with vanes."""
    c, f = Vector(c), Vector(facing).normalized()
    torus(name + "_bezel", c + f * 0.004, f, r, 0.007, "Trim", "Trim", U=32, V=6)
    G.cyl(name + "_throat", c - f * 0.03, c + f * 0.002, r - 0.002, M("Under"), "Under", segs=28, bevel=0)
    G.cyl(name + "_ball", c - f * 0.004, c + f * 0.006, r * 0.78, M("Carbon"), "Carbon", segs=28, bevel=0.002)
    up = Vector((0, 0, 1)); side = f.cross(up).normalized()
    for k in (-1, 0, 1):
        p = c + f * 0.008 + up * (k * r * 0.32)
        G.cyl(f"{name}_vane{k}", p - side * r * 0.7, p + side * r * 0.7, 0.0022, M("Metal"), "Metal", segs=6, bevel=0)
    G.cyl(name + "_knob", c + f * 0.006, c + f * 0.016, 0.008, M("Metal"), "Metal", segs=12, bevel=0.001)


def vent_rect(name, x, y0, y1, z0, z1, vanes=4):
    """Slatted vent in a face at x (facing -x): frame, dark throat, horizontal vanes and a thumb tab."""
    G.box(name + "_frame", x - 0.006, x + 0.004, y0, y1, z0, z1, M("Trim"), "Trim", bevel=0.003)
    G.box(name + "_throat", x - 0.008, x + 0.03, y0 + 0.008, y1 - 0.008, z0 + 0.008, z1 - 0.008, M("Under"), "Under", bevel=0)
    for k in range(vanes):
        z = z0 + 0.012 + (z1 - z0 - 0.024) * (k + 0.5) / vanes
        G.box(f"{name}_vane{k}", x - 0.012, x + 0.004, y0 + 0.01, y1 - 0.01, z - 0.002, z + 0.002, M("Carbon"), "Carbon", bevel=0)
    ym, zm = (y0 + y1) / 2, (z0 + z1) / 2
    G.box(name + "_tab", x - 0.018, x - 0.008, ym - 0.008, ym + 0.008, zm - 0.004, zm + 0.004, M("Metal"), "Metal", bevel=0.001)


# ----------------------------------------------------------------------------- centre stack
def head_unit(name, x, y, z, w, h, style="90s"):
    """Radio / head unit face at x (facing -x). Returns (centre, size) of the display window for the game's screen overlay."""
    G.box(name + "_face", x - 0.008, x + 0.02, y - w / 2, y + w / 2, z - h / 2, z + h / 2, M("Button"), "Button", bevel=0.004)
    if style == "00s":
        sw, sh, sz = w * 0.70, h * 0.78, z
    else:
        sw, sh, sz = w * 0.42, h * 0.32, z + h * 0.18
    G.box(name + "_screen", x - 0.0095, x - 0.006, y - sw / 2, y + sw / 2, sz - sh / 2, sz + sh / 2, M("Screen"), "Screen", bevel=0)
    for side in (-1, 1):
        ky = y + side * (w / 2 - 0.028)
        G.cyl(f"{name}_knob{side}", (x - 0.008, ky, z), (x - 0.024, ky, z), 0.014, M("Metal"), "Metal", segs=18, bevel=0.002)
    if style != "00s":
        G.box(name + "_slot", x - 0.0095, x - 0.006, y - w * 0.3, y + w * 0.3, z - h * 0.18 - 0.003, z - h * 0.18 + 0.003, M("Under"), "Under", bevel=0)
        for k in range(6):
            by = y - w * 0.27 + k * (w * 0.54 / 5)
            G.box(f"{name}_preset{k}", x - 0.013, x - 0.007, by - 0.011, by + 0.011, z - h * 0.42, z - h * 0.32, M("Metal"), "Metal", bevel=0.001)
    return (x - 0.0096, y, sz), (sw, sh)


def climate(name, x, y, z, w, h):
    G.box(name + "_panel", x - 0.006, x + 0.02, y - w / 2, y + w / 2, z - h / 2, z + h / 2, M("Button"), "Button", bevel=0.004)
    for k in (-1, 0, 1):
        ky = y + k * w * 0.32
        torus(f"{name}_ring{k}", (x - 0.007, ky, z), (-1, 0, 0), 0.021, 0.0028, "Chrome", "Chrome", U=24, V=6)
        G.cyl(f"{name}_knob{k}", (x - 0.006, ky, z), (x - 0.026, ky, z), 0.018, M("Button"), "Button", segs=20, bevel=0.003)
        G.box(f"{name}_tick{k}", x - 0.027, x - 0.025, ky - 0.0015, ky + 0.0015, z + 0.006, z + 0.016, M("Stitch"), "Stitch", bevel=0)


def hazard(name, x, y, z):
    G.box(name, x - 0.012, x + 0.004, y - 0.016, y + 0.016, z - 0.011, z + 0.011, M("Button"), "Button", bevel=0.003)
    # red warning triangle (drawn in x/z, then turned to face the cabin)
    tri = G.profile(name + "_tri", [(-0.007, -0.005), (0.007, -0.005), (0.0, 0.007)], -0.0006, 0.0006, M("Tail"), "Tail", bevel=0)
    xf(tri, Matrix.Translation((x - 0.0125, y, z)) @ Matrix.Rotation(math.radians(90), 4, "Z"))


# ----------------------------------------------------------------------------- console
def gear_lever(name, x, y, z, style="90s"):
    G.cyl(name + "_boot", (x, y, z), (x - 0.01, y, z + 0.06), 0.065, M("Leather"), "Leather", r1=0.024, segs=24, bevel=0.004)
    torus(name + "_ring", (x, y, z + 0.004), (0, 0, 1), 0.066, 0.005, "Chrome", "Chrome", U=32, V=6)
    G.cyl(name + "_shaft", (x - 0.01, y, z + 0.05), (x - 0.03, y, z + 0.17), 0.008, M("Metal"), "Metal", segs=10, bevel=0)
    top = Vector((x - 0.032, y, z + 0.175))
    if style == "00s":
        G.cyl(name + "_knob", top - Vector((0, 0, 0.02)), top + Vector((0, 0, 0.035)), 0.026, M("Metal"), "Metal", r1=0.028, segs=24, bevel=0.012)
    else:
        G.cyl(name + "_knob", top - Vector((0, 0, 0.02)), top + Vector((0, 0, 0.035)), 0.025, M("Leather"), "Leather", segs=24, bevel=0.014)
    G.cyl(name + "_pattern", top + Vector((0, 0, 0.034)), top + Vector((0, 0, 0.037)), 0.016, M("Metal"), "Metal", segs=20, bevel=0)


def handbrake(name, x, y, z, length=0.26):
    lever = G.box(name, -length, 0, -0.018, 0.018, -0.016, 0.016, M("Leather"), "Leather", bevel=0.012)
    btn = G.cyl(name + "_btn", (0.0, 0, 0), (0.016, 0, 0), 0.009, M("Chrome"), "Chrome", segs=14, bevel=0.002)
    for o in (lever, btn):
        xf(o, Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(-14), 4, "Y"))
    G.box(name + "_gaiter", x - length - 0.02, x - length * 0.35, y - 0.03, y + 0.03, z - 0.04, z - 0.012, M("Leather"), "Leather", bevel=0.01)


def cupholders(name, x, y, z):
    G.box(name + "_plate", x - 0.09, x + 0.09, y - 0.05, y + 0.05, z - 0.006, z + 0.002, M("Trim"), "Trim", bevel=0.004)
    for k in (-1, 1):
        G.cyl(f"{name}_{k}", (x + k * 0.045, y, z - 0.07), (x + k * 0.045, y, z + 0.003), 0.036, M("Under"), "Under", segs=24, bevel=0)
        torus(f"{name}_lip{k}", (x + k * 0.045, y, z + 0.003), (0, 0, 1), 0.037, 0.003, "Chrome", "Chrome", U=24, V=5)


def armrest(name, x0, x1, half, z0, z1):
    G.box(name, x0, x1, -half, half, z0, z1, M("Leather"), "Leather", bevel=0.02)
    for s in (-1, 1):
        line(f"{name}_st{s}", (x0 + 0.02, s * (half - 0.012), z1 + 0.0005), (x1 - 0.02, s * (half - 0.012), z1 + 0.0005), 0.0012)


# ----------------------------------------------------------------------------- seats
def bucket_seat(name, y, xf_, xb, z0, zc, ztop, lean=-0.18, w=0.50, integrated_head=False, insert="Alcantara"):
    """Sport bucket: cushion + back with raised side and thigh bolsters, pleated centre inserts, stitched borders,
    a head restraint (separate on posts, or integrated with harness slots), and the seat base on rails."""
    h = w / 2
    # cushion
    G.profile(name + "_cush", [(xf_, z0), (xb, z0), (xb - 0.03, zc - 0.03), (xf_ - 0.03, zc), (xf_ + 0.03, zc - 0.05)], y - h, y + h, M("Leather"), "Leather", bevel=0.03, segs=3)
    G.profile(name + "_cushin", [(xf_ - 0.06, zc - 0.02), (xb + 0.02, zc - 0.045), (xb + 0.01, zc - 0.01), (xf_ - 0.06, zc + 0.012)], y - h * 0.52, y + h * 0.52, M(insert), insert, bevel=0.01, segs=2)
    for k in range(3):     # pleats across the cushion insert
        px = xb + 0.06 + k * (xf_ - xb - 0.14) / 2
        G.box(f"{name}_cpl{k}", px - 0.004, px + 0.004, y - h * 0.5, y + h * 0.5, zc - 0.01, zc + 0.016, M(insert), insert, bevel=0.003)
    for b in (-1, 1):      # thigh bolsters
        G.profile(f"{name}_thigh{b}", [(xf_ - 0.02, zc - 0.05), (xb + 0.03, zc - 0.06), (xb + 0.03, zc + 0.02), (xf_ - 0.05, zc + 0.05)],
                  y + b * (h - 0.05) - 0.05, y + b * (h - 0.05) + 0.05, M("Leather"), "Leather", bevel=0.025, segs=3)
        line(f"{name}_cst{b}", (xf_ - 0.05, y + b * h * 0.53, zc + 0.014), (xb + 0.03, y + b * h * 0.53, zc - 0.01), 0.0013)
    # back: front face runs from F0 (bottom) to F1 (top)
    F0, F1 = Vector((xb + 0.02, 0, z0 + 0.10)), Vector((xb + lean, 0, ztop))
    T = 0.12

    def F(t, out=0.0):
        p = F0 + (F1 - F0) * t
        d = (F1 - F0).normalized()
        nrm = Vector((d.z, 0, -d.x))                        # forward normal of the back face
        return p + nrm * out
    back = [(F(0).x, F(0).z), (F(1).x, F(1).z), (F(1, -T).x, F(1, -T).z + 0.01), (F(0, -T).x, F(0, -T).z - 0.03)]
    G.profile(name + "_back", back, y - h * 0.92, y + h * 0.92, M("Leather"), "Leather", bevel=0.03, segs=3)
    ins = [(F(0.06, 0.006).x, F(0.06, 0.006).z), (F(0.8, 0.006).x, F(0.8, 0.006).z), (F(0.8, -0.03).x, F(0.8, -0.03).z), (F(0.06, -0.03).x, F(0.06, -0.03).z)]
    G.profile(name + "_backin", ins, y - h * 0.5, y + h * 0.5, M(insert), insert, bevel=0.008, segs=2)
    for k in range(4):     # horizontal pleats
        t = 0.18 + k * 0.16
        a, b2 = F(t - 0.012, 0.016), F(t + 0.012, 0.016)
        G.profile(f"{name}_bpl{k}", [(a.x, a.z), (b2.x, b2.z), (b2.x - 0.02, b2.z), (a.x - 0.02, a.z)], y - h * 0.48, y + h * 0.48, M(insert), insert, bevel=0.004, segs=1)
    for b in (-1, 1):      # side bolsters wrap forward round the shoulders
        bol = [(F(0.0, 0.02).x, F(0.0, 0.02).z), (F(0.72, 0.075).x, F(0.72, 0.075).z), (F(0.86, 0.02).x, F(0.86, 0.02).z), (F(0.86, -0.06).x, F(0.86, -0.06).z), (F(0.0, -0.06).x, F(0.0, -0.06).z)]
        G.profile(f"{name}_bol{b}", bol, y + b * (h - 0.05) - 0.05, y + b * (h - 0.05) + 0.05, M("Leather"), "Leather", bevel=0.028, segs=3)
        p0, p1 = F(0.06, 0.008), F(0.8, 0.008)
        line(f"{name}_bst{b}", (p0.x, y + b * h * 0.52, p0.z), (p1.x, y + b * h * 0.52, p1.z), 0.0013)
    # head restraint
    if integrated_head:
        top = F(1.0)
        hx, hz = top.x, top.z
        G.profile(name + "_head", [(hx + 0.02, hz - 0.02), (hx - 0.03, hz + 0.20), (hx - 0.13, hz + 0.20), (hx - 0.10, hz - 0.03)], y - h * 0.55, y + h * 0.55, M("Leather"), "Leather", bevel=0.03, segs=3)
        for s in (-1, 1):
            G.box(f"{name}_slot{s}", hx - 0.09, hx + 0.012, y + s * 0.07 - 0.022, y + s * 0.07 + 0.022, hz + 0.02, hz + 0.075, M("Under"), "Under", bevel=0.004)
    else:
        top = F(1.0)
        for s in (-1, 1):
            G.cyl(f"{name}_post{s}", (top.x - 0.05, y + s * 0.06, top.z - 0.02), (top.x - 0.05, y + s * 0.06, top.z + 0.06), 0.006, M("Chrome"), "Chrome", segs=10, bevel=0)
        G.profile(name + "_head", [(top.x + 0.0, top.z + 0.05), (top.x - 0.02, top.z + 0.21), (top.x - 0.10, top.z + 0.21), (top.x - 0.10, top.z + 0.05)], y - 0.13, y + 0.13, M("Leather"), "Leather", bevel=0.035, segs=3)
    # base, rails and the recline lever
    G.box(name + "_base", xb + 0.02, xf_ - 0.04, y - h * 0.8, y + h * 0.8, z0 - 0.07, z0 + 0.005, M("Trim"), "Trim", bevel=0.01)
    for s in (-1, 1):
        G.box(f"{name}_rail{s}", xb - 0.06, xf_ + 0.06, y + s * h * 0.62 - 0.012, y + s * h * 0.62 + 0.012, z0 - 0.095, z0 - 0.065, M("Metal"), "Metal", bevel=0.002)
    G.box(name + "_recline", xb + 0.0, xb + 0.09, y - h - 0.012, y - h + 0.004, z0 + 0.02, z0 + 0.04, M("Button"), "Button", bevel=0.005)


def seatbelt(name, top, bottom, width=0.045):
    """Retracted belt: webbing hanging down the B-pillar, guide loop at the top, anchor at the bottom."""
    top, bottom = Vector(top), Vector(bottom)
    d = bottom - top
    o = G.box(name, -width / 2, width / 2, -0.0015, 0.0015, 0.0, d.length, M("Button"), "Button", bevel=0)
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    xf(o, Matrix.Translation(top) @ rot)
    G.box(name + "_guide", top.x - 0.03, top.x + 0.03, top.y - 0.012, top.y + 0.012, top.z - 0.02, top.z + 0.03, M("Trim"), "Trim", bevel=0.006)
    G.box(name + "_anchor", bottom.x - 0.025, bottom.x + 0.025, bottom.y - 0.01, bottom.y + 0.01, bottom.z - 0.02, bottom.z + 0.02, M("Metal"), "Metal", bevel=0.004)


def buckle(name, x, y, z):
    G.box(name + "_stalk", x - 0.012, x + 0.012, y - 0.01, y + 0.01, z - 0.10, z, M("Button"), "Button", bevel=0.004)
    G.box(name, x - 0.02, x + 0.02, y - 0.013, y + 0.013, z - 0.005, z + 0.05, M("Chrome"), "Chrome", bevel=0.006)
    G.box(name + "_red", x - 0.008, x + 0.008, y - 0.0135, y + 0.0135, z + 0.03, z + 0.042, M("Tail"), "Tail", bevel=0.002)


# ----------------------------------------------------------------------------- doors
def door_card(name, side, y_in, x0, x1, z0, z1, accent="Leather"):
    """Inner door panel: base card, upper rail, padded armrest with stitching, chrome pull in a recess, window
    switches, speaker grille, map pocket, lock pin and the red courtesy reflector. y_in = the card's cabin face."""
    s = side
    ty = lambda d: y_in - s * d          # d = distance into the cabin from the card face

    def yb(d0, d1):
        a, b = ty(d0), ty(d1)
        return min(a, b), max(a, b)
    G.box(name + "_card", x0, x1, *yb(-0.03, 0.0), z0, z1, M("Interior"), "Interior", bevel=0.02)
    G.box(name + "_rail", x0 + 0.02, x1 - 0.02, *yb(-0.005, 0.03), z1 - 0.06, z1 - 0.01, M("Trim"), "Trim", bevel=0.012)
    G.box(name + "_upper", x0 + 0.03, x1 - 0.05, *yb(-0.005, 0.012), z1 - 0.26, z1 - 0.07, M(accent), accent, bevel=0.01)
    # armrest
    ax0, ax1, az = x0 + 0.22, x1 - 0.18, z0 + 0.30
    G.profile(name + "_arm", [(ax0, az - 0.05), (ax1, az - 0.05), (ax1 + 0.04, az + 0.02), (ax0, az + 0.035)], *yb(0.0, 0.075), M("Leather"), "Leather", bevel=0.018, segs=3)
    line(name + "_armst", (ax0 + 0.02, ty(0.06), az + 0.034), (ax1 - 0.01, ty(0.06), az + 0.03), 0.0012)
    # window switches on the armrest front
    G.box(name + "_swpanel", ax1 - 0.12, ax1 - 0.01, *yb(0.02, 0.07), az + 0.03, az + 0.042, M("Button"), "Button", bevel=0.003)
    for k in range(2):
        G.box(f"{name}_sw{k}", ax1 - 0.105 + k * 0.05, ax1 - 0.07 + k * 0.05, *yb(0.03, 0.058), az + 0.04, az + 0.05, M("Metal"), "Metal", bevel=0.002)
    # pull handle in a recess
    hx, hz = x1 - 0.20, z1 - 0.13
    G.box(name + "_cup", hx - 0.07, hx + 0.03, *yb(-0.004, 0.006), hz - 0.025, hz + 0.025, M("Under"), "Under", bevel=0.008)
    G.box(name + "_pull", hx - 0.06, hx + 0.02, *yb(0.004, 0.016), hz - 0.008, hz + 0.008, M("Chrome"), "Chrome", bevel=0.005)
    # speaker grille low at the front
    sc = Vector((x1 - 0.14, ty(0.004), z0 + 0.13))
    nrm = Vector((0, -s, 0))
    G.cyl(name + "_spk", sc - nrm * 0.004, sc + nrm * 0.004, 0.075, M("Carbon"), "Carbon", segs=32, bevel=0.002)
    torus(name + "_spkring", sc + nrm * 0.004, nrm, 0.077, 0.004, "Chrome", "Chrome", U=32, V=6)
    for k, rr in enumerate((0.05, 0.028)):
        torus(f"{name}_spkr{k}", sc + nrm * 0.005, nrm, rr, 0.0025, "Trim", "Trim", U=28, V=5)
    # map pocket and the bits along the edges
    G.box(name + "_pocket", x0 + 0.08, x1 - 0.26, *yb(0.0, 0.05), z0 + 0.04, z0 + 0.16, M("Carbon"), "Carbon", bevel=0.012)
    G.cyl(name + "_lock", (x0 + 0.08, ty(0.02), z1 - 0.01), (x0 + 0.08, ty(0.02), z1 + 0.025), 0.006, M("Chrome"), "Chrome", segs=10, bevel=0.002)
    G.box(name + "_courtesy", x0 + 0.02, x0 + 0.12, *yb(-0.002, 0.004), z0 + 0.005, z0 + 0.03, M("Tail"), "Tail", bevel=0.003)
    # ambient strip under the armrest
    G.box(name + "_glow", ax0 + 0.02, ax1 - 0.02, *yb(0.0, 0.004), az - 0.056, az - 0.052, M("Glow"), "Glow", bevel=0)


# ----------------------------------------------------------------------------- roof
def roof_bits(name, x_front, z_roof, DY, half):
    """Rear-view mirror, sun visors, dome light and grab handles under the headliner."""
    G.cyl(name + "_mstem", (x_front - 0.03, 0, z_roof), (x_front - 0.05, 0, z_roof - 0.07), 0.008, M("Trim"), "Trim", segs=10, bevel=0)
    G.box(name + "_mhouse", x_front - 0.085, x_front - 0.045, -0.13, 0.13, z_roof - 0.12, z_roof - 0.06, M("Trim"), "Trim", bevel=0.015)
    G.box(name + "_mglass", x_front - 0.088, x_front - 0.084, -0.12, 0.12, z_roof - 0.113, z_roof - 0.067, M("Chrome"), "Chrome", bevel=0)
    for s in (-1, 1):
        y = s * DY
        G.box(f"{name}_visor{s}", x_front - 0.20, x_front - 0.03, y - 0.17, y + 0.17, z_roof - 0.028, z_roof - 0.008, M("Interior"), "Interior", bevel=0.009)
        G.cyl(f"{name}_vhinge{s}", (x_front - 0.04, y + s * 0.17, z_roof - 0.018), (x_front - 0.04, y + s * 0.2, z_roof - 0.004), 0.006, M("Trim"), "Trim", segs=8, bevel=0)
        G.box(f"{name}_vclip{s}", x_front - 0.05, x_front - 0.03, y - s * 0.19 - 0.012, y - s * 0.19 + 0.012, z_roof - 0.02, z_roof - 0.002, M("Trim"), "Trim", bevel=0.003)
        G.box(f"{name}_grab{s}", x_front - 0.62, x_front - 0.44, s * (half - 0.03) - 0.012, s * (half - 0.03) + 0.012, z_roof - 0.05, z_roof - 0.03, M("Trim"), "Trim", bevel=0.008)
    G.box(name + "_dome", x_front - 0.36, x_front - 0.26, -0.07, 0.07, z_roof - 0.012, z_roof - 0.002, M("Trim"), "Trim", bevel=0.004)
    G.box(name + "_domelens", x_front - 0.35, x_front - 0.27, -0.06, 0.06, z_roof - 0.014, z_roof - 0.01, M("Lens"), "Lens", bevel=0.002)


# ----------------------------------------------------------------------------- footwells
def pedals(name, x, y, z):
    for k, (dy, w, hgt) in enumerate(((0.10, 0.05, 0.06), (0.0, 0.07, 0.06), (-0.11, 0.06, 0.09))):   # clutch, brake, throttle
        py = y + dy
        G.box(f"{name}_pad{k}", x - 0.012, x, py - w / 2, py + w / 2, z, z + hgt, M("Metal"), "Metal", bevel=0.004)
        for r in range(3):
            G.box(f"{name}_grip{k}{r}", x - 0.016, x - 0.011, py - w / 2 + 0.006, py + w / 2 - 0.006, z + 0.012 + r * hgt / 3.2, z + 0.016 + r * hgt / 3.2, M("Rubber"), "Rubber", bevel=0)
        G.box(f"{name}_arm{k}", x, x + 0.015, py - 0.008, py + 0.008, z + hgt, z + hgt + 0.16, M("Button"), "Button", bevel=0.003)
    G.box(name + "_rest", x - 0.03, x + 0.03, y + 0.17, y + 0.23, z - 0.02, z + 0.11, M("Metal"), "Metal", bevel=0.006)


def floor_mat(name, x0, x1, y0, y1, z):
    G.box(name, x0, x1, y0, y1, z, z + 0.012, M("Carpet"), "Carpet", bevel=0.01)
    G.box(name + "_heel", x1 - 0.18, x1 - 0.06, (y0 + y1) / 2 - 0.08, (y0 + y1) / 2 + 0.08, z + 0.012, z + 0.017, M("Rubber"), "Rubber", bevel=0.004)


def footwell_glow(name, x, y0, y1, z):
    G.box(name, x - 0.004, x + 0.004, y0, y1, z - 0.003, z + 0.003, M("Glow"), "Glow", bevel=0)


# ----------------------------------------------------------------------------- steering column (body) and wheel (turns in the game)
def column(name, sw, length=0.20):
    cx, cy, cz, tilt = sw
    d = Matrix.Rotation(tilt, 4, "Y") @ Vector((1, 0, 0))
    c = Vector((cx, cy, cz))
    G.cyl(name + "_shroud", c + d * 0.05, c + d * (0.05 + length), 0.05, M("Interior"), "Interior", r1=0.06, segs=20, bevel=0.01)
    for s in (-1, 1):
        p = c + d * 0.08 + Vector((0, s * 0.05, 0))
        G.cyl(f"{name}_stalk{s}", p, p + Vector((-0.03, s * 0.10, 0.01)), 0.006, M("Button"), "Button", segs=8, bevel=0)
        G.cyl(f"{name}_stalktip{s}", p + Vector((-0.03, s * 0.10, 0.01)), p + Vector((-0.033, s * 0.12, 0.012)), 0.009, M("Button"), "Button", segs=10, bevel=0.002)
    G.cyl(name + "_key", c + d * 0.12 + Vector((0, -0.07, -0.02)), c + d * 0.10 + Vector((0, -0.07, -0.02)), 0.014, M("Chrome"), "Chrome", segs=14, bevel=0.002)


def steering_wheel(sw, style="90s", R=0.185, accent="Amber"):
    """Detailed wheel built about the origin, then moved onto the column at sw = (cx, cy, cz, tilt).
    Groups all start with 'Steering' so the car script exports them as the turning wheel."""
    cx, cy, cz, tilt = sw
    flat = style == "00s"

    def grips(a):        # thicker at 9 and 3 o'clock where the hands sit
        return 1.0 + 0.18 * (math.cos(a) ** 8)

    def bend(a, c):      # flat bottom
        if flat and c.z < -R * 0.80:
            c = Vector((c.x, c.y, -R * 0.80))
        return c
    torus("swrim", (0, 0, 0), (1, 0, 0), R, 0.018, "Leather", "Steering", U=72, V=18, rfun=grips, pfun=bend)
    # stitching just inside the rim, and the 12 o'clock marker
    torus("swstitch", (-0.004, 0, 0), (1, 0, 0), R - 0.017, 0.0016, "Stitch", "SteeringStitch", U=64, V=4, pfun=bend)
    torus("swmark", (0, 0, 0), (1, 0, 0), R, 0.0185, accent, "SteeringMark", U=6, V=18, a0=math.pi / 2 - 0.07, a1=math.pi / 2 + 0.07)
    # hub / airbag pad and badge
    G.cyl("swhub", (-0.05, 0, 0), (0.02, 0, 0), 0.068 if style != "80s" else 0.058, M("Interior"), "SteeringHub", segs=32, bevel=0.016)
    G.cyl("swbadge", (-0.052, 0, 0.0), (-0.048, 0, 0.0), 0.016, M("Chrome"), "SteeringBadge", segs=20, bevel=0.002)
    # spokes: left, right and bottom (the 80s wheel has slim metal spokes)
    spoke_mat, spoke_grp = ("Metal", "SteeringMetal") if style == "80s" else ("Interior", "SteeringHub")
    for a in (0, 180, 270):
        w = 0.022 if style == "80s" else (0.034 if a != 270 else 0.03)
        o = G.box(f"swspoke{a}", -0.016, 0.006, -w, w, 0.045, R - 0.012, M(spoke_mat), spoke_grp, bevel=0.006)
        xf(o, Matrix.Rotation(math.radians(a) - math.pi / 2, 4, "X"))
    if style != "80s":
        # button pads on the side spokes, and a satin trim insert on the bottom spoke
        for s in (-1, 1):
            for k in range(2):
                for j in range(2):
                    b = G.box(f"swbtn{s}{k}{j}", -0.03, -0.022, -0.012, 0.012, -0.009, 0.009, M("Button"), "SteeringButton", bevel=0.002)
                    xf(b, Matrix.Translation((0, s * (0.085 + j * 0.03), 0.012 - k * 0.026)))
        ins = G.box("swinsert", -0.024, -0.018, -0.016, 0.016, -(R - 0.03), -0.07, M("Metal"), "SteeringMetal", bevel=0.003)
    for ob in [o for o in bpy.context.scene.objects if str(o.get("group", "")).startswith("Steering")]:
        if not ob.get("_placed"):
            ob.data.transform(Matrix.Translation((cx, cy, cz)) @ Matrix.Rotation(tilt, 4, "Y"))
            ob["_placed"] = True
