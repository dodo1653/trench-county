# Trench County houses (2026-10-20, user: "remake all houses to look more realistic, aesthetic, and make players feel
# like they've purchased something they needed"). One script, HOUSE=1..5 picks the house; homekit.py has the kit.
# Every house: lockable front door (own group, swings for the owner), a garage with its own up-and-over door and a bay
# for the owner's car, a PC station (marker: Roblox places the cafe's PC kit there), an espresso machine (marker
# "coffee"), beds you can lie on, real seats, lamps and pendants (light markers), a furnished interior, a garden.
# run: HOUSE=1 blender --background --factory-startup --python houses.py   (SKIP_RENDER=1 to export only)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bkit as K
from homekit import *

HOUSE = int(os.environ.get("HOUSE", "1"))
K.reset()


def groups(p):
    """The shared material set; p overrides tints / textures per house."""
    def g(name, tex, tile, tint, **kw):
        t = p.get(name, (tex, tile, tint))
        K.group(name, t[0], t[1], t[2], **kw)
    g("Wall", "stone", 6.0, (0.72, 0.70, 0.66))
    g("Wall2", "plaster", 6.0, (0.80, 0.78, 0.72))
    g("Plaster", "plaster", 6.0, (0.86, 0.84, 0.78))
    g("Ceiling", "plaster", 6.0, (0.92, 0.91, 0.88))
    g("Trim", "paint", 2.0, (0.84, 0.82, 0.76))
    g("Sill", "stone", 4.0, (0.80, 0.78, 0.72))
    g("Roof", "stone", 3.0, (0.20, 0.21, 0.23))
    g("RoofFlat", "concrete", 8.0, (0.30, 0.30, 0.30))
    g("Floor", "oak", 6.0, (0.90, 0.78, 0.62))
    g("Tile", "marble", 4.0, (0.86, 0.85, 0.82))
    g("Carpet", "carpet", 6.0, (0.55, 0.50, 0.44))
    g("Skirt", "paint", 2.0, (0.86, 0.84, 0.78))
    g("Stair", "oak", 6.0, (0.80, 0.66, 0.50))
    g("Door", "paint", 2.0, (0.80, 0.78, 0.72))
    g("FrontDoor", "paint", 2.0, (0.06, 0.12, 0.09))
    g("GarageDoor1", "paint", 2.0, (0.10, 0.12, 0.11))
    g("GarageDoor2", "paint", 2.0, (0.10, 0.12, 0.11))
    g("GarageDoor3", "paint", 2.0, (0.10, 0.12, 0.11))
    g("Concrete", "concrete", 8.0, (0.62, 0.60, 0.57))
    g("Paving", "stone", 4.0, (0.62, 0.60, 0.56))
    g("Timber", "oak", 6.0, (0.55, 0.45, 0.36))
    g("Brick", "brick", 6.0, (1, 1, 1))
    g("Clay", "stone", 3.0, (0.62, 0.34, 0.24))
    K.group("Glass", None, 4.0, (0.05, 0.06, 0.065), rough=0.05, alpha=0.32)
    K.group("Metal", "brushed", 3.0, (0.05, 0.05, 0.055), metal=0.6)
    K.group("Brass", "brushed", 2.0, (0.75, 0.55, 0.26), metal=1.0)
    K.group("Steel", "brushed", 2.0, (0.62, 0.62, 0.64), metal=1.0)
    K.group("Black", "paint", 2.0, (0.02, 0.02, 0.022))
    K.group("Screen", None, 2.0, (0.01, 0.012, 0.015), rough=0.08)
    g("Wood", "walnut", 6.0, (0.75, 0.62, 0.52))
    g("Fabric", "canvas", 3.0, (0.30, 0.33, 0.28))
    g("Fabric2", "canvas", 3.0, (0.55, 0.44, 0.30))
    g("Leather", "canvas", 3.0, (0.14, 0.08, 0.05))
    g("Throw", "canvas", 2.0, (0.42, 0.12, 0.10))
    g("Bedding", "canvas", 3.0, (0.86, 0.85, 0.82))
    g("Pillow", "canvas", 3.0, (0.80, 0.78, 0.72))
    g("Rug", "carpet", 4.0, (0.42, 0.20, 0.16))
    g("Rug2", "carpet", 4.0, (0.70, 0.62, 0.48))
    g("Cabinet", "paint", 2.0, (0.42, 0.48, 0.44))
    g("Worktop", "marble", 4.0, (0.92, 0.91, 0.88))
    K.group("Ceramic", None, 2.0, (0.86, 0.86, 0.84), rough=0.15)
    K.group("Water", None, 2.0, (0.25, 0.35, 0.38), rough=0.05, alpha=0.6)
    K.group("Mirror", "brushed", 2.0, (0.80, 0.82, 0.84), metal=1.0, rough=0.05)
    K.group("BookA", "paint", 2.0, (0.30, 0.06, 0.05))
    K.group("BookB", "paint", 2.0, (0.05, 0.12, 0.22))
    K.group("BookC", "paint", 2.0, (0.55, 0.45, 0.25))
    K.group("BookD", "paint", 2.0, (0.10, 0.20, 0.10))
    K.group("Leaf", "canvas", 2.0, (0.10, 0.24, 0.08))
    g("Pot", "stone", 2.0, (0.58, 0.32, 0.22))
    K.group("Soil", None, 2.0, (0.05, 0.035, 0.02))
    g("Shade", "canvas", 2.0, (0.85, 0.78, 0.62))
    K.group("ShadeIn", None, 2.0, (0.95, 0.88, 0.72), emit=(0.6, 0.45, 0.25))
    K.group("Bulb", None, 2.0, (1.0, 0.86, 0.62), emit=(1.0, 0.82, 0.55))
    K.group("ArtA", "canvas", 3.0, (0.30, 0.36, 0.40))
    K.group("ArtB", "canvas", 3.0, (0.52, 0.40, 0.26))
    K.group("ArtSky", "canvas", 1.5, (0.55, 0.58, 0.60))
    K.group("ArtHill", "canvas", 1.5, (0.22, 0.28, 0.24))
    K.group("ArtField", "canvas", 1.5, (0.50, 0.42, 0.24))
    K.group("ArtSun", None, 1.5, (0.85, 0.72, 0.45))
    K.group("Flower", "canvas", 1.0, (0.55, 0.16, 0.18))
    K.group("Log", "oak", 2.0, (0.30, 0.20, 0.14))
    K.group("Hedge", "canvas", 2.0, (0.10, 0.18, 0.07))
    K.group("Bark", "oak", 3.0, (0.22, 0.17, 0.13))
    K.group("Foliage", "canvas", 3.0, (0.12, 0.20, 0.08))
    g("PoolTile", "marble", 3.0, (0.78, 0.88, 0.90))
    g("Stone", "stone", 5.0, (0.80, 0.77, 0.72))
    K.group("Ref", None, 1.0, (1, 0, 1))


