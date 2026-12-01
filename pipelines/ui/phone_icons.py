# Phone OS art: app icons (full colour, iOS-style squircle) and white UI glyphs (the game tints them).
# Drawn at 4x and downsampled for clean anti-aliasing. Writes ui/out/app_*.png and ui/out/g_*.png
import os, sys, math
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
os.makedirs(OUT, exist_ok=True)
S = 1024
WHITE = (255, 255, 255, 255)


def squircle_mask(size, n=5.0, pad=0):
    m = Image.new("L", (size, size), 0)
    px = m.load()
    r = size / 2 - pad
    c = size / 2
    for y in range(size):
        for x in range(size):
            dx, dy = abs(x + 0.5 - c) / r, abs(y + 0.5 - c) / r
            if dx ** n + dy ** n <= 1:
                px[x, y] = 255
    return m


MASK = None


def gradient(c0, c1, angle=90):
    g = Image.new("RGBA", (S, S))
    d = ImageDraw.Draw(g)
    for y in range(S):
        t = y / (S - 1)
        col = tuple(int(c0[i] + (c1[i] - c0[i]) * t) for i in range(3)) + (255,)
        d.line([(0, y), (S, y)], fill=col)
    return g


def finish(base, name):
    """Clip to the squircle, add a soft top sheen and an inner hairline, save 256 px."""
    global MASK
    if MASK is None:
        MASK = squircle_mask(S)
    sheen = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sheen)
    for y in range(S // 2):
        a = int(26 * (1 - y / (S / 2)) ** 2)
        sd.line([(0, y), (S, y)], fill=(255, 255, 255, a))
    base = Image.alpha_composite(base, sheen)
    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    out.paste(base, (0, 0), MASK)
    # hairline inner edge
    edge = MASK.filter(ImageFilter.MaxFilter(1)).point(lambda v: v)
    inner = MASK.filter(ImageFilter.MinFilter(9))
    ring = Image.eval(Image.merge("L", [MASK]), lambda v: v)
    ring = Image.composite(Image.new("L", (S, S), 0), MASK, inner)
    hl = Image.new("RGBA", (S, S), (255, 255, 255, 40))
    out.paste(hl, (0, 0), ring)
    out.resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, name))
    print("wrote", name)


def glyph_canvas():
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))


# ---------------- app icons ----------------
def app_wallet():
    img = gradient((30, 38, 66), (10, 13, 26))
    d = ImageDraw.Draw(img)
    gold = (232, 192, 96, 255)
    # back card peeking out
    d.rounded_rectangle((250, 260, 790, 560), radius=60, fill=(70, 86, 140, 255))
    # wallet body
    d.rounded_rectangle((200, 360, 830, 780), radius=80, fill=(244, 244, 248, 255))
    # clasp tab with a gold stud
    d.rounded_rectangle((600, 500, 860, 640), radius=60, fill=(214, 218, 230, 255))
    d.ellipse((670, 540, 730, 600), fill=gold)
    finish(img, "app_wallet.png")


def app_messages():
    img = gradient((86, 214, 120), (30, 160, 72))
    d = ImageDraw.Draw(img)
    d.ellipse((190, 230, 834, 730), fill=WHITE)
    d.polygon([(300, 640), (250, 800), (440, 700)], fill=WHITE)
    finish(img, "app_messages.png")


def app_posts():
    img = gradient((34, 36, 42), (6, 7, 9))
    d = ImageDraw.Draw(img)
    # a quill: vane as a curved leaf, shaft line, nib
    vane = []
    for i in range(41):
        t = i / 40
        x = 330 + t * 380
        y = 760 - t * 520
        w = math.sin(t * math.pi) * 120
        vane.append((x - w * 0.6, y - w * 0.8))
    back = []
    for i in range(40, -1, -1):
        t = i / 40
        x = 330 + t * 380
        y = 760 - t * 520
        w = math.sin(t * math.pi) * 60
        back.append((x + w * 0.6, y + w * 0.8))
    d.polygon(vane + back, fill=WHITE)
    d.line([(300, 800), (700, 250)], fill=(20, 22, 26, 255), width=14)
    d.line([(250, 860), (340, 740)], fill=WHITE, width=26)
    finish(img, "app_posts.png")


