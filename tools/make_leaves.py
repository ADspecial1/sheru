"""Leaf branches + bark for the trees (our own drawings, no downloads) -> assets/world/nature/leaves.png, frond.png, bark.jpg
Run: ~/Tools/trellis-venv/bin/python -I tools/make_leaves.py    (numpy + Pillow)
leaves.png = 4 x 2 tiles of 512: neem mango peepal banyan / ashoka gulmohar flower pine. Every tile: a branch growing up
from the bottom middle, cut out by alpha. frond.png = one coconut frond (tip up). tools/make_trees.py lays them on cards."""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "world", "nature")
T, SS = 512, 3          # tile size, supersampling
N = T * SS


def shape(kind, L, W, bend=0.0, n=14):
    """Outline (left side, right side) of a leaf along +x, base at 0."""
    up, dn, mid = [], [], []
    for i in range(n + 1):
        u = i / n
        if kind == "heart":      # peepal: heart with a long drip tip
            w = (math.sin(math.pi * min(1, u / 0.72)) ** 0.62) * (1 - u * 0.25) if u < 0.72 else 0.16 * (1 - u) / 0.28
            w = max(w, 0.16 * (1 - u) / 0.28)
        elif kind == "oval":
            w = math.sin(math.pi * u ** 0.85) ** 0.75
        elif kind == "lance":
            w = math.sin(math.pi * u ** 0.75) ** 0.9
        elif kind == "wavy":
            w = math.sin(math.pi * u ** 0.7) ** 0.8 * (1 + 0.22 * math.sin(u * 26))
        else:
            w = math.sin(math.pi * u)
        y0 = bend * L * u * u
        mid.append((u * L, y0)); up.append((u * L, y0 + w * W / 2)); dn.append((u * L, y0 - w * W / 2))
    return up, dn, mid


def tf(pts, x, y, a, fl=1):
    c, s = math.cos(a), math.sin(a)
    return [(x + px * c - py * fl * s, y + px * s + py * fl * c) for px, py in pts]


