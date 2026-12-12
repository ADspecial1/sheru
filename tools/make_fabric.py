"""Tiling fabric detail for the KAPDA outfits (one texture fetch in toon_character.gdshader).

Out: assets/characters/sheru/fabric_detail.png, 512² RGBA, seamless:
  R = twill weave height (diagonal ribs × warp/weft), 0.5 = flat
  G = pinstripe (thin vertical lines every 32 px)
  B = motif: paisley (big rows) + buti dots between, 64 px tile, staggered
  A = sparkle (sparse glints for lamé / silk shimmer)
Run: python3 tools/make_fabric.py
"""
import math
import random
from PIL import Image, ImageDraw, ImageFilter

N = 512
OUT = "assets/characters/sheru/fabric_detail.png"


def twill(x: int, y: int) -> float:
    rib = 0.5 + 0.5 * math.sin((x + y) * 2 * math.pi / 8)             # diagonal ribs, period 8 px
    thread = 0.5 + 0.5 * math.sin(x * 2 * math.pi / 4) * math.sin(y * 2 * math.pi / 4)
    return 0.15 + 0.6 * rib + 0.25 * thread


def stripe(x: int) -> float:
    d = min(x % 32, 32 - x % 32)                                       # distance to the line
    return max(0.0, 1.0 - d / 1.5)


def motif_tile() -> Image.Image:
    t = Image.new("L", (64, 64))
    d = ImageDraw.Draw(t)
    # paisley: round body + tapering curl
    d.ellipse((18, 26, 40, 48), fill=255)
    d.polygon([(22, 30), (34, 12), (40, 16), (38, 32)], fill=255)
    d.ellipse((24, 32, 34, 42), fill=60)                               # inner eye (embroidery outline look)
    d.ellipse((27, 35, 31, 39), fill=255)
    # buti: 4-petal dots in the gaps
    for cx, cy in [(52, 10), (8, 54)]:
        for dx, dy in [(-3, 0), (3, 0), (0, -3), (0, 3)]:
            d.ellipse((cx + dx - 2, cy + dy - 2, cx + dx + 2, cy + dy + 2), fill=220)
    return t


def main() -> None:
    random.seed(7)
    R = Image.new("L", (N, N))
    G = Image.new("L", (N, N))
    pr, pg = R.load(), G.load()
    for y in range(N):
        for x in range(N):
            pr[x, y] = int(255 * twill(x, y))
            pg[x, y] = int(255 * stripe(x))
    B = Image.new("L", (N, N))
    mt = motif_tile()
    for ty in range(0, N, 64):
        off = 32 if (ty // 64) % 2 else 0                              # staggered rows (512/64 even → seamless)
        for tx in range(-64, N, 64):
            B.paste(mt, ((tx + off) % N, ty), mt)
            if (tx + off) % N > N - 64:                                # wrap the overhang
                B.paste(mt, ((tx + off) % N - N, ty), mt)
    B = B.filter(ImageFilter.GaussianBlur(0.6))
    A = Image.new("L", (N, N))
    pa = A.load()
    for _ in range(1800):
        x, y = random.randrange(N), random.randrange(N)
        pa[x, y] = random.randint(160, 255)
    A = A.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.5))
    Image.merge("RGBA", (R, G, B, A)).save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    assert abs(twill(0, 0) - twill(N, N)) < 1e-6 and abs(stripe(0) - stripe(N)) < 1e-6   # tiles seamlessly
    assert stripe(0) == 1.0 and stripe(16) == 0.0
    main()
