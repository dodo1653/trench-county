# z-fight scan + fix for merged building meshes (one object per look group).
# Faces of DIFFERENT objects that face the same way on (almost) the same plane and overlap flicker in Roblox as the camera
# moves. fix(objs) separates every such pair: the smaller face (the detail: rug, frame, fascia, tile) stays, the larger one
# (slab, wall, roof end) is pushed back along its normal so the two end up SEP studs apart. If the larger piece is too thin
# to push, the smaller face is pulled forward instead.
#   standalone:  HOUSE=2 SKIP_RENDER=1 blender -b --factory-startup --python houses.py --python zscan.py
#   (homekit.export_house calls fix() before exporting; set NOZFIX=1 to skip it)
import bpy, bmesh, os
from collections import defaultdict
from mathutils import Vector

TOL = float(os.environ.get("ZTOL", "0.05"))      # planes closer than this count as the same plane
SEP = float(os.environ.get("ZSEP", "0.06"))      # separation the fix leaves between them
MINA = float(os.environ.get("ZMINA", "0.02"))    # ignore overlaps smaller than this (square studs)


def _area2(poly):
    return sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly))) / 2


def _isect(p1, p2, e0, e1):
    x1, y1 = p1; x2, y2 = p2; x3, y3 = e0; x4, y4 = e1
    den = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4)
    if abs(den) < 1e-12:
        return p2
    t = ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / den
    return (x1 + t * (x2 - x1), y1 + t * (y2 - y1))


def _overlap(subject, clipper):
    """Area of subject clipped by a convex clipper (Sutherland-Hodgman)."""
    s = 1 if _area2(clipper) >= 0 else -1
    out = subject
    for i in range(len(clipper)):
        e0, e1 = clipper[i], clipper[(i + 1) % len(clipper)]
        inp, out = out, []
        if not inp:
            return 0.0
        def inside(pt):
            return s * ((e1[0] - e0[0]) * (pt[1] - e0[1]) - (e1[1] - e0[1]) * (pt[0] - e0[0])) >= -1e-9
        for j in range(len(inp)):
            cur, prev = inp[j], inp[j - 1]
            ci, pi = inside(cur), inside(prev)
            if ci:
                if not pi:
                    out.append(_isect(prev, cur, e0, e1))
                out.append(cur)
            elif pi:
                out.append(_isect(prev, cur, e0, e1))
    return abs(_area2(out)) if len(out) >= 3 else 0.0


class _Mesh:
    def __init__(self, ob):
        self.ob = ob
        self.bm = bmesh.new()
        self.bm.from_mesh(ob.data)
        self.bm.verts.ensure_lookup_table(); self.bm.faces.ensure_lookup_table()
        self.mw = ob.matrix_world.copy()
        self.nm = self.mw.to_3x3().inverted().transposed()
        self.world = [self.mw @ v.co for v in self.bm.verts]
        # islands (linked pieces) by union-find over face verts
        parent = list(range(len(self.bm.verts)))
        def find(a):
            while parent[a] != a:
                parent[a] = parent[parent[a]]; a = parent[a]
            return a
        for f in self.bm.faces:
            vs = [v.index for v in f.verts]
            r0 = find(vs[0])
            for v in vs[1:]:
                r = find(v)
                if r != r0: parent[r] = r0
        self.island = [find(i) for i in range(len(parent))]
        self.members = defaultdict(list)
        for i, r in enumerate(self.island):
            self.members[r].append(i)

    def extent(self, vi, n):
        """Thickness along n of the piece that vertex vi belongs to."""
        ds = [n.dot(self.world[i]) for i in self.members[self.island[vi]]]
        return max(ds) - min(ds)


