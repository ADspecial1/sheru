# Launch splash (splash.png 1920x1080) + app icon (icon.png 512, docs/store/icon_512.png) from the Sheru renders.
# Look: purple → maroon burst with gold rays, raining cash notes + coins + sparkles, gold title (Teko).
#   python3 tools/make_splash_icon.py
import math, os, random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT = os.path.join(ROOT, "assets/fonts/Teko.ttf")
GOLD, GOLD_D, CREAM = (255, 200, 64), (176, 112, 20), (255, 240, 200)
rnd = random.Random(1947)


def burst(w, h, cx, cy, rays=28):
    im = Image.new("RGB", (w, h))
    px = im.load()
    R = math.hypot(w, h)
    for y in range(h):
        for x in range(w):
            d = math.hypot(x - cx, y - cy) / R
            t = min(1.0, d * 1.6)
            a = (52, 10, 70)   # purple core
            b = (22, 3, 8)     # maroon edge
            px[x, y] = tuple(int(a[i] * (1 - t) + b[i] * t) for i in range(3))
    ray = Image.new("L", (w, h))
    dr = ImageDraw.Draw(ray)
    for i in range(rays):
        a0 = i * 2 * math.pi / rays
        a1 = a0 + math.pi / rays * 0.55
        dr.polygon([(cx, cy), (cx + R * math.cos(a0), cy + R * math.sin(a0)), (cx + R * math.cos(a1), cy + R * math.sin(a1))], fill=70)
    ray = ray.filter(ImageFilter.GaussianBlur(3))
    im.paste(Image.new("RGB", (w, h), GOLD), (0, 0), ray)
    glow = Image.new("L", (w, h))
    ImageDraw.Draw(glow).ellipse([cx - h * 0.45, cy - h * 0.45, cx + h * 0.45, cy + h * 0.45], fill=120)
    im.paste(Image.new("RGB", (w, h), (255, 170, 60)), (0, 0), glow.filter(ImageFilter.GaussianBlur(h * 0.15)))
    return im


