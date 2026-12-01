# surfkit: panel-based car body modelling for RBXfun (replaces the single-loft carkit look).
#
# A body is a few smooth surfaces evaluated analytically:
#   - WallBand: swept round the plan outline (front centre -> side -> rear centre), profile from the sill up to the shoulder
#   - Deck:     height field z = H(x, y) for the bonnet, fender tops, scuttle and boot
#   - Greenhouse/roof bands on top
# Each visible part is a Panel: an exact 2D outline (with holes) in a surface's parameter space, triangulated with a
# constrained Delaunay mesh, mapped to 3D, given the surface's true normals (crisp, class-A-like reflections), and finished
# with a rolled edge (hem) so the gaps between panels are real gaps with depth.
#
# Units: metres, x forward, y left, z up. Bodies are built for y >= 0 and mirrored.
import math
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix
from mathutils.geometry import delaunay_2d_cdt

# ============================================================================= 1D curves
class Spline:
    """Interpolating curve y(x). kind='pchip' (no overshoot) or 'natural' (C2 cubic)."""

    def __init__(self, xs, ys, kind="pchip"):
        order = np.argsort(xs)
        self.x = np.asarray(xs, float)[order]
        self.y = np.asarray(ys, float)[order]
        n = len(self.x)
        h = np.diff(self.x)
        if n < 3:
            self.m = np.full(n, (self.y[-1] - self.y[0]) / max(self.x[-1] - self.x[0], 1e-9))
            return
        if kind == "natural":
            # second derivatives of the natural cubic, then convert to end slopes per knot
            A = np.zeros((n, n)); r = np.zeros(n)
            A[0, 0] = A[-1, -1] = 1
            for i in range(1, n - 1):
                A[i, i - 1] = h[i - 1]; A[i, i] = 2 * (h[i - 1] + h[i]); A[i, i + 1] = h[i]
                r[i] = 6 * ((self.y[i + 1] - self.y[i]) / h[i] - (self.y[i] - self.y[i - 1]) / h[i - 1])
            M = np.linalg.solve(A, r)
            m = np.zeros(n)
            for i in range(n - 1):
                m[i] = (self.y[i + 1] - self.y[i]) / h[i] - h[i] * (2 * M[i] + M[i + 1]) / 6
            m[-1] = (self.y[-1] - self.y[-2]) / h[-1] + h[-1] * (2 * M[-1] + M[-2]) / 6
            self.m = m
        else:
            d = np.diff(self.y) / h
            m = np.zeros(n)
            m[0], m[-1] = d[0], d[-1]
            for i in range(1, n - 1):
                if d[i - 1] * d[i] <= 0:
                    m[i] = 0
                else:
                    w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
                    m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
            self.m = m

    def __call__(self, x):
        xs, ys, m = self.x, self.y, self.m
        x = np.asarray(x, float)
        scalar = x.ndim == 0
        x = np.atleast_1d(x)
        out = np.empty_like(x)
        lo, hi = x < xs[0], x > xs[-1]
        out[lo] = ys[0] + m[0] * (x[lo] - xs[0])
        out[hi] = ys[-1] + m[-1] * (x[hi] - xs[-1])
        mid = ~(lo | hi)
        xm = x[mid]
        i = np.clip(np.searchsorted(xs, xm) - 1, 0, len(xs) - 2)
        h = xs[i + 1] - xs[i]
        t = (xm - xs[i]) / h
        h00 = 2 * t ** 3 - 3 * t ** 2 + 1; h10 = t ** 3 - 2 * t ** 2 + t
        h01 = -2 * t ** 3 + 3 * t ** 2; h11 = t ** 3 - t ** 2
        out[mid] = h00 * ys[i] + h10 * h * m[i] + h01 * ys[i + 1] + h11 * h * m[i + 1]
        return float(out[0]) if scalar else out


def keyed(pairs, kind="pchip"):
    xs, ys = zip(*pairs)
    return Spline(xs, ys, kind)


def smoothstep(e0, e1, x):
    t = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
    return t * t * (3 - 2 * t)


# ============================================================================= 2D polylines
def resample_closed(poly, step):
    """Evenly spaced points along a closed polygon (keeps sharp corners)."""
    pts = [np.array(p, float) for p in poly]
    out = []
    n = len(pts)
    for i in range(n):
        a, b = pts[i], pts[(i + 1) % n]
        L = np.linalg.norm(b - a)
        k = max(1, int(math.ceil(L / step)))
        for j in range(k):
            out.append(tuple(a + (b - a) * (j / k)))
    return out


def resample_open(poly, step):
    pts = [np.array(p, float) for p in poly]
    out = []
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        k = max(1, int(math.ceil(np.linalg.norm(b - a) / step)))
        for j in range(k):
            out.append(tuple(a + (b - a) * (j / k)))
    out.append(tuple(pts[-1]))
    return out


def poly_area(poly):
    a = 0.0
    for i in range(len(poly)):
        x0, y0 = poly[i]; x1, y1 = poly[(i + 1) % len(poly)]
        a += x0 * y1 - x1 * y0
    return a / 2


def ccw(poly):
    return list(poly) if poly_area(poly) > 0 else list(reversed(poly))


def inside(pt, poly):
    x, y = pt
    c = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, yi = poly[i]; xj, yj = poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi + 1e-300) + xi:
            c = not c
        j = i
    return c


def dist_to_poly(pt, poly):
    p = np.array(pt)
    best = 1e9
    n = len(poly)
    for i in range(n):
        a = np.array(poly[i]); b = np.array(poly[(i + 1) % n])
        ab = b - a
        t = np.clip(np.dot(p - a, ab) / max(np.dot(ab, ab), 1e-18), 0, 1)
        best = min(best, np.linalg.norm(p - (a + ab * t)))
    return best


def fillet(poly, r, segs=4):
    """Round every corner of a closed polygon by radius r (clamped to half the shorter adjacent edge)."""
    out = []
    n = len(poly)
    for i in range(n):
        p0, p1, p2 = np.array(poly[i - 1], float), np.array(poly[i], float), np.array(poly[(i + 1) % n], float)
        a, b = p0 - p1, p2 - p1
        la, lb = np.linalg.norm(a), np.linalg.norm(b)
        if la < 1e-9 or lb < 1e-9:
            continue
        a, b = a / la, b / lb
        ang = math.acos(max(-1.0, min(1.0, float(np.dot(a, b)))))
        if ang > math.radians(175) or r <= 0:
            out.append(tuple(p1)); continue
        t = r / math.tan(ang / 2)
        t = min(t, la * 0.45, lb * 0.45)
        rr = t * math.tan(ang / 2)
        pa, pb = p1 + a * t, p1 + b * t
        bis = (a + b); bis /= np.linalg.norm(bis)
        c = p1 + bis * (rr / math.sin(ang / 2))
        a0 = math.atan2(*(pa - c)[::-1]); a1 = math.atan2(*(pb - c)[::-1])
        d = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
        for k in range(segs + 1):
            th = a0 + d * k / segs
            out.append((c[0] + rr * math.cos(th), c[1] + rr * math.sin(th)))
    return out


