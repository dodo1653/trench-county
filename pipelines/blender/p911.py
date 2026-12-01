# Toro 9 (2026-10-18): replica of the 992-generation rear-engined coupe (Carrera S spec), no badges.
# Real dimensions: 4.519 L x 1.852 W x 1.300 H m, 2.450 m wheelbase, tracks 1.589 / 1.557,
# 245/35 R20 front, 305/30 R21 rear. Profile traced from a side photo with a solved camera (scratchpad/p911ref).
# Built from separate panels (surfkit): bumpers, fenders, doors, sills, quarters, bonnet, cowl, engine lid,
# spoiler blade, glasshouse — real shut lines with rolled edges, exact openings, analytic normals.
# Run: blender --background --factory-startup --python p911.py   (env: CLAY, VIEWS, SAMPLES, EXPORT, MATCH)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector, Matrix
import importlib
import surfkit as S
importlib.reload(S)

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)

CLAY = bool(os.environ.get("CLAY"))
EXPORTING = bool(os.environ.get("EXPORT"))
PAINT = (0.86, 0.52, 0.006)          # racing yellow
S.mat("Paint", (0.55, 0.55, 0.56) if CLAY else PAINT, metal=0.0 if CLAY else 0.1, rough=0.35 if CLAY else 0.16, coat=0.0 if CLAY else 1.0)
S.mat("Trim", (0.018, 0.018, 0.02), rough=0.55)
S.mat("Gloss", (0.01, 0.01, 0.012), rough=0.08)
S.mat("Glass", (0.02, 0.025, 0.03), rough=0.02, alpha=0.6)
S.mat("Under", (0.012, 0.012, 0.012), rough=0.9)

GAP = 0.0045
HEM = dict(r=0.0028, depth=0.014, segs=3)
P = "N9_"                            # object prefix

# ----------------------------------------------------------------------------- key dimensions
FRONT, REAR = 2.2595, -2.2595
AXF, AXR = 1.2695, -1.1805
TF, TR = 0.7945, 0.7785
ARF, ZAF = 0.383, 0.340              # front arch radius / centre height
ARR, ZAR = 0.392, 0.352

# ----------------------------------------------------------------------------- plan outline + profile table
#        x        y      zb     d2      z2     z3     d4      z4     d5
ROWS = [
    (2.2595, 0.000, 0.105, -0.060, 0.200, 0.420, -0.060, 0.540, -0.200),
    (2.225, 0.400, 0.110, -0.060, 0.205, 0.420, -0.062, 0.545, -0.200),
    (2.120, 0.650, 0.128, -0.056, 0.215, 0.432, -0.060, 0.565, -0.120),
    (1.940, 0.805, 0.150, -0.050, 0.225, 0.455, -0.060, 0.590, -0.115),
    (1.650, 0.888, 0.178, -0.042, 0.240, 0.500, -0.050, 0.680, -0.140),
    (1.270, 0.906, 0.188, -0.042, 0.250, 0.520, -0.048, 0.715, -0.155),
    (0.900, 0.902, 0.172, -0.058, 0.240, 0.505, -0.050, 0.735, -0.150),
    (0.400, 0.893, 0.152, -0.068, 0.240, 0.480, -0.055, 0.750, -0.150),
    (-0.200, 0.895, 0.152, -0.068, 0.240, 0.485, -0.058, 0.760, -0.155),
    (-0.700, 0.912, 0.162, -0.064, 0.250, 0.520, -0.065, 0.785, -0.180),
    (-1.180, 0.926, 0.200, -0.052, 0.272, 0.560, -0.075, 0.800, -0.250),
    (-1.600, 0.916, 0.212, -0.050, 0.290, 0.560, -0.085, 0.800, -0.260),
    (-1.950, 0.842, 0.200, -0.055, 0.280, 0.548, -0.085, 0.760, -0.225),
    (-2.150, 0.660, 0.190, -0.060, 0.272, 0.500, -0.090, 0.735, -0.200),
    (-2.235, 0.380, 0.186, -0.060, 0.270, 0.470, -0.095, 0.730, -0.200),
    (-2.2595, 0.000, 0.185, -0.060, 0.270, 0.460, -0.095, 0.730, -0.200),
]
outline = [(r[0], r[1]) for r in ROWS]
_tmp = S.WallBand(outline, [lambda s: (0.0, 0.0), lambda s: (0.0, 1.0)], [1])
row_s = []
for (x, y) in outline:
    i = int(np.argmin((_tmp.X - x) ** 2 + (_tmp.Y - y) ** 2))
    row_s.append(float(_tmp.S[i]))
row_s[0], row_s[-1] = 0.0, _tmp.L
col = {k: S.keyed(list(zip(row_s, [r[i] for r in ROWS])), "natural") for i, k in enumerate(["x", "y", "zb", "d2", "z2", "z3", "d4", "z4", "d5"])}


def plan_at(s, d):
    ox, oy, nx, ny = _tmp.O(s)
    return ox + nx * d, oy + ny * d


