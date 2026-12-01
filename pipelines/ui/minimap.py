"""Trench County minimap / map image (2026-10-21).

Input: the top-down samples Studio posts (scratchpad/recv/map_*.txt: one sample per stud over X -320..640, Z -280..280;
per sample a category G grass, R road, P paving, L road paint, W water, K rock, S sand, B building, T tree, . nothing,
a height and a building id). Output: a calm, flat GPS-style map (GTA 6 leak minimap mood: muted slate ground, light
roads, soft-edged buildings with a faint shadow, no outlines), drawn at 2 px per stud with anti-aliased, rounded edges,
split into 2 x 2 tiles of 960 x 560 for upload (Roblox caps images at 1024).

run: thumbenv python -I minimap.py <recv dir> <out dir>
"""
import sys, os, glob, json
import numpy as np
from scipy import ndimage
from PIL import Image, ImageDraw

# 2026-10-21: the whole island (north shore, West End, both seas); samples every STEP studs (m2_*.txt), 5 x 3 tiles
# of 992 x 800. The first version (town only, 1-stud samples, 2 x 2 tiles) is minimap_v1.py.
X0, X1, Z0, Z1 = -1840, 640, -900, 300
W, H = X1 - X0, Z1 - Z0
S = 2      # px per stud
STEP = 2   # studs per sample
TX, TY = 5, 3

def load(recv):
    h, w = H // STEP, W // STEP
    cat = np.full((h, w), ".", dtype="<U1")
    hgt = np.zeros((h, w), dtype=np.float32)
    bid = np.zeros((h, w), dtype=np.int32)
    for f in glob.glob(os.path.join(recv, "m2_*.txt")):
        if "buildings" in f:
            continue
        for line in open(f, encoding="latin-1").read().splitlines():
            parts = line.split("|")
            if len(parts) != 4:
                continue
            z = (int(parts[0]) - Z0) // STEP
            if not (0 <= z < h):
                continue
            cat[z, :] = list(parts[1][:w].ljust(w, "."))
            hgt[z, :] = [(ord(c) - 40) * 2 - 40 for c in parts[2][:w].ljust(w, "(")]
            bid[z, :] = [0 if c == "." else ord(c) - 40 for c in parts[3][:w].ljust(w, ".")]
    return cat, hgt, bid

def soft(mask, sigma=1.1, lo=0.38, hi=0.62):
    """Bilinear upsample to S px/stud, blur, then a tight smoothstep: anti-aliased edges with slightly rounded corners."""
    m = ndimage.zoom(mask.astype(np.float32), S * STEP, order=1)
    m = ndimage.gaussian_filter(m, sigma)
    t = np.clip((m - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)

SS = 3   # vector layers are drawn at SS x the output scale, then box-filtered down: smooth anti-aliased edges

def vec_mask(draw_fn, fill_holes=False):
    im = Image.new("L", (W * S * SS, H * S * SS), 0)
    d = ImageDraw.Draw(im)
    def P(x, z):
        return ((x - X0) * S * SS, (z - Z0) * S * SS)
    draw_fn(d, P, S * SS)
    if fill_holes:
        # buildings whose only tall colliders are their walls come out as outlines: fill what the walls enclose
        a = ndimage.binary_fill_holes(np.asarray(im) > 127)
        im = Image.fromarray((a * 255).astype(np.uint8), "L")
    im = im.resize((W * S, H * S), Image.BOX)
    return np.asarray(im, dtype=np.float32) / 255.0

def road_mask(roads, extra):
    def fn(d, P, k):
        for r in roads:
            pts = r["pts"]
            for i in range(len(pts)):
                x, z, hw = pts[i][0], pts[i][1], pts[i][2]
                w = (hw + (pts[i][3] if extra else 0))
                cx, cz = P(x, z)
                d.ellipse((cx - w * k, cz - w * k, cx + w * k, cz + w * k), fill=255)
                if i > 0:
                    d.line([P(pts[i - 1][0], pts[i - 1][1]), (cx, cz)], fill=255, width=int(2 * w * k))
    return vec_mask(fn)

def bld_shapes(polys, houses=None):
    """Houses keep their exact collider rectangles; every other building is drawn as the outline of all its pieces
    (its walls have door gaps, so filling holes alone left the cafe, bank and shops hollow)."""
    from scipy.spatial import ConvexHull
    shapes, groups = [], {}
    for b in polys:
        is_house = b["m"].startswith("House_")
        if (houses is True and not is_house) or (houses is False and is_house):
            continue
        if is_house or b["m"] in ("NewTownStation", "Monarch"):
            shapes.append(b["c"])
        else:
            groups.setdefault(b["m"], []).extend(b["c"])
    for m, pts in groups.items():
        a = np.array(pts)
        if len(a) >= 3:
            hull = ConvexHull(a)
            shapes.append([tuple(a[i]) for i in hull.vertices])
    return shapes

def bld_mask(shapes, dx=0.0, dz=0.0):
    def fn(d, P, k):
        for c in shapes:
            d.polygon([P(x + dx, z + dz) for x, z in c], fill=255)
    return vec_mask(fn, True)

def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)

