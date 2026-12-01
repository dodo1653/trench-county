# Trench Cafe: a small single-storey brick corner cafe (1930s shopfront), Trench County's trading spot.
# Studs, X across the front (street side at y < 0), Y into the lot, Z up. Ground z = 0, finished floor z = 1.0.
# run: blender --background --factory-startup --python cafe.py     (SKIP_RENDER=1 to skip previews)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bkit as K

K.reset()
GREEN = (0.055, 0.12, 0.085)        # deep shopfront green (linear tint)
CREAM = (0.78, 0.74, 0.64)
K.group("Brick", "brick", 4.0)
K.group("Stone", "stone", 4.0)
K.group("Joinery", "paint", 2.0, GREEN)               # shopfront, wainscot, counter panels, doors
K.group("Sash", "paint", 2.0, CREAM)                  # side sash windows
K.group("Glass", None, 4.0, (0.05, 0.06, 0.065), rough=0.05, alpha=0.35)
K.group("Iron", "brushed", 4.0, (0.035, 0.035, 0.038), metal=0.6, rough=0.55)
K.group("Brass", "brushed", 4.0, (0.75, 0.55, 0.26), metal=1.0, rough=0.3)
K.group("Chrome", "brushed", 2.0, (0.8, 0.8, 0.82), metal=1.0, rough=0.2)
K.group("Canvas", "canvas", 2.0, (0.07, 0.16, 0.11))
K.group("Felt", "felt", 8.0)
K.group("Oak", "oak", 8.0)
K.group("Beam", "oak", 8.0, (0.45, 0.36, 0.3))
K.group("Plaster", "plaster", 8.0)
K.group("Marble", "marble", 4.0)
K.group("Board", None, 4.0, (0.02, 0.022, 0.022), rough=0.85)
K.group("Clay", "stone", 4.0, (0.85, 0.45, 0.3))
K.group("Pastry", "stone", 1.0, (1.0, 0.62, 0.3))

X0, X1, Y0, Y1, T = -22.0, 22.0, 0.0, 34.0, 1.2
FF, CEIL, PTOP = 1.0, 14.6, 19.0
IX0, IX1, IY0, IY1 = X0 + T, X1 - T, Y0 + T, Y1 - T        # interior faces
EX0, EX1 = 2.8, 10.2                                         # entrance opening (recessed)
REC = 4.0                                                    # recess depth (door line at y = REC)

# ======================================================== brick shell
K.box("Brick", X0, -18.6, Y0, T, 0, PTOP, "pierL")
K.box("Brick", 18.6, X1, Y0, T, 0, PTOP, "pierR")
K.box("Brick", -18.6, 18.6, 0.6, T, 12.6, 16.2, "frontHead")       # behind the fascia, parapet above
K.box("Brick", -18.6, 18.6, 0, T, 16.2, PTOP, "frontParapet")
wl = K.box("Brick", X0, X0 + T, T, Y1, 0, PTOP, "wallL")
side_wins = [(9.5, 13.5), (20.5, 24.5)]
K.cut(wl, [K.cutter(X0 - 1, X0 + T + 1, a, b, 5.4, 12.0) for a, b in side_wins])
K.box("Brick", X1 - T, X1, T, Y1, 0, PTOP, "wallR")
wb = K.box("Brick", X0 + T, X1 - T, Y1 - T, Y1, 0, PTOP, "wallB")
K.cut(wb, [K.cutter(14.0, 18.0, Y1 - T - 1, Y1 + 1, FF, 9.6), K.cutter(-6.0, -2.0, Y1 - T - 1, Y1 + 1, 6.0, 10.5)])
K.collider(X0, -18.6, Y0, T, 0, PTOP, "pierL"); K.collider(18.6, X1, Y0, T, 0, PTOP, "pierR")
K.collider(X0, X0 + T, Y0, Y1, 0, PTOP, "wallL"); K.collider(X1 - T, X1, Y0, Y1, 0, PTOP, "wallR")
K.collider(X0, 14.0, Y1 - T, Y1, 0, PTOP, "wallB1"); K.collider(18.0, X1, Y1 - T, Y1, 0, PTOP, "wallB2"); K.collider(14.0, 18.0, Y1 - T, Y1, 9.6, PTOP, "wallB3")
K.collider(-18.6, 18.6, 0, T, 12.6, PTOP, "frontHead")