# ======================================================================== 1  CRESCENT COTTAGE ($15K)
def cottage():
    groups({})
    FF = 1.0
    X0, X1, Y0, Y1 = -22.0, 8.0, 10.0, 34.0        # house shell (outer faces)
    H = 12.0                                         # floor to ceiling
    T = 1.0
    # lot reference + pad
    B("Ref", -0.5, 0.5, -0.5, 0.5, -3.0, -2.0, "ref")
    K.point("lot", 0, 18, 0, w=52, d=40)
    boxmark("pad", -26, 26, -2, 38, -8, 0)
    # ---- foundations / floors
    B("Sill", X0 - 0.3, X1 + 0.3, Y0 - 0.3, Y1 + 0.3, -6.0, FF, "plinth")
    col(X0, X1, Y0, Y1, -6, FF, "plinth")
    slab("Floor", X0 + T, X1 - T, Y0 + T, 22.0, FF - 0.1, FF, "floorLiving")
    slab("Carpet", X0 + T, -7.0, 22.0, Y1 - T, FF - 0.1, FF + 0.02, "floorBed")
    slab("Tile", -7.0, X1 - T, 22.0, Y1 - T, FF - 0.1, FF + 0.02, "floorBath")
    slab("Ceiling", X0 + T, X1 - T, Y0 + T, Y1 - T, FF + H, FF + H + 0.3, "ceiling")
    col(X0, X1, Y0, Y1, FF + H, FF + H + 0.3, "ceiling")
    # ---- outer walls (stone), the front door and the windows
    DOOR = (-4.0, 1.0)
    front_holes = [(DOOR[0], DOOR[1], FF, FF + 9.0, "door"), (-18.0, -12.0, FF + 3.4, FF + 9.4), (2.4, 6.2, FF + 3.4, FF + 9.4)]
    wall("x", Y0 + T / 2, X0, X1, 0, FF + H + 0.3, T, front_holes, inside=1)
    window("x", Y0 + T / 2, -18.0, -12.0, FF + 3.4, FF + 9.4, T, rows=3, cols=3, inside=1, curtains="Throw")
    window("x", Y0 + T / 2, 2.4, 6.2, FF + 3.4, FF + 9.4, T, rows=3, cols=2, inside=1)
    door("x", Y0 + T / 2, DOOR[0], DOOR[1], FF, FF + 9.0, leaf="FrontDoor", inside=1, glass=True, key="front", swing=1)
    boxmark("locks", DOOR[0], DOOR[1], Y0 - 0.2, Y0 + T + 0.2, FF, FF + 9.0, door="front")
    back_holes = [(-16.0, -11.0, FF + 3.4, FF + 9.4), (-1.0, 2.0, FF + 6.4, FF + 9.4)]
    wall("x", Y1 - T / 2, X0, X1, 0, FF + H + 0.3, T, back_holes, inside=-1)
    window("x", Y1 - T / 2, -16.0, -11.0, FF + 3.4, FF + 9.4, T, rows=3, cols=3, inside=-1, curtains="Fabric")
    window("x", Y1 - T / 2, -1.0, 2.0, FF + 6.4, FF + 9.4, T, rows=1, cols=2, inside=-1)
    west_holes = [(26.0, 31.0, FF + 3.4, FF + 9.4)]
    wall("y", X0 + T / 2, Y0, Y1, 0, FF + H + 0.3, T, west_holes, inside=1)
    window("y", X0 + T / 2, 26.0, 31.0, FF + 3.4, FF + 9.4, T, rows=3, cols=3, inside=1, curtains="Fabric")
    wall("y", X1 - T / 2, Y0, Y1, 0, FF + H + 0.3, T, [], inside=-1)
    # quoins: dressed stone at the corners
    for (cx, cy) in ((X0, Y0), (X1, Y0), (X0, Y1), (X1, Y1)):
        for k in range(8):
            z = 0.3 + k * 1.6
            l = 1.6 if k % 2 == 0 else 1.0
            sx = 1 if cx == X0 else -1
            sy = 1 if cy == Y0 else -1
            B("Sill", cx - 0.05 if sx > 0 else cx - l, cx + l if sx > 0 else cx + 0.05, cy - 0.05 if sy > 0 else cy - 0.05, cy + 0.05 if sy > 0 else cy + 0.05, z, z + 1.4, "quoin")
            B("Sill", cx - 0.05, cx + 0.05, cy - 0.05 if sy > 0 else cy - l, cy + l if sy > 0 else cy + 0.05, z + (0.0), z + 1.4, "quoin")
    # ---- interior partitions
    PZ = (FF, FF + H)
    wall("x", 22.0, X0 + T, X1 - T, PZ[0], PZ[1], 0.6, [(-15.0, -10.5, FF, FF + 8.6, "door"), (-1.0, 3.5, FF, FF + 8.6, "door")], out="Plaster", inn=None, inside=1)
    for (a0, a1) in ((-15.0, -10.5), (-1.0, 3.5)):
        door("x", 22.0, a0, a1, FF, FF + 8.6, leaf=None, inside=1, t=0.6)
    wall("y", -7.0, 22.3, Y1 - T, PZ[0], PZ[1], 0.6, [], out="Plaster", inn=None)
    skirting(X0 + T, X1 - T, Y0 + T, 21.7, FF)
    skirting(X0 + T, -7.3, 22.3, Y1 - T, FF)
    cornice(X0 + T, X1 - T, Y0 + T, 21.7, FF + H)
    # exposed oak beams in the living room
    for x in (-16.0, -9.0, -2.0, 5.0):
        B("Timber", x - 0.45, x + 0.45, Y0 + T, 21.7, FF + H - 1.0, FF + H, "beam")
    # ---- roof: slate gable, ridge along X, stone gable ends, chimney on the west gable
    gable_roof(X0, X1, Y0, Y1, FF + H + 0.3, 8.0, g="Roof", over=1.3, along="x", fascia="Trim", gableg="Wall")
    chimney(X0 + 1.2, 16.0, FF + H, FF + H + 11.0, g="Wall", cap="Sill", w=3.0, d=3.2)
    # ---- porch: timber canopy on two posts, a stone step, a lantern
    B("Sill", DOOR[0] - 2.0, DOOR[1] + 2.0, Y0 - 3.0, Y0, 0.0, FF, "step")
    B("Sill", DOOR[0] - 1.2, DOOR[1] + 1.2, Y0 - 4.2, Y0 - 3.0, 0.0, FF * 0.5, "step2")
    for x in (DOOR[0] - 1.6, DOOR[1] + 1.6):
        B("Timber", x - 0.3, x + 0.3, Y0 - 2.8, Y0 - 2.2, FF, FF + 9.8, "porchPost")
    K.prism_yz("Roof", [(Y0 - 3.4, FF + 10.0), (Y0, FF + 10.0), (Y0, FF + 12.0)], DOOR[0] - 2.2, DOOR[1] + 2.2, "porchRoof")
    B("Timber", DOOR[0] - 2.2, DOOR[1] + 2.2, Y0 - 3.4, Y0 - 2.6, FF + 9.6, FF + 10.0, "porchBeam")
    lantern_post(DOOR[1] + 3.2, Y0 - 1.0, h=6.5) if False else None
    B("Metal", DOOR[1] + 1.0, DOOR[1] + 1.6, Y0 - 0.5, Y0, FF + 7.0, FF + 8.4, "wallLantern")
    B("Glass", DOOR[1] + 1.05, DOOR[1] + 1.55, Y0 - 0.45, Y0 - 0.05, FF + 7.2, FF + 8.2, "wallLanternGlass")
    mark("outside", DOOR[1] + 1.3, Y0 - 0.6, FF + 7.7)
    # ---- the living room: fireplace, sofa, armchair, coffee table, rug, bookshelf, lamp, the PC desk
    with at(X0 + T, 16.0, FF, -90):
        fireplace(6.4)
    with at(X0 + T + 0.2, 16.0, FF + 7.4, -90):
        art(4.2, 3.0, "ArtA")
    with at(-11.5, 16.0, FF):
        rug(9.0, 7.0)
    with at(-12.5, 16.0, FF, -90):
        coffee_table(4.0, 2.4)
    with at(-7.4, 16.0, FF, 90):
        sofa(8.0, 3.6, throw="Throw")
    with at(-14.0, 20.0, FF, 180):
        armchair()
    floor_lamp(-6.8, 20.6)
    with at(-19.4, 11.6, FF):
        plant(0, 0, 4.0, seed=4)
    pendant(-12.5, 16.0, FF + H - 1.0, 2.0)
    # the PC: desk against the partition, by the bedroom door (Roblox places the PC kit at this marker)
    mark("pcs", -4.6, 22.0 - 0.3 - 2.9, FF, facing=(0, 1))
    with at(-4.6, 21.7, FF + 8.6):
        art(3.0, 2.0, "ArtB")
    # ---- kitchen + dining (east half of the front room)
    with at(X1 - T, 15.6, FF, 90):
        kitchen_run(10.6, coffee=True, fridge=True, upper=True)
    with at(0.8, 16.0, FF):
        dining(5.6, 3.2, n_side=2, ends=False)
    pendant(0.8, 16.0, FF + H - 1.0, 2.4)
    # ---- bedroom
    with at(-14.5, Y1 - T, FF, 180):
        pass
    with at(-14.0, Y1 - T - 4.8, FF, 180):      # head against the back wall
        bed(7.0, 9.0)
    for x in (-19.0, -9.0):
        with at(x, Y1 - T - 1.0, FF, 180):
            nightstand()
    with at(-7.6, 27.5, FF, 90):
        wardrobe(6.0, 8.6, 2.2)
    with at(-14.0, 22.7, FF):
        dresser(5.0, mirror=True) if False else None
    with at(-14.0, 26.0, FF):
        rug(8.0, 5.0, "Rug2", "Rug")
    pendant(-14.0, 27.5, FF + H, 2.0)
    with at(-14.0, Y1 - T - 0.2, FF + 8.6, 180):
        art(4.0, 2.4, "ArtB")
    # ---- bathroom: tiled to dado height, a tiled floor
    for (a0, a1, b0, b1) in ((-6.7, X1 - T, Y1 - T - 0.06, Y1 - T), (-6.7, X1 - T, 22.3, 22.36), (-6.7, -6.64, 22.3, Y1 - T), (X1 - T - 0.06, X1 - T, 22.3, Y1 - T)):
        B("Tile", a0, a1, b0, b1, FF, FF + 4.6, "wallTile")
        B("Trim", a0 - 0.02, a1 + 0.02, b0 - 0.03, b1 + 0.03, FF + 4.6, FF + 4.8, "tileCap")
    with at(1.2, Y1 - T, FF, 180):
        bath(7.0, 3.2)
    with at(X1 - T, 25.0, FF, 90):
        toilet()
    with at(-6.7, 30.5, FF, -90):
        basin()
    towel_rail(-3.0, 22.4, FF + 5.0)
    downlight(0.0, 28.0, FF + H)
    downlight(-3.5, 25.0, FF + H)
    with at(X1 - T - 0.8, 31.8, FF):
        plant(0, 0, 3.0, seed=9, big=False)
    # ---- garage: timber-clad, pitched roof along Y, up-and-over door, a workbench and shelves
    GX0, GX1, GY0, GY1 = 9.0, 25.0, 6.0, 34.0
    B("Concrete", GX0, GX1, GY0, GY1, -6.0, 0.4, "garageSlab")
    col(GX0, GX1, GY0, GY1, -6, 0.4, "garageSlab")
    GH = 11.0
    wall("x", GY0 + 0.5, GX0, GX1, 0.4, GH, 1.0, [(GX0 + 1.8, GX1 - 1.8, 0.4, 9.8, "door")], out="Timber", inn="Wall2", inside=1)
    wall("x", GY1 - 0.5, GX0, GX1, 0.4, GH, 1.0, [], out="Timber", inn="Wall2", inside=-1)
    wall("y", GX0 + 0.5, GY0, GY1, 0.4, GH, 1.0, [], out="Timber", inn="Wall2", inside=1)
    wall("y", GX1 - 0.5, GY0, GY1, 0.4, GH, 1.0, [(14.0, 19.0, 4.4, 8.4)], out="Timber", inn="Wall2", inside=-1)
    window("y", GX1 - 0.5, 14.0, 19.0, 4.4, 8.4, 1.0, rows=2, cols=3, inside=-1)
    # board-and-batten on the timber
    for x in [GX0 + 0.6 + k * 1.2 for k in range(int((GX1 - GX0) / 1.2))]:
        if not (GX0 + 1.6 < x < GX1 - 1.6):
            B("Timber", x - 0.08, x + 0.08, GY0 - 0.08, GY0 + 0.02, 0.4, GH, "batten")
    for y in [GY0 + 0.6 + k * 1.2 for k in range(int((GY1 - GY0) / 1.2))]:
        if not (13.8 < y < 19.2):
            B("Timber", GX1 - 0.02, GX1 + 0.08, y - 0.08, y + 0.08, 0.4, GH, "batten")
    garage_door(GX0 + 1.8, GX1 - 1.8, 0.4, 9.8, GY0 + 0.3, "GarageDoor1")
    B("Trim", GX0 + 1.5, GX1 - 1.5, GY0 - 0.15, GY0 + 0.05, 9.8, 10.4, "doorHead")
    boxmark("locks", GX0 + 1.8, GX1 - 1.8, GY0 - 0.2, GY0 + 1.2, 0.4, 9.8, door="garage1")
    gable_roof(GX0, GX1, GY0, GY1, GH, 5.0, g="Roof", over=0.9, along="y", fascia="Trim", gableg="Timber", gablet=0.6)
    slab("Wall2", GX0 + 1, GX1 - 1, GY0 + 1, GY1 - 1, GH - 0.3, GH, "garageCeiling")
    B("Timber", GX0 + 1.2, GX0 + 3.4, 20.0, 31.0, 3.2, 3.5, "bench")
    for y in (20.4, 30.6):
        B("Timber", GX0 + 1.3, GX0 + 1.6, y - 0.15, y + 0.15, 0.4, 3.2, "benchLeg")
        B("Timber", GX0 + 3.0, GX0 + 3.3, y - 0.15, y + 0.15, 0.4, 3.2, "benchLeg")
    B("Timber", GX0 + 1.05, GX0 + 1.15, 20.0, 31.0, 4.5, 8.0, "pegboard")
    for k in range(9):
        y = 20.8 + k * 1.15
        B("Metal", GX0 + 1.15, GX0 + 1.3, y - 0.08, y + 0.08, 5.0 + (k % 3) * 0.4, 7.2, "tool")
    B("Timber", GX1 - 2.2, GX1 - 1.0, 24.0, 32.0, 0.4, 8.0, "shelfUnit")
    for z in (2.4, 4.6, 6.8):
        B("Metal", GX1 - 2.1, GX1 - 1.1, 24.5, 26.0, z, z + 1.2, "box")
        B("Clay", GX1 - 2.1, GX1 - 1.1, 27.0, 28.6, z, z + 0.9, "box")
    col(GX0 + 1, GX0 + 3.4, 20.0, 31.0, 0, 3.5, "bench"); col(GX1 - 2.2, GX1 - 1.0, 24.0, 32.0, 0, 8, "shelf")
    for y in (14.0, 26.0):
        B("Metal", (GX0 + GX1) / 2 - 2.0, (GX0 + GX1) / 2 + 2.0, y - 0.3, y + 0.3, GH - 0.6, GH - 0.3, "batten")
        B("Bulb", (GX0 + GX1) / 2 - 1.8, (GX0 + GX1) / 2 + 1.8, y - 0.15, y + 0.15, GH - 0.75, GH - 0.6, "tube")
        mark("garageLights", (GX0 + GX1) / 2, y, GH - 0.9)
    mark("bays", (GX0 + GX1) / 2, 20.0, 0.4, facing=(0, -1))
    boxmark("interior", GX0 + 1, GX1 - 1, GY0 + 1, GY1 - 1, 0.4, GH, room="garage")
    # ---- driveway, path, lawn edging, hedges, a tree
    B("Concrete", GX0 + 0.5, GX1 - 0.5, -16.0, GY0, -0.6, 0.3, "driveway"); boxmark("paved", GX0 + 0.5, GX1 - 0.5, -16.0, GY0, -1.0, 0.0)
    col(GX0 + 0.5, GX1 - 0.5, -16.0, GY0, -0.6, 0.3, "driveway")
    path_slabs(DOOR[0] - 0.5, DOOR[1] + 0.5, -16.0, Y0 - 4.2, "Paving", 0.0, 2.5)
    hedge(-25.0, DOOR[0] - 1.5, -1.6, -0.2, 3.0)
    hedge(DOOR[1] + 1.5, GX0 - 0.5, -1.6, -0.2, 3.0)
    hedge(-25.0, -23.6, -1.6, 37.0, 3.4)
    hedge(-25.0, GX0, 36.0, 37.4, 3.4)
    # planting: a deep bed along the front wall with low shrubs and flowers
    flower_bed(-21.5, DOOR[0] - 2.2, Y0 - 3.0, Y0 - 0.4)
    flower_bed(DOOR[1] + 2.2, X1 - 0.2, Y0 - 3.0, Y0 - 0.4)
    with at(-9.0, 6.0, 0):
        plant(0, 0, 3.5, seed=12)
    with at(DOOR[1] + 2.4, Y0 - 1.6, 0):
        plant(0, 0, 3.0, seed=15, big=False)
    # ---- interior volume (fog removal, music muffling, safe zone) and the room
    boxmark("interior", X0 + T, X1 - T, Y0 + T, Y1 - T, FF, FF + H, room="house")
    return dict(views={"front": ((-34, -46, 22), (-4, 18, 7), 28), "living": ((4.5, 12.5, 7.5), (-16, 18, 3.5), 18),
                       "kitchen": ((-12, 12.5, 7.5), (4, 18, 4.5), 20), "bed": ((-9.0, 23.4, 8.5), (-16, 31, 3), 17),
                       "bath": ((-6, 23.5, 8.2), (3, 31, 3), 16), "garage": ((17, 9.0, 8), (17, 30, 3), 22)})


