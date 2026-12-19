"""W2 nature kit: stylised Indian trees + rocks + garden bits -> assets/world/nature/*.glb
Run: /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/make_nature.py
Trees are origin-at-base, Blender Z up (= Godot Y). Canopies are lumpy blobs; faces get a light/mid/dark
leaf material by where they point (top lighter, underside darker): fake soft lighting with no textures.
Every tree also gets a cheap far version "<name>_far" (one blob + trunk) for distance MultiMeshes.
"""
import bpy, bmesh, math, os, random
from mathutils import Vector, noise

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "world", "nature")
os.makedirs(OUT, exist_ok=True)


def mat(name, col, rough=0.9, metal=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


BARK = mat("bark", (0.32, 0.22, 0.15))
BARK_PALE = mat("bark_pale", (0.55, 0.5, 0.44))
ROCK = mat("rock", (0.5, 0.48, 0.45))
ROCK_DARK = mat("rock_dark", (0.38, 0.36, 0.34))
MOSS = mat("moss", (0.36, 0.5, 0.2))


def leaf_set(name, col):
    """(dark, mid, light) leaf materials around a base colour."""
    c = Vector(col)
    return (mat(name + "_dark", tuple(c * 0.62)), mat(name, tuple(c)), mat(name + "_light", tuple(min(1, v * 1.28 + 0.03) for v in c)))


class Tree:
    def __init__(self):
        self.bm = bmesh.new()
        self.mats = []

    def mi(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def lathe(self, prof, m, pos=(0, 0, 0), segs=7, lean=(0, 0)):
        bm = self.bm
        rings = []
        top = prof[-1][1] or 1
        for r, z in prof:
            k = z / top
            c = Vector(pos) + Vector((lean[0] * k * k, lean[1] * k * k, z))
            rings.append([bm.verts.new(c + Vector((r * math.cos(2 * math.pi * i / segs), r * math.sin(2 * math.pi * i / segs), 0))) for i in range(segs)])
        for a, b in zip(rings, rings[1:]):
            for i in range(segs):
                f = bm.faces.new([a[i], a[(i + 1) % segs], b[(i + 1) % segs], b[i]])
                f.material_index = self.mi(m)
                f.smooth = True

    def branch(self, a, b, r0, r1, m, segs=5):
        """Tapered tube from point a to point b."""
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        u = d.orthogonal().normalized()
        v = d.cross(u)
        ra = [self.bm.verts.new(a + (u * math.cos(t) + v * math.sin(t)) * r0) for t in [2 * math.pi * i / segs for i in range(segs)]]
        rb = [self.bm.verts.new(b + (u * math.cos(t) + v * math.sin(t)) * r1) for t in [2 * math.pi * i / segs for i in range(segs)]]
        for i in range(segs):
            f = self.bm.faces.new([ra[i], ra[(i + 1) % segs], rb[(i + 1) % segs], rb[i]])
            f.material_index = self.mi(m)
            f.smooth = True

    def blob(self, c, r, leaves, sub=2, squash=1.0, lump=0.22, seed=0, smooth=False):
        """Lumpy leaf blob; faces take dark/mid/light by their normal."""
        res = bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=1.0)
        vs = res["verts"]
        off = Vector((seed * 7.3, seed * 3.1, seed * 5.7))
        for vtx in vs:
            n = vtx.co.normalized()
            k = 1.0 + lump * noise.noise(n * 1.8 + off) + lump * 0.5 * noise.noise(n * 4.0 + off)
            vtx.co = Vector((n.x * r * k, n.y * r * k, n.z * r * k * squash)) + Vector(c)
        faces = {f for vtx in vs for f in vtx.link_faces}
        for f in faces:
            nz = f.normal.z
            f.material_index = self.mi(leaves[1] if smooth else leaves[2] if nz > 0.45 else leaves[0] if nz < -0.25 else leaves[1])
            f.smooth = smooth   # faceted canopy = the stylised look; smooth = grown-up avenue trees

    def cone(self, c, r, h, leaves, segs=8):
        bm = self.bm
        base = [bm.verts.new(Vector(c) + Vector((r * math.cos(2 * math.pi * i / segs), r * math.sin(2 * math.pi * i / segs), 0))) for i in range(segs)]
        tip = bm.verts.new(Vector(c) + Vector((0, 0, h)))
        for i in range(segs):
            f = bm.faces.new([base[i], base[(i + 1) % segs], tip])
            f.material_index = self.mi(leaves[1] if i % 2 else leaves[2])
        f = bm.faces.new(list(reversed(base)))
        f.material_index = self.mi(leaves[0])

    def export(self, name):
        for o in list(bpy.context.scene.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        for m in self.mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), use_selection=True, export_format="GLB")
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
        z = max(v.co.z for v in me.vertices)
        print(f"[nature] {name}: {tris} tris, {z:.1f} m tall")


