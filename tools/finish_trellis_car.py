# Raw TRELLIS car (art/cars_trellis/<kind>.glb) → game car (assets/world/cars/<kind>.glb):
# face +Y (front), scale to the game length, ground it, decimate for the phone, cut out the wheels as
# WheelFL / WheelFR / WheelsBack (the game spins them), 1024 px texture. Material is "Body" (not "Paint":
# the texture carries the owner's livery, so the paint shop stays off for these cars).
#   /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/finish_trellis_car.py -- <kind> [<kind> ...]
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art/cars_trellis")
OUT = os.path.join(ROOT, "assets/world/cars")
TRIS = 24000   # body only; Godot makes the far LODs itself
# game length (car.gd KINDS len) + facing override (+1 auto, or force 0 / 180 degrees)
LEN = {"racer": 4.8, "bijli": 4.6, "hyper": 4.5, "rajav12": 4.8, "sherx": 4.7, "toofansv": 4.9, "vajra": 4.75,
       "sonesher": 4.8, "bhoot": 5.0, "barfani": 4.2,
       # G17 BHALU MOTORS (art/cars_input/bhalu/)
       "brute": 4.6, "kabaadi": 5.1, "laalpatti": 5.0, "safari": 4.9, "shahadraja": 4.8, "jungleking": 6.0,
       "jamun": 4.8, "aagbaaz": 5.0, "sonabhalu": 4.9, "harimirch": 4.8,
       # G17b SAANP MOTORS (art/cars_input/saanp/)
       "purananaag": 4.6, "kaantakobra": 5.4, "malaimamba": 5.2, "rajnaag": 5.6, "haradhaman": 5.0, "safedsaanp": 5.6,
       "agninaag": 4.2, "peetalphan": 4.5, "kaalakarait": 5.0, "sonenaag": 6.2}
AXIS = {"bhoot": "y"}   # kind -> raw length axis when the auto guess fails (jet: wingspan ≈ length)
FLIP = {"aagbaaz": True, "kabaadi": True, "agninaag": True, "peetalphan": True, "safedsaanp": True}   # G17: blower ended up at the back (oversight side check); kind -> True to turn 180° if the auto front/back guess is wrong (bhoot: auto is right)
# The low/outer vertex span around each wheel includes the arch + mudguards, so the tyre is smaller than it:
# measured on ortho side views (sherx 0.37 vs 0.52, barfani 0.47 vs 0.66) → ~0.72. Per-kind knob below.
# Tyre radius (m) per car, read off side renders with 0.30-0.50 m circles (tools: see docs/PLAN.md log)
TYRE_R = {"hyper": 0.34, "racer": 0.39, "rajav12": 0.37, "sherx": 0.35, "bijli": 0.37, "vajra": 0.38,
          "toofansv": 0.37, "sonesher": 0.35, "barfani": 0.43,
          "brute": 0.42, "kabaadi": 0.38, "laalpatti": 0.36, "safari": 0.44, "shahadraja": 0.36, "jungleking": 0.48,
          "jamun": 0.36, "aagbaaz": 0.40, "sonabhalu": 0.47, "harimirch": 0.36,
          "purananaag": 0.38, "kaantakobra": 0.46, "malaimamba": 0.37, "rajnaag": 0.40, "haradhaman": 0.42, "safedsaanp": 0.36,
          "agninaag": 0.33, "peetalphan": 0.40, "kaalakarait": 0.36, "sonenaag": 0.58}
TYRE_W = {"racer": 0.36, "barfani": 0.42, "brute": 0.36, "safari": 0.40, "jungleking": 0.42, "sonabhalu": 0.42, "aagbaaz": 0.40}   # tread width, default 0.30
NO_WHEELS = {"bhoot"}
# G17 owner: "real cars and tyres perfectly". Tyre style per car: offroad = chunky tread blocks + 8-spoke steel,
# whitewall = white sidewall ring, wire = 24 thin spokes, sport (default) = 5 spokes.
STYLE = {"brute": "offroad", "safari": "offroad", "jungleking": "offroad", "sonabhalu": "offroad", "kabaadi": "offroad",
         "kaantakobra": "offroad", "sonenaag": "offroad", "purananaag": "wire", "peetalphan": "wire",
         "malaimamba": "whitewall", "rajnaag": "wire_ww", "haradhaman": "wire_ww", "safedsaanp": "wire_ww"}