# stone: plinth band, pier bases + capitals, coping, sills and lintels
for (a, b, c, d) in ((X0 - 0.2, -18.6, -0.2, T), (18.6, X1 + 0.2, -0.2, T), (X0 - 0.2, X0 + 0.2, T, Y1 - 0.2), (X1 - 0.2, X1 + 0.2, T, Y1 - 0.2), (X0 - 0.2, X1 + 0.2, Y1 - 0.2, Y1 + 0.2)):
    K.box("Stone", a, b, c, d, 0, 1.6, "plinth", bevel=0.05)
for x0, x1 in ((X0 - 0.25, -18.45), (18.45, X1 + 0.25)):
    K.box("Stone", x0, x1, -0.35, 0.3, 0, 2.6, "pierBase", bevel=0.06)
    K.box("Stone", x0, x1, -0.5, 0.3, 15.4, 16.4, "pierCap", bevel=0.06)
    K.box("Stone", x0 + 0.15, x1 - 0.15, -0.3, 0.2, 16.4, 16.6, "pierCapStep", bevel=0.03)
for (a, b, c, d) in ((X0 - 0.25, X1 + 0.25, -0.25, T + 0.15), (X0 - 0.25, X0 + T + 0.15, T + 0.15, Y1 - T - 0.15), (X1 - T - 0.15, X1 + 0.25, T + 0.15, Y1 - T - 0.15), (X0 - 0.25, X1 + 0.25, Y1 - T - 0.15, Y1 + 0.25)):
    K.box("Stone", a, b, c, d, PTOP, PTOP + 0.5, "coping", bevel=0.05)
for a, b in side_wins:
    K.box("Stone", X0 - 0.35, X0 + 0.3, a - 0.3, b + 0.3, 5.0, 5.4, "sill", bevel=0.04)
    K.box("Stone", X0 - 0.06, X0 + 0.25, a - 0.4, b + 0.4, 12.0, 12.8, "lintel", bevel=0.03)
K.box("Stone", -6.3, -1.7, Y1 - 0.3, Y1 + 0.35, 5.6, 6.0, "sillB", bevel=0.04)
K.box("Stone", -6.4, -1.6, Y1 - 0.25, Y1 + 0.06, 10.5, 11.3, "lintelB", bevel=0.03)
K.box("Stone", 13.6, 18.4, Y1 - 0.25, Y1 + 0.06, 9.6, 10.4, "lintelDoor", bevel=0.03)
K.box("Stone", 13.6, 18.4, Y1, Y1 + 1.4, 0, 0.5, "backStep", bevel=0.04)
K.box("Stone", EX0 - 0.4, EX1 + 0.4, -1.8, -0.4, 0, 0.5, "frontStep", bevel=0.04)

# ======================================================== shopfront joinery (green)
def stallriser(x0, x1):
    K.box("Joinery", x0, x1, -0.25, 0.6, 1.0, 3.2, "stall")
    n = max(1, round((x1 - x0) / 4.2))
    w = (x1 - x0) / n
    for i in range(n):
        a = x0 + i * w + 0.35
        K.box("Joinery", a, a + w - 0.7, -0.38, -0.25, 1.45, 2.75, "stallPanel", bevel=0.04)
    K.box("Joinery", x0 - 0.1, x1 + 0.1, -0.65, 0.6, 3.2, 3.5, "sill", bevel=0.05)
    K.box("Joinery", x0, x1, -0.32, 0.6, 1.0, 1.25, "kick")
stallriser(-18.0, EX0 - 0.4)
stallriser(EX1 + 0.4, 18.0)
# pilasters with capitals and bases
for x0, x1 in ((-18.6, -18.0), (EX0 - 0.4, EX0 + 0.2), (EX1 - 0.2, EX1 + 0.4), (18.0, 18.6)):
    K.box("Joinery", x0, x1, -0.5, 0.6, 1.0, 12.5, "pilaster", bevel=0.04)
    K.box("Joinery", x0 - 0.12, x1 + 0.12, -0.62, 0.6, 11.6, 12.5, "pilasterCap", bevel=0.04)
    K.box("Joinery", x0 - 0.1, x1 + 0.1, -0.6, 0.6, 1.0, 1.6, "pilasterBase", bevel=0.03)
