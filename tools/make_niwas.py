"""SINGH NIWAS house shell: Sheru's whole palace exterior as ONE joined GLB -> assets/world/mahal/niwas.glb.
Run: /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/make_niwas.py [-- --render out.png]

Reuses the W1 piece builders in make_mahal.py (tower, dome, chhatri, portico, window, kangura) and joins
them with a carved facade skin: plinth, pilasters with capitals, string course, arcaded ground-floor bays,
jharokha balconies, deep chajja cornice. One mesh, 6 materials = 6 draw calls for the whole house.

Placement contract with scripts/palace.gd (keep in sync):
  origin = Godot (0, 0, -35) = centre of PALACE (x -40..40, z -52..-18), base on the ground.
  Godot (x, y, z) -> Blender (x, -(z + 35), y). Front (street, Godot +Z) = Blender -Y.
  Walls are palace.gd wall() boxes 0.6 thick, so the outer faces sit at y = -/+17.3 and x = +/-40.3.
  Window centres match palace.gd `_window_inside`: x = -38 + i*5.43 + 2.7, heights 3.0 and F1 + 2.6.
  The front door (x -4..4, 6 m) and the portico pier colliders (x +/-7.6) stay open.
"""
import bpy, bmesh, math, os, sys
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_mahal as M
from make_mahal import Kit, MARBLE, SHADE, GOLD, LAPIS, arch, rect_like

F1, ROOF = 7.4, 13.4
X1, ZF = 40.0, 17.0      # half width, half depth (wall centre lines)
FACE = 0.3               # wall half thickness -> outer face


def put(dst, src, mat):
    """Copy a Kit's mesh into dst under a transform."""
    me = bpy.data.meshes.new("tmp")
    src.bm.to_mesh(me)
    me.transform(mat)
    dst.bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def at(x, y, z, yaw=0.0):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(yaw, 4, "Z")


def prism(k, prof, u0, u1, m):
    """Extrude a closed (y, z) profile along X from u0 to u1 (cornices, string courses, plinth)."""
    bm = k.bm
    a = [bm.verts.new((u0, y, z)) for y, z in prof]
    b = [bm.verts.new((u1, y, z)) for y, z in prof]
    n = len(prof)
    fs = [bm.faces.new(a), bm.faces.new(list(reversed(b)))]
    for i in range(n):
        j = (i + 1) % n
        fs.append(bm.faces.new([a[i], a[j], b[j], b[i]]))
    k._tag(fs, m)


def runs(L, gap):
    """Wall spans [-L/2, L/2] minus the centre gap |u| < gap."""
    return [(-L / 2, L / 2)] if gap <= 0 else [(-L / 2, -gap), (gap, L / 2)]


def bar(k, a, b, w, y0, y1, m):
    """Flat lattice bar from a to b (XZ points), w wide, from y0 to y1. No end caps (8 tris)."""
    bm = k.bm
    dx, dz = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dz) or 1.0
    nx, nz = -dz / n * w / 2, dx / n * w / 2
    q = [(a[0] + nx, a[1] + nz), (b[0] + nx, b[1] + nz), (b[0] - nx, b[1] - nz), (a[0] - nx, a[1] - nz)]
    f0 = [bm.verts.new((x, y0, z)) for x, z in q]
    f1 = [bm.verts.new((x, y1, z)) for x, z in q]
    fs = [bm.faces.new(f0), bm.faces.new(list(reversed(f1))),
          bm.faces.new([f0[0], f1[0], f1[1], f0[1]]), bm.faces.new([f0[2], f1[2], f1[3], f0[3]])]
    k._tag(fs, m)


def jali(k, x0, x1, z0, z1, y0, y1, lat=LAPIS, frame=GOLD, s=0.42, w=0.07, fw=0.09):
    """Pierced 3D jali screen: gold frame + diamond lattice of real bars (you see through it)."""
    xm, zm = (x0 + x1) / 2, (z0 + z1) / 2
    k.box((xm, (y0 + y1) / 2, z0 + fw / 2), (x1 - x0, y1 - y0, fw), frame)
    k.box((xm, (y0 + y1) / 2, z1 - fw / 2), (x1 - x0, y1 - y0, fw), frame)
    k.box((x0 + fw / 2, (y0 + y1) / 2, zm), (fw, y1 - y0, z1 - z0), frame)
    k.box((x1 - fw / 2, (y0 + y1) / 2, zm), (fw, y1 - y0, z1 - z0), frame)
    a0, a1, b0, b1 = x0 + fw, x1 - fw, z0 + fw, z1 - fw
    H = b1 - b0
    for d in (1, -1):
        p = a0 - H + (s / 2 if d < 0 else 0.0)
        while p < a1 + H:
            ts = sorted(((a0 - p) / (d * H), (a1 - p) / (d * H)))
            t0, t1 = max(0.0, ts[0]), min(1.0, ts[1])
            if t1 - t0 > 0.05:
                bar(k, (p + d * H * t0, b0 + H * t0), (p + d * H * t1, b0 + H * t1), w, y0 + 0.01, y1 - 0.01, lat)
            p += s


