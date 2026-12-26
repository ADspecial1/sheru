"""Tileable 256 px surfaces for tools/make_weapons.py, cut from the owner's weapon pictures (mirrored so they tile).
~/Tools/trellis-venv/bin/python tools/weapon_textures.py -> art/weapons_tex/*.png"""
import os
import numpy as np
from PIL import Image, ImageFilter, ImageDraw
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); O = f"{R}/art/weapons_tex"; C = f"{R}/art/weapons_concept"; F = f"{R}/art/weapons_ref"
CROP = {"engraved": (f"{C}/brahmastra_src.png", (668, 938, 768, 1058)), "marble": (f"{C}/brahmastra_src.png", (950, 885, 1040, 975)),
        "carbon": (f"{C}/sone_bomb_src.png", (1105, 965, 1255, 1065)), "rust": (f"{C}/kabaad_top_src.png", (1060, 770, 1110, 815)),
        "wrap": (f"{C}/kabaad_top_src.png", (1295, 1160, 1345, 1210))}
def flat(a):   # take out the picture's own light so the tile does not show bands
    im = Image.fromarray(a.astype("uint8")); b = np.asarray(im.filter(ImageFilter.GaussianBlur(min(im.size) / 3)), float).mean(2, keepdims=True)
    return np.clip(a * (b.mean() / np.maximum(b, 8)), 0, 255)
for k, (f, box) in CROP.items():
    a = flat(np.asarray(Image.open(f).convert("RGB").crop(box).resize((128, 128), Image.LANCZOS), float))
    a = np.clip(a * {"engraved": (.95, .80, .56), "rust": (.95, .86, .8)}.get(k, (1, 1, 1)), 0, 255)
    t = np.concatenate([a, a[:, ::-1]], 1); t = np.concatenate([t, t[::-1]], 0); Image.fromarray(t.astype("uint8")).save(f"{O}/{k}.png")
rng = np.random.default_rng(4); n = rng.normal(0, 1, (256, 256))
for k, base, amp in [("steel", (120, 124, 130), 7), ("gold", (214, 158, 58), 6), ("black", (34, 34, 38), 4)]:   # brushed
    s = sum(np.roll(n, i, 1) for i in range(24)) / 5; Image.fromarray(np.clip(np.array(base) + (s * amp)[..., None], 0, 255).astype("uint8")).save(f"{O}/{k}.png")
yy, xx = np.mgrid[:256, :256]; g = np.sin((yy + 9 * np.sin(xx * np.pi / 128) + 5 * np.sin(xx * np.pi / 64 + 1)) * np.pi / 8) * .5 + np.sin((yy * 3 + 14 * np.sin(xx * np.pi / 128)) * np.pi / 16) * .3 + sum(np.roll(n, i, 1) for i in range(30)) / 22
Image.fromarray(np.clip(np.array([98, 50, 27]) * (1 + .17 * g)[..., None], 0, 255).astype("uint8")).save(f"{O}/wood.png")
h = ((xx + yy) // 32 % 2)[..., None]; w = np.clip(1 + n * .05 - (np.roll(n, 9, 0) > 1.9) * .4, 0, 1.1)[..., None]
Image.fromarray(np.clip((h * np.array([206, 164, 30]) + (1 - h) * np.array([32, 30, 28])) * w, 0, 255).astype("uint8")).save(f"{O}/hazard.png")
im = Image.new("RGB", (256, 128), (66, 132, 84)); d = ImageDraw.Draw(im); d.rectangle((8, 8, 247, 119), outline=(196, 226, 190), width=5); d.ellipse((90, 26, 166, 102), outline=(196, 226, 190), width=5)
d.line((112, 48, 146, 48), fill=(230, 240, 220), width=5); d.line((112, 60, 146, 60), fill=(230, 240, 220), width=5); d.line((120, 60, 142, 86), fill=(230, 240, 220), width=6); im.save(f"{O}/cash.png")   # rupee note