def crown(t, centre, n, spread, rmin, rmax, leaves, squash=0.8, seed=1, sub=2):
    rnd = random.Random(seed)
    cx, cy, cz = centre
    t.blob((cx, cy, cz), rmax, leaves, sub, squash, seed=seed)
    for i in range(n - 1):
        a = 2 * math.pi * i / (n - 1) + rnd.uniform(-0.3, 0.3)
        d = spread * rnd.uniform(0.6, 1.0)
        t.blob((cx + d * math.cos(a), cy + d * math.sin(a), cz + rnd.uniform(-0.6, 0.9)), rnd.uniform(rmin, rmax), leaves, sub, squash, seed=seed + i + 1)
        t.branch((cx * 0.3, cy * 0.3, cz - 1.6), (cx + d * 0.7 * math.cos(a), cy + d * 0.7 * math.sin(a), cz - 0.2), 0.16, 0.07, BARK)


def far(name, h, r, leaves, squash=0.85, trunk=0.3, bark=BARK, cone=False):
    t = Tree()
    t.lathe([(trunk, 0), (trunk * 0.8, h * 0.45)], bark, segs=5)
    if cone:
        t.cone((0, 0, h * 0.2), r, h * 0.8, leaves, 6)
    else:
        t.blob((0, 0, h - r * squash), r, leaves, 1, squash, 0.15, seed=3)
    t.export(name + "_far")


# ------------------------------------------------------------------ species
NEEM = leaf_set("leaf_neem", (0.180, 0.330, 0.096))
MANGO = leaf_set("leaf_mango", (0.084, 0.216, 0.072))
PEEPAL = leaf_set("leaf_peepal", (0.216, 0.360, 0.120))
BANYAN = leaf_set("leaf_banyan", (0.132, 0.276, 0.090))
ASHOKA = leaf_set("leaf_ashoka", (0.072, 0.192, 0.060))
PINE = leaf_set("leaf_pine", (0.060, 0.180, 0.120))
GULMOHAR = leaf_set("flower_gulmohar", (0.85, 0.12, 0.03))
GUL_LEAF = leaf_set("leaf_gulmohar", (0.180, 0.330, 0.084))


def neem():
    t = Tree()
    t.lathe([(0.42, 0), (0.32, 1.5), (0.26, 3.6)], BARK, lean=(0.3, 0.1))
    crown(t, (0.3, 0.1, 6.0), 7, 2.4, 1.6, 2.5, NEEM, 0.82, seed=11)
    t.export("neem")
    far("neem", 8.3, 3.6, NEEM)


def mango():
    t = Tree()
    t.lathe([(0.5, 0), (0.38, 1.2), (0.3, 2.6)], BARK)
    crown(t, (0, 0, 5.0), 9, 2.6, 1.9, 2.8, MANGO, 0.78, seed=21)
    t.export("mango")
    far("mango", 7.5, 4.0, MANGO, 0.75)


def peepal():
    t = Tree()
    t.lathe([(0.75, 0), (0.55, 1.0), (0.42, 4.5)], BARK_PALE, segs=8)
    for a in range(4):   # buttress roots
        ang = a * math.pi / 2 + 0.4
        t.branch((0, 0, 0.9), (1.4 * math.cos(ang), 1.4 * math.sin(ang), 0.0), 0.28, 0.12, BARK_PALE)
    crown(t, (0, 0, 8.0), 9, 3.4, 2.2, 3.3, PEEPAL, 0.85, seed=31)
    t.export("peepal")
    far("peepal", 11.0, 4.8, PEEPAL, trunk=0.6, bark=BARK_PALE)