def scan(objs=None):
    objs = objs or [o for o in bpy.context.scene.objects if o.type == "MESH" and not o.hide_render]
    meshes = [_Mesh(o) for o in objs if o.type == "MESH"]
    polys = []
    for mi, m in enumerate(meshes):
        for f in m.bm.faces:
            if f.calc_area() < 1e-4:
                continue
            n = (m.nm @ f.normal)
            if n.length < 1e-9:
                continue
            n.normalize()
            vs = [m.world[v.index] for v in f.verts]
            c = sum(vs, Vector()) / len(vs)
            a = n.orthogonal().normalized(); b = n.cross(a).normalized()
            p2 = [(a.dot(v), b.dot(v)) for v in vs]
            area = abs(_area2(p2))
            polys.append(dict(m=mi, f=f.index, n=n, d=n.dot(c), a=a, b=b, c=c, area=area, vis=[v.index for v in f.verts], vs=vs,
                              umin=min(u for u, _ in p2), umax=max(u for u, _ in p2), vmin=min(v for _, v in p2), vmax=max(v for _, v in p2)))
    buckets = defaultdict(list)
    for i, p in enumerate(polys):
        n = p["n"]
        buckets[(round(n.x, 2), round(n.y, 2), round(n.z, 2))].append(i)
    pairs = []
    for idx in buckets.values():
        idx.sort(key=lambda i: polys[i]["d"])
        for k, i in enumerate(idx):
            pi = polys[i]
            for j in idx[k + 1:]:
                pj = polys[j]
                if pj["d"] - pi["d"] > TOL:
                    break
                if pi["m"] == pj["m"] or pi["n"].dot(pj["n"]) < 0.999:
                    continue
                a, b = pi["a"], pi["b"]
                uj = [(a.dot(v), b.dot(v)) for v in pj["vs"]]
                if pi["umax"] <= min(u for u, _ in uj) or max(u for u, _ in uj) <= pi["umin"]:
                    continue
                if pi["vmax"] <= min(v for _, v in uj) or max(v for _, v in uj) <= pi["vmin"]:
                    continue
                ui = [(a.dot(v), b.dot(v)) for v in pi["vs"]]
                ar = _overlap(ui, uj)
                if ar >= MINA:
                    pairs.append((i, j, ar))
    return meshes, polys, pairs


def report(meshes, polys, pairs, path=None):
    agg = defaultdict(lambda: [0.0, 0, None])
    for i, j, ar in pairs:
        pi, pj = polys[i], polys[j]
        key = tuple(sorted((meshes[pi["m"]].ob.name, meshes[pj["m"]].ob.name)))
        h = agg[key]; h[0] += ar; h[1] += 1
        if h[2] is None or ar > h[2][0]:
            h[2] = (ar, tuple(round(x, 2) for x in pi["c"]), tuple(round(x, 2) for x in pi["n"]), round(pj["d"] - pi["d"], 3))
    lines = [f"{a} | {b}: {n} faces, {ar:.2f} sq, biggest {big[0]:.2f} at {big[1]} n={big[2]} gap={big[3]}"
             for (a, b), (ar, n, big) in sorted(agg.items(), key=lambda kv: -kv[1][0])]
    if path:
        open(path, "w").write("\n".join(lines) + "\n")
    return lines


def fix(objs=None, passes=6):
    total = 0
    for _ in range(passes):
        meshes, polys, pairs = scan(objs)
        if not pairs:
            break
        moves = defaultdict(dict)   # (mesh, vert) -> {normal key: displacement vector}
        for i, j, ar in pairs:
            pi, pj = polys[i], polys[j]
            big, small = (pi, pj) if pi["area"] >= pj["area"] else (pj, pi)
            gap = small["d"] - big["d"]          # > 0: the small face is already in front
            need = SEP - gap
            if need <= 0:
                continue
            mb = meshes[big["m"]]
            thick = min(mb.extent(v, big["n"]) for v in big["vis"])
            if thick * 0.45 >= need:
                face, vec = big, -big["n"] * need
            else:
                face, vec = small, small["n"] * need
            key = (round(face["n"].x, 2), round(face["n"].y, 2), round(face["n"].z, 2))
            for v in face["vis"]:
                cur = moves[(face["m"], v)].get(key)
                if cur is None or vec.length > cur.length:
                    moves[(face["m"], v)][key] = vec
        for (mi, vi), d in moves.items():
            m = meshes[mi]
            w = sum(d.values(), Vector())
            m.bm.verts[vi].co = m.mw.inverted() @ (m.world[vi] + w)
        for m in meshes:
            m.bm.to_mesh(m.ob.data); m.ob.data.update()
        total += len(pairs)
        for m in meshes:
            m.bm.free()
    return total


if __name__ == "__main__":
    name = f"House{os.environ['HOUSE']}" if os.environ.get("HOUSE") else "scene"
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out", f"zscan_{name}.txt")
    meshes, polys, pairs = scan()
    lines = report(meshes, polys, pairs, out)
    print("ZSCAN", len(lines), "pairs ->", out)
    for l in lines[:60]:
        print(l)