def grand_jharokha(k, W, D):
    """Projecting first-floor balcony room at u=0 of a face: corbels, slab, 4 columns, cusped arches,
    jali dado, curved bangaldar roof with a gold ridge + finials. Front = -Y."""
    zf, zt = F1 + 0.6, ROOF - 1.75
    k.box((0, -D / 2, zf), (W + 0.4, D, 0.3), MARBLE)
    k.box((0, -D - 0.01, zf), (W + 0.4, 0.04, 0.12), GOLD)
    for u in (-W / 2 + 0.6, 0.0, W / 2 - 0.6):
        c = Kit()
        prism(c, [(0, -1.4), (-D + 0.2, -0.1), (-D + 0.2, 0.0), (0, 0.0)], -0.25, 0.25, SHADE)
        put(k, c, Matrix.Translation((u, 0, zf - 0.15)))
    cols = [-W / 2 + 0.15 + i * (W - 0.3) / 3 for i in range(4)]
    for u in cols:
        k.lathe([(0.16, 0), (0.12, 0.25), (0.11, zt - zf - 0.6), (0.2, zt - zf - 0.35)], MARBLE, (u, -D + 0.2, zf + 0.15), 8)
    for a, b in zip(cols, cols[1:]):
        w = b - a - 0.25
        jali(k, a + 0.13, b - 0.13, zf + 0.15, zf + 0.95, -D + 0.12, -D + 0.28)
        inner = [((a + b) / 2 + x, z + zf + 1.7) for x, z in arch(w, 0.9, 6, 0.22)]
        outer = [((a + b) / 2 + x, z + zf + 1.55) for x, z in rect_like(arch(w, 0.9, 6, 0.22), w + 0.24, zt - zf - 1.55, 0.0, 0.8)]
        k.ring(outer, inner, -D + 0.1, -D + 0.3, MARBLE)
        k.ring([(x * 1.0, z) for x, z in inner], [((a + b) / 2 + (x - (a + b) / 2) * 0.9, zf + 1.7 + (z - zf - 1.7) * 0.93) for x, z in inner], -D + 0.06, -D + 0.12, GOLD)
    for sx in (-1, 1):   # side cheeks with jali
        jc = Kit()
        jali(jc, -D + 0.3, -0.1, zf + 0.15, zf + 0.95, -0.08, 0.08)
        put(k, jc, Matrix.Translation((sx * (W / 2 + 0.05), 0, 0)) @ Matrix.Rotation(-math.pi / 2, 4, "Z"))
    # bangaldar roof: curved (drooping-edge) canopy, extruded along u
    prof = []
    for i in range(9):
        t = i / 8
        prof.append((-(D + 0.45) * t, zt + 0.55 * math.sin(math.pi * (0.15 + 0.7 * t)) - 0.35 * t * t))
    lower = [(y, z - 0.18) for y, z in reversed(prof)]
    prism(k, prof + lower, -W / 2 - 0.4, W / 2 + 0.4, MARBLE)
    ridge = max(prof, key=lambda p: p[1])
    k.box((0, ridge[0], ridge[1] + 0.05), (W + 0.8, 0.14, 0.14), GOLD)
    k.box((0, -(D + 0.45), prof[-1][1] - 0.1), (W + 0.8, 0.06, 0.14), GOLD)
    for u in (-W / 2 - 0.2, W / 2 + 0.2):
        k.lathe([(0.12, 0), (0.18, 0.2), (0.08, 0.35), (0.0, 0.9)], GOLD, (u, ridge[0], ridge[1]), 8)


