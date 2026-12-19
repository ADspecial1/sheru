"""Real animated animals (owner 2026-12-13: "make them look real") -> assets/world/animals/<kind>.glb.
Run: /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/make_animals.py [-- kind ...]

Sources: Quaternius CC0 animated animals from poly.pizza in art/world_src/animals/ (credits: assets/world/LICENSES.md).
Each kind: import -> recolour (Indian look) -> turn to face +Y (= Godot -Z, like every model here; Quaternius
faces -Y) -> scale to a real length -> clean clip names (Idle, Walk, Run, Eat, Lie, ...) -> GLB with its skeleton.
Camel = the alpaca, sandy, longer legs feel by scale, plus a hump bone-parented to the spine.
Checks printed per kind: FRONT (head bone ahead of the root), size, tris <= 4k, clips present.
"""
import bpy, bmesh, os, sys, math
from mathutils import Vector, Matrix, noise

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "art", "world_src", "animals")
OUT = os.path.join(ROOT, "assets", "world", "animals")
os.makedirs(OUT, exist_ok=True)

# kind: (source file, length m, {material prefix: rgb}, {clip: source action})
KINDS = {
    "cow": ("cow2_26zM1outCr", 2.2, {"Main_Light": (0.98, 0.96, 0.92), "Main": (0.9, 0.87, 0.8), "Muzzle": (0.72, 0.55, 0.5), "Horns": (0.85, 0.8, 0.68)},
            {"Idle": "Idle", "Idle2": "Idle_2", "Walk": "Walk", "Run": "Gallop", "Eat": "Eating", "Graze": "Idle_Headlow", "Lie": "Death"}),
    "buffalo": ("bull_a8PIIYwF7r", 2.5, {"Main_Light": (0.2, 0.2, 0.22), "Main": (0.1, 0.1, 0.11), "Muzzle": (0.16, 0.15, 0.15), "Horns": (0.25, 0.24, 0.22)},
                {"Idle": "Idle", "Idle2": "Idle_2", "Walk": "Walk", "Run": "Gallop", "Eat": "Eating", "Graze": "Idle_Headlow", "Lie": "Death"}),
    "dog": ("shiba_y4wdQpg767", 0.9, {"Main_Light": (0.92, 0.84, 0.7), "Main": (0.66, 0.45, 0.25)},
            {"Idle": "Idle", "Idle2": "Idle_2", "Walk": "Walk", "Run": "Gallop", "Eat": "Eating", "Sit": "Idle_2_HeadLow", "Lie": "Death"}),
    "goat": ("deer_T6Cs7tmMHJ", 1.05, {"Main_Light": (0.9, 0.87, 0.8), "Main": (0.36, 0.25, 0.17), "Muzzle": (0.25, 0.2, 0.18), "Horns": (0.3, 0.27, 0.24)},
             {"Idle": "Idle", "Idle2": "Idle_2", "Walk": "Walk", "Run": "Gallop", "Eat": "Eating", "Graze": "Idle_Headlow", "Lie": "Death"}),
    "donkey": ("donkey_qmX6nhnvp7", 1.7, {"Main_Light": (0.78, 0.76, 0.72), "Main": (0.48, 0.45, 0.42)},
               {"Idle": "Idle", "Idle2": "Idle_2", "Walk": "Walk", "Run": "Gallop", "Eat": "Eating", "Graze": "Idle_Headlow", "Lie": "Death"}),
    "horse": ("horse_qvTrSG9pZF", 2.3, {"Main_Light": (0.92, 0.9, 0.86), "Main": (0.42, 0.26, 0.15)},
              {"Idle": "Idle", "Idle2": "Idle_2", "Walk": "Walk", "Run": "Gallop", "Eat": "Eating", "Graze": "Idle_Headlow", "Lie": "Death"}),
    # camel: length chosen so the head stands ~2.8 m (the alpaca neck is long)
    "camel": ("alpaca_bCVFD48i2l", 1.9, {"Main_Light": (0.88, 0.76, 0.56), "Main_Dark": (0.55, 0.4, 0.25), "Main": (0.78, 0.62, 0.4), "Muzzle": (0.5, 0.38, 0.28)},
              {"Idle": "Idle", "Idle2": "Idle_2", "Walk": "Walk", "Run": "Gallop", "Eat": "Eating", "Graze": "Idle_Headlow", "Lie": "Death"}),
}


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)