FAT_REAR = {"aagbaaz": (1.12, 1.6), "agninaag": (1.3, 1.9)}   # drag car: rear tyre radius x, width x
SIX_WHEEL = {"jungleking"}
# real-make look-alike grilles/badges: repaint the front-facing grille band (z lo..hi m, half width as a share of W)
# in the texture with our own dark vertical slats (removes badges/lettering)
GRILLE_PAINT = {"brute": (0.6, 1.15, 0.2), "safari": (0.6, 1.2, 0.2)}            # 6x6: two rear axles (WheelsBack + WheelsMid, both spin)   # jet car: wheels sit in pods, it hovers on nitro
# rim colour, emissive glow (neon cars)
RIM = {"bijli": ((0.35, 1.0, 0.2), True), "vajra": ((0.85, 0.4, 1.0), True), "sonesher": ((1.0, 0.55, 0.15), True),
       "sherx": ((1.0, 0.78, 0.25), False), "toofansv": ((0.85, 0.08, 0.08), False), "hyper": ((1.0, 0.85, 0.2), True),
       "rajav12": ((0.8, 0.82, 0.86), False), "racer": ((0.45, 0.42, 0.4), False), "barfani": ((0.3, 0.3, 0.32), False),
       "brute": ((0.35, 0.3, 0.27), False), "kabaadi": ((0.4, 0.33, 0.28), False), "laalpatti": ((0.8, 0.82, 0.86), False),
       "safari": ((1.0, 0.78, 0.25), False), "shahadraja": ((1.0, 0.78, 0.25), False), "jungleking": ((0.2, 0.2, 0.22), False),
       "jamun": ((0.2, 0.95, 0.9), True), "aagbaaz": ((1.0, 0.78, 0.25), False), "sonabhalu": ((1.0, 0.78, 0.25), False),
       "harimirch": ((0.55, 1.0, 0.2), True),
       "purananaag": ((0.4, 0.3, 0.24), False), "kaantakobra": ((0.35, 0.28, 0.22), False), "malaimamba": ((0.85, 0.86, 0.9), False),
       "rajnaag": ((0.85, 0.86, 0.9), False), "haradhaman": ((0.95, 0.72, 0.3), False), "safedsaanp": ((0.85, 0.86, 0.9), False),
       "agninaag": ((0.85, 0.86, 0.9), False), "peetalphan": ((0.95, 0.72, 0.3), False), "kaalakarait": ((0.2, 0.9, 1.0), True),
       "sonenaag": ((1.0, 0.78, 0.25), False)}
CLIP_HALF_W = {"racer": 1.15}   # kind -> cut away faces further out than this (m): TRELLIS ghost side panels   # kind -> own ratio if a car's wheels still catch body panels (or lose tyre)


