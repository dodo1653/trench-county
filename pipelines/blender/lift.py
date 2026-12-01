# Halloran Garage two-post car lift (spot A, over the plank-covered pit). bkit axes and frame are garage.py's (X across,
# Y into the lot, street at y < 0, Z up, studs), so the parts drop straight into the garage frame.
# Floor-plate style (no overhead beam: the old I-beam runs over the bay): two red posts on base plates, a diamond-plate
# cover between them over the hydraulic line and the equaliser cables, the power unit on the left post.
# Moving parts are their own groups -> their own MeshParts in Roblox:
#   LiftCarriage  both carriages (slide up the posts)
#   LiftArmFL / FR / RL / RR  the four swing arms with screw pads, modelled ENGAGED (under the car's lift points);
#                 markers "pin_XX" give each arm's vertical pivot, "rest_XX" the direction it folds to when idle
# Markers: "liftCentre" (where the car's centre stands, facing +Y), "travel" (how far the carriages rise).
# run: blender -b --factory-startup --python lift.py      (SKIP_RENDER=1, EXPORT always writes out/Lift.fbx + Lift.json)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bkit as K

K.reset()
K.group("LiftPost", "paint", 2.0, (0.42, 0.012, 0.01), rough=0.3)          # gloss red
K.group("LiftSteel", "brushed", 3.0, (0.18, 0.18, 0.19), metal=0.8)        # plates, cover, bolts, cylinders
K.group("LiftCarriage", "paint", 2.0, (0.42, 0.012, 0.01), rough=0.3)
for a in ("FL", "FR", "RL", "RR"):
    K.group("LiftArm" + a, "paint", 2.0, (0.05, 0.05, 0.055), rough=0.45)
K.group("LiftRubber", None, 4.0, (0.02, 0.02, 0.022), rough=0.9)          # static rubber (door guards, hose)
K.group("LiftUnit", "paint", 2.0, (0.02, 0.02, 0.022), rough=0.4)         # power unit
K.group("LiftDecal", None, 4.0, (0.9, 0.62, 0.05), rough=0.5)             # yellow / black hazard bands
K.group("Ref", None, 1.0, (1, 0, 1))

FF = 0.3                       # garage floor
PX, PY = -13.0, 32.5           # spot A centre (garage 1.3x, 2026-10-21; was -10, 25)
HALF = 9.5                     # post centre offset from the bay axis: room to open a door and step out (was 7.3)
PH = 12.5                      # post height
TRAVEL = 6.0                   # carriage travel


def B(g, x0, x1, y0, y1, z0, z1, n="b", bev=0.0):
    return K.box(g, min(x0, x1), max(x0, x1), min(y0, y1), max(y0, y1), z0, z1, n, bevel=bev)


B("Ref", -0.5, 0.5, -0.5, 0.5, -3.0, -2.0, "ref")

for s in (-1, 1):
    cx = PX + s * HALF
    # base plate with anchor bolts, the post (an open channel facing the bay), a top cap
    B("LiftSteel", cx - 1.3, cx + 1.3, PY - 1.4, PY + 1.4, FF, FF + 0.14, "basePlate", 0.03)
    for bx in (-1.0, 1.0):
        for by in (-1.1, 1.1):
            K.cyl("LiftSteel", (cx + bx, PY + by, FF + 0.14), (cx + bx, PY + by, FF + 0.3), 0.1, 6, "bolt")
    back = cx + s * 0.55
    B("LiftPost", back - 0.15, back + 0.15, PY - 0.75, PY + 0.75, FF + 0.14, FF + PH, "postWeb", 0.02)
    for fy in (-0.75, 0.75):
        B("LiftPost", cx - s * 0.45, back + s * 0.15, PY + fy - 0.12, PY + fy + 0.12, FF + 0.14, FF + PH, "postFlange", 0.02)
    B("LiftPost", cx - 0.75, cx + 0.75, PY - 0.95, PY + 0.95, FF + PH, FF + PH + 0.25, "postCap", 0.03)
    # hazard band at the foot
    B("LiftDecal", cx - 0.62, cx + 0.62, PY - 0.9, PY + 0.9, FF + 0.6, FF + 1.0, "band")
    # the hydraulic cylinder inside the channel
    K.cyl("LiftSteel", (back - s * 0.35, PY, FF + 0.3), (back - s * 0.35, PY, FF + PH - 1.5), 0.22, 12, "cylinder")
    # carriage: a box riding the inner face, with the arm pin bosses
    inner = cx - s * 0.45
    B("LiftCarriage", inner - s * 0.9, inner + s * 0.1, PY - 1.1, PY + 1.1, FF + 0.35, FF + 3.6, "carriage", 0.04)
    for fy in (-1, 1):
        K.cyl("LiftCarriage", (inner - s * 0.55, PY + fy * 0.85, FF + 0.2), (inner - s * 0.55, PY + fy * 0.85, FF + 1.0), 0.32, 12, "pinBoss")
    # rubber door guard on the post's outer face
    B("LiftRubber", cx - 0.62, cx + 0.62, PY + 0.95, PY + 1.15, FF + 3.5, FF + 6.0, "doorGuard")

