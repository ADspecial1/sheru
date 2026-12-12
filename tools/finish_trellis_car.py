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
TRIS = 15000
# game length (car.gd KINDS len) + facing override (+1 auto, or force 0 / 180 degrees)
LEN = {"racer": 4.8, "bijli": 4.6, "hyper": 4.5, "rajav12": 4.8, "sherx": 4.7, "toofansv": 4.9, "vajra": 4.75,
       "sonesher": 4.8, "bhoot": 5.0, "barfani": 4.2,
       # G17 BHALU MOTORS (art/cars_input/bhalu/)
       "brute": 4.6, "kabaadi": 5.1, "laalpatti": 5.0, "safari": 4.9, "shahadraja": 4.8, "jungleking": 6.0,
       "jamun": 4.8, "aagbaaz": 5.0, "sonabhalu": 4.9, "harimirch": 4.8}
AXIS = {"bhoot": "y"}   # kind -> raw length axis when the auto guess fails (jet: wingspan ≈ length)
FLIP = {}   # kind -> True to turn 180° if the auto front/back guess is wrong (bhoot: auto is right)
# The low/outer vertex span around each wheel includes the arch + mudguards, so the tyre is smaller than it:
# measured on ortho side views (sherx 0.37 vs 0.52, barfani 0.47 vs 0.66) → ~0.72. Per-kind knob below.
# Tyre radius (m) per car, read off side renders with 0.30-0.50 m circles (tools: see docs/PLAN.md log)
TYRE_R = {"hyper": 0.34, "racer": 0.39, "rajav12": 0.37, "sherx": 0.35, "bijli": 0.37, "vajra": 0.38,
          "toofansv": 0.37, "sonesher": 0.35, "barfani": 0.43,
          "brute": 0.42, "kabaadi": 0.38, "laalpatti": 0.36, "safari": 0.44, "shahadraja": 0.36, "jungleking": 0.48,
          "jamun": 0.36, "aagbaaz": 0.40, "sonabhalu": 0.47, "harimirch": 0.36}
TYRE_W = {"racer": 0.36, "barfani": 0.42, "brute": 0.36, "safari": 0.40, "jungleking": 0.42, "sonabhalu": 0.42, "aagbaaz": 0.40}   # tread width, default 0.30
NO_WHEELS = {"bhoot"}   # jet car: wheels sit in pods, it hovers on nitro
# rim colour, emissive glow (neon cars)
RIM = {"bijli": ((0.35, 1.0, 0.2), True), "vajra": ((0.85, 0.4, 1.0), True), "sonesher": ((1.0, 0.55, 0.15), True),
       "sherx": ((1.0, 0.78, 0.25), False), "toofansv": ((0.85, 0.08, 0.08), False), "hyper": ((1.0, 0.85, 0.2), True),
       "rajav12": ((0.8, 0.82, 0.86), False), "racer": ((0.45, 0.42, 0.4), False), "barfani": ((0.3, 0.3, 0.32), False),
       "brute": ((0.35, 0.3, 0.27), False), "kabaadi": ((0.4, 0.33, 0.28), False), "laalpatti": ((0.8, 0.82, 0.86), False),
       "safari": ((1.0, 0.78, 0.25), False), "shahadraja": ((1.0, 0.78, 0.25), False), "jungleking": ((0.2, 0.2, 0.22), False),
       "jamun": ((0.2, 0.95, 0.9), True), "aagbaaz": ((1.0, 0.78, 0.25), False), "sonabhalu": ((1.0, 0.78, 0.25), False),
       "harimirch": ((0.55, 1.0, 0.2), True)}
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
            _mat("RimDark", (0.07, 0.07, 0.08), 0.6, 0.45)]


def _disc(bm, r, depth, x, mi, segs=32):
    """cylinder along X centred at x (local)"""
    g = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=r, depth=depth,
                              matrix=Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
    fs = {f for v in g["verts"] for f in v.link_faces}
    for f in fs:
        f.material_index = mi
    return g


def _wheel_obj(name, at, sides, r, tw, mats, xc=0.0):
    """tyre (bevelled tread) + dark dish + rim lip + 5 spokes + hub on the outer face; sides = +1/-1 outward"""
    bm = bmesh.new()
    for sd in sides:
        x0 = sd * xc
        g = _disc(bm, r, tw, x0, 0, 36)
        rims = [e for e in {e for v in g["verts"] for e in v.link_edges} if len(e.link_faces) == 2 and
                abs(abs(e.verts[0].co.x - x0) - tw / 2) < 1e-4 and abs(abs(e.verts[1].co.x - x0) - tw / 2) < 1e-4
                and (e.verts[0].co - Vector((x0, 0, 0))).length > r * 0.9]
        bmesh.ops.bevel(bm, geom=rims, offset=min(0.045, tw * 0.15), segments=2, affect="EDGES")
        face = x0 + sd * tw / 2
        _disc(bm, r * 0.72, 0.02, face + sd * 0.003, 1)        # rim lip
        _disc(bm, r * 0.64, 0.02, face + sd * 0.008, 2)        # dark dish
        for i in range(5):                                      # spokes
            a = i * 2 * math.pi / 5
            sp = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((face + sd * 0.016, 0, 0))
                                       @ Matrix.Rotation(a, 4, "X") @ Matrix.Translation((0, 0, r * 0.32))
                                       @ Matrix.Diagonal((0.02, r * 0.16, r * 0.64, 1)))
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
    # decimate
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    if tris > TRIS:
        dm = car.modifiers.new("dec", "DECIMATE")
        dm.ratio = TRIS / tris
        bpy.ops.object.modifier_apply(modifier="dec")
    # material: rename, 1024 texture
    for m in me.materials:
        m.name = "Body"
        if m.use_nodes:
            for n in m.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image and max(n.image.size) > 1024:
                    n.image.scale(1024, 1024)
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
    for sign, wy, xo in axles:
        xc = xo - tw / 2
        if sign > 0:
            _wheel_obj("WheelFL", Vector((xc, wy, r)), [1], r, tw, mats)
            _wheel_obj("WheelFR", Vector((-xc, wy, r)), [-1], r, tw, mats)
        else:   # game spins the back pair as one node
            _wheel_obj("WheelsBack", Vector((0, wy, r)), [1, -1], r, tw, mats, xc)
    parts = {"axles": axles, "removed": len(dead)}
    car.name = "Body"
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, kind + ".glb"), use_selection=True,
                              export_image_format="JPEG", export_jpeg_quality=88)
    print("FINISHED", kind, "turned" if turn else "kept", "wheels", parts, "r", r,
          "tris", sum(len(p.vertices) - 2 for p in me.polygons), "W", round(W, 2), "H", round(H, 2))


for k in sys.argv[sys.argv.index("--") + 1:]:
    finish(k)