# glazing: display windows + transoms, with glazing bars
def glazing(x0, x1, mull):
    K.box("Glass", x0, x1, 0.12, 0.2, 3.5, 10.8, "pane")
    K.box("Glass", x0, x1, 0.12, 0.2, 11.2, 12.4, "transom")
    for i in range(1, mull):
        x = x0 + (x1 - x0) * i / mull
        K.box("Joinery", x - 0.13, x + 0.13, -0.12, 0.42, 3.5, 10.8, "mullion")
    nt = max(2, round((x1 - x0) / 1.9))
    for i in range(1, nt):
        x = x0 + (x1 - x0) * i / nt
        K.box("Joinery", x - 0.06, x + 0.06, 0.0, 0.32, 11.2, 12.4, "transomBar")
    K.box("Joinery", x0, x1, -0.12, 0.42, 3.5, 3.72, "bead")
glazing(-18.0, EX0 - 0.4, 4)
glazing(EX1 + 0.4, 18.0, 2)
K.box("Glass", EX0 + 0.2, EX1 - 0.2, 0.12, 0.2, 11.2, 12.4, "doorTransom")
for i in range(1, 4):
    x = EX0 + 0.2 + (EX1 - EX0 - 0.4) * i / 4
    K.box("Joinery", x - 0.06, x + 0.06, 0.0, 0.32, 11.2, 12.4, "transomBar")
K.box("Joinery", -18.6, 18.6, -0.2, 0.55, 10.8, 11.2, "transomRail")
K.box("Joinery", -18.6, 18.6, -0.25, 0.55, 12.4, 12.65, "headRail")
K.collider(-18.6, EX0 - 0.4, -0.3, 0.6, 0, 12.6, "shopL"); K.collider(EX1 + 0.4, 18.6, -0.3, 0.6, 0, 12.6, "shopR")
# recessed entrance: glazed returns, soffit, door frame, doors pinned open
for xr, s in ((EX0 - 0.2, 1), (EX1 + 0.2, -1)):
    K.box("Joinery", xr - 0.2, xr + 0.2, 0.6, REC, 1.0, 3.2, "returnStall")
    K.box("Glass", xr - 0.05, xr + 0.05, 0.6, REC, 3.2, 10.8, "returnGlass")
    K.box("Joinery", xr - 0.18, xr + 0.18, REC - 0.3, REC, 1.0, 10.8, "returnPost")
    K.collider(xr - 0.25, xr + 0.25, 0.6, REC, 0, 10.8, "return")
K.box("Joinery", EX0 - 0.4, EX1 + 0.4, 0.6, REC + 0.2, 10.8, 11.2, "soffit")
K.box("Joinery", EX0, EX0 + 0.35, REC, REC + 0.4, FF, 10.8, "jambL"); K.box("Joinery", EX1 - 0.35, EX1, REC, REC + 0.4, FF, 10.8, "jambR")
K.box("Joinery", EX0, EX1, REC, REC + 0.4, 10.5, 10.8, "doorHead")
def door_leaf(xh, yh, sgn):
    # pinned open: the leaf lies along +Y, hinged at (xh, yh)
    x0, x1 = (xh, xh + 0.22) if sgn > 0 else (xh - 0.22, xh)
    y0, y1 = yh, yh + 3.4
    K.box("Joinery", x0, x1, y0, y0 + 0.4, FF, 10.4, "stile"); K.box("Joinery", x0, x1, y1 - 0.4, y1, FF, 10.4, "stile")
    K.box("Joinery", x0, x1, y0, y1, FF, 4.2, "kickPanel"); K.box("Joinery", x0, x1, y0, y1, 9.9, 10.4, "topRail")
    K.box("Glass", x0 + 0.06, x1 - 0.06, y0 + 0.4, y1 - 0.4, 4.2, 9.9, "doorGlass")
    K.box("Brass", x0 - 0.1, x1 + 0.1, y1 - 0.9, y1 - 0.75, 5.2, 6.8, "pull")
