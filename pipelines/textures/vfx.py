# Vehicle damage / explosion VFX textures (all synthesised here — no stock textures).
#   vfx_smoke.png      8x8 flipbook (1024): a billowing smoke puff that grows, curls and thins (white; tinted in Roblox)
#   vfx_fire.png       8x8 flipbook (1024): a flame lick / fireball blob, hot core to orange edge, fading to soot
#   vfx_spark.png      a soft streak (256x64) for sparks and embers (velocity-aligned in Roblox)
#   vfx_ring.png       shockwave / dust ring (512)
#   vfx_bullethole.png bullet strike on painted metal: punched hole, bare-metal ring, chipped paint (256, alpha)
#   vfx_glasscrack.png spider-web crack in safety glass (512, alpha)
#   vfx_chunk.png      torn rubber / debris flake (128, alpha)
# usage: python vfx.py   (numpy + Pillow)
import os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(11)


def save(a, name, mode="RGBA"):
    Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8), mode).save(os.path.join(OUT, name))
    print("wrote", name)


# ------------------------------------------------------------------ periodic value noise (smooth, tileable)
def noise3(n, period, seed):
    """3D periodic value noise sampled on an n x n grid at z slices: returns f(z) -> (n, n)."""
    r = np.random.default_rng(seed)
    g = r.random((period, period, period))

    def at(z):
        xs = np.arange(n) / n * period
        X, Y = np.meshgrid(xs, xs)
        Z = np.full_like(X, z * period)
        x0, y0, z0 = np.floor(X).astype(int), np.floor(Y).astype(int), np.floor(Z).astype(int)
        fx, fy, fz = X - x0, Y - y0, Z - z0
        fx, fy, fz = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy), fz * fz * (3 - 2 * fz)
        out = 0
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    w = (fx if dx else 1 - fx) * (fy if dy else 1 - fy) * (fz if dz else 1 - fz)
                    out = out + w * g[(x0 + dx) % period, (y0 + dy) % period, (z0 + dz) % period]
        return out
    return at


def fbm(n, z, seed, octaves=5, base=4):
    tot, amp, norm = 0, 1.0, 0
    for o in range(octaves):
        tot = tot + noise3(n, base * 2 ** o, seed + o)(z) * amp
        norm += amp
        amp *= 0.5
    return tot / norm


T = 128                                  # one flipbook cell
yy, xx = np.mgrid[0:T, 0:T] / T - 0.5
rad = np.sqrt(xx ** 2 + yy ** 2)


def sheet(frames):
    S = np.zeros((T * 8, T * 8, 4))
    for i, f in enumerate(frames):
        r, c = divmod(i, 8)
        S[r * T:(r + 1) * T, c * T:(c + 1) * T] = f
    return S


# ------------------------------------------------------------------ smoke puff flipbook
frames = []
for i in range(64):
    t = i / 63
    z = t * 0.6
    n1 = fbm(T, z, 3, 5, 3)
    n2 = fbm(T, z * 1.7 + 0.3, 9, 4, 6)
    grow = 0.34 + 0.10 * t
    # displaced radius: billowy lobes
    d = rad / grow - (n1 - 0.5) * 1.3 - (n2 - 0.5) * 0.55
    dens = np.clip((1 - d) * 1.6, 0, 1) ** 1.3
    dens *= (1 - t) ** 0.9 * 0.95 + 0.05
    # lit from above: brighter top, darker bottom, darker in the folds
    shade = 0.72 + 0.28 * (-yy / 0.5) * 0.6 + (n2 - 0.5) * 0.5
    col = np.clip(shade, 0.35, 1.0)
    f = np.dstack([col, col, col, np.clip(dens * 1.15, 0, 1)])
    frames.append(f)
save(sheet(frames), "vfx_smoke.png")

# ------------------------------------------------------------------ fire flipbook
frames = []
for i in range(64):
    t = i / 63
    z = t * 0.8
    n1 = fbm(T, z, 21, 5, 3)
    n2 = fbm(T, z * 2 + 0.2, 27, 4, 7)
    stretch_y = (yy + 0.08) * (0.85 - 0.3 * t)          # flames lean upward as they age
    rr = np.sqrt(xx ** 2 + stretch_y ** 2)
    size = 0.38 + 0.08 * math.sin(t * math.pi)
    d = rr / size - (n1 - 0.5) * 1.1 - (n2 - 0.5) * 0.45 + np.clip(-yy, 0, None) * 0.6 * t
    heat = np.clip(1 - d, 0, 1)
    heat *= (1 - t) ** 1.2
    # colour ramp: deep red -> orange -> yellow -> white core
    c = np.zeros((T, T, 3))
    h = heat
    c[..., 0] = np.clip(h * 2.4, 0, 1)
    c[..., 1] = np.clip(h * 2.4 - 0.75, 0, 1) * 0.92
    c[..., 2] = np.clip(h * 2.4 - 1.7, 0, 1) * 0.85
    # sooty edges late in life
    soot = np.clip((1 - h) * t * 1.5, 0, 0.6) * (h > 0.02)
    c = c * (1 - soot[..., None])
    a = np.clip(h * 2.2, 0, 1)
    frames.append(np.dstack([c, a]))
