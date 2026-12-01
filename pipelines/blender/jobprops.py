# Starter-job props (2026-10-19): Trench Cafe barista cups and the street sweeper's kit + litter. Studs (avatar 5 tall),
# bkit axes, every prop modelled at the origin (z = 0 on the surface it stands on), one material group = one MeshPart.
# Groups are prefixed by prop: Cup*, Takeaway*, Paper*, Flyer*, Can*, Broom*, Cart*; the Ref cube recovers the frame.
# run: blender -b --factory-startup --python jobprops.py      (writes out/JobProps.fbx + JobProps.json)
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector
import bkit as K

K.reset()
K.group("Ref", None, 1.0, (1, 0, 1))
K.group("CupChina", None, 4.0, (0.92, 0.9, 0.86), rough=0.15)          # white china cup + saucer
K.group("CupCoffee", None, 4.0, (0.16, 0.08, 0.035), rough=0.1)        # the flat white's surface
K.group("TakeawayPaper", None, 4.0, (0.88, 0.85, 0.78), rough=0.6)
K.group("TakeawayBand", None, 4.0, (0.05, 0.12, 0.085), rough=0.5)     # Trench Cafe green sleeve
K.group("TakeawayLid", None, 4.0, (0.03, 0.03, 0.032), rough=0.4)
K.group("PaperBall", None, 4.0, (0.8, 0.77, 0.7), rough=0.9)
K.group("FlyerSheet", None, 4.0, (0.75, 0.72, 0.6), rough=0.85)
K.group("FlyerInk", None, 4.0, (0.12, 0.1, 0.09), rough=0.85)
K.group("CanBody", "brushed", 1.0, (0.6, 0.1, 0.08), metal=0.8, rough=0.35)
K.group("BroomWood", "oak", 3.0, (0.85, 0.7, 0.5))
K.group("BroomBristle", None, 4.0, (0.09, 0.07, 0.05), rough=0.95)
K.group("BroomMetal", "brushed", 1.0, (0.5, 0.5, 0.52), metal=0.9, rough=0.4)
K.group("CartBody", "paint", 2.0, (0.05, 0.11, 0.075), rough=0.45)     # council green
K.group("CartMetal", "brushed", 2.0, (0.22, 0.22, 0.23), metal=0.85, rough=0.45)
K.group("CartRubber", None, 4.0, (0.02, 0.02, 0.022), rough=0.9)
K.group("CartWood", "oak", 3.0, (0.85, 0.7, 0.5))
K.group("CartBristle", None, 4.0, (0.09, 0.07, 0.05), rough=0.95)
K.group("SignWood", "oak", 3.0, (0.85, 0.7, 0.5))                       # A-frame chalkboard (the "wanted" sign)
K.group("SignSlate", None, 4.0, (0.03, 0.035, 0.033), rough=0.9)
K.group("SignBrass", "brushed", 1.0, (0.75, 0.55, 0.26), metal=1.0, rough=0.3)
# uniforms (R6 Torso space: origin = torso centre, torso 2 wide x 1 deep x 2 tall, front = -Y)
K.group("ApronCloth", "canvas", 1.0, (0.05, 0.12, 0.085), rough=0.85)   # Trench Cafe green canvas
K.group("ApronStrap", "canvas", 0.6, (0.62, 0.52, 0.38), rough=0.8)     # tan webbing
K.group("ApronBrass", "brushed", 1.0, (0.75, 0.55, 0.26), metal=1.0, rough=0.3)
K.group("CapBarista", "canvas", 0.8, (0.05, 0.12, 0.085), rough=0.85)
K.group("VestHiVis", "canvas", 0.8, (0.85, 0.82, 0.04), rough=0.7)     # fluorescent yellow
K.group("VestStripe", "brushed", 0.5, (0.75, 0.76, 0.78), metal=0.6, rough=0.25)   # retro-reflective tape
K.group("CapSweeper", "canvas", 0.8, (0.06, 0.13, 0.09), rough=0.85)
# the cafe radio (1950s tabletop set, origin = bottom centre, front = -Y)
K.group("RadioWood", "walnut", 2.0, (0.75, 0.55, 0.42), rough=0.35)
K.group("RadioCloth", "canvas", 0.25, (0.62, 0.52, 0.38), rough=0.95)
K.group("RadioBrass", "brushed", 1.0, (0.75, 0.55, 0.26), metal=1.0, rough=0.3)
K.group("RadioDial", None, 4.0, (0.95, 0.82, 0.55), emit=(1.0, 0.72, 0.38))
K.group("RadioKnob", None, 4.0, (0.08, 0.05, 0.035), rough=0.3)

