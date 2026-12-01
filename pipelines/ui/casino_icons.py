# MONARCH casino glyphs (no emoji anywhere in the UI): slot symbols in colour, card suits in two flat colours.
# usage: python casino_icons.py      -> ui/out/slot_<name>.png (256 px), suit_<name>.png (128 px)
import os, math
from PIL import Image, ImageDraw, ImageFilter

S = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
os.makedirs(OUT, exist_ok=True)
GOLD, GOLD_DK = (232, 186, 92, 255), (150, 104, 40, 255)
RED, RED_DK = (214, 52, 60, 255), (120, 20, 28, 255)
CREAM = (240, 232, 214, 255)
INK = (24, 22, 26, 255)
GREEN = (60, 170, 110, 255)


def canvas():
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))


def save(img, name, size=256):
    # soft drop shadow so symbols sit on the reel strip
    a = img.split()[3]
    sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sh.putalpha(a.filter(ImageFilter.GaussianBlur(14)).point(lambda v: int(v * 0.45)))
    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    out.alpha_composite(sh, (0, 18))
    out.alpha_composite(img)
    out.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, name))
    print("wrote", name)


def outlined_text_shape(draw_fn, fill, edge, width=34):
    """Draw a shape twice: a thick dark edge, then the fill."""
    base = canvas(); d = ImageDraw.Draw(base)
    draw_fn(d, edge, width)
    draw_fn(d, fill, 0)
    return base


def seven():
    def f(d, col, grow):
        g = grow
        d.polygon([(250 - g, 230 - g), (780 + g, 230 - g), (780 + g, 340 + g), (520 + g, 840 + g), (370 - g, 840 + g), (620 - g, 350), (250 - g, 350)], fill=col)
    save(outlined_text_shape(f, RED, RED_DK), "slot_seven.png")


def bar(n):
    img = canvas(); d = ImageDraw.Draw(img)
    h = 210 if n == 1 else 170
    gap = 50
    total = n * h + (n - 1) * gap
    y0 = 512 - total / 2
    for k in range(n):
        y = y0 + k * (h + gap)
        d.rounded_rectangle((150, y, 874, y + h), radius=40, fill=INK)
        d.rounded_rectangle((176, y + 22, 848, y + h - 22), radius=28, fill=GOLD)
        # "BAR" lettering cut as three dark blocks (B A R silhouettes kept abstract)
        for i, x in enumerate((300, 470, 640)):
            d.rounded_rectangle((x - 50, y + 50, x + 50, y + h - 50), radius=14, fill=INK)
    save(img, "slot_bar.png" if n == 1 else "slot_bar2.png")


def bell():
    img = canvas(); d = ImageDraw.Draw(img)
    pts = []
    for k in range(41):
        t = k / 40
        x = 512 + (-1 + 2 * t) * (180 + 160 * (abs(-1 + 2 * t)) ** 3)
        pts.append(x)
    d.ellipse((470, 150, 554, 234), fill=GOLD_DK)
    d.polygon([(330, 300), (694, 300), (790, 700), (234, 700)], fill=GOLD_DK)
    d.ellipse((330, 190, 694, 520), fill=GOLD_DK)
    d.polygon([(350, 310), (674, 310), (760, 680), (264, 680)], fill=GOLD)
    d.ellipse((350, 210, 674, 500), fill=GOLD)
    d.rounded_rectangle((200, 680, 824, 760), radius=40, fill=GOLD_DK)
    d.ellipse((450, 740, 574, 860), fill=GOLD_DK)
    d.ellipse((420, 260, 500, 420), fill=(255, 236, 170, 255))
    save(img, "slot_bell.png")


def cherry():
    img = canvas(); d = ImageDraw.Draw(img)
    d.line([(390, 640), (520, 260), (690, 600)], fill=(70, 120, 50, 255), width=44, joint="curve")
    d.polygon([(520, 260), (700, 180), (760, 260), (600, 300)], fill=GREEN)
    for cx, cy in ((360, 690), (690, 650)):
        d.ellipse((cx - 170, cy - 170, cx + 170, cy + 170), fill=RED_DK)
        d.ellipse((cx - 150, cy - 150, cx + 150, cy + 150), fill=RED)
        d.ellipse((cx - 90, cy - 110, cx - 30, cy - 50), fill=(255, 170, 170, 255))
    save(img, "slot_cherry.png")