door_leaf(EX0 + 0.35, REC + 0.2, 1)
door_leaf(EX1 - 0.35, REC + 0.2, -1)
# fascia + cornice
K.box("Joinery", -19.0, 19.0, -0.6, 0.3, 12.65, 15.2, "fascia")
K.box("Joinery", -19.1, 19.1, -0.78, 0.3, 12.55, 12.8, "fasciaBead", bevel=0.04)
K.box("Joinery", -19.1, 19.1, -0.78, 0.3, 15.0, 15.3, "fasciaTop", bevel=0.04)
K.prism_yz("Joinery", [(0.3, 15.3), (-0.95, 15.3), (-0.95, 15.55), (-1.35, 15.75), (-1.35, 16.2), (0.3, 16.2)], -19.2, 19.2, "cornice")
K.box("Stone", -19.3, 19.3, -1.45, 0.3, 16.2, 16.45, "corniceCap", bevel=0.04)
K.point("fasciaSign", 0.0, -0.62, 13.92, w=34.0, h=2.2)                 # sign text face (street side)

# canvas awning on iron arms (over both display windows, continuous)
K.prism_yz("Canvas", [(0.15, 12.45), (-5.2, 9.85), (-5.2, 9.7), (0.15, 12.3)], -18.2, 18.2, "awning")
K.box("Canvas", -18.2, 18.2, -5.28, -5.16, 8.8, 9.85, "valance")
K.box("Joinery", -18.3, 18.3, -0.2, 0.25, 12.2, 12.6, "awningBox")
for x in (-17.6, -9.0, -0.2, EX1 + 2.0, 17.6):
    K.cyl("Iron", (x, 0.05, 10.3), (x, -5.0, 9.85), 0.07, 8, "arm")
    K.cyl("Iron", (x, 0.05, 10.3), (x, 0.4, 10.3), 0.16, 10, "armShoe")
for xx in (-18.2, 18.2):
    K.prism_xz("Canvas", [(xx - 0.06, 12.45), (xx - 0.06, 9.8), (xx + 0.06, 9.8), (xx + 0.06, 12.45)], -5.2, 0.15, "cheek") if False else None

# pier lanterns
def lantern(x):
    K.box("Iron", x - 0.12, x + 0.12, -0.9, 0.0, 11.8, 12.05, "lanternArm")
    K.box("Iron", x - 0.55, x + 0.55, -1.55, -0.45, 10.2, 10.35, "lanternBase", bevel=0.03)
    K.box("Glass", x - 0.45, x + 0.45, -1.45, -0.55, 10.35, 11.55, "lanternGlass")
    for dx in (-0.48, 0.48):
        for dy in (-1.48, -0.52):
            K.box("Iron", x + dx - 0.04, x + dx + 0.04, dy - 0.04, dy + 0.04, 10.35, 11.55, "lanternPost")
    K.prism_xy("Iron", [(x - 0.6, -1.6), (x + 0.6, -1.6), (x + 0.6, -0.4), (x - 0.6, -0.4)], 11.55, 11.7, "lanternRoof")
    K.cyl("Iron", (x, -1.0, 11.7), (x, -1.0, 12.1), 0.35, 8, "lanternCap", r1=0.05)
    K.add_to("lanterns", x, -1.0, 10.95)
lantern(-20.3); lantern(20.3)

# hanging blade sign (coffee cup relief) on the right pier
K.box("Iron", 20.15, 20.45, -3.6, 0.0, 15.0, 15.2, "bladeArm")
K.cyl("Iron", (20.3, -0.2, 15.1), (20.3, -2.4, 14.4), 0.05, 6, "bladeStay")
K.cyl("Joinery", (20.15, -2.0, 13.35), (20.45, -2.0, 13.35), 1.35, 32, "bladeDisc")
K.cyl("Brass", (20.12, -2.0, 13.35), (20.48, -2.0, 13.35), 1.42, 32, "bladeRing")
for x0, x1 in ((20.45, 20.55), (20.05, 20.15)):
    K.prism_yz("Brass", [(-2.55, 12.75), (-1.45, 12.75), (-1.35, 13.9), (-2.65, 13.9)], x0, x1, "cup")
    K.prism_yz("Brass", [(-1.4, 13.05), (-1.05, 13.15), (-1.0, 13.55), (-1.38, 13.65), (-1.38, 13.48), (-1.15, 13.43), (-1.18, 13.25), (-1.4, 13.2)], x0, x1, "handle")
    K.prism_yz("Brass", [(-2.85, 12.6), (-1.15, 12.6), (-1.15, 12.7), (-2.85, 12.7)], x0, x1, "saucer")
