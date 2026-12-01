# Title overlay: "RBXfun" in Fredoka Bold with a gold gradient, thick dark outline, soft glow and a tagline pill.
# usage: python title.py in.png out.png [anchor]   anchor: left (default) | centre
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont


def font(size, weight=700, width=100):
    f = ImageFont.truetype("Fredoka.ttf", size)
    f.set_variation_by_axes([weight, width])
    return f


def title(src, dst, anchor="left"):
    base = Image.open(src).convert("RGBA")
    W, H = base.size
    F = font(250)
    text = "RBXfun"
    tw, th = F.getbbox(text)[2], F.getbbox(text)[3]
    x = 90 if anchor == "left" else (W - tw) // 2
    y = 60
    # mask of the letters, and an outline grown from it
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).text((x, y), text, font=F, fill=255)
    outline = mask.filter(ImageFilter.MaxFilter(25))
    glow = outline.filter(ImageFilter.GaussianBlur(28))
    shadow = outline.filter(ImageFilter.GaussianBlur(10))
    # gold gradient fill (top bright to deep amber) with a soft highlight band
    yy = np.linspace(0, 1, H)[:, None]
    top, bot = np.array([255, 236, 140]), np.array([255, 168, 24])
    t = np.clip((yy - y / H) / (th / H), 0, 1)
    grad = np.broadcast_to((top * (1 - t) + bot * t)[:, None, :], (H, W, 3))
    fill = Image.fromarray(np.uint8(grad)).convert("RGBA")
    out = base.copy()
    # warm glow behind, drop shadow, outline, then the fill
    gl = Image.new("RGBA", (W, H), (255, 160, 40, 0)); gl.putalpha(glow.point(lambda v: int(v * 0.55)))
    out.alpha_composite(gl)
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0)); sh.putalpha(shadow.point(lambda v: int(v * 0.6)))
    out.alpha_composite(sh, (8, 14))
    ol = Image.new("RGBA", (W, H), (28, 18, 10, 255)); ol.putalpha(outline)
    out.alpha_composite(ol)
    fl = fill.copy(); fl.putalpha(mask)
    out.alpha_composite(fl)
    # thin inner shine on the top half of the letters
    shine = Image.new("RGBA", (W, H), (255, 255, 255, 0))
    sm = mask.crop((0, 0, W, y + int(th * 0.45))).filter(ImageFilter.MinFilter(9))
    sh2 = Image.new("L", (W, H), 0); sh2.paste(sm, (0, 0))
    shine.putalpha(sh2.point(lambda v: int(v * 0.22)))
    out.alpha_composite(shine)
    # tagline pill
    tag = "TRADE  •  DRIVE  •  GET RICH"
    TF = font(52, 600)
    bw = TF.getbbox(tag)[2] + 70
    px, py = x + 12, y + th + 34
    pill = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(pill)
    d.rounded_rectangle((px, py, px + bw, py + 84), radius=42, fill=(18, 20, 28, 210), outline=(255, 201, 51, 255), width=4)
    d.text((px + 35, py + 13), tag, font=TF, fill=(255, 255, 255, 255))
    out.alpha_composite(pill)
    out.convert("RGB").save(dst)


if __name__ == "__main__":
    title(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "left")