# band top line in plan (the deck meets the side band here)
_ss = np.linspace(0, _tmp.L, 900)
BT = np.array([plan_at(s, col["d5"](s)) for s in _ss])
_side = BT[:, 1] > 0.3
_ix = np.argsort(BT[_side, 0])
_BTX, _BTY = BT[_side, 0][_ix], BT[_side, 1][_ix]


def ytop(x):
    """y of the band top line on the side run at station x."""
    return float(np.interp(x, _BTX, _BTY))


# the same line pushed out by the hem allowance: deck polygons are drawn to it so that after the panel shrink their
# edge lands exactly on the band top (no gap, no hem there — the band rolls straight into the deck)
OUTPAD = GAP / 2 + HEM["r"]
BTO = np.array([plan_at(s, col["d5"](s) + OUTPAD) for s in _ss])
_so = BTO[:, 1] > 0.3
_io = np.argsort(BTO[_so, 0])
_BOX, _BOY = BTO[_so, 0][_io], BTO[_so, 1][_io]


def ytop_o(x):
    return float(np.interp(x, _BOX, _BOY))


def on_bt(u, v, tol=0.004):
    d = (BT[:, 0] - u) ** 2 + (BT[:, 1] - abs(v)) ** 2
    return float(d.min()) < tol * tol


# ----------------------------------------------------------------------------- deck height field (bonnet, fender crests, belt, engine lid)
# front: low bonnet between fender crests that carry the headlamps; middle: belt; rear: domed engine lid + haunches
CF = S.keyed([(2.35, 0.540), (2.10, 0.585), (2.06, 0.598), (1.90, 0.648), (1.70, 0.700), (1.50, 0.745), (1.30, 0.784), (1.10, 0.816),
              (0.95, 0.846), (0.85, 0.860), (0.75, 0.872), (0.50, 0.900)])
FC = S.keyed([(2.35, 0.530), (2.05, 0.562), (1.95, 0.586), (1.86, 0.630), (1.78, 0.700), (1.70, 0.765), (1.60, 0.818), (1.50, 0.845),
              (1.30, 0.864), (1.00, 0.877), (0.80, 0.884), (0.50, 0.892)])
YC = 0.640                       # fender crest line (lamp centres sit on it)
BZ = S.keyed([(1.20, 0.835), (0.90, 0.870), (0.70, 0.886), (0.40, 0.892), (0.0, 0.900), (-0.50, 0.913), (-0.90, 0.928), (-1.20, 0.940),
              (-1.50, 0.946), (-1.80, 0.93)])
CR = S.keyed([(-1.20, 1.230), (-1.45, 1.172), (-1.60, 1.112), (-1.70, 1.052), (-1.80, 0.988), (-1.90, 0.918), (-2.00, 0.850), (-2.08, 0.795),
              (-2.16, 0.740), (-2.35, 0.640)])
SR = S.keyed([(-1.20, 0.935), (-1.40, 0.942), (-1.60, 0.938), (-1.80, 0.905), (-1.95, 0.860), (-2.05, 0.815), (-2.15, 0.755), (-2.35, 0.650)])


def H_front(x, y):
    b = CF(x) - 0.028 * min(y / 0.5, 1.0) ** 2
    bc = CF(x) - 0.028 * min(YC / 0.5, 1.0) ** 2
    a = FC(x) - bc
    w = 0.13 if y < YC else 0.12
    g = math.exp(-((y - YC) / w) ** 2)
    roll = 1.5 * max(0.0, y - YC) ** 2
    return b + a * g - roll


def H_mid(x, y):
    return BZ(x) - 0.40 * (y - ytop(x))


def H_rear(x, y):
    # engine-lid plateau, an S-shaped flank dropping to the haunch crest (the 911's hips), then the roll over the side
    c, s = CR(x), SR(x)
    t = min(max((y - 0.30) / 0.40, 0.0), 1.0)
    f = 1.0 - t * t * t * (t * (6 * t - 15) + 10)
    crown = 0.02 * min(y / 0.40, 1.0) ** 2
    roll = 1.6 * max(0.0, y - 0.70) ** 2
    return s + (c - crown - s) * f - roll


def H(x, y):
    y = abs(y)
    if x >= 0.85:
        return H_front(x, y)
    if x >= 0.55:
        k = S.smoothstep(0.55, 0.85, x)
        return H_front(x, y) * k + H_mid(x, y) * (1 - k)
    if x >= -1.25:
        return H_mid(x, y)
    if x >= -1.60:
        k = S.smoothstep(-1.60, -1.25, x)
        return H_mid(x, y) * k + H_rear(x, y) * (1 - k)
    return H_rear(x, y)


if os.environ.get("PROBE"):
    for x in (2.1, 1.9, 1.7, 1.5, 1.2, 0.9, 0.6, 0.0, -0.6, -1.2, -1.5, -1.7, -1.9, -2.0, -2.1):
        print("H", x, [round(H(x, y), 3) for y in (0.0, 0.3, 0.5, 0.64, 0.75, 0.85)], "ytop", round(ytop(x), 3))
    for s_ in np.linspace(0, _tmp.L, 25):
        x, y = plan_at(s_, col["d5"](s_))
        print("BT", round(s_, 2), round(x, 3), round(y, 3), round(H(x, abs(y)), 3))
    sys.exit(0)


