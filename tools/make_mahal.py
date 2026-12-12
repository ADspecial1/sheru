"""SINGH MAHAL exterior kit (W1). Builds the fairytale palace pieces in code and exports one GLB each
to assets/world/mahal/. Front of every piece = Blender -Y (= Godot +Z, the street side). Origin at the base.
Run: /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/make_mahal.py
Pieces: tower, dome, chhatri, portico, window, kangura (see docs/WORLD_REVAMP.md W1).
"""
import bpy, bmesh, math, os
from mathutils import Vector

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "world", "mahal")
os.makedirs(OUT, exist_ok=True)


def mat(name, col, metal=0.0, rough=0.5, emit=None, emit_k=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = emit_k
    return m


MARBLE = mat("mahal_marble", (0.95, 0.92, 0.86), 0.0, 0.35)
SHADE = mat("mahal_shade", (0.80, 0.76, 0.70), 0.0, 0.5)      # recesses / soffits: fake AO
GOLD = mat("mahal_gold", (1.0, 0.74, 0.28), 1.0, 0.25)
GLASS = mat("mahal_glass", (0.1, 0.24, 0.5), 0.6, 0.06, (0.2, 0.4, 0.8), 0.15)
LAPIS = mat("mahal_lapis", (0.08, 0.22, 0.55), 0.2, 0.35)
WATER = mat("mahal_water", (0.15, 0.55, 0.8), 0.1, 0.03, (0.05, 0.25, 0.4), 0.3)
MATS = [MARBLE, SHADE, GOLD, GLASS, LAPIS, WATER]


class Kit:
    """One bmesh per piece; each face carries a material index into MATS."""
    def __init__(self):
        self.bm = bmesh.new()

    def _tag(self, faces, m, smooth=False):
        for f in faces:
            f.material_index = MATS.index(m)
            f.smooth = smooth

    def lathe(self, prof, m, pos=(0, 0, 0), segs=24, smooth=True, sx=1.0, sy=1.0):
        """prof = [(radius, z), ...] bottom→top; radius 0 at an end closes it to a point."""
        bm = self.bm
        rings = []
        for r, z in prof:
            ring = []
            n = 1 if r < 1e-4 else segs
            for i in range(n):
                a = 2 * math.pi * i / segs
                ring.append(bm.verts.new((pos[0] + r * sx * math.cos(a), pos[1] + r * sy * math.sin(a), pos[2] + z)))
            rings.append(ring)
        faces = []
        for a, b in zip(rings, rings[1:]):
            for i in range(segs):
                if len(a) == 1 and len(b) == 1:
                    continue
                if len(a) == 1:
                    vs = [a[0], b[i], b[(i + 1) % segs]]
                elif len(b) == 1:
                    vs = [a[i], a[(i + 1) % segs], b[0]]
                else:
                    vs = [a[i], a[(i + 1) % segs], b[(i + 1) % segs], b[i]]
                faces.append(bm.faces.new(vs))
        if len(rings[0]) > 1:   # flat caps on open ends
            faces.append(bm.faces.new(list(reversed(rings[0]))))
        if len(rings[-1]) > 1:
            faces.append(bm.faces.new(rings[-1]))
        self._tag(faces, m, smooth)
        return faces

    def box(self, c, s, m, rz=0.0):
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        for v in r["verts"]:
            v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
            if rz:
                v.co.rotate(__import__("mathutils").Matrix.Rotation(rz, 3, "Z"))
            v.co += Vector(c)
        fs = list({f for v in r["verts"] for f in v.link_faces})
        self._tag(fs, m)
        return fs

    def slab(self, outline, y0, y1, m, smooth=False):
        """Extrude a closed XZ outline [(x, z)] along Y from y0 to y1 (front = -Y)."""
        bm = self.bm
        a = [bm.verts.new((x, y0, z)) for x, z in outline]
        b = [bm.verts.new((x, y1, z)) for x, z in outline]
        n = len(outline)
        fs = [bm.faces.new(a)]
        fs.append(bm.faces.new(list(reversed(b))))
        for i in range(n):
            j = (i + 1) % n
            fs.append(bm.faces.new([a[i], b[i], b[j], a[j]]))
        self._tag(fs, m, smooth)
        return fs

    def ring(self, outer, inner, y0, y1, m):
        """Frame between two closed XZ outlines with equal point counts (a hole), extruded y0→y1."""
        bm = self.bm
        n = len(outer)
        o0 = [bm.verts.new((x, y0, z)) for x, z in outer]
        i0 = [bm.verts.new((x, y0, z)) for x, z in inner]
        o1 = [bm.verts.new((x, y1, z)) for x, z in outer]
        i1 = [bm.verts.new((x, y1, z)) for x, z in inner]
        fs = []
        for k in range(n):
            j = (k + 1) % n
            fs.append(bm.faces.new([o0[k], o0[j], i0[j], i0[k]]))   # front
            fs.append(bm.faces.new([o1[j], o1[k], i1[k], i1[j]]))   # back
            fs.append(bm.faces.new([o0[j], o0[k], o1[k], o1[j]]))   # outer side
            fs.append(bm.faces.new([i0[k], i0[j], i1[j], i1[k]]))   # inner side (soffit)
        self._tag(fs, m)
        return fs

    def finish(self, name):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        for m in MATS:
            me.materials.append(m)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def arch(w, spring, n=5, point=0.18):
    """Closed pointed (Mughal) arch outline in XZ: base at z=0, straight sides to `spring`,
    two arcs meeting in a point at the top. Returns 2n+3 points, counter-clockwise from bottom-left."""
    c = w * point                     # arc centres at ±c
    R = w / 2 + c
    t_end = math.acos(-c / R)         # angle where the left arc reaches x=0
    pts = [(-w / 2, 0.0)]
    for i in range(n + 1):            # left arc: from angle π down to t_end
        t = math.pi - (math.pi - t_end) * i / n
        pts.append((c + R * math.cos(t), spring + R * math.sin(t)))
    for i in range(1, n + 1):         # right arc mirrored
        x, z = pts[n + 1 - i]
        pts.append((-x, z))
    pts.append((w / 2, 0.0))
    return pts                         # left side, top point once, right side


def arch_h(w, point=0.18):
    c = w * point
    R = w / 2 + c
    return R * math.sin(math.acos(-c / R))


def rect_like(pts, w, h, cx=0.0, cz=None):
    """Project each arch point radially onto a w×h rectangle (same count → ring() works)."""
    cz = h * 0.45 if cz is None else cz
    out = []
    for x, z in pts:
        dx, dz = x - cx, z - cz
        if abs(dx) < 1e-6 and abs(dz) < 1e-6:
            dz = -1
        k = min((w / 2) / abs(dx) if dx else 1e9, (h - cz if dz > 0 else cz) / abs(dz) if dz else 1e9)
        out.append((cx + dx * k, cz + dz * k))
    return out


def onion(R, H, lean=1.0):
    """Onion dome profile (bulge, neck, point)."""
    k = [(1.0, 0), (1.12, 0.12), (1.18 * lean, 0.28), (1.1, 0.45), (0.86, 0.6), (0.55, 0.75), (0.25, 0.88), (0.08, 0.97), (0.0, 1.02)]
    return [(R * r, H * z) for r, z in k]


def finial(kit, z, s=1.0, top=3.0):
    """Gold kalash: stacked spheres + spike."""
    kit.lathe([(0.35 * s, 0), (0.55 * s, 0.25 * s), (0.4 * s, 0.5 * s), (0.18 * s, 0.6 * s), (0.45 * s, 0.85 * s),
               (0.3 * s, 1.1 * s), (0.12 * s, 1.2 * s), (0.12 * s, 1.4 * s), (0.0, top * s)], GOLD, (0, 0, z), 16)


# ------------------------------------------------------------------ pieces
def tower():
    k = Kit()
    k.lathe([(4.0, 0), (4.0, 1.0), (3.6, 1.3), (3.4, 1.3)], MARBLE, segs=8, smooth=False)   # octagon plinth
    k.lathe([(3.4, 1.3), (3.15, 20.0)], MARBLE, segs=24)                                     # shaft
    for z in (7.2, 13.6):
        k.lathe([(3.45, z - 0.25), (3.55, z), (3.45, z + 0.25)], GOLD, segs=24)
    # gallery: balcony slab, gold rail, 8 pillars, cap ring
    k.lathe([(3.15, 20.0), (4.3, 20.0), (4.3, 20.4), (3.0, 20.4)], MARBLE, segs=24, smooth=False)
    k.lathe([(4.2, 21.1), (4.3, 21.2), (4.2, 21.3)], GOLD, segs=24)
    for i in range(8):
        a = 2 * math.pi * i / 8
        k.lathe([(0.22, 0), (0.16, 0.3), (0.16, 2.6), (0.24, 2.9)], MARBLE, (3.7 * math.cos(a), 3.7 * math.sin(a), 20.4), 8)
    k.lathe([(2.2, 20.4), (2.2, 23.3)], SHADE, segs=16)                              # dark core behind pillars
    k.lathe([(4.1, 23.3), (4.3, 23.6), (4.1, 23.9), (3.0, 23.9)], MARBLE, segs=24, smooth=False)   # chhajja cap
    k.lathe([(3.1, 23.9), (3.2, 24.3)], GOLD, segs=24)
    k.lathe(onion(3.0, 7.0), GOLD, (0, 0, 24.3), 24)
    finial(k, 24.3 + 7.0 * 0.98, 1.4, 3.2)
    return k


def tower_slits(k):
    for lv in (3.2, 9.6, 15.6):
        r = 3.38 - (lv / 20.0) * 0.23
        for i in range(6):
            a = 2 * math.pi * (i + 0.5) / 6
            bm2 = bmesh.new()
            ol = arch(1.0, 1.4)
            kk = Kit(); kk.bm = bm2
            kk.slab([(x, z + lv) for x, z in ol], -0.25, 0.08, GLASS)
            kk.ring([(x * 1.35, z * 1.12 + lv - 0.12) for x, z in ol], [(x, z + lv) for x, z in ol], -0.32, -0.2, GOLD)
            for v in bm2.verts:
                co = v.co.copy()
                co.y -= r
                ang = a + math.pi / 2
                v.co = Vector((co.x * math.cos(ang) - co.y * math.sin(ang), co.x * math.sin(ang) + co.y * math.cos(ang), co.z))
            me = bpy.data.meshes.new("tmp")
            bm2.to_mesh(me)
            k.bm.from_mesh(me)
            bpy.data.meshes.remove(me)


def dome(R=10.0, DR=10.5, H=17.0):
    """Great dome: tall 16-sided drum (two window rings, lapis bands) so it clears the portico, white
    onion with gold ribs, lotus crown, tall finial. Base on the roof (z=0)."""
    k = Kit()
    k.lathe([(R + 0.5, 0), (R + 0.5, 0.7), (R, 0.7)], MARBLE, segs=16, smooth=False)
    k.lathe([(R, 0.7), (R, DR)], MARBLE, segs=16, smooth=False)
    for z in (1.0, DR * 0.55):
        k.lathe([(R + 0.12, z), (R + 0.25, z + 0.2), (R + 0.12, z + 0.4)], LAPIS, segs=16, smooth=False)
    k.lathe([(R + 0.1, DR - 0.4), (R + 0.7, DR), (R + 0.7, DR + 0.5), (R - 0.4, DR + 0.5)], GOLD, segs=32)
    apo = R * math.cos(math.pi / 16)
    for lv, w, sp in ((1.8, 1.6, 2.2), (DR * 0.55 + 0.8, 1.3, 1.6)):
        for i in range(16):
            a = 2 * math.pi * (i + 0.5) / 16
            bm2 = bmesh.new(); kk = Kit(); kk.bm = bm2
            ol = arch(w, sp)
            kk.slab([(x, z + lv) for x, z in ol], -0.2, 0.1, GLASS)
            kk.ring([(x * 1.3, z * 1.1 + lv - 0.15) for x, z in ol], [(x, z + lv) for x, z in ol], -0.3, -0.18, GOLD)
            for v in bm2.verts:
                co = v.co.copy(); co.y -= apo
                ang = a + math.pi / 2
                v.co = Vector((co.x * math.cos(ang) - co.y * math.sin(ang), co.x * math.sin(ang) + co.y * math.cos(ang), co.z))
            me = bpy.data.meshes.new("tmp"); bm2.to_mesh(me); k.bm.from_mesh(me); bpy.data.meshes.remove(me)
    base = DR + 0.5
    k.lathe(onion(R - 0.2, H, 1.02), MARBLE, (0, 0, base), 32)
    prof = onion(R - 0.2 + 0.08, H, 1.02)
    for i in range(16):   # gold ribs following the onion
        a = 2 * math.pi * i / 16
        bm2 = bmesh.new()
        pts = [bm2.verts.new((r * math.cos(a + d), r * math.sin(a + d), z + base)) for r, z in prof[:-2] for d in (-0.022, 0.022)]
        for j in range(0, len(pts) - 2, 2):
            f = bm2.faces.new([pts[j], pts[j + 1], pts[j + 3], pts[j + 2]])
            f.material_index = MATS.index(GOLD)
        me = bpy.data.meshes.new("tmp"); bm2.to_mesh(me); k.bm.from_mesh(me); bpy.data.meshes.remove(me)
    top = base + H * 0.97
    k.lathe([(0.0, -0.3), (2.6, 0.2), (1.3, 0.5), (0.5, 0.7)], GOLD, (0, 0, top - 2.3), 16)
    finial(k, top - 1.7, 2.6, 3.8)
    return k


def chhatri():
    k = Kit()
    k.lathe([(1.9, 0), (1.9, 0.35), (1.7, 0.35)], MARBLE, segs=8, smooth=False)
    for i in range(6):
        a = 2 * math.pi * i / 6
        k.lathe([(0.17, 0), (0.12, 0.2), (0.12, 2.2), (0.2, 2.45)], MARBLE, (1.45 * math.cos(a), 1.45 * math.sin(a), 0.35), 8)
    k.lathe([(1.0, 0.35), (1.0, 2.8)], SHADE, segs=8, smooth=False)
    k.lathe([(1.95, 2.8), (2.15, 3.0), (1.95, 3.2), (1.4, 3.2)], MARBLE, segs=8, smooth=False)
    k.lathe([(1.4, 3.2), (1.45, 3.45)], GOLD, segs=16)
    k.lathe(onion(1.35, 2.6), MARBLE, (0, 0, 3.45), 16)
    finial(k, 3.45 + 2.6 * 0.98, 0.7, 2.6)
    return k


def portico():
    """Front iwan: 18 m wide, 22 m tall, 5 m deep, big pointed arch (11 m wide) over the 8 m door."""
    k = Kit()
    W, H, D = 18.0, 22.0, 5.0
    aw, spring = 11.0, 11.0
    inner = arch(aw, spring, 14)
    outer = rect_like(inner, W, H, 0.0, spring * 0.6)
    k.ring(outer, inner, -D, 0.0, MARBLE)
    k.ring([(x * 1.08, z * 1.03) for x, z in inner], inner, -D - 0.25, -D + 0.05, GOLD)          # gold molding
    k.ring([(x * 1.16, z * 1.06) for x, z in inner], [(x * 1.1, z * 1.035) for x, z in inner], -D - 0.15, -D + 0.05, LAPIS)
    # spandrel panels with gold diamonds + a niche row
    for sx in (-1, 1):
        k.box((sx * 7.0, -D - 0.08, 17.5), (2.2, 0.12, 2.2), LAPIS, )
        k.box((sx * 7.0, -D - 0.16, 17.5), (1.2, 0.12, 1.2), GOLD, math.radians(0))
        for j in range(2):   # small arched niches on the piers
            ol = arch(1.6, 2.4)
            k.slab([(x + sx * 7.6, z + 2.0 + j * 5.0) for x, z in ol], -D - 0.05, -D + 0.25, SHADE)
            k.ring([(x * 1.2 + sx * 7.6, z * 1.08 + 1.85 + j * 5.0) for x, z in ol], [(x + sx * 7.6, z + 2.0 + j * 5.0) for x, z in ol], -D - 0.15, -D + 0.02, GOLD)
    # top cornice + gold band + kangura crest
    k.box((0, -D / 2, H + 0.3), (W + 0.8, D + 0.8, 0.6), MARBLE)
    k.box((0, -D - 0.45, H - 0.4), (W + 0.4, 0.15, 0.35), GOLD)
    for i in range(9):
        x = -W / 2 + 1.0 + i * (W - 2.0) / 8
        k.slab([(px * 0.9 + x, pz + H + 0.6) for px, pz in arch(1.3, 0.5, 4, 0.3)], -D - 0.2, -D + 0.3, MARBLE)
        k.lathe([(0.12, 0), (0.0, 0.5)], GOLD, (x, -D + 0.05, H + 0.6 + 0.5 + arch_h(1.3 * 0.9, 0.3)), 8)
    # flanking minarets (slim, gold caps)
    for sx in (-1, 1):
        x = sx * (W / 2 + 0.2)
        k.lathe([(1.1, 0), (1.1, 1.0), (0.9, 1.2), (0.8, 24.0)], MARBLE, (x, -D + 0.6, 0), 12)
        for z in (7.0, 13.4, 20.0):
            k.lathe([(0.85, z - 0.15), (0.95, z), (0.85, z + 0.15)], GOLD, (x, -D + 0.6, 0), 12)
        k.lathe([(1.25, 24.0), (1.25, 24.3), (0.7, 24.3)], MARBLE, (x, -D + 0.6, 0), 12, False)
        for i in range(6):
            a = 2 * math.pi * i / 6
            k.lathe([(0.1, 0), (0.1, 1.6)], MARBLE, (x + 0.9 * math.cos(a), -D + 0.6 + 0.9 * math.sin(a), 24.3), 6)
        k.lathe([(1.3, 25.9), (1.3, 26.1), (0.9, 26.2)], MARBLE, (x, -D + 0.6, 0), 12, False)
        k.lathe(onion(0.95, 2.2), GOLD, (x, -D + 0.6, 26.2), 16)
        finial(k, 26.2 + 2.2 * 0.98, 0.55, 2.4)
    # half-dome soffit inside the arch top (shade) + glass fan light above the door
    fan = [(-aw / 2, 8.0)] + [p for p in inner if p[1] >= spring - 1e-6] + [(aw / 2, 8.0)]
    k.slab(fan, -0.3, -0.1, GLASS)
    return k


def window():
    """Arched window bay, origin = centre of the old 2.2×2.6 pane. Faces -Y; back at y=0 sits on the wall."""
    k = Kit()
    ol = [(x, z - 1.3) for x, z in arch(2.2, 2.0)]
    k.slab(ol, -0.12, 0.0, GLASS)
    k.ring([(x * 1.22, (z + 1.3) * 1.1 - 1.42) for x, z in ol], ol, -0.24, 0.0, GOLD)
    k.box((0, -0.25, -1.45), (2.9, 0.5, 0.18), MARBLE)                    # sill
    k.box((0, -0.12, -1.65), (2.4, 0.24, 0.3), SHADE)                     # corbel shadow
    top = 0.7 + arch_h(2.2 * 1.22)
    k.box((0, -0.45, top + 0.2), (3.4, 0.9, 0.16), MARBLE)               # chhajja canopy
    k.box((0, -0.89, top + 0.12), (3.4, 0.04, 0.14), GOLD)
    k.lathe([(0.1, 0), (0.0, 0.45)], GOLD, (0, -0.3, top + 0.28), 8)
    return k


def kangura():
    """4 m strip of Mughal merlons for the roof edge (front = -Y), white with gold tips."""
    k = Kit()
    k.box((0, 0, 0.15), (4.0, 0.5, 0.3), MARBLE)
    for i in range(4):
        x = -1.5 + i
        ol = [(px * 0.8 + x, pz + 0.3) for px, pz in arch(0.8, 0.45, 4, 0.3)]
        k.slab(ol, -0.2, 0.2, MARBLE)
        k.lathe([(0.07, 0), (0.0, 0.3)], GOLD, (x, 0, 0.3 + 0.45 + arch_h(0.64, 0.3) - 0.05), 6)
    return k


def gate():
    """Beam over the 32 m estate gate (sits between two scaled towers): marble beam, gold trims,
    merlons, raised pointed pediment with a lapis panel + gold sun-crest, two hanging lanterns."""
    k = Kit()
    W = 31.0
    k.box((0, 0, 7.4), (W, 1.2, 1.4), MARBLE)
    k.box((0, -0.62, 6.8), (W, 0.1, 0.2), GOLD)
    k.box((0, -0.62, 8.0), (W, 0.1, 0.2), GOLD)
    for i in range(14):
        x = -W / 2 + 1.2 + i * (W - 2.4) / 13
        if abs(x) > 3.0:
            k.slab([(px * 0.8 + x, pz + 8.1) for px, pz in arch(0.9, 0.4, 4, 0.3)], -0.3, 0.3, MARBLE)
    ped = arch(5.2, 0.5, 12)
    k.slab([(x, z + 8.1) for x, z in ped], -0.5, 0.5, MARBLE)
    inner = arch(4.2, 0.3, 12)
    k.slab([(x, z * 0.9 + 8.3) for x, z in inner], -0.6, -0.4, LAPIS)
    # sun crest: gold disc with rays, facing the street
    bm2 = bmesh.new(); kk = Kit(); kk.bm = bm2
    kk.lathe([(0.0, 0.0), (0.7, 0.0), (0.7, 0.2), (0.0, 0.25)], GOLD, (0, 0, 0), 24)
    for i in range(12):
        a = 2 * math.pi * i / 12
        kk.box((0.98 * math.cos(a), 0.98 * math.sin(a), 0.08), (0.42, 0.14, 0.12), GOLD, a)
    for v in bm2.verts:   # stand the disc up (its +Z → -Y) and lift it into the pediment
        x, y, z = v.co
        v.co = Vector((x, -z - 0.65, y + 9.7))
    me = bpy.data.meshes.new("tmp"); bm2.to_mesh(me); k.bm.from_mesh(me); bpy.data.meshes.remove(me)
    finial(k, 8.1 + arch_h(5.2) + 0.45, 0.8, 2.4)
    for sx in (-1, 1):   # hanging lanterns
        x = sx * 6.5
        k.lathe([(0.03, 0), (0.03, 1.0)], GOLD, (x, -0.2, 5.8), 6)
        k.lathe([(0.0, -0.9), (0.35, -0.6), (0.45, -0.3), (0.35, 0.0), (0.0, 0.15)], GLASS, (x, -0.2, 5.8), 8)
        k.lathe([(0.4, -0.05), (0.5, 0.05), (0.0, 0.3)], GOLD, (x, -0.2, 5.8), 8)
    return k


def fountain():
    """Three-tier Disney fountain: big lobed pool, pedestal, two bowls, gold lotus top. r 6.5 m."""
    k = Kit()
    k.lathe([(6.6, 0), (6.6, 0.9), (6.9, 0.95), (6.9, 1.15), (6.0, 1.15), (6.0, 0.25), (0.0, 0.25)], MARBLE, segs=40)
    k.lathe([(6.05, 0.75), (0.0, 0.75)], WATER, segs=40)
    k.lathe([(6.95, 1.0), (7.0, 1.07), (6.95, 1.14)], GOLD, segs=40)
    k.lathe([(1.4, 0.75), (1.1, 1.3), (0.8, 2.6), (1.0, 2.9)], MARBLE, segs=16)
    k.lathe([(0.9, 2.9), (2.2, 3.1), (3.4, 3.4), (3.5, 3.65), (3.3, 3.65), (0.0, 3.4)], MARBLE, segs=32)
    k.lathe([(3.3, 3.55), (0.0, 3.55)], WATER, segs=32)
    k.lathe([(3.52, 3.5), (3.58, 3.58), (3.52, 3.66)], GOLD, segs=32)
    k.lathe([(0.6, 3.55), (0.45, 4.2), (0.4, 5.2), (0.6, 5.4)], MARBLE, segs=16)
    k.lathe([(0.5, 5.4), (1.4, 5.6), (1.9, 5.9), (1.95, 6.1), (1.8, 6.1), (0.0, 5.9)], MARBLE, segs=24)
    k.lathe([(1.8, 6.02), (0.0, 6.02)], WATER, segs=24)
    k.lathe([(1.97, 5.98), (2.02, 6.05), (1.97, 6.12)], GOLD, segs=24)
    # gold lotus: 8 petals + bud
    for i in range(8):
        a = 2 * math.pi * i / 8
        bm2 = bmesh.new(); kk = Kit(); kk.bm = bm2
        kk.lathe([(0.0, 0.0), (0.22, 0.25), (0.18, 0.6), (0.0, 0.85)], GOLD, (0, 0, 0), 8, True, 1.0, 0.35)
        for v in bm2.verts:
            x, y, z = v.co
            tilt = 0.55
            y2, z2 = y * math.cos(tilt) - z * math.sin(tilt), y * math.sin(tilt) + z * math.cos(tilt)
            y2 -= 0.25
            v.co = Vector((x * math.cos(a) - y2 * math.sin(a), x * math.sin(a) + y2 * math.cos(a), z2 + 6.0))
        me = bpy.data.meshes.new("tmp"); bm2.to_mesh(me); k.bm.from_mesh(me); bpy.data.meshes.remove(me)
    finial(k, 6.1, 0.8, 2.2)
    return k


def export(name, k):
    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    ob = k.finish(name)
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_apply=True)
    print(f"[mahal] {name}: {tris} tris -> {path}")