for yy in (-2.5, -1.5):
    K.cyl("Iron", (20.3, yy, 15.0), (20.3, yy, 14.65), 0.03, 6, "chain")

# side sash windows (left wall): frames, meeting rails, glazing bars, glass
for a, b in side_wins:
    xo, xi = X0 - 0.02, X0 + 0.5
    K.box("Sash", xo, xi, a, a + 0.32, 5.4, 12.0, "jamb"); K.box("Sash", xo, xi, b - 0.32, b, 5.4, 12.0, "jamb")
    K.box("Sash", xo, xi, a, b, 11.7, 12.0, "head"); K.box("Sash", xo - 0.05, xi, a, b, 5.4, 5.75, "sashSill")
    K.box("Sash", xo + 0.1, xo + 0.3, a, b, 8.6, 8.85, "meeting")
    for z0, z1 in ((5.75, 8.6), (8.85, 11.7)):
        K.box("Glass", xo + 0.16, xo + 0.22, a + 0.32, b - 0.32, z0, z1, "sashGlass")
        K.box("Sash", xo + 0.12, xo + 0.27, (a + b) / 2 - 0.05, (a + b) / 2 + 0.05, z0, z1, "bar")
        K.box("Sash", xo + 0.12, xo + 0.27, a + 0.32, b - 0.32, (z0 + z1) / 2 - 0.05, (z0 + z1) / 2 + 0.05, "bar")
# back window + back door
K.box("Sash", -6.0, -2.0, Y1 - 0.5, Y1 + 0.02, 6.0, 6.3, "bSill"); K.box("Sash", -6.0, -2.0, Y1 - 0.5, Y1 + 0.02, 10.2, 10.5, "bHead")
K.box("Sash", -6.0, -5.7, Y1 - 0.5, Y1 + 0.02, 6.0, 10.5, "bJamb"); K.box("Sash", -2.3, -2.0, Y1 - 0.5, Y1 + 0.02, 6.0, 10.5, "bJamb")
K.box("Glass", -5.7, -2.3, Y1 - 0.3, Y1 - 0.24, 6.3, 10.2, "bGlass")
K.box("Joinery", 14.0, 18.0, Y1 - 0.45, Y1 - 0.3, FF, 9.6, "backDoor")
for z in (2.0, 5.6):
    K.box("Joinery", 14.5, 17.5, Y1 - 0.3, Y1 - 0.2, z, z + 2.8, "backDoorPanel", bevel=0.03)
K.box("Brass", 17.2, 17.5, Y1 - 0.2, Y1 - 0.05, 4.9, 5.2, "knob")

# cast-iron downpipes with hoppers
for x, sgn in ((X0 - 0.25, -1), (X1 + 0.25, 1)):
    K.cyl("Iron", (x, 1.6, 0.4), (x, 1.6, PTOP - 1.2), 0.2, 12, "downpipe")
    K.box("Iron", x - 0.35, x + 0.35, 1.25, 1.95, PTOP - 1.6, PTOP - 0.6, "hopper", bevel=0.05)
    for z in (4, 9, 14):
        K.box("Iron", x - 0.26, x + 0.26, 1.34, 1.86, z, z + 0.2, "pipeClip")

# roof deck, chimney, rooftop unit
K.box("Felt", IX0, IX1, IY0, IY1, 16.2, 16.4, "deck")
K.box("Brick", -19.5, -15.8, 27.6, 31.2, 16.4, 24.0, "chimney")
K.box("Stone", -19.8, -15.5, 27.3, 31.5, 24.0, 24.55, "chimneyCap", bevel=0.05)
for x in (-18.6, -16.7):
    K.lathe("Clay", [(0.42, 0), (0.42, 0.2), (0.34, 0.35), (0.3, 1.1), (0.38, 1.3), (0.38, 1.45), (0.3, 1.45)], (x, 29.4, 24.55), 16, "pot")
