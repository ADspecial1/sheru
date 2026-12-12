"""Outfit mask for Sheru's single baked material (KAPDA store recolours).

The original A3 bake script (tools/bake_sheru.py) is lost, and the game mesh is posed
differently from the hi-detail sheru.blend, so a projection bake does not line up.
Instead classify the baked atlas itself:
  R = suit (M_Suit/M_Trouser/M_Lapel: neutral white 0.9-0.97, fur is warm cream)
  B = gold (metallic map; chains, pin, buttons, glasses frame)
  G = trim zones inside the suit: lapels (beside the chest-fur V), cuffs, jacket hem, front placket.
      Found from art/textures/sheru/sheru_pos.png (surface position baked by tools/bake_sheru_pos.py).
      Zari embroidery / brocade borders draw here. (Shirt is near-black like the pupils, so it isn't masked.)
Out: assets/characters/sheru/sheru_outfit_mask.png (same UV layout as the albedo)
     + an overlay check image (argv[1], optional).
Run: python3 tools/make_sheru_mask.py [overlay.png]
"""
import sys
from PIL import Image, ImageFilter

SRC = "art/textures/sheru/"
OUT = "assets/characters/sheru/sheru_outfit_mask.png"


def classify(r: int, g: int, b: int, metal: int) -> tuple:
    """(suit, gold) 0/255 for one albedo pixel (sRGB 0-255) + metallic (0-255)."""
    if metal > 127:
        return 0, 255
    lum = (r + g + b) / 3
    # neutral bright = suit; fur/teeth/mane are warm (r - b >= ~20 in sRGB)
    suit = lum > 200 and (r - b) < 10
    return (255 if suit else 0), 0


def trim(x: float, y: float, z: float) -> bool:
    """Trim zone for a suit point (metres, T-pose, front = -Y)."""
    ax = abs(x)
    if ax > 0.70:                                   # cuffs (sleeves end at |x| 0.81)
        return True
    front = y < -0.06
    if 0.80 <= z <= 0.87 and ax < 0.3:              # jacket hem
        return True
    if front and 0.86 <= z <= 1.2 and ax < 0.035:   # placket below the V
        return True
    if front and 1.1 <= z <= 1.58:                  # lapels: a band just outside the fur V
        v = 0.02 + (z - 1.1) * 0.32                 # V half-width grows upward
        return v <= ax <= v + 0.075
    return False


def main() -> None:
    alb = Image.open(SRC + "sheru_albedo.png").convert("RGB")
    met = Image.open(SRC + "sheru_metallic.png").convert("L")
    w, h = alb.size
    pos = Image.open(SRC + "sheru_pos.png").convert("RGBA").load()
    a, m = alb.load(), met.load()
    R = Image.new("L", (w, h))
    G = Image.new("L", (w, h))
    B = Image.new("L", (w, h))
    pr, pg, pb = R.load(), G.load(), B.load()
    for y in range(h):
        for x in range(w):
            pr[x, y], pb[x, y] = classify(*a[x, y], m[x, y])
            q = pos[x, y]
            if pr[x, y] and q[3] > 0:
                pg[x, y] = 255 if trim(q[0] / 127.5 - 1.0, q[1] / 255.0 - 0.5, q[2] / 127.5) else 0
    # soften edges a touch so bilinear sampling doesn't fringe
    R = R.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    G = G.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    B = B.filter(ImageFilter.GaussianBlur(0.8))
    Image.merge("RGB", (R, G, B)).save(OUT)
    print("wrote", OUT)
    if len(sys.argv) > 1:   # check: suit tinted blue, gold tinted magenta over the albedo
        ov = alb.copy()
        ov.paste((40, 90, 255), mask=R.point(lambda v: v * 0.7))
        ov.paste((255, 0, 200), mask=B.point(lambda v: v * 0.7))
        ov.paste((0, 230, 60), mask=G.point(lambda v: v * 0.8))
        ov.save(sys.argv[1])


if __name__ == "__main__":
    assert classify(240, 240, 243, 0) == (255, 0)    # M_Suit
    assert classify(237, 231, 219, 0) == (0, 0)      # M_FurLight (warm)
    assert classify(255, 220, 160, 255) == (0, 255)  # M_Gold
    assert classify(10, 10, 12, 0) == (0, 0)         # shirt/pupil stay
    assert trim(0.78, 0.0, 1.45) and not trim(0.3, 0.0, 1.45)   # cuff vs mid-sleeve
    assert not trim(0.0, -0.2, 0.5)                   # trouser front
    main()
