# Trench Cafe PC station: a plain, realistic desk set (no RGB, no gamer styling).
# One station in its own frame: origin = front-centre of the desk at floor level, +Y toward the monitor
# (the user sits at y < 0), Z up, X to the user's right. Units are studs; sizes match the old station contract
# (desk top 3.16, seat top ~2.2, screen centre ~5.2) so PCSeating / TerminalImmersion keep working.
# Groups starting with "Chair" form the chair (ChairN folder in Roblox); the rest is the desk set.
# run: blender --background --factory-startup --python pc.py      (SKIP_RENDER=1 to skip previews)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix, Vector
import bkit as K

K.reset()
K.group("Wood", "walnut", 6.0, (1.0, 1.0, 1.0))             # solid walnut desk
K.group("Brass", None, 4.0, (0.62, 0.45, 0.22), metal=1.0, rough=0.35)
K.group("Plastic", None, 4.0, (0.018, 0.018, 0.02), rough=0.42)   # monitor bezel, tower, mouse
K.group("Shell", None, 4.0, (0.05, 0.05, 0.055), rough=0.5)        # monitor back, keyboard deck
K.group("Keys", None, 4.0, (0.03, 0.03, 0.032), rough=0.55)
K.group("Alu", "brushed", 1.5, (0.55, 0.56, 0.58), metal=1.0)     # monitor stand
K.group("Cloth", "canvas", 0.6, (0.03, 0.032, 0.035))              # mouse mat
K.group("Ceramic", None, 4.0, (0.78, 0.76, 0.72), rough=0.25)
K.group("Coffee", None, 4.0, (0.06, 0.03, 0.015), rough=0.15)
K.group("Paper", None, 4.0, (0.8, 0.78, 0.7), rough=0.9)
K.group("Cable", None, 4.0, (0.012, 0.012, 0.012), rough=0.6)
K.group("ChairFabric", "canvas", 0.8, (0.06, 0.062, 0.066))       # charcoal woven fabric
K.group("ChairFrame", None, 4.0, (0.02, 0.02, 0.022), rough=0.45)
K.group("ChairMetal", "brushed", 1.5, (0.5, 0.5, 0.52), metal=1.0)


def xf(ob, m):
    ob.matrix_world = m @ ob.matrix_world
    return ob


def rbox(grp, cx, cy, cz, sx, sy, sz, name="rbox", r=0.04, segs=2):
    """Box by centre/size with rounded edges."""
    ob = K.box(grp, cx - sx / 2, cx + sx / 2, cy - sy / 2, cy + sy / 2, cz - sz / 2, cz + sz / 2, name)
    if r > 0:
        m = ob.modifiers.new("bev", "BEVEL"); m.width = r; m.segments = segs; m.limit_method = "ANGLE"
    return ob


def rrect_xy(w, d, r, n=4):
    """Rounded rectangle outline in plan, centred on the origin."""
    pts = []
    for (cx, cy, a0) in ((w / 2 - r, d / 2 - r, 0), (-w / 2 + r, d / 2 - r, 90), (-w / 2 + r, -d / 2 + r, 180), (w / 2 - r, -d / 2 + r, 270)):
        for k in range(n + 1):
            a = math.radians(a0 + 90 * k / n)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def tube(grp, pts, r, name="tube", segs=8):
    for a, b in zip(pts, pts[1:]):
        K.cyl(grp, a, b, r, segs=segs, name=name)
    for p in pts[1:-1]:
        K.sphere(grp, p, r, segs=segs, name=name + "J")


# ================================================================ desk (5.6 x 2.8, top at 3.16)
DW, DD, TOP = 5.6, 2.8, 3.16
rbox("Wood", 0, DD / 2, TOP - 0.08, DW, DD, 0.16, "top", r=0.035)
# apron with a shallow drawer on the right
AP_Z0, AP_Z1 = TOP - 0.52, TOP - 0.16
K.box("Wood", -DW / 2 + 0.2, DW / 2 - 0.2, DD - 0.24, DD - 0.18, AP_Z0, AP_Z1, "apronB")
for sx in (-1, 1):
    K.box("Wood", sx * (DW / 2 - 0.24) - 0.03, sx * (DW / 2 - 0.24) + 0.03, 0.2, DD - 0.2, AP_Z0, AP_Z1, "apronS")