def app_music():
    img = gradient((252, 92, 112), (214, 28, 64))
    d = ImageDraw.Draw(img)
    # beamed eighth notes
    d.rounded_rectangle((420, 250, 460, 700), radius=20, fill=WHITE)
    d.rounded_rectangle((680, 200, 720, 650), radius=20, fill=WHITE)
    d.polygon([(420, 250), (720, 200), (720, 300), (420, 350)], fill=WHITE)
    d.ellipse((290, 620, 470, 760), fill=WHITE)
    d.ellipse((550, 570, 730, 710), fill=WHITE)
    finish(img, "app_music.png")


def app_pulse():
    img = gradient((16, 26, 44), (5, 8, 16))
    d = ImageDraw.Draw(img)
    teal, red = (78, 216, 190, 255), (242, 109, 126, 255)
    candles = [(270, 560, 690, 520, 730, red), (420, 470, 620, 420, 660, teal), (570, 520, 600, 490, 640, red), (720, 300, 520, 250, 560, teal)]
    for x, top, bot, wt, wb, col in candles:
        d.rounded_rectangle((x - 11, wt, x + 11, wb), radius=11, fill=col)
        d.rounded_rectangle((x - 50, top, x + 50, bot), radius=16, fill=col)
    finish(img, "app_pulse.png")


# ---------------- UI glyphs (white) ----------------
def save_glyph(img, name, size=128):
    img.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, name))
    print("wrote", name)


def g_play():
    img = glyph_canvas(); d = ImageDraw.Draw(img)
    d.rounded_rectangle((300, 200, 360, 824), radius=30, fill=WHITE)
    d.polygon([(320, 200), (820, 512), (320, 824)], fill=WHITE)
    save_glyph(img.filter(ImageFilter.GaussianBlur(4)).point(lambda v: v), "g_play.png")


def g_pause():
    img = glyph_canvas(); d = ImageDraw.Draw(img)
    d.rounded_rectangle((260, 200, 440, 824), radius=40, fill=WHITE)
    d.rounded_rectangle((584, 200, 764, 824), radius=40, fill=WHITE)
    save_glyph(img, "g_pause.png")


def g_next(flip=False):
    img = glyph_canvas(); d = ImageDraw.Draw(img)
    d.polygon([(150, 260), (500, 512), (150, 764)], fill=WHITE)
    d.polygon([(470, 260), (820, 512), (470, 764)], fill=WHITE)
    d.rounded_rectangle((800, 260, 870, 764), radius=24, fill=WHITE)
    if flip:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
    save_glyph(img, "g_prev.png" if flip else "g_next.png")


def g_volume(muted=False):
    img = glyph_canvas(); d = ImageDraw.Draw(img)
    d.rounded_rectangle((150, 380, 330, 644), radius=30, fill=WHITE)
    d.polygon([(300, 380), (560, 180), (560, 844), (300, 644)], fill=WHITE)
    if not muted:
        d.arc((480, 330, 720, 694), -55, 55, fill=WHITE, width=62)
        d.arc((480, 180, 880, 844), -50, 50, fill=WHITE, width=62)
    save_glyph(img, "g_volume.png")


def g_chevron():
    img = glyph_canvas(); d = ImageDraw.Draw(img)
    d.line([(640, 180), (330, 512), (640, 844)], fill=WHITE, width=110, joint="curve")
    for p in ((640, 180), (330, 512), (640, 844)):
        d.ellipse((p[0] - 55, p[1] - 55, p[0] + 55, p[1] + 55), fill=WHITE)
    save_glyph(img, "g_back.png")


def g_search():
    img = glyph_canvas(); d = ImageDraw.Draw(img)
    d.ellipse((170, 170, 650, 650), outline=WHITE, width=100)
    d.line([(590, 590), (850, 850)], fill=WHITE, width=120)
    d.ellipse((790, 790, 910, 910), fill=WHITE)
    save_glyph(img, "g_search.png")


