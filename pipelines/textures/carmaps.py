# Car surface maps for Roblox SurfaceAppearance (all synthesised here, nothing downloaded).
#   car_paint_n.png     metallic flake + faint orange peel (tileable, 1024)
#   car_plastic_n.png   grained black plastic (tileable, 512)
#   car_tyre{F,R}_c/n   sidewall lettering (our own fictional brand) + directional tread blocks, mapped to the
#                       carwheels.tyre() UVs: u = around (2 repeats), v = along the profile
#   car_disc_c.png      cross-drilled / machined brake disc face
#   flat maps: car_m{0,25,100}.png metalness, car_r{..}.png roughness (tiny solid images)
# usage: python carmaps.py   (numpy + Pillow)
import os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)


def wrap_blur(a, r):
    """Tileable blur: box blur with wrap-around, repeated (≈ gaussian)."""
    for _ in range(3):
        acc = np.zeros_like(a)
        for d in range(-r, r + 1):
            acc += np.roll(a, d, axis=0)
        a = acc / (2 * r + 1)
        acc = np.zeros_like(a)
        for d in range(-r, r + 1):
            acc += np.roll(a, d, axis=1)
        a = acc / (2 * r + 1)
    return a


def height_to_normal(h, strength, wrap=True):
    if wrap:
        dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) / 2
        dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) / 2
    else:
        dx = np.gradient(h, axis=1); dy = np.gradient(h, axis=0)
    n = np.dstack([-dx * strength, dy * strength, np.ones_like(h)])      # OpenGL (Y up) convention
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8))


def save(img, name):
    img.save(os.path.join(OUT, name)); print("wrote", name, img.size)


# ---------------------------------------------------------------- paint: flakes + orange peel
N = 1024
cell = 4
ncx = N // cell
tx = rng.normal(0, 1, (ncx, ncx)); ty = rng.normal(0, 1, (ncx, ncx))
tx = np.kron(tx, np.ones((cell, cell)))[:N, :N]; ty = np.kron(ty, np.ones((cell, cell)))[:N, :N]
peel = wrap_blur(rng.normal(0, 1, (N, N)), 10)
peel /= peel.std()
pdx = (np.roll(peel, -1, 1) - np.roll(peel, 1, 1)); pdy = (np.roll(peel, -1, 0) - np.roll(peel, 1, 0))
nx = tx * 0.018 - pdx * 0.010
ny = ty * 0.018 + pdy * 0.010
n = np.dstack([nx, ny, np.ones_like(nx)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
save(Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)), "car_paint_n.png")

# ---------------------------------------------------------------- textured plastic
M = 512
g = wrap_blur(rng.normal(0, 1, (M, M)), 1) + 0.5 * wrap_blur(rng.normal(0, 1, (M, M)), 3)
save(height_to_normal(g, 3.0), "car_plastic_n.png")

# ---------------------------------------------------------------- flat metal / roughness maps
for v in (0, 25, 45, 100):
    save(Image.new("L", (8, 8), int(v / 100 * 255)), f"car_m{v}.png")
for v in (6, 12, 22, 30, 45, 60, 75, 85):
    save(Image.new("L", (8, 8), int(v / 100 * 255)), f"car_r{v}.png")


# ---------------------------------------------------------------- tyres
def tyre_profile(width, aspect, rim_in, grooves=4):
    """Same profile as carwheels.tyre (kept in sync): returns (points, cumulative length fraction)."""
    rb = rim_in * 0.0254 / 2; sh = width * aspect; R = rb + sh; w = width / 2
    prof = [(rb - 0.004, w * 0.86), (rb + 0.006, w * 0.90), (rb + 0.016, w * 0.96), (rb + 0.022, w * 0.99), (rb + 0.030, w * 0.985),
            (rb + sh * 0.45, w * 1.012), (rb + sh * 0.72, w * 1.005), (R - 0.020, w * 0.975), (R - 0.007, w * 0.915), (R - 0.001, w * 0.84)]
    gpos = [w * 0.80 * (1 - 2 * (k + 0.5) / grooves) for k in range(grooves)]
    xs = sorted(set([w * 0.82, -w * 0.82] + [g_ + d for g_ in gpos for d in (-0.0045, -0.0035, 0.0035, 0.0045)]), reverse=True)
    for x in xs:
        depth = 0.007 if any(abs(x - g_) < 0.004 for g_ in gpos) else 0.0
        prof.append((R - depth, x))
    prof += [(r, -y) for (r, y) in reversed(prof[:10])]
    L = np.concatenate([[0], np.cumsum([math.hypot(prof[i + 1][0] - prof[i][0], prof[i + 1][1] - prof[i][1]) for i in range(len(prof) - 1)])])
    return prof, L / L[-1], R