K.box("Iron", 6.0, 11.0, 22.0, 26.0, 16.4, 16.7, "acBase")
K.box("Chrome", 6.2, 10.8, 22.2, 25.8, 16.7, 19.2, "acUnit", bevel=0.06)
K.cyl("Iron", (8.5, 24.0, 19.2), (8.5, 24.0, 19.3), 1.5, 24, "acFan")

# ======================================================== interior
K.box("Oak", IX0, EX0, IY0, IY1, 0.6, FF, "floor1")
K.box("Oak", EX0, EX1, REC + 0.4, IY1, 0.6, FF, "floor2")
K.box("Oak", EX1, IX1, IY0, IY1, 0.6, FF, "floor3")
K.box("Stone", EX0 - 0.2, EX1 + 0.2, -0.4, REC + 0.4, 0.0, FF, "recessFloor")
K.collider(X0, X1, -0.4, Y1, 0, FF, "floor")
K.box("Plaster", IX0, IX1, IY0, IY1, CEIL, CEIL + 0.3, "ceiling")
for y in (8.5, 17.0, 25.5):
    K.box("Beam", IX0, IX1, y - 0.55, y + 0.55, CEIL - 1.0, CEIL, "beam", bevel=0.06)
# wainscot: boarded panels + dado rail + skirting on side and back walls
def wainscot_run(axis, fixed, a, b, inward):
    t0, t1 = (fixed, fixed + 0.18 * inward) if inward > 0 else (fixed + 0.18 * inward, fixed)
    def B(lo, hi, z0, z1, depth=0.0, nm="wains", bev=0.0):
        d0, d1 = (t0, t1 + depth * inward) if inward > 0 else (t0 + depth * inward, t1)
        if axis == "x":
            K.box("Joinery", min(d0, d1), max(d0, d1), lo, hi, z0, z1, nm, bevel=bev)
        else:
            K.box("Joinery", lo, hi, min(d0, d1), max(d0, d1), z0, z1, nm, bevel=bev)
    B(a, b, FF, 5.0)
    B(a, b, FF, FF + 0.5, 0.06, "skirting")
    B(a, b, 4.95, 5.25, 0.12, "dado", 0.03)
    n = max(1, round((b - a) / 3.0))
    w = (b - a) / n
    for i in range(n):
        B(a + i * w + 0.3, a + (i + 1) * w - 0.3, FF + 0.9, 4.6, 0.05, "panel", 0.03)
wainscot_run("x", IX0, IY0 + 0.2, IY1 - 0.2, 1)
wainscot_run("x", IX1, IY0 + 0.2, IY1 - 0.2, -1)
wainscot_run("y", IY1, IX0 + 0.2, 13.8, -1)
# counter: panelled front, marble top, kick plate
CX0, CX1, CY0, CY1 = 5.5, 17.5, 21.5, 24.0
K.box("Joinery", CX0, CX1, CY0, CY1, FF, 4.3, "counter")
for i in range(4):
    a = CX0 + 0.35 + i * (CX1 - CX0) / 4
    K.box("Joinery", a, a + (CX1 - CX0) / 4 - 0.7, CY0 - 0.1, CY0, FF + 0.8, 3.8, "counterPanel", bevel=0.04)