def top_z(s):
    x, y = plan_at(s, col["d5"](s))
    return H(x, abs(y))


profile = [
    lambda s: (col["d2"](s) - 0.12, col["zb"](s) + 0.01),
    lambda s: (col["d2"](s) - 0.022, col["zb"](s)),
    lambda s: (col["d2"](s), col["z2"](s)),
    lambda s: (0.0, col["z3"](s)),
    lambda s: (col["d4"](s), col["z4"](s)),
    lambda s: (col["d5"](s), top_z(s)),
]
W = S.WallBand(outline, profile, [0.10, 0.08, 0.22, 0.20, 0.24])
W.VSCALE = 0.82
W.core = (REAR + 0.6, FRONT - 0.6, 0.62)


def _end_tangent(s):
    """Arrive at the top edge along the deck's own slope (the band rolls over into the deck with no kink)."""
    ox, oy, nx, ny = W.O(s)
    d = col["d5"](s)
    x, y = ox + nx * d, oy + ny * d
    e = 0.01
    dz = (H(x - nx * e, abs(y - ny * e)) - H(x, abs(y))) / e
    t = np.array([-1.0, dz])
    return t / np.linalg.norm(t)


_orig_section = W.section


def section_with_top(s, v):
    Pp = W._pts(s)
    K = len(Pp) - 1
    if v < W.vk[K - 1]:
        return _orig_section(s, v)
    t = (v - W.vk[K - 1]) / (W.vk[K] - W.vk[K - 1])
    p0, p1 = np.array(Pp[K - 1]), np.array(Pp[K])
    chord = np.linalg.norm(p1 - p0)
    a = np.array(Pp[K]) - np.array(Pp[K - 2]); a /= np.linalg.norm(a)
    m0 = a * chord
    m1 = _end_tangent(s) * chord
    h00 = 2 * t ** 3 - 3 * t ** 2 + 1; h10 = t ** 3 - 2 * t ** 2 + t
    h01 = -2 * t ** 3 + 3 * t ** 2; h11 = t ** 3 - t ** 2
    return h00 * p0 + h10 * m0 + h01 * p1 + h11 * m1


W.section = section_with_top
VT = W.VSCALE
L = W.L


def s_x(x):
    return W.s_at_x(x)


def s_yf(y):
    return W.s_at_y_front(y)


def s_yr(y):
    return W.s_at_y_rear(y)


def Vz(s, z):
    return W.v_at_z(s, z, W.vk[1], W.vk[5]) * VT


def PX(x, z):
    s = s_x(x); return (s, Vz(s, z))


def PS(s, z):
    return (s, Vz(s, z))


def TOPV(s):
    return (s, VT)


def run(s0, s1, z0, z1, n=24):
    return [PS(s0 + (s1 - s0) * k / n, z0 + (z1 - z0) * k / n) for k in range(n + 1)]


def clip_dom(poly):
    return [(min(max(u, 0.0), L), min(max(v, 0.0), VT)) for (u, v) in poly]


def shrink(poly, d=GAP / 2 + HEM["r"]):
    return clip_dom(S.offset_poly(poly, -d))


def dom(x, z):
    s = s_x(x)
    if z < col["zb"](s) + 0.02:
        return (s, -0.06)
    return W.dom(s, z, W.vk[1], W.vk[5])


def arch_hole(ax, r, zc):
    return [dom(ax + r * math.cos(a), zc + r * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 73)[:-1]]


DENS = float(os.environ.get("DENS", "0.03"))
arches = [arch_hole(AXF, ARF, ZAF), arch_hole(AXR, ARR, ZAR)]
seam_f = lambda u, v: u < 1e-4
seam_r = lambda u, v: u > L - 1e-4
SEAM_PAD = 0.03
TOPPAD = 0.05
no_top = lambda u, v: v > VT - 1e-4                 # band edges that roll into the deck: no hem

# ----------------------------------------------------------------------------- side shut lines (s, V)
SILL_Z = 0.255
# front bumper / fender split: from the band top just ahead of the headlamp, along z ~0.60 back to the arch
s_split_top = s_yf(0.78)
LINE_F = S.fillet([TOPV(s_split_top), PS(s_split_top + 0.02, 0.585)] + run(s_x(1.86), s_x(1.585), 0.598, 0.592, 20), 0.02, 3)
DOOR_F = [PX(0.708, SILL_Z), PX(0.712, 0.40), PX(0.706, 0.60), PX(0.676, 0.78), TOPV(s_x(0.655))]
_dr = [(-0.50, 0.89), (-0.50, 0.80), (-0.488, 0.60), (-0.45, 0.42), (-0.39, 0.32), (-0.30, 0.275), (-0.18, SILL_Z)]
DOOR_R = [TOPV(s_x(-0.505))] + [PX(x, z) for (x, z) in _dr[1:]]
s_tip = s_x(-1.625)                                  # tail-lamp tip on the side
LINE_RB = S.fillet([PX(-1.47, 0.705), PX(-1.56, 0.735), PS(s_tip, 0.752)], 0.03, 3)