def banyan():
    """The village tree: huge flat crown on spreading limbs, curtain of aerial roots."""
    t = Tree()
    t.lathe([(1.3, 0), (1.0, 1.0), (0.9, 3.6)], BARK_PALE, segs=9)
    rnd = random.Random(41)
    pts = []
    for i in range(8):
        a = 2 * math.pi * i / 8 + rnd.uniform(-0.2, 0.2)
        d = rnd.uniform(5.5, 7.5)
        p = (d * math.cos(a), d * math.sin(a), 5.6 + rnd.uniform(-0.4, 0.6))
        t.branch((0, 0, 3.2), p, 0.5, 0.25, BARK_PALE)
        pts.append(p)
        t.blob(p, rnd.uniform(2.8, 3.6), BANYAN, 2, 0.55, seed=41 + i)
    t.blob((0, 0, 7.0), 4.5, BANYAN, 2, 0.5, seed=50)
    for i in range(14):   # aerial roots
        a = rnd.uniform(0, 2 * math.pi)
        d = rnd.uniform(2.5, 7.0)
        x, y = d * math.cos(a), d * math.sin(a)
        t.branch((x, y, 5.2), (x + rnd.uniform(-0.2, 0.2), y + rnd.uniform(-0.2, 0.2), 0.0), 0.07 if i % 3 else 0.2, 0.05 if i % 3 else 0.18, BARK_PALE, 4)
    t.export("banyan")
    far("banyan", 9.5, 8.0, BANYAN, 0.45, trunk=1.1, bark=BARK_PALE)


def ashoka():
    """Tall narrow column (avenue tree)."""
    t = Tree()
    t.lathe([(0.25, 0), (0.16, 3.0)], BARK)
    rnd = random.Random(61)   # W-grownup: a column of many small soft leaf clusters (was 6 big faceted balls)
    for i, (z, r) in enumerate([(2.4, 1.0), (3.5, 1.1), (4.6, 1.1), (5.7, 1.0), (6.8, 0.85), (7.8, 0.65), (8.7, 0.42)]):
        t.blob((0, 0, z), r, ASHOKA, 2, 1.15, 0.12, seed=61 + i, smooth=True)
        for k in range(2 if r > 0.6 else 0):   # drooping side tufts
            a = rnd.uniform(0, 2 * math.pi)
            d = r * rnd.uniform(0.75, 0.95)
            t.blob((d * math.cos(a), d * math.sin(a), z - 0.25), r * rnd.uniform(0.5, 0.62), ASHOKA, 2, 1.3, 0.1, seed=161 + i * 3 + k, smooth=True)
    t.export("ashoka")
    far("ashoka", 9.4, 1.4, ASHOKA, 3.2)


def gulmohar():
    """Flame tree: wide umbrella of red-orange flowers over green."""
    t = Tree()
    t.lathe([(0.4, 0), (0.3, 2.6)], BARK, lean=(0.4, 0))
    rnd = random.Random(71)
    for i in range(6):
        a = 2 * math.pi * i / 6 + rnd.uniform(-0.2, 0.2)
        d = rnd.uniform(3.0, 4.6)
        p = (0.4 + d * math.cos(a), d * math.sin(a), 5.0 + rnd.uniform(-0.3, 0.4))
        t.branch((0.4, 0, 2.4), p, 0.2, 0.09, BARK)
        t.blob(p, rnd.uniform(2.0, 2.6), GULMOHAR if i % 3 else GUL_LEAF, 2, 0.5, seed=71 + i)
    t.blob((0.4, 0, 5.6), 2.8, GULMOHAR, 2, 0.5, seed=79)
    t.export("gulmohar")
    far("gulmohar", 7.0, 5.5, GULMOHAR, 0.45)


def pine():
    t = Tree()
    t.lathe([(0.35, 0), (0.15, 9.0)], BARK)
    for z, r, h in [(2.0, 3.0, 4.0), (4.4, 2.4, 3.6), (6.6, 1.8, 3.2), (8.6, 1.2, 3.0)]:
        t.cone((0, 0, z), r, h, PINE, 9)
    t.export("pine")
    far("pine", 11.6, 3.0, PINE, cone=True)