def face(L, pil, bays, gap=0.0, grand=None, ground=True):
    """One facade in its own frame: wall face on y=0, outward = -Y, u along X, ground z=0."""
    k = Kit()
    for u0, u1 in runs(L, gap):
        k.box(((u0 + u1) / 2, -0.04, (1.2 + ROOF) / 2), (u1 - u0, 0.08, ROOF - 1.2), MARBLE)    # marble skin
        # plinth with a stepped base + gold top moulding
        prism(k, [(0, 0), (-0.75, 0), (-0.75, 0.25), (-0.6, 0.35), (-0.6, 1.05), (-0.7, 1.15), (-0.7, 1.25), (0, 1.25)], u0, u1, MARBLE)
        k.box(((u0 + u1) / 2, -0.72, 1.2), (u1 - u0, 0.06, 0.08), GOLD)
        for i in range(int((u1 - u0) / 2.4)):   # recessed plinth panels
            c = u0 + 1.2 + i * 2.4
            k.box((c, -0.62, 0.7), (1.8, 0.04, 0.55), SHADE)
        # string course between the floors
        prism(k, [(0, F1 - 0.35), (-0.45, F1 - 0.25), (-0.5, F1), (-0.45, F1 + 0.15), (0, F1 + 0.2)], u0, u1, MARBLE)
        k.box(((u0 + u1) / 2, -0.51, F1 - 0.05), (u1 - u0, 0.04, 0.08), GOLD)
        # chajja: deep sloped eave under the roof line, gold drip edge, frieze band above
        prism(k, [(0, ROOF - 1.35), (-1.5, ROOF - 0.75), (-1.5, ROOF - 0.6), (0, ROOF - 0.45)], u0, u1, MARBLE)
        k.box(((u0 + u1) / 2, -1.52, ROOF - 0.7), (u1 - u0, 0.06, 0.12), GOLD)
        k.box(((u0 + u1) / 2, -0.2, ROOF + 0.25), (u1 - u0, 0.4, 0.5), MARBLE)
        k.box(((u0 + u1) / 2, -0.42, ROOF + 0.25), (u1 - u0, 0.05, 0.14), GOLD)
    for u in pil:
        k.box((u, -0.35, 1.55), (1.3, 0.7, 0.6), MARBLE)                     # base
        k.box((u, -0.25, (1.85 + ROOF - 1.6) / 2), (0.85, 0.5, ROOF - 1.6 - 1.85), MARBLE)   # shaft
        for z in (4.2, 10.6):
            k.box((u, -0.51, z), (0.6, 0.04, 0.6), GOLD)                    # gold rosettes
        k.box((u, -0.4, ROOF - 1.45), (1.15, 0.8, 0.3), MARBLE)            # capital
        k.box((u, -0.81, ROOF - 1.45), (1.15, 0.03, 0.1), GOLD)
        k.box((u, -0.9, ROOF - 1.05), (0.45, 1.0, 0.45), SHADE)            # eave bracket
    for u in bays:
        if not ground:   # back: faces the estate wall 1.45 m away, nobody sees its ground floor
            pass
        else:
          # ground floor: arcade frame (raised pointed arch on two colonnettes) round the window
          inner = [(x + u, z + 1.55) for x, z in arch(3.3, 2.4, 6)]
          outer = rect_like([(x, z) for x, z in arch(3.3, 2.4, 6)], 4.3, 5.3, 0.0, 2.2)
          k.ring([(x + u, z + 1.4) for x, z in outer], inner, -0.42, -0.08, MARBLE)
          k.ring([(x * 1.04 + u, z * 1.02 + 1.52) for x, z in arch(3.3, 2.4, 6)], inner, -0.47, -0.4, GOLD)
          k.slab(inner, -0.1, -0.08, SHADE)
          for sx in (-1, 1):
              k.box((u + sx * 1.75, -0.32, 1.55 + 1.2), (0.3, 0.3, 2.4), MARBLE)
        # first floor: jharokha balcony (slab, brackets, pierced jali rail) under the window
        if grand and abs(u) < grand[0] / 2 + 1.8:
            continue
        z0 = F1 + 2.6 - 1.45
        k.box((u, -0.75, z0 - 0.1), (3.6, 1.5, 0.22), MARBLE)
        for sx in (-1, 1):
            prism_k = Kit()
            prism(prism_k, [(0, -0.9), (-1.2, -0.05), (-1.2, 0.0), (0, 0.0)], -0.15, 0.15, SHADE)
            put(k, prism_k, Matrix.Translation((u + sx * 1.3, 0, z0 - 0.21)))
        jali(k, u - 1.75, u + 1.75, z0 + 0.01, z0 + 0.8, -1.47, -1.37, s=0.5)
        k.box((u, -1.42, z0 + 0.85), (3.7, 0.2, 0.1), GOLD)
        for sx in (-1, 1):
            jc = Kit()
            jali(jc, -1.42, -0.1, z0 + 0.01, z0 + 0.8, -0.05, 0.05, s=0.5)
            put(k, jc, Matrix.Translation((u + sx * 1.75, 0, 0)) @ Matrix.Rotation(-math.pi / 2, 4, "Z"))
            k.box((u + sx * 1.75, -1.42, z0 + 0.5), (0.18, 0.18, 1.0), MARBLE)
    if grand:
        grand_jharokha(k, *grand)
    return k