# ======================================================================== 2  BRICK TOWNHOUSE ($40K)
def townhouse():
    groups({"Wall": ("brick", 6.0, (1.0, 0.92, 0.86)), "Trim": ("paint", 2.0, (0.88, 0.86, 0.80)),
            "FrontDoor": ("paint", 2.0, (0.20, 0.03, 0.04)), "Cabinet": ("paint", 2.0, (0.80, 0.78, 0.70)),
            "Fabric": ("canvas", 3.0, (0.18, 0.20, 0.28)), "Fabric2": ("canvas", 3.0, (0.55, 0.40, 0.22)),
            "Floor": ("oak", 6.0, (0.80, 0.66, 0.50)), "Plaster": ("plaster", 6.0, (0.82, 0.80, 0.72))})
    FF, T = 1.0, 1.0
    X0, X1, Y0, Y1 = -22.0, 2.0, 10.0, 40.0
    H0 = 11.0
    F1 = FF + H0 + 0.6
    H1 = 10.5
    EAVE = F1 + H1 + 0.3
    B("Ref", -0.5, 0.5, -0.5, 0.5, -3.0, -2.0, "ref")
    K.point("lot", 0, 20, 0, w=50, d=50)
    boxmark("pad", -25, 25, -2, 46, -12, 0)
    B("Sill", X0 - 0.3, X1 + 0.3, Y0 - 0.3, Y1 + 0.3, -10.0, FF, "plinth"); col(X0, X1, Y0, Y1, -10, FF, "plinth")
    # ---- floors (the first floor has the stairwell cut out over the upper flight)
    slab("Floor", X0 + T, X1 - T, Y0 + T, Y1 - T, FF - 0.1, FF, "floor0")
    SX0, SX1, SY0 = -6.5, -2.5, 15.0
    sy1 = SY0 + 17 * 1.1
    for (a0, a1, b0, b1) in ((X0 + T, X1 - T, Y0 + T, 23.8), (X0 + T, SX0, 23.8, sy1), (SX1, X1 - T, 23.8, sy1), (X0 + T, X1 - T, sy1, Y1 - T)):
        slab("Floor", a0, a1, b0, b1, F1 - 0.6, F1, "floor1")
        slab("Ceiling", a0, a1, b0, b1, F1 - 0.9, F1 - 0.6, "ceiling0")
        col(a0, a1, b0, b1, F1 - 0.6, F1, "floor1")
    slab("Tile", X0 + T, -7.8, 23.8, Y1 - T, F1, F1 + 0.02, "bathFloor")
    slab("Ceiling", X0 + T, X1 - T, Y0 + T, Y1 - T, EAVE - 0.3, EAVE, "ceiling1"); col(X0, X1, Y0, Y1, EAVE - 0.3, EAVE, "ceiling")
    # ---- outer walls
    DOOR = (-2.4, 1.0)
    W0 = (FF + 3.2, FF + 9.2); W1 = (F1 + 2.6, F1 + 8.6)
    BX0, BX1, BD = -19.0, -10.0, 2.6
    front = [(DOOR[0], DOOR[1], FF, FF + 8.8, "door"), (BX0, BX1, FF + 0.8, FF + 9.2, "gap"), (-18.0, -12.0, W1[0], W1[1]), (-5.6, -2.6, W1[0], W1[1])]
    wall("x", Y0 + T / 2, X0, X1, 0, EAVE, T, front, inside=1)
    door("x", Y0 + T / 2, DOOR[0], DOOR[1], FF, FF + 8.8, leaf="FrontDoor", inside=1, glass=False, key="front", swing=1)
    boxmark("locks", DOOR[0], DOOR[1], Y0 - 0.2, Y0 + T + 0.2, FF, FF + 8.8, door="front")
    B("Trim", DOOR[0] - 0.3, DOOR[1] + 0.3, Y0 - 0.25, Y0, FF + 8.8, FF + 10.4, "fanlightFrame")
    B("Glass", DOOR[0], DOOR[1], Y0 - 0.32, Y0 - 0.27, FF + 9.0, FF + 10.2, "fanlight")
    window("x", Y0 + T / 2, -18.0, -12.0, W1[0], W1[1], T, rows=2, cols=2, inside=1, curtains="Throw")
    window("x", Y0 + T / 2, -5.6, -2.6, W1[0], W1[1], T, rows=2, cols=1, inside=1)
    # the canted bay on the front room
    yv = Y0 - BD + 0.5
    B("Wall", BX0 + 1.4, BX1 - 1.4, Y0 - BD, Y0 - BD + 1.0, 0.0, FF + 0.8, "bayBase")
    B("Sill", BX0 + 1.2, BX1 - 1.2, Y0 - BD - 0.3, Y0 - BD + 1.0, FF + 0.8, FF + 1.2, "baySill")
    window("x", yv, BX0 + 1.4, BX1 - 1.4, FF + 1.2, FF + 9.2, 1.0, rows=2, cols=3, inside=1, sill=None)
    for sx, xs in ((-1, BX0), (1, BX1)):
        K.prism_xy("Trim", [(xs, Y0), (xs - sx * 1.4, Y0 - BD), (xs - sx * 1.1, Y0 - BD), (xs + sx * 0.3, Y0)], FF + 0.8, FF + 9.4, "bayMullion")
        K.prism_xy("Wall", [(xs, Y0), (xs - sx * 1.4, Y0 - BD), (xs - sx * 1.1, Y0 - BD), (xs + sx * 0.3, Y0)], 0.0, FF + 0.8, "bayBase")
    K.prism_xy("Roof", [(BX0 - 0.2, Y0), (BX0 + 1.2, Y0 - BD - 0.4), (BX1 - 1.2, Y0 - BD - 0.4), (BX1 + 0.2, Y0)], FF + 9.4, FF + 10.0, "bayRoof")
    col(BX0, BX1, Y0 - BD, Y0, 0, FF + 10, "bay")
    slab("Floor", BX0 + 1.0, BX1 - 1.0, Y0 - BD + 0.6, Y0 + 0.5, FF - 0.1, FF, "bayFloor")
    back = [(-19.0, -14.0, W0[0], W0[1]), (-11.0, -8.5, W0[0], W0[1]), (-18.0, -13.0, W1[0], W1[1]), (-4.5, -1.5, W1[0], W1[1])]
    wall("x", Y1 - T / 2, X0, X1, 0, EAVE, T, back, inside=-1)
    for (a0, a1, w, c) in ((-19.0, -14.0, W0, 2), (-11.0, -8.5, W0, 1), (-18.0, -13.0, W1, 2), (-4.5, -1.5, W1, 1)):
        window("x", Y1 - T / 2, a0, a1, w[0], w[1], T, rows=2, cols=c, inside=-1)
    wall("y", X0 + T / 2, Y0, Y1, 0, EAVE, T, [(14.0, 19.0, W1[0], W1[1]), (28.0, 33.0, W0[0], W0[1])], inside=1)
    window("y", X0 + T / 2, 14.0, 19.0, W1[0], W1[1], T, rows=2, cols=2, inside=1, curtains="Fabric")
    window("y", X0 + T / 2, 28.0, 33.0, W0[0], W0[1], T, rows=2, cols=2, inside=1)
    wall("y", X1 - T / 2, Y0, Y1, 0, EAVE, T, [(16.0, 20.0, W1[0], W1[1])], inside=-1)
    window("y", X1 - T / 2, 16.0, 20.0, W1[0], W1[1], T, rows=2, cols=1, inside=-1)
    B("Sill", X0 - 0.2, X1 + 0.2, Y0 - 0.2, Y0 + 0.1, F1 - 0.2, F1 + 0.3, "stringcourse")
    B("Sill", X0 - 0.2, X0 + 0.1, Y0, Y1, F1 - 0.2, F1 + 0.3, "stringcourse"); B("Sill", X1 - 0.1, X1 + 0.2, Y0, Y1, F1 - 0.2, F1 + 0.3, "stringcourse")
    # ---- partitions
    PX = -7.5
    wall("y", PX, Y0 + T, Y1 - T, FF, F1 - 0.6, 0.6, [(11.0, 14.6, FF, FF + 8.4, "door"), (34.3, 38.3, FF, FF + 8.4, "door")], out="Plaster", inn=None)
    door("y", PX, 11.0, 14.6, FF, FF + 8.4, leaf=None, t=0.6); door("y", PX, 34.3, 38.3, FF, FF + 8.4, leaf=None, t=0.6)
    wall("x", 23.5, X0 + T, PX - 0.3, FF, F1 - 0.6, 0.6, [(-16.0, -11.5, FF, FF + 8.4, "door")], out="Plaster", inn=None)
    door("x", 23.5, -16.0, -11.5, FF, FF + 8.4, leaf=None, t=0.6)
    wall("y", PX, Y0 + T, Y1 - T, F1, EAVE - 0.3, 0.6, [(18.0, 22.0, F1, F1 + 8.0, "door"), (34.5, 38.0, F1, F1 + 8.0, "door")], out="Plaster", inn=None)
    door("y", PX, 18.0, 22.0, F1, F1 + 8.0, leaf=None, t=0.6); door("y", PX, 34.5, 38.0, F1, F1 + 8.0, leaf=None, t=0.6)
    wall("x", 23.5, X0 + T, PX - 0.3, F1, EAVE - 0.3, 0.6, [], out="Plaster", inn=None)
    for (a0, a1, b0, b1) in ((SX0 - 0.1, SX0 + 0.1, 23.8, sy1), (SX1 - 0.1, SX1 + 0.1, 23.8, sy1 - 3.0)):
        B("Trim", a0, a1, b0, b1, F1 + 3.2, F1 + 3.5, "rail")
        for y in [b0 + 0.4 + k * 0.6 for k in range(int((b1 - b0) / 0.6))]:
            B("Trim", a0 + 0.04, a1 - 0.04, y - 0.05, y + 0.05, F1, F1 + 3.2, "baluster")
        col(a0, a1, b0, b1, F1, F1 + 3.5, "rail")
    skirting(X0 + T, PX - 0.3, Y0 + T, 23.2, FF); skirting(X0 + T, PX - 0.3, 23.8, Y1 - T, FF)
    cornice(X0 + T, PX - 0.3, Y0 + T, 23.2, F1 - 0.9)
    # ---- stairs in the hall
    stairs(SX0, SX1, SY0, FF, F1, going=1.1, g="Stair", rail="Wood")
    # ---- roof + chimney stacks
    gable_roof(X0, X1, Y0, Y1, EAVE, 9.0, g="Roof", over=1.0, along="x", fascia="Trim", gableg="Wall")
    chimney(X0 + 1.5, 25.0, EAVE - 2.0, EAVE + 12.0, g="Wall", cap="Sill", w=3.2, d=4.4)
    chimney(X1 - 1.5, 25.0, EAVE - 2.0, EAVE + 12.0, g="Wall", cap="Sill", w=3.2, d=4.4)
    B("Sill", DOOR[0] - 1.0, DOOR[1] + 1.0, Y0 - 2.4, Y0, 0.0, FF, "step")
    B("Sill", DOOR[0] - 0.6, DOOR[1] + 0.6, Y0 - 3.4, Y0 - 2.4, 0.0, FF * 0.5, "step2")
    B("Metal", DOOR[1] + 1.4, DOOR[1] + 1.8, Y0 - 0.5, Y0, FF + 6.8, FF + 8.2, "wallLantern")
    mark("outside", DOOR[1] + 1.6, Y0 - 0.6, FF + 7.6)
    # ---- living room
    with at(-14.0, 17.5, FF):
        rug(10.0, 7.0)
    with at(X0 + T, 17.5, FF, -90):
        fireplace(6.0)
    with at(X0 + T + 0.2, 17.5, FF + 7.2, -90):
        art(4.0, 2.8)
    with at(-10.4, 17.5, FF, 90):
        sofa(8.0, 3.6, throw="Throw")
    with at(-15.4, 17.5, FF, -90):
        coffee_table(4.0, 2.4)
    with at(-17.5, 21.4, FF, 180):
        armchair()
    floor_lamp(-9.0, 22.4)
    with at(-9.2, 12.0, FF):
        plant(0, 0, 4.0, seed=31)
    pendant(-14.0, 17.5, F1 - 0.9, 2.2)
    # ---- kitchen + dining
    with at(-14.0, Y1 - T, FF, 180):
        kitchen_run(12.0, coffee=True, fridge=True, upper=True)
    with at(-14.0, 29.5, FF):
        dining(6.0, 3.4, n_side=2, ends=False)
    pendant(-14.0, 29.5, F1 - 0.9, 2.4)
    with at(X0 + T + 0.2, 29.5, FF + 6.4, -90):
        art(3.6, 2.6, style=1)
    # ---- hall
    downlight(-0.5, 13.0, F1 - 0.9); downlight(-0.5, 27.0, F1 - 0.9)
    with at(X1 - T - 0.2, 30.0, FF + 6.0, 90):
        art(3.0, 2.2)
    # ---- first floor: bedroom (front left)
    with at(X0 + T + 4.8, 17.0, F1, -90):
        bed(7.0, 9.0)
    for y in (12.2, 21.8):
        with at(X0 + T + 1.0, y, F1, -90):
            nightstand()
    with at(-9.0, 13.0, F1, 90):
        dresser(4.0)
    with at(-14.0, 17.0, F1):
        rug(7.0, 5.0, "Rug2", "Rug")
    pendant(-14.0, 17.0, EAVE - 0.3, 2.0)
    # ---- first floor: bathroom (back left)
    for (a0, a1, b0, b1) in ((X0 + T, PX - 0.3, Y1 - T - 0.06, Y1 - T), (X0 + T, X0 + T + 0.06, 23.8, Y1 - T), (X0 + T, PX - 0.3, 23.8, 23.86)):
        B("Tile", a0, a1, b0, b1, F1, F1 + 4.6, "wallTile")
    with at(-17.0, Y1 - T, F1, 180):
        bath(7.0, 3.2)
    with at(X0 + T, 27.0, F1, -90):
        toilet()
    with at(-11.0, 24.1, F1):
        basin()
    downlight(-14.0, 30.0, EAVE - 0.3)
    towel_rail(-8.4, 30.0, F1 + 5.0)
    # ---- first floor: study over the hall front, with the PC
    mark("pcs", -2.6, Y0 + T + 0.2 + 2.8, F1, facing=(0, -1))
    with at(X1 - T, 19.0, F1, 90):
        bookshelf(4.0, 7.5, 1.2, seed=9)
    with at(-4.0, 21.6, F1, 180):
        armchair("Leather")
    pendant(-3.0, 16.0, EAVE - 0.3, 2.0)
    # ---- detached garage
    GX0, GX1, GY0, GY1 = 5.0, 21.0, 10.0, 38.0
    GH = 11.0
    B("Concrete", GX0, GX1, GY0, GY1, -8.0, 0.4, "garageSlab"); col(GX0, GX1, GY0, GY1, -8, 0.4, "garageSlab")
    wall("x", GY0 + 0.5, GX0, GX1, 0.4, GH, 1.0, [(GX0 + 1.8, GX1 - 1.8, 0.4, 9.8, "door")], out="Wall", inn="Wall2", inside=1)
    wall("x", GY1 - 0.5, GX0, GX1, 0.4, GH, 1.0, [], out="Wall", inn="Wall2", inside=-1)
    wall("y", GX0 + 0.5, GY0, GY1, 0.4, GH, 1.0, [], out="Wall", inn="Wall2", inside=1)
    wall("y", GX1 - 0.5, GY0, GY1, 0.4, GH, 1.0, [(22.0, 26.0, 4.4, 8.4)], out="Wall", inn="Wall2", inside=-1)
    window("y", GX1 - 0.5, 22.0, 26.0, 4.4, 8.4, 1.0, rows=2, cols=2, inside=-1)
    garage_door(GX0 + 1.8, GX1 - 1.8, 0.4, 9.8, GY0 + 0.3, "GarageDoor1")
    boxmark("locks", GX0 + 1.8, GX1 - 1.8, GY0 - 0.2, GY0 + 1.2, 0.4, 9.8, door="garage1")
    gable_roof(GX0, GX1, GY0, GY1, GH, 5.0, g="Roof", over=0.8, along="y", fascia="Trim", gableg="Wall", gablet=0.6)
    slab("Wall2", GX0 + 1, GX1 - 1, GY0 + 1, GY1 - 1, GH - 0.3, GH, "garageCeiling")
    for y in (16.0, 30.0):
        B("Bulb", (GX0 + GX1) / 2 - 1.8, (GX0 + GX1) / 2 + 1.8, y - 0.15, y + 0.15, GH - 0.75, GH - 0.6, "tube")
        mark("garageLights", (GX0 + GX1) / 2, y, GH - 0.9)
    B("Timber", GX0 + 1.2, GX0 + 3.4, 24.0, 35.0, 3.2, 3.5, "bench"); col(GX0 + 1, GX0 + 3.4, 24.0, 35.0, 0, 3.5, "bench")
    mark("bays", (GX0 + GX1) / 2, 24.0, 0.4, facing=(0, -1))
    boxmark("interior", GX0 + 1, GX1 - 1, GY0 + 1, GY1 - 1, 0.4, GH, room="garage")
    # ---- front: low wall with iron railings, a path, a bed, the driveway
    B("Concrete", GX0 + 0.5, GX1 - 0.5, -16.0, GY0, -0.6, 0.3, "driveway"); boxmark("paved", GX0 + 0.5, GX1 - 0.5, -16.0, GY0, -1.0, 0.0); col(GX0 + 0.5, GX1 - 0.5, -16.0, GY0, -0.6, 0.3, "driveway")
    path_slabs(DOOR[0] - 0.4, DOOR[1] + 0.4, -16.0, Y0 - 3.4, "Paving", 0.0, 2.0)
    for (a0, a1) in ((-24.0, DOOR[0] - 1.2), (DOOR[1] + 1.2, GX0 - 0.4)):
        B("Sill", a0, a1, -1.4, -0.4, 0.0, 1.2, "lowWall")
        x = a0 + 0.3
        while x < a1 - 0.1:
            C("Metal", (x, -0.9, 1.2), (x, -0.9, 3.6), 0.06, 6, "railing")
            x += 0.5
        B("Metal", a0, a1, -0.98, -0.82, 3.3, 3.4, "railBar")
        col(a0, a1, -1.4, -0.4, 0, 3.6, "railing")
    flower_bed(-9.6, DOOR[0] - 1.2, Y0 - 3.0, Y0 - 0.4, seed=42)
    flower_bed(-23.5, BX0 - 0.4, Y0 - 3.0, Y0 - 0.4, seed=43)
    hedge(-25.0, -23.6, -1.6, 46.0, 3.4)
    boxmark("interior", X0 + T, X1 - T, Y0 + T, Y1 - T, FF, EAVE, room="house")
    return dict(views={"front": ((-40, -40, 26), (-8, 22, 12), 28), "living": ((-8.5, 22.0, 7.0), (-19, 15, 3), 18),
                       "kitchen": ((-9.5, 25.0, 7.0), (-17, 37, 3.5), 18), "hall": ((-0.5, 11.5, 7.0), (-4, 34, 9), 18),
                       "bed": ((-9.0, 22.5, F1 + 7.0), (-18, 15, F1 + 2), 18), "study": ((-6.5, 21.5, F1 + 7), (0, 12, F1 + 3), 18),
                       "bath": ((-9.5, 24.5, F1 + 7.5), (-18, 37, F1 + 2), 18)})


