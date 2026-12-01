# Stitch narrow-FOV Roblox captures (same camera position, known look directions) into one wide rectilinear image.
# usage: python stitch.py manifest.json out.png
# manifest: {"out": [W, H], "hfov": deg, "centre": [dx, dy, dz], "tile_vfov": deg,
#            "tiles": [{"file": path, "dir": [dx, dy, dz]}, ...]}
# Camera convention as Roblox CFrame.lookAt(eye, eye + dir) with world up = +Y.
import json, sys
import numpy as np
from PIL import Image


def basis(d):
    look = np.asarray(d, float); look /= np.linalg.norm(look)
    right = np.cross(look, [0.0, 1.0, 0.0]); right /= np.linalg.norm(right)
    up = np.cross(right, look)
    return right, up, look


def main(manifest, out_path):
    m = json.load(open(manifest))
    W, H = m["out"]
    f_out = (W / 2) / np.tan(np.radians(m["hfov"] / 2))
    R, U, L = basis(m["centre"])
    xs = (np.arange(W) + 0.5 - W / 2) / f_out
    ys = -(np.arange(H) + 0.5 - H / 2) / f_out
    X, Y = np.meshgrid(xs, ys)
    dirs = X[..., None] * R + Y[..., None] * U + L
    dirs /= np.linalg.norm(dirs, axis=-1, keepdims=True)
    acc = np.zeros((H, W, 3)); wsum = np.zeros((H, W))
    for t in m["tiles"]:
        img = np.asarray(Image.open(t["file"]).convert("RGB"), float) / 255.0
        h, w, _ = img.shape
        f_t = (h / 2) / np.tan(np.radians(m["tile_vfov"] / 2))
        r, u, l = basis(t["dir"])
        z = dirs @ l
        ok = z > 0.05
        px = w / 2 + f_t * (dirs @ r) / np.where(ok, z, 1) - 0.5
        py = h / 2 - f_t * (dirs @ u) / np.where(ok, z, 1) - 0.5
        inside = ok & (px >= 0) & (px <= w - 1.001) & (py >= 0) & (py <= h - 1.001)
        # feather toward the tile edges so seams blend away
        edge = np.minimum(np.minimum(px, w - 1 - px) / w, np.minimum(py, h - 1 - py) / h)
        wt = np.where(inside, np.clip(edge * 10, 0, 1) ** 2, 0)
        x0 = np.clip(np.floor(px).astype(int), 0, w - 2); y0 = np.clip(np.floor(py).astype(int), 0, h - 2)
        fx = np.clip(px - x0, 0, 1)[..., None]; fy = np.clip(py - y0, 0, 1)[..., None]
        s = (img[y0, x0] * (1 - fx) * (1 - fy) + img[y0, x0 + 1] * fx * (1 - fy) +
             img[y0 + 1, x0] * (1 - fx) * fy + img[y0 + 1, x0 + 1] * fx * fy)
        acc += s * wt[..., None]; wsum += wt
    miss = wsum < 1e-6
    out = acc / np.maximum(wsum, 1e-6)[..., None]
    print("uncovered pixels:", int(miss.sum()))
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(out_path)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