TL_LO, TL_HI = 0.692, 0.788
s_rc = s_yr(0.80)                                    # where the lamp band turns onto the rear face


def tl_line(z_side, z_back, n=40):
    out = []
    for k in range(n + 1):
        t = k / n
        s_ = s_tip + (L + SEAM_PAD - s_tip) * t
        w = S.smoothstep(s_tip, s_rc, min(s_, L))
        out.append(PS(min(s_, L), 0.752 + (z_back - 0.752) * w) if s_ <= L else (s_, Vz(L, z_back)))
    return out


TL_BOT, TL_TOP = tl_line(0.752, TL_LO), tl_line(0.752, TL_HI)
tailband = TL_BOT + list(reversed(TL_TOP))[:-1]
bumper_f = [(-SEAM_PAD, -0.05), (s_x(1.59), -0.05), PX(1.585, 0.50)] + list(reversed(LINE_F)) + [(s_split_top, VT + TOPPAD), (-SEAM_PAD, VT + TOPPAD)]
fender = LINE_F + [PX(1.585, 0.30), PX(0.96, 0.30), PX(0.90, SILL_Z)] + DOOR_F + [(s_x(0.655), VT + TOPPAD), (s_split_top, VT + TOPPAD)]
door = S.fillet(DOOR_F[:-1] + [TOPV(s_x(0.655)), TOPV(s_x(-0.505))] + DOOR_R[1:], 0.03, 4)
rocker = [PX(0.96, SILL_Z), (s_x(0.96), -0.05), (s_x(-1.50), -0.05), PX(-1.50, SILL_Z)]
bumper_r = [PX(-1.47, 0.40)] + LINE_RB + TL_BOT[1:] + [(L + SEAM_PAD, -0.05), (s_x(-1.55), -0.05)]
quarter = [DOOR_R[0]] + DOOR_R[1:] + [PX(-0.95, SILL_Z), PX(-1.02, 0.30), PX(-1.47, 0.40)] + LINE_RB + TL_TOP[1:] + [(L + SEAM_PAD, VT + TOPPAD), (s_x(-0.505), VT + TOPPAD)]


PANELS = [
    ("BumperF", bumper_f, [], seam_f),
    ("Fender", fender, [], None),
    ("Door", door, [], None),
    ("Rocker", rocker, [], None),
    ("Quarter", quarter, [], seam_r),
    ("BumperR", bumper_r, [], seam_r),
]
BIG = {"Door": 0.042, "Rocker": 0.045, "Quarter": 0.038}
for nm, poly, extra, sm in PANELS:
    dens = BIG.get(nm, DENS)
    nh = (lambda u, v, sm=sm: (sm is not None and sm(u, v)) or no_top(u, v))
    S.panel(P + nm, W, shrink(poly), "Paint", holes=arches + extra, density=dens, hem=HEM, mirror=True,
            weld_axis=0 if sm else None, no_hem=nh, seam=sm, group="Paint")
S.panel(P + "TailBand", S.Offset(W, -0.004), S.offset_poly(clip_dom(tailband), 0.003), "Gloss", density=0.012, mirror=True, weld_axis=0,
        no_hem=lambda u, v: True, seam=seam_r, group="Gloss")

# ----------------------------------------------------------------------------- deck panels (plan polygons)
D = S.HeightField(lambda x, y: H(x, abs(y)))
D.core = W.core


def full(half_pts):
    return list(half_pts) + [(x, -y) for (x, y) in reversed(half_pts) if y > 1e-6]


def bt_between(x0, x1, n=40):
    """Band-top line on the side run from station x0 to x1 (plan points)."""
    return [(x, ytop(x)) for x in np.linspace(x0, x1, n)]


def bt_front(y0, y1, n=30):
    """Band-top line round the nose, from y0 to y1 (front run)."""
    m = (BTO[:, 0] > 1.6)
    pts = BTO[m]
    pts = pts[np.argsort(pts[:, 1])]
    ys = np.linspace(y0, y1, n)
    return [(float(np.interp(y, pts[:, 1], pts[:, 0])), float(y)) for y in ys]


def bt_rear(y0, y1, n=30):
    m = (BTO[:, 0] < -1.6)
    pts = BTO[m]
    pts = pts[np.argsort(pts[:, 1])]
    ys = np.linspace(y0, y1, n)
    return [(float(np.interp(y, pts[:, 1], pts[:, 0])), float(y)) for y in ys]


def spline_pts(ctrl, n=80):
    Pt = np.array(ctrl, float)
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Pt, axis=0), axis=1))])
    sx, sy = S.Spline(t, Pt[:, 0], "natural"), S.Spline(t, Pt[:, 1], "natural")
    tt = np.linspace(0, t[-1], n)
    return list(zip(sx(tt), sy(tt)))


