# HUD tile glyph for STYLE (wardrobe): a coat hanger, white on transparent (tinted in game).
import os
from PIL import Image, ImageDraw
S = 1024
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
W = (255, 255, 255, 255)
d.arc((420, 150, 604, 334), 180, 90, fill=W, width=54)          # hook
d.line([(512, 330), (512, 420)], fill=W, width=54)
d.line([(512, 420), (130, 700)], fill=W, width=58, joint="curve")
d.line([(512, 420), (894, 700)], fill=W, width=58, joint="curve")
d.rounded_rectangle((110, 680, 914, 760), radius=40, fill=W)      # bar
img.resize((256, 256), Image.LANCZOS).save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "out", "hud_style.png"))
print("ok")
