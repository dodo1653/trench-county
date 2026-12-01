# Strada GT (2026-10-18 rebuild): mid-90s twin-turbo GT coupe — RBXfun's own design in the spirit of the era's JDM GTs.
# Real dimensions: 4.52 L x 1.81 W x 1.275 H m, 2.55 m wheelbase, tracks 1.52 / 1.53, 235/45 R17 front, 255/40 R17 rear.
# Built from separate panels (surfkit): bumper covers, fenders, doors, sills, rear quarters, bonnet, cowl, hatch lid,
# glasshouse, targa roof — real shut-line gaps with rolled edges, exact openings, analytic normals.
# Run: blender --background --factory-startup --python gt2.py   (env: STAGE, VIEWS, SAMPLES, EXPORT)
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
PAINT = (0.40, 0.02, 0.018)
S.mat("Paint", (0.05, 0.05, 0.055) if CLAY else PAINT, metal=0.0 if CLAY else 0.15, rough=0.12 if CLAY else 0.18, coat=1.0)
S.mat("Trim", (0.018, 0.018, 0.02), rough=0.55)
S.mat("Gloss", (0.01, 0.01, 0.012), rough=0.08)
S.mat("Glass", (0.02, 0.025, 0.03), rough=0.02, alpha=0.6)
S.mat("Under", (0.012, 0.012, 0.012), rough=0.9)

GAP = 0.0045                   # panel gap (each side of a shut line gets half + the hem radius)
HEM = dict(r=0.0028, depth=0.014, segs=3)

# ----------------------------------------------------------------------------- key dimensions
FRONT, REAR = 2.27, -2.255
AXF, AXR = 1.32, -1.23
RF, RR = 0.3217, 0.318
TF, TR = 0.760, 0.765
ARCH_R = 0.358

# ----------------------------------------------------------------------------- deck (bonnet / cowl / hatch lid) height field
HC = S.keyed([(2.45, 0.625), (2.10, 0.675), (2.0, 0.700), (1.7, 0.765), (1.32, 0.818), (1.0, 0.855), (0.80, 0.876),
              (0.6, 0.892), (0.0, 0.905), (-0.66, 0.925), (-1.2, 0.975), (-1.45, 1.012), (-1.7, 1.022), (-2.0, 1.0),
              (-2.2, 0.955), (-2.45, 0.895)])
CR = S.keyed([(2.45, 0.055), (1.0, 0.06), (0.6, 0.035), (-1.2, 0.03), (-1.5, 0.05), (-2.45, 0.05)])


def H(x, y):
    return float(HC(x) - CR(x) * (y / 0.9) ** 2)


# ----------------------------------------------------------------------------- plan outline + profile table
#        x        y      zb     d2      z2     z3     d4      z4     d5
ROWS = [
    (2.270, 0.000, 0.175, -0.050, 0.235, 0.370, -0.065, 0.560, -0.175),
    (2.238, 0.340, 0.176, -0.049, 0.237, 0.375, -0.062, 0.568, -0.165),
    (2.120, 0.600, 0.185, -0.045, 0.248, 0.395, -0.055, 0.595, -0.152),
    (1.900, 0.790, 0.200, -0.038, 0.262, 0.428, -0.042, 0.635, -0.155),
    (1.550, 0.875, 0.210, -0.033, 0.272, 0.472, -0.020, 0.682, -0.172),
    (0.900, 0.887, 0.212, -0.034, 0.280, 0.500, -0.012, 0.700, -0.150),
    (0.000, 0.883, 0.212, -0.035, 0.282, 0.500, -0.012, 0.705, -0.115),
    (-0.750, 0.892, 0.213, -0.035, 0.288, 0.510, -0.014, 0.728, -0.140),
    (-1.250, 0.905, 0.222, -0.032, 0.300, 0.535, -0.018, 0.760, -0.190),
    (-1.700, 0.884, 0.258, -0.034, 0.338, 0.552, -0.025, 0.786, -0.158),
    (-2.050, 0.810, 0.295, -0.042, 0.370, 0.560, -0.034, 0.803, -0.112),
    (-2.200, 0.640, 0.314, -0.047, 0.388, 0.560, -0.041, 0.813, -0.082),
    (-2.245, 0.380, 0.320, -0.050, 0.395, 0.560, -0.045, 0.818, -0.075),
    (-2.255, 0.000, 0.320, -0.050, 0.395, 0.560, -0.045, 0.818, -0.075),
]
outline = [(r[0], r[1]) for r in ROWS]
# arc length of each row along the outline (rough; refined after the band exists)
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
W = S.WallBand(outline, profile, [0.10, 0.08, 0.22, 0.20, 0.22])
W.VSCALE = 0.82
W.core = (REAR + 0.6, FRONT - 0.6, 0.62)


def _end_tangent(s):
    """Arrive at the top edge along the deck's own slope (the fender top flows into the bonnet across the gap)."""
    ox, oy, nx, ny = W.O(s)
    d = col["d5"](s)
    x, y = ox + nx * d, oy + ny * d
    e = 0.01
    dz = (H(x - nx * e, abs(y - ny * e)) - H(x, abs(y))) / e
    t = np.array([-1.0, dz])
    return t / np.linalg.norm(t)


# Hermite end tangent override at the top point
_orig_section = W.section


def section_with_top(s, v):
    P = W._pts(s)
    K = len(P) - 1
    if v < W.vk[K - 1]:
        return _orig_section(s, v)
    t = (v - W.vk[K - 1]) / (W.vk[K] - W.vk[K - 1])
    p0, p1 = np.array(P[K - 1]), np.array(P[K])
    chord = np.linalg.norm(p1 - p0)
    a = np.array(P[K]) - np.array(P[K - 2]); a /= np.linalg.norm(a)
    m0 = a * chord
    x_here = W.O(s)[0]
    wd = 1.0 - S.smoothstep(0.62, 0.80, x_here) * (1.0 - S.smoothstep(-1.55, -1.38, x_here))
    wd = 1.0 - wd if False else (S.smoothstep(0.62, 0.82, x_here) + 1.0 - S.smoothstep(-1.75, -1.32, x_here))
    wd = min(max(wd, 0.0), 1.0)
    ch = (p1 - p0) / max(chord, 1e-9)
    tt = _end_tangent(s) * wd + ch * (1 - wd)
    m1 = tt / np.linalg.norm(tt) * chord
    h00 = 2 * t ** 3 - 3 * t ** 2 + 1; h10 = t ** 3 - 2 * t ** 2 + t
    h01 = -2 * t ** 3 + 3 * t ** 2; h11 = t ** 3 - t ** 2
    return h00 * p0 + h10 * m0 + h01 * p1 + h11 * m1


W.section = section_with_top
VT = W.VSCALE


def s_x(x):
    return W.s_at_x(x)


def dom(x, z):
    s = s_x(x)
    if z < col["zb"](s) + 0.02:
        return (s, -0.06)
    return W.dom(s, z, W.vk[1], W.vk[5])


def arch_hole(ax, r, zc):
    pts = []
    for i in range(72):
        a = 2 * math.pi * i / 72
        pts.append(dom(ax + r * math.cos(a), zc + r * math.sin(a)))
    return pts


DENS = float(os.environ.get("DENS", "0.03"))
L = W.L
edge_band = [(0.0, 0.0), (L, 0.0), (L, VT), (0.0, VT)]
arches = [arch_hole(AXF, ARCH_R, 0.325), arch_hole(AXR, ARCH_R, 0.322)]
centre_seam = lambda u, v: u < 1e-4 or u > L - 1e-4
# ----------------------------------------------------------------------------- side / fascia panels (shut lines in (s, V))
def s_yf(y):
    return W.s_at_y_front(y)


def s_yr(y):
    return W.s_at_y_rear(y)


def Vz(s, z):
    return W.v_at_z(s, z, W.vk[1], W.vk[5]) * VT


def PX(x, z):
    s = s_x(x); return (s, Vz(s, z))


def PF(y, z):
    s = s_yf(y); return (s, Vz(s, z))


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


