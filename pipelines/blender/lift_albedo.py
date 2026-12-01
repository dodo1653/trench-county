# Lift baked cabin colour maps to a target mean brightness (sRGB 0..255), in linear space.
# The enclosed-cabin AO bake leaves black leather near 20/255, which reads as a void in Roblox's gloom.
# Dark texels get the full gain; texels that are already bright (stitch thread, chrome) are left alone.
# usage: python lift_albedo.py <color.png> <target_mean> [more pairs...]   (keeps <name>_raw.png the first time)
import sys, os, shutil
import numpy as np
from PIL import Image


def lift(path, target):
    raw = path.replace("_color.png", "_color_raw.png")
    if not os.path.exists(raw):
        shutil.copyfile(path, raw)
    im = Image.open(raw).convert("RGB")
    s = np.asarray(im).astype(np.float64) / 255.0
    lin = s ** 2.2
    used = s.sum(2) > 3 / 255                       # skip the empty atlas background
    mean = s[used].mean()
    k = (target / 255.0 / mean) ** 2.2
    lum = lin.mean(2, keepdims=True)
    w = 1.0 - np.clip((lum - 0.12) / 0.25, 0, 1)    # 1 for dark texels, 0 for bright ones
    out = lin * (1 + (k - 1) * w)
    out = np.clip(out, 0, 1) ** (1 / 2.2)
    Image.fromarray((out * 255 + 0.5).astype(np.uint8)).save(path)
    print(os.path.basename(path), "mean", round(mean * 255, 1), "->", round(out[used].mean() * 255, 1))


if __name__ == "__main__":
    a = sys.argv[1:]
    for i in range(0, len(a), 2):
        lift(a[i], float(a[i + 1]))