# ======================================================================== 3  HILLSIDE MODERN ($120K)
def modern():
    groups({"Wall": ("plaster", 6.0, (0.90, 0.89, 0.86)), "Wall2": ("plaster", 6.0, (0.90, 0.89, 0.86)),
            "Timber": ("oak", 4.0, (0.16, 0.13, 0.11)), "Trim": ("paint", 2.0, (0.04, 0.04, 0.045)),
            "Sill": ("concrete", 6.0, (0.58, 0.57, 0.55)), "FrontDoor": ("oak", 4.0, (0.45, 0.34, 0.24)),
            "Floor": ("oak", 6.0, (0.95, 0.86, 0.72)), "Plaster": ("plaster", 6.0, (0.92, 0.91, 0.88)),
            "Cabinet": ("paint", 2.0, (0.16, 0.17, 0.17)), "Worktop": ("marble", 4.0, (0.95, 0.95, 0.94)),
            "Fabric": ("canvas", 3.0, (0.55, 0.53, 0.48)), "Fabric2": ("canvas", 3.0, (0.20, 0.24, 0.22)),
            "Wood": ("oak", 6.0, (0.85, 0.70, 0.52)), "Rug": ("carpet", 4.0, (0.48, 0.46, 0.42)), "Rug2": ("carpet", 4.0, (0.30, 0.29, 0.27)),
            "GarageDoor1": ("oak", 3.0, (0.16, 0.13, 0.11)), "Skirt": ("paint", 2.0, (0.92, 0.91, 0.88))})
    FF, T, H = 1.0, 1.0, 12.0
    X0, X1, Y0, Y1 = -28.0, 4.0, 12.0, 38.0
    ROOF = FF + H + 0.3
    B("Ref", -0.5, 0.5, -0.5, 0.5, -3.0, -2.0, "ref")
    K.point("lot", 0, 20, 0, w=62, d=48)
    boxmark("pad", -31, 31, -2, 46, -10, 0)
    B("Sill", X0 - 0.3, X1 + 0.3, Y0 - 0.3, Y1 + 0.3, -8.0, FF, "plinth"); col(X0, X1, Y0, Y1, -8, FF, "plinth")
    slab("Floor", X0 + T, X1 - T, Y0 + T, Y1 - T, FF - 0.1, FF, "floor")
    slab("Tile", -10.0, X1 - T, 25.3, Y1 - T, FF, FF + 0.02, "bathFloor")
    slab("Ceiling", X0 + T, X1 - T, Y0 + T, Y1 - T, FF + H, FF + H + 0.3, "ceiling")
    # ---- walls: white render to the street with a timber-clad block, timber elsewhere, big black-framed glazing
    DOOR = (-11.0, -7.0)
    front = [(DOOR[0], DOOR[1], FF, FF + 9.6, "door"), (-26.0, -14.0, FF + 0.4, FF + 10.4), (-4.0, 2.4, FF + 3.6, FF + 10.4)]
    wall("x", Y0 + T / 2, X0, X1, 0, ROOF, T, front, out="Wall", inside=1)
    window("x", Y0 + T / 2, -26.0, -14.0, FF + 0.4, FF + 10.4, T, rows=1, cols=4, frame="Trim", sill=None, inside=1, curtains="Fabric")
    window("x", Y0 + T / 2, -4.0, 2.4, FF + 3.6, FF + 10.4, T, rows=1, cols=2, frame="Trim", sill="Sill", inside=1)
    door("x", Y0 + T / 2, DOOR[0], DOOR[1], FF, FF + 9.6, leaf="FrontDoor", frame="Trim", inside=1, panels=False, key="front", swing=1)
    boxmark("locks", DOOR[0], DOOR[1], Y0 - 0.2, Y0 + T + 0.2, FF, FF + 9.6, door="front")
    # the timber-clad volume around the entrance: vertical boards on the render
    for k in range(int((X1 - (DOOR[1] + 0.6)) / 0.6) + 1):
        x = DOOR[1] + 0.6 + k * 0.6
        if x < X1 - 0.2 and not (-4.1 < x < 2.5):
            B("Timber", x - 0.25, x + 0.25, Y0 - 0.15, Y0, 0.0, ROOF, "board")
    back = [(-25.0, -13.0, FF + 0.4, FF + 10.4), (-6.0, 1.0, FF + 8.0, FF + 10.4)]
    wall("x", Y1 - T / 2, X0, X1, 0, ROOF, T, back, out="Timber", inside=-1)
    window("x", Y1 - T / 2, -25.0, -13.0, FF + 0.4, FF + 10.4, T, rows=1, cols=3, frame="Trim", sill=None, inside=-1, curtains="Fabric2")
    window("x", Y1 - T / 2, -6.0, 1.0, FF + 8.0, FF + 10.4, T, rows=1, cols=3, frame="Trim", sill=None, inside=-1)
    wall("y", X0 + T / 2, Y0, Y1, 0, ROOF, T, [(15.0, 22.0, FF + 3.0, FF + 10.4)], out="Timber", inside=1)
    window("y", X0 + T / 2, 15.0, 22.0, FF + 3.0, FF + 10.4, T, rows=1, cols=2, frame="Trim", sill="Sill", inside=1)
    wall("y", X1 - T / 2, Y0, Y1, 0, ROOF, T, [], out="Wall", inside=-1)
    # horizontal timber cladding lines on the timber walls (shadow gaps)
    for z in [0.6 + k * 0.8 for k in range(int(ROOF / 0.8))]:
        B("Trim", X0 - 0.52, X0 - 0.48, Y0, Y1, z, z + 0.06, "gap")
    flat_roof(X0, X1, Y0, Y1, ROOF, g="RoofFlat", over=2.4, fascia="Trim", t=0.8)
    for x in (-24.0, -16.0, -8.0, 0.0):
        for y in (Y0 - 1.4,):
            downlight(x, y, ROOF - 0.0)
    # ---- partitions: living | bedroom + bathroom at the back
    wall("x", 25.0, X0 + T, X1 - T, FF, FF + H, 0.6, [(-16.0, -12.0, FF, FF + 9.0, "door")], out="Plaster", inn=None)
    door("x", 25.0, -16.0, -12.0, FF, FF + 9.0, leaf=None, frame="Trim", t=0.6)
    wall("y", -10.0, 25.3, Y1 - T, FF, FF + H, 0.6, [(30.0, 34.0, FF, FF + 9.0, "door")], out="Plaster", inn=None)
    door("y", -10.0, 30.0, 34.0, FF, FF + 9.0, leaf=None, frame="Trim", t=0.6)
    skirting(X0 + T, X1 - T, Y0 + T, 24.7, FF, h=0.3)
    # ---- living: TV wall, sofa, armchairs, rug, lamps, the PC desk against the partition
    with at(X0 + T, 18.5, FF, -90):
        tv_unit(8.0)
    with at(-19.5, 18.5, FF):
        rug(10.0, 8.0)
    with at(-15.0, 18.5, FF, 90):
        sofa(9.0, 3.8, fab="Fabric", cushions=True, throw="Throw")
    with at(-21.0, 18.5, FF, -90):
        coffee_table(4.4, 2.6, "Wood")
    with at(-21.5, 14.6, FF):
        armchair("Fabric2")
    floor_lamp(-15.4, 23.6)
    with at(-26.2, 23.6, FF):
        plant(0, 0, 5.0, seed=51)
    mark("pcs", -22.0, 25.0 - 0.3 - 2.9, FF, facing=(0, 1))
    with at(-22.0, 24.7, FF + 8.4, 180):
        art(4.0, 2.4)
    for (x, y) in ((-20.0, 16.0), (-20.0, 21.0)):
        downlight(x, y, FF + H)
    # ---- kitchen: a black run along the partition, a marble island with stools
    with at(-3.0, 24.7, FF, 180):
        kitchen_run(12.0, coffee=True, fridge=True, upper=False)
    with at(-3.0, 19.6, FF, 180):
        island(7.0, 3.2, stools=3)
    for x in (-5.5, -0.5):
        pendant(x, 19.6, FF + H, 3.4, wide=0.7)
    with at(-8.4, 13.6, FF):
        plant(0, 0, 3.5, seed=52, big=False)
    # ---- bedroom
    with at(-18.5, Y1 - T - 4.8, FF, 180):
        bed(7.4, 9.2, head="Fabric2")
    for x in (-23.4, -13.6):
        with at(x, Y1 - T - 1.0, FF, 180):
            nightstand()
    with at(X0 + T + 1.2, 30.5, FF, -90):
        wardrobe(7.0, 9.0, 2.2)
    with at(-18.5, 30.0, FF):
        rug(8.0, 5.0, "Rug2", "Rug")
    pendant(-18.5, 31.0, FF + H, 2.4)
    # ---- en-suite bathroom
    for (a0, a1, b0, b1) in ((-9.7, X1 - T, Y1 - T - 0.06, Y1 - T), (X1 - T - 0.06, X1 - T, 25.3, Y1 - T)):
        B("Tile", a0, a1, b0, b1, FF, FF + H, "wallTile")
    with at(-3.4, Y1 - T, FF, 180):
        bath(7.0, 3.2)
    with at(X1 - T, 29.0, FF, 90):
        basin()
    with at(X1 - T, 34.6, FF, 90):
        toilet()
    with at(-9.7, 25.3, FF):
        shower(3.4, 3.4)
    downlight(-3.0, 30.0, FF + H); downlight(-3.0, 35.0, FF + H)
    # ---- double garage, timber-clad, flat roof
    GX0, GX1, GY0, GY1 = 6.0, 30.0, 10.0, 38.0
    GH = 11.4
    B("Concrete", GX0, GX1, GY0, GY1, -8.0, 0.4, "garageSlab"); col(GX0, GX1, GY0, GY1, -8, 0.4, "garageSlab")
    wall("x", GY0 + 0.5, GX0, GX1, 0.4, GH, 1.0, [(GX0 + 2.0, GX1 - 2.0, 0.4, 9.8, "door")], out="Timber", inn="Wall2", inside=1)
    wall("x", GY1 - 0.5, GX0, GX1, 0.4, GH, 1.0, [], out="Timber", inn="Wall2", inside=-1)
    wall("y", GX0 + 0.5, GY0, GY1, 0.4, GH, 1.0, [], out="Timber", inn="Wall2", inside=1)
    wall("y", GX1 - 0.5, GY0, GY1, 0.4, GH, 1.0, [(20.0, 28.0, 6.0, 9.4)], out="Timber", inn="Wall2", inside=-1)
    window("y", GX1 - 0.5, 20.0, 28.0, 6.0, 9.4, 1.0, rows=1, cols=3, frame="Trim", sill=None, inside=-1)
    garage_door(GX0 + 2.0, GX1 - 2.0, 0.4, 9.8, GY0 + 0.3, "GarageDoor1", ribs=True)
    boxmark("locks", GX0 + 2.0, GX1 - 2.0, GY0 - 0.2, GY0 + 1.2, 0.4, 9.8, door="garage1")
    flat_roof(GX0, GX1, GY0, GY1, GH, g="RoofFlat", over=1.2, fascia="Trim", t=0.8)
    slab("Wall2", GX0 + 1, GX1 - 1, GY0 + 1, GY1 - 1, GH - 0.3, GH, "garageCeiling")
    for x in (12.0, 24.0):
        for y in (17.0, 31.0):
            B("Bulb", x - 1.8, x + 1.8, y - 0.15, y + 0.15, GH - 0.75, GH - 0.6, "tube")
            mark("garageLights", x, y, GH - 0.9)
    mark("bays", 12.0, 24.0, 0.4, facing=(0, -1)); mark("bays", 24.0, 24.0, 0.4, facing=(0, -1))
    B("Black", GX1 - 2.2, GX1 - 1.0, 30.0, 36.0, 0.4, 7.4, "cabinet"); col(GX1 - 2.2, GX1 - 1.0, 30.0, 36.0, 0, 7.4, "cabinet")
    boxmark("interior", GX0 + 1, GX1 - 1, GY0 + 1, GY1 - 1, 0.4, GH, room="garage")
    # ---- outside: a concrete terrace and steps, gravel strip with grasses, the driveway
    B("Concrete", -26.0, -4.0, Y0 - 4.0, Y0, 0.0, FF - 0.05, "terrace"); col(-26.0, -4.0, Y0 - 4.0, Y0, 0, FF, "terrace"); boxmark("paved", -26.0, -4.0, Y0 - 4.0, Y0, -1.0, 0.0)
    B("Concrete", DOOR[0] - 1.0, DOOR[1] + 1.0, Y0 - 6.0, Y0 - 4.0, 0.0, FF * 0.5, "step")
    B("Concrete", GX0 + 0.5, GX1 - 0.5, -16.0, GY0, -0.6, 0.3, "driveway"); boxmark("paved", GX0 + 0.5, GX1 - 0.5, -16.0, GY0, -1.0, 0.0); col(GX0 + 0.5, GX1 - 0.5, -16.0, GY0, -0.6, 0.3, "driveway")
    path_slabs(DOOR[0] - 0.2, DOOR[1] + 0.2, -16.0, Y0 - 6.0, "Paving", 0.0, 2.0)
    flower_bed(-29.0, -26.4, Y0 - 4.0, Y1, seed=53)
    flower_bed(X1 + 0.2, GX0 - 0.2, Y0, Y1 - 2.0, seed=54) if False else None
    for (x, y) in ((-28.0, 6.0), (-17.0, 6.0), (-6.0, 6.0)):
        with at(x, y, 0):
            plant(0, 0, 4.0, seed=int(x * -3 + 60))
    lantern_post(DOOR[1] + 1.8, Y0 - 5.0, h=6.0) if False else None
    mark("outside", DOOR[0] - 0.6, Y0 - 0.4, FF + 8.0)
    boxmark("interior", X0 + T, X1 - T, Y0 + T, Y1 - T, FF, FF + H, room="house")
    return dict(views={"front": ((-48, -38, 22), (-6, 22, 6), 26), "living": ((-4, 14.5, 7.5), (-26, 22, 3.5), 18),
                       "kitchen": ((-22, 15, 7.5), (-2, 23, 4), 20), "bed": ((-11.5, 27.0, 8.5), (-21, 35, 3), 18),
                       "bath": ((-8.4, 26.8, 8.0), (2, 35, 3), 18), "garage": ((18, 12.5, 8.5), (18, 34, 3), 22)})