K.box("Iron", CX0, CX1, CY0 + 0.15, CY0 + 0.3, FF, FF + 0.35, "counterKick")
K.box("Marble", CX0 - 0.25, CX1 + 0.25, CY0 - 0.3, CY1 + 0.2, 4.3, 4.6, "counterTop", bevel=0.04)
K.collider(CX0 - 0.25, CX1 + 0.25, CY0 - 0.3, CY1 + 0.2, 0, 4.6, "counter")
# espresso machine (two-group lever-style body, chrome)
K.box("Chrome", 7.2, 10.4, 22.4, 23.9, 4.6, 6.6, "espresso", bevel=0.12)
K.box("Iron", 7.4, 10.2, 22.2, 22.45, 4.6, 4.9, "dripTray")
K.box("Chrome", 7.3, 10.3, 22.3, 22.5, 4.75, 4.82, "dripGrid")
for x in (8.1, 9.5):
    K.cyl("Chrome", (x, 22.4, 5.7), (x, 22.05, 5.7), 0.28, 16, "group")
    K.cyl("Iron", (x, 22.0, 5.55), (x, 21.3, 5.45), 0.07, 8, "portafilterHandle")
    K.cyl("Chrome", (x, 22.05, 5.55), (x, 22.05, 5.35), 0.3, 16, "portafilter")
K.box("Chrome", 7.3, 10.3, 22.5, 23.8, 6.6, 6.75, "cupRail")
for x in (7.6, 8.0, 8.4, 9.2, 9.6):
    K.lathe("Plaster", [(0.0, 0), (0.18, 0.0), (0.22, 0.3), (0.2, 0.32), (0.0, 0.32)], (x, 23.2, 6.75), 12, "cup")
K.cyl("Chrome", (10.4, 23.0, 5.8), (10.9, 23.0, 5.6), 0.05, 6, "steamWand")
K.lathe("Chrome", [(0.35, 0), (0.35, 1.1), (0.25, 1.3), (0.2, 1.35), (0.0, 1.35)], (11.3, 23.0, 4.6), 16, "grinder")
K.lathe("Glass", [(0.22, 0), (0.42, 0.6), (0.42, 1.0), (0.0, 1.05)], (11.3, 23.0, 5.95), 16, "hopper")
# pastry case
K.box("Joinery", 13.0, 17.0, 21.6, 23.8, 4.6, 4.9, "caseBase")
K.box("Glass", 13.05, 16.95, 21.65, 23.75, 4.9, 6.5, "caseGlass")
K.box("Brass", 13.0, 17.0, 21.6, 23.8, 6.5, 6.6, "caseTop")
K.box("Glass", 13.1, 16.9, 21.8, 23.6, 5.7, 5.76, "caseShelf")
for i, (x, y, z) in enumerate(((13.7, 22.4, 4.9), (14.6, 22.5, 4.9), (15.6, 22.3, 4.9), (16.3, 22.8, 4.9), (13.9, 22.6, 5.76), (15.0, 22.4, 5.76), (16.1, 22.6, 5.76))):
    K.lathe("Pastry", [(0.0, 0), (0.32, 0.02), (0.36, 0.14), (0.28, 0.32), (0.0, 0.38)], (x, y, z), 12, "pastry")
K.box("Iron", 11.9, 12.9, 22.3, 23.3, 4.6, 5.4, "register", bevel=0.05)
# back bar: cabinets, marble top, open shelves on brackets, menu board
K.box("Joinery", 4.0, IX1, IY1 - 1.8, IY1, FF, 4.2, "backCab")
for i in range(5):
    a = 4.0 + 0.3 + i * (IX1 - 4.0) / 5
    K.box("Joinery", a, a + (IX1 - 4.0) / 5 - 0.6, IY1 - 1.9, IY1 - 1.8, FF + 0.5, 3.8, "cabDoor", bevel=0.03)
K.box("Marble", 3.9, IX1, IY1 - 2.05, IY1, 4.2, 4.45, "backTop", bevel=0.03)
for z in (7.2, 9.6):
    K.box("Oak", 4.6, IX1 - 0.4, IY1 - 1.1, IY1, z, z + 0.22, "shelf", bevel=0.03)
    for x in (5.0, 12.0, 19.0):
        K.prism_yz("Iron", [(IY1, z), (IY1 - 1.0, z), (IY1, z - 0.8)], x - 0.05, x + 0.05, "bracket")
for i, x in enumerate((5.2, 5.9, 6.6, 7.6, 8.3, 9.4, 10.3, 11.2, 13.0, 13.8, 14.6, 16.0, 17.0, 18.2)):
    h = 0.8 + (i * 37 % 5) * 0.12
    K.lathe("Glass" if i % 3 else "Clay", [(0.0, 0), (0.25, 0), (0.25, h * 0.7), (0.12, h), (0.12, h + 0.25), (0.0, h + 0.25)], (x, IY1 - 0.55, 9.82 if i % 2 else 7.42), 10, "jar")