def offset_poly(poly, d):
    """Offset a CCW closed polygon outward by d (negative = inward), mitred and clamped."""
    P = [np.array(p, float) for p in ccw(poly)]
    n = len(P)
    out = []
    for i in range(n):
        p0, p1, p2 = P[i - 1], P[i], P[(i + 1) % n]
        e1 = p1 - p0; e2 = p2 - p1
        n1 = np.array([e1[1], -e1[0]]); n1 /= max(np.linalg.norm(n1), 1e-12)
        n2 = np.array([e2[1], -e2[0]]); n2 /= max(np.linalg.norm(n2), 1e-12)
        m = n1 + n2
        ml = np.linalg.norm(m)
        if ml < 1e-6:
            m = n1
        else:
            m = m / ml
            m = m / max(np.dot(m, n1), 0.35)
        out.append(tuple(p1 + m * d))
    return out


def inside_many(P, poly):
    """Vectorised even-odd test: P (N,2) array -> bool (N,)."""
    P = np.asarray(P, float)
    if len(P) == 0:
        return np.zeros(0, bool)
    A = np.asarray(poly, float); B = np.roll(A, -1, axis=0)
    out = np.zeros(len(P), bool)
    for k0 in range(0, len(P), 4096):
        Q = P[k0:k0 + 4096]
        x, y = Q[:, 0:1], Q[:, 1:2]
        yi, yj = A[None, :, 1], B[None, :, 1]
        xi, xj = A[None, :, 0], B[None, :, 0]
        cond = (yi > y) != (yj > y)
        den = np.where(np.abs(yj - yi) < 1e-300, 1e-300, (yj - yi))
        xc = (xj - xi) * (y - yi) / den + xi
        out[k0:k0 + 4096] = (np.count_nonzero(cond & (x < xc), axis=1) % 2) == 1
    return out


def dist_many(P, poly, closed=True):
    """Distance from each point to a polyline: (N,)."""
    P = np.asarray(P, float)
    if len(P) == 0:
        return np.zeros(0)
    A = np.asarray(poly, float)
    B = np.roll(A, -1, axis=0) if closed else A[1:]
    A = A if closed else A[:-1]
    best = np.full(len(P), 1e9)
    for p0 in range(0, len(P), 2048):
        Q = P[p0:p0 + 2048]
        for k0 in range(0, len(A), 256):
            a, b = A[k0:k0 + 256], B[k0:k0 + 256]
            ab = b - a
            ap = Q[:, None, :] - a[None, :, :]
            t = np.clip(np.sum(ap * ab[None], axis=2) / np.maximum(np.sum(ab * ab, axis=1), 1e-18)[None], 0, 1)
            d = np.linalg.norm(ap - ab[None] * t[:, :, None], axis=2)
            best[p0:p0 + 2048] = np.minimum(best[p0:p0 + 2048], d.min(axis=1))
    return best


def ellipse(cx, cy, rx, ry, n=48, rot=0.0):
    c, s = math.cos(rot), math.sin(rot)
    return [(cx + rx * math.cos(2 * math.pi * i / n) * c - ry * math.sin(2 * math.pi * i / n) * s,
             cy + rx * math.cos(2 * math.pi * i / n) * s + ry * math.sin(2 * math.pi * i / n) * c) for i in range(n)]


def superellipse(cx, cy, rx, ry, p=4.0, n=64):
    out = []
    for i in range(n):
        t = 2 * math.pi * i / n
        c, s = math.cos(t), math.sin(t)
        out.append((cx + rx * math.copysign(abs(c) ** (2 / p), c), cy + ry * math.copysign(abs(s) ** (2 / p), s)))
    return out


# ============================================================================= materials registry
MATS = {}


def mat(name, rgb, metal=0.0, rough=0.5, alpha=1.0, emit=None, coat=0.0):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = (*rgb, 1)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    if alpha < 1:
        p.inputs["Alpha"].default_value = alpha
        if "Transmission Weight" in p.inputs:
            p.inputs["Transmission Weight"].default_value = 0.0
    if emit is not None and "Emission Color" in p.inputs:
        p.inputs["Emission Color"].default_value = (*emit[0], 1)
        p.inputs["Emission Strength"].default_value = emit[1]
    if coat and "Coat Weight" in p.inputs:
        p.inputs["Coat Weight"].default_value = coat
        p.inputs["Coat Roughness"].default_value = 0.03
    MATS[name] = m
    return m


# ============================================================================= mesh assembly
class MeshBuilder:
    """Collects vertices with their own normals and UVs, then writes a mesh with custom split normals."""

    def __init__(self):
        self.v, self.n, self.uv, self.f = [], [], [], []

    def add_vert(self, p, n, uv=(0, 0)):
        self.v.append(tuple(float(c) for c in p)); self.n.append(tuple(float(c) for c in n)); self.uv.append(tuple(uv))
        return len(self.v) - 1

    def boundary_loops(self):
        """Closed chains of edges used by exactly one face (oriented so the face lies on the left)."""
        count = {}
        for f in self.f:
            for i in range(len(f)):
                a, b = f[i], f[(i + 1) % len(f)]
                k = (min(a, b), max(a, b))
                count[k] = count.get(k, 0) + 1
        nxt = {}
        for f in self.f:
            for i in range(len(f)):
                a, b = f[i], f[(i + 1) % len(f)]
                if count[(min(a, b), max(a, b))] == 1:
                    nxt[a] = b
        loops, seen = [], set()
        for a in list(nxt):
            if a in seen:
                continue
            lp = [a]; seen.add(a)
            b = nxt.get(a)
            while b is not None and b not in seen:
                lp.append(b); seen.add(b); b = nxt.get(b)
            if len(lp) > 2:
                loops.append(lp)
        return loops

    def add_face(self, idx):
        self.f.append(tuple(idx))

    def extend(self, other):
        off = len(self.v)
        self.v += other.v; self.n += other.n; self.uv += other.uv
        self.f += [tuple(i + off for i in f) for f in other.f]

    def mirrored(self):
        m = MeshBuilder()
        m.v = [(x, -y, z) for (x, y, z) in self.v]
        m.n = [(x, -y, z) for (x, y, z) in self.n]
        m.uv = list(self.uv)
        m.f = [tuple(reversed(f)) for f in self.f]
        return m

    def transformed(self, M):
        R = M.to_3x3()
        m = MeshBuilder()
        m.v = [tuple(M @ Vector(p)) for p in self.v]
        m.n = [tuple((R @ Vector(n)).normalized()) for n in self.n]
        m.uv = list(self.uv); m.f = list(self.f)
        return m

    def weld(self, tol=1e-6):
        """Merge coincident vertices (averaging their normals) — used on mirror seams."""
        key = {}
        remap = []
        nv, nn, nu = [], [], []
        for i, p in enumerate(self.v):
            k = (round(p[0] / tol), round(p[1] / tol), round(p[2] / tol))
            if k in key:
                j = key[k]
                a = Vector(nn[j]) + Vector(self.n[i])
                nn[j] = tuple(a.normalized()) if a.length > 1e-9 else nn[j]
                remap.append(j)
            else:
                key[k] = len(nv); remap.append(len(nv))
                nv.append(p); nn.append(self.n[i]); nu.append(self.uv[i])
        self.v, self.n, self.uv = nv, nn, nu
        faces = []
        for f in self.f:
            g = [remap[i] for i in f]
            if len(set(g)) == len(g):
                faces.append(tuple(g))
        self.f = faces
        return self

    def orient_by_normals(self):
        return self.orient()

    def orient(self):
        fixed = []
        for f in self.f:
            a, b, c = (np.array(self.v[f[0]]), np.array(self.v[f[1]]), np.array(self.v[f[2]]))
            gn = np.cross(b - a, c - a)
            if len(f) == 4:
                d = np.array(self.v[f[3]]); gn = gn + np.cross(c - a, d - a)
            avg = sum(np.array(self.n[i]) for i in f)
            fixed.append(tuple(reversed(f)) if np.dot(gn, avg) < 0 else f)
        self.f = fixed
        return self

    def to_object(self, name, material, group=None, collection=None):
        self.orient()
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        me.update(calc_edges=True)
        uvl = me.uv_layers.new(name="UVMap")
        for poly in me.polygons:
            poly.use_smooth = True
            for li in poly.loop_indices:
                uvl.data[li].uv = self.uv[me.loops[li].vertex_index]
        me.normals_split_custom_set_from_vertices([Vector(n).normalized() if Vector(n).length > 1e-9 else Vector((0, 0, 1)) for n in self.n])
        me.materials.append(material)
        o = bpy.data.objects.new(name, me)
        (collection or bpy.context.scene.collection).objects.link(o)
        o["group"] = group or material.name
        return o


