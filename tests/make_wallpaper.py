# Generates share/wallpaper.jpg (Gruvbox, 2560x1600). Needs numpy + pillow.
import sys
import numpy as np
from PIL import Image

W, H = 2560, 1600
y, x = np.mgrid[0:H, 0:W].astype(np.float32)
def rgb(h): return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32)

top, bottom = rgb("#1d2021"), rgb("#282828")
t = (y / H)[..., None]
img = top * (1 - t) + bottom * t

def glow(cx, cy, r, color, a):
    global img
    d = np.sqrt((x - cx * W) ** 2 + (y - cy * H) ** 2) / (r * W)
    k = (np.clip(1 - d, 0, 1) ** 2.2 * a)[..., None]
    img = img * (1 - k) + rgb(color) * k

glow(0.12, 0.92, 0.60, "#fe8019", 0.20)
glow(0.02, 1.05, 0.28, "#fabd2f", 0.16)
glow(0.92, 0.06, 0.48, "#8ec07c", 0.08)
glow(0.78, 0.80, 0.40, "#83a598", 0.06)
glow(0.50, 0.40, 0.55, "#3c3836", 0.25)

# soft dot grid
g = 34
dots = ((x % g < 2) & (y % g < 2)).astype(np.float32)[..., None] * 0.045
img = img * (1 - dots) + rgb("#ebdbb2") * dots

# gentle noise against banding
rng = np.random.default_rng(7)
img += rng.normal(0, 1.2, img.shape).astype(np.float32)
Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").save(sys.argv[1], quality=92, optimize=True)
print("wrote", sys.argv[1])
