# Seamless tiling PBR sets for Trench County buildings (no stock assets): colour, normal (OpenGL, +Y up), roughness.
# Every set is periodic (FFT noise, wrapped patterns) so it repeats without seams when the mesh UVs run past 0..1.
# Tile sizes in studs are noted per set; the Blender scripts UV-map with the same numbers.
# usage: python texgen.py [names...]      -> out/<name>_color.png, _normal.png, _rough.png
import os, sys
import numpy as np
from PIL import Image

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)
yy, xx = np.mgrid[0:N, 0:N] / N          # 0..1 across the tile


def fnoise(scale, power=2.0, seed=None):
    """Periodic fractal noise in 0..1 (FFT-filtered white noise). scale ~ feature count across the tile."""
    r = np.random.default_rng(seed) if seed is not None else rng
    w = r.standard_normal((N, N))
    fx = np.fft.fftfreq(N)[:, None] * N
    fy = np.fft.fftfreq(N)[None, :] * N
    f = np.sqrt(fx ** 2 + fy ** 2)
    f[0, 0] = 1
    amp = 1.0 / (1 + (f / scale) ** power)
    amp[0, 0] = 0
    n = np.real(np.fft.ifft2(np.fft.fft2(w) * amp))
    n = (n - n.min()) / (n.max() - n.min() + 1e-9)
    return n


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    nx, ny, nz = -dx, dy, np.ones_like(h)          # OpenGL: green up
    l = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
    return np.stack([nx / l, ny / l, nz / l], -1) * 0.5 + 0.5