SEAM_PAD = 0.03
# front bumper top / fender bottom line: drops from the bonnet edge at the lamp's inner end, runs under the lamp, back to the arch
LINE_F = S.fillet([TOPV(s_yf(0.405)), PF(0.418, 0.64), PF(0.44, 0.598), PF(0.50, 0.586)] + run(s_yf(0.62), s_x(1.55), 0.580, 0.560, 30)[0:], 0.02, 3)
DOOR_F = [PX(0.668, 0.325), PX(0.688, 0.40), PX(0.692, 0.55), PX(0.670, 0.75), TOPV(s_x(0.628))]
DOOR_R = [PX(-0.632, 0.330), PX(-0.655, 0.40), PX(-0.660, 0.70), TOPV(s_x(-0.645))]
SILL_Z = 0.325
LINE_RB = [PX(-1.50, 0.53)] + run(s_x(-1.56), s_yr(0.80), 0.533, 0.572, 20) + run(s_yr(0.78), L + SEAM_PAD, 0.574, 0.580, 12)

bumper_f = [(-SEAM_PAD, -0.05), (s_x(1.62), -0.05), PX(1.55, 0.56)] + list(reversed(LINE_F)) + [(-SEAM_PAD, VT + 0.05)]
fender = LINE_F + [PX(1.55, 0.30), PX(0.98, 0.30), PX(0.90, SILL_Z)] + DOOR_F + [(s_x(0.628), VT + 0.05), (s_yf(0.405), VT + 0.05)]
door = DOOR_F[:-1] + [TOPV(s_x(0.628)), TOPV(s_x(-0.645))] + list(reversed(DOOR_R))[1:]
door = S.fillet(door, 0.04, 4)
rocker = [PX(0.98, SILL_Z), (s_x(0.98), -0.05), (s_x(-0.90), -0.05), PX(-0.90, SILL_Z)]
quarter = [PX(-0.632, 0.330), PX(-0.88, SILL_Z), PX(-0.95, 0.30), PX(-1.45, 0.40)] + LINE_RB + [(L + SEAM_PAD, VT + 0.05), (s_x(-0.645), VT + 0.05)] + list(reversed(DOOR_R))[:-1]
bumper_r = LINE_RB + [(L + SEAM_PAD, -0.05), (s_x(-1.55), -0.05), PX(-1.45, 0.40)]
# full-width tail-lamp panel opening on the rear face (notches the quarter down to the bumper line)
TAIL_Y = 0.855
tail_hole = S.fillet([PS(s_yr(TAIL_Y), 0.565), (L + SEAM_PAD, Vz(L, 0.565)), (L + SEAM_PAD, Vz(L, 0.800)), PS(s_yr(TAIL_Y), 0.800)], 0.03, 4)
# one tail-lamp assembly per side: corner to the centre garnish
ASM = S.fillet([PS(s_yr(0.846), 0.592), PS(s_yr(0.305), 0.592), PS(s_yr(0.305), 0.792), PS(s_yr(0.846), 0.792)], 0.026, 5)

# ----------------------------------------------------------------------------- front openings
LF = np.array(LINE_F)


def VF(s):
    """V of the bumper/fender line at s (monotone in s past the lamp's inner end)."""
    return float(np.interp(s, LF[2:, 0], LF[2:, 1]))


# teardrop headlamp: tall rounded inner end at the front, tapering back along the fender
L_IN, L_OUT = s_yf(0.455), s_x(1.875)
TOP0 = VT - 0.026


def lamp_edges(t):
    s_ = L_IN + (L_OUT - L_IN) * t
    lo = VF(s_) - 0.014
    hgt = (TOP0 - lo) * (1 - 0.80 * S.smoothstep(0.28, 1.0, t))
    return s_, lo, lo + hgt


lamp = []
N_ = 36
for k in range(N_ + 1):
    s_, lo, hi = lamp_edges(k / N_)
    lamp.append((s_, lo))
for k in range(N_, -1, -1):
    s_, lo, hi = lamp_edges(k / N_)
    lamp.append((s_, hi))
LAMP = S.fillet(lamp, 0.022, 4)


def front_shape(y0, y1, z0, z1, p=4.0, n=72):
    """Superellipse drawn in front view (y, z) and mapped onto the band; y < 0 maps past the centre seam."""
    cy, cz, ry, rz = (y0 + y1) / 2, (z0 + z1) / 2, (y1 - y0) / 2, (z1 - z0) / 2
    out = []
    for (y, z) in S.superellipse(cy, cz, ry, rz, p, n):
        s_ = s_yf(y) if y > 0 else y
        out.append((s_, Vz(max(s_, 0.0), z)))
    return out


MOUTH = front_shape(-0.43, 0.43, 0.245, 0.432, 4.5, 96)
_mh = [pt for pt in MOUTH if pt[0] >= 0]
_mh.sort(key=lambda q: math.atan2(q[1] - Vz(0.0, 0.3385), q[0]))
MOUTH_HALF = [(0.0, _mh[0][1])] + _mh + [(0.0, _mh[-1][1])]
# corner intakes (fog lamps live in them), drawn round the corner in (s, z)
s_i0, s_i1 = s_yf(0.535), s_x(1.995)
INTAKE = S.fillet([PS(s_i0, 0.262), PS(s_i1, 0.272), PS(s_i1 + 0.02, 0.352), PS(s_i0 + 0.04, 0.392), PS(s_i0, 0.385)], 0.035, 5)
MARK_F = S.fillet([PX(1.985, 0.44), PX(1.905, 0.445), PX(1.905, 0.465), PX(1.985, 0.462)], 0.006, 3)

HANDLE = S.fillet([PX(-0.385, 0.765), PX(-0.515, 0.765), PX(-0.515, 0.795), PX(-0.385, 0.795)], 0.012, 4)
FUEL = [PX(-1.63 + 0.066 * math.cos(a), 0.775 + 0.066 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 49)[:-1]]

seam_f = lambda u, v: u < 1e-4
seam_r = lambda u, v: u > L - 1e-4
PANELS = [
    ("GT_BumperF", bumper_f, [LAMP, MOUTH, INTAKE, MARK_F], seam_f),
    ("GT_Fender", fender, [LAMP], None),
    ("GT_Door", door, [HANDLE], None),
    ("GT_Rocker", rocker, [], None),
    ("GT_Quarter", quarter, [tail_hole], seam_r),
    ("GT_BumperR", bumper_r, [], seam_r),
]
BIG = {"GT_Door": 0.042, "GT_Rocker": 0.045, "GT_Quarter": 0.038}
for nm, poly, extra, sm in PANELS:
    DENS_P = BIG.get(nm, DENS)
    if nm == "GT_Quarter":
        # the fuel flap is on the left quarter only
        S.panel(nm + "L", W, shrink(poly), "Paint", holes=arches + extra + [FUEL], density=DENS_P, hem=HEM, no_hem=sm, seam=sm, group="Paint")
        mb = S.panel(nm + "R", W, shrink(poly), "Paint", holes=arches + extra, density=DENS_P, hem=HEM, no_hem=sm, seam=sm, build=True)
        mb.mirrored().to_object(nm + "R", S.MATS["Paint"], "Paint")
        continue
    S.panel(nm, W, shrink(poly), "Paint", holes=arches + extra, density=DENS_P, hem=HEM, mirror=True,
            weld_axis=0 if sm else None, no_hem=sm, seam=sm, group="Paint")

# black tail-lamp panel set back in the opening
tail_panel = clip_dom([PS(s_yr(TAIL_Y) - 0.004, 0.578), (L + SEAM_PAD, Vz(L, 0.578)), (L + SEAM_PAD, Vz(L, 0.806)), PS(s_yr(TAIL_Y) - 0.004, 0.806)])
S.panel("GT_TailPanel", S.Offset(W, -0.010), S.fillet(tail_panel, 0.03, 4), "Gloss", holes=[ASM], density=DENS, hem=dict(r=0.002, depth=0.01, segs=2),
        mirror=True, weld_axis=0, no_hem=seam_r, seam=seam_r, group="Gloss")

# ----------------------------------------------------------------------------- headlamps
S.mat("Chrome", (0.80, 0.80, 0.82), metal=1.0, rough=0.06)
S.mat("LampChrome", (0.42, 0.43, 0.45), metal=1.0, rough=0.25)
S.mat("Housing", (0.03, 0.03, 0.032), rough=0.35)
S.mat("Lens", (0.85, 0.87, 0.9), rough=0.01, alpha=0.18)
S.mat("Amber", (0.95, 0.42, 0.02), rough=0.15, alpha=0.75)
S.mat("DRL", (1.0, 0.98, 0.95), rough=0.2, emit=((1.0, 0.97, 0.92), 6.0))
S.mat("Projector", (0.04, 0.045, 0.05), rough=0.02)
LAMP_DEPTH = 0.075
S.pocket("GT_Headlamp", W, LAMP, LAMP_DEPTH, "Housing", back_mat="Housing", mirror=True, group="Housing")
S.panel("GT_HeadReflector", S.Offset(W, -0.040), S.offset_poly(LAMP, -0.012), "LampChrome", density=0.012, mirror=True, group="LampChrome")
FWD = np.array([1.0, 0.0, 0.0])