def font(size, bold=True):
    for f in ("C:/Windows/Fonts/arialbd.ttf" if bold else "C:/Windows/Fonts/arial.ttf", "C:/Windows/Fonts/segoeuib.ttf"):
        try:
            return ImageFont.truetype(f, size)
        except OSError:
            continue
    return ImageFont.load_default()


def tyre_maps(tag, width, aspect):
    prof, frac, R = tyre_profile(width, aspect, 17)
    Wd, Hh = 1024, 1024                    # u: a quarter of the circumference (4 repeats), v: whole profile
    hmap = np.zeros((Hh, Wd), np.float32)
    # sidewall band on the outer side: profile points 3..7 (just above the rim protector to below the shoulder)
    v0, v1 = frac[3], frac[7]
    y0, y1 = int(v0 * Hh), int(v1 * Hh)
    band_h = y1 - y0
    img = Image.new("L", (Wd, band_h), 0)
    d = ImageDraw.Draw(img)
    big = font(int(band_h * 0.40)); small = font(int(band_h * 0.17)); tiny = font(int(band_h * 0.12), bold=False)
    d.text((Wd * 0.30, band_h * 0.48), "KURO  SPORT GT", font=big, fill=255, anchor="mm")
    d.text((Wd * 0.78, band_h * 0.40), f"{int(width * 1000)}/{int(aspect * 100)} R17 94W", font=small, fill=255, anchor="mm")
    d.text((Wd * 0.78, band_h * 0.68), "TUBELESS RADIAL", font=tiny, fill=255, anchor="mm")
    # the band's v runs bead -> shoulder (radially outward); text reads correctly along u
    band = np.asarray(img.filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255
    band = band[::-1]
    hmap[y0:y1] += band * 1.0
    # rim protector ridge and a fine concentric ring texture on the lower sidewall
    for i in range(Hh):
        v = i / Hh
        if frac[2] <= v <= frac[3]:
            hmap[i] += 0.5
    # tread: directional blocks between the grooves
    t0, t1 = frac[10], frac[10 + 17]
    for i in range(int(t0 * Hh), int(t1 * Hh)):
        v = (i / Hh - t0) / (t1 - t0)            # 0..1 across the tread
        lat = v - 0.5
        for j in range(0, Wd, 1):
            pass
    yy, xx = np.mgrid[int(t0 * Hh):int(t1 * Hh), 0:Wd]
    vv = (yy / Hh - t0) / (t1 - t0) - 0.5
    phase = xx / Wd * 2 * math.pi * 30 + np.abs(vv) * 9.0            # chevron sipes, 30 per quarter revolution
    sipe = (np.sin(phase) > 0.93).astype(np.float32) * (np.abs(vv) > 0.06)
    hmap[int(t0 * Hh):int(t1 * Hh)] -= sipe * 0.8
    hmap = hmap[::-1, ::-1].copy()          # image row 0 = top of the UV square; u runs the other way round seen from outside
    nimg = height_to_normal(hmap, 6.0, wrap=False)
    save(nimg, f"car_tyre{tag}_n.png")
    col = np.full((Hh, Wd, 3), 22, np.uint8)
    col[..., 2] = 24
    lift = (np.clip(hmap, 0, 1) * 10).astype(np.uint8)
    col = np.clip(col.astype(int) + lift[..., None], 0, 255).astype(np.uint8)
    save(Image.fromarray(col), f"car_tyre{tag}_c.png")


tyre_maps("F", 0.235, 0.45)
tyre_maps("R", 0.255, 0.40)

# ---------------------------------------------------------------- brake disc: machined rings + cross drilling
D_ = 1024
yy, xx = np.mgrid[0:D_, 0:D_]
u = xx / D_; v = yy / D_
base = 105 + 12 * np.sin(v * 900) + rng.normal(0, 4, (D_, D_))
holes = np.zeros((D_, D_), bool)
for k in range(36):
    for row, vc in enumerate((0.66, 0.74)):
        uc = (k + 0.5 * row) / 36
        holes |= ((u - uc) * 36 * 3) ** 2 + ((v - vc) * 30) ** 2 < 0.35
base[holes] = 18
save(Image.fromarray(np.clip(base, 0, 255).astype(np.uint8)).convert("RGB"), "car_disc_c.png")