def tri_count(objs):
    return sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs if o.type == "MESH")


# ============================================================================= surfaces
class Surface:
    """Base: map domain (u, v) -> 3D point; normals by central differences, oriented away from `core`
    (x0, x1, z): the segment on the car's centre line that every outer surface faces away from."""
    h = 1e-4
    core = None
    flip = False

    def onormal(self, u, v):
        n = np.asarray(self.normal(u, v), float)
        if self.core is not None:
            p = np.asarray(self.point(u, v), float)
            x0, x1, zc = self.core
            c = np.array([min(max(p[0], x0), x1), 0.0, zc])
            if np.dot(n, p - c) < 0:
                n = -n
        return -n if self.flip else n

    def point(self, u, v):
        raise NotImplementedError

    def normal(self, u, v):
        h = self.h
        pu = (np.array(self.point(u + h, v)) - np.array(self.point(u - h, v)))
        pv = (np.array(self.point(u, v + h)) - np.array(self.point(u, v - h)))
        n = np.cross(pu, pv)
        L = np.linalg.norm(n)
        return n / L if L > 1e-12 else np.array([0, 0, 1.0])

    def frame(self, u, v):
        """(point, normal, du-direction, dv-direction) — unit vectors."""
        h = self.h
        p = np.array(self.point(u, v), float)
        pu = np.array(self.point(u + h, v)) - np.array(self.point(u - h, v))
        pv = np.array(self.point(u, v + h)) - np.array(self.point(u, v - h))
        n = self.onormal(u, v)
        return p, n, pu / max(np.linalg.norm(pu), 1e-12), pv / max(np.linalg.norm(pv), 1e-12)


class Offset(Surface):
    """Another surface pushed along its normal (lamp lenses, inner skins)."""

    def __init__(self, base, d, flip=False):
        self.base, self.d, self.flip = base, d, flip

    def point(self, u, v):
        return np.array(self.base.point(u, v)) + self.base.onormal(u, v) * self.d

    def normal(self, u, v):
        return self.base.onormal(u, v)


class HeightField(Surface):
    """z = f(x, y) over the plan; domain coords are (x, y)."""

    def __init__(self, f):
        self.f = f

    def point(self, u, v):
        return (u, v, self.f(u, v))

    def normal(self, u, v):
        h = 1e-4
        fx = (self.f(u + h, v) - self.f(u - h, v)) / (2 * h)
        fy = (self.f(u, v + h) - self.f(u, v - h)) / (2 * h)
        n = np.array([-fx, -fy, 1.0])
        return n / np.linalg.norm(n)


class Lambda(Surface):
    def __init__(self, fn, core=None, flip=False):
        self.fn, self.core, self.flip = fn, core, flip

    def point(self, u, v):
        return self.fn(u, v)


# ============================================================================= panels
def panel(name, surf, outer, material, holes=(), density=0.03, edge=None, features=(), hem=None, uv_scale=1.0,
          mirror=False, weld_axis=None, group=None, hem_holes=True, no_hem=None, build=False, seam=None):
    """
    Mesh a region of `surf`.
    outer:    closed polygon in domain coords; holes: list of polygons.
    density:  interior spacing (domain units ~ metres); edge: boundary spacing (default density*0.5).
    features: open polylines in domain coords embedded as constraint edges (exact creases / seams).
    hem:      dict(r=, depth=) rolled edge on boundaries (real panel gaps); no_hem(u, v) -> True skips edges there
              (centre-line seams).
    mirror:   also build the y-mirrored copy (weld_axis: weld the centre seam).
    build:    return the MeshBuilder instead of an object.
    """
    edge = edge or density * 0.5
    loops = [ccw(resample_closed(outer, edge))] + [list(reversed(ccw(resample_closed(h, edge)))) for h in holes]
    verts, edges = [], []
    for lp in loops:
        base = len(verts)
        verts += lp
        k = len(lp)
        edges += [(base + i, base + (i + 1) % k) for i in range(k)]
    feat_pts = []
    for fl in features:
        pts = [p for p in resample_open(fl, edge) if inside(p, loops[0])]
        if len(pts) < 2:
            continue
        base = len(verts)
        verts += pts
        feat_pts += pts
        edges += [(base + i, base + i + 1) for i in range(len(pts) - 1)]
    xs = [p[0] for p in loops[0]]; ys = [p[1] for p in loops[0]]
    gy = np.arange(min(ys) + density * 0.5, max(ys), density * 0.866)
    G = []
    for j, y in enumerate(gy):
        gx = np.arange(min(xs) + density * (0.5 + 0.5 * (j % 2)), max(xs), density)
        G += [(float(x), float(y)) for x in gx]
    if G:
        G = np.array(G)
        keep = inside_many(G, loops[0])
        for h in loops[1:]:
            keep &= ~inside_many(G, h)
        G = G[keep]
        if len(G):
            dmin = np.min(np.stack([dist_many(G, lp) for lp in loops]), axis=0)
            G = G[dmin > density * 0.55]
        if len(G) and feat_pts:
            G = G[dist_many(G, feat_pts, closed=False) > density * 0.45]
        verts += [tuple(p) for p in G]
    cv, ce, cf, _, _, _ = delaunay_2d_cdt([Vector(v) for v in verts], edges, [], 0, 1e-10)
    C = np.array([[sum(cv[i][0] for i in f) / len(f), sum(cv[i][1] for i in f) / len(f)] for f in cf])
    keep = inside_many(C, loops[0])
    for h in loops[1:]:
        keep &= ~inside_many(C, h)
    mb = MeshBuilder()
    idx = {}
    for f, k in zip(cf, keep):
        if not k:
            continue
        for i in f:
            if i not in idx:
                u, v = cv[i]
                idx[i] = mb.add_vert(surf.point(u, v), surf.onormal(u, v), (u * uv_scale, v * uv_scale))
        mb.add_face([idx[i] for i in f])
    if seam is not None:
        # vertices on the centre-line seam sit exactly on y = 0 with no sideways normal (so the mirror welds shut)
        for i, (u, v) in enumerate(mb.uv):
            if seam(u / uv_scale, v / uv_scale):
                x, y, z = mb.v[i]
                mb.v[i] = (x, 0.0, z)
                nx, ny, nz = mb.n[i]
                L = math.sqrt(nx * nx + nz * nz) or 1.0
                mb.n[i] = (nx / L, 0.0, nz / L)
    mb.orient_by_normals()
    if hem:
        hem_boundary(mb, hem, no_hem)
    if mirror:
        m2 = mb.mirrored()
        mb.extend(m2)
        if weld_axis is not None:
            mb.weld(2e-5)
    if build:
        return mb
    return mb.to_object(name, material if not isinstance(material, str) else MATS[material], group)