# coat break-up: (patch colour, noise scale 1/m, threshold), lower-leg colour, belly colour (None = leave)
COAT = {
    "cow": (((0.42, 0.22, 0.11), 2.6, 0.10), (0.75, 0.68, 0.58), None),
    "buffalo": (((0.17, 0.15, 0.14), 3.0, 0.15), (0.26, 0.24, 0.22), None),
    "dog": (((0.36, 0.22, 0.11), 5.0, 0.14), (0.88, 0.8, 0.66), (0.9, 0.83, 0.7)),
    "goat": (((0.86, 0.82, 0.74), 4.0, 0.16), (0.14, 0.1, 0.08), (0.8, 0.75, 0.66)),
    "donkey": (((0.4, 0.37, 0.34), 3.0, 0.2), (0.72, 0.69, 0.64), (0.82, 0.8, 0.75)),
    "horse": (((0.34, 0.19, 0.1), 2.5, 0.2), (0.1, 0.07, 0.05), None),
    "camel": (((0.66, 0.5, 0.31), 2.5, 0.15), (0.6, 0.45, 0.28), None),
}


def flat_mat(name, rgb, rough=0.8, metal=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


def coat(kind, o, size=512):
    """Weld + smooth normals, then bake one hide texture: material colours + soft patches, darker lower legs, pale
    belly, fur speckle and a little shading from the normal. Ends with ONE material (one draw call)."""
    import numpy as np
    (pc, freq, thr), leg, belly = COAT[kind]
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(o.data)
    bm.free()
    me = o.data
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    while me.color_attributes:
        me.color_attributes.remove(me.color_attributes[0])
    me.uv_layers.new(name="UVMap")
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.012)
    bpy.ops.object.mode_set(mode="OBJECT")
    cols, main = [], []
    for m in me.materials:
        b = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None) if m else None
        cols.append(np.array(b.inputs["Base Color"].default_value[:3]) if b else np.array((0.5, 0.5, 0.5)))
        main.append(bool(m) and m.name.startswith("Main"))
    img = np.zeros((size, size, 3))
    hit = np.zeros((size, size), bool)
    mw, nm = o.matrix_world, o.matrix_world.to_3x3().inverted().transposed()
    P = np.array([mw @ v.co for v in me.vertices])
    N = np.array([(nm @ v.normal).normalized() for v in me.vertices])
    top = P[:, 2].max()
    me.calc_loop_triangles()
    uv = me.uv_layers[0].data
    pc, leg = np.array(pc), np.array(leg)
    sm = lambda x, a, b: min(1.0, max(0.0, (x - a) / (b - a)))
    for t in me.loop_triangles:
        q = np.array([uv[l].uv for l in t.loops]) * size
        x0, y0 = np.maximum(np.floor(q.min(0)).astype(int) - 1, 0)
        x1, y1 = np.minimum(np.ceil(q.max(0)).astype(int) + 1, size - 1)
        d = (q[1, 1] - q[2, 1]) * (q[0, 0] - q[2, 0]) + (q[2, 0] - q[1, 0]) * (q[0, 1] - q[2, 1])
        if abs(d) < 1e-9:
            continue
        mi = t.material_index
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                a = ((q[1, 1] - q[2, 1]) * (x + 0.5 - q[2, 0]) + (q[2, 0] - q[1, 0]) * (y + 0.5 - q[2, 1])) / d
                b = ((q[2, 1] - q[0, 1]) * (x + 0.5 - q[2, 0]) + (q[0, 0] - q[2, 0]) * (y + 0.5 - q[2, 1])) / d
                w = np.array((a, b, 1 - a - b))
                if w.min() < -0.08:
                    continue
                p, n = w @ P[list(t.vertices)], w @ N[list(t.vertices)]
                c = cols[mi].copy()
                if main[mi]:
                    v = Vector(p)
                    c += (pc - c) * sm(noise.fractal(v * freq, 1.0, 2.0, 3), thr - 0.03, thr + 0.03)
                    c += (leg - c) * (1 - sm(p[2], top * 0.13, top * 0.27))
                    if belly:
                        c += (np.array(belly) - c) * sm(-n[2], 0.35, 0.75) * 0.8
                    c *= 1.0 + 0.09 * noise.noise(Vector((p[0] * 90, p[1] * 28, p[2] * 90))) + 0.05 * noise.noise(v * 14)   # fur
                    c *= 0.84 + 0.16 * sm(n[2], -0.7, 0.5)
                img[y, x], hit[y, x] = c, True
    for _ in range(6):   # bleed past the island edges
        for ax, sh in ((0, 1), (0, -1), (1, 1), (1, -1)):
            r, h = np.roll(img, sh, ax), np.roll(hit, sh, ax)
            f = h & ~hit
            img[f] = r[f]
            hit |= f
    im = bpy.data.images.new(kind + "_hide", size, size)
    lin = np.clip(img, 0, 1)
    srgb = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055)
    im.pixels.foreach_set(np.dstack([srgb, np.ones((size, size))]).astype(np.float32).ravel())
    im.pack()
    m = bpy.data.materials.new(kind + "_hide")
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    tx = m.node_tree.nodes.new("ShaderNodeTexImage")
    tx.image = im
    m.node_tree.links.new(tx.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.8
    me.materials.clear()
    me.materials.append(m)
    me.polygons.foreach_set("material_index", [0] * len(me.polygons))


def attach(arm, body, bone, parts):
    """Join mesh objects into the skinned body, fully weighted to one bone."""
    for o in parts:
        o.vertex_groups.new(name=bone).add([v.index for v in o.data.vertices], 1.0, "REPLACE")
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts + [body]:
        o.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()


def blob(loc, scale, m, rot=(0, 0, 0), seg=12, ring=8):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=ring, radius=1.0, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.shade_smooth()
    o.data.materials.append(m)
    return o


def cone(a, b, r0, r1, m, seg=8):
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r0, radius2=r1, depth=d.length, location=(a + b) / 2,
                                    rotation=d.to_track_quat("Z", "Y").to_euler())
    o = bpy.context.active_object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.shade_smooth()
    o.data.materials.append(m)
    return o