# bonnet: long, narrowing to the nose, front edge following the bumper
X_BR = 0.94                                     # bonnet rear edge
bon_side = spline_pts([(X_BR, 0.515), (1.30, 0.508), (1.70, 0.470), (1.93, 0.405), (2.012, 0.330)], 60)
bon_front = spline_pts([(2.012, 0.330), (2.034, 0.20), (2.044, 0.0)], 20)
bonnet_half = [(X_BR, 0.0)] + bon_side + bon_front[1:]
bonnet = S.offset_poly(full(bonnet_half), -(GAP / 2 + HEM["r"]))
S.panel(P + "Bonnet", D, bonnet, "Paint", density=0.042, hem=HEM, group="Paint")

# glasshouse anchor points
X_A = 0.80                                      # A-pillar foot
pA = (X_A, 0.672)
X_C = -1.62                                     # C-pillar foot (on the band top)
pC = (X_C, ytop(X_C))
belt = spline_pts([pA, (0.735, 0.712), (0.655, ytop(0.655))], 20)[:-1] + bt_between(0.655, X_C, 140)
ws_base = spline_pts([(0.868, 0.0), (0.862, 0.30), (0.845, 0.50), (0.818, 0.62), pA], 60)
rg_base = spline_pts([pC, (-1.618, 0.48), (-1.607, 0.25), (-1.603, 0.0)], 60)

# cowl (black) between the bonnet's rear edge and the windscreen
cowl_half = [(X_BR, 0.0), (X_BR, 0.515)] + [pt for pt in reversed(ws_base) if pt[1] <= 0.515]
cowl_poly = S.offset_poly(full(cowl_half), -(GAP / 2))
S.panel(P + "Cowl", S.Offset(D, -0.010), cowl_poly, "Trim", density=DENS, hem=dict(r=0.002, depth=0.01, segs=2), group="Trim")

# front fender tops: between the bonnet edge and the band top, from the bumper split back to the windscreen / belt
split_deck = spline_pts([(2.012, 0.345), (1.995, 0.50), (1.958, 0.64), (1.945, 0.72), plan_at(s_split_top, col["d5"](s_split_top) + OUTPAD)], 30)
# outline: bonnet front corner -> back along the bonnet edge -> windscreen corner -> down the belt to the door
# -> forward along the band top -> back along the bumper split
split_end = split_deck[-1]
FT_poly = (bon_side[::-1] + [pt for pt in ws_base if pt[1] > 0.515] + belt[1:19]
           + [(x, ytop_o(x)) for x in np.linspace(0.655, split_end[0] - 0.005, 80)] + split_deck[::-1][1:])
fender_deck = S.offset_poly(FT_poly, -(GAP / 2 + HEM["r"]))
S.panel(P + "FenderTop", D, fender_deck, "Paint", density=0.035, hem=HEM, mirror=True, no_hem=on_bt, group="Paint")

# bumper top (ahead of the split) between the bonnet's front edge and the band top
bt_nose = bt_front(0.0, split_deck[-1][1], 60)
bumper_top = [(bt_nose[0][0], 0.0)] + bt_nose[1:] + list(reversed(split_deck))[1:] + list(reversed(bon_front))[1:]
S.panel(P + "BumperTop", D, S.offset_poly(full(bumper_top), -(GAP / 2 + HEM["r"])), "Paint", density=0.03, hem=HEM, no_hem=on_bt, group="Paint")

# rear: engine lid (louvres + painted), spoiler blade, quarter tops
X_LE = -1.990                                    # lid trailing edge / spoiler blade leading edge
lid_side = spline_pts([(-1.612, 0.47), (-1.80, 0.50), (-1.95, 0.525), (X_LE, 0.53)], 40)
lid_half = [(-1.603, 0.0)] + [pt for pt in rg_base[::-1] if pt[1] < 0.47] + lid_side + [(X_LE, 0.0)]
S.panel(P + "Lid", D, S.offset_poly(full(lid_half), -(GAP / 2 + HEM["r"])), "Paint", density=0.04, hem=HEM, group="Paint")
bt_r = bt_rear(0.0, 0.62, 50)
blade_half = [(X_LE, 0.0), (X_LE, 0.53)] + [(bt_rear(0.0, 0.53, 2)[-1][0], 0.53)] + [pt for pt in bt_r[::-1] if pt[1] < 0.53]
S.panel(P + "Blade", D, S.offset_poly(full(blade_half), -(GAP / 2 + HEM["r"])), "Paint", density=0.03, hem=HEM, no_hem=on_bt, group="Paint")
qt_poly = [pC] + [pt for pt in rg_base if pt[1] >= 0.47][1:] + lid_side[1:] + [(bt_rear(0.53, 0.53, 2)[-1][0], 0.53)]
# outer edge: band top from the rear (y 0.53) round the corner forward to pC
br = sorted([tuple(pt) for pt in BTO if pt[0] < X_C and pt[1] > 0.53], key=lambda p: p[0])     # rear -> forward
qt_poly += br
S.panel(P + "QuarterTop", D, S.offset_poly(qt_poly, -(GAP / 2 + HEM["r"])), "Paint", density=0.035, hem=HEM, mirror=True, no_hem=on_bt, group="Paint")

