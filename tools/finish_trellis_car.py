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
       "sonesher": 4.8, "bhoot": 5.0, "barfani": 4.2}
AXIS = {"bhoot": "y"}   # kind -> raw length axis when the auto guess fails (jet: wingspan ≈ length)
FLIP = {"bhoot": True}   # kind -> True to turn 180° if the auto front/back guess is wrong
# The low/outer vertex span around each wheel includes the arch + mudguards, so the tyre is smaller than it:
# measured on ortho side views (sherx 0.37 vs 0.52, barfani 0.47 vs 0.66) → ~0.72. Per-kind knob below.
TYRE_K = 0.72
TYRE_K_KIND = {"sherx": 0.68}   # kind -> own ratio if a car's wheels still catch body panels (or lose tyre)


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
    # ---- wheels: low, outer vertices cluster into a front and a back group along Y
    vs = [v.co.copy() for v in me.vertices]
    W = max(v.x for v in vs) - min(v.x for v in vs)
    H = max(v.z for v in vs)
    low = [v for v in vs if abs(v.x) > W * 0.3 and v.z < H * 0.45]
    wheels = []
    for sign in (1, -1):
        grp = [v for v in low if (v.y > 0) == (sign > 0) and abs(v.y) > L * 0.12]
        if len(grp) < 20:
            continue
        ys = sorted(v.y for v in grp)
        y0, y1 = ys[int(len(ys) * 0.05)], ys[int(len(ys) * 0.95)]
        r = min((y1 - y0) / 2, H * 0.42) * TYRE_K_KIND.get(kind, TYRE_K)
        wy = (y0 + y1) / 2
        foot = [v.y for v in grp if v.z < 0.06 and abs(v.y - wy) < r]   # contact patch = true wheel centre in Y
        if len(foot) >= 4:
            wy = sum(foot) / len(foot)
        wheels.append((sign, wy, r))
    bm = bmesh.new()
    bm.from_mesh(me)
    parts = {"WheelFL": [], "WheelFR": [], "WheelsBack": []}
    for f in bm.faces:
        fc = f.calc_center_median()
        for sign, wy, r in wheels:
            if (fc.y - wy) ** 2 + (fc.z - r) ** 2 < (r * 1.0) ** 2 and abs(fc.x) > W / 2 - r * 0.8:
                key = "WheelsBack" if sign < 0 else ("WheelFL" if fc.x > 0 else "WheelFR")
                parts[key].append(f)
                break
    centres = {}
    for sign, wy, r in wheels:
        centres["WheelsBack" if sign < 0 else "WheelFL"] = Vector((0, wy, r))
        if sign > 0:
            centres["WheelFR"] = Vector((0, wy, r))
    for name, faces in parts.items():
        if not faces:
            continue
        nb = bmesh.new()
        vmap = {}
        for f in faces:
            nv = []
            for v in f.verts:
                if v not in vmap:
                    vmap[v] = nb.verts.new(v.co)
                nv.append(vmap[v])
            try:
                nf = nb.faces.new(nv)
                nf.material_index = f.material_index
            except ValueError:
                pass
        # copy UVs
        uv_src = bm.loops.layers.uv.active
        if uv_src:
            uv_dst = nb.loops.layers.uv.new()
            for f, nf in zip(faces, nb.faces):
                for l, nl in zip(f.loops, nf.loops):
                    nl[uv_dst].uv = l[uv_src].uv
        wm = bpy.data.meshes.new(name)
        nb.to_mesh(wm)
        nb.free()
        for m in me.materials:
            wm.materials.append(m)
        wo = bpy.data.objects.new(name, wm)
        bpy.context.scene.collection.objects.link(wo)
        cen = centres[name].copy()
        if name == "WheelFL":
            cen.x = max(v.co.x for v in wm.vertices) * 0.5 + min(v.co.x for v in wm.vertices) * 0.5
        elif name == "WheelFR":
            cen.x = max(v.co.x for v in wm.vertices) * 0.5 + min(v.co.x for v in wm.vertices) * 0.5
        wm.transform(Matrix.Translation(-cen))
        wo.location = cen
    bmesh.ops.delete(bm, geom=[f for fl in parts.values() for f in fl], context="FACES_ONLY")
    bm.to_mesh(me)
    bm.free()
    car.name = "Body"
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, kind + ".glb"), use_selection=True,
                              export_image_format="JPEG", export_jpeg_quality=88)
    print("FINISHED", kind, "turned" if turn else "kept", "wheels", [(k, len(v)) for k, v in parts.items()],
          "tris", sum(len(p.vertices) - 2 for p in me.polygons), "W", round(W, 2), "H", round(H, 2))


for k in sys.argv[sys.argv.index("--") + 1:]:
    finish(k)