K.box("Wood", -DW / 2 + 0.2, 0.2, 0.18, 0.24, AP_Z0, AP_Z1, "apronF")
K.box("Wood", 1.6, DW / 2 - 0.2, 0.18, 0.24, AP_Z0, AP_Z1, "apronF2")
rbox("Wood", 0.9, 0.19, (AP_Z0 + AP_Z1) / 2, 1.36, 0.06, 0.32, "drawer", r=0.015)
K.lathe("Brass", [(0.0, 0.0), (0.03, 0.0), (0.03, 0.05), (0.06, 0.08), (0.055, 0.11), (0.0, 0.12)], (0, 0, 0), segs=12, name="knob")
xf(bpy.data.objects["knob"], Matrix.Translation((0.9, 0.16, (AP_Z0 + AP_Z1) / 2)) @ Matrix.Rotation(math.radians(90), 4, "X"))
# tapered square legs
for sx in (-1, 1):
    for y in (0.24, DD - 0.24):
        x = sx * (DW / 2 - 0.24)
        top_h, bot_h = 0.11, 0.07
        K.prism_xz("Wood", [(x - bot_h, 0.0), (x + bot_h, 0.0), (x + top_h, TOP - 0.16), (x - top_h, TOP - 0.16)], y - 0.09, y + 0.09, "leg")
        K.box("Brass", x - bot_h - 0.005, x + bot_h + 0.005, y - 0.075, y + 0.075, 0.0, 0.12, "shoe")
# cable grommet at the back
K.lathe("Brass", [(0.12, -0.01), (0.15, -0.01), (0.15, 0.012), (0.12, 0.012)], (0, 0, 0), segs=16, name="grommet")
xf(bpy.data.objects["grommet"], Matrix.Translation((0.0, DD - 0.32, TOP)))

# ================================================================ monitor (thin bezel, ~4.0 x 2.3 panel)
MW, MH, MT = 3.3, 1.9, 0.06
MON_Y, MON_Z, TILT = 2.05, 4.75, math.radians(-5)
mon = Matrix.Translation((0, MON_Y, MON_Z)) @ Matrix.Rotation(TILT, 4, "X")
mons = []
# bezel frame: rounded-rect slab; the screen itself is a Roblox part in front of it
ob = K.prism_xy("Plastic", rrect_xy(MW, MH, 0.05), -MT / 2, MT / 2, "bezel")
xf(ob, Matrix.Rotation(math.radians(90), 4, "X"))          # plan -> facing -y
mons.append(ob)
# back housing: tapered tray
ob = K.prism_xy("Shell", rrect_xy(MW - 0.5, MH - 0.45, 0.12), 0, 0.14, "back")
xf(ob, Matrix.Translation((0, MT / 2, -0.05)) @ Matrix.Rotation(math.radians(-90), 4, "X"))
mons.append(ob)
ob = K.prism_xy("Shell", rrect_xy(0.9, 0.75, 0.1), 0, 0.1, "vesa")
xf(ob, Matrix.Translation((0, MT / 2 + 0.14, -0.15)) @ Matrix.Rotation(math.radians(-90), 4, "X"))
mons.append(ob)
# thin bottom chin line (slightly thicker bezel at the bottom, like real panels)
mons.append(rbox("Plastic", 0, 0.0, -MH / 2 + 0.035, MW - 0.02, MT + 0.01, 0.07, "chin", r=0.012))
for o in mons:
    xf(o, mon)