def _mat(name, col, metal, rough, glow=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.diffuse_color = (*col, 1)   # viewport / preview colour
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if glow:
        b.inputs["Emission Color"].default_value = (*col, 1)
        b.inputs["Emission Strength"].default_value = 2.0
    return m


def _wheel_mats(kind):
    col, glow = RIM.get(kind, ((0.75, 0.75, 0.78), False))
    return [_mat("Tyre", (0.035, 0.035, 0.04), 0.0, 0.85), _mat("Rim", col, 0.85, 0.3, glow),
            _mat("RimDark", (0.07, 0.07, 0.08), 0.6, 0.45), _mat("Wall", (0.92, 0.9, 0.85), 0.0, 0.6)]


def _disc(bm, r, depth, x, mi, segs=32):
    """cylinder along X centred at x (local)"""
    g = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=r, depth=depth,
                              matrix=Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
    fs = {f for v in g["verts"] for f in v.link_faces}
    for f in fs:
        f.material_index = mi
    return g


def _wheel_obj(name, at, sides, r, tw, mats, xc=0.0, style="sport"):
    """tyre (bevelled tread) + dark dish + rim lip + spokes + hub on the outer face; sides = +1/-1 outward"""
    bm = bmesh.new()
    for sd in sides:
        x0 = sd * xc
        g = _disc(bm, r, tw, x0, 0, 36)
        rims = [e for e in {e for v in g["verts"] for e in v.link_edges} if len(e.link_faces) == 2 and
                abs(abs(e.verts[0].co.x - x0) - tw / 2) < 1e-4 and abs(abs(e.verts[1].co.x - x0) - tw / 2) < 1e-4
                and (e.verts[0].co - Vector((x0, 0, 0))).length > r * 0.9]
        bmesh.ops.bevel(bm, geom=rims, offset=min(0.045, tw * 0.15), segments=2, affect="EDGES")
        face = x0 + sd * tw / 2
        if style in ("whitewall", "wire_ww"):
            _disc(bm, r * 0.9, 0.012, face + sd * 0.001, 3, 36)   # white sidewall ring
        if style == "offroad":   # tread blocks, staggered, proud of the tyre
            for i in range(32):   # fine staggered lugs (big ones read as gear teeth)
                a = i * 2 * math.pi / 32
                for half in (-1, 1):
                    tb = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((x0 + half * tw * (0.2 if i % 2 else 0.3), 0, 0))
                                               @ Matrix.Rotation(a + half * 0.05, 4, "X") @ Matrix.Translation((0, 0, r + 0.006))
                                               @ Matrix.Diagonal((tw * 0.34, r * 0.09, 0.022, 1)))
                    for v in tb["verts"]:
                        for f in v.link_faces:
                            f.material_index = 0
        rl = 0.6 if style == "offroad" else 0.72                # off-road: tall sidewall, smaller rim
        _disc(bm, r * rl, 0.02, face + sd * 0.003, 1)          # rim lip
        _disc(bm, r * (rl - 0.08), 0.02, face + sd * 0.008, 2)  # dark dish
        n_sp, sp_w = {"offroad": (8, 0.09), "wire": (24, 0.025), "wire_ww": (24, 0.025)}.get(style, (5, 0.16))
        for i in range(n_sp):                                   # spokes
            a = i * 2 * math.pi / n_sp + (0.13 if style.startswith("wire") and i % 2 else 0.0)
            sp = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((face + sd * 0.016, 0, 0))
                                       @ Matrix.Rotation(a, 4, "X") @ Matrix.Translation((0, 0, r * (rl - 0.08) / 2))
                                       @ Matrix.Diagonal((0.02, r * sp_w, r * (rl - 0.08), 1)))
            for v in sp["verts"]:
                for f in v.link_faces:
                    f.material_index = 1
        _disc(bm, r * 0.15, 0.04, face + sd * 0.02, 1, 16)    # hub
    wm = bpy.data.meshes.new(name)
    bm.to_mesh(wm)
    bm.free()
    for m in mats:
        wm.materials.append(m)
    for p in wm.polygons:   # round tread, flat faces
        p.use_smooth = abs(p.normal.x) < 0.5
    wo = bpy.data.objects.new(name, wm)
    bpy.context.scene.collection.objects.link(wo)
    wo.location = at


