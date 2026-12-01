# Normalise the M4 AO bakes: enclosed parts (cabin, rims inside the arches) bake nearly black, which reads as a void in
# the game's gloom. Each map is scaled so its 95th percentile sits at 235/255 — the relative occlusion stays, the
# global darkening goes. Run with the Pillow env:  python m4post.py <mapdir>
import sys, os
import numpy as np
from PIL import Image

d = sys.argv[1]
# texture-colour maps (not AO): a fixed lift instead of the p95 normalisation, which would blow them out
TEXTURED = {"WheelF_Tire": 1.5, "WheelR_Tire": 1.5, "WheelF_Disc": 2.0, "WheelR_Disc": 2.0,
            "Cabin_Display": 2.5, "Steering_Display": 3.0, "Body_Carbon": 14.0}   # carbon bakes at ~1.5/255
for f in sorted(os.listdir(d)):
    if not f.endswith("_color.png") or f.endswith("_raw.png"):
        continue
    p = os.path.join(d, f)
    raw = p.replace("_color.png", "_color_raw.png")
    if not os.path.exists(raw) or os.path.getmtime(p) > os.path.getmtime(raw):   # a fresh bake replaces the raw
        os.replace(p, raw)
    a = np.asarray(Image.open(raw).convert("RGB")).astype(np.float64)
    used = a.max(2) > (0 if f.replace("_color.png", "") in TEXTURED else 2)
    if not used.any():
        Image.fromarray(a.astype(np.uint8)).save(p); continue
    lum = a.mean(2)
    p95 = np.percentile(lum[used], 95)
    k = min(235.0 / max(p95, 1.0), 12.0)
    k = TEXTURED.get(f.replace("_color.png", ""), k)
    out = np.clip(a * k, 0, 255)
    # pad the islands outward (mip-mapping and seams sample past the island edges: black specks otherwise)
    filled = used.copy()
    for _ in range(24):
        if filled.all():
            break
        acc = np.zeros_like(out); cnt = np.zeros(filled.shape)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sh = np.roll(np.roll(filled, dy, 0), dx, 1)
            acc += np.roll(np.roll(out, dy, 0), dx, 1) * sh[..., None]; cnt += sh
        grow = (~filled) & (cnt > 0)
        out[grow] = acc[grow] / cnt[grow][:, None]
        filled |= grow
    Image.fromarray(out.astype(np.uint8)).save(p)
    mt = os.path.getmtime(raw); os.utime(p, (mt, mt))   # so a rerun doesn't take the output for a fresh bake
    print(f.ljust(32), "p95 %5.1f  x%.2f  mean %5.1f -> %5.1f" % (p95, k, lum[used].mean(), out.mean(2)[used].mean()))