def half_dome(R=5.5, H=6.8, D=4.3, spring=11.0, na=16, nt=6):
    """Iwan semi-dome hollowed into the portico arch: rim on the arch face (y=0), gores curving back
    (+Y) to an apex D deep; alternating marble / shade gores, gold rim. Open underneath, so the
    portico's glass fan light below still shows (and glows at night)."""
    k = Kit()
    bm = k.bm
    rows = []
    for j in range(nt + 1):
        t = (math.pi / 2) * j / nt
        rows.append([bm.verts.new((R * math.cos(math.pi * i / na) * math.cos(t), D * math.sin(t),
                                   spring + H * math.sin(math.pi * i / na) * math.cos(t))) for i in range(na + 1)])
    for j in range(nt):
        for i in range(na):
            f = bm.faces.new([rows[j][i], rows[j + 1][i], rows[j + 1][i + 1], rows[j][i + 1]])
            f.material_index = M.MATS.index(MARBLE if i % 2 == 0 else SHADE)
    inner = [(R * math.cos(math.pi * i / na), spring + H * math.sin(math.pi * i / na)) for i in range(na + 1)]
    outer = [(x * 1.08, spring + (z - spring) * 1.06) for x, z in inner]
    for i in range(na):   # gold rim: curved strip on the arch face, 0.3 m proud
        a, b, c, d = inner[i], inner[i + 1], outer[i + 1], outer[i]
        vs = [bm.verts.new((x, y, z)) for y in (-0.3, 0.0) for x, z in (a, b, c, d)]
        quads = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
        k._tag([bm.faces.new([vs[q] for q in f]) for f in quads], GOLD)
    return k


def back_crest():
    """Back roofline crest (balances the portico from the air): flattened ogee screen with a blind
    niche + 3D jali, gold rims, two slim minarets, kalash finial. Back face frame, front = -Y."""
    k = Kit()
    W = 14.0
    out = [(x, ROOF + 1.2 + z * 0.42) for x, z in arch(W, 3.0, 10, 0.12)]
    k.slab(out, -0.1, 0.5, MARBLE)
    k.ring([(x * 1.015, ROOF + 1.2 + (z - ROOF - 1.2) * 1.03) for x, z in out], out, -0.2, -0.05, GOLD)
    niche = [(x, ROOF + 1.6 + z * 0.6) for x, z in arch(4.4, 2.4, 8, 0.2)]
    k.slab(niche, -0.16, -0.1, SHADE)
    k.ring([(x * 1.08, ROOF + 1.6 + (z - ROOF - 1.6) * 1.05) for x, z in niche], niche, -0.26, -0.1, GOLD)
    jali(k, -1.6, 1.6, ROOF + 1.8, ROOF + 3.0, -0.3, -0.18, s=0.38)
    for sx in (-1, 1):
        k.box((sx * 4.6, -0.2, ROOF + 2.9), (1.2, 0.1, 1.2), LAPIS)
        k.box((sx * 4.6, -0.27, ROOF + 2.9), (0.6, 0.06, 0.6), GOLD)
        x = sx * (W / 2 + 0.3)
        k.lathe([(0.55, 0), (0.45, 0.4), (0.4, 5.2)], MARBLE, (x, 0.2, ROOF + 1.2), 10)
        k.lathe([(0.6, 5.2), (0.65, 5.4), (0.4, 5.5)], GOLD, (x, 0.2, ROOF + 1.2), 10)
        k.lathe(M.onion(0.5, 1.3), GOLD, (x, 0.2, ROOF + 6.7), 12)
    M.finial(k, ROOF + 1.2 + arch_top(W) * 0.42 - 0.1, 0.7, 2.6)
    return k


