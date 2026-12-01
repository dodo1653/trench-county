# Home kit for the Trench County houses (2026-10-20), on top of bkit. Studs, bkit axes: X across the lot (left/right from
# the street), Y into the lot (street at y < 0), Z up. Avatar scale: R6 is ~5 studs tall, a chair seat sits at 2.1, a table
# top at 2.9, a kitchen worktop at 3.6, doors are 5 x 9, rooms 11-12 high.
#   with at(x, y, z, rot):  build in a local frame (rot in degrees about Z, multiples of 90 for anything with a collider)
#   wall(...)               a wall with real openings (windows / doors), exterior skin + interior plaster skin, colliders
#   window(...) / door(...) frames, glazing bars, glass, sills; door leaves can be their own group (animated in Roblox)
#   gable / hip / flat roofs with slate courses, stairs with a ramp collider, and a furniture set (sofa, armchair, beds,
#   kitchen run with an espresso machine, dining set, bath, plants, lamps, art, rugs, shelves...)
# Markers (pos already in the lot frame): seats, beds, pcs, coffee, lights, lamps, ramps, locks, doors, garageDoors, bays,
# pools, interior, pad. export_house() merges each material group into MeshParts (split under 18k triangles each).
import sys, os, math, json, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Matrix, Vector
import bkit as K

XF = [Matrix.Identity(4)]
ROT = [0.0]


class at:
    """Build inside a local frame: translation (x, y, z) and a rotation about Z (degrees)."""
    def __init__(self, x=0.0, y=0.0, z=0.0, rot=0.0):
        self.m = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rot), 4, "Z")
        self.rot = rot

    def __enter__(self):
        self.before = set(o.name for o in bpy.data.objects)
        XF.append(XF[-1] @ self.m)
        ROT.append(ROT[-1] + self.rot)
        return self

    def __exit__(self, *a):
        XF.pop(); ROT.pop()
        for o in bpy.data.objects:
            if o.name not in self.before:
                o.matrix_world = self.m @ o.matrix_world


def wp(x, y, z):
    v = XF[-1] @ Vector((x, y, z))
    return [round(v.x, 4), round(v.y, 4), round(v.z, 4)]


def wdir(dx, dy):
    a = math.radians(ROT[-1])
    return [round(dx * math.cos(a) - dy * math.sin(a), 4), round(dx * math.sin(a) + dy * math.cos(a), 4)]


def mark(listname, x, y, z, facing=None, **extra):
    d = dict(pos=wp(x, y, z), **extra)
    if facing is not None:
        d["dir"] = wdir(*facing)
    K.MARKERS["lists"].setdefault(listname, []).append(d)


def boxmark(listname, x0, x1, y0, y1, z0, z1, **extra):
    a, b = wp(x0, y0, z0), wp(x1, y1, z1)
    K.MARKERS["lists"].setdefault(listname, []).append(dict(min=[min(a[i], b[i]) for i in range(3)], max=[max(a[i], b[i]) for i in range(3)], **extra))


def col(x0, x1, y0, y1, z0, z1, name="c"):
    a, b = wp(x0, y0, z0), wp(x1, y1, z1)
    K.collider(min(a[0], b[0]), max(a[0], b[0]), min(a[1], b[1]), max(a[1], b[1]), min(a[2], b[2]), max(a[2], b[2]), name)


def B(g, x0, x1, y0, y1, z0, z1, n="b", bev=0.0):
    return K.box(g, min(x0, x1), max(x0, x1), min(y0, y1), max(y0, y1), min(z0, z1), max(z0, z1), n, bevel=bev)


def C(g, p0, p1, r, segs=16, n="cyl", r1=None, cap=True):
    return K.cyl(g, p0, p1, r, segs, n, r1, cap)


# ------------------------------------------------------------------ walls with openings
def _split(a0, a1, holes):
    pts = sorted(set([a0, a1] + [h[0] for h in holes if a0 < h[0] < a1] + [h[1] for h in holes if a0 < h[1] < a1]))
    return list(zip(pts, pts[1:]))


def wall(axis, c, a0, a1, z0, z1, t=1.0, holes=(), out="Wall", inn="Plaster", inside=1, collide=True, skin=0.1):
    """axis 'x': runs along X at y = c; 'y': runs along Y at x = c. inside = +1/-1: which side is the room.
    holes: (a0, a1, z0, z1, kind) kind 'win' (glass: still collides) / 'door' (open) / 'gap' (open, no frame)."""
    holes = [h if len(h) == 5 else (*h, "win") for h in holes]
    for s0, s1 in _split(a0, a1, holes):
        mid = (s0 + s1) / 2
        blocked = sorted([(h[2], h[3]) for h in holes if h[0] <= mid <= h[1]])
        zs, z = [], z0
        for hz0, hz1 in blocked:
            if hz0 > z: zs.append((z, hz0))
            z = max(z, hz1)
        if z < z1: zs.append((z, z1))
        # the plaster skin's end face showed as a thin white line on outside corners and door/gate openings:
        # there the facing wraps the end over the skin (a full-thickness return) and the skin stops short of it
        def opening(a):
            return any(abs(h[0] - a) < 1e-4 or abs(h[1] - a) < 1e-4 for h in holes if h[4] != "win")
        cap0 = abs(s0 - a0) < 1e-4 or opening(s0)
        cap1 = abs(s1 - a1) < 1e-4 or opening(s1)
        e0 = s0 + (skin if cap0 else 0)
        e1 = s1 - (skin if cap1 else 0)
        for za, zb in zs:
            if inn:
                o0, o1 = (c - t / 2, c + t / 2 - skin) if inside > 0 else (c - t / 2 + skin, c + t / 2)
                i0, i1 = (c + t / 2 - skin, c + t / 2) if inside > 0 else (c - t / 2, c - t / 2 + skin)
                caps = ([(s0, e0)] if cap0 else []) + ([(e1, s1)] if cap1 else [])
                if axis == "x":
                    B(out, s0, s1, o0, o1, za, zb, "wall"); B(inn, e0, e1, i0, i1, za, zb, "wallIn")
                    for u0, u1 in caps: B(out, u0, u1, i0, i1, za, zb, "wall")
                else:
                    B(out, o0, o1, s0, s1, za, zb, "wall"); B(inn, i0, i1, e0, e1, za, zb, "wallIn")
                    for u0, u1 in caps: B(out, i0, i1, u0, u1, za, zb, "wall")
            else:
                if axis == "x":
                    B(out, s0, s1, c - t / 2, c + t / 2, za, zb, "wall")
                else:
                    B(out, c - t / 2, c + t / 2, s0, s1, za, zb, "wall")
        if collide:
            dz = sorted([(h[2], h[3]) for h in holes if h[0] <= mid <= h[1] and h[4] != "win"])
            zc, z = [], z0
            for hz0, hz1 in dz:
                if hz0 > z: zc.append((z, hz0))
                z = max(z, hz1)
            if z < z1: zc.append((z, z1))
            for za, zb in zc:
                if axis == "x": col(s0, s1, c - t / 2, c + t / 2, za, zb, "wall")
                else: col(c - t / 2, c + t / 2, s0, s1, za, zb, "wall")