K.box("Ref", -0.5, 0.5, -0.5, 0.5, -3.0, -2.0, "ref")

# ---------------------------------------------------------------- cup + saucer (flat white)
K.lathe("CupChina", [(0.0, 0.0), (0.3, 0.0), (0.32, 0.03), (0.3, 0.05), (0.12, 0.05), (0.0, 0.05)], (0, 0, 0), 24, "saucer")
K.lathe("CupChina", [(0.0, 0.05), (0.12, 0.05), (0.18, 0.12), (0.21, 0.3), (0.22, 0.36), (0.2, 0.36), (0.19, 0.3), (0.16, 0.13), (0.0, 0.12)], (0, 0, 0), 24, "cup", caps=False)
K.lathe("CupCoffee", [(0.0, 0.31), (0.195, 0.31), (0.0, 0.312)], (0, 0, 0), 24, "coffee")
K.cyl("CupChina", (0.21, 0, 0.27), (0.31, 0, 0.22), 0.025, 8, "handleTop")
K.cyl("CupChina", (0.31, 0, 0.22), (0.2, 0, 0.14), 0.025, 8, "handleBot")

# ---------------------------------------------------------------- takeaway cup (offset in x so previews don't overlap)
K.lathe("TakeawayPaper", [(0.0, 0.0), (0.14, 0.0), (0.2, 0.55), (0.0, 0.55)], (0, 0, 0), 24, "paperCup")
K.lathe("TakeawayBand", [(0.164, 0.18), (0.186, 0.4), (0.0, 0.4)], (0, 0, 0), 24, "sleeve", caps=False)
K.lathe("TakeawayLid", [(0.0, 0.55), (0.215, 0.55), (0.215, 0.6), (0.17, 0.66), (0.0, 0.66)], (0, 0, 0), 24, "lid")

# ---------------------------------------------------------------- litter: crumpled paper, a flyer, a crushed can
rng = random.Random(7)
bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.24)
for v in bm.verts:
    v.co *= 1 + rng.uniform(-0.28, 0.22)
    v.co.z = v.co.z * 0.85 + 0.2
ob = K._link("paperBall", bm, "PaperBall")
fl = K.box("FlyerSheet", -0.42, 0.42, -0.6, 0.6, 0.0, 0.012, "flyer")
for (x0, x1, y0, y1) in ((-0.33, 0.33, 0.32, 0.5), (-0.33, 0.1, 0.1, 0.18), (-0.33, 0.25, -0.05, 0.02), (-0.33, 0.18, -0.2, -0.13), (-0.33, 0.33, -0.48, -0.3)):
    K.box("FlyerInk", x0, x1, y0, y1, 0.012, 0.016, "print")
can = K.cyl("CanBody", (-0.22, 0, 0.17), (0.22, 0, 0.17), 0.17, 16, "can")
bm2 = bmesh.new(); bm2.from_mesh(can.data)
for v in bm2.verts:                                     # crushed in the middle
    v.co.y *= 1 - 0.45 * max(0, 1 - abs(v.co.x) / 0.15)
    v.co.z = 0.17 + (v.co.z - 0.17) * (1 - 0.35 * max(0, 1 - abs(v.co.x) / 0.18))
