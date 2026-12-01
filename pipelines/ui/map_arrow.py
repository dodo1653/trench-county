# the player's arrow for the minimap / map: a plain navigation chevron, white with a soft dark edge (drawn 8x, downsampled)
import sys
from PIL import Image, ImageDraw, ImageFilter
K = 8; N = 64
big = Image.new("RGBA", (N * K, N * K), (0, 0, 0, 0))
d = ImageDraw.Draw(big)
c = N * K / 2
pts = [(c, 6 * K), (c + 20 * K, 56 * K), (c, 45 * K), (c - 20 * K, 56 * K)]
shadow = Image.new("RGBA", big.size, (0, 0, 0, 0))
ImageDraw.Draw(shadow).polygon(pts, fill=(0, 0, 0, 150))
shadow = shadow.filter(ImageFilter.GaussianBlur(3 * K))
big = Image.alpha_composite(big, shadow)
d = ImageDraw.Draw(big)
d.polygon(pts, fill=(245, 245, 242, 255), outline=(30, 32, 34, 255), width=int(2.2 * K))
big.resize((N, N), Image.LANCZOS).save(sys.argv[1])