def window(axis, c, a0, a1, z0, z1, t=1.0, rows=2, cols=2, frame="Trim", sill="Sill", inside=1, curtains=None, sillOut=0.5):
    """Frame, glazing bars and a pane inside a wall hole; a sill outside; optional curtains (group) inside."""
    fw = 0.25
    def bx(g, u0, u1, v0, v1, w0, w1, n):   # u along the wall, v across (thickness), w up
        if axis == "x": B(g, u0, u1, c + v0, c + v1, w0, w1, n)
        else: B(g, c + v0, c + v1, u0, u1, w0, w1, n)
    o = -inside   # the outside direction across the wall
    bx(frame, a0, a1, -0.18, 0.18, z0, z0 + fw, "frame"); bx(frame, a0, a1, -0.18, 0.18, z1 - fw, z1, "frame")
    bx(frame, a0, a0 + fw, -0.18, 0.18, z0, z1, "frame"); bx(frame, a1 - fw, a1, -0.18, 0.18, z0, z1, "frame")
    for k in range(1, cols):
        u = a0 + (a1 - a0) * k / cols
        bx(frame, u - 0.06, u + 0.06, -0.12, 0.12, z0, z1, "bar")
    for k in range(1, rows):
        w = z0 + (z1 - z0) * k / rows
        bx(frame, a0, a1, -0.12, 0.12, w - 0.06, w + 0.06, "bar")
    bx("Glass", a0 + fw, a1 - fw, -0.03, 0.03, z0 + fw, z1 - fw, "pane")
    if sill:
        v0, v1 = (o * (t / 2 + sillOut), o * 0.1) if o > 0 else (o * 0.1, o * (t / 2 + sillOut))
        bx(sill, a0 - 0.3, a1 + 0.3, min(v0, v1), max(v0, v1), z0 - 0.35, z0, "sill")
        bx(sill, a0 - 0.1, a1 + 0.1, min(inside * 0.1, inside * (t / 2 + 0.25)), max(inside * 0.1, inside * (t / 2 + 0.25)), z0 - 0.2, z0, "stool")
    if curtains:
        for side in (-1, 1):
            u = a0 - 0.6 if side < 0 else a1 + 0.6
            uu = (u - 1.1, u + 0.2) if side < 0 else (u - 0.2, u + 1.1)
            for k in range(4):
                du = (uu[1] - uu[0]) / 4
                dv = 0.12 if k % 2 == 0 else 0.0
                bx(curtains, uu[0] + k * du, uu[0] + (k + 1) * du, inside * (t / 2 + 0.25 + dv), inside * (t / 2 + 0.45 + dv), 0.6 if z0 < 2 else z0 - 1.6, z1 + 0.8, "curtain")
        bx("Metal", a0 - 1.8, a1 + 1.8, inside * (t / 2 + 0.55), inside * (t / 2 + 0.65), z1 + 0.9, z1 + 1.0, "rail")


def door(axis, c, a0, a1, z0, z1, leaf="Door", frame="Trim", inside=1, t=1.0, panels=True, glass=False, key=None, swing=1):
    """A door in a wall hole: architrave both faces, a closed leaf (own group if it is to be animated), handle.
    key: marker name (doors list) with the hinge, for Roblox to swing it (swing = +1/-1 direction)."""
    def bx(g, u0, u1, v0, v1, w0, w1, n):
        if axis == "x": B(g, u0, u1, c + v0, c + v1, w0, w1, n)
        else: B(g, c + v0, c + v1, u0, u1, w0, w1, n)
    for s in (-1, 1):
        v0, v1 = (t / 2, t / 2 + 0.12) if s > 0 else (-t / 2 - 0.12, -t / 2)
        bx(frame, a0 - 0.45, a0, v0, v1, z0, z1 + 0.45, "arch"); bx(frame, a1, a1 + 0.45, v0, v1, z0, z1 + 0.45, "arch")
        bx(frame, a0 - 0.45, a1 + 0.45, v0, v1, z1, z1 + 0.45, "arch")
    bx(frame, a0, a0 + 0.12, -t / 2, t / 2, z0, z1, "lining"); bx(frame, a1 - 0.12, a1, -t / 2, t / 2, z0, z1, "lining")
    bx(frame, a0, a1, -t / 2, t / 2, z1 - 0.12, z1, "lining")
    if leaf:
        L0, L1 = a0 + 0.12, a1 - 0.12
        bx(leaf, L0, L1, -0.17, 0.17, z0 + 0.05, z1 - 0.12, "leaf")
        if panels:
            for (w0, w1) in ((z0 + 0.8, z0 + (z1 - z0) * 0.45), (z0 + (z1 - z0) * 0.52, z1 - 0.8)):
                for s in (-1, 1):
                    if glass and w0 > z0 + 2:
                        bx("Glass", L0 + 0.6, L1 - 0.6, -0.05, 0.05, w0, w1, "doorGlass")
                    else:
                        bx(leaf, L0 + 0.6, L1 - 0.6, s * 0.17, s * 0.23, w0, w1, "panel")
        hz = z0 + 3.6
        hu = L1 - 0.5 if swing > 0 else L0 + 0.5
        for s in (-1, 1):
            bx("Brass", hu - 0.08, hu + 0.08, s * 0.17, s * 0.32, hz - 0.08, hz + 0.08, "knobNeck")
            bx("Brass", hu - 0.22, hu + 0.22, s * 0.3, s * 0.38, hz - 0.22, hz + 0.22, "knob")
        if key:
            hinge_u = L0 if swing > 0 else L1
            hp = wp(hinge_u, c, z0) if axis == "x" else wp(c, hinge_u, z0)
            K.MARKERS["lists"].setdefault("doors", []).append(dict(key=key, group=leaf, hinge=hp, axis=axis, swing=swing, inside=inside, rot=ROT[-1]))


# ------------------------------------------------------------------ floors, ceilings, skirting
def slab(g, x0, x1, y0, y1, z0, z1, n="slab"):
    B(g, x0, x1, y0, y1, z0, z1, n)


def skirting(x0, x1, y0, y1, z, g="Skirt", h=0.5):
    B(g, x0, x1, y0, y0 + 0.08, z, z + h, "skirt"); B(g, x0, x1, y1 - 0.08, y1, z, z + h, "skirt")
    B(g, x0, x0 + 0.08, y0, y1, z, z + h, "skirt"); B(g, x1 - 0.08, x1, y0, y1, z, z + h, "skirt")


def cornice(x0, x1, y0, y1, z, g="Ceiling", h=0.45):
    B(g, x0, x1, y0, y0 + 0.3, z - h, z, "cornice"); B(g, x0, x1, y1 - 0.3, y1, z - h, z, "cornice")
    B(g, x0, x0 + 0.3, y0, y1, z - h, z, "cornice"); B(g, x1 - 0.3, x1, y0, y1, z - h, z, "cornice")


# ------------------------------------------------------------------ roofs
def gable_roof(x0, x1, y0, y1, eave, rise, g="Roof", over=1.4, courses=0.75, along="x", fascia="Trim", gableg=None, gablet=1.0):
    """Ridge along X (along='x') or Y. Slate courses as small laps down each slope; optional gable end walls."""
    if along == "x":
        yc = (y0 + y1) / 2; half = (y1 - y0) / 2 + over
        L = math.hypot(half, rise)
        for s in (-1, 1):
            ye = yc + s * half
            K.prism_yz(g, [(yc, eave + rise + 0.3), (ye, eave - over * rise / half + 0.3), (ye, eave - over * rise / half), (yc, eave + rise)], x0 - over, x1 + over, "roof")
            n = int(L / courses)
            for k in range(1, n):
                f = k / n
                yy, zz = yc + s * half * f, eave + rise - (rise + over * rise / half) * f + 0.3
                K.prism_yz(g, [(yy - s * 0.0, zz + 0.0), (yy + s * 0.06, zz - 0.05), (yy + s * 0.06, zz + 0.1)], x0 - over, x1 + over, "course")
            B(fascia, x0 - over, x1 + over, ye - 0.12 if s > 0 else ye, ye if s > 0 else ye + 0.12, eave - over * rise / half - 0.6, eave - over * rise / half + 0.3, "fascia")
        B(g, x0 - over - 0.1, x1 + over + 0.1, yc - 0.45, yc + 0.45, eave + rise + 0.15, eave + rise + 0.6, "ridge")
        if gableg:
            for xg in (x0, x1):
                K.prism_yz(gableg, [(y0, eave), (y1, eave), (yc, eave + rise)], xg - gablet / 2 if xg == x0 else xg - gablet / 2, xg + gablet / 2, "gable")
        col(x0 - over, x1 + over, y0 - over, y1 + over, eave, eave + rise + 0.6, "roof")
    else:
        xc = (x0 + x1) / 2; half = (x1 - x0) / 2 + over
        L = math.hypot(half, rise)
        for s in (-1, 1):
            xe = xc + s * half
            K.prism_xz(g, [(xc, eave + rise + 0.3), (xe, eave - over * rise / half + 0.3), (xe, eave - over * rise / half), (xc, eave + rise)], y0 - over, y1 + over, "roof")
            n = int(L / courses)
            for k in range(1, n):
                f = k / n
                xx, zz = xc + s * half * f, eave + rise - (rise + over * rise / half) * f + 0.3
                K.prism_xz(g, [(xx, zz), (xx + s * 0.06, zz - 0.05), (xx + s * 0.06, zz + 0.1)], y0 - over, y1 + over, "course")
            B(fascia, xe - 0.12 if s > 0 else xe, xe if s > 0 else xe + 0.12, y0 - over, y1 + over, eave - over * rise / half - 0.6, eave - over * rise / half + 0.3, "fascia")
        B(g, xc - 0.45, xc + 0.45, y0 - over - 0.1, y1 + over + 0.1, eave + rise + 0.15, eave + rise + 0.6, "ridge")
        if gableg:
            for yg in (y0, y1):
                K.prism_xz(gableg, [(x0, eave), (x1, eave), (xc, eave + rise)], yg - gablet / 2, yg + gablet / 2, "gable")
        col(x0 - over, x1 + over, y0 - over, y1 + over, eave, eave + rise + 0.6, "roof")


