import sys
from PIL import Image, ImageFilter, ImageChops, ImageDraw
import numpy as np
ren = Image.open(sys.argv[1]).convert("L")
photo = Image.open("ref_Toyota_E_JZA80_Supra_RZ__20122.jpg").convert("RGB")
ortho, W, Hh = float(sys.argv[2]), ren.width, ren.height
ppm_r = W / ortho
ppm_p = 317.6
cz = float(sys.argv[3])
# render px -> metres: x = (u - W/2)/ppm_r ; z = cz + (Hh/2 - v)/ppm_r ; photo: px = 515 + (1.32 - x)*ppm_p ; py = 697 - z*ppm_p
a = np.array(ren) > 60
er = np.array(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3))) > 0
edge = a & ~er
vs, us = np.nonzero(edge)
x = (us - W / 2) / ppm_r
z = cz + (Hh / 2 - vs) / ppm_r
px = 515 + (1.32 - x) * ppm_p
py = 697 - z * ppm_p
d = ImageDraw.Draw(photo)
for X, Y in zip(px, py):
    d.point((X, Y), fill=(255, 30, 30))
photo.crop((200, 230, 1700, 720)).save(sys.argv[4])