def hem_boundary(mb, hem, no_hem=None):
    """Roll every open edge of the mesh over (quarter round radius r down the normal, then a straight return of
    `depth`), so panel gaps read as real gaps. Edges whose both ends satisfy no_hem(domain u, v) are left open."""
    r, depth = hem.get("r", 0.003), hem.get("depth", 0.012)
    segs = hem.get("segs", 3)
    for lp in mb.boundary_loops():
        n = len(lp)
        P = [np.array(mb.v[i]) for i in lp]
        N = [np.array(mb.n[i]) for i in lp]
        cols = []
        for k in range(n):
            a, b, c = P[k - 1], P[k], P[(k + 1) % n]
            t = c - a
            t /= max(np.linalg.norm(t), 1e-12)
            nrm = N[k] / max(np.linalg.norm(N[k]), 1e-12)
            # faces lie on the left of the loop direction (looking down the normal) -> outward = t x n
            o = np.cross(t, nrm)
            o -= nrm * np.dot(o, nrm)
            o /= max(np.linalg.norm(o), 1e-12)
            col = [lp[k]]
            for j in range(1, segs + 1):
                th = (math.pi / 2) * j / segs
                q = b + o * r * math.sin(th) - nrm * r * (1 - math.cos(th))
                col.append(mb.add_vert(q, nrm * math.cos(th) + o * math.sin(th), mb.uv[lp[k]]))
            col.append(mb.add_vert(b + o * r - nrm * depth, o, mb.uv[lp[k]]))
            cols.append(col)
        for k in range(n):
            j = (k + 1) % n
            if no_hem and no_hem(*mb.uv[lp[k]]) and no_hem(*mb.uv[lp[j]]):
                continue
            for q in range(len(cols[k]) - 1):
                mb.add_face((cols[k][q], cols[j][q], cols[j][q + 1], cols[k][q + 1]))