# 2026-10-21 (user: "more colourful"): living greens, warm sand, a blue sea that lightens over the shallows, light
# warm roads, slate-blue town buildings and terracotta house roofs (the muted first palette: minimap_v2_muted.py)
PAL = dict(
    off=hexc("#1a3d52"), grass=hexc("#4a6b3f"), rock=hexc("#7a766c"), sand=hexc("#cdb27c"),
    water=hexc("#21587a"), shallow=hexc("#3f8fae"), pave=hexc("#9a9d9f"), road=hexc("#dcd6c6"), paint=hexc("#f2efe6"),
    bld=hexc("#6f7f93"), bldTop=hexc("#8697ab"), house=hexc("#a8654a"), houseTop=hexc("#bf7a5a"),
    shadow=hexc("#1c2a20"), tree=hexc("#355536"),
)

def over(img, color, alpha):
    a = alpha[..., None]
    return img * (1 - a) + color * a

def main(recv, out):
    cat, hgt, bid = load(recv)
    roads = json.load(open(os.path.join(recv, "m2_roads.json")))
    for r in roads:   # m2 points carry their own sidewalk width (only inside the towns)
        r["pts"] = [(p[0], p[1], p[2], p[3]) for p in r["pts"]]
    polys = json.load(open(os.path.join(recv, "m2_buildings.json")))["polys"]
    blds, homes = bld_shapes(polys, False), bld_shapes(polys, True)
    known = cat != "."
    img = np.zeros((H * S, W * S, 3), dtype=np.float32) + PAL["off"]
    # ground everywhere we have terrain, with a soft hillshade from the heights
    # no data (beyond the sampled terrain) reads as open country, a shade darker than the lawns
    img = img * 0 + PAL["off"]   # no data = the void past the island edge (whole-island map: everything else is sampled)
    img = over(img, PAL["grass"], soft(known, 6.0))
    hz = ndimage.gaussian_filter(ndimage.zoom(hgt, S * STEP, order=1), 3.0)
    gy, gx = np.gradient(hz)
    shade = np.clip(-(gx * 0.7 + gy * 0.7) * 0.9, -1, 1)   # light from the north-west
    img += (shade[..., None] * 14.0) * soft(known, 1.6)[..., None]
    img = over(img, PAL["sand"], soft(cat == "S", 3.0))
    img = over(img, PAL["rock"], soft(cat == "K", 3.0))
    # the sea: deep blue, lighter over the shallows near the shore
    wat = cat == "W"
    dist = ndimage.distance_transform_edt(wat) * STEP          # studs from the shore
    depth = ndimage.zoom(np.clip(dist / 70.0, 0, 1).astype(np.float32), S * STEP, order=1)
    seacol = PAL["shallow"][None, None, :] * (1 - depth[..., None]) + PAL["water"][None, None, :] * depth[..., None]
    wm = soft(wat, 3.0)[..., None]
    img = img * (1 - wm) + seacol * wm
    img = over(img, PAL["tree"], soft(cat == "T", 2.5))
    # paved ground (forecourts, yards, driveways) from the samples, smoothed past the 4-stud voxel steps
    img = over(img, PAL["pave"], soft((cat == "P") | (cat == "B"), 2.6))
    # roads: vector strokes along the real centre lines (sidewalk band, then the carriageway)
    img = over(img, PAL["pave"], road_mask(roads, True))
    img = over(img, PAL["road"], road_mask(roads, False))
    # roundabout islands (ring roads R1..R3): grass back inside each ring
    rings = []
    for r in roads:
        if r["name"] in ("R1", "R2", "R3"):
            a_ = np.array([(p[0], p[1]) for p in r["pts"]])
            c = a_.mean(0)
            rad = float(np.mean(np.linalg.norm(a_ - c, axis=1)))
            rings.append((c[0], c[1], rad - r["pts"][0][2]))
    if rings:
        def isl(d, P, k):
            for cx, cz, rr in rings:
                x, z = P(cx, cz)
                d.ellipse((x - rr * k, z - rr * k, x + rr * k, z + rr * k), fill=255)
        img = over(img, PAL["grass"], vec_mask(isl))
    # buildings: vector footprints from the colliders, a faint shadow down-right and a slightly lighter roof inset
    for shapes, base, top in ((blds, PAL["bld"], PAL["bldTop"]), (homes, PAL["house"], PAL["houseTop"])):
        bm = bld_mask(shapes)
        sh = bld_mask(shapes, 1.4, 1.4)
        img = over(img, PAL["shadow"], np.clip(sh - bm, 0, 1) * 0.6)
        img = over(img, base, bm)
        inner = np.clip(ndimage.grey_erosion(bm, size=(3, 3)), 0, 1)
        img = over(img, top, inner * 0.55)
    img = np.clip(img, 0, 255).astype(np.uint8)
    os.makedirs(out, exist_ok=True)
    full = Image.fromarray(img, "RGB")
    full.save(os.path.join(out, "map_full.png"))
    tw, th = W * S // TX, H * S // TY
    for j in range(TY):
        for i in range(TX):
            full.crop((i * tw, j * th, (i + 1) * tw, (j + 1) * th)).save(os.path.join(out, f"map_{j}{i}.png"))
    print("map", full.size, "tiles", tw, th)

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
