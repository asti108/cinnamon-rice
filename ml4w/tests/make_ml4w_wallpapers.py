# Generates share/wallpapers/*.jpg (original abstract pictures, 2560x1600). Needs numpy + pillow.
#   python3 tests/make_ml4w_wallpapers.py share/wallpapers
import os
import sys
import numpy as np
from PIL import Image, ImageFilter

W, H = 2560, 1600
y, x = np.mgrid[0:H, 0:W].astype(np.float32)
u, v = x / W, y / H


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32)


def save(img, name, blur=0):
    img = img + np.random.default_rng(3).normal(0, 1.0, img.shape)
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")
    if blur:
        im = im.filter(ImageFilter.GaussianBlur(blur))
    im.save(os.path.join(sys.argv[1], name + ".jpg"), quality=86, optimize=True, progressive=True)


def rain(name, dark, mid, bright, seed):
    """soft light falling in diagonal streaks"""
    r = np.random.default_rng(seed)
    t = x * 0.62 + y * 0.78                     # across the streaks
    s = x * 0.78 - y * 0.62                     # along them
    light = np.zeros_like(t)
    for _ in range(90):
        c, w = r.uniform(-100, 2900), r.choice([3, 6, 14, 40, 110], p=[.3, .3, .2, .13, .07])
        a, m, l = r.uniform(.05, .35) * (6 / w) ** .25, r.uniform(-900, 1900), r.uniform(500, 1500)
        light += a * np.exp(-((t - c) / w) ** 2) * np.exp(-((s - m) / l) ** 2)
    glow = np.exp(-(((u - .7) / .45) ** 2 + ((v - .25) / .5) ** 2))
    k = np.clip(light * (.35 + .9 * glow) + .22 * glow, 0, 1)[..., None]
    img = rgb(dark) * (1 - k) + rgb(mid) * k + (rgb(bright) - rgb(mid)) * np.clip(k - .35, 0, 1) * 1.3
    save(img, name)


def dunes(name, colors, seed):
    """layered waves under a glowing sky"""
    r = np.random.default_rng(seed)
    sky, sun, *layers = [rgb(c) for c in colors]
    d = np.sqrt((u - .68) ** 2 + ((v - .34) * H / W) ** 2)
    k = np.exp(-(d / .22) ** 2)[..., None]
    img = sky * (1 - k) + sun * k
    for i, c in enumerate(layers):
        base = .46 + .5 * i / len(layers)
        line = base + sum(r.uniform(.012, .05) / (n + 1) * np.sin(u * r.uniform(2, 5) * (n + 1) + r.uniform(0, 6)) for n in range(4))
        a = np.clip((v - line) * H, 0, 1)[..., None]
        lit = np.clip(1.25 - (v - line) * 3, .75, 1.25)[..., None]
        img = img * (1 - a) + c * lit * a
    save(img, name)


rain("teal-streaks", "#050a0c", "#1f7f86", "#a8f0e6", 11)
rain("violet-streaks", "#0a0710", "#6b4fa8", "#e3c8ff", 5)
dunes("amber-dunes", ["#2a1a24", "#ffb36b", "#8a3f3a", "#6a2f38", "#4a2232", "#2c1526"], 4)
dunes("blue-dunes", ["#0f1b2b", "#9fd0ff", "#2f5f8f", "#244a73", "#183452", "#0d1f34"], 9)