# ============================================================================= wall band (swept round the plan outline)
class WallBand(Surface):
    """
    Plan outline O(s) (the body's widest line), s = arc length from the front centre (y=0) round the side to the
    rear centre. A profile of feature points P_k(s) = (d_k, z_k): d = outward offset from O along the plan normal.
    Domain coords: (s, V) with V = v * VSCALE, v in [0, 1] split into fixed fractions per profile segment.
    """
    VSCALE = 1.0

    def __init__(self, outline_pts, profile, vfrac, crease=(), kind="natural", step=0.002):
        # outline: smooth spline through control points, then dense arc-length table
        pts = np.array(outline_pts, float)
        t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
        sx, sy = Spline(t, pts[:, 0], kind), Spline(t, pts[:, 1], kind)
        tt = np.linspace(0, t[-1], int(t[-1] / step) + 1)
        X, Y = sx(tt), sy(tt)
        seg = np.linalg.norm(np.diff(np.stack([X, Y], 1), axis=0), axis=1)
        S = np.concatenate([[0], np.cumsum(seg)])
        self.L = S[-1]
        self.S = np.linspace(0, self.L, len(S))
        self.X = np.interp(self.S, S, X); self.Y = np.interp(self.S, S, Y)
        tx = np.gradient(self.X); ty = np.gradient(self.Y)
        k = 9
        ker = np.ones(k) / k
        tx = np.convolve(np.pad(tx, k // 2, mode="edge"), ker, "valid"); ty = np.convolve(np.pad(ty, k // 2, mode="edge"), ker, "valid")
        L = np.hypot(tx, ty)
        self.TX, self.TY = tx / L, ty / L
        # outward normal: the outline runs front -> side -> rear with y >= 0, so outward = (ty, -tx) rotated...
        self.NX, self.NY = self.TY * -1, self.TX * 1
        if self.NY[len(self.NY) // 2] < 0:
            self.NX, self.NY = -self.NX, -self.NY
        self.profile = profile          # list of callables s -> (d, z)
        self.ST = self.S[::2]
        self.PD = np.array([[p(si)[0] for si in self.ST] for p in profile])
        self.PZ = np.array([[p(si)[1] for si in self.ST] for p in profile])
        self.vfrac = np.array(vfrac, float)
        self.vk = np.concatenate([[0], np.cumsum(self.vfrac)]) / np.sum(self.vfrac)
        self.crease = set(crease)       # indices of profile points that are creases (one-sided tangents)

    # --- outline lookups
    def O(self, s):
        return np.interp(s, self.S, self.X), np.interp(s, self.S, self.Y), np.interp(s, self.S, self.NX), np.interp(s, self.S, self.NY)

    def s_at_x(self, x, side=True):
        """s on the side run where the outline's x == x (side: the long y-positive run)."""
        i0 = int(np.argmax(self.Y))
        # side run is monotone in x (decreasing) between the corners; search the whole table for the y-max branch
        mask = self.Y > 0.5 * self.Y.max()
        idx = np.where(mask)[0]
        xs = self.X[idx]
        return float(np.interp(-x, -xs, self.S[idx]))

    def s_at_y_front(self, y):
        i = int(np.argmax(self.Y > y))
        return float(self.S[i])

    def s_at_y_rear(self, y):
        idx = np.where(self.Y >= y)[0]
        return float(self.S[idx[-1]])

    # --- profile
    def _pts(self, s):
        return [(np.interp(s, self.ST, self.PD[k]), np.interp(s, self.ST, self.PZ[k])) for k in range(len(self.profile))]

    def section(self, s, v):
        P = self._pts(s)
        K = len(P) - 1
        v = min(max(v, 0.0), 1.0)
        k = min(int(np.searchsorted(self.vk, v, side="right") - 1), K - 1)
        t = (v - self.vk[k]) / max(self.vk[k + 1] - self.vk[k], 1e-12)
        p0, p1 = np.array(P[k], float), np.array(P[k + 1], float)
        chord = np.linalg.norm(p1 - p0)

        def tangent(i, side):
            # Catmull-Rom style tangent at P[i]; creases use the chord on the requested side
            if i in self.crease or i == 0 or i == K:
                a = np.array(P[min(i + 1, K)]) - np.array(P[i]) if side > 0 else np.array(P[i]) - np.array(P[max(i - 1, 0)])
                if np.linalg.norm(a) < 1e-9:
                    a = np.array(P[min(i + 1, K)]) - np.array(P[max(i - 1, 0)])
            else:
                a = np.array(P[i + 1]) - np.array(P[i - 1])
            L = np.linalg.norm(a)
            return a / L if L > 1e-12 else a

        m0, m1 = tangent(k, +1) * chord, tangent(k + 1, -1) * chord
        h00 = 2 * t ** 3 - 3 * t ** 2 + 1; h10 = t ** 3 - 2 * t ** 2 + t
        h01 = -2 * t ** 3 + 3 * t ** 2; h11 = t ** 3 - t ** 2
        return h00 * p0 + h10 * m0 + h01 * p1 + h11 * m1

    def point(self, u, V):
        s, v = u, V / self.VSCALE
        ox, oy, nx, ny = self.O(s)
        d, z = self.section(s, v)
        return (ox + nx * d, oy + ny * d, z)

    def v_at_z(self, s, z, lo=0.0, hi=1.0):
        """Invert height -> v on the monotone part of the profile [lo, hi]."""
        a, b = lo, hi
        za, zb = self.section(s, a)[1], self.section(s, b)[1]
        if (z - za) * (z - zb) > 0:
            return a if abs(z - za) < abs(z - zb) else b
        for _ in range(40):
            m = (a + b) / 2
            zm = self.section(s, m)[1]
            if (zm - z) * (za - z) > 0:
                a, za = m, zm
            else:
                b = m
        return (a + b) / 2

    def dom(self, s, z, lo=0.0, hi=1.0):
        """Domain coords for (s, height)."""
        return (s, self.v_at_z(s, z, lo, hi) * self.VSCALE)


# ============================================================================= generic swept band between two 3D curves
class Band(Surface):
    """Ruled-plus-bulge surface between a base curve A(u) and a top curve B(u) (u = shared parameter);
    bulge(u) pushes the middle outward along `out(u)` with a sine profile. Domain (u, w), w in [0, 1]."""

    def __init__(self, A, B, out, bulge=lambda u: 0.0, shape=lambda w: math.sin(math.pi * w)):
        self.A, self.B, self.out, self.bulge, self.shape = A, B, out, bulge, shape

    def point(self, u, w):
        a, b = np.array(self.A(u)), np.array(self.B(u))
        return a + (b - a) * w + np.array(self.out(u)) * self.bulge(u) * self.shape(w)


# ============================================================================= simple solids for small parts
def lathe(name, prof, material, centre=(0, 0, 0), axis="y", segs=48, group=None, cap=False, smooth_angle=None, a0=0.0, a1=2 * math.pi):
    """Revolve a (r, h) profile about an axis. Normals from the profile (crisp where the profile has corners if smooth_angle set)."""
    mb = MeshBuilder()
    pr = [np.array(p, float) for p in prof]
    nprof = len(pr)
    # profile normals (2D): perpendicular to the averaged tangent, split at sharp corners
    pn = []
    for i in range(nprof):
        ta = pr[i] - pr[i - 1] if i > 0 else pr[1] - pr[0]
        tb = pr[i + 1] - pr[i] if i < nprof - 1 else pr[i] - pr[i - 1]
        ta /= max(np.linalg.norm(ta), 1e-12); tb /= max(np.linalg.norm(tb), 1e-12)
        sharp = smooth_angle is not None and math.degrees(math.acos(max(-1, min(1, float(np.dot(ta, tb)))))) > smooth_angle
        pn.append((ta, tb, sharp))
    full = abs(a1 - a0 - 2 * math.pi) < 1e-6
    nseg = segs if full else segs + 1
    cols = []
    for s in range(nseg):
        th = a0 + (a1 - a0) * s / segs
        c, sn = math.cos(th), math.sin(th)
        col = []
        for i, (r, h) in enumerate(pr):
            ta, tb, sharp = pn[i]
            for tvec in ((ta, tb) if sharp else ((ta + tb),)):
                tv = tvec / max(np.linalg.norm(tvec), 1e-12)
                nr, nh = tv[1], -tv[0]          # rotate tangent (dr, dh) by -90°
                if axis == "y":
                    p = (centre[0] + r * c, centre[1] + h, centre[2] + r * sn); n = (nr * c, nh, nr * sn)
                elif axis == "x":
                    p = (centre[0] + h, centre[1] + r * c, centre[2] + r * sn); n = (nh, nr * c, nr * sn)
                else:
                    p = (centre[0] + r * c, centre[1] + r * sn, centre[2] + h); n = (nr * c, nr * sn, nh)
                col.append(mb.add_vert(p, n, (s / segs, i / nprof)))
        cols.append(col)
    for s in range(segs):
        A, B = cols[s], cols[(s + 1) % nseg] if full else cols[s + 1]
        for k in range(len(A) - 1):
            mb.add_face((A[k], A[k + 1], B[k + 1], B[k]))
    return mb


def extrude_poly(name, poly2, z0, z1, material, plane="xz", at=0.0, group=None, bevel=0.0):
    """Prism from a 2D polygon (crisp sides, flat caps). plane='xz': polygon in (x,z), extruded along y from z0..z1, etc."""
    mb = MeshBuilder()
    P = ccw(poly2)
    n = len(P)

    def to3(u, v, w):
        if plane == "xz":
            return (u, w, v)
        if plane == "yz":
            return (w, u, v)
        return (u, v, w)
    capn0 = {"xz": (0, -1, 0), "yz": (-1, 0, 0), "xy": (0, 0, -1)}[plane]
    capn1 = tuple(-c for c in capn0)
    cv, ce, cf, _, _, _ = delaunay_2d_cdt([Vector(p) for p in P], [(i, (i + 1) % n) for i in range(n)], [], 1, 1e-9)
    for (w, nn, flip) in ((z0, capn0, True), (z1, capn1, False)):
        ids = [mb.add_vert(to3(c[0], c[1], w), nn, (c[0], c[1])) for c in cv]
        for f in cf:
            mb.add_face([ids[i] for i in (reversed(f) if flip else f)])
    for i in range(n):
        a, b = np.array(P[i]), np.array(P[(i + 1) % n])
        e = b - a
        nn2 = np.array([e[1], -e[0]]); nn2 /= max(np.linalg.norm(nn2), 1e-12)
        nn3 = to3(nn2[0], nn2[1], 0)
        ids = [mb.add_vert(to3(a[0], a[1], z0), nn3), mb.add_vert(to3(b[0], b[1], z0), nn3),
               mb.add_vert(to3(b[0], b[1], z1), nn3), mb.add_vert(to3(a[0], a[1], z1), nn3)]
        mb.add_face(ids)
    return mb


def sweep(name, path, section, up=(0, 0, 1), closed_section=True, twist=None):
    """Sweep a 2D section (list of (a, b): a along `side`, b along `up'`) along a 3D path. Smooth normals."""
    mb = MeshBuilder()
    P = [np.array(p, float) for p in path]
    rings = []
    for i, p in enumerate(P):
        t = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]
        t /= max(np.linalg.norm(t), 1e-12)
        u0 = np.array(up, float)
        side = np.cross(t, u0); side /= max(np.linalg.norm(side), 1e-12)
        upv = np.cross(side, t)
        sec = section(i / (len(P) - 1)) if callable(section) else section
        rings.append([(p + side * a + upv * b) for (a, b) in sec])
    m = len(rings[0])
    ids = []
    for i, rg in enumerate(rings):
        row = []
        for k, q in enumerate(rg):
            prev, nxt = rg[k - 1], rg[(k + 1) % m]
            c = sum(rg) / m
            nn = q - c; nn /= max(np.linalg.norm(nn), 1e-12)
            row.append(mb.add_vert(q, nn, (i / len(rings), k / m)))
        ids.append(row)
    for i in range(len(ids) - 1):
        for k in range(m if closed_section else m - 1):
            mb.add_face((ids[i][k], ids[i][(k + 1) % m], ids[i + 1][(k + 1) % m], ids[i + 1][k]))
    return mb


def recompute_normals(mb, angle=35):
    """Flat-ish parts: area-weighted vertex normals split at hard angles (rebuilds verts per face corner group)."""
    me = bpy.data.meshes.new("tmp")
    me.from_pydata(mb.v, [], mb.f)
    me.update(calc_edges=True)
    bm = bmesh.new(); bm.from_mesh(me)
    bm.normal_update()
    out = MeshBuilder()
    for f in bm.faces:
        ids = []
        for l in f.loops:
            # average normals of faces around the vertex within `angle` of this face
            acc = Vector((0, 0, 0))
            for g in l.vert.link_faces:
                if g.normal.angle(f.normal, 0) <= math.radians(angle):
                    acc += g.normal * g.calc_area()
            nn = acc.normalized() if acc.length > 1e-12 else f.normal
            ids.append(out.add_vert(tuple(l.vert.co), tuple(nn), mb.uv[l.vert.index] if l.vert.index < len(mb.uv) else (0, 0)))
        out.add_face(ids)
    bm.free(); bpy.data.meshes.remove(me)
    return out


# ============================================================================= studio renders
OUT = __import__("os").path.join(__import__("os").path.dirname(__import__("os").path.abspath(__file__)), "..", "out")


def _gpu(sc):
    try:
        cp = bpy.context.preferences.addons["cycles"].preferences
        for kind in ("OPTIX", "CUDA", "HIP", "ONEAPI", "METAL"):
            try:
                cp.compute_device_type = kind
                cp.get_devices()
                if any(d.type == kind for d in cp.devices):
                    for d in cp.devices:
                        d.use = d.type == kind
                    break
            except Exception:
                continue
        sc.cycles.device = "GPU"
    except Exception:
        pass


def studio(floor=(0.05, 0.05, 0.055), bg=(0.035, 0.037, 0.042)):
    """Car-studio lighting: overhead softbox, two long side strips (they show surface quality in the paint), rim lights."""
    import os
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    _gpu(sc)
    sc.cycles.use_denoising = True
    try:
        sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    w = bpy.data.worlds.new("studio"); sc.world = w; w.use_nodes = True
    b = w.node_tree.nodes["Background"]; b.inputs[0].default_value = (*bg, 1); b.inputs[1].default_value = 1.0
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=40)
    gm = bpy.data.meshes.new("floor"); bm.to_mesh(gm); bm.free()
    fl = bpy.data.objects.new("floor", gm); sc.collection.objects.link(fl)
    fl.data.materials.append(mat("_floor", floor, 0.0, 0.35))

    def box(nm, loc, size, rot, strength, cam_visible=False):
        bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.5)
        me = bpy.data.meshes.new(nm); bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new(nm, me); sc.collection.objects.link(ob)
        ob.location = loc; ob.scale = (size[0], size[1], 1); ob.rotation_euler = rot
        m = bpy.data.materials.new(nm); m.use_nodes = True
        nt = m.node_tree; nt.nodes.clear()
        em = nt.nodes.new("ShaderNodeEmission"); em.inputs[1].default_value = strength
        out = nt.nodes.new("ShaderNodeOutputMaterial"); nt.links.new(em.outputs[0], out.inputs[0])
        ob.data.materials.append(m)
        ob.visible_camera = cam_visible
    box("top", (0, 0, 4.6), (8, 2.6, 1), (math.pi, 0, 0), 7)
    box("stripL", (0, 4.2, 2.2), (11, 0.5, 1), (math.radians(110), 0, 0), 14)
    box("stripR", (0, -4.2, 2.2), (11, 0.5, 1), (math.radians(-110), 0, 0), 14)
    box("stripL2", (0, 4.6, 0.9), (11, 0.25, 1), (math.radians(95), 0, 0), 8)
    box("stripR2", (0, -4.6, 0.9), (11, 0.25, 1), (math.radians(-95), 0, 0), 8)
    box("back", (-7, 0, 2.0), (0.8, 6, 1), (0, math.radians(-110), 0), 5)
    box("front", (7, 0, 2.0), (0.8, 6, 1), (0, math.radians(110), 0), 5)
    sun = bpy.data.lights.new("key", "AREA"); sun.energy = 900; sun.size = 3
    so = bpy.data.objects.new("key", sun); sc.collection.objects.link(so)
    so.location = (4, -5, 5); so.rotation_euler = (Vector((0, 0, 0.6)) - Vector(so.location)).to_track_quat("-Z", "Y").to_euler()