def goat_head(arm, body):
    """Backswept horns and a beard on the deer rig's head bone."""
    hb = next(b for b in arm.data.bones if "head" in b.name.lower())
    g = [i.index for i in body.vertex_groups if i.name == hb.name][0]
    pts = [body.matrix_world @ v.co for v in body.data.vertices if any(x.group == g and x.weight > 0.6 for x in v.groups)]
    z1, z0 = max(p.z for p in pts), min(p.z for p in pts)
    y1, y0 = max(p.y for p in pts), min(p.y for p in pts)
    horn, beard = flat_mat("Horn", (0.2, 0.17, 0.14)), flat_mat("Beard", (0.8, 0.76, 0.68))
    yb = y0 + (y1 - y0) * 0.35
    zt = z0 + (z1 - z0) * 0.72
    parts = []
    for sx in (-1, 1):   # sabre horns swept back: overlapping beads along an arc, so no gaps at the bends
        for i in range(9):
            t = i / 8
            parts.append(blob((sx * (0.022 + 0.04 * t), yb - 0.15 * t * t - 0.01 * t, zt + 0.02 + 0.2 * math.sin(1.9 * t) * 0.85),
                              (0.019 * (1 - 0.75 * t), 0.024 * (1 - 0.7 * t), 0.026 * (1 - 0.55 * t)), horn, (0.9 * t, 0, 0), 7, 5))
    parts.append(cone((0, y1 - 0.07, z0 + 0.03), (0, y1 - 0.1, z0 - 0.1), 0.022, 0.004, beard))
    attach(arm, body, hb.name, parts)