def g_note():
    img = glyph_canvas(); d = ImageDraw.Draw(img)
    d.rounded_rectangle((560, 170, 640, 700), radius=40, fill=WHITE)
    d.polygon([(560, 170), (820, 260), (820, 400), (600, 330)], fill=WHITE)
    d.ellipse((330, 600, 640, 840), fill=WHITE)
    save_glyph(img, "g_note.png")


def g_shuffle():
    img = glyph_canvas(); d = ImageDraw.Draw(img)
    d.line([(150, 300), (360, 300), (660, 720), (800, 720)], fill=WHITE, width=80, joint="curve")
    d.line([(150, 720), (360, 720), (660, 300), (800, 300)], fill=WHITE, width=80, joint="curve")
    for y in (300, 720):
        d.polygon([(780, y - 110), (900, y), (780, y + 110)], fill=WHITE)
    save_glyph(img, "g_shuffle.png")


def g_repeat():
    img = glyph_canvas(); d = ImageDraw.Draw(img)
    d.rounded_rectangle((170, 300, 850, 724), radius=150, outline=WHITE, width=80)
    d.rectangle((420, 250, 560, 360), fill=(0, 0, 0, 0))
    img2 = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    img = Image.alpha_composite(img2, img)
    d = ImageDraw.Draw(img)
    d.polygon([(560, 190), (700, 300), (560, 410)], fill=WHITE)
    save_glyph(img, "g_repeat.png")


# ---------------- post (tweet) actions: outline style like X's action row ----------------
def g_reply():
    img = glyph_canvas(); d = ImageDraw.Draw(img)
    d.rounded_rectangle((150, 220, 874, 700), radius=200, outline=WHITE, width=78)
    d.polygon([(300, 640), (250, 860), (470, 680)], fill=WHITE)
    save_glyph(img, "g_reply.png")


def g_repost():
    img = glyph_canvas(); d = ImageDraw.Draw(img)
    # top arrow runs right, bottom arrow runs left, joined by rounded corners
    d.line([(250, 640), (250, 330), (700, 330)], fill=WHITE, width=78, joint="curve")
    d.polygon([(660, 200), (840, 330), (660, 460)], fill=WHITE)
    d.line([(774, 384), (774, 694), (324, 694)], fill=WHITE, width=78, joint="curve")
    d.polygon([(364, 564), (184, 694), (364, 824)], fill=WHITE)
    save_glyph(img, "g_repost.png")


def g_heart(filled=False):
    img = glyph_canvas(); d = ImageDraw.Draw(img)
    def heart(scale, cy):
        pts = []
        for k in range(361):
            t = math.radians(k)
            x = 16 * math.sin(t) ** 3
            y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
            pts.append((512 + x * scale, cy - y * scale))
        return pts
    d.polygon(heart(22, 480), fill=WHITE)
    if not filled:   # outline = the heart minus a smaller one (a stroked path spikes at the top cusp)
        d.polygon(heart(15.5, 466), fill=(0, 0, 0, 0))
    save_glyph(img, "g_heart_fill.png" if filled else "g_heart.png")


def g_views():
    img = glyph_canvas(); d = ImageDraw.Draw(img)
    for x0, top in ((200, 560), (420, 300), (640, 440)):
        d.rounded_rectangle((x0, top, x0 + 150, 840), radius=36, fill=WHITE)
    save_glyph(img, "g_views.png")


ALL = dict(app_wallet=app_wallet, app_messages=app_messages, app_posts=app_posts, app_music=app_music, app_pulse=app_pulse,
           g_play=g_play, g_pause=g_pause, g_next=g_next, g_prev=lambda: g_next(True), g_volume=g_volume, g_back=g_chevron,
           g_search=g_search, g_note=g_note, g_shuffle=g_shuffle, g_repeat=g_repeat,
           g_reply=g_reply, g_repost=g_repost, g_heart=g_heart, g_heart_fill=lambda: g_heart(True), g_views=g_views)
for name in (sys.argv[1:] or ALL.keys()):
    ALL[name]()
