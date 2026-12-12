"""App icon from the owner's art (art/icon/owner_icon_art.png: lion king + Naag + Bhalu, gold car, gold frame).
Outputs: icon.png (512, transparent outside the gold frame), docs/store/icon_512.png (opaque, maroon behind),
assets/ui/icon_adaptive_fg.png + _bg.png (432, Android adaptive icon: art inside the 66 % safe zone).
Run: python3 tools/make_icon_from_art.py"""
import os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAROON = (20, 4, 6, 255)
art = Image.open(os.path.join(ROOT, "art/icon/owner_icon_art.png")).convert("RGBA")
w, h = art.size
# the white outside the gold frame -> transparent (flood from the four corners, near-white only)
mask = Image.new("L", (w + 2, h + 2), 0)
rgb = Image.new("RGB", (w + 2, h + 2), (255, 255, 255)); rgb.paste(art.convert("RGB"), (1, 1))
for c in [(0, 0)]:
    ImageDraw.floodfill(rgb, c, (255, 0, 255), thresh=40)
px = rgb.load(); mp = mask.load()
for y in range(h + 2):
    for x in range(w + 2):
        if px[x, y] == (255, 0, 255): mp[x, y] = 255
outside = mask.crop((1, 1, w + 1, h + 1)).filter(ImageFilter.GaussianBlur(1.2))
cut = art.copy(); cut.putalpha(Image.eval(outside, lambda v: 255 - v))

cut.resize((512, 512), Image.LANCZOS).save(os.path.join(ROOT, "icon.png"))
store = Image.new("RGBA", (w, h), MAROON); store.alpha_composite(cut)
store.convert("RGB").resize((512, 512), Image.LANCZOS).save(os.path.join(ROOT, "docs/store/icon_512.png"))
# adaptive: launcher masks a 432 canvas to ~ the inner 288 (66 %); frame fills the 288 px viewport
fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
s = cut.resize((288, 288), Image.LANCZOS); fg.alpha_composite(s, (72, 72))
fg.save(os.path.join(ROOT, "assets/ui/icon_adaptive_fg.png"))
Image.new("RGBA", (432, 432), MAROON).save(os.path.join(ROOT, "assets/ui/icon_adaptive_bg.png"))
print("icon done")
