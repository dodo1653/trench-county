# RBXfun phone: our own flagship slab (flat titanium frame, frosted glass back, triple-lens camera plateau).
# Real dimensions in metres; the game scales it like the guns (it reads tiny on an R6 hand at true size).
# Axes: X = width, Z = height (up), thickness along Y. The screen faces -Y, the back faces +Y.
# run: blender --background --python phone.py   (SKIP_RENDER=1 skips the preview renders)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gunlib as G

G.reset()
TI = G.mat("Titanium", (0.20, 0.20, 0.21), metal=0.9, rough=0.32)
BACK = G.mat("BackGlass", (0.115, 0.118, 0.125), metal=0.0, rough=0.42)
SCREEN = G.mat("Screen", (0.008, 0.008, 0.010), metal=0.0, rough=0.06)
LENS = G.mat("Lens", (0.012, 0.014, 0.020), metal=0.2, rough=0.05)

W, H, T = 0.0716, 0.1470, 0.0080
R = 0.0110


def squircle(w, h, r, cx=0.0, cz=0.0, n=12, p=4.2):
    """Rounded rectangle with continuous-curvature (superellipse) corners, counter-clockwise."""
    pts = []
    for sx, sz, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        ccx, ccz = cx + sx * (w / 2 - r), cz + sz * (h / 2 - r)
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            c, s = math.cos(a), math.sin(a)
            x = abs(c) ** (2 / p) * math.copysign(1, c)
            z = abs(s) ** (2 / p) * math.copysign(1, s)
            pts.append((round(ccx + r * x, 6), round(ccz + r * z, 6)))
    out = []
    for q in pts:
        if not out or (abs(out[-1][0] - q[0]) > 1e-6 or abs(out[-1][1] - q[1]) > 1e-6):
            out.append(q)
    return out


# flat-sided titanium frame (the band you see around the edge), softly radiused
G.profile("frame", squircle(W, H, R), -T / 2, T / 2, TI, "Titanium", bevel=0.0011, segs=3)
# frosted glass back, a hair proud of the frame
G.profile("back", squircle(W - 0.0016, H - 0.0016, R - 0.0008), T / 2 - 0.0003, T / 2 + 0.0003, BACK, "BackGlass", bevel=0.00025, segs=2)
# cover glass over the display, thin even bezel
G.profile("screen", squircle(W - 0.0014, H - 0.0014, R - 0.0007), -T / 2 - 0.0003, -T / 2 + 0.0003, SCREEN, "Screen", bevel=0.00025, segs=2)

# camera plateau, top-left of the back, with three ringed lenses and a flash
pw = 0.0345
cx, cz = -W / 2 + 0.0034 + pw / 2, H / 2 - 0.0034 - pw / 2
y0 = T / 2 + 0.0003
G.profile("plateau", squircle(pw, pw, 0.0085, cx, cz, n=10), y0 - 0.0002, y0 + 0.0013, BACK, "BackGlass", bevel=0.0004, segs=2)
for i, (dx, dz) in enumerate(((-0.0083, 0.0083), (-0.0083, -0.0083), (0.0086, 0.0))):
    lx, lz = cx + dx, cz + dz
    G.cyl(f"ring{i}", (lx, y0 + 0.0010, lz), (lx, y0 + 0.0027, lz), 0.0067, TI, "Titanium", segs=36, bevel=0.0003)
    G.cyl(f"lens{i}", (lx, y0 + 0.0026, lz), (lx, y0 + 0.0029, lz), 0.0053, LENS, "Lens", segs=36, bevel=0.0001)
G.cyl("flash", (cx + 0.0086, y0 + 0.0010, cz + 0.0100), (cx + 0.0086, y0 + 0.0016, cz + 0.0100), 0.0021, LENS, "Lens", segs=20, bevel=0.0001)
G.cyl("mic", (cx + 0.0086, y0 + 0.0010, cz - 0.0100), (cx + 0.0086, y0 + 0.0014, cz - 0.0100), 0.0009, LENS, "Lens", segs=12, bevel=0.0)

# side buttons: action + volume on the left, power on the right
for name, z0, z1 in (("action", 0.026, 0.033), ("vol_up", 0.042, 0.055), ("vol_dn", 0.060, 0.073)):
    G.box(name, -W / 2 - 0.0007, -W / 2 + 0.0002, -0.0013, 0.0013, H / 2 - z1, H / 2 - z0, TI, "Titanium", 0.0004)
G.box("power", W / 2 - 0.0002, W / 2 + 0.0007, -0.0013, 0.0013, H / 2 - 0.060, H / 2 - 0.040, TI, "Titanium", 0.0004)
# bottom: speaker holes + port
for i in range(6):
    for side in (-1, 1):
        x = side * (0.0080 + i * 0.0026)
        G.cyl(f"spk{side}_{i}", (x, -0.0010, -H / 2 - 0.0002), (x, 0.0010, -H / 2 - 0.0002), 0.0006, LENS, "Lens", segs=10, bevel=0.0)
G.box("port", -0.0045, 0.0045, -0.0014, 0.0014, -H / 2 - 0.0003, -H / 2 + 0.0002, LENS, "Lens", 0.0005)

objs = G.merge_groups("Phone")
print("TRIS", {o.name: G.tri_count([o]) for o in objs})
G.render_previews("Phone", length=0.2)
print("FBX", G.export_fbx("Phone", objs))