# stand: tilted aluminium neck + flat base plate
neck_top = mon @ Vector((0, MT / 2 + 0.26, -0.15))
K.box("Alu", -0.17, 0.17, -0.04, 0.04, 0, 1.0, "neck")
neck = bpy.data.objects["neck"]
base_c = Vector((0, MON_Y + 0.38, TOP))
d = neck_top - (base_c + Vector((0, 0.05, 0.05)))
ang = math.atan2(d.y, d.z)
xf(neck, Matrix.Translation(base_c + Vector((0, 0.05, 0.05))) @ Matrix.Rotation(-ang, 4, "X") @ Matrix.Scale(d.length, 4, Vector((0, 0, 1))))
ob = K.prism_xy("Alu", rrect_xy(1.5, 1.0, 0.18), TOP, TOP + 0.05, "base")
xf(ob, Matrix.Translation((0, MON_Y + 0.3, 0)))
K.box("Alu", -0.2, 0.2, MON_Y + 0.28, MON_Y + 0.5, TOP + 0.05, TOP + 0.14, "hinge")
# power LED notch + logo bar on the chin (tiny, unlit)
K.point("screen", 0.0, MON_Y, MON_Z, w=MW - 0.12, h=MH - 0.14, tilt=math.degrees(TILT), front=-MT / 2)

# ================================================================ keyboard (full-size, separate keycaps)
KB_X, KB_Y, KB_W, KB_D = -0.3, 0.8, 2.5, 0.84
K.prism_yz("Shell", [(KB_Y - KB_D / 2, TOP), (KB_Y + KB_D / 2, TOP), (KB_Y + KB_D / 2, TOP + 0.1), (KB_Y - KB_D / 2, TOP + 0.05)], KB_X - KB_W / 2, KB_X + KB_W / 2, "kbdeck", bevel=0.015)
U = (KB_W - 0.12) / 22.5            # key pitch so the full layout fits
cap = U * 0.84
rows = [  # (units per key, gaps marked as negative) per row, top row first
    [1, -1, 1, 1, 1, 1, -0.5, 1, 1, 1, 1, -0.5, 1, 1, 1, 1, -0.25, 1, 1, 1, -0.25, -4],
    [1] * 13 + [2, -0.25, 1, 1, 1, -0.25, 1, 1, 1, 1],
    [1.5] + [1] * 12 + [1.5, -0.25, 1, 1, 1, -0.25, 1, 1, 1, 1],
    [1.75] + [1] * 11 + [2.25, -3.5, 1, 1, 1, 1],
    [2.25] + [1] * 10 + [2.75, -1.25, 1, -1.25, 1, 1, 1, 1],
    [1.25, 1.25, 1.25, 6.25, 1.25, 1.25, 1.25, 1.25, -0.25, 1, 1, 1, -0.25, 2, 1, 1],
]
y_top = KB_Y + KB_D / 2 - 0.08
for ri, row in enumerate(rows):
    y = y_top - ri * U - (0.04 if ri > 0 else 0)
    x = KB_X - KB_W / 2 + 0.06
    z = TOP + 0.05 + (KB_Y + KB_D / 2 - y) / KB_D * -0.05 + 0.1
    for w in row:
        if w > 0:
            rbox("Keys", x + w * U / 2, y, z, w * U - (U - cap), cap, 0.07, "key", r=0.012, segs=1)
        x += abs(w) * U