# ======================================================================== shared: pool + loungers
def pool(x0, x1, y0, y1, depth=5.0, steps_at="x0"):
    """A sunken pool: tiled floor and walls, a stone coping, steps in at one end. The water itself is Roblox terrain
    water (marker 'pools': the inside box from the floor to just under the coping), so you really swim in it."""
    zf = -depth
    B("PoolTile", x0, x1, y0, y1, zf - 0.6, zf, "poolFloor")
    for (a0, a1, b0, b1) in ((x0 - 0.8, x1 + 0.8, y0 - 0.8, y0), (x0 - 0.8, x1 + 0.8, y1, y1 + 0.8), (x0 - 0.8, x0, y0, y1), (x1, x1 + 0.8, y0, y1)):
        B("PoolTile", a0, a1, b0, b1, zf - 0.6, 0.0, "poolWall")
        col(a0, a1, b0, b1, zf - 0.6, 0.0, "poolWall")
    col(x0, x1, y0, y1, zf - 1.0, zf, "poolFloor")
    for (a0, a1, b0, b1) in ((x0 - 1.6, x1 + 1.6, y0 - 1.6, y0), (x0 - 1.6, x1 + 1.6, y1, y1 + 1.6), (x0 - 1.6, x0, y0, y1), (x1, x1 + 1.6, y0, y1)):
        B("Stone", a0, a1, b0, b1, 0.0, 0.3, "coping")
    # a dark band at the waterline and a lane line on the floor
    for (a0, a1, b0, b1) in ((x0, x1, y0, y0 + 0.05), (x0, x1, y1 - 0.05, y1), (x0, x0 + 0.05, y0, y1), (x1 - 0.05, x1, y0, y1)):
        B("Black", a0, a1, b0, b1, -1.2, -0.9, "waterline")
    B("Black", x0 + 1.5, x1 - 1.5, (y0 + y1) / 2 - 0.15, (y0 + y1) / 2 + 0.15, zf, zf + 0.02, "lane")
    # steps down at one end
    n = 5
    for k in range(n):
        if steps_at == "x0":
            B("PoolTile", x0, x0 + 1.4 * (n - k), y0, y0 + 4.0, zf, -(k + 1) * depth / (n + 0.5), "poolStep")
            col(x0, x0 + 1.4 * (n - k), y0, y0 + 4.0, zf, -(k + 1) * depth / (n + 0.5), "poolStep")
    # a stainless ladder at the deep end
    for dy in (-0.8, 0.8):
        yy = (y0 + y1) / 2 + dy
        C("Steel", (x1 - 0.3, yy, -3.0), (x1 - 0.3, yy, 0.0), 0.08, 8, "ladder")
        C("Steel", (x1 - 0.3, yy, 0.0), (x1 + 0.6, yy, 0.9), 0.08, 8, "ladder")
        C("Steel", (x1 + 0.6, yy, 0.9), (x1 + 1.1, yy, 0.3), 0.08, 8, "ladder")
    for z in (-2.4, -1.4, -0.4):
        C("Steel", (x1 - 0.35, (y0 + y1) / 2 - 0.8, z), (x1 - 0.35, (y0 + y1) / 2 + 0.8, z), 0.06, 6, "rung")
    boxmark("pools", x0 + 0.2, x1 - 0.2, y0 + 0.2, y1 - 0.2, zf + 0.05, -0.55)


def lounger(fab="Bedding", wood="Wood"):
    """A sun lounger along +Y (back raised at -Y)."""
    B(wood, -1.1, 1.1, -3.4, 3.4, 0.6, 0.9, "frame")
    legs4(wood, 2.2, 6.6, 0.6, 0.1, 0.2)
    B(fab, -1.0, 1.0, -0.6, 3.3, 0.9, 1.25, "cushion", bev=0.1)
    with at(0, -1.6, 0.9):
        K.prism_yz(fab, [(-1.8, 2.2), (-1.6, 2.4), (1.0, 0.35), (1.0, 0.0)], -1.0, 1.0, "back")
    mark("seats", 0, 0.8, 1.0, facing=(0, 1))
    col(-1.1, 1.1, -3.4, 3.4, 0, 1.25, "lounger")


def parasol(x, y):
    C("Metal", (x, y, 0), (x, y, 7.5), 0.08, 8, "pole")
    K.lathe("Bedding", [(0.0, 8.2), (4.0, 7.0), (4.0, 6.85)], (x, y, 0), 16, "canopy", caps=False)
    K.lathe("Bedding", [(4.0, 6.85), (0.0, 8.05)], (x, y, 0), 16, "canopyIn", caps=False)
    C("Stone", (x, y, 0), (x, y, 0.4), 0.8, 14, "base")