def _paint_grille(me, L, band):
    import numpy as np
    lo, hi, hw = band
    W = max(v.co.x for v in me.vertices) - min(v.co.x for v in me.vertices)
    img = next((n.image for m in me.materials if m and m.use_nodes for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None)
    if img is None:
        return
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    uv = me.uv_layers.active.data
    n = 0
    for p in me.polygons:
        c = p.center
        if p.normal.y > 0.55 and c.y > L * 0.38 and lo < c.z < hi and abs(c.x) < W * hw:
            pts = [uv[li].uv for li in p.loop_indices]
            x0, x1 = int(min(q.x for q in pts) * w), int(max(q.x for q in pts) * w) + 1
            y0, y1 = int(min(q.y for q in pts) * h), int(max(q.y for q in pts) * h) + 1
            for yy in range(max(0, y0), min(h, y1)):
                for xx in range(max(0, x0), min(w, x1)):
                    slat = 0.05 if (xx // 3) % 2 else 0.12   # our own vertical-slat grille
                    px[yy, xx, :3] = slat
            n += 1
    img.pixels[:] = px.ravel()
    img.update()
    print("grille faces painted", n)


def _flatten(me, turns=25, keep=0.3, cap=0.018):
    """Edge-preserving smoothing: dents go, creases stay. Face normals are averaged only with neighbours that
    point almost the same way, then the vertices move onto those planes (never more than cap metres)."""
    import numpy as np
    n = len(me.vertices)
    co = np.empty(n * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    tri = np.empty(len(me.polygons) * 3, int); me.polygons.foreach_get("vertices", tri); tri = tri.reshape(-1, 3)
    e = np.sort(np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), axis=1)
    key = e[:, 0] * n + e[:, 1]
    order = np.argsort(key, kind="stable"); f = np.tile(np.arange(len(tri)), 3)[order]; k = key[order]
    same = np.nonzero(k[1:] == k[:-1])[0]
    a, b = np.concatenate([f[same], f[same + 1]]), np.concatenate([f[same + 1], f[same]])
    raw = np.cross(co[tri[:, 1]] - co[tri[:, 0]], co[tri[:, 2]] - co[tri[:, 0]])
    area = np.linalg.norm(raw, axis=1) + 1e-12
    nr = raw / area[:, None]
    for _ in range(turns):
        w = area[b] * np.exp(-((nr[a] - nr[b]) ** 2).sum(1) / (2 * keep * keep))
        acc = nr * area[:, None]
        for c in range(3):
            acc[:, c] += np.bincount(a, w * nr[b, c], len(tri))
        nr = acc / (np.linalg.norm(acc, axis=1)[:, None] + 1e-12)
    pos = co.copy(); flat = tri.ravel(); cnt = np.maximum(np.bincount(flat, minlength=n), 1)
    for _ in range(turns):
        cen = pos[tri].mean(1)
        fi = np.repeat(np.arange(len(tri)), 3)
        d = ((cen[fi] - pos[flat]) * nr[fi]).sum(1)
        mv = np.stack([np.bincount(flat, d * nr[fi, c], n) for c in range(3)], 1) / cnt[:, None]
        pos += mv
        off = pos - co; ln = np.linalg.norm(off, axis=1)
        pos = co + off * np.minimum(1, cap / np.maximum(ln, 1e-9))[:, None]
    me.vertices.foreach_set("co", pos.ravel()); me.update()


def _clean_paint(img):
    """Edge-preserving colour smoothing (guided filter) + a little sharpening: no blotches, crisp lines."""
    import numpy as np
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    def box(x, r):
        for ax in (0, 1):
            p = np.concatenate([np.repeat(x.take([0], ax), r + 1, ax), x, np.repeat(x.take([-1], ax), r, ax)], ax).cumsum(ax, dtype=np.float64)
            m = x.shape[ax]
            x = ((p.take(range(2 * r + 1, m + 2 * r + 1), ax) - p.take(range(0, m), ax)) / (2 * r + 1)).astype(np.float32)
        return x
    for c in range(3):
        x = px[..., c]
        m = box(x, 4); var = box(x * x, 4) - m * m
        k = var / (var + 0.0025)
        sm = box(k, 4) * x + box(m - k * m, 4)
        px[..., c] = np.clip(sm + 0.5 * (sm - box(sm, 1)), 0, 1)
    img.pixels[:] = px.ravel(); img.update()


def _clean_body(src):
    """Raw shell → one welded, dent-free, lighter body with its own tidy UVs and the paint baked from the raw model.
    (Decimating the raw shell directly tore it open along its hundreds of UV seams.)"""
    sc = bpy.context.scene
    low = src.copy(); low.data = src.data.copy(); sc.collection.objects.link(low)
    me = low.data
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0015)
    bmesh.ops.dissolve_degenerate(bm, dist=0.0005, edges=bm.edges)
    seen = set()   # floating scraps
    for v0 in list(bm.verts):
        if v0 in seen:
            continue
        isle, stack = [], [v0]; seen.add(v0)
        while stack:
            v = stack.pop(); isle.append(v)
            for e in v.link_edges:
                o = e.other_vert(v)
                if o not in seen:
                    seen.add(o); stack.append(o)
        if len(isle) < 12:
            for v in isle:
                bm.verts.remove(v)
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=12)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    _flatten(me)
    tris = len(me.polygons)
    bpy.ops.object.select_all(action="DESELECT"); low.select_set(True); bpy.context.view_layer.objects.active = low
    if tris > TRIS:
        dm = low.modifiers.new("dec", "DECIMATE"); dm.ratio = TRIS / tris
        bpy.ops.object.modifier_apply(modifier="dec")
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    me.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.002)
    bpy.ops.object.mode_set(mode="OBJECT")
    for im in bpy.data.images:
        im.name = "raw"   # the exported picture must be called Image_0: Godot names the file after it
    img = bpy.data.images.new("Image_0", 2048, 2048)
    m = bpy.data.materials.new("Body"); m.use_nodes = True
    nt = m.node_tree; tx = nt.nodes.new("ShaderNodeTexImage"); tx.image = img; nt.nodes.active = tx
    me.materials.clear(); me.materials.append(m)
    for hm in src.data.materials:   # raw paint as pure emission
        t = hm.node_tree; ti = next(n for n in t.nodes if n.type == "TEX_IMAGE")
        em = t.nodes.new("ShaderNodeEmission"); t.links.new(ti.outputs["Color"], em.inputs["Color"])
        t.links.new(em.outputs[0], next(n for n in t.nodes if n.type == "OUTPUT_MATERIAL").inputs["Surface"])
    sc.render.engine = "CYCLES"; sc.cycles.samples = 4
    src.select_set(True); bpy.context.view_layer.objects.active = low
    bpy.ops.object.bake(type="EMIT", use_selected_to_active=True, cage_extrusion=0.03, max_ray_distance=0.09, margin=8)
    img.scale(1024, 1024)
    _clean_paint(img); img.pack()
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    nt.links.new(tx.outputs["Color"], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 0.45; b.inputs["Metallic"].default_value = 0.0
    bpy.data.objects.remove(src)
    bpy.context.view_layer.objects.active = low; low.select_set(True)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38))
    print("CLEAN", tris, "->", len(me.polygons))
    return low