if __name__ == "__main__":   # make_niwas.py imports the piece builders without exporting
  t = tower()
  tower_slits(t)
  export("tower", t)
  export("dome", dome())
  export("chhatri", chhatri())
  export("portico", portico())
  export("window", window())
  export("kangura", kangura())
  export("gate", gate())
  export("fountain", fountain())


def statue():
    """Gold Sheru statue: his real model frozen mid-roar (55% of 'roar'), armature applied, decimated."""
    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    src = os.path.join(os.path.dirname(OUT), "..", "characters", "sheru", "sheru.glb")
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(src))
    arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    act = bpy.data.actions.get("roar")
    arm.animation_data_create()
    arm.animation_data.action = act
    if hasattr(arm.animation_data, "action_slot") and act.slots:
        arm.animation_data.action_slot = act.slots[0]
    f0, f1 = act.frame_range
    bpy.context.scene.frame_set(int(f0 + (f1 - f0) * 0.55))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    gold = mat("statue_gold", (1.0, 0.66, 0.16), 1.0, 0.3)
    for o in meshes:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
        o.data.materials.clear()
        o.data.materials.append(gold)
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    zs = [v.co.z for v in ob.data.vertices]
    k = 1.9 / (max(zs) - min(zs))   # same height as the in-game GLB (1.9 m), base on z=0, centred
    cx = sum(v.co.x for v in ob.data.vertices) / len(ob.data.vertices)
    cy = sum(v.co.y for v in ob.data.vertices) / len(ob.data.vertices)
    z0 = min(zs)
    for v in ob.data.vertices:
        v.co = Vector(((v.co.x - cx) * k, (v.co.y - cy) * k, (v.co.z - z0) * k))
    d = ob.modifiers.new("dec", "DECIMATE")
    d.ratio = 8000 / max(1, sum(len(p.vertices) - 2 for p in ob.data.polygons))
    bpy.ops.object.modifier_apply(modifier="dec")
    for o in list(bpy.context.scene.objects):
        if o != ob:
            bpy.data.objects.remove(o, do_unlink=True)
    for p in ob.data.polygons:
        p.use_smooth = True
    ob.name = "statue"
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    ob.select_set(True)
    path = os.path.join(OUT, "statue.glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_apply=True, export_animations=False, export_skins=False)
    print(f"[mahal] statue: {tris} tris -> {path}  bounds z {min(v.co.z for v in ob.data.vertices):.2f}..{max(v.co.z for v in ob.data.vertices):.2f}")


if __name__ == "__main__":
    statue()