# ======================================================================== 4  GLASS HOUSE ($350K)
def glasshouse():
    groups({"Wall": ("stone", 5.0, (0.74, 0.70, 0.64)), "Wall2": ("plaster", 6.0, (0.90, 0.89, 0.86)),
            "Trim": ("paint", 2.0, (0.035, 0.035, 0.04)), "Sill": ("stone", 5.0, (0.80, 0.77, 0.72)),
            "FrontDoor": ("oak", 4.0, (0.50, 0.38, 0.26)), "Floor": ("stone", 6.0, (0.86, 0.84, 0.80)),
            "Plaster": ("plaster", 6.0, (0.92, 0.91, 0.88)), "Cabinet": ("oak", 5.0, (0.70, 0.56, 0.42)),
            "Worktop": ("marble", 4.0, (0.20, 0.20, 0.21)), "Fabric": ("canvas", 3.0, (0.82, 0.80, 0.74)),
            "Fabric2": ("canvas", 3.0, (0.30, 0.22, 0.16)), "Wood": ("walnut", 6.0, (0.62, 0.48, 0.38)),
            "Rug": ("carpet", 4.0, (0.70, 0.67, 0.60)), "Rug2": ("carpet", 4.0, (0.45, 0.42, 0.38)),
            "GarageDoor1": ("brushed", 3.0, (0.22, 0.22, 0.23)), "Skirt": ("paint", 2.0, (0.86, 0.84, 0.80)),
            "RoofFlat": ("concrete", 8.0, (0.32, 0.32, 0.33))})
    FF, T, H = 1.0, 1.0, 12.5
    X0, X1, Y0, Y1 = -2.0, 29.0, 18.0, 44.0
    ROOF = FF + H + 0.3
    B("Ref", -0.5, 0.5, -0.5, 0.5, -3.0, -2.0, "ref")
    K.point("lot", 0, 22, 0, w=62, d=48)
    boxmark("pad", -31, 31, -2, 46, -10, 0)
    # ---- terrace + plinth
    B("Stone", -3.0, 30.0, 0.0, Y0, -0.4, 0.0, "terrace") if False else None
    B("Sill", X0 - 0.3, X1 + 0.3, Y0 - 0.3, Y1 + 0.3, -8.0, FF, "plinth"); col(X0, X1, Y0, Y1, -8, FF, "plinth")
    slab("Floor", X0 + T, X1 - T, Y0 + T, Y1 - T, FF - 0.1, FF, "floor")
    slab("Ceiling", X0 + T, X1 - T, Y0 + T, Y1 - T, FF + H, FF + H + 0.3, "ceiling")
    # ---- glass on three sides (thin black frames, mullions every ~4), a stone wall to the west
    DOOR = (6.0, 10.0)
    GZ = (FF, FF + H - 0.4)
    wall("x", Y0 + T / 2, X0, X1, 0, ROOF, T, [(X0 + 1.2, DOOR[0] - 0.3, GZ[0], GZ[1]), (DOOR[0], DOOR[1], FF, FF + 9.6, "door"), (DOOR[1] + 0.3, X1 - 1.2, GZ[0], GZ[1])], out="Wall", inside=1)
    window("x", Y0 + T / 2, X0 + 1.2, DOOR[0] - 0.3, GZ[0], GZ[1], T, rows=1, cols=2, frame="Trim", sill=None, inside=1)
    window("x", Y0 + T / 2, DOOR[1] + 0.3, X1 - 1.2, GZ[0], GZ[1], T, rows=1, cols=5, frame="Trim", sill=None, inside=1, curtains="Fabric")
    door("x", Y0 + T / 2, DOOR[0], DOOR[1], FF, FF + 9.6, leaf="FrontDoor", frame="Trim", inside=1, panels=False, key="front", swing=1)
    B("Glass", DOOR[0], DOOR[1], Y0 + 0.4, Y0 + 0.45, FF + 9.6, GZ[1], "transom")
    boxmark("locks", DOOR[0], DOOR[1], Y0 - 0.2, Y0 + T + 0.2, FF, FF + 9.6, door="front")
    wall("x", Y1 - T / 2, X0, X1, 0, ROOF, T, [(X0 + 1.2, X1 - 1.2, GZ[0], GZ[1])], out="Wall", inside=-1)
    window("x", Y1 - T / 2, X0 + 1.2, X1 - 1.2, GZ[0], GZ[1], T, rows=1, cols=7, frame="Trim", sill=None, inside=-1, curtains="Fabric")
    wall("y", X1 - T / 2, Y0, Y1, 0, ROOF, T, [(Y0 + 1.2, Y1 - 1.2, GZ[0], GZ[1])], out="Wall", inside=-1)
    window("y", X1 - T / 2, Y0 + 1.2, Y1 - 1.2, GZ[0], GZ[1], T, rows=1, cols=6, frame="Trim", sill=None, inside=-1)
    wall("y", X0 + T / 2, Y0, Y1, 0, ROOF, T, [], out="Wall", inn="Wall", inside=1)
    flat_roof(X0, X1, Y0, Y1, ROOF, g="RoofFlat", over=4.0, fascia="Trim", t=1.0)
    for x in range(int(X0) + 2, int(X1) + 2, 6):
        downlight(x, Y0 - 2.2, ROOF)
    # ---- inside: a stone spine wall with the fireplace between the living room and the bedroom wing
    wall("x", 33.5, X0 + T, X1 - T, FF, FF + H, 0.8, [(6.0, 10.0, FF, FF + 9.2, "door"), (17.0, 21.0, FF, FF + 9.2, "door")], out="Wall", inn=None)
    for (a0, a1) in ((6.0, 10.0), (17.0, 21.0)):
        door("x", 33.5, a0, a1, FF, FF + 9.2, leaf=None, frame="Trim", t=0.8)
    wall("y", 16.0, 33.9, Y1 - T, FF, FF + H, 0.6, [], out="Wall2", inn=None)
    wall("y", 22.3, 33.9, Y1 - T, FF, FF + H, 0.6, [(36.5, 40.5, FF, FF + 9.0, "door")], out="Wall2", inn=None)
    door("y", 22.3, 36.5, 40.5, FF, FF + 9.0, leaf=None, frame="Trim", t=0.6)
    # ---- living (west half of the front)
    with at(X0 + T, 26.0, FF, -90):
        fireplace(7.0, g="Stone")
    with at(X0 + T + 0.3, 26.0, FF + 8.2, -90):
        art(5.0, 3.0)
    with at(6.0, 26.0, FF):
        rug(11.0, 9.0)
    with at(10.0, 26.0, FF, 90):
        sofa(9.0, 3.8)
    with at(4.0, 26.0, FF, -90):
        coffee_table(4.6, 2.6)
    for y in (20.6, 31.4):
        with at(4.0, y, FF, 0 if y < 26 else 180):
            armchair("Fabric2")
    floor_lamp(12.6, 31.8)
    with at(0.4, 19.4, FF):
        plant(0, 0, 5.5, seed=71)
    for (x, y) in ((4, 22), (4, 30), (9, 26)):
        downlight(x, y, FF + H)
    # ---- kitchen + dining (east half of the front)
    with at(21.0, 33.1, FF, 180):
        kitchen_run(13.0, coffee=True, fridge=True, upper=False)
    with at(21.0, 27.6, FF, 180):
        island(8.0, 3.4, stools=3)
    with at(21.0, 21.0, FF):
        dining(7.0, 3.6, n_side=2, ends=False) if False else None
    for x in (18.0, 24.0):
        pendant(x, 27.6, FF + H, 3.6, wide=0.75)
    with at(27.4, 20.0, FF):
        plant(0, 0, 4.5, seed=72)
    # ---- bedroom wing (back west) + bathroom (back east of the spine)
    with at(X0 + T + 4.8, 39.0, FF, -90):
        bed(7.6, 9.4, head="Fabric2")
    for y in (34.9, 43.1 - 0.0):
        with at(X0 + T + 1.0, y if y < 40 else 42.4, FF, -90):
            nightstand()
    with at(13.0, 39.0, FF, 90):
        dresser(4.6, mirror=False)
    with at(7.0, 39.0, FF):
        rug(8.0, 6.0, "Rug2", "Rug")
    pendant(6.0, 39.0, FF + H, 2.6)
    # the study (back, between the bedroom and the bathroom) with the PC
    mark("pcs", 19.2, Y1 - T - 0.2 - 2.9, FF, facing=(0, 1))
    with at(16.3, 37.0, FF, -90):
        bookshelf(3.6, 8.0, 1.0, seed=12)
    pendant(19.2, 37.5, FF + H, 2.6, wide=0.8)
    # the bathroom (back east): stone tiles, a bath under the back glass, a basin, a toilet
    for (a0, a1, b0, b1) in ((22.6, X1 - T, 33.9, 33.96), (22.6, 22.66, 33.9, Y1 - T)):
        B("Tile", a0, a1, b0, b1, FF, FF + H, "wallTile")
    slab("Tile", 22.6, X1 - T, 33.9, Y1 - T, FF, FF + 0.02, "bathFloor")
    with at(25.3, Y1 - T, FF, 180):
        bath(5.0, 3.0)
    with at(22.6, 37.0, FF, -90):
        basin()
    with at(26.4, 33.9, FF):
        toilet()
    downlight(25.0, 38.0, FF + H)
    boxmark("interior", X0 + T, X1 - T, Y0 + T, Y1 - T, FF, FF + H, room="house")
    # ---- stone-clad double garage (west)
    GX0, GX1, GY0, GY1 = -29.0, -5.0, 8.0, 34.0
    GH = 11.4
    B("Concrete", GX0, GX1, GY0, GY1, -8.0, 0.4, "garageSlab"); col(GX0, GX1, GY0, GY1, -8, 0.4, "garageSlab")
    wall("x", GY0 + 0.5, GX0, GX1, 0.4, GH, 1.0, [(GX0 + 2.0, GX1 - 2.0, 0.4, 9.8, "door")], out="Wall", inn="Wall2", inside=1)
    wall("x", GY1 - 0.5, GX0, GX1, 0.4, GH, 1.0, [], out="Wall", inn="Wall2", inside=-1)
    wall("y", GX0 + 0.5, GY0, GY1, 0.4, GH, 1.0, [], out="Wall", inn="Wall2", inside=1)
    wall("y", GX1 - 0.5, GY0, GY1, 0.4, GH, 1.0, [], out="Wall", inn="Wall2", inside=-1)
    garage_door(GX0 + 2.0, GX1 - 2.0, 0.4, 9.8, GY0 + 0.3, "GarageDoor1")
    boxmark("locks", GX0 + 2.0, GX1 - 2.0, GY0 - 0.2, GY0 + 1.2, 0.4, 9.8, door="garage1")
    flat_roof(GX0, GX1, GY0, GY1, GH, g="RoofFlat", over=1.5, fascia="Trim", t=0.9)
    slab("Wall2", GX0 + 1, GX1 - 1, GY0 + 1, GY1 - 1, GH - 0.3, GH, "garageCeiling")
    for x in (GX0 + 6.0, GX1 - 6.0):
        for y in (15.0, 28.0):
            B("Bulb", x - 1.8, x + 1.8, y - 0.15, y + 0.15, GH - 0.75, GH - 0.6, "tube")
            mark("garageLights", x, y, GH - 0.9)
    mark("bays", GX0 + 6.0, 21.0, 0.4, facing=(0, -1)); mark("bays", GX1 - 6.0, 21.0, 0.4, facing=(0, -1))
    boxmark("interior", GX0 + 1, GX1 - 1, GY0 + 1, GY1 - 1, 0.4, GH, room="garage")
    # ---- the pool terrace in front of the glass
    B("Stone", -1.0, 30.0, 0.0, Y0 - 0.3, -0.5, 0.0, "terraceSlab") if False else None
    pool(2.0, 26.0, 4.0, 12.0, depth=5.0)
    boxmark("paved", 0.0, 28.0, 2.0, Y0, -1.0, 0.0)
    for k in range(3):
        with at(5.0 + k * 3.4, 15.2, 0.0, 180):
            lounger()
    parasol(17.0, 15.4)
    for (x, y) in ((28.8, 2.0), (0.0, 2.0)):
        with at(x, y, 0):
            plant(0, 0, 4.5, seed=int(x) + 80)
    B("Concrete", GX0 + 0.5, GX1 - 0.5, -16.0, GY0, -0.6, 0.3, "driveway"); boxmark("paved", GX0 + 0.5, GX1 - 0.5, -16.0, GY0, -1.0, 0.0); col(GX0 + 0.5, GX1 - 0.5, -16.0, GY0, -0.6, 0.3, "driveway")
    path_slabs(DOOR[0], DOOR[1], -16.0, 0.0, "Paving", 0.0, 2.0) if False else None
    path_slabs(-3.5, -0.5, -16.0, Y0 - 0.2, "Paving", 0.0, 2.0)
    path_slabs(-0.5, DOOR[1], Y0 - 3.0, Y0 - 0.2, "Paving", 0.0, 2.0)
    hedge(30.0, 31.4, -1.6, 46.0, 4.0)
    mark("outside", DOOR[0] - 0.8, Y0 - 0.4, FF + 8.0)
    return dict(views={"front": ((42, -34, 22), (6, 22, 4), 26), "living": ((14.5, 20.0, 7.5), (-1, 28, 3.5), 18),
                       "kitchen": ((3, 20.5, 7.5), (24, 31, 4), 20), "bed": ((12.5, 35.5, 8.5), (0, 41, 3), 18),
                       "pool": ((14, -10, 10), (14, 9, -1), 24)})


# ======================================================================== 5  SUMMIT ESTATE ($1.5M)
def column(x, y, z0, z1, r=0.75, g="Sill"):
    B(g, x - r - 0.25, x + r + 0.25, y - r - 0.25, y + r + 0.25, z0, z0 + 0.8, "plinth")
    K.lathe(g, [(r, z0 + 0.8), (r * 0.92, z1 - 1.0), (r * 1.05, z1 - 0.7), (r * 1.25, z1 - 0.4)], (x, y, 0), 24, "shaft", caps=False)
    B(g, x - r - 0.35, x + r + 0.35, y - r - 0.35, y + r + 0.35, z1 - 0.4, z1, "capital")
    col(x - r, x + r, y - r, y + r, z0, z1, "column")