save(sheet(frames), "vfx_fire.png")

# ------------------------------------------------------------------ spark streak
W_, H_ = 256, 64
y, x = np.mgrid[0:H_, 0:W_]
u = x / (W_ - 1); v = (y - H_ / 2) / (H_ / 2)
core = np.exp(-(v / 0.18) ** 2) * (u ** 0.6) * np.clip((1 - u) * 6, 0, 1)
glow = np.exp(-(v / 0.6) ** 2) * u * 0.35 * np.clip((1 - u) * 4, 0, 1)
a = np.clip(core + glow, 0, 1)
save(np.dstack([np.ones_like(a), np.ones_like(a) * 0.95, np.ones_like(a) * 0.85, a]), "vfx_spark.png")

# ------------------------------------------------------------------ ring
R = 512
y, x = np.mgrid[0:R, 0:R] / R - 0.5
r = np.sqrt(x ** 2 + y ** 2) * 2
ang = np.arctan2(y, x)
wob = 0.04 * np.sin(ang * 9) + 0.03 * np.sin(ang * 23 + 1.3)
ring = np.exp(-((r - 0.82 - wob) / 0.06) ** 2) + 0.35 * np.exp(-((r - 0.70 - wob) / 0.12) ** 2)
ring *= (r < 1)
save(np.dstack([np.ones_like(ring), np.ones_like(ring), np.ones_like(ring), np.clip(ring, 0, 1)]), "vfx_ring.png")

# ------------------------------------------------------------------ bullet hole on painted metal
B = 256
y, x = np.mgrid[0:B, 0:B] / B - 0.5
r = np.sqrt(x ** 2 + y ** 2)
ang = np.arctan2(y, x)
jag = 1 + 0.12 * np.sin(ang * 7 + 0.4) + 0.08 * np.sin(ang * 13 + 2.1) + 0.05 * rng.normal(0, 1, (B, B))
hole = r < 0.075 * jag
metal = (r < 0.15 * jag) & ~hole
chip = (r < (0.23 + 0.06 * np.sin(ang * 5 + 1.1) + 0.04 * np.sin(ang * 11)) ) & ~(r < 0.15 * jag)
col = np.zeros((B, B, 4))
col[hole] = (0.02, 0.02, 0.02, 1)
lip = np.clip(1 - (r - 0.075) / 0.075, 0, 1)
mcol = 0.55 + 0.25 * lip
col[metal] = np.dstack([mcol, mcol, mcol * 1.02, np.ones_like(mcol)])[metal]
col[chip] = (0.10, 0.10, 0.11, 0.85)
# powder soot halo
soot = np.clip(1 - r / 0.42, 0, 1) ** 2 * 0.45 * ~(hole | metal | chip)
col[..., 3] = np.maximum(col[..., 3], soot)
img = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(0.8))
img.save(os.path.join(OUT, "vfx_bullethole.png")); print("wrote vfx_bullethole.png")

# ------------------------------------------------------------------ glass crack (spider web)
G = 512
img = Image.new("RGBA", (G, G), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
c = G / 2
spokes = 14
ends = []
for k in range(spokes):
    a0 = 2 * math.pi * k / spokes + rng.normal(0, 0.12)
    L = G * (0.30 + 0.18 * rng.random())
    pts = [(c, c)]
    p = np.array([c, c], float)
    for s in range(6):
        a = a0 + rng.normal(0, 0.08)
        p = p + np.array([math.cos(a), math.sin(a)]) * L / 6
        pts.append(tuple(p))
    ends.append(pts)
    d.line(pts, fill=(235, 240, 245, 210), width=2)
for ring_r in (0.08, 0.16, 0.27):
    for k in range(spokes):
        a = ends[k]; b = ends[(k + 1) % spokes]
        i = min(int(ring_r * 6 / 0.45) + 1, 6)
        d.line([a[i], b[i]], fill=(230, 236, 242, 150), width=1)
d.ellipse((c - 9, c - 9, c + 9, c + 9), fill=(240, 244, 248, 230))
img = img.filter(ImageFilter.GaussianBlur(0.6))
img.save(os.path.join(OUT, "vfx_glasscrack.png")); print("wrote vfx_glasscrack.png")

# ------------------------------------------------------------------ debris / rubber chunk
C_ = 128
img = Image.new("RGBA", (C_, C_), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
pts = []
for k in range(9):
    a = 2 * math.pi * k / 9
    rr = C_ * (0.25 + 0.2 * rng.random())
    pts.append((C_ / 2 + rr * math.cos(a), C_ / 2 + rr * math.sin(a)))
d.polygon(pts, fill=(255, 255, 255, 255))
img = img.filter(ImageFilter.GaussianBlur(1.0))
img.save(os.path.join(OUT, "vfx_chunk.png")); print("wrote vfx_chunk.png")