bm2.to_mesh(can.data); bm2.free()

# ---------------------------------------------------------------- push broom (held: origin = the hand grip)
L = 4.6
K.cyl("BroomWood", (0, 0, 0.9), (0, 0, 0.9 - L), 0.075, 10, "handle")
K.box("BroomMetal", -0.12, 0.12, -0.12, 0.12, 0.9 - L - 0.05, 0.9 - L + 0.35, "ferrule", bevel=0.02)
K.box("BroomWood", -1.25, 1.25, -0.18, 0.18, 0.9 - L - 0.32, 0.9 - L - 0.02, "head", bevel=0.04)
K.box("BroomBristle", -1.2, 1.2, -0.15, 0.15, 0.9 - L - 0.72, 0.9 - L - 0.32, "bristles", bevel=0.02)

# ---------------------------------------------------------------- council litter cart (two wheels, bin, handle, broom clip)
def CB(g, x0, x1, y0, y1, z0, z1, n="b", bev=0.0):
    return K.box(g, x0, x1, y0, y1, z0, z1, n, bevel=bev)
CB("CartBody", -1.0, 1.0, -0.8, 0.8, 0.9, 3.2, "bin", 0.06)
CB("CartBody", -1.06, 1.06, -0.86, 0.86, 3.2, 3.4, "lid", 0.05)
CB("CartMetal", -1.02, 1.02, -0.82, 0.82, 2.1, 2.25, "band")
CB("CartMetal", -0.9, 0.9, -0.12, 0.12, 0.55, 0.9, "axleBox")
K.cyl("CartMetal", (-1.25, 0, 0.6), (1.25, 0, 0.6), 0.07, 8, "axle")
for x in (-1.2, 1.2):
    sg = 1 if x > 0 else -1
    K.cyl("CartRubber", (x - 0.15, 0, 0.6), (x + 0.15, 0, 0.6), 0.6, 20, "tyre")
    K.cyl("CartMetal", (x + sg * 0.15, 0, 0.6), (x + sg * 0.2, 0, 0.6), 0.3, 12, "hub")
for x in (-0.75, 0.75):
    K.cyl("CartMetal", (x, 0.8, 2.8), (x, 2.0, 3.9), 0.06, 8, "handleBar")
K.cyl("CartWood", (-0.85, 2.0, 3.9), (0.85, 2.0, 3.9), 0.09, 10, "grip")
CB("CartMetal", -0.95, -0.7, 0.8, 0.95, 1.2, 3.0, "clip")
CB("CartMetal", -0.2, 0.2, -1.0, 0.8, 0.0, 0.08, "stand")
K.cyl("CartWood", (-0.82, 0.98, 0.2), (-0.82, 0.98, 4.6), 0.07, 10, "spareHandle")
CB("CartBristle", -1.25, -0.4, 0.82, 1.12, 0.0, 0.4, "spareHead")

# ---------------------------------------------------------------- A-frame chalkboard: two boards leaning together,
# front board faces -Y. 2.0 wide, 3.6 tall at the top hinge.
import math as _m
TILT = _m.radians(13)
HGT = 3.6
for side in (-1, 1):
    # each board: an oak frame around a slate panel, built flat then leaned over the hinge line (y = 0, z = HGT)
    parts = []
    parts.append(K.box("SignWood", -1.0, 1.0, -0.06, 0.06, 0.0, 0.16, "rail"))
    parts.append(K.box("SignWood", -1.0, 1.0, -0.06, 0.06, HGT / _m.cos(TILT) - 0.16, HGT / _m.cos(TILT), "rail"))
    parts.append(K.box("SignWood", -1.0, -0.84, -0.06, 0.06, 0.0, HGT / _m.cos(TILT), "stile"))
    parts.append(K.box("SignWood", 0.84, 1.0, -0.06, 0.06, 0.0, HGT / _m.cos(TILT), "stile"))
    parts.append(K.box("SignSlate", -0.84, 0.84, -0.035, 0.035, 0.16, HGT / _m.cos(TILT) - 0.16, "slate"))
    for ob in parts:
        # lean: rotate about X so the top meets the other board at y = 0
        ob.rotation_euler = (side * TILT, 0, 0)
        ob.location = (0, -side * _m.tan(TILT) * HGT * 0.0 + side * _m.sin(TILT) * HGT / _m.cos(TILT), 0)
