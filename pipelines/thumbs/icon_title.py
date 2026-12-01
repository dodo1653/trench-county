# Square game icon title: "TRENCH / HAVEN" stacked, Fredoka Bold, gold gradient, thick dark outline, warm glow.
# usage: python icon_title.py in.png out.png        (same lettering recipe as title.py, sized for 1024x1024)
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont


def font(size, weight=700):
    f = ImageFont.truetype("Fredoka.ttf", size)
    f.set_variation_by_axes([weight, 100])
    return f


def lettering(base, lines, x, y, sizes, gap):
    W, H = base.size
    mask = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mask)
    boxes = []
    cy = y
    for text, size in zip(lines, sizes):
        F = font(size)
        bb = F.getbbox(text)
        d.text((x - bb[0], cy - bb[1]), text, font=F, fill=255)
        boxes.append((cy, cy + bb[3] - bb[1]))
        cy += (bb[3] - bb[1]) + gap
    top, bot = boxes[0][0], boxes[-1][1]
    outline = mask.filter(ImageFilter.MaxFilter(21))
    glow = outline.filter(ImageFilter.GaussianBlur(24))
    shadow = outline.filter(ImageFilter.GaussianBlur(9))
    # gold gradient per line (bright top to deep amber), so each word has its own shine
    grad = np.zeros((H, W, 3))
    t_all = np.zeros(H)
    for (a, b) in boxes:
        t_all[a:b] = np.linspace(0, 1, b - a)
    top_c, bot_c = np.array([255, 238, 150]), np.array([255, 160, 20])
    grad[:] = (top_c * (1 - t_all[:, None]) + bot_c * t_all[:, None])[:, None, :]
    fill = Image.fromarray(np.uint8(grad)).convert("RGBA")
    out = base.copy()
    gl = Image.new("RGBA", (W, H), (255, 150, 30, 0)); gl.putalpha(glow.point(lambda v: int(v * 0.6)))
    out.alpha_composite(gl)
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0)); sh.putalpha(shadow.point(lambda v: int(v * 0.7)))
    out.alpha_composite(sh, (6, 11))
    ol = Image.new("RGBA", (W, H), (26, 16, 8, 255)); ol.putalpha(outline)
    out.alpha_composite(ol)
    fl = fill.copy(); fl.putalpha(mask)
    out.alpha_composite(fl)
    # inner shine on the upper part of each line
    shine_mask = Image.new("L", (W, H), 0)
    for (a, b) in boxes:
        band = mask.crop((0, a, W, a + int((b - a) * 0.42))).filter(ImageFilter.MinFilter(7))
        shine_mask.paste(band, (0, a))
    sh2 = Image.new("RGBA", (W, H), (255, 255, 255, 0)); sh2.putalpha(shine_mask.point(lambda v: int(v * 0.25)))
    out.alpha_composite(sh2)
    return out


def main(src, dst):
    base = Image.open(src).convert("RGBA")
    # darken the top-left a touch so the lettering pops off the ceiling
    W, H = base.size
    yy, xx = np.mgrid[0:H, 0:W]
    v = np.clip(1 - np.hypot(xx / W, yy / H) / 0.75, 0, 1) ** 1.6 * 0.38
    shade = Image.new("RGBA", (W, H), (8, 6, 12, 0)); shade.putalpha(Image.fromarray(np.uint8(v * 255)))
    base.alpha_composite(shade)
    out = lettering(base, ["TRENCH", "HAVEN"], 44, 40, [150, 150], 10)
    out.convert("RGB").save(dst)
    out.convert("RGB").resize((512, 512), Image.LANCZOS).save(dst.replace(".png", "_512.png"))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