def save(name, color, height, rough, nstrength=6.0):
    c = np.clip(color, 0, 1)
    Image.fromarray((c * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, f"{name}_color.png"))
    nm = normal_from_height(height, nstrength * N / 1024)
    Image.fromarray((nm * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, f"{name}_normal.png"))
    rough = np.broadcast_to(np.asarray(rough, float), (N, N))
    Image.fromarray((np.clip(rough, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, f"{name}_rough.png"))
    print("wrote", name)


def rgb(*c):
    return np.array(c, float) / 255.0


# ---------------------------------------------------------------- brick (tile 4 x 4 studs: 6 bricks x 18 courses)
def brick():
    rows, cols = 18, 6
    v = yy * rows
    row = np.floor(v).astype(int)
    u = xx * cols + (row % 2) * 0.5
    col = np.floor(u).astype(int) % cols
    fu, fv = u - np.floor(u), v - np.floor(v)
    mort_u, mort_v = 0.035, 0.11                     # mortar joint widths (fraction of brick)
    edge = np.minimum(np.minimum(fu, 1 - fu) / mort_u, np.minimum(fv, 1 - fv) / mort_v)
    is_brick = np.clip((edge - 1.0) * 3.0, 0, 1)      # soft, slightly rounded arrises
    # per-brick colour variation
    ids = (row * 131 + col * 17) % 997
    r = np.random.default_rng(3)
    table = r.random((997, 4))
    tint = table[ids]
    base = np.stack([0.43 + 0.10 * tint[..., 0], 0.20 + 0.06 * tint[..., 0] + 0.03 * tint[..., 1], 0.15 + 0.05 * tint[..., 1]], -1)
    dark = (tint[..., 2] < 0.14)[..., None]             # the odd overfired brick
    base = np.where(dark, base * 0.62, base)
    grain = fnoise(180, 2.2, 11)[..., None]
    blotch = fnoise(9, 2.0, 12)[..., None]
    base = base * (0.82 + 0.3 * grain) * (0.88 + 0.22 * blotch)
    mortar = rgb(150, 144, 132) * (0.75 + 0.35 * fnoise(120, 2, 13)[..., None])
    soot = fnoise(4, 2.5, 14)[..., None]                 # weathering bands
    color = mortar * (1 - is_brick[..., None]) + base * is_brick[..., None]
    color = color * (0.78 + 0.28 * soot)
    pits = (fnoise(260, 1.6, 15) > 0.83) * 0.25
    height = is_brick * (0.75 + 0.25 * grain[..., 0]) - pits * is_brick
    rough = 0.82 + 0.12 * (1 - is_brick) - 0.06 * grain[..., 0]
    save("brick", color, height, rough, 9)


# ---------------------------------------------------------------- sandstone trim (tile 4 studs)
def stone():
    g = fnoise(140, 2, 21); b = fnoise(6, 2, 22); s = fnoise(30, 2, 23)
    color = rgb(176, 164, 140) * (0.86 + 0.18 * g[..., None]) * (0.85 + 0.2 * b[..., None])
    color = color * (1 - 0.25 * (s[..., None] > 0.7) * (s[..., None] - 0.7) / 0.3)
    save("stone", color, g * 0.6 + b * 0.4, 0.86 - 0.08 * g, 4)


# ---------------------------------------------------------------- painted timber (neutral; tinted per part) tile 2 studs
def paint():
    grain = fnoise(np.array(1.0), 2, 31)  # placeholder for shape
    lines = np.sin((yy * 14 + fnoise(3, 2, 32) * 0.8) * np.pi * 2) * 0.5 + 0.5
    fine = fnoise(220, 2, 33)
    brush = np.sin((xx * 90 + fnoise(6, 2, 34) * 3) * np.pi * 2) * 0.5 + 0.5
    lum = 0.88 + 0.015 * lines + 0.04 * fine + 0.012 * brush
    color = np.stack([lum, lum, lum], -1)
    save("paint", color, lines * 0.25 + brush * 0.15 + fine * 0.2, 0.5 + 0.1 * fine, 2.5)


# ---------------------------------------------------------------- oak floorboards (tile 8 studs; boards 0.6 studs wide)
def oak():
    boards = 13
    v = xx * boards
    b = np.floor(v).astype(int)
    fv = v - b
    seg_len = 3 + (b * 7 % 5)                          # board lengths vary per row
    u = yy * seg_len + (b * 0.37 % 1)
    s = np.floor(u).astype(int)
    fu = u - s
    gap = np.minimum(np.minimum(fv, 1 - fv) / 0.03, np.minimum(fu, 1 - fu) / 0.006)
    plank = np.clip(gap - 0.5, 0, 1)
    ids = (b * 61 + s * 7) % 499
    tint = np.random.default_rng(41).random((499, 2))[ids]
    rings = np.sin((fv * 6 + fnoise(4, 2, 42) * 3 + tint[..., 0] * 9) * np.pi * 2) * 0.5 + 0.5
    fine = fnoise(300, 1.8, 43)
    tone = 0.8 + 0.25 * tint[..., 1]
    color = rgb(124, 86, 54) * tone[..., None] * (0.82 + 0.16 * rings[..., None] + 0.08 * fine[..., None])
    color = color * plank[..., None] + rgb(30, 20, 14) * (1 - plank[..., None])
    wear = fnoise(5, 2, 44)[..., None]
    color = color * (0.9 + 0.15 * wear)
    save("oak", color, plank * (0.7 + 0.2 * rings + 0.1 * fine), 0.5 + 0.18 * fine - 0.1 * wear[..., 0], 5)


# ---------------------------------------------------------------- lime plaster (tile 8 studs)
def plaster():
    a = fnoise(8, 2, 51); b = fnoise(60, 2, 52); c = fnoise(300, 1.6, 53)
    lum = 0.84 + 0.07 * a + 0.04 * b + 0.03 * c
    color = np.stack([lum * 0.97, lum * 0.94, lum * 0.88], -1)
    save("plaster", color, a * 0.4 + b * 0.4 + c * 0.2, 0.9 - 0.05 * b, 3)


# ---------------------------------------------------------------- bitumen / felt roof (tile 8 studs)
def felt():
    g = fnoise(400, 1.4, 61); p = fnoise(20, 2, 62)
    lum = 0.11 + 0.05 * g + 0.04 * p
    color = np.stack([lum, lum * 1.02, lum * 1.05], -1)
    save("felt", color, g, 0.92, 3)


# ---------------------------------------------------------------- canvas (neutral weave, tinted) tile 2 studs
def canvas():
    wx = np.sin(xx * N / 3.2 * np.pi) * 0.5 + 0.5
    wy = np.sin(yy * N / 3.2 * np.pi) * 0.5 + 0.5
    weave = (wx * wy) ** 0.6
    stain = fnoise(5, 2, 71)
    lum = 0.78 + 0.08 * weave + 0.1 * stain
    color = np.stack([lum, lum, lum], -1)
    save("canvas", color, weave * 0.6 + stain * 0.2, 0.92, 2)


# ---------------------------------------------------------------- forecourt concrete (tile 12 studs, joint on the edge)
def concrete():
    a = fnoise(10, 2, 81); b = fnoise(120, 2, 82); c = fnoise(400, 1.5, 83)
    stains = np.clip((fnoise(4, 2.8, 84) - 0.66) * 2.2, 0, 1)
    lum = 0.6 + 0.05 * a + 0.04 * b + 0.04 * c - 0.08 * stains
    d = np.minimum(np.minimum(xx, 1 - xx), np.minimum(yy, 1 - yy))
    joint = np.clip(d * N / 3.0, 0, 1)                   # 3 px saw-cut joint around the tile edge
    lum = lum * (0.45 + 0.55 * joint)
    color = np.stack([lum, lum * 0.99, lum * 0.96], -1)
    save("concrete", color, b * 0.5 + c * 0.3 + joint * 0.4, 0.86 - 0.2 * stains, 3)


# ---------------------------------------------------------------- brushed metal (neutral, tinted) tile 4 studs
def brushed():
    streak = fnoise(np.array(1.0), 2, 91)
    s = np.random.default_rng(92).standard_normal(N)
    s = np.convolve(np.tile(s, 3), np.ones(9) / 9, mode="same")[N:2 * N]
    lines = (s[:, None] - s.min()) / (s.max() - s.min())
    lum = 0.66 + 0.1 * lines + 0.04 * fnoise(40, 2, 93)
    color = np.stack([lum, lum, lum * 1.02], -1)
    save("brushed", color, np.repeat(lines, N, 1) * 0.3, 0.32 + 0.08 * lines, 1.5)


# ---------------------------------------------------------------- honed marble (tile 4 studs)
def marble():
    w = fnoise(5, 2, 101)
    vein = np.abs(np.sin((xx * 3 + yy * 1.5 + w * 2.6) * np.pi * 2))
    vein = np.clip(1 - vein * 9, 0, 1) * 0.5 + np.clip(1 - np.abs(np.sin((xx * 7 - yy * 2 + w * 4) * np.pi * 2)) * 14, 0, 1) * 0.25
    lum = 0.88 + 0.04 * fnoise(60, 2, 102) - 0.32 * vein
    color = np.stack([lum, lum * 0.985, lum * 0.97], -1)
    save("marble", color, 1 - vein * 0.2, 0.28 + 0.1 * vein, 1)


# ---------------------------------------------------------------- solid walnut furniture top (tile 6 studs, grain along U)
def walnut():
    warp = fnoise(3, 2.2, 111) * 2.5 + fnoise(12, 2, 112) * 0.35
    rings = np.sin((yy * 9 + warp) * np.pi * 2) * 0.5 + 0.5
    rings = rings ** 2.2
    streak = np.repeat(np.convolve(np.tile(np.random.default_rng(113).standard_normal(N), 3), np.ones(5) / 5, mode="same")[N:2 * N][:, None], N, 1)
    streak = (streak - streak.min()) / (streak.max() - streak.min())
    pores = (fnoise(500, 1.2, 114) > 0.78) * 0.12
    lum = 0.72 + 0.2 * rings + 0.12 * streak - pores
    color = rgb(92, 60, 40) * lum[..., None] * (0.92 + 0.12 * fnoise(4, 2, 115)[..., None])
    save("walnut", color, rings * 0.25 + streak * 0.2 - pores, 0.38 + 0.1 * streak - 0.06 * rings, 3)


# ---------------------------------------------------------------- casino carpet (tile 6 studs): burgundy with a muted gold lattice
def carpet():
    rep = 4                                         # motifs across the tile
    u, v = (xx * rep) % 1.0, (yy * rep) % 1.0
    # diamond lattice lines
    d1 = np.abs(((u + v) % 1.0) - 0.5); d2 = np.abs(((u - v) % 1.0) - 0.5)
    lattice = np.clip(1 - np.minimum(d1, d2) / 0.018, 0, 1)
    # a small four-petal rosette in each cell centre
    cu, cv = u - 0.5, v - 0.5
    r = np.sqrt(cu ** 2 + cv ** 2); ang = np.arctan2(cv, cu)
    petal = np.clip(1 - np.abs(r - (0.09 + 0.05 * np.cos(4 * ang))) / 0.02, 0, 1)
    dot = np.clip(1 - r / 0.03, 0, 1)
    motif = np.clip(lattice * 0.85 + petal + dot, 0, 1)
    pile = fnoise(500, 1.2, 121); wear = fnoise(5, 2, 122)
    base = rgb(74, 14, 22) * (0.86 + 0.18 * pile[..., None]) * (0.92 + 0.12 * wear[..., None])
    gold = rgb(150, 112, 52) * (0.8 + 0.25 * pile[..., None])
    color = base * (1 - motif[..., None]) + gold * motif[..., None]
    save("carpet", color, pile * 0.5 + motif * 0.3, 0.95 - 0.05 * motif, 2)


SETS = dict(carpet=carpet, walnut=walnut, brick=brick, stone=stone, paint=paint, oak=oak, plaster=plaster, felt=felt, canvas=canvas, concrete=concrete, brushed=brushed, marble=marble)
if __name__ == "__main__":
    for nm in (sys.argv[1:] or SETS.keys()):
        SETS[nm]()