K.cyl("SignBrass", (-0.9, 0, HGT - 0.02), (0.9, 0, HGT - 0.02), 0.05, 8, "hinge")
K.point("signFront", 0.0, -_m.sin(TILT) * HGT / _m.cos(TILT) * 0.5, HGT * 0.5, w=1.68, h=HGT / _m.cos(TILT) - 0.32, tilt=_m.degrees(TILT))

# ---------------------------------------------------------------- barista apron: bib, waistband, skirt to mid-thigh
FY = -0.5                                     # the torso's front face
K.box("ApronCloth", -0.7, 0.7, FY - 0.06, FY - 0.02, -0.15, 0.82, "bib", bevel=0.01)
K.box("ApronCloth", -1.02, 1.02, FY - 0.07, FY - 0.02, -0.38, -0.12, "waistFront")
K.box("ApronCloth", -0.95, 0.95, FY - 0.09, FY - 0.03, -1.75, -0.36, "skirt", bevel=0.01)
K.box("ApronCloth", -0.42, 0.12, FY - 0.13, FY - 0.08, -1.05, -0.62, "pocket", bevel=0.01)
K.box("ApronStrap", -0.44, 0.14, FY - 0.135, FY - 0.125, -0.66, -0.62, "pocketHem")
# waist ties round the sides and back, neck strap over the shoulders
K.box("ApronStrap", -1.04, -1.0, -0.52, 0.52, -0.32, -0.2, "tieL"); K.box("ApronStrap", 1.0, 1.04, -0.52, 0.52, -0.32, -0.2, "tieR")
K.box("ApronStrap", -1.0, 1.0, 0.5, 0.54, -0.32, -0.2, "tieBack")
for x in (-0.6, 0.6):
    K.box("ApronStrap", x - 0.06, x + 0.06, FY - 0.05, 0.54, 0.98, 1.02, "neckStrap")
    K.box("ApronBrass", x - 0.07, x + 0.07, FY - 0.08, FY - 0.04, 0.74, 0.86, "buckle")
# barista cap (R6 head: centre 1.5 above the torso centre, 1.2 tall, radius ~0.62)
K.lathe("CapBarista", [(0.0, 2.02), (0.5, 2.0), (0.64, 1.92), (0.66, 1.72), (0.0, 1.72)], (0, 0, 0), 24, "crown")
K.box("CapBarista", -0.42, 0.42, -1.12, -0.5, 1.72, 1.77, "peak", bevel=0.02)

# ---------------------------------------------------------------- sweeper hi-vis tabard (open sides) + stripes, cap
K.box("VestHiVis", -1.04, 1.04, -0.56, -0.5, -0.95, 0.95, "front", bevel=0.01)
K.box("VestHiVis", -1.04, 1.04, 0.5, 0.56, -0.95, 0.95, "back", bevel=0.01)
for x in (-0.75, 0.75):
    K.box("VestHiVis", x - 0.25, x + 0.25, -0.56, 0.56, 0.95, 1.03, "shoulder")
for z in (-0.6, -0.15):
    K.box("VestStripe", -1.05, 1.05, -0.585, -0.555, z - 0.08, z + 0.08, "stripeF")
    K.box("VestStripe", -1.05, 1.05, 0.555, 0.585, z - 0.08, z + 0.08, "stripeB")
for x in (-0.75, 0.75):
    K.box("VestStripe", x - 0.08, x + 0.08, -0.585, -0.555, -0.07, 0.95, "braceF")
    K.box("VestStripe", x - 0.08, x + 0.08, 0.555, 0.585, -0.07, 0.95, "braceB")