def lamp_unit(t, frac, r):
    """Projector unit: chrome reflector bowl, dark ring, glass lens, facing straight ahead (both sides)."""
    s_, lo, hi = lamp_edges(t)
    v_ = lo + (hi - lo) * frac
    p = np.array(W.point(s_, v_)) - W.onormal(s_, v_) * 0.040
    z = FWD
    x = np.array([0.0, 0.0, 1.0]); y = np.cross(z, x)
    bowl = S.lathe("b", [(r * 0.30, -0.030), (r * 0.62, -0.022), (r * 0.88, -0.010), (r, 0.0), (r * 1.06, 0.002)], None, axis="z", segs=40)
    ring = S.lathe("r", [(r * 0.50, 0.004), (r * 0.62, 0.010), (r * 0.66, 0.010)], None, axis="z", segs=40)
    lens = S.lathe("l", [(0.0001, r * 0.58 + 0.010), (r * 0.30, r * 0.50 + 0.010), (r * 0.48, r * 0.30 + 0.010), (r * 0.56, 0.010)], None, axis="z", segs=40)
    out = []
    for part, m in ((bowl, "LampChrome"), (ring, "Housing"), (lens, "Projector")):
        mb = S.place(part, p, x, y, z)
        mb.extend(mb.mirrored())
        out.append((mb, m))
    return out


k_ = 0
for t, fr, r in ((0.10, 0.50, 0.050), (0.30, 0.52, 0.044)):
    for mb, m in lamp_unit(t, fr, r):
        S.obj(f"GT_LampUnit{k_}", mb, m, group=m); k_ += 1
# amber indicator in the tapering tail of the lamp, DRL light pipe along the top edge, clear cover
t_ind = 0.60
s_ind = L_IN + (L_OUT - L_IN) * t_ind
ind_poly = [pt for pt in S.offset_poly(LAMP, -0.006) if pt[0] > s_ind]
S.panel("GT_Indicator", S.Offset(W, -0.022), ind_poly, "Amber", density=0.01, mirror=True, group="Amber")
pipe = []
for k in range(28):
    s_, lo, hi = lamp_edges(0.05 + 0.50 * k / 27)
    pipe.append(np.array(W.point(s_, hi - 0.012)) - W.onormal(s_, hi - 0.012) * 0.016)
drl = S.sweep("drl", pipe, [(0.0035 * math.cos(a), 0.0035 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 10)[:-1]])
drl.extend(drl.mirrored())
S.obj("GT_DRL", drl, "DRL", group="DRL")
S.panel("GT_HeadLens", S.Offset(W, 0.0012), S.offset_poly(LAMP, 0.0005), "Lens", density=0.014, mirror=True, group="Lens")

# ----------------------------------------------------------------------------- mouth, grille, intakes, fog lamps, markers
S.mat("Grille", (0.02, 0.02, 0.022), rough=0.6)
S.mat("Radiator", (0.025, 0.025, 0.028), metal=0.4, rough=0.55)
S.pocket("GT_Mouth", W, MOUTH_HALF, 0.11, "Trim", back_mat="Radiator", mirror=True, seam=seam_f, skip=lambda u, v: u < 1e-3, group="Trim")
for k, z in enumerate((0.282, 0.312, 0.342, 0.372, 0.402)):
    path = []
    for y in np.linspace(0.0, 0.415, 24):
        s_ = s_yf(y) if y > 1e-6 else 0.0
        v_ = Vz(s_, z)
        path.append(np.array(W.point(s_, v_)) - W.onormal(s_, v_) * 0.030)
    path[0][1] = 0.0
    full_path = [q * np.array([1, -1, 1]) for q in reversed(path[1:])] + path
    bar = S.sweep("bar", full_path, [(-0.003, -0.009), (0.003, -0.009), (0.003, 0.009), (-0.003, 0.009)])
    S.obj(f"GT_GrilleBar{k}", bar, "Grille", group="Grille", smooth=40)
S.pocket("GT_Intake", W, INTAKE, 0.09, "Trim", back_mat="Grille", mirror=True, group="Trim")
for side in (1, -1):
    s_c = (s_i0 + s_i1) / 2
    v_c = Vz(s_c, 0.322)
    p = np.array(W.point(s_c, v_c)) - W.onormal(s_c, v_c) * 0.03
    p[1] *= side
    fog_bowl = S.lathe("f", [(0.012, -0.02), (0.03, -0.012), (0.041, 0.0), (0.045, 0.004)], None, axis="z", segs=36)
    fog_lens = S.lathe("fl", [(0.0001, 0.014), (0.025, 0.012), (0.040, 0.006)], None, axis="z", segs=36)
    zf = np.array([1.0, 0.12 * side, 0.0]); zf /= np.linalg.norm(zf)
    xf = np.array([0.0, 0.0, 1.0]); yf = np.cross(zf, xf)
    S.obj(f"GT_FogBowl{side}", S.place(fog_bowl, p, xf, yf, zf), "LampChrome", group="LampChrome")
    S.obj(f"GT_FogLens{side}", S.place(fog_lens, p, xf, yf, zf), "Lens", group="Lens")
S.pocket("GT_MarkerF", W, MARK_F, 0.012, "Housing", mirror=True, group="Housing")
S.panel("GT_MarkerFLens", S.Offset(W, 0.0008), MARK_F, "Amber", density=0.006, mirror=True, group="Amber")
# black lower lip along the front bumper
s_lip = s_x(1.70)
lip = clip_dom([(-SEAM_PAD, -0.05), (s_lip, -0.05), (s_lip, Vz(s_lip, col["zb"](s_lip) + 0.04)), (-SEAM_PAD, Vz(0.0, col["zb"](0.0) + 0.045))])
S.panel("GT_LipF", S.Offset(W, 0.006), lip, "Trim", holes=arches, density=DENS, hem=dict(r=0.003, depth=0.012, segs=2), mirror=True,
        weld_axis=0, no_hem=seam_f, seam=seam_f, group="Trim")

# ----------------------------------------------------------------------------- wheel wells: liners (the body is never see-through)
S.mat("Liner", (0.02, 0.02, 0.021), rough=0.85)
for ax, zc in ((AXF, 0.325), (AXR, 0.322)):
    lin = S.lathe("liner", [(ARCH_R + 0.012, 0.50), (ARCH_R + 0.012, 0.86)], None, centre=(ax, 0, zc), axis="y", segs=48,
                  a0=-0.30, a1=math.pi + 0.30)
    lin.n = [tuple(-np.array(n)) for n in lin.n]
    lin.extend(lin.mirrored())
    S.obj(f"GT_Liner{ax}", lin, "Liner", group="Liner", sided=1)
    wall = S.box(ax - ARCH_R, ax + ARCH_R, 0.495, 0.50, 0.24, zc + ARCH_R + 0.02)
    wall.extend(wall.mirrored())
    S.obj(f"GT_WellWall{ax}", wall, "Liner", group="Liner")

# ----------------------------------------------------------------------------- tail lamps
# Per side: a deep dark housing behind a smoked-red outer lens set flush in the tail panel. Inside: two round units
# with satin reflector cups — outboard the tail/brake lamp (ribbed red Fresnel lens), inboard the turn signal (amber
# ribbed ring) around a clear reverse lamp. Thin satin bezels, no bright chrome.
S.mat("TailRed", (0.55, 0.012, 0.01), rough=0.08, alpha=0.82, emit=((1.0, 0.03, 0.02), 0.25))
S.mat("TailClear", (0.85, 0.85, 0.88), rough=0.04, alpha=0.35)
S.mat("Reflector", (0.55, 0.55, 0.58), metal=1.0, rough=0.28)
S.mat("TailLens", (0.30, 0.025, 0.02), rough=0.02, alpha=0.45)
TP = S.Offset(W, -0.010)
TAIL_Z = 0.692
S.pocket("GT_TailHousing", TP, ASM, 0.050, "Housing", back_mat="Housing", mirror=True, group="Housing")
S.panel("GT_TailLens", S.Offset(W, -0.006), S.offset_poly(ASM, 0.004), "TailLens", density=0.02, hem=dict(r=0.0018, depth=0.006, segs=2),
        mirror=True, group="TailLens")