def estate():
    groups({"Wall": ("stone", 6.0, (0.86, 0.82, 0.74)), "Trim": ("paint", 2.0, (0.92, 0.90, 0.85)),
            "Sill": ("stone", 4.0, (0.92, 0.89, 0.82)), "FrontDoor": ("paint", 2.0, (0.03, 0.05, 0.04)),
            "Floor": ("oak", 6.0, (0.70, 0.54, 0.38)), "Plaster": ("plaster", 6.0, (0.90, 0.88, 0.82)),
            "Cabinet": ("paint", 2.0, (0.30, 0.34, 0.32)), "Worktop": ("marble", 4.0, (0.95, 0.94, 0.92)),
            "Fabric": ("canvas", 3.0, (0.22, 0.16, 0.12)), "Fabric2": ("canvas", 3.0, (0.46, 0.10, 0.10)),
            "Leather": ("canvas", 3.0, (0.20, 0.10, 0.06)), "Wood": ("walnut", 6.0, (0.62, 0.46, 0.34)),
            "Rug": ("carpet", 4.0, (0.36, 0.12, 0.10)), "Rug2": ("carpet", 4.0, (0.70, 0.60, 0.42)),
            "Stair": ("walnut", 6.0, (0.70, 0.52, 0.38)), "Carpet": ("carpet", 6.0, (0.42, 0.16, 0.14)),
            "GarageDoor1": ("paint", 2.0, (0.05, 0.08, 0.06)), "GarageDoor2": ("paint", 2.0, (0.05, 0.08, 0.06)),
            "Skirt": ("paint", 2.0, (0.92, 0.90, 0.85))})
    FF, T = 1.6, 1.2
    X0, X1, Y0, Y1 = -16.0, 32.0, 26.0, 58.0
    H0 = 13.0
    F1 = FF + H0 + 0.6
    H1 = 12.0
    EAVE = F1 + H1 + 0.4
    XC = (X0 + X1) / 2                     # 8
    B("Ref", -0.5, 0.5, -0.5, 0.5, -3.0, -2.0, "ref")
    K.point("lot", 0, 42, 0, w=100, d=92)
    boxmark("pad", -50, 50, -2, 90, -10, 0)
    B("Sill", X0 - 0.5, X1 + 0.5, Y0 - 0.5, Y1 + 0.5, -8.0, FF, "plinth"); col(X0, X1, Y0, Y1, -8, FF, "plinth")
    # ---- floors (first floor with the stairwell over the upper flight)
    slab("Floor", X0 + T, X1 - T, Y0 + T, Y1 - T, FF - 0.1, FF, "floor0")
    SX0, SX1, SY0 = XC - 2.8, XC + 2.8, 31.0
    n = int(round((F1 - FF) / 0.7))
    sy1 = SY0 + n * 1.1
    for (a0, a1, b0, b1) in ((X0 + T, X1 - T, Y0 + T, 41.0), (X0 + T, SX0, 41.0, sy1), (SX1, X1 - T, 41.0, sy1), (X0 + T, X1 - T, sy1, Y1 - T)):
        slab("Floor", a0, a1, b0, b1, F1 - 0.6, F1, "floor1")
        slab("Ceiling", a0, a1, b0, b1, F1 - 0.9, F1 - 0.6, "ceiling0")
        col(a0, a1, b0, b1, F1 - 0.6, F1, "floor1")
    slab("Carpet", X0 + T, -0.6, Y0 + T, 42.0, F1, F1 + 0.02, "bedCarpet")
    slab("Carpet", 16.6, X1 - T, Y0 + T, 42.0, F1, F1 + 0.02, "guestCarpet")
    slab("Tile", X0 + T, -0.6, 42.6, Y1 - T, F1, F1 + 0.02, "bathFloor")
    slab("Tile", SX0 - 3.0, SX1 + 3.0, Y0 + T, SY0 - 0.2, FF, FF + 0.02, "hallTile")
    slab("Ceiling", X0 + T, X1 - T, Y0 + T, Y1 - T, EAVE - 0.4, EAVE, "ceiling1"); col(X0, X1, Y0, Y1, EAVE - 0.4, EAVE, "ceiling")
    # ---- facade: stone, two rows of tall sashes, a central door under a portico
    DOOR = (XC - 2.6, XC + 2.6)
    W0 = (FF + 2.6, FF + 10.6); W1 = (F1 + 2.4, F1 + 9.6)
    xs = [-12.0, -5.0, 16.0, 23.0, 28.6]
    front = [(DOOR[0], DOOR[1], FF, FF + 10.4, "door")]
    for x in xs:
        front.append((x - 1.8, x + 1.8, W0[0], W0[1]))
    for x in xs + [XC]:
        front.append((x - 1.8, x + 1.8, W1[0], W1[1]))
    wall("x", Y0 + T / 2, X0, X1, 0, EAVE, T, front, inside=1)
    for x in xs:
        window("x", Y0 + T / 2, x - 1.8, x + 1.8, W0[0], W0[1], T, rows=3, cols=2, inside=1, curtains="Fabric2")
    for x in xs + [XC]:
        window("x", Y0 + T / 2, x - 1.8, x + 1.8, W1[0], W1[1], T, rows=3, cols=2, inside=1, curtains="Fabric2")
    door("x", Y0 + T / 2, DOOR[0], DOOR[1], FF, FF + 10.4, leaf="FrontDoor", inside=1, glass=False, key="front", swing=1)
    B("Brass", DOOR[0] + 0.3, DOOR[1] - 0.3, Y0 - 0.2, Y0 - 0.12, FF + 6.0, FF + 6.2, "letterbox")
    boxmark("locks", DOOR[0], DOOR[1], Y0 - 0.2, Y0 + T + 0.2, FF, FF + 10.4, door="front")
    # the portico: four columns, an entablature and a pediment, steps up
    PZ = FF + 13.0
    for x in (XC - 6.0, XC - 2.6 - 1.2, XC + 2.6 + 1.2, XC + 6.0):
        column(x, Y0 - 5.2, FF, PZ)
    B("Sill", XC - 7.4, XC + 7.4, Y0 - 6.6, Y0, PZ, PZ + 1.6, "entablature")
    K.prism_xz("Sill", [(XC - 7.8, PZ + 1.6), (XC + 7.8, PZ + 1.6), (XC, PZ + 4.6)], Y0 - 6.8, Y0, "pediment")
    K.prism_xz("Roof", [(XC - 8.2, PZ + 1.5), (XC, PZ + 4.95), (XC + 8.2, PZ + 1.5), (XC + 8.2, PZ + 1.9), (XC, PZ + 5.35), (XC - 8.2, PZ + 1.9)], Y0 - 7.0, Y0, "pedimentRoof") if False else None
    col(XC - 7.4, XC + 7.4, Y0 - 6.6, Y0, PZ, PZ + 4.6, "portico")
    B("Sill", XC - 7.6, XC + 7.6, Y0 - 7.0, Y0, 0.0, FF, "porticoFloor")
    for k in range(3):
        B("Sill", XC - 6.0 + k * 0.0, XC + 6.0, Y0 - 7.0 - (k + 1) * 1.1, Y0 - 7.0 - k * 1.1, 0.0, FF * (2 - k) / 3, "porticoStep")
    for x in (XC - 4.0, XC + 4.0):
        mark("outside", x, Y0 - 3.0, PZ - 0.6)
        C("Metal", (x, Y0 - 3.0, PZ), (x, Y0 - 3.0, PZ - 1.4), 0.04, 6, "lanternChain")
        B("Glass", x - 0.45, x + 0.45, Y0 - 3.45, Y0 - 2.55, PZ - 2.6, PZ - 1.4, "lantern")
        B("Metal", x - 0.55, x + 0.55, Y0 - 3.55, Y0 - 2.45, PZ - 1.5, PZ - 1.3, "lanternCap")
    # back + sides
    back = [(-12.0 - 1.8, -12.0 + 1.8, W0[0], W0[1]), (-5.0 - 1.8, -5.0 + 1.8, W0[0], W0[1]), (16.0 - 1.8, 16.0 + 1.8, W0[0], W0[1]),
            (23.0 - 1.8, 23.0 + 1.8, W0[0], W0[1]), (XC - 3.0, XC + 3.0, FF, FF + 10.4, "door")]
    for x in (-12.0, -5.0, 16.0, 23.0):
        back.append((x - 1.8, x + 1.8, W1[0], W1[1]))
    wall("x", Y1 - T / 2, X0, X1, 0, EAVE, T, back, inside=-1)
    for x in (-12.0, -5.0, 16.0, 23.0):
        window("x", Y1 - T / 2, x - 1.8, x + 1.8, W0[0], W0[1], T, rows=3, cols=2, inside=-1, curtains="Fabric2")
        window("x", Y1 - T / 2, x - 1.8, x + 1.8, W1[0], W1[1], T, rows=3, cols=2, inside=-1)
    window("x", Y1 - T / 2, XC - 3.0, XC + 3.0, FF, FF + 10.4, T, rows=3, cols=4, inside=-1, sill=None)   # garden doors (glazed, fixed)
    side = [(32.0, 36.0, W0[0], W0[1]), (48.0, 52.0, W0[0], W0[1]), (32.0, 36.0, W1[0], W1[1]), (48.0, 52.0, W1[0], W1[1])]
    for (xw, ins) in ((X0 + T / 2, 1), (X1 - T / 2, -1)):
        wall("y", xw, Y0, Y1, 0, EAVE, T, side, inside=ins)
        for (a0, a1, z0, z1) in side:
            window("y", xw, a0, a1, z0, z1, T, rows=3, cols=2, inside=ins)
    # quoins, string course, cornice
    for (cx, cy) in ((X0, Y0), (X1, Y0), (X0, Y1), (X1, Y1)):
        for k in range(int(EAVE / 1.8)):
            z = 0.4 + k * 1.8
            l = 2.0 if k % 2 == 0 else 1.2
            sx = 1 if cx == X0 else -1
            sy = 1 if cy == Y0 else -1
            B("Sill", min(cx, cx + sx * l), max(cx, cx + sx * l), cy - sy * 0.08 - (0.0), cy + 0.0 - sy * 0.0 + (0.0 if sy > 0 else 0.0) + (-0.08 if sy > 0 else 0.08) * 0 + (0.0), z, z + 1.6, "quoin") if False else None
            B("Sill", cx - 0.08 if sx > 0 else cx - l, cx + l if sx > 0 else cx + 0.08, cy - 0.08, cy + 0.08, z, z + 1.6, "quoinX")
            B("Sill", cx - 0.08, cx + 0.08, cy - 0.08 if sy > 0 else cy - l, cy + l if sy > 0 else cy + 0.08, z, z + 1.6, "quoinY")
    for (a0, a1, b0, b1) in ((X0 - 0.3, X1 + 0.3, Y0 - 0.3, Y0 + 0.1), (X0 - 0.3, X1 + 0.3, Y1 - 0.1, Y1 + 0.3), (X0 - 0.3, X0 + 0.1, Y0, Y1), (X1 - 0.1, X1 + 0.3, Y0, Y1)):
        B("Sill", a0, a1, b0, b1, F1 - 0.3, F1 + 0.3, "stringcourse")
        B("Sill", a0 - 0.3 if a1 - a0 > 2 else a0 - 0.3, a1 + 0.3, b0 - 0.3 if b1 - b0 < 2 else b0 - 0.3, b1 + 0.3, EAVE - 0.8, EAVE, "cornice")
    hip_roof(X0, X1, Y0, Y1, EAVE, 11.0, g="Roof", over=1.8, fascia="Sill")
    chimney(X0 + 4.0, 42.0, EAVE + 4.0, EAVE + 14.0, g="Wall", cap="Sill", w=4.0, d=3.0)
    chimney(X1 - 4.0, 42.0, EAVE + 4.0, EAVE + 14.0, g="Wall", cap="Sill", w=4.0, d=3.0)
    # ---- ground floor partitions: hall (centre) | living + dining (west) | library + kitchen (east)
    HX0, HX1 = XC - 7.0, XC + 7.0
    PZ0 = (FF, F1 - 0.9)
    wall("y", HX0, Y0 + T, Y1 - T, PZ0[0], PZ0[1], 0.7, [(28.5, 33.5, FF, FF + 9.6, "door"), (48.0, 53.0, FF, FF + 9.6, "door")], out="Plaster", inn=None)
    wall("y", HX1, Y0 + T, Y1 - T, PZ0[0], PZ0[1], 0.7, [(28.5, 33.5, FF, FF + 9.6, "door"), (48.0, 53.0, FF, FF + 9.6, "door")], out="Plaster", inn=None)
    for xw in (HX0, HX1):
        for (a0, a1) in ((28.5, 33.5), (48.0, 53.0)):
            door("y", xw, a0, a1, FF, FF + 9.6, leaf=None, t=0.7)
    wall("x", 42.0, X0 + T, HX0 - 0.35, PZ0[0], PZ0[1], 0.7, [(-10.0, -4.0, FF, FF + 9.6, "door")], out="Plaster", inn=None)
    wall("x", 42.0, HX1 + 0.35, X1 - T, PZ0[0], PZ0[1], 0.7, [(19.0, 25.0, FF, FF + 9.6, "door")], out="Plaster", inn=None)
    door("x", 42.0, -10.0, -4.0, FF, FF + 9.6, leaf=None, t=0.7); door("x", 42.0, 19.0, 25.0, FF, FF + 9.6, leaf=None, t=0.7)
    # panelling (dado) in the hall and dining room
    for (a0, a1, b0, b1) in ((HX0 + 0.35, HX0 + 0.45, Y0 + T, Y1 - T), (HX1 - 0.45, HX1 - 0.35, Y0 + T, Y1 - T)):
        B("Trim", a0, a1, b0, b1, FF, FF + 4.0, "dado")
    cornice(X0 + T, HX0 - 0.35, Y0 + T, 41.65, F1 - 0.9, h=0.6); cornice(HX1 + 0.35, X1 - T, Y0 + T, 41.65, F1 - 0.9, h=0.6)
    cornice(X0 + T, HX0 - 0.35, 42.35, Y1 - T, F1 - 0.9, h=0.6); cornice(HX1 + 0.35, X1 - T, 42.35, Y1 - T, F1 - 0.9, h=0.6)
    skirting(X0 + T, HX0 - 0.35, Y0 + T, 41.65, FF, h=0.7); skirting(HX1 + 0.35, X1 - T, Y0 + T, 41.65, FF, h=0.7)
    # ---- the hall: grand staircase rising to the back, a chandelier, a console, a round table with flowers
    stairs(SX0, SX1, SY0, FF, F1, going=1.1, g="Stair", rail="Brass")
    with at(XC, 28.6, FF):
        rug(8.0, 4.0, "Rug", "Rug2")
    pendant(XC, 30.0, F1 - 0.9, 3.4, wide=1.6)
    pendant(XC, 30.0, F1 - 0.9, 3.0, wide=1.1)
    with at(HX0 + 0.4, 37.0, FF, -90):
        pass
    # ---- living room (front west): fireplace on the west wall, two sofas, armchairs, a TV, bookshelves
    with at(X0 + T, 34.0, FF, -90):
        fireplace(8.0)
    with at(X0 + T + 0.2, 34.0, FF + 8.4, -90):
        art(6.0, 3.6)
    with at(-7.0, 34.0, FF):
        rug(13.0, 10.0)
    with at(-3.6, 34.0, FF, 90):
        sofa(9.0, 3.8, fab="Fabric", throw="Fabric2")
    with at(-7.8, 29.0, FF):
        sofa(7.0, 3.6, fab="Fabric", cushions=True)
    with at(-8.4, 34.0, FF, -90):
        coffee_table(5.0, 3.0)
    with at(-12.0, 39.0, FF, 180):
        armchair("Fabric2")
    floor_lamp(-1.6, 39.6); floor_lamp(-13.4, 28.6)
    with at(-1.6, 27.8, FF):
        plant(0, 0, 5.5, seed=91)
    pendant(-7.0, 34.0, F1 - 0.9, 3.0, wide=1.3)
    # ---- dining room (back west): a long table for eight, a sideboard, two pendants
    with at(-7.0, 50.0, FF):
        rug(14.0, 8.0, "Rug2", "Rug")
    with at(-7.0, 50.0, FF):
        dining(10.0, 3.8, n_side=3, ends=True)
    with at(X0 + T, 50.0, FF, -90):
        dresser(6.0, mirror=False)
    with at(X0 + T + 0.2, 50.0, FF + 7.6, -90):
        art(5.0, 3.0, style=1)
    for x in (-10.0, -4.0):
        pendant(x, 50.0, F1 - 0.9, 3.4)
    # ---- library (front east): the PC, two walls of books, leather chairs
    mark("pcs", 24.0, Y0 + T + 0.2 + 2.9, FF, facing=(0, -1))
    for (x, r) in ((X1 - T, 90),):
        with at(x, 31.0, FF, r):
            bookshelf(6.0, 10.0, 1.4, seed=21)
        with at(x, 37.6, FF, r):
            bookshelf(6.0, 10.0, 1.4, seed=22)
    with at(19.0, 37.0, FF, 180):
        armchair("Leather")
    with at(23.4, 37.0, FF, 180):
        armchair("Leather")
    with at(21.2, 34.0, FF):
        rug(9.0, 6.0)
    floor_lamp(17.0, 39.6)
    pendant(22.0, 33.0, F1 - 0.9, 3.0)
    # ---- kitchen (back east): a long run under the windows, an island, a breakfast table
    with at(24.0, Y1 - T, FF, 180):
        kitchen_run(14.0, coffee=True, fridge=True, upper=False)
    with at(24.0, 50.0, FF, 180):
        island(8.0, 3.4, stools=3)
    for x in (21.0, 27.0):
        pendant(x, 50.0, F1 - 0.9, 3.6, wide=0.8)
    with at(X1 - T - 1.0, 44.0, FF):
        plant(0, 0, 4.5, seed=93)
    # ---- first floor: master suite (west), guest room (east), the landing over the hall
    PZ1 = (F1, EAVE - 0.4)
    wall("y", HX0, Y0 + T, Y1 - T, PZ1[0], PZ1[1], 0.7, [(44.0, 48.0, F1, F1 + 9.0, "door")], out="Plaster", inn=None)
    wall("y", HX1, Y0 + T, Y1 - T, PZ1[0], PZ1[1], 0.7, [(44.0, 48.0, F1, F1 + 9.0, "door")], out="Plaster", inn=None)
    for xw in (HX0, HX1):
        door("y", xw, 44.0, 48.0, F1, F1 + 9.0, leaf=None, t=0.7)
    wall("x", 42.3, X0 + T, HX0 - 0.35, PZ1[0], PZ1[1], 0.7, [(-10.0, -6.0, F1, F1 + 9.0, "door")], out="Plaster", inn=None)
    door("x", 42.3, -10.0, -6.0, F1, F1 + 9.0, leaf=None, t=0.7)
    wall("x", 42.3, HX1 + 0.35, X1 - T, PZ1[0], PZ1[1], 0.7, [(20.0, 24.0, F1, F1 + 9.0, "door")], out="Plaster", inn=None)
    door("x", 42.3, 20.0, 24.0, F1, F1 + 9.0, leaf=None, t=0.7)
    for (a0, a1, b0, b1) in ((SX0 - 0.1, SX0 + 0.1, 41.0, sy1), (SX1 - 0.1, SX1 + 0.1, 41.0, sy1)):
        B("Brass", a0, a1, b0, b1, F1 + 3.3, F1 + 3.5, "rail")
        for y in [b0 + 0.4 + k * 0.6 for k in range(int((b1 - b0) / 0.6))]:
            B("Trim", a0 + 0.03, a1 - 0.03, y - 0.06, y + 0.06, F1, F1 + 3.3, "baluster")
        col(a0, a1, b0, b1, F1, F1 + 3.5, "rail")
    B("Brass", SX0, SX1, 41.0 - 0.1, 41.0 + 0.1, F1 + 3.3, F1 + 3.5, "rail"); col(SX0, SX1, 40.9, 41.1, F1, F1 + 3.5, "rail")
    # master bedroom (front west)
    with at(X0 + T + 5.0, 34.0, F1, -90):
        bed(8.0, 9.6, head="Fabric")
    for y in (28.8, 39.2):
        with at(X0 + T + 1.0, y, F1, -90):
            nightstand()
    with at(-1.2, 34.0, F1, 90):
        dresser(5.0)
    with at(-4.4, 28.2, F1):
        armchair("Fabric2")
    with at(-8.0, 34.0, F1):
        rug(9.0, 6.0, "Rug2", "Rug")
    pendant(-8.0, 34.0, EAVE - 0.4, 2.6, wide=1.2)
    # master bathroom (back west): a freestanding bath under the window, double basin, shower
    for (a0, a1, b0, b1) in ((X0 + T, HX0 - 0.35, Y1 - T - 0.06, Y1 - T), (X0 + T, X0 + T + 0.06, 42.65, Y1 - T), (X0 + T, HX0 - 0.35, 42.65, 42.71)):
        B("Tile", a0, a1, b0, b1, F1, F1 + 6.0, "wallTile")
    with at(-8.0, Y1 - T, F1, 180):
        bath(7.4, 3.4)
    for x in (-13.0, -9.0):
        with at(x, 42.65, F1):
            basin()
    with at(X0 + T, 51.0, F1, -90):
        toilet()
    with at(HX0 - 0.35 - 3.6, 42.65, F1):
        shower(3.6, 3.6)
    downlight(-8.0, 47.0, EAVE - 0.4); downlight(-8.0, 53.0, EAVE - 0.4)
    # guest bedroom (front east)
    with at(X1 - T - 5.0, 34.0, F1, 90):
        bed(7.0, 9.0, head="Fabric2")
    for y in (29.2, 38.8):
        with at(X1 - T - 1.0, y, F1, 90):
            nightstand()
    with at(17.4, 34.0, F1, -90):
        wardrobe(6.0, 9.0, 2.2)
    pendant(24.0, 34.0, EAVE - 0.4, 2.4)
    # sitting room over the kitchen (back east): a TV, a sofa
    with at(X1 - T, 50.0, F1, 90):
        tv_unit(7.0)
    with at(19.4, 50.0, F1, -90):
        sofa(8.0, 3.6, fab="Fabric2")
    with at(24.0, 50.0, F1):
        rug(8.0, 6.0)
    pendant(24.0, 50.0, EAVE - 0.4, 2.4)
    # landing
    pendant(XC, 55.0, EAVE - 0.4, 2.4)
    boxmark("interior", X0 + T, X1 - T, Y0 + T, Y1 - T, FF, EAVE - 0.4, room="house")
    # ---- garage wing (west): stone, two doors, hipped roof
    GX0, GX1, GY0, GY1 = -50.0, -20.0, 28.0, 56.0
    GH = 12.0
    B("Concrete", GX0, GX1, GY0, GY1, -8.0, 0.4, "garageSlab"); col(GX0, GX1, GY0, GY1, -8, 0.4, "garageSlab")
    D1, D2 = (GX0 + 2.0, GX0 + 14.0), (GX1 - 14.0, GX1 - 2.0)
    wall("x", GY0 + 0.6, GX0, GX1, 0.4, GH, 1.2, [(D1[0], D1[1], 0.4, 10.0, "door"), (D2[0], D2[1], 0.4, 10.0, "door")], out="Wall", inn="Wall2", inside=1)
    wall("x", GY1 - 0.6, GX0, GX1, 0.4, GH, 1.2, [], out="Wall", inn="Wall2", inside=-1)
    wall("y", GX0 + 0.6, GY0, GY1, 0.4, GH, 1.2, [], out="Wall", inn="Wall2", inside=1)
    wall("y", GX1 - 0.6, GY0, GY1, 0.4, GH, 1.2, [], out="Wall", inn="Wall2", inside=-1)
    garage_door(D1[0], D1[1], 0.4, 10.0, GY0 + 0.3, "GarageDoor1")
    garage_door(D2[0], D2[1], 0.4, 10.0, GY0 + 0.3, "GarageDoor2")
    boxmark("locks", D1[0], D1[1], GY0 - 0.2, GY0 + 1.4, 0.4, 10.0, door="garage1")
    boxmark("locks", D2[0], D2[1], GY0 - 0.2, GY0 + 1.4, 0.4, 10.0, door="garage2")
    hip_roof(GX0, GX1, GY0, GY1, GH, 6.0, g="Roof", over=1.2, fascia="Sill")
    slab("Wall2", GX0 + 1.2, GX1 - 1.2, GY0 + 1.2, GY1 - 1.2, GH - 0.3, GH, "garageCeiling")
    for x in ((D1[0] + D1[1]) / 2, (D2[0] + D2[1]) / 2):
        for y in (35.0, 49.0):
            B("Bulb", x - 1.8, x + 1.8, y - 0.15, y + 0.15, GH - 0.75, GH - 0.6, "tube")
            mark("garageLights", x, y, GH - 0.9)
        mark("bays", x, 42.0, 0.4, facing=(0, -1))
    boxmark("interior", GX0 + 1.2, GX1 - 1.2, GY0 + 1.2, GY1 - 1.2, 0.4, GH, room="garage")
    # ---- grounds: gravel forecourt, a lawn, clipped hedges, box balls, lanterns
    B("Paving", -48.0, 46.0, 0.0, Y0 - 7.0 - 3.3, -0.4, 0.05, "forecourt") if False else None
    path_slabs(-48.0, 46.0, -16.0, 17.0, "Paving", 0.0, 4.0)
    path_slabs(-48.0, -22.0, 17.0, 28.0, "Paving", 0.0, 4.0)
    for x in (-46.0, 44.0):
        hedge(x, x + 2.0, 58.0 if x < 0 else 18.0, 88.0, 4.0)
    hedge(-48.0, 46.0, 87.0, 89.0, 4.0)
    for x in (XC - 9.0, XC + 9.0):
        with at(x, Y0 - 9.0, 0):
            plant(0, 0, 3.6, seed=int(x) + 99, big=True)
    for x in (-40.0, 36.0):
        lantern_post(x, 16.0, h=9.0)
    # ---- the pool terrace behind the house
    B("Stone", -20.0, 36.0, Y1 + 1.0, 84.0, -0.3, 0.02, "terrace"); col(-20.0, 36.0, Y1 + 1.0, 84.0, -0.3, 0.02, "terrace") if False else None
    pool(-6.0, 22.0, 66.0, 78.0, depth=5.5)
    boxmark("paved", -8.0, 24.0, 60.0, 80.0, -1.0, 0.0)
    for k in range(4):
        with at(-4.0 + k * 3.4, 62.6, 0.0):
            lounger()
    parasol(12.0, 62.2)
    with at(30.0, 72.0, 0, 90):
        dining(6.0, 3.4, n_side=2, ends=False)
    parasol(30.0, 72.0)
    for (x, y) in ((-16.0, 64.0), (32.0, 82.0), (-16.0, 82.0)):
        with at(x, y, 0):
            plant(0, 0, 4.5, seed=int(x + y))
    return dict(views={"front": ((-40, -46, 30), (8, 40, 12), 26), "hall": ((XC, 27.8, 8), (XC, 50, 14), 18),
                       "living": ((-1.0, 39.5, 8.5), (-13, 30, 4), 18), "dining": ((-1.5, 44.0, 8.5), (-12, 54, 3.5), 18),
                       "library": ((17.5, 39.5, 8.5), (28, 29, 5), 18), "master": ((-2, 40.5, F1 + 8), (-13, 30, F1 + 3), 18),
                       "pool": ((8, 96, 16), (8, 70, -1), 26)})


BUILDERS = {1: cottage, 2: townhouse, 3: modern, 4: glasshouse, 5: estate}
spec = BUILDERS[HOUSE]()
objs = export_house(f"House{HOUSE}")
sys.stdout.flush()
if not os.environ.get("SKIP_RENDER"):
    views = spec["views"]
    only = os.environ.get("VIEWS")
    if only:
        views = {k: v for k, v in views.items() if k in only.split(",")}
    # interiors need light: put a soft area light per room marker (preview only)
    for l in K.MARKERS["lists"].get("lights", []) + K.MARKERS["lists"].get("lamps", []) + K.MARKERS["lists"].get("spots", []):
        ld = bpy.data.lights.new("pl", "POINT"); ld.energy = 900; ld.color = (1.0, 0.82, 0.62); ld.shadow_soft_size = 0.6
        lo = bpy.data.objects.new("pl", ld); bpy.context.scene.collection.objects.link(lo); lo.location = l["pos"]
    K.render(f"House{HOUSE}", views, size=(1280, 720), samples=40, world_strength=0.7, sun=1.8)