def shoot(prefix, views, size=(1600, 900), samples=48, ortho=None):
    """views: name -> (cam location, target, lens) ; ortho: name -> (location, target, ortho_scale)."""
    import os
    sc = bpy.context.scene
    sc.cycles.samples = samples
    sc.render.resolution_x, sc.render.resolution_y = size
    cd = bpy.data.cameras.new("cam")
    cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
    only = os.environ.get("VIEWS")
    paths = []
    allv = dict(views or {})
    for k, v in (ortho or {}).items():
        allv[k] = (v[0], v[1], -v[2])
    for name, (loc, tgt, lens) in allv.items():
        if only and name not in only.split(","):
            continue
        cam.location = loc
        cam.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        if lens < 0:
            cd.type = "ORTHO"; cd.ortho_scale = -lens
        else:
            cd.type = "PERSP"; cd.lens = lens
        p = os.path.join(OUT, f"{prefix}_{name}.png")
        sc.render.filepath = p
        bpy.ops.render.render(write_still=True)
        paths.append(p)
    return paths


# ============================================================================= curves and Coons patches
class Curve3:
    """3D polyline evaluated by normalised arc length t in [0, 1]."""

    def __init__(self, pts):
        P = np.asarray(pts, float)
        d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
        self.P, self.d, self.L = P, d / max(d[-1], 1e-12), float(d[-1])

    def __call__(self, t):
        t = min(max(t, 0.0), 1.0)
        return np.array([np.interp(t, self.d, self.P[:, k]) for k in range(3)])