# ----------------------------------------------------------------------------- glasshouse + roof
RCx = S.keyed([(0.30, 1.225), (0.10, 1.256), (-0.20, 1.284), (-0.45, 1.298), (-0.70, 1.292), (-0.95, 1.262), (-1.30, 1.205), (-1.60, 1.112)])


def R(x, y):
    return float(RCx(x) - 0.045 * (y / 0.6) ** 2)


def on_deck(c):
    return [(x, y, H(x, abs(y))) for (x, y) in c]


def on_roof(c):
    return [(x, y, R(x, abs(y))) for (x, y) in c]


A_top, C_top = (0.168, 0.585), (-0.955, 0.562)
header = spline_pts([(0.105, 0.0), (0.112, 0.30), (0.135, 0.48), A_top])
rail = spline_pts([A_top, (-0.20, 0.603), (-0.50, 0.606), (-0.80, 0.588), C_top], 120)
rear_header = spline_pts([C_top, (-0.965, 0.40), (-0.972, 0.20), (-0.975, 0.0)])
for c in (ws_base, header):
    c[0] = (c[0][0], 0.0)
for c in (rg_base, rear_header):
    c[-1] = (c[-1][0], 0.0)

A3, A3t = on_deck([pA])[0], on_roof([A_top])[0]
C3, C3t = on_deck([pC])[0], on_roof([C_top])[0]
F0, F1 = on_deck([ws_base[0]])[0], on_roof([header[0]])[0]
R0, R1 = on_deck([rg_base[-1]])[0], on_roof([rear_header[-1]])[0]


def perp_xz(p0, p1, sign):
    d = np.array(p1) - np.array(p0)
    n = np.array([d[2], 0.0, -d[0]]) * sign
    return n / np.linalg.norm(n)


Apillar = S.Curve3(S.quad_curve(A3, A3t, (0.0, 0.004, 0.010)))
Cpillar = S.Curve3(S.quad_curve(C3, C3t, (0.0, 0.010, 0.040)))
Fcentre = S.Curve3(S.quad_curve(F0, F1, perp_xz(F0, F1, 1) * 0.012))
Rcentre = S.Curve3(S.quad_curve(R1, R0, perp_xz(R1, R0, 1) * 0.030)[::-1])
CORE = (-0.8, 0.2, 0.75)
WS = S.Coons(S.Curve3(on_deck(ws_base)), S.Curve3(on_roof(header)), Fcentre, Apillar, bulge=0.008, core=CORE)
SD = S.Coons(S.Curve3(on_deck(belt)), S.Curve3(on_roof(rail)), Apillar, Cpillar, bulge=0.012, core=CORE)
RG = S.Coons(S.Curve3(on_deck(rg_base)), S.Curve3(on_roof(rear_header)), Cpillar, Rcentre, bulge=0.015, core=CORE)
for P_ in (WS, SD, RG):
    P_.core = CORE
GH_HEM = dict(r=0.002, depth=0.010, segs=2)
edge_all = lambda su, sw: (lambda u, v: u < 1e-4 or v < 1e-4 or v > sw - 1e-4 or u > su - 1e-4)


def clipU(poly, u0, u1):
    return [(min(max(u, u0), u1), v) for (u, v) in poly]


def patch_inv(patch, x, z, side_y=True, u0=None, w0=None):
    """(u, w) on a Coons patch whose point has the given x and z (outer side)."""
    u, w = (u0 if u0 is not None else patch.su / 2), (w0 if w0 is not None else patch.sw / 2)
    for _ in range(40):
        p = patch.point(u, w)
        e = np.array([p[0] - x, p[2] - z])
        h = 1e-4
        pu = (patch.point(u + h, w) - p) / h
        pw = (patch.point(u, w + h) - p) / h
        J = np.array([[pu[0], pw[0]], [pu[2], pw[2]]])
        try:
            d = np.linalg.solve(J, -e)
        except np.linalg.LinAlgError:
            break
        u, w = u + d[0] * 0.8, w + d[1] * 0.8
        if np.linalg.norm(e) < 1e-6:
            break
    return (u, w)


# windscreen: painted A-pillar strip, black frit border, glass
su, sw = WS.su, WS.sw
ws_out = S.fillet([(-0.05, 0.016), (su - 0.060, 0.016), (su - 0.040, sw - 0.012), (-0.05, sw - 0.012)], 0.03, 4)
ws_in = S.offset_poly(ws_out, -0.045)
seamWS = lambda u, v: u < 1e-4
S.panel(P + "WSFrame", WS, [(0, 0), (su, 0), (su, sw), (0, sw)], "Paint", holes=[ws_out], density=0.02, hem=GH_HEM, mirror=True,
        weld_axis=0, seam=seamWS, no_hem=edge_all(su, sw), group="Paint")
S.panel(P + "WSFrit", S.Offset(WS, -0.003), clipU(ws_out, 0, su), "Gloss", holes=[ws_in], density=0.02, mirror=True, weld_axis=0,
        seam=seamWS, group="Gloss")