K.lathe("CapSweeper", [(0.0, 2.02), (0.5, 2.0), (0.64, 1.92), (0.66, 1.72), (0.0, 1.72)], (0, 0, 0), 24, "crown")
K.box("CapSweeper", -0.42, 0.42, -1.12, -0.5, 1.72, 1.77, "peak", bevel=0.02)

# ---------------------------------------------------------------- cafe radio: 1.7 wide, 1.05 tall, 0.85 deep
RW, RH, RD = 1.7, 1.05, 0.85
K.box("RadioWood", -RW / 2, RW / 2, -RD / 2, RD / 2, 0.05, RH - 0.25, "body", bevel=0.06)
K.prism_xz("RadioWood", [(-RW / 2, RH - 0.27), (RW / 2, RH - 0.27), (RW / 2 - 0.12, RH - 0.05), (-RW / 2 + 0.12, RH - 0.05)], -RD / 2 + 0.02, RD / 2 - 0.02, "top")
K.box("RadioWood", -RW / 2 + 0.05, RW / 2 - 0.05, -RD / 2 + 0.04, RD / 2 - 0.04, 0.0, 0.06, "plinth")
for x in (-RW / 2 + 0.16, RW / 2 - 0.16):
    for y in (-RD / 2 + 0.14, RD / 2 - 0.14):
        K.cyl("RadioKnob", (x, y, 0.0), (x, y, 0.05), 0.06, 10, "foot")
K.box("RadioCloth", -RW / 2 + 0.14, 0.08, -RD / 2 - 0.006, -RD / 2 + 0.02, 0.2, RH - 0.38, "grille")
for x in (-0.55, -0.33):
    K.box("RadioWood", x - 0.025, x + 0.025, -RD / 2 - 0.03, -RD / 2 + 0.01, 0.2, RH - 0.38, "louvre")
K.box("RadioBrass", 0.2, RW / 2 - 0.14, -RD / 2 - 0.02, -RD / 2 + 0.01, 0.42, 0.7, "bezel", bevel=0.01)
K.box("RadioDial", 0.24, RW / 2 - 0.18, -RD / 2 - 0.028, -RD / 2 - 0.02, 0.46, 0.66, "dial")
for x in (0.32, 0.62):
    K.cyl("RadioKnob", (x, -RD / 2 + 0.01, 0.25), (x, -RD / 2 - 0.1, 0.25), 0.075, 14, "knob")
    K.cyl("RadioBrass", (x, -RD / 2 - 0.1, 0.25), (x, -RD / 2 - 0.11, 0.25), 0.05, 14, "knobCap")
for k in range(9):                                   # tuning scale: ticks, every other one taller, and the needle
    x = 0.28 + k * (RW / 2 - 0.22 - 0.28) / 8
    h = 0.07 if k % 2 == 0 else 0.04
    K.box("RadioKnob", x - 0.006, x + 0.006, -RD / 2 - 0.032, -RD / 2 - 0.028, 0.6 - h, 0.6, "tick")
K.box("RadioKnob", 0.22 + 0.006, RW / 2 - 0.2, -RD / 2 - 0.032, -RD / 2 - 0.028, 0.5, 0.507, "scaleLine")
K.box("RadioBrass", 0.47, 0.482, -RD / 2 - 0.036, -RD / 2 - 0.03, 0.47, 0.64, "needle")
K.point("radioSpeaker", -0.3, -RD / 2, 0.5)

objs = K.merge("JobProps")
print("TRIS", K.tri_count(objs))
print("FBX", K.export("JobProps", objs))
if not os.environ.get("SKIP_RENDER"):
    for o in objs:
        o.hide_render = not o.name.startswith("JobProps_Radio")
    K.render("JobProps", {"radio": ((1.6, -3.4, 1.4), (0, 0, 0.5), 45)}, sun=2.0)