def ribbed(r0, r1, rings, dome=0.006, rib=0.0012):
    """Lens profile with concentric ribs between radii r0..r1 (Fresnel look), slightly domed."""
    prof = []
    n = rings * 2
    for k in range(n + 1):
        rr = r0 + (r1 - r0) * k / n
        h = dome * (1 - (rr / r1) ** 2) + (rib if k % 2 else 0.0)
        prof.append((max(rr, 0.0001), h))
    return prof


def tail_unit(y, r, kind):
    s_ = s_yr(y)
    v_ = Vz(s_, TAIL_Z)
    p, x, yv, n = S.frame_on(TP, s_, v_, forward=(0, 0, 1))
    p = p - n * 0.012                       # lens face sits ~2 cm behind the outer lens
    zf = n
    xf = np.array([0.0, 0.0, 1.0]); xf = xf - zf * np.dot(xf, zf); xf /= np.linalg.norm(xf)
    yf = np.cross(zf, xf)
    cup = S.lathe("cp", [(r * 0.22, -0.034), (r * 0.55, -0.026), (r * 0.85, -0.012), (r * 1.0, -0.002), (r * 1.04, 0.0)], None, axis="z", segs=48)
    bezel = S.lathe("bz", [(r * 1.0, 0.0), (r * 1.03, 0.003), (r * 1.06, 0.003), (r * 1.085, -0.002)], None, axis="z", segs=48)
    parts = [(cup, "Reflector"), (bezel, "LampChrome")]
    if kind == "tail":
        parts.append((S.lathe("ln", ribbed(0.0, r, 6), None, axis="z", segs=44), "TailRed"))
    else:
        parts.append((S.lathe("am", ribbed(r * 0.44, r, 4), None, axis="z", segs=44), "Amber"))
        parts.append((S.lathe("sep", [(r * 0.40, 0.000), (r * 0.42, 0.006), (r * 0.44, 0.006), (r * 0.46, 0.000)], None, axis="z", segs=40), "Housing"))
        parts.append((S.lathe("rv", ribbed(0.0, r * 0.40, 3, dome=0.004, rib=0.0009), None, axis="z", segs=40), "TailClear"))
    out = []
    for mb, m in parts:
        q = S.place(mb, p, xf, yf, zf)
        q.extend(q.mirrored())
        out.append((q, m))
    return out


k_ = 0
for (y, r, kind) in ((0.668, 0.072, "tail"), (0.468, 0.066, "turn")):
    for mb, m in tail_unit(y, r, kind):
        S.obj(f"GT_TailUnit{k_}", mb, m, group=m); k_ += 1

# ----------------------------------------------------------------------------- rear bumper: plate recess, valance with fins, reflectors, exhaust
S.mat("Plate", (0.78, 0.78, 0.74), rough=0.45)
PLATE = S.fillet([PS(s_yr(0.265), 0.405), (L + SEAM_PAD, Vz(L, 0.405)), (L + SEAM_PAD, Vz(L, 0.535)), PS(s_yr(0.265), 0.535)], 0.012, 3)
S.pocket("GT_PlateRecess", W, [pt for pt in PLATE if pt[0] <= L + 1e-6] if False else PLATE, 0.018, "Under", back_mat=None, mirror=True,
         skip=lambda u, v: u > L - 1e-3, group="Under")
plate_poly = clip_dom([PS(s_yr(0.258), 0.413), (L + SEAM_PAD, Vz(L, 0.413)), (L + SEAM_PAD, Vz(L, 0.527)), PS(s_yr(0.258), 0.527)])
S.panel("GT_Plate", S.Offset(W, -0.012), S.fillet(plate_poly, 0.008, 3), "Plate", density=0.02, mirror=True, weld_axis=0, seam=seam_r,
        group="Plate")
s_v0 = s_x(-1.62)
val = clip_dom([(s_v0, -0.05), (L + SEAM_PAD, -0.05), (L + SEAM_PAD, Vz(L, 0.375)), PS(s_yr(0.80), 0.372), (s_v0, Vz(s_v0, 0.36))])
S.panel("GT_Valance", S.Offset(W, 0.005), val, "Trim", holes=arches, density=DENS, hem=dict(r=0.003, depth=0.012, segs=2), mirror=True,
        weld_axis=0, no_hem=seam_r, seam=seam_r, group="Trim")
diff = S.MeshBuilder()
tray = [(-1.78, -0.62, 0.208), (-1.78, 0.62, 0.208), (-2.215, 0.66, 0.305), (-2.215, -0.66, 0.305)]
ids = [diff.add_vert(q, (0.25, 0, -0.97)) for q in tray]
diff.add_face(ids)
S.obj("GT_DiffTray", diff, "Trim", group="Trim")
for k, y in enumerate((-0.42, -0.14, 0.14, 0.42)):
    fin = S.MeshBuilder()
    pts = [(-1.80, 0.209), (-2.205, 0.302), (-2.20, 0.255), (-1.92, 0.205)]
    for side in (-1, 1):
        q = [fin.add_vert((x, y + 0.003 * side, z), (0, side, 0)) for (x, z) in pts]
        fin.add_face(q if side > 0 else q[::-1])
    S.obj(f"GT_Strake{k}", fin, "Trim", group="Trim")
MARK_R = S.fillet([PX(-1.975, 0.48), PX(-2.06, 0.483), PX(-2.06, 0.503), PX(-1.975, 0.50)], 0.006, 3)
S.pocket("GT_MarkerR", W, MARK_R, 0.010, "Housing", mirror=True, group="Housing")
S.panel("GT_MarkerRLens", S.Offset(W, 0.0008), MARK_R, "TailRed", density=0.006, mirror=True, group="Tail")
for k, (y, rr) in enumerate(((-0.46, 0.042), (-0.585, 0.042))):
    tip = S.lathe("tip", [(rr - 0.004, -0.10), (rr - 0.004, 0.0), (rr, 0.002), (rr + 0.004, 0.0), (rr + 0.004, -0.11)], None, axis="z", segs=40)
    inner = S.lathe("tin", [(0.0001, -0.06), (rr - 0.0045, -0.06)], None, axis="z", segs=32)
    x_tip = REAR + 0.075
    p = np.array([x_tip, y, 0.262])
    zt = np.array([-1.0, 0.0, -0.04]); zt /= np.linalg.norm(zt)
    xt = np.array([0.0, 0.0, 1.0]); xt -= zt * np.dot(xt, zt); xt /= np.linalg.norm(xt)
    S.obj(f"GT_Exhaust{k}", S.place(tip, p, xt, np.cross(zt, xt), zt), "Chrome", group="Chrome")
    S.obj(f"GT_ExhaustIn{k}", S.place(inner, p, xt, np.cross(zt, xt), zt), "Under", group="Under")

# ----------------------------------------------------------------------------- hoop wing on the hatch lid
def hoop_wing():
    y_up, z_blade, x_blade, chord, rc = 0.66, 1.115, -2.02, 0.235, 0.075
    path = []
    deck = H(x_blade, y_up) - 0.004
    # down the left upright, round the corner, across, round, down the right upright
    for z in np.linspace(deck, z_blade - rc, 10):
        path.append(np.array([x_blade, y_up, z]))
    for a_ in np.linspace(0, math.pi / 2, 9)[1:]:
        path.append(np.array([x_blade, y_up - rc + rc * math.cos(a_), z_blade - rc + rc * math.sin(a_)]))
    for y in np.linspace(y_up - rc, -(y_up - rc), 30)[1:-1]:
        path.append(np.array([x_blade, y, z_blade]))
    for a_ in np.linspace(math.pi / 2, math.pi, 9)[:-1]:
        path.append(np.array([x_blade, -(y_up - rc) + rc * math.cos(a_), z_blade - rc + rc * math.sin(a_)]))
    for z in np.linspace(z_blade - rc, deck, 10):
        path.append(np.array([x_blade, -y_up, z]))
    foil = [(-0.5, 0.0), (-0.44, 0.022), (-0.25, 0.042), (0.0, 0.046), (0.25, 0.034), (0.5, 0.004), (0.25, -0.004), (0.0, -0.006),
            (-0.30, -0.006), (-0.46, -0.003)]
    sec = [(a_ * chord, b_ * chord) for (a_, b_) in foil]
    mb = S.MeshBuilder()
    rings = []
    for i, p in enumerate(path):
        t = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
        t /= np.linalg.norm(t)
        fwd = np.array([1.0, 0.0, 0.0])
        up = np.cross(t, fwd); up /= np.linalg.norm(up)
        if np.dot(up, np.array([0, -p[1], 0.3 if abs(p[1]) < y_up - rc else 0.0])) < 0 and abs(p[1]) >= y_up - rc:
            up = -up
        if abs(p[1]) < y_up - rc and up[2] < 0:
            up = -up
        cs = 0.62 + 0.38 * S.smoothstep(z_blade - rc - 0.06, z_blade - 0.01, p[2])
        rings.append([p + fwd * (a_ * cs + 0.03 * (1 - cs)) + up * b_ * (0.8 + 0.2 * cs) for (a_, b_) in sec])
    m = len(sec)
    ids = [[mb.add_vert(q, (0, 0, 1)) for q in rg] for rg in rings]
    for i in range(len(ids) - 1):
        for k in range(m):
            mb.add_face((ids[i][k], ids[i][(k + 1) % m], ids[i + 1][(k + 1) % m], ids[i + 1][k]))
    S.obj("GT_Wing", mb, "Paint", group="Paint", smooth=50)
    brake = S.box(x_blade - 0.03, x_blade - 0.018, -0.28, 0.28, z_blade + 0.006, z_blade + 0.014)
    S.obj("GT_ThirdBrake", brake, "TailRed", group="Tail")