S.panel(P + "WSGlass", S.Offset(WS, -0.003), clipU(ws_in, 0, su), "Glass", density=0.05, mirror=True, weld_axis=0, seam=seamWS, group="Glass")

# side: the DLO (traced from the photo, x/z on the glass) with a thin bright surround, door glass + quarter glass
su, sw = SD.su, SD.sw
DLO_XZ = [(0.470, 0.893), (0.42, 0.93), (0.30, 1.060), (0.16, 1.150), (-0.008, 1.200), (-0.30, 1.205), (-0.565, 1.190), (-0.80, 1.135),
          (-0.930, 1.088), (-1.06, 1.025), (-1.150, 0.978), (-1.12, 0.958), (-0.90, 0.940), (-0.546, 0.917), (0.0, 0.900), (0.40, 0.893)]
dlo = []
guess = (su * 0.3, sw * 0.5)
for (x, z) in DLO_XZ:
    guess = patch_inv(SD, x, z, u0=guess[0], w0=guess[1])
    dlo.append(guess)
dlo = S.fillet(dlo, 0.02, 4)
x_b0, x_b1 = -0.505, -0.575                 # door glass rear edge (bottom, top) / quarter glass front
b_bot = patch_inv(SD, x_b0, 0.915, u0=su * 0.55, w0=0.02)
b_top = patch_inv(SD, x_b1, 1.19, u0=su * 0.55, w0=sw * 0.9)
dlo_in = S.offset_poly(dlo, -0.012)
door_glass = [pt for pt in dlo_in if pt[0] < b_bot[0] + (pt[1] - b_bot[1]) / max(b_top[1] - b_bot[1], 1e-6) * (b_top[0] - b_bot[0]) - 0.006]
q_glass = [pt for pt in dlo_in if pt[0] > b_bot[0] + (pt[1] - b_bot[1]) / max(b_top[1] - b_bot[1], 1e-6) * (b_top[0] - b_bot[0]) + 0.006]
S.panel(P + "SideFrame", SD, [(0, 0), (su, 0), (su, sw), (0, sw)], "Paint", holes=[dlo], density=0.03, hem=GH_HEM, mirror=True,
        no_hem=edge_all(su, sw), group="Paint")
S.mat("DLOTrim", (0.62, 0.63, 0.66), metal=1.0, rough=0.18)
S.panel(P + "DLO", S.Offset(SD, -0.002), dlo, "Gloss", holes=[dlo_in], density=0.012, mirror=True, group="DLOTrim")
S.panel(P + "DLOBack", S.Offset(SD, -0.006), dlo_in, "Gloss", density=0.03, mirror=True, group="Gloss")
if len(door_glass) > 4:
    S.panel(P + "DoorGlass", S.Offset(SD, -0.0035), door_glass, "Glass", density=0.05, mirror=True, group="Glass")
if len(q_glass) > 4:
    S.panel(P + "QuarterGlass", S.Offset(SD, -0.0035), q_glass, "Glass", density=0.04, mirror=True, group="Glass")

# rear glass: painted surround, frit, glass
su, sw = RG.su, RG.sw
rg_out = S.fillet([(0.16, 0.030), (su + 0.05, 0.030), (su + 0.05, sw - 0.014), (0.07, sw - 0.014)], 0.05, 5)
rg_in = S.offset_poly(rg_out, -0.035)
seamRG = lambda u, v: u > su - 1e-4
S.panel(P + "RGFrame", RG, [(0, 0), (su, 0), (su, sw), (0, sw)], "Paint", holes=[rg_out], density=0.025, hem=GH_HEM, mirror=True,
        weld_axis=0, seam=seamRG, no_hem=edge_all(su, sw), group="Paint")
S.panel(P + "RGFrit", S.Offset(RG, -0.003), clipU(rg_out, 0, su), "Gloss", holes=[rg_in], density=0.02, mirror=True, weld_axis=0,
        seam=seamRG, group="Gloss")
S.panel(P + "RGGlass", S.Offset(RG, -0.003), clipU(rg_in, 0, su), "Glass", density=0.05, mirror=True, weld_axis=0, seam=seamRG, group="Glass")

roof_half = header + rail[1:] + rear_header[1:]
Rf = S.HeightField(lambda x, y: R(x, abs(y)))
Rf.core = (-1.0, 0.5, 0.7)
S.panel(P + "Roof", Rf, S.offset_poly(full(roof_half), -0.006), "Paint", density=0.045, hem=HEM, group="Paint")

