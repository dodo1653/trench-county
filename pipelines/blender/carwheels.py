# Wheels for the surfkit cars: radial tyre (real sidewall bulge, shoulders, tread grooves, rim protector; UVs for the
# sidewall lettering / tread normal maps), multi-part alloy (lip, barrel, concave spokes, lug nuts, centre cap, valve),
# brake disc with hat, multi-piston caliper, and the visible suspension behind the spokes (coilover + lower arm).
# Everything is built for the LEFT side (+y = outboard) around the hub centre; the exporter mirrors for the right.
import math
import numpy as np
import surfkit as S


def tyre(width, aspect, rim_in, segs=56, grooves=4, letter_repeat=4):
    """Profile in (r, y) about the axle (local z = axle, outboard = +z). Returns MeshBuilder with UVs:
    u = around (letter_repeat tiles), v = 0..0.5 sidewall outer, 0.5..1 tread, mirrored inner sidewall."""
    rb = rim_in * 0.0254 / 2                     # bead seat radius
    sh = width * aspect                          # sidewall height
    R = rb + sh
    w = width / 2
    prof = []
    # outer sidewall: bead -> rim protector bump -> max bulge -> shoulder
    prof += [(rb - 0.004, w * 0.86), (rb + 0.006, w * 0.90), (rb + 0.016, w * 0.96), (rb + 0.022, w * 0.99), (rb + 0.030, w * 0.985),
             (rb + sh * 0.45, w * 1.012), (rb + sh * 0.72, w * 1.005), (R - 0.020, w * 0.975), (R - 0.007, w * 0.915), (R - 0.001, w * 0.84)]
    # tread with circumferential grooves (8 mm wide, 7 mm deep)
    tread = []
    xs = np.linspace(w * 0.80, -w * 0.80, 2 * grooves * 4 + 1)
    gpos = [w * 0.80 * (1 - 2 * (k + 0.5) / grooves) for k in range(grooves)]
    xs = sorted(set([w * 0.82, -w * 0.82] + [g + d for g in gpos for d in (-0.0045, -0.0035, 0.0035, 0.0045)]), reverse=True)
    for x in xs:
        depth = 0.007 if any(abs(x - g) < 0.004 for g in gpos) else 0.0
        tread.append((R - depth, x))
    prof += tread
    prof += [(r, -y) for (r, y) in reversed(prof[:10])]
    pts = [(r, y) for (r, y) in prof]
    # local frame: lathe about z with profile (r, h) where h = y (outboard +)
    mb = S.lathe("tyre", pts, None, axis="z", segs=segs, smooth_angle=50)
    # UVs: around * repeat, along the profile normalised
    n = len(pts)
    L = np.concatenate([[0], np.cumsum([math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1]) for i in range(n - 1)])])
    # rebuild uvs per vertex from its position
    out = []
    for i, (x, y, z) in enumerate(mb.v):
        a = (math.atan2(y, x) / (2 * math.pi)) % 1.0
        r = math.hypot(x, y)
        # nearest profile index by (r, z)
        k = min(range(n), key=lambda j: (pts[j][0] - r) ** 2 + (pts[j][1] - z) ** 2)
        out.append((a * letter_repeat, L[k] / L[-1]))
    mb.uv = out
    # normals point away from the tyre's core ring (r = mid sidewall, h = 0) so the faces face out
    rc = rb + sh * 0.5
    fixed = []
    for (x, y, z), n in zip(mb.v, mb.n):
        r = math.hypot(x, y) or 1e-9
        core = (x / r * rc, y / r * rc, 0.0)
        d = (x - core[0], y - core[1], z - core[2])
        fixed.append(n if (n[0] * d[0] + n[1] * d[1] + n[2] * d[2]) >= 0 else (-n[0], -n[1], -n[2]))
    mb.n = fixed
    return mb, R, rb


