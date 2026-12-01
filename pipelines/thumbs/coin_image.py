# Token image for the on-chain Trench County coin (2026-10-22): the game icon's scene (icon_graded.png, no title) with
# the same gold Fredoka lettering, centred and kept inside the inscribed circle, because pump.fun / DexScreener /
# wallets crop coin images to a circle and show them at 40-130 px. Pillow only (no numpy).
# usage: python -I coin_image.py out.png
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops

S = 1000


def font(size):
    f = ImageFont.truetype("Fredoka.ttf", size)
    try:
        f.set_variation_by_axes([700, 100])
    except Exception:
        pass
    return f


def vgrad(w, h, top, bot):
    g = Image.linear_gradient("L").resize((w, h))
    a = Image.new("RGB", (w, h), top)
    b = Image.new("RGB", (w, h), bot)
    return Image.composite(b, a, g)


def lettering(base, lines, cx, y, size, gap):
    W, H = base.size
    mask = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mask)
    F = font(size)
    boxes, cy = [], y
    for text in lines:
        bb = F.getbbox(text)
        w = bb[2] - bb[0]
        d.text((cx - w / 2 - bb[0], cy - bb[1]), text, font=F, fill=255)
        boxes.append((cy, cy + bb[3] - bb[1]))
        cy += (bb[3] - bb[1]) + gap
    outline = mask.filter(ImageFilter.MaxFilter(23))
    glow = outline.filter(ImageFilter.GaussianBlur(26))
    shadow = outline.filter(ImageFilter.GaussianBlur(10))
    fill = Image.new("RGB", (W, H), (255, 160, 20))
    for a, b in boxes:   # gold per line, bright top to deep amber
        fill.paste(vgrad(W, b - a, (255, 238, 150), (255, 160, 20)), (0, a))
    out = base.copy()
    gl = Image.new("RGBA", (W, H), (255, 150, 30, 0)); gl.putalpha(glow.point(lambda v: int(v * 0.6)))
    out.alpha_composite(gl)
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0)); sh.putalpha(shadow.point(lambda v: int(v * 0.75)))
    out.alpha_composite(sh, (6, 11))
    ol = Image.new("RGBA", (W, H), (26, 16, 8, 255)); ol.putalpha(outline)
    out.alpha_composite(ol)
    fl = fill.convert("RGBA"); fl.putalpha(mask)
    out.alpha_composite(fl)
    shine = Image.new("L", (W, H), 0)
    for a, b in boxes:
        band = mask.crop((0, a, W, a + int((b - a) * 0.42))).filter(ImageFilter.MinFilter(7))
        shine.paste(band, (0, a))
    s2 = Image.new("RGBA", (W, H), (255, 255, 255, 0)); s2.putalpha(shine.point(lambda v: int(v * 0.25)))
    out.alpha_composite(s2)
    return out


def main(dst):
    src = Image.open("icon_graded.png").convert("RGBA")
    # zoom in a little: the circle crop loses the corners anyway, and the scene reads bigger at small sizes
    z = int(S * 1.12)
    base = src.resize((z, z), Image.LANCZOS).crop(((z - S) // 2, (z - S) // 2 - 20, (z - S) // 2 + S, (z - S) // 2 + S - 20))
    # darken the top band so the lettering pops
    shade = Image.linear_gradient("L").resize((S, S)).point(lambda v: int(max(0, 150 - v * 0.9)))
    dark = Image.new("RGBA", (S, S), (10, 6, 14, 0)); dark.putalpha(shade)
    base.alpha_composite(dark)
    out = lettering(base, ["TRENCH", "COUNTY"], S // 2, 150, 158, 8)
    out = out.convert("RGB")
    out.save(dst)
    out.resize((512, 512), Image.LANCZOS).save(dst.replace(".png", "_512.png"))


if __name__ == "__main__":
    main(sys.argv[1])
