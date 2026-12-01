# Trench County 100 note (our own fictional design, not a real currency): muted green/cream, guilloche lines,
# corner numerals, a laurel medallion. Square 1024 image; the Blender UVs stretch it to the note's 2.2:1 shape.
# usage: python banknote.py  -> out/note_color.png (+ a flat normal / rough so it works as a PBR set)
import os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
yy, xx = np.mgrid[0:N, 0:N] / N
# paper + soft tone bands
base = np.zeros((N, N, 3))
base[..., 0], base[..., 1], base[..., 2] = 0.80, 0.82, 0.70
tone = 0.5 + 0.5 * np.cos((xx - 0.5) * math.pi * 1.2)
green = np.array([0.42, 0.55, 0.40])
img = base * (1 - 0.35 * tone[..., None]) + green * 0.35 * tone[..., None]
# guilloche: interfering sine line families
g1 = np.abs(np.sin((yy * 40 + np.sin(xx * 18) * 1.6) * math.pi))
g2 = np.abs(np.sin((yy * 40 - np.sin(xx * 18 + 1.3) * 1.6) * math.pi))
lines = (np.minimum(g1, g2) < 0.08).astype(float)
img = img * (1 - 0.18 * lines[..., None])
# border frame
frame = ((xx < 0.04) | (xx > 0.96) | (yy < 0.07) | (yy > 0.93)).astype(float)
inner = ((xx > 0.055) & (xx < 0.945) & (yy > 0.095) & (yy < 0.905)).astype(float)
img = img * (1 - 0.30 * frame[..., None]) * (1 - 0.0 * inner[..., None])
im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8))
d = ImageDraw.Draw(im)
INK = (52, 74, 56)
try:
    big = ImageFont.truetype("C:/Windows/Fonts/georgiab.ttf", 150)
    mid = ImageFont.truetype("C:/Windows/Fonts/georgiab.ttf", 64)
    small = ImageFont.truetype("C:/Windows/Fonts/georgia.ttf", 46)
except OSError:
    big = mid = small = ImageFont.load_default()
# medallion with laurel
cx, cy, R = 512, 512, 230
d.ellipse((cx - R, cy - R, cx + R, cy + R), outline=INK, width=10)
d.ellipse((cx - R + 26, cy - R + 26, cx + R - 26, cy + R - 26), fill=(196, 204, 172))
for side in (-1, 1):                       # laurel: two sprays of leaves curving up either side of the numeral
    for k in range(8):
        a = math.radians(130 + k * 15)
        px, py = cx + side * math.cos(a) * -168, cy - math.sin(a) * -150
        tilt = Image.new("RGBA", (40, 80), (0, 0, 0, 0))
        ImageDraw.Draw(tilt).ellipse((6, 4, 34, 76), fill=INK + (255,))
        tilt = tilt.rotate(-side * (k * 15 - 50), expand=True)
        im.paste(tilt, (int(px - tilt.width / 2), int(py - tilt.height / 2)), tilt)
d.text((cx, cy - 6), "100", fill=INK, font=big, anchor="mm")
# corner numerals + legend
for (x, y) in ((110, 150), (914, 150), (110, 874), (914, 874)):
    d.text((x, y), "100", fill=INK, font=mid, anchor="mm")
d.text((512, 150), "TRENCH COUNTY", fill=INK, font=small, anchor="mm")
d.text((512, 874), "ONE HUNDRED", fill=INK, font=small, anchor="mm")
im = im.filter(ImageFilter.GaussianBlur(0.6))
im.save(os.path.join(OUT, "note_color.png"))
Image.new("RGB", (64, 64), (128, 128, 255)).save(os.path.join(OUT, "note_normal.png"))
Image.new("L", (64, 64), 200).save(os.path.join(OUT, "note_rough.png"))
print("wrote note")