class Tile:
    def __init__(self, base, seed, w=N, h=N):
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0)); self.d = ImageDraw.Draw(self.im)
        self.base, self.r = np.array(base, float), random.Random(seed)


    def twig(self, a, b, w0, w1, col=(92, 70, 48)):
        n = 10
        for i in range(n):
            u, v = i / n, (i + 1) / n
            p = [a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u]; q = [a[0] + (b[0] - a[0]) * v, a[1] + (b[1] - a[1]) * v]
            self.d.line([tuple(p), tuple(q)], fill=col + (255,), width=max(1, int(w0 + (w1 - w0) * u)))

    def leaf(self, x, y, a, L, W, kind="oval", bend=0.0, depth=1.0, tone=None):
        """depth 0..1: how deep in the branch (deep = darker)."""
        r = self.r
        c = (np.array(tone, float) if tone is not None else self.base) * (0.55 + 0.5 * depth) * r.uniform(0.86, 1.14)
        c = c + np.array([r.uniform(-8, 14), r.uniform(-4, 6), r.uniform(-6, 4)])
        up, dn, mid = shape(kind, L, W, bend)
        col = lambda k: tuple(int(max(0, min(255, v * k))) for v in c) + (255,)
        off = N * 0.006
        self.d.polygon([(px + off, py + off) for px, py in tf(up + dn[::-1], x, y, a)], fill=col(0.42))     # its shadow on the leaves below
        lit = 1.12 if math.sin(a) < 0 else 0.92
        self.d.polygon(tf(up + mid[::-1], x, y, a), fill=col(0.86 * lit)); self.d.polygon(tf(mid + dn[::-1], x, y, a), fill=col(1.08 * lit))
        if L > N * 0.05:
            k = max(1, int(W * 0.035))
            for i in range(3, len(mid) - 2, 2):       # side veins
                for side in (up, dn):
                    q = side[min(i + 2, len(mid) - 1)]
                    e = (mid[i][0] + (q[0] - mid[i][0]) * 0.8, mid[i][1] + (q[1] - mid[i][1]) * 0.8)
                    self.d.line(tf([mid[i], e], x, y, a), fill=col(1.22), width=max(1, k // 2))
            self.d.line(tf(mid, x, y, a), fill=col(1.42), width=k + 1)


def pinnate(t, x, y, a, L, pairs, leafL, leafW, kind="lance", depth=1.0, curve=0.5, tone=None):
    """A stem with leaflets in pairs (neem, gulmohar)."""
    pts = []
    for i in range(pairs + 1):
        u = i / pairs
        aa = a + curve * u
        pts.append((x, y, aa)); x += math.cos(aa) * L / pairs; y += math.sin(aa) * L / pairs
    t.d.line([(p[0], p[1]) for p in pts], fill=(96, 104, 52, 255), width=max(2, int(N * 0.003)))
    for i, (px, py, aa) in enumerate(pts[1:]):
        s = math.sin(math.pi * min(1, 0.25 + 0.75 * (i + 1) / pairs)) ** 0.5 * 0.6 + 0.4
        for sd in (-1, 1):
            t.leaf(px, py, aa + sd * t.r.uniform(0.85, 1.15), leafL * s, leafW * s, kind, sd * 0.12, depth, tone)
    t.leaf(pts[-1][0], pts[-1][1], pts[-1][2], leafL, leafW, kind, 0, depth, tone)


def branch(t, fn, n, spread=1.25, top=0.72):
    """Main twig up the middle, side twigs, fn(x, y, angle, depth) at every node; back to front."""
    cx, y0, y1 = N * 0.5, N * 0.995, N * (1 - top)
    t.twig((cx, y0), (cx + N * 0.02, y1), N * 0.016, N * 0.005)
    nodes = []
    for i in range(n):
        u = (i + 0.6) / n
        y = y0 + (y1 - y0) * u
        for sd in (-1, 1):
            a = -math.pi / 2 + sd * spread * (1.0 - 0.45 * u) * t.r.uniform(0.8, 1.15)
            L = N * 0.30 * (1 - 0.55 * u) * t.r.uniform(0.7, 1.1)
            ex, ey = cx + math.cos(a) * L, y + math.sin(a) * L
            t.twig((cx, y), (ex, ey), N * 0.008, N * 0.003)
            for k in (0.45, 1.0):
                nodes.append((cx + (ex - cx) * k, y + (ey - y) * k, a, t.r.random()))
    nodes.append((cx, y1, -math.pi / 2, 1.0)); nodes.append((cx, y1 + N * 0.05, -math.pi / 2 + 0.4, 0.8)); nodes.append((cx, y1 + N * 0.05, -math.pi / 2 - 0.4, 0.8))
    for x, y, a, z in sorted(nodes, key=lambda q: q[3]):
        fn(x, y, a, z)


def rosette(t, k, L, W, kind, droop=0.1, tone=None):
    def f(x, y, a, z):
        for i in range(k):
            t.leaf(x, y, a + (i - (k - 1) / 2) * 2.5 / k + t.r.uniform(-0.2, 0.2), N * L * t.r.uniform(0.75, 1.1), N * W * t.r.uniform(0.85, 1.1), kind, t.r.uniform(-droop, droop), 0.35 + 0.65 * z, tone)
    return f


def neem():
    t = Tile((104, 142, 52), 1)
    branch(t, lambda x, y, a, z: pinnate(t, x, y, a, N * 0.2, 6, N * 0.075, N * 0.021, "lance", 0.35 + 0.65 * z, t.r.uniform(-0.6, 0.6)), 6); return t
def mango():
    t = Tile((70, 112, 44), 2); branch(t, rosette(t, 6, 0.2, 0.05, "lance", 0.16), 4); return t
def peepal():
    t = Tile((112, 150, 58), 3); branch(t, rosette(t, 3, 0.18, 0.125, "heart", 0.08), 4); return t
def banyan():
    t = Tile((74, 118, 46), 4); branch(t, rosette(t, 4, 0.17, 0.095, "oval", 0.06), 4); return t
def ashoka():
    t = Tile((62, 108, 40), 5)
    def f(x, y, a, z):
        for i in range(5):
            aa = math.pi / 2 + (a + math.pi / 2) * 0.45 + (i - 2) * 0.22        # leaves hang
            t.leaf(x, y - N * 0.06, aa, N * 0.23 * t.r.uniform(0.8, 1.1), N * 0.038, "wavy", t.r.uniform(-0.1, 0.1), 0.35 + 0.65 * z)
    branch(t, f, 5, top=0.86); return t
def gulmohar():
    t = Tile((108, 146, 56), 6)
    branch(t, lambda x, y, a, z: pinnate(t, x, y, a, N * 0.24, 15, N * 0.034, N * 0.013, "oval", 0.35 + 0.65 * z, t.r.uniform(-0.5, 0.5)), 6); return t
def flower():
    t = Tile((108, 146, 56), 7)
    def f(x, y, a, z):
        if z < 0.3:
            pinnate(t, x, y, a, N * 0.22, 14, N * 0.034, N * 0.013, "oval", 0.5, 0.3); return
        for i in range(4):
            fx, fy = x + t.r.uniform(-.05, .05) * N, y + t.r.uniform(-.05, .05) * N
            for k in range(5):
                t.leaf(fx, fy, a + k * math.tau / 5 + i, N * 0.056, N * 0.04, "heart" if k else "oval", 0, 0.35 + 0.65 * z, (226, 62, 22) if k else (240, 150, 70))
    branch(t, f, 4); return t
def pine():
    t = Tile((56, 88, 52), 8)
    def f(x, y, a, z):
        for i in range(46):
            aa = a + t.r.uniform(-1.15, 1.15); L = N * t.r.uniform(0.09, 0.16); u = t.r.uniform(-0.05, 0.05) * N
            c = np.array([56, 88, 52]) * (0.5 + 0.7 * z) * t.r.uniform(0.8, 1.25)
            t.d.line([(x + math.cos(a) * u, y + math.sin(a) * u), (x + math.cos(aa) * L, y + math.sin(aa) * L)], fill=tuple(int(v) for v in c) + (255,), width=int(N * 0.0042))
    branch(t, f, 6, spread=1.35, top=0.86); return t


def finish(im, size):
    """Shrink, then bleed the leaf colour under the cut-out so mipmaps have no dark rim."""
    im = im.resize(size, Image.BOX)
    a = np.asarray(im).astype(float); al = a[..., 3:] / 255
    rgb = a[..., :3]; mean = (rgb * al).sum((0, 1)) / al.sum()
    solid = (al >= 0.6).astype(float); fill, w = rgb * solid, solid.copy()
    for r in (2, 6, 18):
        f = lambda c: np.asarray(Image.fromarray(np.clip(c, 0, 255).astype("uint8")).filter(ImageFilter.GaussianBlur(r))).astype(float)
        b, bw = f(fill), f(w.repeat(3, 2) * 255) / 255
        k = (w < 0.05) & (bw[..., :1] > 0.02)
        fill = np.where(k, b / np.maximum(bw, 0.02), fill); w = np.where(k, 1, w)
    col = np.where(solid > 0, rgb, np.where(w > 0.05, fill, mean))
    return Image.fromarray(np.concatenate([np.clip(col, 0, 255), a[..., 3:]], 2).astype("uint8"), "RGBA")


def frond():
    W, H = 256 * SS, 1024 * SS
    t = Tile((98, 138, 48), 9, W, H)
    n = 74
    for i in range(n):
        u = i / n
        y = H * (0.94 - 0.9 * u); x = W / 2
        L = W * 0.52 * math.sin(math.pi * (0.12 + 0.82 * u)) ** 0.6
        for sd in (-1, 1):
            a = -math.pi / 2 + sd * (1.15 - 0.55 * u) + t.r.uniform(-0.07, 0.07)
            t.leaf(x, y, a, L * 1.12, W * 0.052, "lance", sd * 0.12, t.r.uniform(0.55, 1.0))
    t.d.line([(W / 2, H), (W / 2, H * 0.05)], fill=(150, 146, 78, 255), width=int(W * 0.022))
    return finish(t.im, (256, 1024))


def bark():
    """Tileable: long ridges broken by cracks (periodic value noise)."""
    r = np.random.default_rng(3); s = 512
    def noise(fx, fy):
        g = r.random((fy, fx)); y, x = np.mgrid[0:s, 0:s]; u, v = x * fx / s, y * fy / s
        i, j = u.astype(int), v.astype(int); a, b = u - i, v - j; a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
        G = lambda jj, ii: g[jj % fy, ii % fx]
        return (G(j, i) * (1 - a) + G(j, i + 1) * a) * (1 - b) + (G(j + 1, i) * (1 - a) + G(j + 1, i + 1) * a) * b
    warp = noise(6, 5) * 0.5 + noise(12, 9) * 0.25
    x = np.mgrid[0:s, 0:s][1] / s
    ridge = np.abs(np.sin((x * 9 + warp * 2.2) * np.pi)) ** 0.7
    h = np.clip(0.55 * ridge + 0.3 * noise(48, 14) * ridge + 0.25 * noise(110, 60) - 0.10 * noise(20, 26), 0, 1)
    col = np.array([58, 44, 34]) * (1 - h[..., None]) + np.array([168, 142, 116]) * h[..., None]
    col = col * (0.86 + 0.28 * noise(5, 4)[..., None])
    Image.fromarray(np.clip(col, 0, 255).astype("uint8")).save(os.path.join(OUT, "bark.jpg"), quality=88)


sheet = Image.new("RGBA", (T * 4, T * 2))
for i, f in enumerate((neem, mango, peepal, banyan, ashoka, gulmohar, flower, pine)):
    sheet.paste(finish(f().im, (T, T)), (i % 4 * T, i // 4 * T))
sheet.save(os.path.join(OUT, "leaves.png")); frond().save(os.path.join(OUT, "frond.png")); bark()


def grass():
    """Three tufts side by side (512 x 256), some with seed heads -> grass.png"""
    t = Tile((84, 122, 46), 10, 512 * SS, 256 * SS); W, H = 512 * SS, 256 * SS
    for k in range(3):
        cx = W * (k + 0.5) / 3
        for i in range(64):
            z = i / 64; x = cx + max(-0.09, min(0.09, t.r.gauss(0, 0.04))) * W; L = H * t.r.uniform(0.4, 0.95) * (0.75 + 0.25 * z); lean = (x - cx) / W * 3.2 + t.r.gauss(0, 0.07)
            t.leaf(x, H, -math.pi / 2 + lean, L, H * 0.017, "lance", t.r.uniform(-0.25, 0.25), 0.3 + 0.7 * z, (150, 142, 74) if t.r.random() < 0.07 else None)
    return finish(t.im, (512, 256))


grass().save(os.path.join(OUT, "grass.png"))