def arch_top(w):
    return 3.0 + M.arch_h(w, 0.12)


def roof_deck():
    """Roof: lapis + gold sun inlay round the dome, gold border inlay, marble jali balustrade ring
    (4 openings) round the dome terrace. Inlays are 4 cm proud (walkable, no blink)."""
    k = Kit()
    z = ROOF + 0.02
    k.lathe([(12.4, z - 0.02), (12.4, z + 0.02), (11.2, z + 0.02), (11.2, z - 0.02)], LAPIS, segs=32, smooth=False)
    for r in (11.1, 12.5):
        k.lathe([(r + 0.12, z - 0.02), (r + 0.12, z + 0.03), (r - 0.12, z + 0.03), (r - 0.12, z - 0.02)], GOLD, segs=32, smooth=False)
    for i in range(16):   # sun rays + gold stars on the lapis band
        a = 2 * math.pi * (i + 0.5) / 16
        k.box((13.4 * math.cos(a), 13.4 * math.sin(a), z), (1.6, 0.22, 0.05), GOLD, a)
        k.box((11.8 * math.cos(a), 11.8 * math.sin(a), z + 0.01), (0.4, 0.4, 0.05), GOLD, a + math.pi / 4)
    e = 1.6   # border inlay 1.6 m in from the outer wall faces
    for sy in (-1, 1):
        k.box((0, sy * (ZF + FACE - e), z), (2 * (X1 + FACE - e), 0.25, 0.05), GOLD)
    for sx in (-1, 1):
        k.box((sx * (X1 + FACE - e), 0, z), (0.25, 2 * (ZF + FACE - e), 0.05), GOLD)
    col = Kit()   # collision-only boxes, exported as niwas_jali-colonly
    r, n = 14.6, 16
    seg = 2 * r * math.tan(math.pi / n)
    for i in range(n):
        if i % 4 == 0:     # openings N / E / S / W
            continue
        a = 2 * math.pi * i / n
        j = Kit()
        jali(j, -seg / 2 + 0.15, seg / 2 - 0.15, ROOF, ROOF + 0.95, -0.07, 0.07, lat=MARBLE, s=0.5)
        j.box((0, 0, ROOF + 1.0), (seg, 0.3, 0.1), GOLD)
        put(k, j, at(r * math.cos(a), r * math.sin(a), 0, a + math.pi / 2))
        col.box((r * math.cos(a), r * math.sin(a), ROOF + 0.55), (seg, 0.3, 1.1), MARBLE, a + math.pi / 2)
    for i in range(n):     # posts with gold kalash at every corner of the ring
        a = 2 * math.pi * (i + 0.5) / n
        rr = r / math.cos(math.pi / n)
        k.box((rr * math.cos(a), rr * math.sin(a), ROOF + 0.6), (0.34, 0.34, 1.2), MARBLE, a)
        k.lathe([(0.14, 0), (0.2, 0.18), (0.08, 0.32), (0.0, 0.6)], GOLD, (rr * math.cos(a), rr * math.sin(a), ROOF + 1.2), 8)
    return k, col


