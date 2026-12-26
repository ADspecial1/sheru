"""H1: Sheru's 2D faces from head v3 → assets/ui/{portraits,stickers,posters}/sheru.png.
~/Tools/trellis-venv/bin/python tools/sheru_ui.py BUST.png   (BUST = tools/sheru_look.tscn output, 1024² transparent)
Portrait = the owner's art (art/head_v3/ref.png); sticker + billboard = the in-game model in the white suit.
Don't re-run make_stickers.py for Sheru: it would bring the old head (and the old icon) back."""
import os, sys
from PIL import Image, ImageDraw, ImageFilter
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# portrait: round, 256²
r = 512
ref = Image.open("art/head_v3/ref.png").convert("RGB")
face = ref.crop((229 - 168, 112, 229 + 168, 112 + 336)).resize((r, r), Image.LANCZOS)
bg = Image.new("RGB", (r, r), (62, 24, 20))
px = ref.getpixel((5, 5))
diff = Image.new("L", (r, r)); diff.putdata([min(255, max(0, (sum(abs(a - b) for a, b in zip(p, px)) - 18) * 9)) for p in face.getdata()])
solid = Image.new("L", (r, r), 0); ImageDraw.Draw(solid).ellipse((70, 40, r - 70, r + 200), fill=255)   # inside of the head: always opaque
m = Image.composite(solid, diff, solid.filter(ImageFilter.GaussianBlur(12)).point(lambda v: 255 if v > 200 else 0)).filter(ImageFilter.GaussianBlur(1))
bg.paste(face, (0, 0), m)
c = Image.new("L", (r, r), 0); ImageDraw.Draw(c).ellipse((0, 0, r - 1, r - 1), fill=255); bg.putalpha(c)
bg.resize((256, 256), Image.LANCZOS).save("assets/ui/portraits/sheru.png")
# die-cut sticker, 512²
S, B = 512, 22
b = Image.open(sys.argv[1]).convert("RGBA").crop((130, 150, 900, 920)).resize((S - 2 * B, S - 2 * B), Image.LANCZOS)
a = Image.new("L", (S, S), 0); a.paste(b.getchannel("A"), (B, B))
edge = a.filter(ImageFilter.MaxFilter(B + 1)).point(lambda v: 255 if v > 40 else 0).filter(ImageFilter.GaussianBlur(1.2))
st = Image.new("RGBA", (S, S), (0, 0, 0, 0))
st.paste((0, 0, 0, 255), (6, 8), edge.filter(ImageFilter.GaussianBlur(8)).point(lambda v: v // 2))
st.paste((255, 255, 255, 255), (0, 0), edge); st.alpha_composite(b, (B, B))
st.save("assets/ui/stickers/sheru.png")
# billboard: repaint the right half (plain vertical gradient), new sticker inside the gold frame
po = Image.open("assets/ui/posters/sheru.png").convert("RGB")
po.paste(po.crop((470, 0, 471, 512)).resize((534, 512)), (470, 0))
t = st.resize((468, 468), Image.LANCZOS); po.paste(t, (520, 33), t)
po.save("assets/ui/posters/sheru.png")
