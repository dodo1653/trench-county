# Trench Haven title for the 16:9 thumbnails: "TRENCH HAVEN" in Rye (western wood type, RDR2 feel), worn cream with a
# soft dark shadow (no glow), and the motto "TRADE MEMES  ·  LIVE LIFE" in letter-spaced Cinzel gold. A gentle dark
# gradient sits behind the lettering for legibility.
# usage: python title_tc.py in.png out.png [left|right|centre] [top|bottom]
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
RYE = os.path.join(HERE, "fonts", "Rye-Regular.ttf")
CINZEL = os.path.join(HERE, "fonts", "Cinzel[wght].ttf")


def spaced(draw, xy, text, font, fill, tracking, stroke=0):
    x, y = xy
    for ch in text:
        draw.text((x, y), ch, font=font, fill=fill, stroke_width=stroke, stroke_fill=fill)
        x += draw.textlength(ch, font=font) + tracking
    return x


def width_spaced(draw, text, font, tracking):
    return sum(draw.textlength(ch, font=font) + tracking for ch in text) - tracking


def main(src, dst, h="left", v="bottom"):
    base = Image.open(src).convert("RGBA")
    W, H = base.size
    title_f = ImageFont.truetype(RYE, int(H * 0.115))
    motto_f = ImageFont.truetype(CINZEL, int(H * 0.034))
    try:
        motto_f.set_variation_by_axes([700])
    except Exception:
        pass
    probe = ImageDraw.Draw(base)
    tw = probe.textlength("TRENCH HAVEN", font=title_f)
    motto = "TRADE MEMES  \u00b7  LIVE LIFE"
    mw = width_spaced(probe, motto, motto_f, int(H * 0.012))
    margin = int(W * 0.045)
    x = margin if h == "left" else (W - margin - tw if h == "right" else (W - tw) / 2)
    ty = int(H * 0.07) if v == "top" else int(H * 0.74)
    my = ty + int(H * 0.135)
    # legibility: a soft dark gradient behind the text block
    yy, xx = np.mgrid[0:H, 0:W]
    cx = x + tw / 2
    cy = ty + H * 0.09
    d = np.sqrt(((xx - cx) / (tw * 0.75)) ** 2 + ((yy - cy) / (H * 0.22)) ** 2)
    shade = np.clip(1 - d, 0, 1) ** 1.2 * 0.62
    sh = Image.new("RGBA", (W, H), (8, 6, 6, 0)); sh.putalpha(Image.fromarray(np.uint8(shade * 255)))
    base.alpha_composite(sh)
    # title mask with a little wear (fine speckle eaten out of the letters)
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).text((x, ty), "TRENCH HAVEN", font=title_f, fill=255)
    rng = np.random.default_rng(3)
    wear = (rng.random((H, W)) > 0.012).astype(np.uint8) * 255
    wear = Image.fromarray(wear)
    mask_worn = Image.fromarray(np.minimum(np.asarray(mask), np.asarray(wear)))
    shadow = mask.filter(ImageFilter.GaussianBlur(6))
    s_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0)); s_layer.putalpha(shadow.point(lambda p: int(p * 0.75)))
    base.alpha_composite(s_layer, (int(H * 0.004), int(H * 0.007)))
    cream = Image.new("RGBA", (W, H), (238, 226, 202, 255)); cream.putalpha(mask_worn)
    base.alpha_composite(cream)
    # motto, centred under the title
    mx = x + (tw - mw) / 2
    mlayer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    md = ImageDraw.Draw(mlayer)
    spaced(md, (mx + 1, my + 2), motto, motto_f, (0, 0, 0, 235), int(H * 0.012), stroke=4)
    base.alpha_composite(mlayer.filter(ImageFilter.GaussianBlur(3)))
    base.alpha_composite(mlayer.filter(ImageFilter.GaussianBlur(8)))
    md2 = ImageDraw.Draw(base)
    spaced(md2, (mx, my), motto, motto_f, (214, 172, 96, 255), int(H * 0.012))
    base.convert("RGB").save(dst)
    print("wrote", dst)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "left", sys.argv[4] if len(sys.argv) > 4 else "bottom")