def five_spoke(rb, face, depth=0.055, n=5, hub_r=0.070, segs=72):
    """Concave five-spoke alloy. Local frame: z = outboard. `face` = z of the outer lip plane."""
    parts = {}
    lip_r0, lip_r1 = rb - 0.016, rb + 0.012
    # outer lip: flange over the tyre bead, machined step, then the dish wall falling to the spoke roots
    lip = S.lathe("lip", [(lip_r1 + 0.001, face - 0.010), (lip_r1, face - 0.002), (lip_r1 - 0.004, face + 0.002), (rb + 0.002, face + 0.002),
                          (rb - 0.004, face - 0.001), (lip_r0 + 0.002, face - 0.003), (lip_r0, face - 0.010), (lip_r0 - 0.002, face - 0.022)],
                  None, axis="z", segs=segs, smooth_angle=40)
    parts["Lip"] = lip
    barrel = S.lathe("barrel", [(lip_r0 - 0.002, face - 0.022), (lip_r0 - 0.006, face - 0.06), (rb - 0.030, face - 0.16), (rb - 0.024, face - 0.22),
                                (rb - 0.004, face - 0.235), (rb + 0.006, face - 0.236)], None, axis="z", segs=segs, smooth_angle=40)
    parts["RimDark"] = barrel
    # spokes: flat machined faces with chamfered edges, tapering from a broad root at the hub boss and flaring into the lip
    spokes = S.MeshBuilder()
    for k in range(n):
        a0 = 2 * math.pi * k / n + math.pi / 2
        ca, sa = math.cos(a0), math.sin(a0)
        nr = 14
        rows = []
        for i in range(nr + 1):
            t = i / nr
            r = hub_r - 0.006 + (lip_r0 + 0.004 - hub_r) * t
            half = 0.023 * (1 - t) + 0.0125 * t + 0.010 * S.smoothstep(0.80, 1.0, t)
            zf = face - 0.004 - depth * (1 - t) ** 1.5
            th = 0.024
            ch = 0.0035
            sec = [(-half + 0.002, zf - th), (-half, zf - ch), (-half + ch, zf), (half - ch, zf), (half, zf - ch), (half - 0.002, zf - th)]
            rows.append([(r * ca - q * sa, r * sa + q * ca, zz) for (q, zz) in sec])
        m = len(rows[0])
        ids = [[spokes.add_vert(p, (0, 0, 1)) for p in row] for row in rows]
        for i in range(nr):
            for j in range(m - 1):
                spokes.add_face((ids[i][j], ids[i][j + 1], ids[i + 1][j + 1], ids[i + 1][j]))
    parts["Rim"] = S.recompute_normals(spokes, 28)
    # hub boss the spokes grow out of
    boss = S.lathe("boss", [(0.0001, face - depth - 0.006), (hub_r - 0.008, face - depth - 0.006), (hub_r, face - depth - 0.012),
                            (hub_r + 0.002, face - depth - 0.030)], None, axis="z", segs=40, smooth_angle=30)
    parts["Rim"].extend(S.recompute_normals(boss, 30))
    # hub face, lug nuts, centre cap, valve stem
    nuts = S.MeshBuilder()
    for k in range(5):
        a = 2 * math.pi * k / 5 + math.pi / 2 + math.pi / 5
        c = (0.0572 * math.cos(a), 0.0572 * math.sin(a))
        nut = S.cylinder(0.0105, 0.016, segs=6)
        cone = S.lathe("cone", [(0.0105, 0.016), (0.008, 0.021), (0.0001, 0.022)], None, axis="z", segs=6)
        nut.extend(cone)
        nuts.extend(nut.transformed(S.Matrix.Translation((c[0], c[1], face - depth - 0.010))))
    parts["Lug"] = S.recompute_normals(nuts, 40)
    cap = S.lathe("cap", [(0.0001, face - depth + 0.004), (0.020, face - depth + 0.003), (0.028, face - depth - 0.001), (0.031, face - depth - 0.010)],
                  None, axis="z", segs=40, smooth_angle=40)
    parts["Cap"] = cap
    valve = S.cylinder(0.0035, 0.022, segs=10).transformed(S.Matrix.Translation((0, lip_r0 - 0.012, face - 0.03)))
    parts["Lug"].extend(S.recompute_normals(valve, 40))
    return parts