def clips_to_nla(arm, keep):
    arm.animation_data_create()
    for tr in list(arm.animation_data.nla_tracks):
        arm.animation_data.nla_tracks.remove(tr)
    for clip, a in keep.items():
        tr = arm.animation_data.nla_tracks.new()
        tr.name = clip
        st = tr.strips.new(clip, int(a.frame_range[0]), a)
        if getattr(st, "action_slot", 1) is None and len(a.slots):
            st.action_slot = a.slots[0]
        tr.mute = True
    arm.animation_data.action = None


def bird(kind):
    """Our own rigged chicken / pigeon. Bones all point +Y (local axes = world): Body, Head, WingL/R, LegL/R."""
    clear()
    ch = kind == "chicken"
    F = lambda n, c, r=0.75, m=0.0: flat_mat(n, c, r, m)
    body = F("Feather", (0.62, 0.3, 0.12) if ch else (0.42, 0.45, 0.5))
    wing = F("Wing", (0.42, 0.19, 0.08) if ch else (0.56, 0.59, 0.64))
    dark = F("Dark", (0.06, 0.09, 0.08) if ch else (0.14, 0.15, 0.18))
    neck = F("Neck", (0.8, 0.5, 0.18) if ch else (0.15, 0.3, 0.28), 0.35, 0.0 if ch else 0.5)     # pigeon: green sheen
    neck2 = F("Neck2", (0.72, 0.4, 0.14) if ch else (0.36, 0.33, 0.43), 0.4, 0.0 if ch else 0.25)  # + a hint of purple
    beak, leg = F("Beak", (0.9, 0.6, 0.15) if ch else (0.2, 0.18, 0.18)), F("Leg", (0.88, 0.62, 0.2) if ch else (0.78, 0.3, 0.28))
    red, eye = F("Comb", (0.8, 0.06, 0.05)), F("Eye", (0.02, 0.02, 0.02) if ch else (0.85, 0.3, 0.05), 0.2)
    k = 1.0 if ch else 0.62          # overall size
    P = {"Body": [], "Head": [], "WingL": [], "WingR": [], "LegL": [], "LegR": []}
    lo = 0.0 if ch else 0.06         # pigeons stand lower
    v = lambda x, y, z: (x * k, y * k, (z - lo if z > 0.1 else z) * k)
    P["Body"] += [blob(v(0, 0, 0.23), v(0.1, 0.17, 0.105), body, (0.15, 0, 0), 14, 10),
                  blob(v(0, 0.1, 0.25), v(0.085, 0.09, 0.1), neck2, seg=12)]
    P["Head"].append(blob(v(0, 0.13, 0.33), v(0.05, 0.05, 0.1), neck, (-0.35, 0, 0), 10))
    if ch:
        for i in range(5):   # upright fan tail
            a = (i - 2) * 0.28
            P["Body"].append(blob(v(a * 0.12, -0.2, 0.34 - abs(a) * 0.05), v(0.014, 0.05, 0.1), dark, (0.6, a * 0.6, 0), 8, 6))
    else:
        P["Body"] += [blob(v(0, -0.22, 0.2), v(0.05, 0.12, 0.012), wing, (0.1, 0, 0), 10, 6), blob(v(0, -0.32, 0.19), v(0.05, 0.03, 0.013), dark, (0.1, 0, 0), 10, 6)]
    hz, hy = (0.43, 0.175) if ch else (0.41, 0.17)
    P["Head"] += [blob(v(0, hy, hz), (0.042 * k, 0.048 * k, 0.042 * k), neck if ch else body), cone(v(0, hy + 0.04, hz - 0.004), v(0, hy + 0.085, hz - 0.014), 0.014 * k, 0.002, beak, 6)]
    for sx in (-1, 1):
        P["Head"].append(blob(v(sx * 0.036, hy + 0.018, hz + 0.01), v(0.008, 0.008, 0.008), eye, seg=6, ring=5))
    if ch:
        for i in range(3):
            P["Head"].append(blob(v(0, hy + 0.025 - i * 0.026, hz + 0.052), v(0.008, 0.017, 0.022), red, seg=8, ring=6))
        P["Head"].append(blob(v(0, hy + 0.04, hz - 0.045), v(0.01, 0.012, 0.022), red, seg=8, ring=6))
    for sx, w, l in ((-1, "WingL", "LegL"), (1, "WingR", "LegR")):
        P[w].append(blob(v(sx * 0.1, -0.03, 0.25), v(0.02, 0.13, 0.07), wing, (0.15, 0, 0), 10, 8))
        for yy in ((-0.1,) if ch else (-0.06, -0.1)):   # flight feathers / the pigeon's two dark wing bars
            P[w].append(blob(v(sx * 0.112, yy, 0.235), v(0.012, 0.05 if ch else 0.012, 0.045), dark, (0.3, 0, 0), 8, 6))
        P[l].append(cone(v(sx * 0.045, 0.0, 0.16), v(sx * 0.045, 0.0, 0.012), 0.011 * k, 0.008 * k, leg, 6))
        for tx, ty in ((-0.03, 0.05), (0, 0.06), (0.03, 0.05), (0, -0.035)):
            P[l].append(cone(v(sx * 0.045, 0, 0.01), v(sx * 0.045 + tx, ty, 0.005), 0.007 * k, 0.003 * k, leg, 5))
    for bn, parts in P.items():
        for o in parts:
            o.vertex_groups.new(name=bn).add([q.index for q in o.data.vertices], 1.0, "REPLACE")
    allp = [o for q in P.values() for o in q]
    bpy.ops.object.select_all(action="DESELECT")
    for o in allp:
        o.select_set(True)
    bpy.context.view_layer.objects.active = allp[0]
    bpy.ops.object.join()
    mesh = bpy.context.active_object
    mesh.name = kind
    arm = bpy.data.objects.new("Armature", bpy.data.armatures.new("Armature"))
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for bn, at in {"Body": (0, 0, 0.2), "Head": (0, 0.1, 0.3), "WingL": (-0.085, 0.05, 0.29), "WingR": (0.085, 0.05, 0.29),
                   "LegL": (-0.045, 0, 0.16), "LegR": (0.045, 0, 0.16)}.items():
        e = arm.data.edit_bones.new(bn)
        e.head, e.tail = v(*at), v(at[0], at[1] + 0.06, at[2])
        if bn in ("Head", "WingL", "WingR"):
            e.parent = arm.data.edit_bones["Body"]
    bpy.ops.object.mode_set(mode="OBJECT")
    mesh.parent = arm
    mesh.modifiers.new("Armature", "ARMATURE").object = arm
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
    # clips: {name: (frames, fn(t 0..1) -> {bone: (rx, ry, rz)})}; every clip keys every bone, first pose = last pose
    S = lambda t, n=1: math.sin(2 * math.pi * n * t)
    bump = lambda t, a, b: math.sin(math.pi * (t - a) / (b - a)) if a < t < b else 0.0
    peck = lambda t: max(bump(t, 0.05, 0.3), bump(t, 0.35, 0.6))
    step = lambda t: {"LegL": (0.55 * S(t), 0, 0), "LegR": (-0.55 * S(t), 0, 0), "Head": (0.16 * S(t, 2), 0, 0), "Body": (0.03 * S(t, 2), 0, 0)}
    C = {"Idle": (48, lambda t: {"Head": (0.08 * S(t), 0, 0.5 * S(t)), "Body": (0.02 * S(t), 0, 0)}), "Walk": (16, step),
         "Eat": (40, lambda t: {"Body": (-0.55 * peck(t), 0, 0), "Head": (-0.95 * peck(t), 0, 0)}),
         "Fly": (8, lambda t: {"WingL": (0, 1.1 + 0.7 * S(t), 0), "WingR": (0, -1.1 - 0.7 * S(t), 0), "LegL": (-1.1, 0, 0), "LegR": (-1.1, 0, 0)})}
    if ch:
        C["Run"] = (9, step)
    arm.animation_data_create()
    keep = {}
    for clip, (n, fn) in C.items():
        act = bpy.data.actions.new(clip)
        arm.animation_data.action = act
        for f in range(0, n + 1, 2 if n > 10 else 1):
            pose = fn(f / n)
            for pb in arm.pose.bones:
                pb.rotation_euler = pose.get(pb.name, (0, 0, 0))
                pb.keyframe_insert("rotation_euler", frame=f)
        act.use_fake_user = True
        keep[clip] = act
    clips_to_nla(arm, keep)
    for pb in arm.pose.bones:
        pb.rotation_euler = (0, 0, 0)
    tris = sum(len(q.vertices) - 2 for q in mesh.data.polygons)
    zs = [q.co.z for q in mesh.data.vertices]
    print(f"[animals] {kind}: {'PASS' if tris <= 4000 and min(zs) > -0.02 else 'FAIL'} own model, height={max(zs):.2f} tris={tris} clips={sorted(keep)}")
    save(kind, [arm, mesh])