hoop_wing()

# ----------------------------------------------------------------------------- wheels, brakes, suspension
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
S.mat("Spring", (0.08, 0.30, 0.65), metal=0.3, rough=0.35)
S.mat("Damper", (0.04, 0.04, 0.045), metal=0.6, rough=0.4)
S.mat("Rod", (0.80, 0.80, 0.82), metal=1.0, rough=0.1)
S.mat("Arm", (0.03, 0.03, 0.032), metal=0.4, rough=0.6)

WHEELS = []          # (tag, axle x, track y, tyre radius)
HUB_FRAME = (np.array([1.0, 0, 0]), np.array([0, 0, -1.0]), np.array([0, 1.0, 0]))     # local x, y, z -> world (z outboard = +y)
for tag, ax, track, width, aspect in (("F", AXF, TF, 0.235, 0.45), ("R", AXR, TR, 0.255, 0.40)):
    hub = np.array([ax, track, 0.0])
    ty, R_, rb = CW.tyre(width, aspect, 17)
    hub[2] = R_
    face = width / 2 * 0.90
    rim = CW.five_spoke(rb, face)
    spin, fixed = CW.brake(0.155 if tag == "F" else 0.150, face - 0.090, caliper_angle=math.radians(160 if tag == "F" else 20))
    groups = {"Tire": ty}
    groups.update(rim); groups.update(spin)
    xw, yw, zw = HUB_FRAME
    for g, mb in groups.items():
        world = S.place(mb, hub, xw, yw, zw)
        if not EXPORTING:
            world.extend(world.mirrored())
        S.obj(f"GT_Wheel{tag}_{g}", world, g, group=f"Wheel{tag}_{g}", sided=1 if g == "Tire" else 2)
    cal = S.place(fixed["Caliper"], hub, xw, yw, zw)
    if not EXPORTING:
        cal.extend(cal.mirrored())
    S.obj(f"GT_Caliper{tag}", cal, "Caliper", group=f"Caliper{tag}")
    # coilover + lower arm behind the spokes (ride with the upright)
    top = (ax - 0.02, track - 0.20, R_ + 0.31)
    bot = (ax, track - 0.17, R_ - 0.10)
    co = CW.coilover(top, bot)
    for g, mb in co.items():
        if not EXPORTING:
            mb.extend(mb.mirrored())
        S.obj(f"GT_Susp{tag}_{g}", mb, {"Spring": "Spring", "Damper": "Damper", "Rod": "Rod", "Seat": "Damper"}[g], group=f"Susp{tag}")
    arm = CW.tube((ax, track - 0.10, R_ - 0.11), (ax + 0.18, track - 0.42, R_ - 0.10), 0.016)
    arm.extend(CW.tube((ax, track - 0.10, R_ - 0.11), (ax - 0.18, track - 0.42, R_ - 0.10), 0.016))
    if not EXPORTING:
        arm.extend(arm.mirrored())
    S.obj(f"GT_Susp{tag}_Arm", arm, "Arm", group=f"Susp{tag}")
    WHEELS.append((tag, ax, track, R_))

# ----------------------------------------------------------------------------- underbody: floor pan, tunnel, exhaust run, tank
floor = S.box(-1.95, 1.85, -0.80, 0.80, 0.205, 0.215)
S.obj("GT_Floor", floor, "Under", group="Under")
tunnel = S.box(-0.9, 1.2, -0.13, 0.13, 0.215, 0.36)
S.obj("GT_Tunnel", tunnel, "Under", group="Under")
pipe_path = [(1.3, -0.08, 0.20), (0.2, -0.12, 0.185), (-1.2, -0.30, 0.19), (-1.7, -0.46, 0.215), (-2.0, -0.52, 0.255)]
for k, dy in enumerate((0.0, -0.10)):
    pp = [np.array(p) + np.array([0, dy, 0]) for p in pipe_path]
    dense = []
    for i in range(len(pp) - 1):
        for t in np.linspace(0, 1, 12, endpoint=False):
            dense.append(pp[i] * (1 - t) + pp[i + 1] * t)
    dense.append(pp[-1])
    tub = S.sweep("pipe", dense, [(0.026 * math.cos(a), 0.026 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 13)[:-1]])
    S.obj(f"GT_Pipe{k}", tub, "Damper", group="Under")
muffler = S.box(-2.08, -1.62, -0.66, -0.36, 0.20, 0.33)
S.obj("GT_Muffler", muffler, "Damper", group="Under")

# ----------------------------------------------------------------------------- deck panels (full width polygons in plan)
D = S.HeightField(lambda x, y: H(x, abs(y)))
D.core = W.core


def p5_plan(s0, s1, n=60):
    out = []
    for i in range(n + 1):
        s = s0 + (s1 - s0) * i / n
        out.append(plan_at(s, col["d5"](s)))
    return out


def full(half_pts):
    """Close a half outline (y >= 0, running from the centre line) into a full symmetric polygon."""
    return list(half_pts) + [(x, -y) for (x, y) in reversed(half_pts) if y > 1e-6]


X_COWL = 0.83
s_cowl = s_x(X_COWL)
bonnet_half = p5_plan(0.0, s_cowl) + [(X_COWL, 0.0)]
bonnet = S.offset_poly(full(bonnet_half), -(GAP / 2 + HEM["r"]))
S.panel("GT_Bonnet", D, bonnet, "Paint", density=0.042, hem=HEM, group="Paint")

# glasshouse: windscreen, side and rear patches meeting on crisp A / C pillar lines
X_A, X_C = 0.645, -1.385
s_A, s_C = s_x(X_A), s_x(X_C)
pA, pC = plan_at(s_A, col["d5"](s_A)), plan_at(s_C, col["d5"](s_C))


def spline_pts(ctrl, n=80):
    P = np.array(ctrl, float)
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    sx, sy = S.Spline(t, P[:, 0], "natural"), S.Spline(t, P[:, 1], "natural")
    tt = np.linspace(0, t[-1], n)
    return list(zip(sx(tt), sy(tt)))


ws_base = spline_pts([(0.795, 0.0), (0.787, 0.28), (0.760, 0.50), (0.712, 0.655), pA])
belt = [plan_at(s, col["d5"](s)) for s in np.linspace(s_A, s_C, 120)]
rg_base = spline_pts([pC, (-1.432, 0.565), (-1.458, 0.30), (-1.468, 0.0)])
A_top, C_top = (-0.03, 0.548), (-0.585, 0.555)
header = spline_pts([(0.06, 0.0), (0.048, 0.28), (0.02, 0.46), A_top])
rail = spline_pts([A_top, (-0.12, 0.578), (-0.30, 0.588), (-0.48, 0.58), C_top], 120)
rear_header = spline_pts([C_top, (-0.64, 0.48), (-0.668, 0.28), (-0.678, 0.0)])
for c in (ws_base, header):
    c[0] = (c[0][0], 0.0)
for c in (rg_base, rear_header):
    c[-1] = (c[-1][0], 0.0)
cowl_half = [(X_COWL, 0.0)] + p5_plan(s_cowl, s_A, 20) + list(reversed(ws_base))[1:]
cowl_poly = S.offset_poly(full(cowl_half), -(GAP / 2))
Dc = S.Offset(D, -0.012)
S.panel("GT_Cowl", Dc, cowl_poly, "Trim", density=DENS, hem=dict(r=0.002, depth=0.01, segs=2), group="Trim")
lid_half = [(-1.468, 0.0)] + list(reversed(rg_base))[1:] + p5_plan(s_C, L, 50)[1:]
lid = S.offset_poly(full(lid_half), -(GAP / 2 + HEM["r"]))
S.panel("GT_Lid", D, lid, "Paint", density=0.040, hem=HEM, group="Paint")

