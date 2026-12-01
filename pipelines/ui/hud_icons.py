# HUD icons for the bottom-left action tiles (white on transparent; the game tints them).
# Drawn at 1024 px and downsampled for clean anti-aliased strokes. Writes ui/out/icon_terminal.png, icon_phone.png
import os
from PIL import Image, ImageDraw

S = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
os.makedirs(OUT, exist_ok=True)
W = (255, 255, 255, 255)


def save(img, name):
    img.resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, name))
    print("wrote", name)


def terminal():
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    st = 58
    # monitor
    d.rounded_rectangle((96, 150, 928, 710), radius=70, outline=W, width=st)
    # stand: neck and foot
    d.rounded_rectangle((462, 700, 562, 830), radius=10, fill=W)
    d.rounded_rectangle((300, 820, 724, 880), radius=30, fill=W)
    # candlesticks rising left to right (wick + body)
    candles = [(262, 500, 600, 450, 640), (412, 440, 560, 390, 600), (562, 470, 540, 430, 580), (712, 300, 450, 250, 500)]
    for x, top, bot, wt, wb in candles:
        d.rounded_rectangle((x - 10, wt, x + 10, wb), radius=10, fill=W)
        d.rounded_rectangle((x - 48, top, x + 48, bot), radius=14, fill=W)
    save(img, "icon_terminal.png")


def phone():
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    st = 58
    d.rounded_rectangle((292, 80, 732, 944), radius=110, outline=W, width=st)
    # dynamic island and home indicator
    d.rounded_rectangle((440, 170, 584, 214), radius=22, fill=W)
    d.rounded_rectangle((420, 842, 604, 868), radius=13, fill=W)
    # side buttons
    d.rounded_rectangle((744, 300, 772, 420), radius=12, fill=W)
    d.rounded_rectangle((252, 260, 280, 330), radius=12, fill=W)
    d.rounded_rectangle((252, 360, 280, 470), radius=12, fill=W)
    save(img, "icon_phone.png")


terminal()
phone()