def note(s):
    """one ₹ cash note, s = width px"""
    h = int(s * 0.48)
    n = Image.new("RGBA", (s, h))
    d = ImageDraw.Draw(n)
    d.rounded_rectangle([0, 0, s - 1, h - 1], radius=max(2, s // 18), fill=(46, 150, 80), outline=(20, 90, 45), width=max(1, s // 40))
    m = s // 12
    d.rounded_rectangle([m, m, s - m, h - m], radius=max(2, s // 24), outline=(150, 230, 160), width=max(1, s // 50))
    r = h // 3
    d.ellipse([s // 2 - r, h // 2 - r, s // 2 + r, h // 2 + r], fill=(30, 110, 60), outline=(150, 230, 160), width=max(1, s // 60))
    f = ImageFont.truetype(FONT, int(h * 0.62))
    d.text((s // 2, h // 2 + h * 0.04), "₹" if f.getmask("₹").getbbox() else "$", font=f, fill=(210, 255, 210), anchor="mm")
    for cx in (m * 2.2, s - m * 2.2):
        d.text((cx, h // 2), "500", font=ImageFont.truetype(FONT, int(h * 0.3)), fill=(180, 240, 190), anchor="mm")
    return n


def coin(s):
    c = Image.new("RGBA", (s, s))
    d = ImageDraw.Draw(c)
    d.ellipse([0, 0, s - 1, s - 1], fill=GOLD_D)
    d.ellipse([s * 0.07, s * 0.07, s * 0.93, s * 0.93], fill=GOLD)
    d.ellipse([s * 0.2, s * 0.2, s * 0.8, s * 0.8], outline=GOLD_D, width=max(1, s // 14))
    d.ellipse([s * 0.22, s * 0.16, s * 0.45, s * 0.34], fill=(255, 240, 170))
    return c


def sparkle(d, x, y, r, col=(255, 250, 220)):
    d.polygon([(x, y - r), (x + r * 0.18, y - r * 0.18), (x + r, y), (x + r * 0.18, y + r * 0.18), (x, y + r),
               (x - r * 0.18, y + r * 0.18), (x - r, y), (x - r * 0.18, y - r * 0.18)], fill=col)


def rain(im, n, smin, smax, avoid=None, coins=0.3):
    w, h = im.size
    for _ in range(n):
        s = rnd.randint(smin, smax)
        x, y = rnd.randint(-s, w), rnd.randint(-s, h)
        if avoid and avoid[0] < x < avoid[2] and avoid[1] < y < avoid[3]:
            continue
        if rnd.random() < coins:
            p = coin(int(s * 0.45))
        else:
            p = note(s).rotate(rnd.uniform(-70, 70), expand=True, resample=Image.BICUBIC)
            if s < (smin + smax) / 2:   # far notes: soft
                p = p.filter(ImageFilter.GaussianBlur(1.2))
        sh = Image.new("RGBA", p.size, (0, 0, 0, 0))
        sh.putalpha(p.getchannel("A").point(lambda a: a * 0.45))
        im.paste(sh, (x + s // 14, y + s // 10), sh)
        im.paste(p, (x, y), p)


def gold_text(im, xy, text, size, anchor="mm", stroke=None):
    f = ImageFont.truetype(FONT, size)
    w, h = im.size
    mask = Image.new("L", (w, h))
    ImageDraw.Draw(mask).text(xy, text, font=f, anchor=anchor, fill=255)
    bb = mask.getbbox()
    grad = Image.new("RGB", (w, h))
    gd = ImageDraw.Draw(grad)
    for y in range(bb[1], bb[3] + 1):
        t = (y - bb[1]) / max(1, bb[3] - bb[1])
        c = (255, 244, 190) if t < 0.45 else tuple(int(GOLD[i] * (1 - (t - 0.45)) + GOLD_D[i] * (t - 0.45) * 1.6) for i in range(3))
        gd.line([(0, y), (w, y)], fill=c)
    st = stroke or max(4, size // 16)
    outline = Image.new("L", (w, h))
    ImageDraw.Draw(outline).text(xy, text, font=f, anchor=anchor, fill=255, stroke_width=st, stroke_fill=255)
    glow = outline.filter(ImageFilter.GaussianBlur(st * 2.5))
    im.paste(Image.new("RGB", (w, h), (255, 150, 30)), (0, 0), glow.point(lambda a: a * 0.8))
    im.paste(Image.new("RGB", (w, h), (40, 8, 4)), (0, 0), outline)
    im.paste(grad, (0, 0), mask)


def splash():
    W, H = 1920, 1080
    im = burst(W, H, 1260, 470).convert("RGBA")
    rain(im, 70, 60, 140, coins=0.25)
    hero = Image.open(os.path.join(ROOT, "art/renders/sheru_hero_cut.png")).convert("RGBA")
    hero = hero.crop(hero.getbbox())
    hero = hero.resize((int(hero.width * 1000 / hero.height), 1000), Image.LANCZOS)
    hx, hy = 1260 - hero.width // 2, 70
    aura = Image.new("L", (W, H))
    aura.paste(hero.getchannel("A"), (hx, hy))
    im.paste(Image.new("RGB", (W, H), (255, 220, 120)), (0, 0), aura.filter(ImageFilter.GaussianBlur(26)).point(lambda a: min(255, a * 1.3)))
    im.paste(hero, (hx, hy), hero)
    rain(im, 24, 150, 230, avoid=(880, 0, 1640, 1080), coins=0.35)   # big notes in front, not over his face
    d = ImageDraw.Draw(im)
    for _ in range(60):
        sparkle(d, rnd.randint(0, W), rnd.randint(0, H), rnd.randint(6, 22))
    shade = Image.new("L", (W, H))   # dark left panel for the title
    ImageDraw.Draw(shade).rectangle([0, 0, 760, H], fill=170)
    im.paste(Image.new("RGB", (W, H), (14, 2, 6)), (0, 0), shade.filter(ImageFilter.GaussianBlur(120)))
    gold_text(im, (400, 360), "SHERU", 330)
    gold_text(im, (400, 560), "KHOON KA TAAJ", 120)
    d = ImageDraw.Draw(im)
    d.line([(150, 640), (650, 640)], fill=GOLD, width=5)
    f = ImageFont.truetype(FONT, 52)
    d.text((400, 700), "SHEHER KA ASLI SHER", font=f, fill=CREAM, anchor="mm")
    d.rectangle([12, 12, W - 13, H - 13], outline=GOLD, width=6)
    d.rectangle([26, 26, W - 27, H - 27], outline=GOLD_D, width=2)
    im.convert("RGB").save(os.path.join(ROOT, "splash.png"))


def icon():
    S = 1024
    im = burst(S, S, S // 2, S // 2 + 40, rays=20).convert("RGBA")
    rain(im, 22, 120, 220, avoid=(200, 150, 820, 900), coins=0.4)
    face = Image.open(os.path.join(ROOT, "art/renders/sheru_sticker.png")).convert("RGBA")
    face = face.crop(face.getbbox()).resize((800, 800), Image.LANCZOS)
    aura = Image.new("L", (S, S))
    aura.paste(face.getchannel("A"), (112, 200))
    im.paste(Image.new("RGB", (S, S), (255, 215, 110)), (0, 0), aura.filter(ImageFilter.GaussianBlur(20)))
    im.paste(face, (112, 200), face)
    d = ImageDraw.Draw(im)   # crown
    cx, top = S // 2, 70
    pts = [(cx - 230, top + 230), (cx - 250, top + 60), (cx - 130, top + 150), (cx, top), (cx + 130, top + 150), (cx + 250, top + 60), (cx + 230, top + 230)]
    d.polygon([(x + 8, y + 12) for x, y in pts], fill=(60, 20, 0))
    d.polygon(pts, fill=GOLD, outline=GOLD_D)
    d.rectangle([cx - 230, top + 205, cx + 230, top + 245], fill=GOLD_D)
    for (x, y), col in zip([pts[1], pts[3], pts[5]], [(230, 40, 60), (40, 140, 255), (230, 40, 60)]):
        d.ellipse([x - 26, y - 26, x + 26, y + 26], fill=col, outline=CREAM, width=5)
    for x, col in [(cx - 130, (40, 200, 100)), (cx, (230, 40, 60)), (cx + 130, (40, 200, 100))]:
        d.ellipse([x - 18, top + 207, x + 18, top + 243], fill=col)
    for p, s in [(coin(170), (40, 800)), (coin(140), (830, 830)), (note(230).rotate(25, expand=True), (700, 640)),
                 (note(210).rotate(-30, expand=True), (40, 610))]:
        im.paste(p, s, p)
    for _ in range(22):
        sparkle(d, rnd.randint(40, S - 40), rnd.randint(40, S - 40), rnd.randint(10, 30))
    d.rounded_rectangle([10, 10, S - 11, S - 11], radius=170, outline=GOLD, width=22)
    mask = Image.new("L", (S, S))
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, S - 1, S - 1], radius=180, fill=255)
    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)
    out = out.resize((512, 512), Image.LANCZOS)
    out.save(os.path.join(ROOT, "icon.png"))
    out.save(os.path.join(ROOT, "docs/store/icon_512.png"))


splash()
if "icon" in sys.argv:   # old icon: the owner's art replaced it (make_icon_from_art.py)
    icon()
print("splash.png written")
