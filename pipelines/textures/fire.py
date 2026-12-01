# Realistic fire flipbooks for Roblox ParticleEmitters (our own, procedural):
#   vfx_flame.png   4x4 flipbook (1024, 256 px cells): one flame tongue's life — it licks up from the base, flickers
#                   into ragged tongues, tears off and fades. Upright (never rotated in Roblox). Black background;
#                   colour on a blackbody ramp, alpha = intensity (works with LightEmission for an additive look).
#   vfx_flamebase.png 4x4 flipbook: the wide, dense bed of flame at the source (lower, broader, hotter core)
#   vfx_glow.png    soft radial heat glow (256)
#   vfx_ember.png   a hot point with a tiny halo (64)
# usage: python fire.py  (numpy + Pillow)
import os, math
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
C = 256


def hash_grid(period, seed):
    return np.random.default_rng(seed).random((period, period, period))


def vnoise(X, Y, Z, g):
    p = g.shape[0]
    x0, y0, z0 = np.floor(X).astype(int), np.floor(Y).astype(int), np.floor(Z).astype(int)
    fx, fy, fz = X - x0, Y - y0, Z - z0
    fx, fy, fz = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy), fz * fz * (3 - 2 * fz)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (fx if dx else 1 - fx) * (fy if dy else 1 - fy) * (fz if dz else 1 - fz)
                out = out + w * g[(x0 + dx) % p, (y0 + dy) % p, (z0 + dz) % p]
    return out


GRIDS = [hash_grid(64, 100 + k) for k in range(6)]


def fbm(X, Y, Z, octaves=5, lac=2.0, gain=0.5, k0=0):
    tot, amp, norm, f = 0, 1.0, 0, 1.0
    for o in range(octaves):
        tot = tot + vnoise(X * f, Y * f, Z * f + o * 7.3, GRIDS[(k0 + o) % len(GRIDS)]) * amp
        norm += amp; amp *= gain; f *= lac
    return tot / norm


def ramp(h):
    """Blackbody-ish ramp for flame intensity 0..1 -> rgb (linear-ish, then gamma)."""
    h = np.clip(h, 0, 1)
    r = np.clip(h * 2.2, 0, 1)
    g = np.clip(h * 1.8 - 0.5, 0, 1) ** 1.3 * 0.9
    b = np.clip(h * 2.3 - 1.55, 0, 1) * 0.9
    return np.dstack([r, g, b])


yy, xx = np.mgrid[0:C, 0:C] / C
X = xx - 0.5          # -0.5 .. 0.5
Y = 1.0 - yy          # 0 at the bottom .. 1 at the top


def flame_frame(t, seed=0, base=False):
    """t in 0..1 over the particle's life."""
    rise = t * (1.6 if not base else 0.9)
    # domain warp: turbulent sideways wobble that grows with height
    w1 = fbm(X * 3 + 11, Y * 3 - rise * 2.0, t * 1.5 + seed, 4, k0=seed)
    w2 = fbm(X * 3 + 37, Y * 3 - rise * 2.0, t * 1.5 + seed + 5, 4, k0=seed + 2)
    Xw = X + (w1 - 0.5) * (0.20 + 0.25 * Y)
    Yw = Y + (w2 - 0.5) * 0.10
    n = fbm(Xw * 5, Yw * 3.2 - rise * 3.5, t * 2.0 + seed * 3, 5, k0=seed + 1)
    # envelope: a teardrop that is wide at the base and tapers into tongues
    life_in = min(1.0, t / 0.15)
    life_out = 1.0 - max(0.0, (t - 0.45) / 0.55)
    if base:
        width = 0.47 * (1 - np.clip(Yw, 0, 1)) ** 0.45 + 0.02
        height = 0.75
    else:
        width = 0.42 * (1 - np.clip(Yw / 1.0, 0, 1)) ** 0.6 + 0.015
        height = 1.05
    lateral = np.clip(1 - np.abs(Xw) / np.maximum(width, 1e-3), 0, 1)
    vertical = np.clip(1 - Yw / (height * (0.55 + 0.45 * life_in)), 0, 1)
    bottom = np.clip(Y / 0.06, 0, 1)
    env = lateral ** 0.8 * vertical ** (0.6 if base else 0.9) * bottom
    # tongues: the noise eats the envelope from the top; dying flames break up
    thresh = 0.30 + 0.35 * (1 - life_out) + 0.1 * Y
    heat = np.clip((env * 1.25 + (n - 0.5) * 1.1 - thresh) / 0.45, 0, 1)
    heat *= (life_out ** 0.7)
    # hotter near the base / centre
    heat = heat * (0.55 + 0.38 * (1 - Y) * lateral)
    col = ramp(heat)
    a = np.clip(heat * 1.6, 0, 1)
    # premultiply-ish: fade colour where alpha is low so edges are deep red, not grey
    return np.dstack([col * np.minimum(1, a[..., None] * 1.3 + 0.2), a])


def sheet(frames):
    S = np.zeros((C * 4, C * 4, 4))
    for i, f in enumerate(frames):
        r, c = divmod(i, 4)
        S[r * C:(r + 1) * C, c * C:(c + 1) * C] = f
    return S


def save(a, name):
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name))
    print("wrote", name)


save(sheet([flame_frame(i / 15, seed=1) for i in range(16)]), "vfx_flame.png")
save(sheet([flame_frame(i / 15, seed=4, base=True) for i in range(16)]), "vfx_flamebase.png")

# soft heat glow
G = 256
gy, gx = np.mgrid[0:G, 0:G] / G - 0.5
r = np.sqrt(gx ** 2 + gy ** 2) * 2
glow = np.clip(1 - r, 0, 1) ** 2.2
save(np.dstack([np.ones_like(glow), np.ones_like(glow) * 0.62, np.ones_like(glow) * 0.28, glow]), "vfx_glow.png")
# ember
E = 64
ey, ex = np.mgrid[0:E, 0:E] / E - 0.5
r = np.sqrt(ex ** 2 + ey ** 2) * 2
core = np.exp(-(r / 0.18) ** 2)
halo = np.exp(-(r / 0.55) ** 2) * 0.35
a = np.clip(core + halo, 0, 1)
save(np.dstack([np.ones_like(a), 0.75 + 0.25 * core, 0.35 + 0.6 * core, a]), "vfx_ember.png")