# ----------------------------------------------------------------------------- glasshouse + targa roof
RC = S.keyed([(0.25, 1.235), (0.06, 1.258), (-0.25, 1.276), (-0.55, 1.262), (-0.75, 1.24)])


def R(x, y):
    return float(RC(x) - 0.042 * (y / 0.6) ** 2)


def on_deck(c):
    return [(x, y, H(x, abs(y))) for (x, y) in c]


def on_roof(c):
    return [(x, y, R(x, abs(y))) for (x, y) in c]


A3, A3t = on_deck([pA])[0], on_roof([A_top])[0]
C3, C3t = on_deck([pC])[0], on_roof([C_top])[0]
F0, F1 = on_deck([ws_base[0]])[0], on_roof([header[0]])[0]
R0, R1 = on_deck([rg_base[-1]])[0], on_roof([rear_header[-1]])[0]


def perp_xz(p0, p1, sign):
    d = np.array(p1) - np.array(p0)
    n = np.array([d[2], 0.0, -d[0]]) * sign
    return n / np.linalg.norm(n)


Apillar = S.Curve3(S.quad_curve(A3, A3t, (0.0, 0.003, 0.008)))
Cpillar = S.Curve3(S.quad_curve(C3, C3t, (0.0, 0.004, 0.010)))
Fcentre = S.Curve3(S.quad_curve(F0, F1, perp_xz(F0, F1, 1) * 0.010))
Rcentre = S.Curve3(S.quad_curve(R1, R0, perp_xz(R1, R0, 1) * 0.012)[::-1])
CORE = (-0.8, 0.2, 0.75)
WS = S.Coons(S.Curve3(on_deck(ws_base)), S.Curve3(on_roof(header)), Fcentre, Apillar, bulge=0.006, core=CORE)
SD = S.Coons(S.Curve3(on_deck(belt)), S.Curve3(on_roof(rail)), Apillar, Cpillar, bulge=0.010, core=CORE)
RG = S.Coons(S.Curve3(on_deck(rg_base)), S.Curve3(on_roof(rear_header)), Cpillar, Rcentre, bulge=0.012, core=CORE)
for P_ in (WS, SD, RG):
    P_.core = CORE
GH_HEM = dict(r=0.002, depth=0.010, segs=2)


def clipU(poly, u0, u1):
    return [(min(max(u, u0), u1), v) for (u, v) in poly]


# windscreen: body-colour A-pillar and cowl strip, black ceramic frit border, glass
su, sw = WS.su, WS.sw
ws_out = S.fillet([(-0.05, 0.016), (su - 0.062, 0.016), (su - 0.040, sw - 0.012), (-0.05, sw - 0.012)], 0.03, 4)
ws_in = S.offset_poly(ws_out, -0.045)
seamWS = lambda u, v: u < 1e-4
S.panel("GT_WSFrame", WS, [(0, 0), (su, 0), (su, sw), (0, sw)], "Paint", holes=[ws_out], density=0.02, hem=GH_HEM, mirror=True,
        weld_axis=0, seam=seamWS, no_hem=lambda u, v: u < 1e-4 or v < 1e-4 or v > sw - 1e-4 or u > su - 1e-4, group="Paint")
S.panel("GT_WSFrit", S.Offset(WS, -0.003), clipU(ws_out, 0, su), "Gloss", holes=[ws_in], density=0.02, mirror=True, weld_axis=0,
        seam=seamWS, group="Gloss")
S.panel("GT_WSGlass", S.Offset(WS, -0.003), clipU(ws_in, 0, su), "Glass", density=0.05, mirror=True, weld_axis=0, seam=seamWS, group="Glass")

# side: painted A-pillar / sail, black window surround and B-pillar, door glass, quarter glass with a kick-up at the rear
su, sw = SD.su, SD.sw
u_B = SD.su * (S.W_ARC if hasattr(S, "W_ARC") else 0.0) if False else None
belt_arr = np.array(belt)
belt_arc = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(belt_arr, axis=0), axis=1))])


def u_at_x(x):
    """Side-patch u (metres along the belt) where the belt reaches x."""
    return float(np.interp(-x, -belt_arr[:, 0], belt_arc)) * su / belt_arc[-1]


uB0, uB1, uQ1 = u_at_x(-0.640), u_at_x(-0.700), u_at_x(-1.035)
dlo = S.fillet([(0.050, 0.012), (uQ1 - 0.10, 0.012), (uQ1, 0.085), (uQ1 - 0.06, sw - 0.050), (uB1 + 0.02, sw - 0.012), (0.034, sw - 0.012)], 0.03, 5)
door_glass = S.fillet([(0.062, 0.022), (uB0, 0.022), (uB0 - 0.015 * 0, sw - 0.022), (0.046, sw - 0.022)], 0.012, 3)
q_glass = S.fillet([(uB1, 0.022), (uQ1 - 0.11, 0.022), (uQ1 - 0.016, 0.088), (uQ1 - 0.072, sw - 0.060), (uB1 + 0.01, sw - 0.022)], 0.02, 4)
S.panel("GT_SideFrame", SD, [(0, 0), (su, 0), (su, sw), (0, sw)], "Paint", holes=[dlo], density=0.032, hem=GH_HEM, mirror=True,
        no_hem=lambda u, v: u < 1e-4 or v < 1e-4 or v > sw - 1e-4 or u > su - 1e-4, group="Paint")
S.panel("GT_DLO", S.Offset(SD, -0.003), dlo, "Gloss", holes=[door_glass, q_glass], density=0.02, mirror=True, group="Gloss")
S.panel("GT_DoorGlass", S.Offset(SD, -0.0025), door_glass, "Glass", density=0.05, mirror=True, group="Glass")
S.panel("GT_QuarterGlass", S.Offset(SD, -0.0025), q_glass, "Glass", density=0.03, mirror=True, group="Glass")
# rubber belt seal along the bottom of the door glass
seal = []
for u in np.linspace(0.04, uB0 + 0.01, 60):
    p_, n_, du_, dv_ = SD.frame(u, 0.004)
    seal.append(p_ + n_ * 0.002)
sec = [(-0.004, -0.005), (0.004, -0.005), (0.005, 0.004), (-0.003, 0.006)]
sl = S.sweep("seal", seal, sec)
sl.extend(sl.mirrored())
S.obj("GT_BeltSeal", sl, "Trim", group="Trim", smooth=40)

# rear glass: painted C-pillar edges, frit border, glass
su, sw = RG.su, RG.sw
rg_out = S.fillet([(0.058, 0.024), (su + 0.05, 0.024), (su + 0.05, sw - 0.014), (0.040, sw - 0.014)], 0.03, 4)
rg_in = S.offset_poly(rg_out, -0.040)
seamRG = lambda u, v: u > su - 1e-4
S.panel("GT_RGFrame", RG, [(0, 0), (su, 0), (su, sw), (0, sw)], "Paint", holes=[rg_out], density=0.02, hem=GH_HEM, mirror=True,
        weld_axis=0, seam=seamRG, no_hem=lambda u, v: u < 1e-4 or v < 1e-4 or v > sw - 1e-4 or u > su - 1e-4, group="Paint")
S.panel("GT_RGFrit", S.Offset(RG, -0.003), clipU(rg_out, 0, su), "Gloss", holes=[rg_in], density=0.02, mirror=True, weld_axis=0,
        seam=seamRG, group="Gloss")
S.panel("GT_RGGlass", S.Offset(RG, -0.003), clipU(rg_in, 0, su), "Glass", density=0.05, mirror=True, weld_axis=0, seam=seamRG, group="Glass")

roof_half = header + rail[1:] + rear_header[1:]
roof_poly = S.offset_poly(full(roof_half), -0.006)
Rf = S.HeightField(lambda x, y: R(x, abs(y)))
Rf.core = (-1.0, 0.5, 0.7)
S.panel("GT_Roof", Rf, roof_poly, "Paint", density=0.045, hem=HEM, group="Paint")

