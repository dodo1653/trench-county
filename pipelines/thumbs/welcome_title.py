# Welcome-screen title (transparent PNG for the in-game loading screen): "TRENCH HAVEN" in Rye, worn cream with a soft
# shadow, the motto "TRADE MEMES  ·  LIVE LIFE" in letter-spaced Cinzel gold underneath. Same lettering as the thumbnails.
# usage: python welcome_title.py out.png
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
RYE = os.path.join(HERE, "fonts", "Rye-Regular.ttf")
CINZEL = os.path.join(HERE, "fonts", "Cinzel[wght].ttf")
W, H = 2900, 560
img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
title_f = ImageFont.truetype(RYE, 230)
motto_f = ImageFont.truetype(CINZEL, 64)
try:
    motto_f.set_variation_by_axes([700])
except Exception:
    pass
d = ImageDraw.Draw(img)
text = "TRENCH HAVEN"
tw = d.textlength(text, font=title_f)
bb = title_f.getbbox(text)
x, y = (W - tw) / 2, 40 - bb[1] + 20
mask = Image.new("L", (W, H), 0)
ImageDraw.Draw(mask).text((x, y), text, font=title_f, fill=255)
rng = np.random.default_rng(3)
wear = Image.fromarray(((rng.random((H, W)) > 0.012) * 255).astype(np.uint8))
worn = Image.fromarray(np.minimum(np.asarray(mask), np.asarray(wear)))
shadow = mask.filter(ImageFilter.GaussianBlur(9))
sl = Image.new("RGBA", (W, H), (0, 0, 0, 0)); sl.putalpha(shadow.point(lambda p: int(p * 0.8)))
img.alpha_composite(sl, (5, 9))
cream = Image.new("RGBA", (W, H), (238, 226, 202, 255)); cream.putalpha(worn)
img.alpha_composite(cream)
motto = "TRADE MEMES  ·  LIVE LIFE"
track = 22
mw = sum(d.textlength(c, font=motto_f) + track for c in motto) - track
mx, my = (W - mw) / 2, y + bb[3] + 46
ml = Image.new("RGBA", (W, H), (0, 0, 0, 0)); md = ImageDraw.Draw(ml)
cx = mx
for c in motto:
    md.text((cx + 2, my + 3), c, font=motto_f, fill=(0, 0, 0, 220)); cx += d.textlength(c, font=motto_f) + track
img.alpha_composite(ml.filter(ImageFilter.GaussianBlur(4)))
cx = mx
d2 = ImageDraw.Draw(img)
for c in motto:
    d2.text((cx, my), c, font=motto_f, fill=(214, 172, 96, 255)); cx += d.textlength(c, font=motto_f) + track
img = img.crop(img.getbbox())
pad = Image.new("RGBA", (img.width + 40, img.height + 40), (0, 0, 0, 0)); pad.alpha_composite(img, (20, 20))
pad.save(sys.argv[1])
print("wrote", sys.argv[1], pad.size)