# ================================================================ mouse + mat
K.prism_xy("Cloth", rrect_xy(1.4, 1.15, 0.08), TOP, TOP + 0.025, "mat")
xf(bpy.data.objects["mat"], Matrix.Translation((1.95, 0.85, 0)))
K.sphere("Plastic", (0, 0, 0), 1.0, segs=20, name="mouse")
m = bpy.data.objects["mouse"]
xf(m, Matrix.Translation((1.95, 0.82, TOP + 0.025)) @ Matrix.Diagonal((0.17, 0.3, 0.11, 1)))
K.box("Keys", 1.947, 1.953, 0.85, 1.1, TOP + 0.03, TOP + 0.14, "mouseSplit")
K.cyl("Keys", (1.95, 1.0, TOP + 0.125), (1.95, 1.0, TOP + 0.145), 0.025, segs=10, name="wheel")
tube("Cable", [(1.95, 1.12, TOP + 0.03), (1.95, 1.5, TOP + 0.02), (1.4, 2.3, TOP + 0.02), (0.15, DD - 0.32, TOP + 0.02), (0.0, DD - 0.32, TOP - 0.3)], 0.022, "mouseCable")
tube("Cable", [(KB_X, KB_Y + KB_D / 2, TOP + 0.05), (KB_X, 1.6, TOP + 0.02), (-0.15, DD - 0.32, TOP + 0.02), (-0.05, DD - 0.32, TOP - 0.3)], 0.022, "kbCable")
tube("Cable", [(0.0, MON_Y + 0.45, TOP + 0.4), (0.0, MON_Y + 0.55, TOP + 0.05), (0.02, DD - 0.32, TOP - 0.3)], 0.028, "monCable")

# ================================================================ tower (plain steel case under the desk, right side)
TX, TY = 2.05, 1.45
rbox("Plastic", TX, TY, 1.0, 0.82, 1.85, 1.95, "tower", r=0.03)
rbox("Shell", TX, TY - 0.935, 1.0, 0.8, 0.04, 1.9, "towerFront", r=0.015)
for k in range(9):
    K.box("Keys", TX - 0.3, TX + 0.3, TY - 0.96, TY - 0.95, 0.35 + k * 0.09, 0.39 + k * 0.09, "vent")
K.cyl("Alu", (TX, TY - 0.96, 1.75), (TX, TY - 0.98, 1.75), 0.055, segs=16, name="power")
K.cyl("Keys", (TX - 0.2, TY - 0.96, 1.6), (TX - 0.2, TY - 0.975, 1.6), 0.03, segs=10, name="usb")
for sx in (-0.3, 0.3):
    for y in (TY - 0.75, TY + 0.75):
        K.cyl("Keys", (TX + sx, y, 0.0), (TX + sx, y, 0.03), 0.06, segs=10, name="foot")
tube("Cable", [(TX, TY + 0.93, 1.3), (TX, TY + 1.2, 0.9), (1.2, DD - 0.1, 0.4), (0.1, DD - 0.3, TOP - 0.55)], 0.03, "towerCable")

# ================================================================ mug, coaster, notepad + pencil
MX, MY = -2.15, 1.0
K.cyl("Wood", (MX, MY, TOP), (MX, MY, TOP + 0.03), 0.3, segs=24, name="coaster")
K.lathe("Ceramic", [(0.0, 0.03), (0.2, 0.03), (0.215, 0.06), (0.22, 0.5), (0.2, 0.5), (0.19, 0.08), (0.0, 0.08)], (MX, MY, TOP), segs=28, name="mug")
K.cyl("Coffee", (MX, MY, TOP + 0.4), (MX, MY, TOP + 0.41), 0.19, segs=24, name="coffee")
handle = [(MX + 0.21 + 0.13 * math.sin(math.radians(a)), MY, TOP + 0.28 + 0.13 * math.cos(math.radians(a))) for a in range(-10, 200, 30)]
tube("Ceramic", handle, 0.03, "handle")
K.prism_xy("Paper", rrect_xy(0.75, 1.0, 0.02), TOP, TOP + 0.04, "pad")
xf(bpy.data.objects["pad"], Matrix.Translation((-2.25, 2.05, 0)) @ Matrix.Rotation(math.radians(-8), 4, "Z"))
K.cyl("Wood", (-2.0, 1.6, TOP + 0.05), (-2.5, 1.95, TOP + 0.05), 0.025, segs=6, name="pencil")

