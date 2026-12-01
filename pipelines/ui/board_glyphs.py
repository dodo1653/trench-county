"""Tab player list header glyphs (2026-10-23): one strip of 3 cells x 64 px, plain off-white silhouettes with the same
visual weight so they can share one tint in game: 0 cash ($), 1 bank (pediment, columns, base), 2 ROL (the ROLANA card's
three slanted bars). run: python -I board_glyphs.py <out.png>
"""
import sys
from PIL import Image, ImageDraw, ImageFont

C, K = 64, 8
N = C * K
INK = (240, 240, 236, 255)


def s(v):
    return int(v * K)


def cash(d):
    f = ImageFont.truetype("C:/Windows/Fonts/seguibl.ttf", s(52))
    box = d.textbbox((0, 0), "$", font=f)
    w, h = box[2] - box[0], box[3] - box[1]
    d.text(((N - w) / 2 - box[0], (N - h) / 2 - box[1]), "$", font=f, fill=INK)


def bank(d):
    d.polygon([(s(32), s(9)), (s(55), s(21)), (s(9), s(21))], fill=INK)
    for x in (13, 24.5, 36, 47.5):
        d.rectangle((s(x), s(25), s(x + 4.5), s(46)), fill=INK)
    d.rectangle((s(9), s(49), s(55), s(55)), fill=INK)


def rol(d):
    # three bars, alternately slanted like the ROLANA mark
    for i, (y, lean) in enumerate(((12, 1), (28, -1), (44, 1))):
        h, x0, x1, sk = 9, 12, 52, 7
        if lean > 0:
            pts = [(x0 + sk, y), (x1, y), (x1 - sk, y + h), (x0, y + h)]
        else:
            pts = [(x0, y), (x1 - sk, y), (x1, y + h), (x0 + sk, y + h)]
        d.polygon([(s(a), s(b)) for a, b in pts], fill=INK)


sheet = Image.new("RGBA", (C * 3, C), (0, 0, 0, 0))
for i, fn in enumerate((cash, bank, rol)):
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    fn(ImageDraw.Draw(im))
    sheet.paste(im.resize((C, C), Image.LANCZOS), (i * C, 0))
sheet.save(sys.argv[1])
print("sheet", sheet.size)
