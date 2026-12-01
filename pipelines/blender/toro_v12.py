# Toro V12: mid-engine V12 wedge supercar (Aventador-class proportions): 4.78 m long, 2.03 m wide, 1.14 m tall, 2.70 m wheelbase.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gunlib as G
import carlib as C

PAINT_RGB = (0.80, 0.50, 0.00)  # giallo
G.reset()
G.mat("Paint", PAINT_RGB, metal=0.45, rough=0.22)
G.mat("Glass", (0.03, 0.035, 0.04), metal=0.0, rough=0.04, alpha=0.55)
G.mat("Trim", (0.012, 0.012, 0.013), metal=0.2, rough=0.35)        # gloss black / carbon
G.mat("Under", (0.008, 0.008, 0.008), metal=0.0, rough=0.9)
G.mat("Tire", (0.018, 0.018, 0.018), metal=0.0, rough=0.88)
G.mat("Rim", (0.10, 0.10, 0.11), metal=0.9, rough=0.28)            # dark gunmetal forged
G.mat("RimDark", (0.03, 0.03, 0.03), metal=0.6, rough=0.5)
G.mat("Disc", (0.30, 0.30, 0.31), metal=0.9, rough=0.45)
G.mat("Caliper", (0.02, 0.02, 0.022), metal=0.3, rough=0.4)
G.mat("Chrome", (0.75, 0.75, 0.76), metal=1.0, rough=0.12)
G.mat("LightWhite", (0.95, 0.95, 1.0), metal=0.0, rough=0.2)
G.mat("LightRed", (0.75, 0.02, 0.02), metal=0.0, rough=0.25)
G.mat("Interior", (0.02, 0.02, 0.022), metal=0.0, rough=0.7)

FRONT, REAR = 2.39, -2.38
AXLE_F, AXLE_R = 1.35, -1.35
TOP = [(2.39, 0.40), (2.30, 0.52), (2.10, 0.62), (1.80, 0.70), (1.45, 0.76), (1.10, 0.81), (0.92, 0.84), (0.60, 0.98), (0.38, 1.08),
       (0.20, 1.125), (-0.20, 1.13), (-0.55, 1.11), (-0.85, 1.04), (-1.30, 0.98), (-1.80, 0.95), (-2.15, 0.94), (-2.30, 0.90), (-2.38, 0.78)]
BOT = [(2.39, 0.22), (2.25, 0.14), (2.0, 0.12), (-2.0, 0.12), (-2.30, 0.20), (-2.38, 0.30)]
W = [(2.39, 0.58), (2.30, 0.80), (2.10, 0.93), (1.85, 0.995), (1.35, 1.005), (1.0, 0.985), (0.5, 0.965), (0.0, 0.965), (-0.5, 0.985),
     (-0.95, 1.015), (-1.35, 1.02), (-1.85, 1.005), (-2.20, 0.96), (-2.38, 0.90)]
BELT = [(2.39, 0.38), (2.20, 0.56), (1.80, 0.66), (1.35, 0.72), (0.95, 0.78), (0.4, 0.80), (-0.4, 0.84), (-0.95, 0.88), (-1.6, 0.90), (-2.2, 0.88), (-2.38, 0.76)]
RW = [(1.10, 0.90), (0.95, 0.86), (0.6, 0.74), (0.3, 0.64), (-0.3, 0.62), (-0.85, 0.66), (-1.1, 0.72)]


def smooth(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def cabin_weight(x):
    return smooth(1.18, 0.92, x) if x > 0 else smooth(-1.25, -0.88, x)


def ring(x):
    zb, zt = C.lerp_table(BOT, x), C.lerp_table(TOP, x)
    w, b = C.lerp_table(W, x), C.lerp_table(BELT, x)
    b = min(b, zt - 0.03)
    c = cabin_weight(x)
    rw = C.lerp_table(RW, x)
    hood5 = (0.86 * w, b + (zt - b) * 0.55)
    hood6 = (0.45 * w, zt - 0.008)
    cab5 = (0.90 * w, b + 0.025)
    cab6 = (rw, zt - 0.05)
    p5 = (hood5[0] + (cab5[0] - hood5[0]) * c, hood5[1] + (cab5[1] - hood5[1]) * c)
    p6 = (hood6[0] + (cab6[0] - hood6[0]) * c, hood6[1] + (cab6[1] - hood6[1]) * c)
    return [(0.0, zb), (0.80 * w, zb), (0.985 * w, zb + 0.10), (w, zb + (b - zb) * 0.55), (0.975 * w, b), p5, p6, (0.0, zt)]


def mat_for(x, seg):
    if seg == 0:
        return "Under"
    if seg == 1:
        return "Trim"
    if seg in (2, 3):
        return "Paint"
    if seg == 4:
        return "Glass" if -0.80 < x < 0.62 else "Paint"
    if 0.40 < x < 0.93:
        return "Glass"              # windshield
    if -0.62 < x <= 0.40:
        return "Paint"              # roof
    if -1.00 < x <= -0.62:
        return "Glass"              # rear window
    if -1.92 < x <= -1.00:
        return "Trim"               # louvred engine cover
    return "Paint"


stations = [FRONT - i * 0.06 for i in range(4)] + [FRONT - 0.24 - i * 0.12 for i in range(38)] + [REAR + 0.12 - i * 0.04 for i in range(4)]
stations = sorted(set(round(s, 4) for s in stations if REAR <= s <= FRONT), reverse=True)
body = C.loft("Body", stations, ring, mat_for, ["Paint", "Glass", "Trim", "Under"], subdiv=2, crease_rings=(4,))

# wheel arches: cut the body around each wheel
cutters = []
for ax, r in ((AXLE_F, 0.405), (AXLE_R, 0.42)):
    for side in (1, -1):
        cutters.append(G.cyl(f"arch{ax}{side}", (ax, side * 0.55, 0.34), (ax, side * 1.35, 0.34), r, G._mats["Under"], "Cut", segs=48, bevel=0))
G.boolean_cut(body, cutters)
# wheel wells (dark liners so you can't see into the body)
for ax, r in ((AXLE_F, 0.40), (AXLE_R, 0.415)):
    for side in (1, -1):
        G.cyl(f"well{ax}{side}", (ax, side * 0.62, 0.36), (ax, side * 0.98, 0.36), r, G._mats["Under"], "Under", segs=40, bevel=0)

# wheels (front 255/35 R20, rear 335/30 R21-ish)
for ax, rad, wid, track in ((AXLE_F, 0.335, 0.255, 0.86), (AXLE_R, 0.345, 0.335, 0.85)):
    for side in (1, -1):
        tag = ("F" if ax > 0 else "R") + ("L" if side > 0 else "R")
        C.tire_and_rim(f"Wheel{tag}", (ax, side * track, rad), rad, wid, 0.255, side)

parts = C.split_by_material(body, "Body")
objs = G.merge_groups("ToroV12")
print("TRIS", {o.name: G.tri_count([o]) for o in objs}, "TOTAL", G.tri_count(objs))
C.render_car("ToroV12")