# ----------------------------------------------------------------------------- wheels (stage 1: tyres + plain discs for proportion checks)
import carwheels as CW
importlib.reload(CW)
S.mat("Tire", (0.018, 0.018, 0.019), rough=0.82)
S.mat("Rim", (0.62, 0.63, 0.65), metal=1.0, rough=0.28)
S.mat("RimDark", (0.05, 0.05, 0.055), metal=0.7, rough=0.45)
S.mat("Lip", (0.86, 0.86, 0.88), metal=1.0, rough=0.10)
S.mat("Lug", (0.75, 0.75, 0.78), metal=1.0, rough=0.15)
S.mat("Cap", (0.08, 0.08, 0.09), metal=0.5, rough=0.3)
S.mat("Disc", (0.32, 0.32, 0.33), metal=0.9, rough=0.45)
S.mat("DiscHat", (0.06, 0.06, 0.065), metal=0.6, rough=0.5)
S.mat("Caliper", (0.55, 0.03, 0.025), metal=0.2, rough=0.35)
WHEELS = []
HUB_FRAME = (np.array([1.0, 0, 0]), np.array([0, 0, -1.0]), np.array([0, 1.0, 0]))
for tag, ax, track, width, aspect, rim_in in (("F", AXF, TF, 0.245, 0.35, 20), ("R", AXR, TR, 0.305, 0.30, 21)):
    hub = np.array([ax, track, 0.0])
    ty, R_, rb = CW.tyre(width, aspect, rim_in)
    hub[2] = R_
    face = width / 2 * 0.90
    rim = CW.five_spoke(rb, face)
    spin, fixed = CW.brake(0.175 if tag == "F" else 0.165, face - 0.095, caliper_angle=math.radians(160 if tag == "F" else 20))
    groups = {"Tire": ty}
    groups.update(rim); groups.update(spin)
    xw, yw, zw = HUB_FRAME
    for g, mb in groups.items():
        world = S.place(mb, hub, xw, yw, zw)
        if not EXPORTING:
            world.extend(world.mirrored())
        S.obj(f"{P}Wheel{tag}_{g}", world, g, group=f"Wheel{tag}_{g}", sided=1 if g == "Tire" else 2)
    cal = S.place(fixed["Caliper"], hub, xw, yw, zw)
    if not EXPORTING:
        cal.extend(cal.mirrored())
    S.obj(f"{P}Caliper{tag}", cal, "Caliper", group=f"Caliper{tag}")
    WHEELS.append((tag, ax, track, R_))

# wheel-well liners
S.mat("Liner", (0.02, 0.02, 0.021), rough=0.85)
for ax, zc, r in ((AXF, ZAF, ARF), (AXR, ZAR, ARR)):
    lin = S.lathe("liner", [(r + 0.012, 0.48), (r + 0.012, 0.88)], None, centre=(ax, 0, zc), axis="y", segs=48, a0=-0.30, a1=math.pi + 0.30)
    lin.n = [tuple(-np.array(n)) for n in lin.n]
    lin.extend(lin.mirrored())
    S.obj(f"{P}Liner{ax}", lin, "Liner", group="Liner", sided=1)

floor = S.box(-1.95, 1.90, -0.78, 0.78, 0.140, 0.150)
S.obj(P + "Floor", floor, "Under", group="Under")

print("TRIS", S.tri_count([o for o in bpy.context.scene.objects if o.name.startswith(P)]))

# ----------------------------------------------------------------------------- renders
MATCH = dict(cx=0.0612, Yc=4.543, hc=1.0703, f=2834.14, r0=1051.18, W=3235, H=2426)

if not os.environ.get("SKIP_RENDER") and not EXPORTING:
    S.studio()
    sc = bpy.context.scene
    if os.environ.get("MATCH"):
        # the reference photo's camera (solved from wheel centres, tyre contacts, roof and ends)
        m = MATCH
        sc.render.resolution_x, sc.render.resolution_y = m["W"] // 2, m["H"] // 2
        sc.cycles.samples = int(os.environ.get("SAMPLES", "16"))
        cd = bpy.data.cameras.new("mcam"); cam = bpy.data.objects.new("mcam", cd); sc.collection.objects.link(cam); sc.camera = cam
        cd.sensor_fit = "HORIZONTAL"; cd.sensor_width = 36.0
        cd.lens = m["f"] / m["W"] * 36.0
        cd.shift_y = -(m["H"] / 2 - m["r0"]) / m["W"]
        cam.location = (m["cx"], m["Yc"], m["hc"])
        cam.rotation_euler = (math.pi / 2, 0, math.pi)
        sc.render.filepath = os.path.join(S.OUT, "N9_match.png")
        bpy.ops.render.render(write_still=True)
    else:
        S.shoot("N9", {
            "front34": ((5.4, -4.2, 1.3), (0.2, 0, 0.55), 55),
            "nose": ((3.6, -1.9, 1.35), (1.75, -0.40, 0.66), 38),
            "rear34": ((-5.2, -4.0, 1.45), (-0.3, 0, 0.6), 55),
            "front": ((6.5, 0.0, 1.0), (0.0, 0, 0.6), 50),
            "rear": ((-6.5, 0.0, 1.1), (0.0, 0, 0.6), 50),
        }, ortho={
            "side": ((0.0, -9.0, 0.64), (0.0, 0.0, 0.64), 5.2),
            "top": ((0.0, 0.0, 9.0), (0.0, 0.0001, 0.0), 5.2),
        }, samples=int(os.environ.get("SAMPLES", "24")), size=(1600, 900))
