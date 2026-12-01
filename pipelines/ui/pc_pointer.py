"""TrenchOS mouse pointer (2026-10-21): a crisp arrow, white with a thin near-black edge and a soft shadow, drawn at 4x
and downsampled. 64 x 64, tip at (8, 6) px. run: thumbenv python -I ui/pc_pointer.py -> ui/out/pc_pointer.png"""
from PIL import Image, ImageDraw, ImageFilter
import os
S = 4
W = 64 * S
pts = [(0, 0), (0, 34), (8, 26.5), (14.5, 40), (20, 37.5), (13.8, 24.5), (24.5, 24.5)]
def poly(dx, dy, k=1.0):
    return [((x * k + 8 + dx) * S, (y * k + 6 + dy) * S) for x, y in pts]
shadow = Image.new("L", (W, W), 0)
ImageDraw.Draw(shadow).polygon(poly(1.5, 2.5), fill=150)
shadow = shadow.filter(ImageFilter.GaussianBlur(3 * S))
img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
img.putalpha(shadow)
img = Image.composite(Image.new("RGBA", (W, W), (0, 0, 0, 255)), Image.new("RGBA", (W, W), (0, 0, 0, 0)), shadow)
d = ImageDraw.Draw(img)
P = poly(0, 0)
d.polygon(P, fill=(250, 250, 248, 255))
d.line(P + [P[0]], fill=(16, 18, 22, 255), width=int(2.2 * S), joint="curve")
img = img.resize((64, 64), Image.LANCZOS)
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out", "pc_pointer.png")
img.save(out); print(out)