def brake(disc_r, face, thick=0.028, hat_r=0.092, caliper_angle=math.radians(20), segs=72):
    """Disc + hat (spin with the wheel) and a caliper (fixed to the upright). Local z = outboard."""
    zc = face
    disc = S.lathe("disc", [(hat_r - 0.004, zc - thick), (disc_r, zc - thick), (disc_r + 0.0015, zc - thick / 2), (disc_r, zc), (hat_r, zc)],
                   None, axis="z", segs=segs, smooth_angle=40)
    hat = S.lathe("hat", [(hat_r, zc), (hat_r - 0.006, zc + 0.030), (0.040, zc + 0.034), (0.0001, zc + 0.034)], None, axis="z", segs=48, smooth_angle=40)
    # caliper: an arched block over the disc's rim with piston bulges and two mounting lugs
    a0, a1 = caliper_angle - math.radians(34), caliper_angle + math.radians(34)
    cal = S.lathe("cal", [(disc_r - 0.050, zc + 0.016), (disc_r + 0.020, zc + 0.016), (disc_r + 0.028, zc + 0.004), (disc_r + 0.028, zc - thick - 0.004),
                          (disc_r + 0.020, zc - thick - 0.016), (disc_r - 0.050, zc - thick - 0.016)], None, axis="z", segs=20, a0=a0, a1=a1,
                  smooth_angle=35)
    # end caps of the arc
    for a in (a0, a1):
        ca, sa = math.cos(a), math.sin(a)
        prof = [(disc_r - 0.050, zc + 0.016), (disc_r + 0.020, zc + 0.016), (disc_r + 0.028, zc + 0.004), (disc_r + 0.028, zc - thick - 0.004),
                (disc_r + 0.020, zc - thick - 0.016), (disc_r - 0.050, zc - thick - 0.016)]
        nrm = (-sa, ca, 0) if a == a0 else (sa, -ca, 0)
        ids = [cal.add_vert((r * ca, r * sa, z), nrm) for (r, z) in prof]
        cal.add_face(ids if a == a1 else ids[::-1])
    cal = S.recompute_normals(cal, 35)
    return {"Disc": disc, "DiscHat": hat}, {"Caliper": cal}


def coilover(top, bottom, coil_r=0.042, wire=0.0065, turns=6.5):
    """Spring + damper between two points (world)."""
    top, bottom = np.array(top, float), np.array(bottom, float)
    axis = top - bottom
    L = np.linalg.norm(axis); z = axis / L
    x = np.cross(z, [0, 1, 0]); x = x / np.linalg.norm(x) if np.linalg.norm(x) > 1e-6 else np.array([1.0, 0, 0])
    y = np.cross(z, x)
    path = []
    n = int(turns * 16)
    for i in range(n + 1):
        t = i / n
        a = 2 * math.pi * turns * t
        path.append(bottom + z * (0.05 + t * (L - 0.10)) + x * coil_r * math.cos(a) + y * coil_r * math.sin(a))
    spring = S.sweep("spring", path, [(wire * math.cos(a), wire * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 7)[:-1]], up=tuple(z))
    damper = S.cylinder(0.022, L * 0.55, segs=20).transformed(_frame(bottom, x, y, z))
    rod = S.cylinder(0.009, L * 0.98, segs=12).transformed(_frame(bottom, x, y, z))
    seat = S.cylinder(0.056, 0.008, segs=24).transformed(_frame(bottom + z * 0.042, x, y, z))
    seat.extend(S.cylinder(0.056, 0.008, segs=24).transformed(_frame(bottom + z * (L - 0.05), x, y, z)))
    return {"Spring": spring, "Damper": damper, "Rod": rod, "Seat": seat}


def _frame(o, x, y, z):
    return S.Matrix(((x[0], y[0], z[0], o[0]), (x[1], y[1], z[1], o[1]), (x[2], y[2], z[2], o[2]), (0, 0, 0, 1)))


def tube(p0, p1, r, segs=14):
    p0, p1 = np.array(p0, float), np.array(p1, float)
    z = p1 - p0; L = np.linalg.norm(z); z /= L
    x = np.cross(z, [0, 0, 1]); x = x / np.linalg.norm(x) if np.linalg.norm(x) > 1e-6 else np.array([1.0, 0, 0])
    y = np.cross(z, x)
    return S.cylinder(r, L, segs=segs).transformed(_frame(p0, x, y, z))
