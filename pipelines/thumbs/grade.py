# Glowy "Roblox thumbnail" grade: bloom, sun leak, horizon haze, split-tone, saturation, vignette, sharpen.
# usage: python grade.py in.png out.png [preset]   presets: golden (default), dusk
import sys
import numpy as np
from PIL import Image, ImageFilter

PRESETS = {
    "golden": dict(sun=(-0.05, 0.30), sun_col=(1.0, 0.62, 0.28), sun_amt=0.55, haze_y=0.52, haze_col=(1.0, 0.78, 0.55), haze_amt=0.22,
                   shadow=(0.06, 0.10, 0.20), high=(1.06, 0.98, 0.86), sat=1.22, contrast=1.10, bloom_thr=0.62, bloom_amt=0.55),
    "dusk": dict(sun=(0.5, 0.35), sun_col=(0.95, 0.45, 0.65), sun_amt=0.25, haze_y=0.50, haze_col=(0.75, 0.55, 0.95), haze_amt=0.20,
                 shadow=(0.08, 0.06, 0.20), high=(1.05, 0.95, 0.95), sat=1.25, contrast=1.12, bloom_thr=0.55, bloom_amt=0.75),
}


def blur(a, r):
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(r)), float) / 255.0


def grade(src, dst, preset="golden"):
    p = PRESETS[preset]
    img = np.asarray(Image.open(src).convert("RGB"), float) / 255.0
    H, W, _ = img.shape
    yy, xx = np.mgrid[0:H, 0:W]
    u, v = xx / W, yy / H
    # bloom: bright areas bleed light at three scales
    lum = img @ np.array([0.2126, 0.7152, 0.0722])
    bright = img * np.clip((lum - p["bloom_thr"]) / (1 - p["bloom_thr"]), 0, 1)[..., None]
    bloom = 0.5 * blur(bright, 6) + 0.35 * blur(bright, 18) + 0.25 * blur(bright, 48)
    out = 1 - (1 - img) * (1 - bloom * p["bloom_amt"])
    # warm sun leak from just outside the frame
    sx, sy = p["sun"]
    d = np.sqrt(((u - sx) * W / H) ** 2 + (v - sy) ** 2)
    leak = np.exp(-(d / 0.55) ** 2)[..., None] * np.array(p["sun_col"]) * p["sun_amt"]
    out = 1 - (1 - out) * (1 - leak)
    # glowing haze band along the horizon
    band = np.exp(-((v - p["haze_y"]) / 0.16) ** 2)[..., None] * np.array(p["haze_col"]) * p["haze_amt"]
    out = 1 - (1 - out) * (1 - band)
    # split tone: cool shadows, warm highlights
    l2 = (out @ np.array([0.2126, 0.7152, 0.0722]))[..., None]
    out = out * (1 - l2) * (1 + np.array(p["shadow"]) * 0.0) + out * l2 * np.array(p["high"]) + (1 - l2) * np.array(p["shadow"]) * 0.18
    # saturation + gentle S-curve
    g = (out @ np.array([0.2126, 0.7152, 0.0722]))[..., None]
    out = g + (out - g) * p["sat"]
    out = 0.5 + (out - 0.5) * p["contrast"]
    out = np.clip(out, 0, 1)
    out = out ** 0.96
    # vignette
    vd = np.sqrt(((u - 0.5) * 1.1) ** 2 + ((v - 0.5) * 1.0) ** 2)
    out *= (1 - 0.38 * np.clip((vd - 0.35) / 0.45, 0, 1) ** 1.6)[..., None]
    im = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8))
    im = im.filter(ImageFilter.UnsharpMask(radius=1.6, percent=55, threshold=2))
    im.save(dst)


if __name__ == "__main__":
    grade(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "golden")
