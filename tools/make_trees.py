"""Trees with real leaves: branches of tools/make_leaves.py on bent cards round limbs -> assets/world/nature/<species>.glb
Run: /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/make_trees.py     (TREES=neem,palm: only those)
Heights and crowns = the old blob kit (make_nature.py), so flora.bin and every planted tree stay where they are.
Normals point out of the crown (soft light over the whole tree), vertex colour R = shade (dark inside and below),
G = how much the wind moves it. Materials: "leaf" (leaves.png), "frond", "bark". Drawn by tree.gdshader (flora.gd)."""
import bpy, math, os, random
from mathutils import Vector, Matrix, Quaternion
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "world", "nature")
TILE = {k: (i % 4, i // 4) for i, k in enumerate(["neem", "mango", "peepal", "banyan", "ashoka", "gulmohar", "flower", "pine"])}
Z = Vector((0, 0, 1))


class Tree:
    def __init__(self, seed):
        self.v, self.n, self.c, self.uv, self.f, self.m = [], [], [], [], [], []
        self.r = random.Random(seed); self.flat = False   # flat: one quad per card

    def quad(self, idx, mat):
        self.f.append(idx); self.m.append(mat)

    def add(self, p, n, uv, shade, wind):
        self.v.append(tuple(p)); self.n.append(tuple(n.normalized())); self.uv.append(uv); self.c.append((shade, wind, 0, 1)); return len(self.v) - 1

    def tube(self, pts, segs=7, wind=0.0, tile=1.1):
        """pts: [(centre, radius)] -> bark."""
        rows, l = [], 0.0
        for i, (p, r) in enumerate(pts):
            p = Vector(p); a = Vector(pts[max(0, i - 1)][0]); b = Vector(pts[min(len(pts) - 1, i + 1)][0])
            d = (b - a).normalized(); u = d.orthogonal().normalized() if abs(d.z) < 0.99 else Vector((1, 0, 0)); w = d.cross(u)
            if i: l += (p - Vector(pts[i - 1][0])).length
            k = max(1, round(2 * math.pi * pts[0][1] / tile))
            rows.append([self.add(p + (u * math.cos(t) + w * math.sin(t)) * r, u * math.cos(t) + w * math.sin(t), (j / segs * k, l / tile), 0.6 + 0.4 * min(1, i / 2), wind * i / len(pts))
                         for j in range(segs + 1) for t in [2 * math.pi * j / segs]])
        for a, b in zip(rows, rows[1:]):
            for j in range(segs):
                self.quad((a[j], a[j + 1], b[j + 1], b[j]), "bark")

    def limb(self, a, b, r0, r1, sag=0.0, segs=5):
        a, b = Vector(a), Vector(b); n = 4
        off = Vector((self.r.uniform(-1, 1), self.r.uniform(-1, 1), 0)) * (b - a).length * 0.07
        self.tube([(a.lerp(b, i / n) + (off + Z * sag) * math.sin(math.pi * i / n), r0 + (r1 - r0) * i / n) for i in range(n + 1)], segs, 0.4)

    def card(self, base, out, size, tile, centre, shade, bend=0.35, mat="leaf", roll=None):
        """A branch growing from base along out, drooping by bend; two bent halves."""
        out = out.normalized(); side = out.cross(Z)
        side = side.normalized() if side.length > 0.05 else Vector((1, 0, 0))
        side = Quaternion(out, self.r.uniform(-0.9, 0.9) if roll is None else roll) @ side
        up = side.cross(out)
        tx, ty = TILE.get(tile, (0, 0)); e = 0.004
        U = lambda u, v: ((tx + e + u * (1 - 2 * e)) / 4, 1 - (ty + 1 - e - v * (1 - 2 * e)) / 2) if mat == "leaf" else (u, v)
        w = size * (0.5 if mat == "leaf" else 0.125)
        steps = 5 if mat != "leaf" else 1 if self.flat else 2
        rows = []
        for i in range(steps + 1):
            v = i / steps
            p = base + out * size * v * (1 - 0.12 * bend * v) - Z * size * bend * v * v
            rows.append([self.add(p + side * w * s - (up if up.z > 0 else -up) * (abs(s) * w * 0.28), ((p + side * w * s * 0.7) - centre) * 1.0 + Z * 0.35 * size, U(0.5 + s / 2, v), shade * (0.8 + 0.2 * v), 0.3 + 0.7 * v) for s in ((-1, 1) if mat == "leaf" else (-1, 0, 1))])
        for a, b in zip(rows, rows[1:]):
            for j in range(len(a) - 1):
                self.quad((a[j], a[j + 1], b[j + 1], b[j]), mat)

    def crown(self, c, rad, n, size, tile, droop=0.35, inner=0.35, low=-0.45, alt=None):
        """n branches over an ellipsoid (golden spiral) + a few inside so the sky does not show through."""
        c, rad = Vector(c), Vector(rad)
        for i in range(n):
            u = (i + 0.5) / n; z = 1 - (1 - low) * u
            a = i * 2.39996 + self.r.uniform(-0.25, 0.25); q = math.sqrt(max(0, 1 - z * z))
            d = Vector((q * math.cos(a), q * math.sin(a), z))
            k = self.r.uniform(inner, 0.5) if i % 4 == 0 else self.r.uniform(0.55, 0.84)
            p = c + Vector((d.x * rad.x, d.y * rad.y, d.z * rad.z)) * k
            out = d + Vector((self.r.uniform(-.45, .45), self.r.uniform(-.45, .45), self.r.uniform(-.2, .45)))
            t = alt if alt and self.r.random() < (0.85 if z > 0.0 else 0.35) else tile
            self.card(p, out, size * self.r.uniform(0.8, 1.2), t, c - Z * rad.z * 0.4, (0.45 + 0.55 * k / 0.84) * (0.72 + 0.28 * max(0, min(1, z + 0.6))), droop * self.r.uniform(0.5, 1.4))

    def export(self, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        me = bpy.data.meshes.new(name); me.from_pydata(self.v, [], self.f); mats = sorted(set(self.m))
        for k in mats: me.materials.append(bpy.data.materials.new(k))
        uv = me.uv_layers.new(name="UVMap"); col = me.color_attributes.new("Color", "BYTE_COLOR", "POINT")
        for i, c in enumerate(self.c): col.data[i].color = c
        for p, m in zip(me.polygons, self.m):
            p.material_index = mats.index(m); p.use_smooth = True
            for li in p.loop_indices: uv.data[li].uv = self.uv[me.loops[li].vertex_index]
        me.normals_split_custom_set_from_vertices(self.n)
        ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=True)
        print(f"[trees] {name}: {sum(len(f) - 2 for f in self.f)} tris, {max(v[2] for v in self.v):.1f} m")


def broad(name, seed, trunk, fork, c, rad, n, size, tile, limbs, alt=None, droop=0.35, lean=(0, 0)):
    t = Tree(seed); r0, r1 = trunk
    t.tube([((0, 0, -0.2), r0 * 1.7), ((0, 0, 0.25), r0 * 1.15), ((lean[0] * .3, lean[1] * .3, fork * .5), (r0 + r1) / 2), ((lean[0], lean[1], fork), r1)], 9)
    for i in range(limbs):
        a = math.tau * i / limbs + t.r.uniform(-.3, .3); k = t.r.uniform(.5, .72)
        t.limb((lean[0], lean[1], fork - .15), (c[0] + math.cos(a) * rad[0] * k, c[1] + math.sin(a) * rad[1] * k, c[2] + t.r.uniform(-.15, .35) * rad[2]), r1 * .72, .05, .2)
    t.limb((lean[0], lean[1], fork - .1), (c[0], c[1], c[2] + rad[2] * .5), r1 * .8, .05)
    t.crown(c, rad, n, size, tile, droop, alt=alt); return t


def neem(): broad("neem", 11, (.36, .24), 3.0, (.3, .1, 5.9), (3.6, 3.6, 2.6), 170, 1.9, "neem", 6, lean=(.25, .1)).export("neem")
def mango(): broad("mango", 21, (.46, .3), 2.2, (0, 0, 4.8), (4.1, 4.1, 2.9), 190, 2.0, "mango", 7).export("mango")
def peepal():
    t = broad("peepal", 31, (.62, .42), 4.0, (0, 0, 7.7), (5.0, 5.0, 3.7), 210, 2.5, "peepal", 8)
    for i in range(5):
        a = i * math.tau / 5 + .4; t.limb((0, 0, 1.0), (1.5 * math.cos(a), 1.5 * math.sin(a), -.1), .26, .1)
    t.export("peepal")
def banyan():
    t = Tree(41); t.tube([((0, 0, -.2), 1.7), ((0, 0, .5), 1.15), ((0, 0, 2.2), .9), ((0, 0, 3.6), .85)], 11)
    for i in range(8):
        a = math.tau * i / 8 + t.r.uniform(-.2, .2); d = t.r.uniform(5.2, 7)
        t.limb((0, 0, 3.0), (d * math.cos(a), d * math.sin(a), 5.6), .46, .14, .5, 6)
    for i in range(16):
        a, d = t.r.uniform(0, math.tau), t.r.uniform(2.5, 6.6); x, y = d * math.cos(a), d * math.sin(a); k = .17 if i % 4 == 0 else .05
        t.tube([((x, y, 5.6), k), ((x + t.r.uniform(-.2, .2), y, 2.6), k * .8), ((x + t.r.uniform(-.2, .2), y, -.1), k * 1.2)], 5)
    t.crown((0, 0, 6.3), (8.2, 8.2, 2.7), 280, 2.9, "banyan", .4, low=-.35); t.export("banyan")
def gulmohar(): broad("gulmohar", 71, (.36, .24), 2.5, (.4, 0, 4.9), (5.4, 5.4, 1.8), 190, 2.2, "gulmohar", 7, alt="flower", droop=.25, lean=(.4, 0)).export("gulmohar")
def ashoka():
    t = Tree(61); t.tube([((0, 0, -.1), .26), ((0, 0, .3), .18), ((0, 0, 4), .13), ((0, 0, 8.6), .04)], 7)
    n = 110
    for i in range(n):
        u = i / n; z = 1.7 + 7.3 * u; a = i * 2.39996; r = .25 + .55 * math.sin(math.pi * min(1, .22 + u * .78)) ** .7
        d = Vector((math.cos(a), math.sin(a), -.15 + .9 * u ** 4))
        t.card(Vector((d.x * r * .25, d.y * r * .25, z)), d, 1.35 * (1.05 - .45 * u), "ashoka", Vector((0, 0, z - .4)), .62 + .38 * (i % 3) / 2, .55, roll=t.r.uniform(-1.3, 1.3))
    t.export("ashoka")
def pine():
    t = Tree(81); t.tube([((0, 0, -.1), .42), ((0, 0, .4), .32), ((0, 0, 6), .2), ((0, 0, 11.2), .03)], 8)
    n = 96; t.flat = True
    for i in range(n):
        u = (i / n) ** .85; z = 1.7 + 9.6 * u; a = i * 2.39996 + t.r.uniform(-.2, .2); L = 3.3 * (1 - u) ** .8 + .55
        d = Vector((math.cos(a), math.sin(a), .12 + .5 * u))
        t.card(Vector((0, 0, z)), d, L, "pine", Vector((0, 0, z - 1.0)), .55 + .45 * t.r.random(), .28, roll=t.r.uniform(-.5, .5))
        if L > 1.7: t.card(Vector((d.x * L * .35, d.y * L * .35, z)), d + Vector((-d.y, d.x, .1)) * (.8 if i % 2 else -.8), L * .6, "pine", Vector((0, 0, z - 1)), .7, .3)
    t.export("pine")
def palm(name="palm", seed=91, h=8.0, lean=1.3):
    t = Tree(seed); P = lambda u: Vector((lean * u * u, 0, h * u))
    t.tube([(P(0) - Z * .2, .3)] + [(P(i / 7), .2 - .07 * i / 7 + (.05 if i == 1 else 0)) for i in range(1, 8)], 8, .3, .5)
    top = P(1)
    for i in range(22):
        a = i * 2.39996; e = .95 - 1.25 * (i / 22)
        t.card(top - Z * .05, Vector((math.cos(a), math.sin(a), e)), t.r.uniform(3.1, 3.7), "", top - Z * 1.2, .7 + .3 * (1 - i / 22), .42 + .3 * i / 22, "frond", roll=t.r.uniform(-.25, .25))
    for i in range(5):   # coconuts
        a = i * 1.26; c = top + Vector((math.cos(a) * .24, math.sin(a) * .24, -.28)); t.tube([(c + Z * .16, .02), (c + Z * .1, .11), (c, .14), (c - Z * .1, .1), (c - Z * .15, .02)], 6)
    t.export(name)
def palm2(): palm("palm2", 92, 6.6, -.9)
def shrub():
    t = Tree(95); t.crown((0, 0, .25), (.75, .75, .6), 26, .85, "banyan", .2, low=0.0); t.export("shrub")
def shrub_flower():
    t = Tree(96); t.crown((0, 0, .25), (.75, .75, .6), 26, .8, "gulmohar", .2, low=0.0, alt="flower"); t.export("shrub_flower")
def far():
    """Stand-ins past NEAR_END, coloured per tree: same size as neem_far / pine_far were."""
    t = Tree(3); t.flat = True; t.tube([((0, 0, 0), .3), ((0, 0, 4), .22)], 3); t.crown((0, 0, 5.3), (3.4, 3.4, 2.8), 18, 4.6, "banyan", .25, low=-.5); t.export("neem_far")
    t = Tree(4); t.flat = True; t.tube([((0, 0, 0), .3), ((0, 0, 9), .1)], 3)
    for i in range(18):
        u = i / 18; z = 1.6 + 8.6 * u; a = i * 2.39996; t.card(Vector((0, 0, z)), Vector((math.cos(a), math.sin(a), .1 + .4 * u)), 3.6 * (1 - u) + 1.2, "pine", Vector((0, 0, z - 1)), .85, .25, roll=t.r.uniform(-.4, .4))
    t.export("pine_far")


only = os.environ.get("TREES", "")
for f in (neem, mango, peepal, banyan, ashoka, gulmohar, pine, palm, palm2, shrub, shrub_flower, far):
    if not only or f.__name__ in only.split(","): f()