# cabin glass height band (share of the car's height) for the Bhalu gang editions
GLASS = {"brute": (0.50, 0.68), "safari": (0.52, 0.74), "jungleking": (0.55, 0.80), "sonabhalu": (0.55, 0.80), "kabaadi": (0.62, 0.90),
         "laalpatti": (0.66, 0.92), "shahadraja": (0.66, 0.92), "jamun": (0.64, 0.92), "aagbaaz": (0.64, 0.92), "harimirch": (0.64, 0.92)}


# gang colour of the Bhalu edition (car.gd "wrap": true picks <kind>_gang.jpg)
GANG = {'brute': (1.0, 0.62, 0.05), 'kabaadi': (0.02, 0.02, 0.025), 'laalpatti': (0.05, 0.3, 0.1), 'shahadraja': (0.5, 0.01, 0.03), 'safari': (0.85, 0.93, 1.0), 'jamun': (0.03, 0.18, 0.75), 'jungleking': (0.62, 0.45, 0.22), 'harimirch': (0.16, 0.02, 0.28), 'sonabhalu': (0.03, 0.03, 0.035), 'aagbaaz': (1.0, 0.3, 0.02)}


def _gang_paint(car, kind):   # needs the car in game position (front +Y, on the ground)
    """Repaint in the gang's colour, pixel by pixel: glass, black trim, lamps and bright stripes keep their own paint."""
    import numpy as np
    me = car.data
    nt = me.materials[0].node_tree
    tx = next(n for n in nt.nodes if n.type == "TEX_IMAGE")
    img = tx.image
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    nt.links.new(tx.outputs["Color"], next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
    H = max(v.co.z for v in me.vertices)
    pos, nr, hit = np.zeros((h, w, 3), np.float32), np.zeros((h, w, 3), np.float32), np.zeros((h, w), bool)
    uvl, vs = me.uv_layers.active.data, me.vertices
    for f in me.polygons:   # where on the car is each texture pixel
        t = np.array([(uvl[l].uv.x * w - 0.5, uvl[l].uv.y * h - 0.5) for l in f.loop_indices])
        q = np.array([vs[v].co for v in f.vertices])
        x0, y0 = np.maximum(np.floor(t.min(0)).astype(int) - 1, 0)
        x1, y1 = np.minimum(np.ceil(t.max(0)).astype(int) + 2, (w, h))
        d = (t[1, 0] - t[0, 0]) * (t[2, 1] - t[0, 1]) - (t[2, 0] - t[0, 0]) * (t[1, 1] - t[0, 1])
        if abs(d) < 1e-9 or x1 <= x0 or y1 <= y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        b = ((gx - t[0, 0]) * (t[2, 1] - t[0, 1]) - (t[2, 0] - t[0, 0]) * (gy - t[0, 1])) / d
        c = ((t[1, 0] - t[0, 0]) * (gy - t[0, 1]) - (gx - t[0, 0]) * (t[1, 1] - t[0, 1])) / d
        tol = 0.7 / max(abs(d) ** 0.5, 1.0)
        ok = (b > -tol) & (c > -tol) & (b + c < 1 + tol)
        yy, xx = gy[ok], gx[ok]
        pos[yy, xx] = q[0] + b[ok][:, None] * (q[1] - q[0]) + c[ok][:, None] * (q[2] - q[0])
        nr[yy, xx] = f.normal
        hit[yy, xx] = True
    for _ in range(6):   # and the margin round each patch
        for ax, sh in ((0, 1), (0, -1), (1, 1), (1, -1)):
            hs = np.roll(hit, sh, ax) & ~hit
            pos[hs], nr[hs] = np.roll(pos, sh, ax)[hs], np.roll(nr, sh, ax)[hs]
            hit |= hs
    z = pos[..., 2] / H
    step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
    c = px[..., :3]
    y = c @ np.array([0.3, 0.59, 0.11], np.float32)
    sat = (c.max(-1) - c.min(-1)) / np.maximum(c.max(-1), 0.05)
    ax = np.abs(pos[..., 0])
    side = np.percentile(ax[(z > 0.3) & (z < 0.5) & (ax > 0.3)], 90)
    door = ((ax > side * 0.85) & (np.abs(pos[..., 1]) < LEN[kind] * 0.18) & (np.abs(nr[..., 0]) > 0.75)
            & (z > 0.25) & (z < GLASS[kind][0] - 0.04) & (y > 0.06))   # outer skin only: the shell has inside faces too
    body = np.median(c[door], 0)
    yb = max(float(body @ np.array([0.3, 0.59, 0.11])), 0.12)
    lo, hi = GLASS[kind]
    bs = (body.max() - body.min()) / max(body.max(), 0.05)
    # in the window band: a bright or colourful car shows which pixels are paint; on a dark, dull one leave the whole band alone
    cos = (c @ body) / np.maximum(np.linalg.norm(c, axis=-1) * np.linalg.norm(body), 1e-3)
    like = (step(0.965, 0.985, cos) * step(0.45 * yb, 0.6 * yb, y) * step(0.3, 0.5, np.abs(nr[..., 0]))) if yb > 0.5 or bs > 0.4 else 0.0
    glass = step(lo - 0.01, lo + 0.01, z) * (1 - step(hi - 0.01, hi + 0.01, z)) * (1 - step(0.88, 0.94, nr[..., 2])) * (1 - like)
    trim = 1 - step(min(0.32 * yb, 0.09), min(0.6 * yb, 0.17), y)
    accent = step(0.4, 0.55, sat) * step(0.25, 0.35, y) if bs < 0.25 else np.zeros_like(y)
    m = (1 - glass) * (1 - trim) * (1 - accent) * step(0.1, 0.13, z)
    shade = np.clip(0.4 + 0.6 * y / yb, 0.35, 1.3)[..., None]
    out = px.copy()
    out[..., :3] = np.clip(c * (1 - m[..., None]) + np.array(GANG[kind], np.float32) * shade * m[..., None], 0, 1)
    g = bpy.data.images.new("gang", w, h)
    g.pixels[:] = out.ravel(); g.update()
    g.filepath_raw = os.path.join(os.environ.get("CAR_OUT", OUT), kind + "_gang.jpg"); g.file_format = "JPEG"
    g.save(quality=93)
    print("GANG", kind, "body", body.round(2), "painted %.0f %%" % (m.mean() * 100))


def finish(kind):
    bpy.ops.wm.read_homefile(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, kind + ".glb"))
    ms = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in ms:
        o.select_set(True)
    bpy.context.view_layer.objects.active = ms[0]
    if len(ms) > 1:
        bpy.ops.object.join()
    car = bpy.context.active_object
    car.parent = None
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    me = car.data
    vs = [v.co for v in me.vertices]
    lo = Vector([min(v[i] for v in vs) for i in range(3)])
    hi = Vector([max(v[i] for v in vs) for i in range(3)])
    size = hi - lo
    # length along the longer horizontal axis → make it Y
    if AXIS.get(kind, "x" if size.x > size.y else "y") == "x":
        me.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
    vs = [v.co for v in me.vertices]
    lo = Vector([min(v[i] for v in vs) for i in range(3)])
    hi = Vector([max(v[i] for v in vs) for i in range(3)])
    c = (lo + hi) / 2
    me.transform(Matrix.Translation(Vector((-c.x, -c.y, -lo.z))))
    L0 = hi.y - lo.y
    me.transform(Matrix.Scale(LEN[kind] / L0, 4))
    # front/back: the tail end carries the wing / fins / spare (higher); the nose is low
    vs = [v.co for v in me.vertices]
    L = LEN[kind]
    front_top = max((v.z for v in vs if v.y > L * 0.3), default=0)
    back_top = max((v.z for v in vs if v.y < -L * 0.3), default=0)
    turn = front_top > back_top
    if FLIP.get(kind):
        turn = not turn
    if turn:
        me.transform(Matrix.Rotation(math.pi, 4, "Z"))
    if kind in CLIP_HALF_W:
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if abs(f.calc_center_median().x) > CLIP_HALF_W[kind]], context="FACES")
        bm.to_mesh(me)
        bm.free()
    car = _clean_body(car)
    me = car.data
    if kind in GRILLE_PAINT:
        _paint_grille(me, L, GRILLE_PAINT[kind])
    if kind in GLASS:
        _gang_paint(car, kind)
    # ---- wheels. TRELLIS fuses tyres, arches and mudguards into one shell, so cutting the wheel out of it
    # spun mudguard chunks and left thin tyre slivers. Instead: find each axle (Y from the contact patch), delete
    # the old tyre faces inside a tight cylinder, and build clean wheels (thick tyre + rim + spokes) that spin.
    vs = [v.co.copy() for v in me.vertices]
    W = max(v.x for v in vs) - min(v.x for v in vs)
    H = max(v.z for v in vs)
    r = TYRE_R.get(kind, 0.36)
    tw = TYRE_W.get(kind, 0.30)
    low = [v for v in vs if abs(v.x) > W * 0.3 and v.z < H * 0.45]
    axles = []
    for sign in (1, -1):
        grp = [v for v in low if (v.y > 0) == (sign > 0) and abs(v.y) > L * 0.12]
        if len(grp) < 20:
            continue
        ys = sorted(v.y for v in grp)
        wy = (ys[int(len(ys) * 0.05)] + ys[int(len(ys) * 0.95)]) / 2
        foot = [v.y for v in grp if v.z < 0.06 and abs(v.y - wy) < r]   # contact patch = true wheel centre in Y
        if len(foot) >= 4:
            wy = sum(foot) / len(foot)
        if sign < 0 and kind in SIX_WHEEL:   # two rear axles: split the low rear verts at the gap between them
            for wy2 in (ys[int(len(ys) * 0.2)], ys[int(len(ys) * 0.8)]):
                ft = [v.y for v in grp if v.z < 0.08 and abs(v.y - wy2) < r]
                wy2 = sum(ft) / len(ft) if len(ft) >= 4 else wy2
                ins = [v for v in vs if (v.y - wy2) ** 2 + (v.z - r) ** 2 < (r * 0.97) ** 2 and abs(v.x) > W * 0.3]
                axles.append((-2 if wy2 > wy else -1, wy2, max((abs(v.x) for v in ins), default=W / 2) + 0.01))
            continue
        inside = [v for v in vs if (v.y - wy) ** 2 + (v.z - r) ** 2 < (r * 0.97) ** 2 and abs(v.x) > W * 0.3]
        xo = max((abs(v.x) for v in inside), default=W / 2) + 0.01   # tyre outer face: nothing pokes through
        axles.append((sign, wy, xo))
    if kind in NO_WHEELS:
        axles = []
    bm = bmesh.new()
    bm.from_mesh(me)
    dead = []
    for f in bm.faces:   # old tyre/rim shell (would z-fight the new tread)
        for sign, wy, xo in axles:
            if all((v.co.y - wy) ** 2 + (v.co.z - r) ** 2 < (r * 1.03) ** 2 and abs(v.co.x) > xo - tw - 0.04
                   for v in f.verts):
                dead.append(f)
                break
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bm.to_mesh(me)
    bm.free()
    mats = _wheel_mats(kind)
    st = STYLE.get(kind, "sport")
    for sign, wy, xo in axles:
        rr, ww = (r, tw)
        if sign < 0 and kind in FAT_REAR:
            rr, ww = r * FAT_REAR[kind][0], tw * FAT_REAR[kind][1]
        xc = xo - ww / 2
        if sign > 0:
            _wheel_obj("WheelFL", Vector((xc, wy, r)), [1], r, tw, mats, 0.0, st)
            _wheel_obj("WheelFR", Vector((-xc, wy, r)), [-1], r, tw, mats, 0.0, st)
        else:   # game spins each back pair as one node (car.gd collects every "Wheel*")
            _wheel_obj("WheelsMid" if sign == -2 else "WheelsBack", Vector((0, wy, rr)), [1, -1], rr, ww, mats, xc, st)
    parts = {"axles": axles, "removed": len(dead)}
    car.name = "Body"
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(os.environ.get("CAR_OUT", OUT), kind + ".glb"), use_selection=True,
                              export_image_format="JPEG", export_jpeg_quality=93)
    print("FINISHED", kind, "turned" if turn else "kept", "wheels", parts, "r", r,
          "tris", sum(len(p.vertices) - 2 for p in me.polygons), "W", round(W, 2), "H", round(H, 2))


for k in sys.argv[sys.argv.index("--") + 1:]:
    finish(k)