def hip_roof(x0, x1, y0, y1, eave, rise, g="Roof", over=1.6, fascia="Trim", courses=0.8):
    """Hipped roof, ridge along the longer side."""
    X0, X1, Y0, Y1 = x0 - over, x1 + over, y0 - over, y1 + over
    w, d = X1 - X0, Y1 - Y0
    ze = eave - over * rise / (min(w, d) / 2)
    bm = bmesh.new()
    if w >= d:
        r = d / 2
        a, b = Vector((X0 + r, (Y0 + Y1) / 2, eave + rise)), Vector((X1 - r, (Y0 + Y1) / 2, eave + rise))
    else:
        r = w / 2
        a, b = Vector(((X0 + X1) / 2, Y0 + r, eave + rise)), Vector(((X0 + X1) / 2, Y1 - r, eave + rise))
    c0, c1, c2, c3 = Vector((X0, Y0, ze)), Vector((X1, Y0, ze)), Vector((X1, Y1, ze)), Vector((X0, Y1, ze))
    vs = [bm.verts.new(v) for v in (c0, c1, c2, c3, a, b)]
    V0, V1, V2, V3, A, Bv = vs
    if w >= d:
        faces = [(V0, V1, Bv, A), (V1, V2, Bv), (V2, V3, A, Bv), (V3, V0, A)]
    else:
        faces = [(V0, V1, A), (V1, V2, Bv, A), (V2, V3, Bv), (V3, V0, A, Bv)]
    for f in faces: bm.faces.new(f)
    bm.faces.new((V3, V2, V1, V0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # thickness: lift a copy 0.3
    ob = K._link("hip", bm, g)
    m = ob.modifiers.new("solid", "SOLIDIFY"); m.thickness = 0.35; m.offset = 1
    # course lines: rings of thin strips parallel to the eaves, rising up the roof
    n = int((rise + 1) / (courses * rise / math.hypot(r, rise)))
    for k in range(1, n):
        f = k / n
        z = ze + (eave + rise - ze) * f + 0.36
        inset = r * f
        xa, xb, ya, yb = X0 + inset, X1 - inset, Y0 + inset, Y1 - inset
        if xb - xa < 0.5 or yb - ya < 0.5: break
        for (p0, p1) in (((xa, ya), (xb, ya)), ((xb, ya), (xb, yb)), ((xb, yb), (xa, yb)), ((xa, yb), (xa, ya))):
            C(g, (p0[0], p0[1], z), (p1[0], p1[1], z), 0.05, 4, "course")
    for (p0, p1) in (((X0, Y0), (X1, Y0)), ((X1, Y0), (X1, Y1)), ((X1, Y1), (X0, Y1)), ((X0, Y1), (X0, Y0))):
        B(fascia, min(p0[0], p1[0]) - 0.1, max(p0[0], p1[0]) + 0.1, min(p0[1], p1[1]) - 0.1, max(p0[1], p1[1]) + 0.1, ze - 0.7, ze + 0.05, "fascia")
    C(g, (a.x, a.y, eave + rise + 0.4), (b.x, b.y, eave + rise + 0.4), 0.35, 8, "ridge")
    col(X0, X1, Y0, Y1, eave, eave + rise + 0.6, "roof")


def flat_roof(x0, x1, y0, y1, z, g="RoofFlat", over=2.0, fascia="Trim", t=0.9, parapet=0.0):
    B(g, x0 - over, x1 + over, y0 - over, y1 + over, z, z + t, "roofSlab")
    B(fascia, x0 - over - 0.05, x1 + over + 0.05, y0 - over - 0.05, y0 - over + 0.2, z - 0.1, z + t + 0.1 + parapet, "fascia")
    B(fascia, x0 - over - 0.05, x1 + over + 0.05, y1 + over - 0.2, y1 + over + 0.05, z - 0.1, z + t + 0.1 + parapet, "fascia")
    B(fascia, x0 - over - 0.05, x0 - over + 0.2, y0 - over, y1 + over, z - 0.1, z + t + 0.1 + parapet, "fascia")
    B(fascia, x1 + over - 0.2, x1 + over + 0.05, y0 - over, y1 + over, z - 0.1, z + t + 0.1 + parapet, "fascia")
    col(x0 - over, x1 + over, y0 - over, y1 + over, z, z + t, "roof")


def chimney(x, y, z0, z1, g="Brick", cap="Sill", w=2.4, d=2.0):
    B(g, x - w / 2, x + w / 2, y - d / 2, y + d / 2, z0, z1, "chimney")
    B(cap, x - w / 2 - 0.2, x + w / 2 + 0.2, y - d / 2 - 0.2, y + d / 2 + 0.2, z1, z1 + 0.3, "chimneyCap")
    for dx in (-0.55, 0.55):
        C("Clay", (x + dx, y, z1 + 0.3), (x + dx, y, z1 + 1.3), 0.32, 10, "pot")


# ------------------------------------------------------------------ stairs (straight flight up along +Y)
def stairs(x0, x1, y0, z0, z1, going=1.1, g="Stair", rail="Metal", stringer="Trim", landing=0.0):
    n = max(2, int(round((z1 - z0) / 0.7)))
    rise = (z1 - z0) / n
    for k in range(n):
        y = y0 + k * going
        B(g, x0, x1, y, y + going + 0.1, z0, z0 + (k + 1) * rise, "step")
        B(g, x0 - 0.02, x1 + 0.02, y - 0.06, y + going + 0.1, z0 + (k + 1) * rise - 0.05, z0 + (k + 1) * rise + 0.06, "nosing")
    y1 = y0 + n * going
    for xs in (x0 - 0.25, x1 + 0.05):
        K.prism_yz(stringer, [(y0 - 0.3, z0), (y1, z1 - 0.6), (y1, z1 + 0.5), (y0 - 0.3, z0 + 1.0)], xs, xs + 0.2, "stringer")
    # banister on the open side (x1)
    xb = x1 + 0.15
    C(rail, (xb, y0 + 0.4, z0 + 3.4), (xb, y1, z1 + 3.4), 0.12, 8, "handrail")
    for k in range(0, n, 2):
        y = y0 + 0.4 + k * going
        C(rail, (xb, y, z0 + (k + 1) * rise), (xb, y, z0 + (k + 1) * rise + 3.4 - 0.1 * 0), 0.06, 6, "baluster")
    C(rail, (xb, y0 + 0.2, z0), (xb, y0 + 0.2, z0 + 4.0), 0.22, 10, "newel")
    mark("ramps", (x0 + x1) / 2, y0, z0, end=wp((x0 + x1) / 2, y1, z1), width=abs(x1 - x0))
    return y1


# ------------------------------------------------------------------ furniture (local frame: front faces +Y)
def legs4(g, w, d, h, r=0.12, inset=0.3, square=True):
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * (w / 2 - inset), sy * (d / 2 - inset)
            if square: B(g, x - r, x + r, y - r, y + r, 0, h, "leg")
            else: C(g, (x, y, 0), (x, y, h), r, 10, "leg")


def sofa(w=8.0, d=3.6, fab="Fabric", wood="Wood", seats=None, cushions=True, throw=None):
    sh = 2.1
    B(fab, -w / 2 + 0.06, w / 2 - 0.06, -d / 2 + 0.06, d / 2 - 0.06, 0.53, 1.5, "base", bev=0.12)   # inset: no shared faces
    n = seats or max(2, int(w // 2.8))
    cw = (w - 1.6) / n
    for k in range(n):
        x = -w / 2 + 0.8 + k * cw
        B(fab, x + 0.04, x + cw - 0.04, -d / 2 + 1.1, d / 2 - 0.05, 1.5, sh, "seatCushion", bev=0.18)
        B(fab, x + 0.04, x + cw - 0.04, -d / 2 + 0.25, -d / 2 + 1.15, 1.5, 4.1, "backCushion", bev=0.25)
        mark("seats", x + cw / 2, 0.3, sh - 0.25, facing=(0, 1))
    B(fab, -w / 2, w / 2, -d / 2, -d / 2 + 0.3, 0.5, 3.9, "back", bev=0.1)
    for sx in (-1, 1):
        B(fab, sx * (w / 2) - (0.8 if sx > 0 else 0), sx * (w / 2) + (0.8 if sx < 0 else 0), -d / 2, d / 2, 0.5, 2.9, "arm", bev=0.25)
    for sx in (-1, 1):
        for sy in (-1, 1):
            C(wood, (sx * (w / 2 - 0.4), sy * (d / 2 - 0.4), 0), (sx * (w / 2 - 0.4), sy * (d / 2 - 0.4), 0.5), 0.12, 8, "foot")
    if cushions:
        for sx, gg in ((-1, "Fabric2"), (1, "Fabric2")):
            x = sx * (w / 2 - 1.5)
            with at(x, -d / 2 + 1.4, sh + 0.8, sx * -12):
                B(gg, -0.65, 0.65, -0.2, 0.2, -0.65, 0.65, "cushion", bev=0.18)
    if throw:
        B(throw, w / 2 - 2.4, w / 2 - 0.9, -d / 2 + 0.3, d / 2 + 0.05, sh - 0.05, sh + 0.05, "throw")
        B(throw, w / 2 - 2.4, w / 2 - 0.9, d / 2 - 0.02, d / 2 + 0.06, 1.0, sh, "throwHang")
    col(-w / 2, w / 2, -d / 2, d / 2, 0, 1.6, "sofa")


def armchair(fab="Fabric2", wood="Wood"):
    w, d, sh = 3.4, 3.3, 2.1
    B(fab, -w / 2 + 0.06, w / 2 - 0.06, -d / 2 + 0.06, d / 2 - 0.06, 0.58, 1.5, "base", bev=0.12)
    B(fab, -w / 2 + 0.7, w / 2 - 0.7, -d / 2 + 0.9, d / 2 - 0.05, 1.5, sh, "seat", bev=0.18)
    B(fab, -w / 2, w / 2, -d / 2, -d / 2 + 0.9, 0.55, 4.3, "back", bev=0.25)
    for sx in (-1, 1):
        B(fab, sx * w / 2 - (0.7 if sx > 0 else 0), sx * w / 2 + (0.7 if sx < 0 else 0), -d / 2, d / 2, 0.55, 3.0, "arm", bev=0.22)
    legs4(wood, w - 0.2, d - 0.2, 0.55, 0.1, 0.25, False)
    mark("seats", 0, 0.2, sh - 0.25, facing=(0, 1))
    col(-w / 2, w / 2, -d / 2, d / 2, 0, 1.6, "chair")


def coffee_table(w=4.6, d=2.6, g="Wood", books=True):
    B(g, -w / 2, w / 2, -d / 2, d / 2, 1.35, 1.6, "top", bev=0.05)
    B(g, -w / 2 + 0.2, w / 2 - 0.2, -d / 2 + 0.2, d / 2 - 0.2, 0.35, 0.45, "shelf")
    legs4(g, w, d, 1.35, 0.13, 0.25)
    if books:
        for k, gg in enumerate(("BookA", "BookB", "BookC")):
            B(gg, -1.4 + k * 0.05, -0.1 - k * 0.1, -0.6, 0.4 - k * 0.05, 1.6 + k * 0.22, 1.6 + (k + 1) * 0.22, "book")
        C("Ceramic", (1.1, 0.2, 1.6), (1.1, 0.2, 2.2), 0.35, 14, "vase", r1=0.25)
        C("Leaf", (1.1, 0.2, 2.2), (1.1, 0.2, 2.9), 0.04, 5, "stem")
    pass  # no collider (walk past it): col(-w / 2, w / 2, -d / 2, d / 2, 0, 1.6, "table")


def rug(w, d, g="Rug", border="Rug2"):
    B(border, -w / 2, w / 2, -d / 2, d / 2, 0.0, 0.05, "rugBorder")
    B(g, -w / 2 + 0.5, w / 2 - 0.5, -d / 2 + 0.5, d / 2 - 0.5, 0.0, 0.06, "rug")


def tv_unit(w=7.0, g="Wood"):
    B(g, -w / 2, w / 2, -0.9, 0.9, 0.3, 2.0, "unit", bev=0.04)
    for k in range(3):
        x = -w / 2 + w * (k + 0.5) / 3
        B("Black", x - w / 6 + 0.1, x + w / 6 - 0.1, 0.9, 0.95, 0.5, 1.8, "door")
    B("Metal", -w / 2 + 0.3, -w / 2 + 0.45, -0.7, 0.7, 0.0, 0.3, "foot"); B("Metal", w / 2 - 0.45, w / 2 - 0.3, -0.7, 0.7, 0.0, 0.3, "foot")
    # the TV on the wall above
    B("Black", -2.9, 2.9, -1.0, -0.82, 3.2, 6.5, "tv")
    B("Screen", -2.8, 2.8, -0.83, -0.8, 3.3, 6.4, "screen")
    mark("tvs", 0, -0.79, 4.85, facing=(0, 1), w=5.6, h=3.1)
    col(-w / 2, w / 2, -0.9, 0.9, 0, 2.0, "unit")


def bookshelf(w=5.0, h=8.0, d=1.3, g="Wood", seed=1):
    rnd = random.Random(seed)
    B(g, -w / 2, w / 2, -d / 2, -d / 2 + 0.15, 0, h, "back")
    for sx in (-1, 1):
        B(g, sx * w / 2 - (0.2 if sx > 0 else 0), sx * w / 2 + (0.2 if sx < 0 else 0), -d / 2, d / 2, 0, h, "side")
    shelves = 5
    for k in range(shelves + 1):
        z = 0.3 + k * (h - 0.6) / shelves
        B(g, -w / 2 + 0.2, w / 2 - 0.2, -d / 2, d / 2, z, z + 0.15, "shelf")
        if k < shelves:
            x = -w / 2 + 0.3
            top = z + (h - 0.6) / shelves - 0.2
            while x < w / 2 - 0.5:
                bw = rnd.uniform(0.18, 0.36)
                bh = rnd.uniform(0.75, 1.0) * (top - z - 0.15)
                if rnd.random() < 0.12:
                    x += 0.5; continue
                gg = rnd.choice(("BookA", "BookB", "BookC", "BookD"))
                B(gg, x, x + bw, -d / 2 + 0.25, d / 2 - 0.15, z + 0.15, z + 0.15 + bh, "book")
                x += bw + 0.02
    col(-w / 2, w / 2, -d / 2, d / 2, 0, h, "shelf")


def dining(w=7.0, d=3.6, g="Wood", chair="Wood", seat="Fabric2", n_side=2, ends=True):
    th = 2.9
    B(g, -w / 2, w / 2, -d / 2, d / 2, th - 0.25, th, "top", bev=0.05)
    legs4(g, w, d, th - 0.25, 0.16, 0.35)
    col(-w / 2, w / 2, -d / 2, d / 2, 0, th, "table")
    spots = []
    for k in range(n_side):
        x = -w / 2 + w * (k + 0.5) / n_side
        spots += [(x, -d / 2 - 0.9, 0), (x, d / 2 + 0.9, 180)]
    if ends:
        spots += [(-w / 2 - 0.9, 0, -90), (w / 2 + 0.9, 0, 90)]
    for (x, y, r) in spots:
        with at(x, y, 0, r):
            dining_chair(chair, seat)
    # a runner, candlesticks, a bowl
    B("Throw", -w / 2 + 1.0, w / 2 - 1.0, -0.6, 0.6, th, th + 0.02, "runner")
    for dx in (-1.2, 1.2):
        C("Brass", (dx, 0, th), (dx, 0, th + 0.9), 0.08, 8, "candlestick")
        C("Ceramic", (dx, 0, th + 0.9), (dx, 0, th + 1.4), 0.07, 8, "candle")
    K.lathe("Ceramic", [(0.0, th), (0.45, th + 0.05), (0.6, th + 0.4), (0.55, th + 0.42), (0.4, th + 0.1)], (0, 0, 0), 20, "bowl")


def dining_chair(g="Wood", seat="Fabric2"):
    # faces +Y (the sitter looks along +Y): the back is at -Y
    sh = 2.1
    B(g, -0.9, 0.9, -0.9, 0.85, sh - 0.25, sh - 0.1, "seatBoard")
    B(seat, -0.85, 0.85, -0.85, 0.8, sh - 0.1, sh + 0.05, "seatPad", bev=0.06)
    legs4(g, 1.8, 1.75, sh - 0.25, 0.09, 0.15)
    for sx in (-0.75, 0.75):
        B(g, sx - 0.09, sx + 0.09, -0.92, -0.75, sh - 0.25, sh + 2.4, "backPost")
    for z in (sh + 1.0, sh + 2.2):
        B(g, -0.75, 0.75, -0.9, -0.78, z, z + 0.25, "backRail")
    mark("seats", 0, 0.0, sh - 0.25, facing=(0, 1))


def bed(w=7.0, l=9.2, g="Wood", bedding="Bedding", throw="Throw", pillow="Pillow", head="Fabric"):
    """Head of the bed at -Y (against a wall), foot toward +Y."""
    B(g, -w / 2, w / 2, -l / 2, l / 2, 0.5, 1.4, "frame", bev=0.06)
    legs4(g, w, l, 0.5, 0.18, 0.3)
    B(bedding, -w / 2 + 0.15, w / 2 - 0.15, -l / 2 + 0.2, l / 2 - 0.1, 1.4, 2.3, "mattress", bev=0.15)
    B(bedding, -w / 2 + 0.05, w / 2 - 0.05, -l / 2 + 2.2, l / 2 + 0.05, 2.0, 2.5, "duvet", bev=0.2)
    B(throw, -w / 2 - 0.05, w / 2 + 0.05, l / 2 - 2.4, l / 2 - 0.6, 2.42, 2.55, "throw")
    for sx in (-1, 1):
        B(throw, sx * w / 2 - 0.05 if sx > 0 else sx * w / 2 - 0.1, sx * w / 2 + 0.1 if sx > 0 else sx * w / 2 + 0.05, l / 2 - 2.4, l / 2 - 0.6, 1.3, 2.55, "throwHang")
    for sx in (-1, 1):
        B(pillow, sx * w / 4 - 1.35, sx * w / 4 + 1.35, -l / 2 + 0.45, -l / 2 + 1.75, 2.3, 2.95, "pillow", bev=0.25)
    B(head, -w / 2 - 0.2, w / 2 + 0.2, -l / 2 - 0.35, -l / 2 + 0.05, 0.5, 5.6, "headboard", bev=0.2)
    mark("beds", 0, 0, 2.5, facing=(0, 1), length=l, width=w)
    col(-w / 2, w / 2, -l / 2, l / 2, 0, 2.0, "bed")
    col(-w / 2 - 0.2, w / 2 + 0.2, -l / 2 - 0.35, -l / 2 + 0.05, 0, 5.6, "headboard")


def nightstand(g="Wood", lamp=True):
    B(g, -1.1, 1.1, -0.9, 0.9, 0.3, 2.3, "nightstand", bev=0.04)
    B("Brass", -0.25, 0.25, 0.9, 0.95, 1.6, 1.7, "pull")
    legs4(g, 2.1, 1.7, 0.3, 0.07, 0.15)
    if lamp:
        table_lamp(0, 0, 2.3)
    pass  # no collider (walk past it): col(-1.1, 1.1, -0.9, 0.9, 0, 2.3, "nightstand")


def table_lamp(x, y, z, base="Ceramic", shade="Shade"):
    K.lathe(base, [(0.0, z), (0.35, z), (0.45, z + 0.35), (0.3, z + 0.9), (0.12, z + 1.0)], (x, y, 0), 18, "lampBase")
    C("Brass", (x, y, z + 1.0), (x, y, z + 1.5), 0.04, 6, "lampRod")
    K.lathe(shade, [(0.75, z + 1.15), (0.5, z + 1.95)], (x, y, 0), 22, "lampShade", caps=False)
    K.lathe(shade, [(0.72, z + 1.16), (0.48, z + 1.93)], (x, y, 0), 22, "lampShadeIn", caps=False, flip=True)
    C("Bulb", (x, y, z + 1.4), (x, y, z + 1.55), 0.12, 8, "lampBulb")
    mark("lamps", x, y, z + 1.45)


def floor_lamp(x, y, shade="Shade"):
    C("Metal", (x, y, 0), (x, y, 0.08), 0.6, 18, "lampFoot")
    C("Metal", (x, y, 0.08), (x, y, 5.2), 0.06, 8, "lampPole")
    K.lathe(shade, [(0.9, 5.0), (0.6, 6.0)], (x, y, 0), 22, "lampShade", caps=False)
    K.lathe(shade, [(0.87, 5.01), (0.57, 5.98)], (x, y, 0), 22, "lampShadeIn", caps=False, flip=True)
    C("Bulb", (x, y, 5.3), (x, y, 5.5), 0.14, 8, "lampBulb")
    mark("lamps", x, y, 5.4)
    pass  # no collider (walk past it): col(x - 0.6, x + 0.6, y - 0.6, y + 0.6, 0, 6, "lamp")


def pendant(x, y, zc, drop=2.6, shade="Shade", wide=1.0):
    C("Metal", (x, y, zc), (x, y, zc - drop), 0.03, 6, "cord")
    K.lathe(shade, [(0.15 * wide, zc - drop), (0.8 * wide, zc - drop - 0.55), (0.95 * wide, zc - drop - 0.9)], (x, y, 0), 24, "pendShade", caps=False)
    K.lathe("ShadeIn", [(0.14 * wide, zc - drop - 0.02), (0.77 * wide, zc - drop - 0.56), (0.92 * wide, zc - drop - 0.88)], (x, y, 0), 24, "pendIn", caps=False, flip=True)
    C("Bulb", (x, y, zc - drop - 0.35), (x, y, zc - drop - 0.55), 0.18, 8, "pendBulb")
    mark("lights", x, y, zc - drop - 0.6)


def downlight(x, y, zc):
    C("Trim", (x, y, zc - 0.02), (x, y, zc - 0.06), 0.45, 16, "dlRing")
    C("Bulb", (x, y, zc - 0.05), (x, y, zc - 0.07), 0.3, 12, "dlLens")
    mark("spots", x, y, zc - 0.3)


def wardrobe(w=6.0, h=8.5, d=2.2, g="Wood"):
    B(g, -w / 2, w / 2, -d / 2, d / 2, 0.2, h, "wardrobe", bev=0.04)
    B(g, -w / 2 - 0.1, w / 2 + 0.1, -d / 2 - 0.1, d / 2 + 0.1, h, h + 0.25, "cornice")
    for k in range(2):
        x0 = -w / 2 + 0.15 + k * (w - 0.3) / 2
        x1 = x0 + (w - 0.3) / 2 - 0.08
        B(g, x0, x1, d / 2, d / 2 + 0.08, 0.5, h - 0.3, "door")
        B(g, x0 + 0.4, x1 - 0.4, d / 2 + 0.08, d / 2 + 0.14, 0.9, h - 0.7, "doorPanel")
        hx = x1 - 0.35 if k == 0 else x0 + 0.35
        B("Brass", hx - 0.06, hx + 0.06, d / 2 + 0.14, d / 2 + 0.24, h / 2 - 0.5, h / 2 + 0.5, "pull")
    col(-w / 2, w / 2, -d / 2, d / 2, 0, h, "wardrobe")


def dresser(w=5.0, g="Wood", mirror=True):
    B(g, -w / 2, w / 2, -0.9, 0.9, 0.3, 3.2, "dresser", bev=0.04)
    for r in range(3):
        z = 0.5 + r * 0.9
        for k in range(2):
            x0 = -w / 2 + 0.15 + k * (w - 0.3) / 2
            B(g, x0, x0 + (w - 0.3) / 2 - 0.08, 0.9, 0.97, z, z + 0.78, "drawer")
            B("Brass", x0 + (w - 0.3) / 4 - 0.3, x0 + (w - 0.3) / 4 + 0.22, 0.97, 1.05, z + 0.35, z + 0.43, "pull")
    legs4(g, w, 1.7, 0.3, 0.08, 0.15)
    if mirror:
        B("Brass", -1.7, 1.7, -0.95, -0.85, 3.6, 7.0, "mirrorFrame")
        B("Mirror", -1.5, 1.5, -0.86, -0.82, 3.8, 6.8, "mirror")
    col(-w / 2, w / 2, -0.9, 0.9, 0, 3.2, "dresser")


def plant(x, y, h=4.5, pot="Pot", seed=3, big=True):
    rnd = random.Random(seed)
    pr = 0.8 if big else 0.5
    K.lathe(pot, [(0.0, 0.0), (pr * 0.75, 0.0), (pr, pr * 1.6), (pr * 1.05, pr * 1.7), (pr * 0.95, pr * 1.7)], (x, y, 0), 18, "pot")
    C("Soil", (x, y, pr * 1.55), (x, y, pr * 1.6), pr * 0.95, 16, "soil")
    for k in range(10 if big else 6):
        a = rnd.uniform(0, math.tau)
        tilt = rnd.uniform(0.25, 0.9)
        L = rnd.uniform(0.55, 1.0) * (h - pr * 1.6)
        top = (x + math.cos(a) * math.sin(tilt) * L, y + math.sin(a) * math.sin(tilt) * L, pr * 1.6 + math.cos(tilt) * L)
        C("Leaf", (x, y, pr * 1.6), top, 0.04, 4, "stem")
        # a long leaf: two flat triangles
        with at(*top, rot=math.degrees(a)):
            K.prism_xz("Leaf", [(-0.05, -0.9), (0.35, -0.2), (0.0, 0.5), (-0.35, -0.2)], -0.03, 0.03, "leaf")
    pass  # no collider (walk past it): col(x - pr, x + pr, y - pr, y + pr, 0, pr * 1.7, "pot")


def art(w=4.0, h=3.0, g="ArtA", frame="Brass", style=0):
    """A painting on a wall: the back of the frame at y = 0, facing +Y. A quiet landscape in bands (sky, far hills,
    fields, a pale sun) so it reads as a painting from across the room, not a plank."""
    B(frame, -w / 2, w / 2, 0.0, 0.18, -h / 2, h / 2, "artFrame")
    x0, x1, z0, z1 = -w / 2 + 0.3, w / 2 - 0.3, -h / 2 + 0.3, h / 2 - 0.3
    ih = z1 - z0
    sky, hill, field = (("ArtSky", "ArtHill", "ArtField") if style == 0 else ("ArtHill", "ArtSky", "ArtField"))
    B(sky, x0, x1, 0.18, 0.2, z0 + ih * 0.42, z1, "canvas")
    K.prism_xz(hill, [(x0, z0 + ih * 0.42), (x1, z0 + ih * 0.42), (x1, z0 + ih * 0.55), (x0 + (x1 - x0) * 0.7, z0 + ih * 0.66), (x0 + (x1 - x0) * 0.35, z0 + ih * 0.5), (x0, z0 + ih * 0.6)], 0.2, 0.21, "hill")
    B(field, x0, x1, 0.18, 0.205, z0, z0 + ih * 0.42, "field")
    C("ArtSun", (x0 + (x1 - x0) * 0.72, 0.21, z0 + ih * 0.8), (x0 + (x1 - x0) * 0.72, 0.215, z0 + ih * 0.8), ih * 0.08, 16, "sun")


def mirror_wall(w=3.0, h=4.0):
    B("Brass", -w / 2, w / 2, 0.0, 0.12, -h / 2, h / 2, "mirrorFrame")
    B("Mirror", -w / 2 + 0.2, w / 2 - 0.2, 0.12, 0.15, -h / 2 + 0.2, h / 2 - 0.2, "mirror")


def fireplace(w=6.0, g="Sill", box="Black"):
    """Against a wall at y = 0, facing +Y."""
    B(g, -w / 2, w / 2, 0.0, 1.4, 0.0, 4.6, "surround")
    B(g, -w / 2 - 0.4, w / 2 + 0.4, 0.0, 1.8, 4.6, 5.0, "mantel")
    B(box, -w / 2 + 1.0, w / 2 - 1.0, 0.3, 1.45, 0.4, 3.4, "firebox")
    B(g, -w / 2 - 0.2, w / 2 + 0.2, 1.4, 3.0, 0.0, 0.2, "hearth")
    for k in range(3):
        C("Log", (-1.2 + k * 0.1, 0.9 + k * 0.15, 0.7 + k * 0.25), (1.2 - k * 0.1, 0.8 + k * 0.1, 0.7 + k * 0.2), 0.25, 8, "log")
    mark("fires", 0, 1.0, 1.0)
    col(-w / 2, w / 2, 0.0, 1.8, 0, 5.0, "fireplace")


# ------------------------------------------------------------------ kitchen
def kitchen_run(L=12.0, g="Cabinet", top="Worktop", sink=True, hob=True, fridge=True, coffee=True, upper=True, oven=True):
    """A run of base units along X from -L/2 to L/2, backs against the wall at y = 0, front at y = 2.1 (faces +Y)."""
    d, h = 2.1, 3.3
    x0, x1 = -L / 2, L / 2
    if fridge:
        x1 -= 3.2
        B("Steel", x1 + 0.1, L / 2, 0.0, d + 0.3, 0.0, 7.6, "fridge", bev=0.06)
        B("Black", x1 + 0.1, L / 2, d + 0.3, d + 0.32, 4.6, 4.65, "fridgeGap")
        B("Metal", x1 + 0.35, x1 + 0.45, d + 0.32, d + 0.6, 2.4, 4.3, "fridgeHandle"); B("Metal", x1 + 0.35, x1 + 0.45, d + 0.32, d + 0.6, 4.9, 6.8, "fridgeHandle")
        col(x1, L / 2, 0, d + 0.3, 0, 7.6, "fridge")
    B("Black", x0, x1, 0.2, d - 0.1, 0.0, 0.45, "plinth")
    B(g, x0, x1, 0.0, d - 0.05, 0.45, h, "carcass")
    n = max(2, int((x1 - x0) // 2.0))
    uw = (x1 - x0) / n
    for k in range(n):
        ux = x0 + k * uw
        if oven and k == n // 2:
            B("Black", ux + 0.08, ux + uw - 0.08, d - 0.05, d + 0.02, 0.6, 2.7, "ovenDoor")
            B("Glass", ux + 0.3, ux + uw - 0.3, d + 0.02, d + 0.04, 0.9, 2.2, "ovenGlass")
            B("Metal", ux + 0.3, ux + uw - 0.3, d + 0.04, d + 0.2, 2.4, 2.5, "ovenHandle")
            continue
        B(g, ux + 0.06, ux + uw - 0.06, d - 0.05, d + 0.05, 0.6, 2.4, "door")
        B(g, ux + 0.06, ux + uw - 0.06, d - 0.05, d + 0.05, 2.5, h - 0.1, "drawer")
        B("Metal", ux + uw / 2 - 0.4, ux + uw / 2 + 0.4, d + 0.05, d + 0.15, 2.85, 2.95, "pull")
        B("Metal", ux + uw - 0.35, ux + uw - 0.25, d + 0.05, d + 0.15, 1.2, 2.1, "pull")
    B(top, x0 - 0.05, x1 + 0.05, -0.02, d + 0.2, h, h + 0.3, "worktop")
    B(top, x0, x1, 0.0, 0.08, h + 0.3, h + 1.6, "upstand")
    col(x0, x1, 0, d + 0.2, 0, h + 0.3, "units")
    zt = h + 0.3
    if sink:
        sx = x0 + uw * 0.5 + 0.2
        B("Steel", sx - 1.0, sx + 1.0, 0.6, 1.8, zt - 0.02, zt + 0.01, "sinkRim")
        B("Black", sx - 0.85, sx + 0.85, 0.75, 1.65, zt - 0.03, zt + 0.015, "sinkBowl")
        C("Steel", (sx, 0.35, zt), (sx, 0.35, zt + 1.4), 0.07, 8, "tap")
        C("Steel", (sx, 0.35, zt + 1.4), (sx, 1.1, zt + 1.4), 0.06, 8, "tapSpout")
    if hob:
        hx = x0 + uw * (n // 2 + 0.5)
        B("Black", hx - 1.2, hx + 1.2, 0.35, 1.85, zt, zt + 0.04, "hob")
        for dx in (-0.55, 0.55):
            for dy in (0.75, 1.45):
                C("Metal", (hx + dx, dy, zt + 0.04), (hx + dx, dy, zt + 0.06), 0.3, 14, "ring", cap=False)
        if upper:
            B("Steel", hx - 1.4, hx + 1.4, 0.0, 1.8, zt + 3.4, zt + 3.7, "hood")
            B("Steel", hx - 0.4, hx + 0.4, 0.0, 0.8, zt + 3.7, zt + 6.4, "hoodFlue")
    if coffee:
        cx = x1 - 1.3
        espresso(cx, 0.9, zt)
    if upper:
        ux0, ux1 = x0, (x1 if not fridge else x1)
        for k in range(n):
            ax = ux0 + k * (ux1 - ux0) / n
            bx_ = ax + (ux1 - ux0) / n
            hx = x0 + uw * (n // 2 + 0.5)
            if hob and abs((ax + bx_) / 2 - hx) < uw * 0.6:
                continue
            B(g, ax + 0.03, bx_ - 0.03, 0.0, 1.2, zt + 2.0, zt + 4.6, "wallUnit")
            B("Metal", bx_ - 0.35, bx_ - 0.25, 1.2, 1.3, zt + 2.2, zt + 2.9, "pull")
            mark("spots", (ax + bx_) / 2, 0.8, zt + 1.9)


def espresso(x, y, z):
    """A small domestic espresso machine on the worktop (faces +Y), with a cup; marker 'coffee' in front."""
    B("Steel", x - 0.75, x + 0.75, y - 0.55, y + 0.55, z, z + 1.5, "espBody", bev=0.06)
    B("Black", x - 0.75, x + 0.75, y - 0.55, y + 0.55, z + 1.5, z + 1.6, "espTop")
    C("Steel", (x, y + 0.55, z + 1.0), (x, y + 0.75, z + 1.0), 0.28, 16, "group")
    C("Black", (x, y + 0.75, z + 0.92), (x, y + 1.25, z + 0.92), 0.06, 8, "portaHandle")
    C("Steel", (x, y + 0.6, z + 0.85), (x, y + 0.8, z + 0.85), 0.22, 14, "porta")
    B("Steel", x - 0.6, x + 0.6, y + 0.4, y + 0.95, z, z + 0.12, "dripTray")
    C("Steel", (x + 0.55, y + 0.6, z + 1.2), (x + 0.7, y + 0.85, z + 0.5), 0.04, 6, "steamWand")
    C("Ceramic", (x, y + 0.7, z + 0.12), (x, y + 0.7, z + 0.42), 0.17, 12, "cup")
    C("Metal", (x - 0.4, y - 0.1, z + 1.6), (x - 0.4, y - 0.1, z + 1.65), 0.12, 10, "dial")
    mark("coffee", x, y + 1.6, z + 0.8)


def island(w=7.0, d=3.2, g="Cabinet", top="Worktop", stools=3):
    h = 3.3
    B(g, -w / 2 + 0.2, w / 2 - 0.2, -d / 2 + 0.2, d / 2 - 0.6, 0.45, h, "island")
    B("Black", -w / 2 + 0.4, w / 2 - 0.4, -d / 2 + 0.4, d / 2 - 0.8, 0.0, 0.45, "plinth")
    B(top, -w / 2, w / 2, -d / 2, d / 2, h, h + 0.3, "islandTop")
    col(-w / 2, w / 2, -d / 2, d / 2 - 0.6, 0, h + 0.3, "island")
    for k in range(stools):
        x = -w / 2 + w * (k + 0.5) / stools
        with at(x, d / 2 + 0.9, 0, 180):
            bar_stool()


def bar_stool(g="Metal", seat="Leather"):
    st = 2.75
    C(seat, (0, 0, st - 0.2), (0, 0, st), 0.65, 20, "stoolSeat")
    for a in range(4):
        ang = math.radians(45 + a * 90)
        C(g, (0.4 * math.cos(ang), 0.4 * math.sin(ang), st - 0.2), (0.6 * math.cos(ang), 0.6 * math.sin(ang), 0), 0.05, 6, "stoolLeg")
    C(g, (0, 0, 0.9), (0, 0, 0.95), 0.5, 16, "footRing", cap=False)
    mark("seats", 0, 0, st - 0.25, facing=(0, 1))


# ------------------------------------------------------------------ bathroom
def bath(L=7.0, w=3.2, g="Ceramic"):
    """Along X, against the wall at y = 0 (taps at -X end)."""
    B(g, -L / 2, L / 2, 0.0, w, 0.0, 2.2, "bath", bev=0.15)
    B("Water", -L / 2 + 0.35, L / 2 - 0.35, 0.35, w - 0.35, 1.2, 2.22, "bathWater")
    C("Steel", (-L / 2 + 0.6, 0.3, 2.2), (-L / 2 + 0.6, 0.3, 3.0), 0.07, 8, "bathTap")
    C("Steel", (-L / 2 + 0.6, 0.3, 3.0), (-L / 2 + 0.6, 0.9, 3.0), 0.06, 8, "bathSpout")
    col(-L / 2, L / 2, 0, w, 0, 2.2, "bath")


def toilet(g="Ceramic"):
    """Back to the wall at y = 0, faces +Y."""
    B(g, -0.8, 0.8, 0.0, 0.7, 1.8, 3.6, "cistern", bev=0.08)
    K.lathe(g, [(0.0, 0.0), (0.5, 0.0), (0.6, 1.2), (0.8, 1.6), (0.0, 1.6)], (0, 1.5, 0), 20, "pan")
    C(g, (0, 1.6, 1.6), (0, 1.6, 1.7), 0.85, 20, "seat")
    pass  # no collider (walk past it): col(-0.8, 0.8, 0, 2.4, 0, 1.7, "toilet")


def basin(g="Ceramic"):
    B("Wood", -1.5, 1.5, 0.0, 1.6, 0.6, 2.8, "vanity", bev=0.04)
    B(g, -1.6, 1.6, -0.02, 1.75, 2.8, 3.1, "vanityTop")
    B("Steel", -0.9, 0.9, 0.4, 1.3, 3.08, 3.11, "basinBowl")
    C("Steel", (0, 0.25, 3.1), (0, 0.25, 3.9), 0.06, 8, "basinTap")
    C("Steel", (0, 0.25, 3.9), (0, 0.65, 3.9), 0.05, 8, "basinSpout")
    with at(0, 0.0, 5.6):
        mirror_wall(3.0, 3.4)
    pass  # no collider (walk past it): col(-1.6, 1.6, 0, 1.75, 0, 3.1, "vanity")


def shower(w=3.6, d=3.6):
    """Corner shower: tray at the origin corner (x 0..w, y 0..d), glass on the open sides."""
    B("Ceramic", 0, w, 0, d, 0.0, 0.25, "tray")
    B("Glass", 0, w, d - 0.05, d, 0.25, 7.2, "screen")
    B("Metal", 0, w, d - 0.08, d + 0.03, 7.1, 7.25, "screenTop")
    C("Steel", (w / 2, 0.3, 7.6), (w / 2, 1.2, 7.4), 0.05, 6, "showerArm")
    C("Steel", (w / 2, 1.2, 7.35), (w / 2, 1.2, 7.25), 0.45, 16, "showerHead")


def towel_rail(x, y, z, g="Steel", towel="Bedding"):
    C(g, (x - 1.0, y, z), (x + 1.0, y, z), 0.05, 6, "rail")
    B(towel, x - 0.8, x + 0.8, y - 0.06, y + 0.06, z - 2.0, z + 0.05, "towel")


# ------------------------------------------------------------------ outside
def hedge(x0, x1, y0, y1, h=3.0, g="Hedge"):
    B(g, x0, x1, y0, y1, 0.0, h, "hedge", bev=0.4)
    col(x0, x1, y0, y1, 0, h, "hedge")


def path_slabs(x0, x1, y0, y1, g="Paving", z=0.0, size=2.0):
    boxmark("paved", x0, x1, y0, y1, -1.0, 0.0)   # terrain under it becomes pavement (no grass blades through the slabs)
    y = y0
    while y < y1 - 0.05:
        x = x0
        while x < x1 - 0.05:
            B(g, x + 0.05, min(x + size, x1) - 0.05, y + 0.05, min(y + size, y1) - 0.05, z, z + 0.15, "slab")
            x += size
        y += size


def tree(x, y, h=18.0, r=6.0, seed=5):
    rnd = random.Random(seed)
    C("Bark", (x, y, 0), (x, y, h * 0.55), 0.6, 10, "trunk", r1=0.35)
    for k in range(7):
        a = rnd.uniform(0, math.tau)
        rr = rnd.uniform(0.3, 0.75) * r
        K.sphere("Foliage", (x + math.cos(a) * rr * 0.5, y + math.sin(a) * rr * 0.5, h * rnd.uniform(0.58, 0.85)), rr, 10, "crown")
    col(x - 0.6, x + 0.6, y - 0.6, y + 0.6, 0, h * 0.5, "trunk")


def lantern_post(x, y, h=8.0):
    C("Metal", (x, y, 0), (x, y, h), 0.15, 8, "post")
    B("Metal", x - 0.5, x + 0.5, y - 0.5, y + 0.5, h, h + 0.15, "lanternBase")
    B("Glass", x - 0.4, x + 0.4, y - 0.4, y + 0.4, h + 0.15, h + 1.3, "lanternGlass")
    K.lathe("Metal", [(0.6, h + 1.3), (0.0, h + 1.9)], (x, y, 0), 4, "lanternCap")
    C("Bulb", (x, y, h + 0.5), (x, y, h + 0.9), 0.15, 8, "lanternBulb")
    mark("outside", x, y, h + 0.7)


def garage_door(x0, x1, z0, z1, y, group, t=0.3, ribs=True):
    """An up-and-over door in its own group, closed, in the plane y (outside face at y - t/2)."""
    B(group, x0, x1, y - t / 2, y + t / 2, z0, z1, "panel")
    if ribs:
        z = z0 + 0.8
        while z < z1 - 0.4:
            B(group, x0 + 0.1, x1 - 0.1, y - t / 2 - 0.08, y - t / 2, z, z + 0.12, "rib")
            z += 0.9
    B(group, (x0 + x1) / 2 - 0.6, (x0 + x1) / 2 + 0.6, y - t / 2 - 0.2, y - t / 2, z0 + 1.6, z0 + 1.8, "handle")
    K.MARKERS["lists"].setdefault("garageDoors", []).append(dict(group=group, center=wp((x0 + x1) / 2, y, (z0 + z1) / 2), w=abs(x1 - x0), h=z1 - z0, rot=ROT[-1]))


# ------------------------------------------------------------------ export: merge per group, split under 18k triangles
def _tris(o):
    dg = bpy.context.evaluated_depsgraph_get()
    me = o.evaluated_get(dg).to_mesh()
    n = sum(len(p.vertices) - 2 for p in me.polygons)
    o.evaluated_get(dg).to_mesh_clear()
    return n


def _scale_house(S):
    """Scale the whole build about the lot origin (the Ref block stays put): rooms, doorways and halls grow with it.
    Runs before the merge, so the box UVs are laid on the scaled geometry and the texture density stays the same."""
    if abs(S - 1.0) < 1e-6:
        return
    M = Matrix.Scale(S, 4)
    for g, info in K.GROUPS.items():
        if g == "Ref":
            continue
        for o in info["objs"]:
            if o.name in bpy.context.scene.objects:
                o.matrix_world = M @ o.matrix_world
    VEC = {"pos", "min", "max", "center", "hinge", "end"}
    NUM = {"w", "h", "d", "length", "width"}
    def sc(e):
        for k, v in e.items():
            if k in VEC and isinstance(v, list) and len(v) == 3:
                e[k] = [x * S for x in v]
            elif k in NUM and isinstance(v, (int, float)):
                e[k] = v * S
    for c in K.MARKERS["colliders"]:
        sc(c)
    for e in K.MARKERS["points"].values():
        sc(e)
    for lst in K.MARKERS["lists"].values():
        for e in lst:
            sc(e)


def export_house(prefix, limit=18000):
    # user 2026-10-21: "barely any space to walk": every house 1.25x (HSCALE) on top of the furniture colliders thinned out
    _scale_house(float(os.environ.get("HSCALE", "1.25")))
    # split oversized groups into numbered groups before bkit merges
    for g in list(K.GROUPS.keys()):
        info = K.GROUPS[g]
        objs = [o for o in info["objs"] if o.name in bpy.context.scene.objects]
        total, chunks, cur, cn = 0, [], [], 0
        for o in objs:
            t = _tris(o)
            if cur and cn + t > limit:
                chunks.append(cur); cur, cn = [], 0
            cur.append(o); cn += t
        if cur: chunks.append(cur)
        if len(chunks) > 1:
            info["objs"] = chunks[0]
            for i, ch in enumerate(chunks[1:], start=2):
                ng = f"{g}_{i}"
                K.GROUPS[ng] = dict(info, objs=ch)
                for o in ch: o["group"] = ng
    objs = K.merge(prefix)
    if not os.environ.get("NOZFIX"):
        import zscan   # separate coplanar faces of different looks (they flicker in Roblox)
        print("ZFIX", zscan.fix(objs), "overlaps separated")
    print("TRIS", K.tri_count(objs))
    print("FBX", K.export(prefix, objs))
    return objs


def flower_bed(x0, x1, y0, y1, seed=21):
    """A raised bed with a stone kerb: dark soil, low rounded shrubs and clumps of flowers on stems."""
    rnd = random.Random(seed)
    for (a0, a1, b0, b1) in ((x0, x1, y0, y0 + 0.3), (x0, x1, y1 - 0.3, y1), (x0, x0 + 0.3, y0, y1), (x1 - 0.3, x1, y0, y1)):
        B("Sill", a0, a1, b0, b1, 0.0, 0.6, "kerb")
    B("Soil", x0 + 0.3, x1 - 0.3, y0 + 0.3, y1 - 0.3, 0.0, 0.48, "bedSoil")
    x = x0 + 1.2
    while x < x1 - 1.0:
        yc = (y0 + y1) / 2 + rnd.uniform(-0.3, 0.3)
        if rnd.random() < 0.55:
            r = rnd.uniform(0.7, 1.05)
            K.sphere("Hedge", (x, yc, 0.4 + r * 0.7), r, 14, "shrub")
        else:
            for k in range(5):
                fx, fy = x + rnd.uniform(-0.7, 0.7), yc + rnd.uniform(-0.6, 0.6)
                fh = rnd.uniform(1.0, 1.7)
                C("Leaf", (fx, fy, 0.45), (fx, fy, fh), 0.03, 4, "stem")
                K.sphere("Flower", (fx, fy, fh), rnd.uniform(0.16, 0.24), 8, "bloom")
        x += rnd.uniform(1.6, 2.4)
    col(x0, x1, y0, y1, 0, 0.6, "bed")