def rocks():
    for k in range(3):
        t = Tree()
        rnd = random.Random(90 + k)
        res = bmesh.ops.create_icosphere(t.bm, subdivisions=2, radius=1.0)
        for v in res["verts"]:
            n = v.co.normalized()
            r = 1.0 + 0.35 * noise.noise(n * 1.5 + Vector((k * 4.0, 0, 0)))
            v.co = Vector((n.x * r * 1.3, n.y * r, max(n.z * r * 0.75, -0.3)))
        for f in t.bm.faces:
            f.material_index = t.mi(MOSS if f.normal.z > 0.75 else ROCK if f.normal.z > -0.2 else ROCK_DARK)
            f.smooth = False
        t.export(f"rock{k}")


SOIL = mat("soil", (0.16, 0.1, 0.06), 1.0)
EDGING = mat("edging", (0.55, 0.5, 0.44), 0.85)


def flowers():
    """Garden flower bed (marigold, rose, white jasmine), 1.3 m wide: stone edging ring + dark soil, a soft leafy
    mound, and ~52 small flower heads on thin stems (was 9 big faceted blobs = "doodle")."""
    for name, col in [("marigold", (0.85, 0.42, 0.03)), ("rose", (0.62, 0.06, 0.14)), ("jasmine", (0.92, 0.9, 0.84))]:
        t = Tree()
        lv = leaf_set("leaf_bed", (0.045, 0.115, 0.030))
        fl = leaf_set("fl_" + name, col)
        t.lathe([(0.66, 0), (0.66, 0.12), (0.58, 0.12), (0.56, 0.09), (0.0, 0.1)], EDGING, segs=16)   # edging + soil top
        t.bm.faces.ensure_lookup_table()
        for f in t.bm.faces[-16:]:   # inner ring = soil
            f.material_index = t.mi(SOIL)
        t.blob((0, 0, 0.08), 0.5, lv, 2, 0.32, 0.35, seed=5)
        rnd = random.Random(len(name))
        for i in range(52):
            a = rnd.uniform(0, 2 * math.pi)
            d = 0.45 * math.sqrt(rnd.uniform(0, 1))
            h = 0.22 + 0.16 * (1 - d / 0.45) + rnd.uniform(-0.03, 0.05)
            p = (d * math.cos(a), d * math.sin(a), h)
            t.branch((p[0] * 0.8, p[1] * 0.8, 0.12), p, 0.008, 0.006, lv[0], segs=3)
            t.blob(p, rnd.uniform(0.04, 0.065), fl, 1, 0.75, 0.25, seed=i)
        for f in t.bm.faces:
            f.smooth = True   # soft leaves + petals, not facets
        t.export("bed_" + name)


def topiary():
    """Trimmed hedge block (2 m) and a round topiary ball on a stem: garden structure pieces."""
    t = Tree()
    lv = leaf_set("leaf_hedge", (0.096, 0.240, 0.084))
    res = bmesh.ops.create_cube(t.bm, size=1.0)
    for v in res["verts"]:
        v.co = Vector((v.co.x * 2.0, v.co.y * 0.8, (v.co.z + 0.5) * 1.1))
    bmesh.ops.bevel(t.bm, geom=list(res["verts"]) + list({e for v in res["verts"] for e in v.link_edges}), offset=0.15, segments=2, affect="EDGES")
    for f in t.bm.faces:
        f.material_index = t.mi(lv[2] if f.normal.z > 0.5 else lv[1])
    t.export("hedge_block")
    t = Tree()
    t.lathe([(0.06, 0), (0.06, 1.0)], BARK, segs=5)
    t.lathe([(0.45, 0), (0.42, 0.25), (0.3, 0.4)], ROCK, segs=8)   # pot
    t.blob((0, 0, 1.55), 0.65, lv, 2, 1.0, 0.06, seed=9)
    t.export("topiary_ball")


ONLY = os.environ.get("NATURE_ONLY", "")   # e.g. NATURE_ONLY=flowers: rebuild just those pieces
for f in (neem, mango, peepal, banyan, ashoka, gulmohar, pine, rocks, flowers, topiary):
    if not ONLY or f.__name__ in ONLY.split(","):
        f()
