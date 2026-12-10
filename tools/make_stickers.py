# Character UI art from the sticker renders + FLUX paintover:
#   art/renders/<k>_sticker.png (Cycles, transparent; tools/render_sheru.py ... sticker)
#   art/ui/stickers/paint/<k>_1234.png (img2img of the render on a dark bg; art/ui/stickers/paintover.json)
# → assets/ui/portraits/<k>.png  256² round HUD face (K.portrait)
# → assets/ui/stickers/<k>.png   512² die-cut sticker: painted character, white border, soft shadow
# → icon.png                     512² app icon (Sheru)
#   python3 tools/make_stickers.py
import glob, os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
os.makedirs("assets/ui/portraits", exist_ok=True)
os.makedirs("assets/ui/stickers", exist_ok=True)
FACE = (500, 470, 330)  # face centre x, y and crop radius in the 1024² sticker render


def painted(k):
    """Painted character with the render's alpha (paintover keeps the silhouette at denoise 0.45)."""
    alpha = Image.open(f"art/renders/{k}_sticker.png").getchannel("A")
    p = sorted(glob.glob(f"art/ui/stickers/paint/{k}_*.png"))
    src = Image.open(p[-1]).convert("RGB").resize(alpha.size) if p else Image.open(f"art/renders/{k}_sticker.png").convert("RGB")
    src.putalpha(alpha)
    return src, bool(p)


def portrait(k, im):
    x, y, r = FACE
    face = im.crop((x - r, y - r, x + r, y + r))
    bg = Image.new("RGBA", face.size, (52, 22, 20, 255))  # deep red-brown, reads on the dark HUD
    g = Image.new("L", face.size, 0)
    ImageDraw.Draw(g).ellipse((0, 0, 2 * r, 2 * r), fill=255)
    bg.paste(Image.new("RGBA", face.size, (120, 40, 25, 255)), mask=g.filter(ImageFilter.GaussianBlur(r * 0.5)).point(lambda v: v // 2))
    bg.alpha_composite(face)
    bg.putalpha(g)
    bg.resize((256, 256), Image.LANCZOS).save(f"assets/ui/portraits/{k}.png")


def sticker(k, im, size=512, border=22):
    im = im.resize((size - 2 * border, size - 2 * border), Image.LANCZOS)
    a = Image.new("L", (size, size), 0); a.paste(im.getchannel("A"), (border, border))
    edge = a.filter(ImageFilter.MaxFilter(2 * (border // 2) + 1)).filter(ImageFilter.MaxFilter(border // 2 * 2 + 1))
    edge = edge.point(lambda v: 255 if v > 40 else 0).filter(ImageFilter.GaussianBlur(1.2))
    shadow = edge.filter(ImageFilter.GaussianBlur(8)).point(lambda v: int(v * 0.5))
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste((0, 0, 0, 255), (6, 8), shadow)
    out.paste((255, 255, 255, 255), (0, 0), edge)
    out.alpha_composite(im, (border, border))
    out.save(f"assets/ui/stickers/{k}.png")
    return out


def icon(st, size=512):
    bg = Image.new("RGBA", (size, size))
    d = ImageDraw.Draw(bg)
    for i in range(size // 2, 0, -2):  # radial: hot red centre → near black edge
        t = i / (size / 2)
        d.ellipse((size / 2 - i * 1.42, size / 2 - i * 1.42, size / 2 + i * 1.42, size / 2 + i * 1.42),
                  fill=(int(40 + 150 * (1 - t)), int(8 + 20 * (1 - t)), int(10 + 10 * (1 - t)), 255))
    d.rounded_rectangle((10, 10, size - 11, size - 11), radius=92, outline=(232, 182, 60, 255), width=14)
    face = st.crop((40, 0, 472, 432)).resize((440, 440), Image.LANCZOS)
    bg.alpha_composite(face, (36, 56))
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, size - 1, size - 1), radius=100, fill=255)
    bg.putalpha(m)
    bg.save("icon.png")


if __name__ == "__main__":
    for path in sorted(glob.glob("art/renders/*_sticker.png")):
        k = os.path.basename(path)[: -len("_sticker.png")]
        im, was_painted = painted(k)
        portrait(k, im)
        st = sticker(k, im)
        if k == "sheru":
            icon(st)
        print(k, "painted" if was_painted else "render only")