# diamond-plate cover between the posts (over the hydraulic hose and the equaliser cables), with ramps
B("LiftSteel", PX - HALF + 0.9, PX + HALF - 0.9, PY - 0.75, PY + 0.75, FF, FF + 0.2, "cover")
K.prism_yz("LiftSteel", [(PY - 0.75, FF), (PY - 1.6, FF), (PY - 0.75, FF + 0.2)], PX - HALF + 0.9, PX + HALF - 0.9, "ramp")
K.prism_yz("LiftSteel", [(PY + 0.75, FF), (PY + 0.75, FF + 0.2), (PY + 1.6, FF)], PX - HALF + 0.9, PX + HALF - 0.9, "ramp")
for k in range(int((2 * HALF - 1.8) / 0.6)):
    x = PX - HALF + 1.2 + k * 0.6
    B("LiftSteel", x - 0.08, x + 0.08, PY - 0.6, PY + 0.6, FF + 0.2, FF + 0.24, "tread")

# power unit on the left post: motor, reservoir, hose down the post
ux = PX - HALF - 1.2
B("LiftUnit", ux - 0.45, ux + 0.45, PY - 0.7, PY + 0.7, FF + 4.0, FF + 6.2, "reservoir", 0.05)
K.cyl("LiftUnit", (ux, PY - 0.2, FF + 6.2), (ux, PY - 0.2, FF + 7.3), 0.42, 14, "motor")
B("LiftDecal", ux - 0.47, ux + 0.47, PY - 0.72, PY - 0.5, FF + 5.0, FF + 5.4, "unitBand")
K.cyl("LiftRubber", (ux + 0.45, PY + 0.4, FF + 4.4), (PX - HALF + 0.3, PY + 0.4, FF + 0.4), 0.09, 8, "hose")

# the four swing arms, ENGAGED: from the carriage pin to the car's jacking points
LIFT_Y = 3.4                   # jacking points fore / aft of the bay centre (sills, inside the wheelbase)
LIFT_X = 3.6                   # jacking points either side of the bay axis (under the sills)
AZ = FF + 0.42                 # arm centre height (low profile: slides under the sills)
for s, sx in ((-1, "L"), (1, "R")):
    inner = PX + s * HALF - s * 0.45
    for fy, fl in ((1, "F"), (-1, "R")):
        pin = (inner - s * 0.55, PY + fy * 0.85)
        tip = (PX + s * LIFT_X, PY + fy * LIFT_Y)
        dx, dy = tip[0] - pin[0], tip[1] - pin[1]
        L = math.hypot(dx, dy); ang = math.atan2(dy, dx)
        g = "LiftArm" + fl + sx
        # outer tube + inner telescoping tube, as one bent-free bar rotated into place
        bar = K.box(g, 0.0, L * 0.62, -0.32, 0.32, -0.24, 0.24, "armOuter", bevel=0.03)
        bar2 = K.box(g, L * 0.55, L, -0.24, 0.24, -0.18, 0.18, "armInner", bevel=0.02)
        knuckle = K.cyl(g, (0, 0, -0.32), (0, 0, 0.32), 0.42, 14, "knuckle")
        pad = K.cyl(g, (L, 0, 0.18), (L, 0, 0.42), 0.5, 18, "padScrew")
        rub = K.cyl(g, (L, 0, 0.42), (L, 0, 0.6), 0.56, 18, "pad")
        for ob in (bar, bar2, knuckle, pad, rub):
            ob.rotation_euler = (0, 0, ang)
            ob.location = (pin[0], pin[1], AZ)
        # rest: folded parallel to the bay, pointing away from the centre (front arms toward the door? no: +Y / -Y)
        K.point("pin_" + fl + sx, pin[0], pin[1], AZ, restDir=[0.0, float(fy)], engaged=[dx / L, dy / L])

K.point("liftCentre", PX, PY, FF)
K.point("travel", 0.0, 0.0, TRAVEL)
K.point("lot", 0.0, 0.0, 0.0)

objs = K.merge("Lift")
print("TRIS", K.tri_count(objs))
print("FBX", K.export("Lift", objs))
sys.stdout.flush()
if not os.environ.get("SKIP_RENDER"):
    K.render("Lift", {"lift": ((-26, 6, 9), (-10, 25, 3), 26)}, sun=1.8)
