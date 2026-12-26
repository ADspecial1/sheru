"""Relief maps for the parallax roads and walls, from our own colour textures -> assets/world/tex/<name>_n.png
(R,G = normal, B = height). Also the drift smoke puffs -> assets/world/fx/puff.png (RG = normal, B = density, 2 x 2 puffs).
Run: ~/Tools/trellis-venv/bin/python -I tools/make_relief.py"""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "world")
for name, blur, bump in [("asphalt", 1.2, 5), ("brick", 1.6, 7), ("planks", 1.4, 6), ("concrete", 1.6, 4), ("rock", 1.6, 7)]:
    im = Image.open(f"{R}/tex/{name}.jpg").convert("L").resize((512, 512), Image.LANCZOS)
    g = np.asarray(im).astype(float) / 255
    h = gaussian_filter(g, blur, mode="wrap") - gaussian_filter(g, 40, mode="wrap")   # detail only: stains are not hills
    lo, hi = np.percentile(h, [1, 92]); h = np.clip((h - lo) / (hi - lo), 0, 1) ** 0.8
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * bump / 2; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * bump / 2
    n = np.stack([-dx, -dy, np.ones_like(h)], 2); n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray((np.stack([n[..., 0] * .5 + .5, n[..., 1] * .5 + .5, h], 2) * 255).astype("uint8")).save(f"{R}/tex/{name}_n.png")
rng = np.random.default_rng(5); s = 128; out = np.zeros((s * 2, s * 2, 3))
for k in range(4):
    y, x = np.mgrid[-1:1:s * 1j, -1:1:s * 1j]
    d = np.zeros((s, s))
    for _ in range(16):   # a clump of soft balls
        a, q = rng.uniform(0, 6.283), rng.uniform(0, .5); r = rng.uniform(.22, .42)
        d = np.maximum(d, np.sqrt(np.clip(r * r - (x - np.cos(a) * q) ** 2 - (y - np.sin(a) * q) ** 2, 0, None)))
    d = gaussian_filter(d, 3); d /= d.max()
    noise = sum(gaussian_filter(rng.standard_normal((s, s)), z) * z for z in (2, 4, 8)); noise /= np.abs(noise).max()
    d = np.clip(d * (1 + .5 * noise), 0, 1); m = np.clip(1.35 - np.hypot(x, y) * 1.4, 0, 1); d *= m
    gx, gy = np.gradient(gaussian_filter(d, 2)); j, i = k // 2 * s, k % 2 * s
    out[j:j + s, i:i + s] = np.stack([np.clip(.5 - gy * 9, 0, 1), np.clip(.5 + gx * 9, 0, 1), d ** 1.2], 2)
Image.fromarray((out * 255).astype("uint8")).save(f"{R}/fx/puff.png")