def bezier3(p0, p1, p2, p3, n=48):
    p0, p1, p2, p3 = (np.asarray(p, float) for p in (p0, p1, p2, p3))
    return [((1 - t) ** 3) * p0 + 3 * ((1 - t) ** 2) * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * p3 for t in np.linspace(0, 1, n)]


def quad_curve(p0, p2, bulge, n=40):
    """Gently bowed line from p0 to p2: the midpoint pushed by the vector `bulge`."""
    p0, p2, b = np.asarray(p0, float), np.asarray(p2, float), np.asarray(bulge, float)
    p1 = (p0 + p2) / 2 + b * 2
    return [((1 - t) ** 2) * p0 + 2 * (1 - t) * t * p1 + t * t * p2 for t in np.linspace(0, 1, n)]


class Coons(Surface):
    """Bilinearly blended Coons patch from four boundary curves (B bottom, T top along u; Lc left, Rc right along w).
    Domain: (u * su, w * sw) so triangles are roughly square in metres. Optional bulge pushes the interior out
    along the patch normal: bulge * sin(pi u)^pu * sin(pi w)^pw."""

    def __init__(self, B, T, Lc, Rc, su=None, sw=None, bulge=0.0, pu=1.0, pw=1.0, core=None):
        self.B, self.T, self.Lc, self.Rc = B, T, Lc, Rc
        self.su = su or max(B.L, T.L)
        self.sw = sw or max(Lc.L, Rc.L)
        self.bulge, self.pu, self.pw, self.core = bulge, pu, pw, core
        self.c00, self.c10, self.c01, self.c11 = B(0), B(1), T(0), T(1)

    def _base(self, u, w):
        return ((1 - w) * self.B(u) + w * self.T(u) + (1 - u) * self.Lc(w) + u * self.Rc(w)
                - ((1 - u) * (1 - w) * self.c00 + u * (1 - w) * self.c10 + (1 - u) * w * self.c01 + u * w * self.c11))

    def point(self, U, Wd):
        u, w = U / self.su, Wd / self.sw
        p = self._base(u, w)
        if self.bulge:
            h = 1e-4
            pu = self._base(min(u + h, 1), w) - self._base(max(u - h, 0), w)
            pw = self._base(u, min(w + h, 1)) - self._base(u, max(w - h, 0))
            n = np.cross(pu, pw); n /= max(np.linalg.norm(n), 1e-12)
            if self.core is not None:
                x0, x1, zc = self.core
                c = np.array([min(max(p[0], x0), x1), 0.0, zc])
                if np.dot(n, p - c) < 0:
                    n = -n
            amp = self.bulge * (math.sin(math.pi * min(max(u, 0), 1)) ** self.pu) * (math.sin(math.pi * min(max(w, 0), 1)) ** self.pw)
            p = p + n * amp
        return p


# ============================================================================= openings (pockets behind holes) and parts
def pocket(name, surf, poly, depth, wall_mat, back_mat=None, density=0.012, back_offset=None, hem_r=0.0028, group=None, mirror=False,
           seam=None, build=False, taper=0.0, skip=None):
    """Walls swept from an opening's outline straight back along the surface normal, plus an optional back face.
    `taper` shrinks the outline as it goes back (a drafted mould)."""
    lp = ccw(resample_closed(offset_poly(poly, -(hem_r + 0.0015)), density))
    n = len(lp)
    mb = MeshBuilder()
    cols = []
    cen = np.mean(np.array(lp), axis=0)
    for (u, v) in lp:
        p, nrm, du, dv = surf.frame(u, v)
        q2 = np.array([u, v]) + (cen - np.array([u, v])) * taper
        pb = np.array(surf.point(*q2)) - surf.onormal(*q2) * depth
        cols.append((p, pb))
    for i in range(n):
        j = (i + 1) % n
        if skip and skip(*lp[i]) and skip(*lp[j]):
            continue
        a0, a1 = cols[i]; b0, b1 = cols[j]
        e = b0 - a0
        nn = np.cross(e, a1 - a0)
        L_ = np.linalg.norm(nn)
        nn = nn / L_ if L_ > 1e-12 else nn
        ids = [mb.add_vert(a0, nn), mb.add_vert(b0, nn), mb.add_vert(b1, nn), mb.add_vert(a1, nn)]
        mb.add_face(ids)
    # walls face into the opening: orient them toward the opening's centre line
    cen3 = np.array(surf.point(*cen)) - surf.onormal(*cen) * depth * 0.5
    fixed = []
    for f in mb.f:
        P = [np.array(mb.v[k]) for k in f]
        gn = np.cross(P[1] - P[0], P[2] - P[0])
        mid = sum(P) / 4
        if np.dot(gn, cen3 - mid) < 0:
            f = tuple(reversed(f))
            for k in f:
                mb.n[k] = tuple(-np.array(mb.n[k]))
        fixed.append(f)
    mb.f = fixed
    for k in range(len(mb.n)):
        pass
    if mirror:
        mb.extend(mb.mirrored())
    out = []
    if not build:
        mat_ = wall_mat if not isinstance(wall_mat, str) else MATS[wall_mat]
        me = MeshBuilder(); me.extend(mb)
        me.f = [tuple(f) for f in me.f]
        o = _raw_object(name + "_wall", me, mat_, group)
        out.append(o)
    if back_mat:
        bs = Offset(surf, -(back_offset if back_offset is not None else depth))
        lp2 = [tuple(np.array(q) + (cen - np.array(q)) * taper) for q in lp]
        out.append(panel(name + "_back", bs, lp2, back_mat, density=density * 2, mirror=mirror, weld_axis=0 if (mirror and seam) else None,
                         seam=seam, group=group or (back_mat if isinstance(back_mat, str) else back_mat.name)))
    return out