def build():
    h = Kit()
    win = M.window()
    pil_x = [-38.0 + i * 5.43 for i in range(15)]
    bay_x = [-38.0 + i * 5.43 + 2.7 for i in range(14)]
    side_u = [-13.5, -4.5, 4.5, 13.5]
    side_bays = [-9.0, 0.0, 9.0]
    faces = [   # (frame, length, pilasters, bays, centre gap)
        (at(0, -(ZF + FACE), 0), 2 * X1, [x for x in pil_x if abs(x) > 10.6], [x for x in bay_x if abs(x) > 10.8], 9.2),
        (at(0, ZF + FACE, 0, math.pi), 2 * X1, pil_x, bay_x, 0.0, (10.6, 1.3), False),   # back: 1.45 m to the estate wall
        (at(X1 + FACE, 0, 0, math.pi / 2), 2 * ZF, side_u, side_bays, 0.0, (5.6, 1.8)),
        (at(-(X1 + FACE), 0, 0, -math.pi / 2), 2 * ZF, side_u, side_bays, 0.0, (5.6, 1.8)),
    ]
    for frame, L, pil, bays, gap, *opt in faces:
        ground = opt[1] if len(opt) > 1 else True
        put(h, face(L, pil, bays, gap, opt[0] if opt else None, ground), frame)
        for u in bays:   # the W1 arched window bays, pushed out onto the skin
            for wz in ((3.0, F1 + 2.6) if ground else (F1 + 2.6,)):
                put(h, win, frame @ at(u, -0.08, wz))
    put(h, M.portico(), at(0, -ZF, 0))
    put(h, half_dome(), at(0, -ZF - 4.6, 0))   # portico front face is 5 m out from the wall
    put(h, M.dome(), at(0, 0, ROOF))
    t = M.tower()
    M.tower_slits(t)
    for cx in (-X1, X1):
        for cy in (-ZF, ZF):
            put(h, t, at(cx, cy, 0))
    ch = M.chhatri()
    for x in (-28.0, -16.0, 16.0, 28.0):
        put(h, ch, at(x, -(ZF - 1.6), ROOF + 1.2))
        put(h, ch, at(x, ZF - 1.6, ROOF + 1.2, math.pi))
    for sx in (-1, 1):
        for dz in (-9.0, 9.0):
            put(h, ch, at(sx * 13.0, -dz, ROOF))
    kg = M.kangura()
    for i in range(18):
        x = -34.0 + i * 4.0
        if abs(x) > 11.0:
            put(h, kg, at(x, -ZF, ROOF + 1.2))
        if abs(x) > 9.0:   # back crest sits in the middle
            put(h, kg, at(x, ZF, ROOF + 1.2, math.pi))
    for sx in (-1, 1):
        for i in range(6):
            put(h, kg, at(sx * X1, -(-ZF + 7.0 + i * 4.0), ROOF + 1.2, sx * math.pi / 2))
    put(h, back_crest(), at(0, ZF + FACE, 0, math.pi))
    deck, col = roof_deck()
    put(h, deck, Matrix())
    return h, col


if __name__ == "__main__":
    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    house, col = build()
    ob = house.finish("niwas")
    co = col.finish("niwas_jali-colonly")   # Godot import hint: StaticBody, collision only (dome balustrade)
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    co.select_set(True)
    path = os.path.abspath(os.path.join(M.OUT, "niwas.glb"))
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_apply=True)
    print(f"[niwas] {tris} tris -> {path}")
    # shadow proxy (G8 perf): same origin, decimated silhouette, no materials -> palace.gd casts SHADOWS_ONLY with it
    bpy.ops.object.select_all(action="DESELECT")
    sh = ob.copy()
    sh.data = ob.data.copy()
    sh.name = "niwas_shadow"
    bpy.context.scene.collection.objects.link(sh)
    sh.data.materials.clear()
    dec = sh.modifiers.new("dec", "DECIMATE")
    dec.ratio = 12000 / max(1, tris)
    bpy.context.view_layer.objects.active = sh
    bpy.ops.object.modifier_apply(modifier="dec")
    sh.select_set(True)
    sp = os.path.abspath(os.path.join(M.OUT, "niwas_shadow.glb"))
    bpy.ops.export_scene.gltf(filepath=sp, use_selection=True, export_format="GLB", export_apply=True, export_materials="NONE")
    print(f"[niwas] shadow proxy {sum(len(p.vertices) - 2 for p in sh.data.polygons)} tris -> {sp}")
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--render" in argv:   # quick look: 3/4 front, Workbench
        sc = bpy.context.scene
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        sc.collection.objects.link(cam)
        cam.location = (70, -105, 22)
        cam.rotation_euler = (math.radians(82), 0, math.radians(34))
        cam.data.lens = 30
        sc.camera = cam
        for m in M.MATS:   # Workbench shows viewport colours, not node colours
            b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            m.diffuse_color = b.inputs["Base Color"].default_value
        sc.render.engine = "BLENDER_WORKBENCH"
        sc.display.shading.light = "STUDIO"
        sc.display.shading.color_type = "MATERIAL"
        sc.display.shading.show_shadows = True
        sc.display.shading.show_cavity = True
        sc.render.resolution_x, sc.render.resolution_y = 1280, 720
        sc.render.filepath = os.path.abspath(argv[argv.index("--render") + 1])
        bpy.ops.render.render(write_still=True)
        print("[niwas] render ->", sc.render.filepath)