# ----------------------------------------------------------------------------- door mirrors (aero housing on a stalk from the door's front corner)
S.mat("Mirror", (0.55, 0.57, 0.60), metal=1.0, rough=0.02)
for side in (1, -1):
    sb = s_x(0.585)
    base = np.array(W.point(sb, Vz(sb, 0.855)))
    nrm = W.onormal(sb, Vz(sb, 0.855))
    cen = base + np.array([-0.035, 0.0, 0.075]) + np.array([0, nrm[1], 0]) / abs(nrm[1]) * 0.125
    hous = S.superellipsoid(0.058, 0.100, 0.060, e1=0.75, e2=0.72, nu=40, nv=20)
    # flatten the back so the glass sits in it, and sweep the front forward a touch (aero nose)
    for i, (x, y, z) in enumerate(hous.v):
        if x < -0.02:
            x = -0.02 + (x + 0.02) * 0.35
        x += 0.012 * (1 - (y / 0.098) ** 2)
        hous.v[i] = (x, y, z)
    hous = S.recompute_normals(hous, 80)
    hous = hous.transformed(S.Matrix.Translation(tuple(cen)))
    glass = S.lathe("mg", [(0.0001, 0.0), (1.0, 0.0)], None, axis="x", segs=40)
    gl = S.superellipsoid(0.002, 0.086, 0.047, e1=0.4, e2=0.4, nu=40, nv=12).transformed(S.Matrix.Translation(tuple(cen + np.array([-0.0265, 0, 0]))))
    stalk_path = [base + np.array([0.01, 0, 0.0]), base + np.array([-0.005, nrm[1] / abs(nrm[1]) * 0.05, 0.035]),
                  cen + np.array([0.0, -nrm[1] / abs(nrm[1]) * 0.06, -0.02])]
    dense = []
    for i in range(len(stalk_path) - 1):
        for t in np.linspace(0, 1, 8, endpoint=False):
            dense.append(stalk_path[i] * (1 - t) + stalk_path[i + 1] * t)
    dense.append(stalk_path[-1])
    st = S.sweep("stalk", dense, [(0.022 * math.cos(a), 0.008 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 13)[:-1]], up=(0, 0, 1))
    if side < 0:
        hous, gl, st = hous.mirrored(), gl.mirrored(), st.mirrored()
    S.obj(f"GT_MirrorHousing{side}", hous, "Paint", group="Paint")
    S.obj(f"GT_MirrorGlass{side}", gl, "Mirror", group="Mirror")
    S.obj(f"GT_MirrorStalk{side}", st, "Trim", group="Trim")

# ----------------------------------------------------------------------------- door handles: recess + flush body-colour pull
S.pocket("GT_HandleRecess", W, HANDLE, 0.022, "Under", back_mat="Under", mirror=True, group="Under")
pull = S.fillet([PX(-0.392, 0.772), PX(-0.508, 0.772), PX(-0.508, 0.788), PX(-0.392, 0.788)], 0.007, 3)
S.panel("GT_HandlePull", S.Offset(W, -0.002), pull, "Paint", density=0.008, hem=dict(r=0.0015, depth=0.012, segs=2), mirror=True, group="Paint")

# ----------------------------------------------------------------------------- fuel flap (left rear quarter): pocket + flush lid
S.pocket("GT_FuelPocket", W, FUEL, 0.04, "Under", back_mat="Under", mirror=False, group="Under")
S.panel("GT_FuelLid", W, S.offset_poly(FUEL, -0.0045), "Paint", density=0.012, hem=dict(r=0.002, depth=0.010, segs=2), mirror=False, group="Paint")

# ----------------------------------------------------------------------------- wipers resting along the windscreen base
S.mat("Wiper", (0.015, 0.015, 0.016), rough=0.5)
ws_arr = np.array(ws_base)
ws_arc = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(ws_arr, axis=0), axis=1))])


def ws_point(y, wd, lift=0.0):
    u = float(np.interp(abs(y), ws_arr[:, 1], ws_arc)) * WS.su / ws_arc[-1]
    p = np.array(WS.point(u, wd))
    n = WS.onormal(u, wd)
    p = p + n * lift
    if y < 0:
        p[1] = -p[1]
    return p


for k, (y0, y1, wd0, wd1) in enumerate(((-0.46, 0.20, 0.030, 0.045), (0.06, 0.62, 0.028, 0.040))):
    path = [ws_point(y0 + (y1 - y0) * t, wd0 + (wd1 - wd0) * t, 0.014) for t in np.linspace(0, 1, 30)]
    blade = S.sweep("wiper", path, [(-0.006, -0.008), (0.006, -0.008), (0.005, 0.006), (-0.005, 0.006)], up=(0.4, 0, 1))
    S.obj(f"GT_Wiper{k}", blade, "Wiper", group="Wiper", smooth=40)
    piv = ws_point(y0, 0.0, 0.0)
    pv = S.cylinder(0.012, 0.03, segs=16).transformed(S.Matrix.Translation(tuple(piv - np.array([0, 0, 0.012]))))
    S.obj(f"GT_WiperPivot{k}", pv, "Wiper", group="Wiper", smooth=40)

# ----------------------------------------------------------------------------- badges: STRADA GT on the tail panel, oval emblem on the nose
def text_mesh(body, size, depth):
    cu = bpy.data.curves.new("txt", "FONT")
    cu.body = body
    cu.size = size
    cu.extrude = depth
    cu.align_x = "CENTER"; cu.align_y = "CENTER"
    cu.space_character = 1.25
    ob = bpy.data.objects.new("txt", cu)
    bpy.context.scene.collection.objects.link(ob)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob)
    mb = S.MeshBuilder()
    for v in me.vertices:
        mb.add_vert(tuple(v.co), (0, 0, 1))
    for f in me.polygons:
        mb.add_face(tuple(f.vertices))
    bpy.data.meshes.remove(me)
    return S.recompute_normals(mb, 30)


s_b = L
v_b = Vz(L, 0.735)
p_b = np.array(TP.point(L - 0.0001, v_b))
txt = text_mesh("STRADA  GT", 0.030, 0.0012)
# text lies in local XY facing +Z; turn it to face rearward on the tail panel
badge = S.place(txt, p_b + np.array([-0.0025, 0, 0]), np.array([0, -1.0, 0]), np.array([0, 0, 1.0]), np.array([-1.0, 0, 0]))
S.obj("GT_BadgeRear", badge, "Chrome", group="Chrome")
emb = S.superellipsoid(0.004, 0.034, 0.018, e1=0.5, e2=0.9, nu=36, nv=10)
p_e = np.array(W.point(0.0, Vz(0.0, 0.485))) + np.array([0.002, 0, 0])
S.obj("GT_BadgeFront", emb.transformed(S.Matrix.Translation(tuple(p_e))), "Chrome", group="Chrome")


# ----------------------------------------------------------------------------- the approved GT cabin (dash, doors, seats, wheel) — reused
CABIN_PARTS = ["CabinDash", "CabinDoors", "CabinRoof", "CabinSeatL", "CabinSeatR", "Button", "Interior", "Leather", "Screen", "Stitch", "Metal"]
CABIN_FIT = {"CabinDoors": {"scale": [1.0, 0.955, 1.0]}, "CabinRoof": {"offset": [-0.035, 0.0, -0.058]}}
OLD_STUD = 0.35 / 1.65
SW_OLD = (0.33, 0.37, 0.74, math.radians(24))


def import_old(fname, keep, pivot=None):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(S.OUT, fname), axis_forward="-Z", axis_up="Y")
    for o in set(bpy.data.objects) - before:
        base = o.name.split(".")[0]
        if o.type != "MESH" or not keep(base):
            bpy.data.objects.remove(o); continue
        o.data.transform(o.matrix_world); o.matrix_world = Matrix.Identity(4)
        M = Matrix.Rotation(math.radians(-90), 4, "Z") @ Matrix.Scale(OLD_STUD, 4)
        if pivot:
            sx, sy, sz, tilt = pivot
            M = Matrix.Translation((sx, sy, sz)) @ Matrix.Rotation(tilt, 4, "Y") @ M
        o.data.transform(M)
        fit = CABIN_FIT.get(base)
        if fit:
            sc = fit.get("scale", [1, 1, 1]); off = fit.get("offset", [0, 0, 0])
            o.data.transform(Matrix.Translation(off) @ Matrix.Diagonal((*sc, 1)))
        o.name = "PREVIEW_" + o.name


if os.environ.get("PREVIEW_CABIN", "1") == "1" and not EXPORTING:
    import_old("GTBody.fbx", lambda b: b in CABIN_PARTS)
    import_old("GTSteering.fbx", lambda b: True, SW_OLD)

