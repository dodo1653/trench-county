"""Map icons for the minimap / town map (2026-10-21): one sprite sheet, 4 x 3 cells of 96 px.
Each icon: a dark disc with a faint light ring and an off-white glyph (plain silhouettes, no colour, no gloss).
order: 0 house, 1 gun, 2 fuel, 3 coffee, 4 bank, 5 hanger, 6 car, 7 wrench, 8 spade (casino), 9 diamond, 10 tree, 11 dot
run: thumbenv python -I map_icons.py <out.png>
"""
import sys, math
from PIL import Image, ImageDraw

C = 96          # cell
K = 8           # supersample
N = C * K
INK = (238, 238, 232, 255)
DISC = (20, 22, 26, 235)
RING = (255, 255, 255, 70)

def cell(draw_fn):
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    m = 6 * K
    d.ellipse((m, m, N - m, N - m), fill=DISC, outline=RING, width=int(2.4 * K))
    draw_fn(d, lambda v: v * K)
    return im.resize((C, C), Image.LANCZOS)

def house(d, s):
    d.polygon([(s(48), s(24)), (s(72), s(46)), (s(66), s(46)), (s(66), s(70)), (s(30), s(70)), (s(30), s(46)), (s(24), s(46))], fill=INK)
    d.rectangle((s(43), s(54), s(53), s(70)), fill=DISC)

def gun(d, s):
    d.rectangle((s(24), s(38), s(72), s(48)), fill=INK)                 # slide
    d.polygon([(s(30), s(48)), (s(46), s(48)), (s(42), s(72)), (s(28), s(72))], fill=INK)  # grip
    d.arc((s(42), s(42), s(56), s(60)), 0, 180, fill=INK, width=s(3))  # trigger guard
    d.rectangle((s(66), s(34), s(70), s(38)), fill=INK)                 # sight

def fuel(d, s):
    d.rounded_rectangle((s(28), s(26), s(54), s(72)), radius=s(3), fill=INK)
    d.rectangle((s(33), s(32), s(49), s(44)), fill=DISC)
    d.line([(s(54), s(40)), (s(64), s(46)), (s(64), s(64)), (s(68), s(64)), (s(68), s(36))], fill=INK, width=s(4), joint="curve")

def coffee(d, s):
    d.polygon([(s(28), s(38)), (s(62), s(38)), (s(58), s(68)), (s(32), s(68))], fill=INK)
    d.arc((s(56), s(42), s(72), s(58)), -90, 90, fill=INK, width=s(4))
    for x in (38, 46, 54):
        d.line([(s(x), s(24)), (s(x - 2), s(30)), (s(x), s(34))], fill=INK, width=s(2))

def bank(d, s):
    d.polygon([(s(48), s(22)), (s(74), s(36)), (s(22), s(36))], fill=INK)
    for x in (28, 40, 52, 64):
        d.rectangle((s(x), s(40), s(x + 5), s(64)), fill=INK)
    d.rectangle((s(22), s(66), s(74), s(72)), fill=INK)

def hanger(d, s):
    d.arc((s(42), s(22), s(54), s(34)), 180, 90, fill=INK, width=s(3))
    d.line([(s(48), s(34)), (s(48), s(40))], fill=INK, width=s(3))
    d.line([(s(48), s(40)), (s(22), s(62)), (s(74), s(62)), (s(48), s(40))], fill=INK, width=s(4), joint="curve")

def car(d, s):
    d.polygon([(s(24), s(56)), (s(28), s(46)), (s(36), s(44)), (s(42), s(36)), (s(58), s(36)), (s(66), s(44)), (s(72), s(48)), (s(72), s(60)), (s(24), s(60))], fill=INK)
    d.polygon([(s(44), s(40)), (s(56), s(40)), (s(61), s(45)), (s(40), s(45))], fill=DISC)
    for x in (34, 62):
        d.ellipse((s(x - 6), s(55), s(x + 6), s(67)), fill=INK, outline=DISC, width=s(2))

def wrench(d, s):
    d.line([(s(32), s(66)), (s(58), s(40))], fill=INK, width=s(9))
    d.ellipse((s(52), s(24), s(74), s(46)), fill=INK)
    d.polygon([(s(62), s(24)), (s(74), s(24)), (s(74), s(34)), (s(64), s(36))], fill=DISC)
    d.ellipse((s(26), s(60), s(38), s(72)), fill=INK)

def spade(d, s):
    d.ellipse((s(26), s(40), s(48), s(60)), fill=INK)
    d.ellipse((s(48), s(40), s(70), s(60)), fill=INK)
    d.polygon([(s(48), s(22)), (s(69), s(48)), (s(27), s(48))], fill=INK)
    d.polygon([(s(48), s(52)), (s(56), s(72)), (s(40), s(72))], fill=INK)

def diamond(d, s):
    d.polygon([(s(34), s(32)), (s(62), s(32)), (s(72), s(44)), (s(48), s(72)), (s(24), s(44))], fill=INK)
    d.line([(s(24), s(44)), (s(72), s(44))], fill=DISC, width=s(2))
    d.line([(s(40), s(44)), (s(48), s(70))], fill=DISC, width=s(2))
    d.line([(s(56), s(44)), (s(48), s(70))], fill=DISC, width=s(2))

def tree(d, s):
    d.ellipse((s(30), s(22), s(66), s(56)), fill=INK)
    d.rectangle((s(45), s(54), s(51), s(72)), fill=INK)

def dot(d, s):
    d.ellipse((s(40), s(40), s(56), s(56)), fill=INK)

ICONS = [house, gun, fuel, coffee, bank, hanger, car, wrench, spade, diamond, tree, dot]
sheet = Image.new("RGBA", (C * 4, C * 3), (0, 0, 0, 0))
for i, fn in enumerate(ICONS):
    sheet.paste(cell(fn), ((i % 4) * C, (i // 4) * C))
sheet.save(sys.argv[1])
print("sheet", sheet.size)