def _raw_object(name, mb, material, group=None):
    """Like to_object but keeps the given winding (already oriented)."""
    me = bpy.data.meshes.new(name)
    me.from_pydata(mb.v, [], mb.f)
    me.update(calc_edges=True)
    uvl = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        poly.use_smooth = True
        for li in poly.loop_indices:
            uvl.data[li].uv = mb.uv[me.loops[li].vertex_index]
    me.normals_split_custom_set_from_vertices([Vector(n).normalized() if Vector(n).length > 1e-9 else Vector((0, 0, 1)) for n in mb.n])
    me.materials.append(material)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o["group"] = group or material.name
    return o


def place(mb, origin, xdir, ydir, zdir):
    """Move a part built in a local frame (x, y, z) into the world frame."""
    M = Matrix(((xdir[0], ydir[0], zdir[0], origin[0]), (xdir[1], ydir[1], zdir[1], origin[1]),
                (xdir[2], ydir[2], zdir[2], origin[2]), (0, 0, 0, 1)))
    return mb.transformed(M)


def frame_on(surf, u, v, forward=(1, 0, 0)):
    """A frame on a surface: z = normal, x = projection of `forward` on the tangent plane."""
    p, n, du, dv = surf.frame(u, v)
    f = np.array(forward, float)
    x = f - n * np.dot(f, n)
    if np.linalg.norm(x) < 1e-6:
        x = du
    x /= np.linalg.norm(x)
    y = np.cross(n, x)
    return p, x, y, n


def two_sided(mb):
    """Add a flipped copy (reversed winding, negated normals): renders correctly from either side in engines that cull
    back faces (Roblox), whatever way the source faced."""
    m2 = MeshBuilder()
    m2.v = list(mb.v); m2.uv = list(mb.uv)
    m2.n = [(-a, -b, -c) for (a, b, c) in mb.n]
    m2.f = [tuple(reversed(f)) for f in mb.f]
    out = MeshBuilder(); out.extend(mb); out.extend(m2)
    return out


def obj(name, mb, material, group=None, smooth=None, sided=2):
    """MeshBuilder -> object; smooth=angle recomputes normals with hard edges above the angle; sided=2 makes it
    two-sided (default for small parts), sided=1 keeps the faces as oriented by their normals."""
    if smooth is not None:
        mb = recompute_normals(mb, smooth)
    mb.orient()
    if sided == 2:
        mb = two_sided(mb)
    return mb.to_object(name, material if not isinstance(material, str) else MATS[material], group) if False else _raw_object(
        name, mb, material if not isinstance(material, str) else MATS[material], group)


def box(x0, x1, y0, y1, z0, z1, r=0.0):
    """Axis-aligned box as a MeshBuilder (flat normals)."""
    mb = MeshBuilder()
    P = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    faces = [((0, 3, 2, 1), (0, 0, -1)), ((4, 5, 6, 7), (0, 0, 1)), ((0, 1, 5, 4), (0, -1, 0)), ((1, 2, 6, 5), (1, 0, 0)),
             ((2, 3, 7, 6), (0, 1, 0)), ((3, 0, 4, 7), (-1, 0, 0))]
    for f, n in faces:
        ids = [mb.add_vert(P[i], n) for i in f]
        mb.add_face(ids)
    return mb


def cylinder(r, h, segs=32, caps=True, r2=None):
    """Cylinder along local z from 0..h (radius r -> r2), smooth sides, flat caps."""
    r2 = r if r2 is None else r2
    mb = lathe("c", [(r, 0.0), (r2, h)], None, axis="z", segs=segs)
    if caps:
        for (rr, z, nz) in ((r, 0.0, -1), (r2, h, 1)):
            c = mb.add_vert((0, 0, z), (0, 0, nz))
            ring = [mb.add_vert((rr * math.cos(2 * math.pi * k / segs), rr * math.sin(2 * math.pi * k / segs), z), (0, 0, nz)) for k in range(segs)]
            for k in range(segs):
                f = (c, ring[k], ring[(k + 1) % segs]) if nz > 0 else (c, ring[(k + 1) % segs], ring[k])
                mb.add_face(f)
    return mb


def superellipsoid(a, b, c, e1=0.6, e2=0.6, nu=40, nv=24):
    """Rounded box-ish solid, semi-axes a (x), b (y), c (z); smooth normals from the implicit gradient."""
    mb = MeshBuilder()

    def sp(w, m):
        return math.copysign(abs(w) ** m, w)
    rows = []
    for i in range(nv + 1):
        eta = -math.pi / 2 + math.pi * i / nv
        row = []
        for j in range(nu):
            om = -math.pi + 2 * math.pi * j / nu
            x = a * sp(math.cos(eta), e1) * sp(math.cos(om), e2)
            y = b * sp(math.cos(eta), e1) * sp(math.sin(om), e2)
            z = c * sp(math.sin(eta), e1)
            # gradient of the implicit form
            gx = (2 / e2) * sp(x / a, 2 / e2 - 1) / a if abs(x) > 1e-12 else 0.0
            gy = (2 / e2) * sp(y / b, 2 / e2 - 1) / b if abs(y) > 1e-12 else 0.0
            gz = (2 / e1) * sp(z / c, 2 / e1 - 1) / c if abs(z) > 1e-12 else 0.0
            n = np.array([gx, gy, gz])
            if np.linalg.norm(n) < 1e-9:
                n = np.array([0, 0, math.copysign(1, z)])
            row.append(mb.add_vert((x, y, z), n / np.linalg.norm(n)))
        rows.append(row)
    for i in range(nv):
        for j in range(nu):
            mb.add_face((rows[i][j], rows[i][(j + 1) % nu], rows[i + 1][(j + 1) % nu], rows[i + 1][j]))
    return mb


def apply_maps(matname, normal=None, color=None, scale=1.0, strength=1.0, rough_img=None):
    """Hook generated texture maps into a preview material (UVs are the panel domain in metres; `scale` repeats per metre)."""
    import os
    m = MATS.get(matname)
    if m is None:
        return
    nt = m.node_tree
    p = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    uv = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (scale, scale, 1)
    nt.links.new(uv.outputs["UV"], mp.inputs["Vector"])
    if normal and os.path.exists(normal):
        it = nt.nodes.new("ShaderNodeTexImage"); it.image = bpy.data.images.load(normal); it.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = strength
        nt.links.new(mp.outputs["Vector"], it.inputs["Vector"]); nt.links.new(it.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], p.inputs["Normal"])
    if color and os.path.exists(color):
        ic = nt.nodes.new("ShaderNodeTexImage"); ic.image = bpy.data.images.load(color)
        nt.links.new(mp.outputs["Vector"], ic.inputs["Vector"]); nt.links.new(ic.outputs["Color"], p.inputs["Base Color"])
