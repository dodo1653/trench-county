# Side silhouette of a generic coupe for the fuel UI (white body, transparent wheels arches -> wheels drawn separately).
import os, math
from PIL import Image, ImageDraw, ImageFilter
W, H = 1600, 560
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
# body profile (clockwise from the front bumper bottom)
body = [(70, 380), (60, 330), (90, 300), (300, 265), (520, 250), (640, 160), (760, 112), (960, 104), (1120, 128), (1260, 210),
        (1450, 238), (1540, 262), (1555, 320), (1545, 380), (1480, 404), (120, 404)]
def chaikin(pts, n=4):
    for _ in range(n):
        out = []
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            out += [(a[0] * 0.75 + b[0] * 0.25, a[1] * 0.75 + b[1] * 0.25), (a[0] * 0.25 + b[0] * 0.75, a[1] * 0.25 + b[1] * 0.75)]
        pts = out
    return pts
d.polygon(chaikin(body), fill=(255, 255, 255, 255))
# glasshouse cut slightly (window line) for detail
win = [(660, 180), (770, 132), (950, 126), (1080, 146), (1170, 208), (690, 214)]
d.polygon(chaikin(win, 3), fill=(255, 255, 255, 120))
d.line([(905, 128), (890, 212)], fill=(0, 0, 0, 0), width=14)
# wheel arches cut out
for cx in (330, 1270):
    d.ellipse((cx - 150, 270, cx + 150, 570), fill=(0, 0, 0, 0))
img = img.filter(ImageFilter.GaussianBlur(1.2))
img.save(os.path.join(OUT, "car_side.png"))
wheels = Image.new("RGBA", (W, H), (0, 0, 0, 0))
dw = ImageDraw.Draw(wheels)
for cx in (330, 1270):
    dw.ellipse((cx - 125, 295, cx + 125, 545), fill=(255, 255, 255, 255))
    dw.ellipse((cx - 70, 350, cx + 70, 490), fill=(0, 0, 0, 0))
wheels.save(os.path.join(OUT, "car_wheels.png"))
print("ok")