K.box("Joinery", 7.8, 18.2, IY1 - 0.25, IY1, 10.4, 13.8, "menuFrame", bevel=0.05)
K.box("Board", 8.1, 17.9, IY1 - 0.32, IY1 - 0.24, 10.7, 13.5, "menuBoard")
K.point("menu", 13.0, IY1 - 0.33, 12.1, w=9.8, h=2.8)

# market screen (the PULSE board, animated in game) on the back wall over the PC corner
K.box("Iron", -17.4, -6.6, IY1 - 0.35, IY1, 7.6, 13.6, "screenFrame", bevel=0.04)
K.point("marketScreen", -12.0, IY1 - 0.36, 10.6, w=10.4, h=5.6)

# ======================================================== markers for the Roblox side
# PC stations: 4 against the left wall (facing it), 4 on an island (back to back along X = -5)
for i, y in enumerate((6.0, 12.4, 18.8, 25.2)):
    K.add_to("stations", IX0 + 0.2, y, FF, facing="-x")
for i, y in enumerate((9.0, 18.0)):
    K.add_to("stations", -5.2, y, FF, facing="-x", island=True)
    K.add_to("stations", -4.8, y, FF, facing="+x", island=True)
K.point("islandDivider", -5.0, 13.5, FF)
# bistro tables by the right display window, stools at the counter
for x, y in ((13.5, 4.5), (17.6, 9.5), (13.5, 13.5)):
    K.add_to("tables", x, y, FF)
for x in (7.5, 10.5, 13.5, 16.0):
    K.add_to("stools", x, CY0 - 1.4, FF)
for x, y in ((-12.0, 13.5), (-12.0, 22.0), (0.5, 9.0), (0.5, 18.0), (11.5, 9.0), (11.5, 22.8), (11.5, 28.5)):
    K.add_to("pendants", x, y, CEIL - 1.0)
for y in (5.0, 16.0, 28.0):
    K.add_to("sconces", IX1 - 0.2, y, 8.6, facing="-x")
for x in (4.5, 7.0, 9.5):
    K.add_to("spawns", x, REC + 4.5, FF)
K.point("interior", 0.0, (IY0 + IY1) / 2, (FF + CEIL) / 2, w=IX1 - IX0, d=IY1 - IY0, h=CEIL - FF)
K.point("lot", 0.0, 0.0, 0.0, w=X1 - X0, d=Y1 - Y0)

if os.environ.get("GLASS_REST"):
    # breakable windows (2026-10-19): the panes are separate Roblox glass Parts (built from the old mesh's islands), so
    # the shell's Glass MeshPart keeps only the small glass (lantern glass, jars, hopper, pastry case)
    PANES = {"pane", "transom", "doorTransom", "returnGlass", "doorGlass", "sashGlass", "bGlass"}
    for g, info in K.GROUPS.items():
        if g != "Glass":
            info["objs"] = []
    K.GROUPS["Glass"]["objs"] = [o for o in K.GROUPS["Glass"]["objs"] if o.name.split(".")[0] not in PANES]
    rest = K.merge("CafeGlassRest")
    print("TRIS", K.tri_count(rest))
    print("FBX", K.export("CafeGlassRest", rest))
    sys.stdout.flush()
    sys.exit(0)
objs = K.merge("Cafe")
print("TRIS", K.tri_count(objs))
print("FBX", K.export("Cafe", objs))
sys.stdout.flush()
VIEWS = os.environ.get("VIEWS")
if not os.environ.get("SKIP_RENDER"):
    K.render("Cafe", {k: v for k, v in {
        "front34": ((-34, -46, 12), (0, 12, 8), 30),
        "front": ((6, -62, 8), (2, 10, 9), 32),
        "side": ((-70, 30, 20), (0, 17, 8), 30),
        "detail": ((12, -16, 9), (8, 2, 9), 30),
        "interior": ((14, 6, 8.5), (-8, 26, 6), 20),
    }.items() if not VIEWS or k in VIEWS.split(",")})