# ----------------------------------------------------------------------------- inner skins: the cabin is closed from inside
# Panels are single-sided (Roblox culls back faces): seen from the seats they vanished and the car felt open. Every panel
# that bounds the cabin gets a dark lining a few mm inside it, and the glass is made two-sided.
import bmesh as _bm
S.mat("Lining", (0.025, 0.025, 0.027), rough=0.85)
INNER = ("GT_Door", "GT_SideFrame", "GT_Roof", "GT_WSFrame", "GT_RGFrame", "GT_QuarterL", "GT_QuarterR", "GT_DLO", "GT_WSFrit", "GT_RGFrit",
         "GT_Rocker", "GT_Cowl")
GLASS2 = ("GT_DoorGlass", "GT_QuarterGlass", "GT_WSGlass", "GT_RGGlass")


def back_copy(o, name, mat, inset):
    me = o.data.copy()
    try:
        if "custom_normal" in me.attributes:
            me.attributes.remove(me.attributes["custom_normal"])
    except Exception:
        pass
    bm = _bm.new(); bm.from_mesh(me)
    _bm.ops.reverse_faces(bm, faces=bm.faces)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * inset
    bm.to_mesh(me); bm.free()
    me.materials.clear(); me.materials.append(S.MATS[mat])
    for poly in me.polygons:
        poly.use_smooth = True
    c = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(c)
    c["group"] = mat
    return c


for o in list(bpy.context.scene.objects):
    if o.type != "MESH":
        continue
    base = o.name.split(".")[0]
    if any(base == n or base.startswith(n) for n in INNER) and not base.startswith("GT_DoorGlass"):
        back_copy(o, base + "_In", "Lining", 0.006)
    elif any(base.startswith(n) for n in GLASS2):
        back_copy(o, base + "_In", "Glass", 0.0005)

TEXD = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures", "out")
if not CLAY:
    S.apply_maps("Paint", normal=os.path.join(TEXD, "car_paint_n.png"), scale=4.0, strength=1.0)
    for m in ("Trim", "Liner", "Grille", "Under", "Housing"):
        S.apply_maps(m, normal=os.path.join(TEXD, "car_plastic_n.png"), scale=7.0, strength=0.5)
    S.apply_maps("Tire", normal=os.path.join(TEXD, "car_tyreF_n.png"), color=os.path.join(TEXD, "car_tyreF_c.png"), scale=1.0, strength=1.0)
    S.apply_maps("Disc", color=os.path.join(TEXD, "car_disc_c.png"), scale=1.0)
fam = {}
for o in bpy.context.scene.objects:
    if o.type == "MESH" and o.name.startswith("GT_"):
        k = o.name[3:].rstrip("0123456789.-")
        fam[k] = fam.get(k, 0) + S.tri_count([o])
print("TRIS", S.tri_count([o for o in bpy.context.scene.objects if o.name.startswith("GT_")]))
print("FAMILIES", sorted(fam.items(), key=lambda kv: -kv[1])[:30])

# ----------------------------------------------------------------------------- export (Roblox)
if EXPORTING:
    import json
    import carkit as K
    SCALE = 1.65
    X = K.Exporter("GT", SCALE)
    UVS = {"Paint": 4.0, "Trim": 7.0, "Liner": 7.0, "Grille": 7.0, "Under": 7.0, "Housing": 7.0}
    LIMIT = 19000

    def join(objs, name):
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1:
            bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        o.name = name
        return o

    def pack(objs, prefix, look):
        """Bin objects of one look into MeshParts under the triangle limit."""
        bins, cur, n = [], [], 0
        for o in sorted(objs, key=lambda o: -S.tri_count([o])):
            t = S.tri_count([o])
            if cur and n + t > LIMIT:
                bins.append(cur); cur, n = [], 0
            cur.append(o); n += t
        if cur:
            bins.append(cur)
        out = []
        for i, b in enumerate(bins):
            o = join(b, f"{prefix}_{look}" + ("" if i == 0 else str(i + 1)))
            sc = UVS.get(look)
            if sc and o.data.uv_layers:
                for d in o.data.uv_layers[0].data:
                    d.uv = (d.uv[0] * sc, d.uv[1] * sc)
            out.append(o)
        return out

    def look_of(o):
        return o.data.materials[0].name if o.data.materials else "Under"

    sets = {"Body": [], "WheelF": [], "WheelR": [], "CaliperF": [], "CaliperR": []}
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH" or not o.name.startswith("GT_"):
            continue
        n = o.name[3:]
        key = "WheelF" if n.startswith("WheelF") else "WheelR" if n.startswith("WheelR") else               "CaliperF" if (n.startswith("CaliperF") or n.startswith("SuspF")) else "CaliperR" if (n.startswith("CaliperR") or n.startswith("SuspR")) else "Body"
        sets[key].append(o)
    out = {}
    for key, objs in sets.items():
        looks = {}
        for o in objs:
            looks.setdefault(look_of(o), []).append(o)
        parts = []
        for lk, os_ in looks.items():
            parts += pack(os_, "GT", lk)
        out[key] = parts
        print("SET", key, [(p.name, S.tri_count([p])) for p in parts])
    X.fbx("GT2Body.fbx", out["Body"])
    for tag, ax, track, R_ in WHEELS:
        X.fbx(f"GT2Wheel{tag}.fbx", out["Wheel" + tag], pivot=(ax, track, R_))
        X.fbx(f"GT2Caliper{tag}.fbx", out["Caliper" + tag], pivot=(ax, track, R_))
    old = json.load(open(os.path.join(S.OUT, "GTRig.json")))
    r = X.r
    rig = dict(old)
    hubs = {tag: (ax, track, R_) for tag, ax, track, R_ in WHEELS}
    rig.update({
        "scale": SCALE, "stud_m": X.stud,
        "hubs": {"FL": r(hubs["F"]), "FR": r((hubs["F"][0], -hubs["F"][1], hubs["F"][2])),
                 "RL": r(hubs["R"]), "RR": r((hubs["R"][0], -hubs["R"][1], hubs["R"][2]))},
        "tyre_radius": {"F": round(hubs["F"][2] / X.stud, 4), "R": round(hubs["R"][2] / X.stud, 4)},
        "headlights": [r((2.17, 0.62, 0.62)), r((2.17, -0.62, 0.62))],
        "taillights": [r((-2.27, 0.57, 0.69)), r((-2.27, -0.57, 0.69))],
        "exhaust": r((REAR + 0.02, -0.52, 0.262)),
        "fuelcap": r((-1.63, 0.93, 0.775)),
        "hull": {"min": r((2.24, 0.86, 0.17)), "max": r((-2.22, -0.86, 0.80))},
        "cabin": {"min": r((0.78, 0.70, 0.80)), "max": r((-1.40, -0.70, 1.24))},
        "length_studs": round((FRONT - REAR) / X.stud, 3),
        "cabin_fit": {k: v for k, v in CABIN_FIT.items()},
    })
    with open(os.path.join(S.OUT, "GT2Rig.json"), "w") as f:
        json.dump(rig, f, indent=2)
    print("RIG2 written")

if not os.environ.get("SKIP_RENDER") and not EXPORTING:
    S.studio()
    if os.environ.get("CULL"):
        # what Roblox shows: back faces culled
        for m in bpy.data.materials:
            m.use_backface_culling = True
        for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
            try:
                bpy.context.scene.render.engine = e; break
            except Exception:
                continue
    S.shoot("GT2", {
        "front34": ((5.2, -4.4, 1.25), (0.2, 0, 0.55), 55),
        "rear34": ((-5.0, -4.2, 1.35), (-0.3, 0, 0.6), 55),
        "wheel": ((2.45, -2.35, 0.62), (1.32, -0.78, 0.36), 50),
        "tail": ((-3.55, -1.75, 0.98), (-2.22, -0.40, 0.66), 42),
        "tail": ((-3.55, -1.75, 0.98), (-2.22, -0.40, 0.66), 42),
        "mirror": ((1.2, -2.1, 1.25), (0.45, -0.85, 0.92), 45),
        "cockpit": ((-0.22, 0.37, 1.07), (1.2, 0.37, 0.88), 20),
        "cabin": ((-0.30, -0.95, 1.18), (0.30, 0.30, 0.75), 22),
    }, ortho={
        "side": ((0.0, -9.0, 0.64), (0.0, 0.0, 0.64), 5.2),
        "top": ((0.0, 0.0, 9.0), (0.0, 0.0001, 0.0), 5.2),
        "front": ((9.0, 0.0, 0.64), (0.0, 0.0, 0.64), 2.6),
    }, samples=int(os.environ.get("SAMPLES", "24")), size=(1600, 900))