def save(kind, obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(os.path.join(OUT, kind + ".glb")), use_selection=True, export_format="GLB",
                              export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True)


def build(kind):
    src, length, colours, clips = KINDS[kind]
    clear()
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, src + ".glb"))
    objs = list(bpy.context.scene.objects)
    arm = next((o for o in objs if o.type == "ARMATURE"), None)
    for o in [o for o in objs if o.type == "MESH" and o.name.startswith("Icosphere")]:   # the importer's bone-shape helper
        objs.remove(o)
        bpy.data.objects.remove(o, do_unlink=True)
    meshes = [o for o in objs if o.type == "MESH"]
    # recolour by material-name prefix (longest prefix wins: Main_Light before Main)
    for o in meshes:
        for m in o.data.materials:
            if not m or not m.node_tree:
                continue
            key = next((k for k in sorted(colours, key=len, reverse=True) if m.name.startswith(k)), None)
            if key:
                b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
                b.inputs["Base Color"].default_value = (*colours[key], 1)
                b.inputs["Roughness"].default_value = 0.75
    # rename actions to clean clip names (drop duplicates); unused actions are removed
    keep = {}
    for clip, act in (clips.items() if arm else []):
        a = next((x for x in bpy.data.actions if x.name.split("|")[-1] == act and x not in keep.values()), None)
        if a:
            keep[clip] = a
    for a in list(bpy.data.actions):
        if a not in keep.values():
            bpy.data.actions.remove(a)
    for clip, a in keep.items():
        a.name = clip
        a.use_fake_user = True
    # put ONLY the kept clips on the armature's NLA (the importer already added a track per source animation)
    if arm is None:
        pass
    else:
      arm.animation_data_create()
      for tr in list(arm.animation_data.nla_tracks):
          arm.animation_data.nla_tracks.remove(tr)
      for o in objs:
          if o is not arm and o.animation_data:
              o.animation_data_clear()
      for clip, a in keep.items():
          tr = arm.animation_data.nla_tracks.new()
          tr.name = clip
          tr.strips.new(clip, int(a.frame_range[0]), a)
          tr.mute = True
      arm.animation_data.action = None
    # face +Y (Quaternius faces -Y), scale to the real length, base on the ground: all done on ONE root node
    # (glTF armatures import in quaternion mode, so rotating them directly is unreliable)
    root = bpy.data.objects.new("Root", None)
    bpy.context.scene.collection.objects.link(root)
    for o in objs:
        if o.parent is None:
            o.parent = root
    def bounds():
        bpy.context.view_layer.update()
        dg = bpy.context.evaluated_depsgraph_get()
        pts = []
        for o in meshes:
            e = o.evaluated_get(dg)
            pts += [e.matrix_world @ Vector(c) for c in e.bound_box]
        return pts
    pts = bounds()
    ln = max(p.y for p in pts) - min(p.y for p in pts)
    root.rotation_euler = (0, 0, math.pi)
    gx, gz = (1.3, 0.8) if kind == "goat" else (1.0, 1.0)   # deer -> goat: wider barrel, shorter legs + neck
    root.scale = (length / ln * gx, length / ln, length / ln * gz)
    pts = bounds()
    root.location = (-(max(p.x for p in pts) + min(p.x for p in pts)) / 2, -(max(p.y for p in pts) + min(p.y for p in pts)) / 2, -min(p.z for p in pts))
    bpy.context.view_layer.update()
    extra = []
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()
    if kind == "goat":
        goat_head(arm, max(meshes, key=lambda o: len(o.data.vertices)))
    arm.data.pose_position = "POSE"
    if kind == "camel":   # hump joined into the skinned body, weighted to the spine bone (deforms with the walk)
        spine = next((b for b in arm.data.bones if "spine" in b.name.lower() or "body" in b.name.lower() or "torso" in b.name.lower()), arm.data.bones[0])
        arm.data.pose_position = "REST"   # measure + place in the rest pose (what the skin is bound to)
        bpy.context.view_layer.update()
        body = max(meshes, key=lambda o: len(o.data.vertices))
        back = 0.0
        for v in body.data.vertices:   # back top = highest body vertex near the middle (not the neck)
            w = body.matrix_world @ v.co
            if abs(w.x) < 0.15 and abs(w.y) < 0.22 and w.z > back:
                back = w.z
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, radius=1.0, location=(0, 0, back - 0.02))
        hump = bpy.context.active_object
        hump.scale = (0.24, 0.42, 0.26)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        bpy.ops.object.shade_smooth()
        hump.data.materials.append(body.data.materials[0])
        vg = hump.vertex_groups.new(name=spine.name)
        vg.add([v.index for v in hump.data.vertices], 1.0, "REPLACE")
        bpy.ops.object.select_all(action="DESELECT")
        hump.select_set(True)
        body.select_set(True)
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.join()
        arm.data.pose_position = "POSE"
        bpy.context.view_layer.update()
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()
    if kind == "camel":   # alpaca ears -> small camel ears
        o = max(meshes, key=lambda o: len(o.data.vertices))
        inv = o.matrix_world.inverted()
        zs = max((o.matrix_world @ v.co).z for v in o.data.vertices)
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            if w.z > zs - 0.24:
                w.z = zs - 0.24 + (w.z - zs + 0.24) * 0.3
                v.co = inv @ w
    for o in meshes:
        coat(kind, o)
    arm.data.pose_position = "POSE"
    # checks
    pts = bounds()
    size = [max(p[i] for p in pts) - min(p[i] for p in pts) for i in range(3)]
    heads = [b for b in arm.data.bones if "head" in b.name.lower()] if arm else []
    front_y = (arm.matrix_world @ heads[0].head_local).y if heads else max(p.y for p in pts)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes + extra)
    ok = front_y > 0 and tris <= 4000 and (arm is None or ("Idle" in keep and "Walk" in keep))
    print(f"[animals] {kind}: {'PASS' if ok else 'FAIL'} front_y={front_y:+.2f} size=({size[0]:.2f}, {size[1]:.2f}, {size[2]:.2f}) tris={tris} clips={sorted(keep)}")
    bpy.ops.object.select_all(action="DESELECT")
    for o in [root] + ([arm] if arm else []) + meshes + extra:
        o.select_set(True)
    path = os.path.abspath(os.path.join(OUT, kind + ".glb"))
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_animations=True,
                              export_animation_mode="NLA_TRACKS", export_force_sampling=True)
    return ok


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for kind in (argv or list(KINDS) + ["chicken", "pigeon"]):
        bird(kind) if kind in ("chicken", "pigeon") else build(kind)