def diamond():
    img = canvas(); d = ImageDraw.Draw(img)
    top, mid, bot = 200, 400, 860
    d.polygon([(300, top), (724, top), (880, mid), (512, bot), (144, mid)], fill=(40, 90, 140, 255))
    d.polygon([(320, top + 20), (704, top + 20), (850, mid), (512, bot - 30), (174, mid)], fill=(110, 190, 235, 255))
    d.polygon([(320, top + 20), (512, mid), (174, mid)], fill=(170, 225, 250, 255))
    d.polygon([(704, top + 20), (850, mid), (512, mid)], fill=(80, 160, 215, 255))
    d.polygon([(174, mid), (512, mid), (512, bot - 30)], fill=(90, 170, 225, 255))
    d.line([(144, mid), (880, mid)], fill=(40, 90, 140, 255), width=10)
    save(img, "slot_diamond.png")


def coin():
    img = canvas(); d = ImageDraw.Draw(img)
    d.ellipse((150, 150, 874, 874), fill=GOLD_DK)
    d.ellipse((185, 185, 839, 839), fill=GOLD)
    d.ellipse((260, 260, 764, 764), outline=GOLD_DK, width=26)
    # a stylised "R" monogram built from blocks (RBXfun coin)
    d.rounded_rectangle((400, 340, 470, 690), radius=18, fill=GOLD_DK)
    d.rounded_rectangle((400, 340, 590, 410), radius=30, fill=GOLD_DK)
    d.rounded_rectangle((540, 360, 610, 520), radius=30, fill=GOLD_DK)
    d.rounded_rectangle((400, 470, 590, 540), radius=30, fill=GOLD_DK)
    d.polygon([(500, 520), (575, 520), (640, 690), (565, 690)], fill=GOLD_DK)
    save(img, "slot_coin.png")


def suit(name):
    img = canvas(); d = ImageDraw.Draw(img)
    col = RED if name in ("heart", "diamond") else INK
    if name == "heart":
        pts = []
        for k in range(361):
            t = math.radians(k)
            x = 16 * math.sin(t) ** 3
            y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
            pts.append((512 + x * 24, 480 - y * 24))
        d.polygon(pts, fill=col)
    elif name == "diamond":
        d.polygon([(512, 130), (800, 512), (512, 894), (224, 512)], fill=col)
    elif name == "spade":
        pts = []
        for k in range(361):
            t = math.radians(k)
            x = 16 * math.sin(t) ** 3
            y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
            pts.append((512 + x * 22, 560 + y * 22))
        d.polygon(pts, fill=col)
        d.polygon([(512, 600), (620, 900), (404, 900)], fill=col)
    else:  # club
        for cx, cy in ((512, 330), (350, 560), (674, 560)):
            d.ellipse((cx - 165, cy - 165, cx + 165, cy + 165), fill=col)
        d.polygon([(512, 520), (620, 900), (404, 900)], fill=col)
    img.resize((128, 128), Image.LANCZOS).save(os.path.join(OUT, f"suit_{name}.png"))
    print("wrote", f"suit_{name}.png")


seven(); bar(1); bar(2); bell(); cherry(); diamond(); coin()
for s in ("heart", "diamond", "spade", "club"):
    suit(s)


def chip_icon():
    img = canvas(); d = ImageDraw.Draw(img)
    d.ellipse((90, 90, 934, 934), fill=(36, 14, 18, 255))
    d.ellipse((120, 120, 904, 904), fill=(120, 24, 34, 255))
    for k in range(8):   # edge spots
        a = 2 * math.pi * k / 8
        cx, cy = 512 + 330 * math.cos(a), 512 + 330 * math.sin(a)
        d.rounded_rectangle((cx - 58, cy - 58, cx + 58, cy + 58), radius=20, fill=(236, 226, 204, 255))
    d.ellipse((260, 260, 764, 764), fill=GOLD_DK)
    d.ellipse((285, 285, 739, 739), fill=GOLD)
    d.ellipse((330, 330, 694, 694), outline=GOLD_DK, width=14)
    img.resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, "chip.png"))
    print("wrote chip.png")


chip_icon()