# ================================================================ chair (task chair: charcoal fabric, black frame, brushed base)
CY, SEAT = -1.35, 2.2
rbox("ChairFabric", 0, CY + 0.05, SEAT - 0.16, 2.0, 1.95, 0.32, "seat", r=0.12, segs=3)
rbox("ChairFrame", 0, CY + 0.05, SEAT - 0.38, 1.8, 1.7, 0.14, "seatPan", r=0.04)
# curved backrest: an arc in plan, extruded up, then reclined
arc = []
for k in range(13):
    t = -1 + 2 * k / 12
    arc.append((t * 0.95, -0.16 * (1 - t * t)))
inner = [(x, y + 0.26) for x, y in reversed(arc)]
back = K.prism_xy("ChairFabric", arc + inner, 0, 2.1, "back", bevel=0.08)
back_m = Matrix.Translation((0, CY - 1.0, SEAT + 0.35)) @ Matrix.Rotation(math.radians(10), 4, "X")
xf(back, back_m)
shell = K.prism_xy("ChairFrame", [(x * 0.97, y - 0.1) for x, y in arc] + [(x * 0.97, y + 0.02) for x, y in reversed(arc)], 0.1, 2.0, "backShell", bevel=0.03)
xf(shell, back_m)
# spine from under the seat up the back
tube("ChairFrame", [(0, CY + 0.2, SEAT - 0.45), (0, CY - 1.0, SEAT - 0.45), (0, CY - 1.3, SEAT + 0.05), (0, CY - 1.46, SEAT + 0.95)], 0.07, "spine")
# armrests
for sx in (-1, 1):
    x = sx * 1.08
    tube("ChairFrame", [(x * 0.8, CY + 0.2, SEAT - 0.42), (x, CY + 0.2, SEAT - 0.38), (x, CY - 0.05, SEAT + 0.55)], 0.05, "armPost")
    rbox("ChairFrame", x, CY + 0.05, SEAT + 0.62, 0.3, 1.15, 0.12, "armPad", r=0.05)
# gas lift + 5-star base with casters
K.cyl("ChairMetal", (0, CY, 0.5), (0, CY, SEAT - 0.45), 0.09, segs=16, name="lift")
K.cyl("ChairFrame", (0, CY, 0.45), (0, CY, 1.05), 0.15, segs=16, name="liftShroud")
K.cyl("ChairMetal", (0, CY, 0.38), (0, CY, 0.56), 0.22, segs=20, name="hub")
for k in range(5):
    a = math.radians(k * 72 + 18)
    dx, dy = math.sin(a), math.cos(a)
    tip = (dx * 1.05, CY + dy * 1.05)
    K.prism_xz("ChairMetal", [(0.1, 0.36), (1.0, 0.27), (1.05, 0.33), (1.0, 0.4), (0.1, 0.56)], -0.07, 0.07, "leg%d" % k, bevel=0.02)
    xf(bpy.data.objects["leg%d" % k], Matrix.Translation((0, CY, 0)) @ Matrix.Rotation(-a + math.pi / 2, 4, "Z"))
    K.cyl("ChairFrame", (tip[0], tip[1], 0.24), (tip[0], tip[1], 0.3), 0.06, segs=10, name="stem")
    K.cyl("ChairFrame", (tip[0] - dy * 0.1, tip[1] + dx * 0.1, 0.12), (tip[0] + dy * 0.1, tip[1] - dx * 0.1, 0.12), 0.12, segs=14, name="caster")

K.point("seat", 0.0, CY, SEAT)
K.point("interact", 0.0, -0.6, TOP)

objs = K.merge("PC")
print("TRIS", K.tri_count(objs))
print("FBX", K.export("PC", objs))
sys.stdout.flush()
if not os.environ.get("SKIP_RENDER"):
    K.render("PC", {
        "user": ((-2.5, -6.5, 6.2), (0.3, 1.2, 3.6), 32),
        "side": ((7.5, -3.0, 5.0), (0, 0.5, 2.8), 30),
        "back": ((3.5, 6.0, 6.0), (0, 1.0, 3.5), 30),
    }, sun=2.2, world_strength=0.9)
