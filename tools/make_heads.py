"""Heads of the cast, cut from their own baked GLBs, for Sheru's tailored body (Beast.CAST). Textures stay the ones in their folders.
Run after sheru_head.py: blender -b art/head_v3/sheru_v3.blend -P tools/make_heads.py  -> assets/characters/heads.glb
and girls.glb: Zara and Meera, own slimmer skeleton, anarkali + churidar + jutti cut from Sheru's outfits."""
import os, re
import bpy, bmesh
import numpy as np
from mathutils import Vector
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KINDS = ["vikrant", "karan", "hyena", "jackal", "rhino", "leopard", "panther", "bhalu", "naag"]
GIRLS = ["zara", "meera"]
BIG, TRIS = 1.32, 4200          # these bodies are broad: bigger heads
rig = bpy.data.objects["sheru_rig"]; rig.data.pose_position = "REST"
for o in list(bpy.data.objects):
    if o is not rig: bpy.data.objects.remove(o, do_unlink=True)
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
if rig.animation_data: rig.animation_data_clear()
B = {b.name.split(":")[-1]: b.name for b in rig.data.bones}
mat = bpy.data.materials.new("M_Head"); out = []
def head(k, girl=False):
    big, tris, slim = (1.14, 7500, 0.70) if girl else (BIG, TRIS, 1.0)
    had = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f"{ROOT}/assets/characters/{k}/{k}.glb")
    new = [o for o in bpy.data.objects if o not in had]
    o = next(o for o in new if o.type == "MESH" and "_Game" in o.name)
    arm = next(x for x in new if x.type == "ARMATURE"); arm.data.pose_position = "REST"; bpy.context.view_layer.update()
    names = {g.index: g.name.split(":")[-1] for g in o.vertex_groups}
    hw = [sum(g.weight for g in v.groups if names[g.group] in ("Head", "HeadTop_End")) for v in o.data.vertices]
    nw = [sum(g.weight for g in v.groups if names[g.group] == "Neck") for v in o.data.vertices]
    mw = o.matrix_world.copy(); o.parent = None; o.modifiers.clear(); o.data.transform(mw); o.matrix_world.identity()
    bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table()
    tailv = set()
    aw = [sum(g.weight for g in v.groups if any(t in names[g.group] for t in ("Arm", "Shoulder"))) for v in o.data.vertices]
    if girl:                   # her old collar and ruff stay behind, the plait comes
        for v in bm.verts:
            if v.co.z < 1.545 and v.co.y < 0.17: hw[v.index] = 0.0
    if k == "naag":            # his hood is not on the head bone; his snake tail comes along too
        tailv = {v for v in bm.verts if v.co.y > 0.19 and v.co.z < 1.0}
    keep = lambda v: hw[v.index] >= 0.5 or v in tailv or (k == "naag" and v.co.z > 1.56 and aw[v.index] < 0.25)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep(v)], context="VERTS")
    tailv = {v for v in tailv if v.is_valid}
    if tailv:
        ends = [e for e in bm.edges if e.is_boundary and e.verts[0] in tailv]       # its root runs into the cloth
        for g in bmesh.ops.extrude_edge_only(bm, edges=ends)["geom"]:
            if isinstance(g, bmesh.types.BMVert): g.co.y -= 0.10; g.co.z += 0.03; tailv.add(g)
    for v in bm.verts:
        if v in tailv: continue
        c = v.co; v.co = Vector((c.x * big, 0.012 + (c.y - 0.012) * big, 1.60 + (c.z - 1.60) * big - 0.035))
    ul = bm.loops.layers.uv.active                 # a clean neck, in the fur colour from the back of the head
    back = max((f for f in bm.faces if 1.68 < f.calc_center_median().z < 1.80 and abs(f.calc_center_median().x) < 0.05), key=lambda f: f.calc_center_median().y)
    fur = back.loops[0][ul].uv.copy()
    rings = [[bm.verts.new((np.cos(a) * r * slim, y + np.sin(a) * r * slim * 0.95, z)) for a in np.linspace(0, 2 * np.pi, 20, endpoint=False)]
             for z, r, y in (((1.68, 0.098, -0.010), (1.61, 0.100, -0.004), (1.54, 0.104, -0.004), (1.47, 0.090, -0.004)) if girl else
                             ((1.68, 0.098, -0.010), (1.61, 0.102, 0.000), (1.54, 0.112, 0.010), (1.45, 0.128, 0.020)))]
    for a, b in zip(rings, rings[1:]):
        for q in range(20):
            f = bm.faces.new((a[q], b[q], b[(q + 1) % 20], a[(q + 1) % 20])); f.smooth = True; f.normal_update()
            if f.normal.dot(f.calc_center_median() - Vector((0, 0.005, f.calc_center_median().z))) < 0: f.normal_flip()
            for l in f.loops: l[ul].uv = fur
    bm.to_mesh(o.data); bm.free()
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if n > tris:
        md = o.modifiers.new("d", "DECIMATE"); md.ratio = tris / n; bpy.ops.object.modifier_apply(modifier="d")
    o.vertex_groups.clear(); gh, gn = o.vertex_groups.new(name=B["Head"]), o.vertex_groups.new(name=B["Neck"])
    hips = o.vertex_groups.new(name=B["Hips"]) if k == "naag" else None
    for v in o.data.vertices:
        if hips and v.co.z < 1.1: hips.add([v.index], 1.0, "REPLACE"); continue
        if girl and v.co.y > 0.10: gh.add([v.index], 1.0, "REPLACE"); continue      # the plait hangs from the head
        t = min(1.0, max(0.0, (v.co.z - 1.52) / 0.07))
        gh.add([v.index], t, "REPLACE"); gn.add([v.index], 1 - t, "REPLACE")
    o.data.materials.clear(); o.data.materials.append(mat); o.name = o.data.name = "Head_" + k
    for x in new:
        if x is not o: bpy.data.objects.remove(x, do_unlink=True)
    o.parent = rig; o.matrix_parent_inverse = rig.matrix_world.inverted(); o.modifiers.new("Armature", "ARMATURE").object = rig
    out.append(o); print("[heads]", k, sum(len(p.vertices) - 2 for p in o.data.polygons))
    return o
for k in KINDS: head(k)

# ---- far versions: the whole dressed character as one mesh, plain vertex colours, one draw call (Beast shows it past FAR metres)
def lin(c): return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)
src = open(f"{ROOT}/scripts/beast.gd").read()
COL = {k: {n: lin([float(x) for x in v.split(",")]) for n, v in re.findall(r'"(\w+)": Color\(([^)]*)\)', row)}
       for k, row in re.findall(r'^\t"(\w+)": \{("fur".*)\},$', src, re.M)}
assert set(COL) == set(KINDS + GIRLS), COL.keys()
def pixels(path):
    im = bpy.data.images.load(path); im.colorspace_settings.name = "Non-Color"
    return np.array(im.pixels[:], dtype=np.float32).reshape(im.size[1], im.size[0], -1)
parts = {}
for path in ("sheru/wardrobe", "sheru/sheru"):
    had = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f"{ROOT}/assets/characters/{path}.glb")
    for x in [x for x in bpy.data.objects if x not in had]:
        if x.type == "ARMATURE": x.data.pose_position = "REST"
    bpy.context.view_layer.update()
    for x in [x for x in bpy.data.objects if x not in had and x.type == "MESH"]: parts[x.name.split(".")[0]] = x
GOLD_ = lin((0.90, 0.68, 0.28))
def far_part(o, tris, colour, second=None):
    """colour(uv1, uv2) -> linear rgb, asked at every corner after the trim."""
    o.data.calc_loop_triangles()
    c = o.copy(); c.data = o.data.copy(); bpy.context.scene.collection.objects.link(c)
    mw = o.matrix_world.copy(); c.parent = None; c.modifiers.clear(); c.data.transform(mw); c.matrix_world.identity()
    bpy.ops.object.select_all(action="DESELECT"); c.select_set(True); bpy.context.view_layer.objects.active = c
    n = sum(len(p.vertices) - 2 for p in c.data.polygons)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.remove_doubles(threshold=0.0004); bpy.ops.object.mode_set(mode="OBJECT")
    md = c.modifiers.new("d", "DECIMATE"); md.ratio = min(1.0, tris / n); bpy.ops.object.modifier_apply(modifier="d")
    old = c.data.color_attributes.active_color; per = old and old.domain == "CORNER"
    rgb = [tuple(old.data[l.index if per else l.vertex_index].color)[:3] for l in c.data.loops] if old else [(1, 0, 0)] * len(c.data.loops)
    while c.data.color_attributes: c.data.color_attributes.remove(c.data.color_attributes[0])
    at = c.data.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); uv = c.data.uv_layers
    for i in range(len(c.data.loops)):
        at.data[i].color = (*(second if second and rgb[i][1] > 0.5 else GOLD_ if second and rgb[i][2] > 0.5 else colour(uv[0].data[i].uv, uv[1].data[i].uv if len(uv) > 1 else None)), 1.0)
    while uv: uv.remove(uv[0])
    c.data.materials.clear(); c.data.materials.append(mat)
    return c
def sampler(T, grey=False):
    h, w = T.shape[:2]
    def f(a, _b):
        c = T[int(a[1] % 1 * (h - 1)), int(a[0] % 1 * (w - 1)), :3]
        return lin([float(c.mean()) * x for x in (1.0, 1.0, 1.02)] if grey else [float(x) for x in c])
    return f
def far(name, bits):
    cs = [far_part(*b) for b in bits]
    bpy.ops.object.select_all(action="DESELECT")
    for c in cs: c.select_set(True)
    bpy.context.view_layer.objects.active = cs[0]; bpy.ops.object.join(); o = cs[0]
    o.name = o.data.name = "Far_" + name
    o.parent = rig; o.matrix_parent_inverse = rig.matrix_world.inverted(); o.modifiers.new("Armature", "ARMATURE").object = rig
    out.append(o); print("[heads] far", name, sum(len(p.vertices) - 2 for p in o.data.polygons))
flat = lambda c: (lambda a, b: c)
LEATHER = lin((0.14, 0.09, 0.07))
heads = {o.name[5:]: o for o in out}
def hands():
    """Sheru's hands without his lion tail (bear, snake, the girls)."""
    h = parts["Sheru_Body"].copy(); h.data = h.data.copy(); bpy.context.scene.collection.objects.link(h); mw = h.matrix_world.copy()
    h.parent = None; h.modifiers.clear(); h.data.transform(mw); h.matrix_world.identity()
    bm = bmesh.new(); bm.from_mesh(h.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if abs(v.co.x) < 0.45], context="VERTS"); bm.to_mesh(h.data); bm.free()
    h.name = h.data.name = "Hands"; h.data.materials.clear(); h.data.materials.append(mat)
    h.parent = rig; h.matrix_parent_inverse = rig.matrix_world.inverted(); h.modifiers.new("Armature", "ARMATURE").object = rig
    out.append(h); return h
paws = hands()
WEAR = {"naag": ("Top_kurta", "Bot_dhoti", "Shoe_kolhapuri")}
for k in KINDS:
    c = COL[k]; top, bot, shoe = WEAR.get(k, ("Top_suit", "Bot_trousers", "Shoe_oxford"))
    coat = lambda a, b, c=c: c["shirt"] if top == "Top_suit" and b is not None and 0.881 < b[1] < 0.934 else c["coat"]
    far(k, [(paws if k in ("bhalu", "naag") else parts["Sheru_Body"], 500, flat(c["fur"])), (parts[top], 1000, coat, *([c["vest"]] if "vest" in c else [])), (parts[bot], 450, flat(c["legs"])),
            (parts[shoe], 200, flat(LEATHER)), (heads[k], 800, sampler(pixels(f"{ROOT}/assets/characters/{k}/{k}_{k}_albedo.png")))])
far("old_lion", [(parts["Sheru_Body"], 500, flat(lin((0.80, 0.80, 0.81)))), (parts["Top_bandhgala"], 1000, flat(lin((0.80, 0.74, 0.62)))),
                 (parts["Bot_churidar"], 450, flat(lin((0.86, 0.84, 0.80)))), (parts["Shoe_jutti"], 200, flat(lin((0.86, 0.62, 0.20)))),
                 (parts["Sheru_Head"], 1500, sampler(pixels(f"{ROOT}/assets/characters/sheru/head_clean.png"), True))])

def export(name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in out + [rig]: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{ROOT}/assets/characters/{name}.glb", export_format="GLB", use_selection=True, export_skins=True, export_vertex_color="ACTIVE", export_animations=False)
    print("[heads] WROTE", name)
export("heads")

# ---- drivers: the same people sitting, baked to plain meshes (origin = hip joint, front = +Y as the cars). car.gd seats them.
from mathutils import Matrix
from math import radians
HIP = (rig.matrix_world @ rig.data.bones[B["LeftUpLeg"]].head_local); HIP = Vector((0, HIP.y, HIP.z))
KHAKI, WHITE_, BLUE_, INK, POLICE = (lin(c) for c in ((0.66, 0.55, 0.34), (0.82, 0.82, 0.80), (0.24, 0.38, 0.58), (0.10, 0.10, 0.13), (0.12, 0.20, 0.42)))
# name: (who, shirt, trousers, lean forward, hands (x, forward, up), feet left / right (x, forward, up), wheel radius), all from the hip
SEATED = {"auto": ("jackal", KHAKI, KHAKI, 8, (0.34, 0.42, 0.42), (0.16, 0.42, -0.34), (0.16, 0.42, -0.34), 0),
          "scooter": ("hyena", WHITE_, INK, 16, (0.34, 0.50, 0.17), (0.15, 0.30, -0.74), (0.15, 0.30, -0.74), 0),
          "cycle": ("jackal", BLUE_, INK, 38, (0.28, 0.70, -0.05), (0.13, 0.00, -0.60), (0.13, 0.24, -0.78), 0),
          "car": ("leopard", BLUE_, INK, 2, (0.17, 0.44, 0.22), (0.14, 0.52, -0.36), (0.14, 0.52, -0.36), 0.19),
          "car2": ("hyena", WHITE_, INK, 2, (0.17, 0.44, 0.22), (0.14, 0.52, -0.36), (0.14, 0.52, -0.36), 0.19),
          "cop": ("jackal", POLICE, POLICE, 2, (0.17, 0.44, 0.22), (0.14, 0.52, -0.36), (0.14, 0.52, -0.36), 0.19)}
MI = rig.matrix_world.inverted(); pb = lambda n: rig.pose.bones[B[n]]
def aim(n, d):
    """Turn a bone about its head until it points along d (world)."""
    b = pb(n); d = (MI.to_3x3() @ d).normalized(); q = (b.tail - b.head).normalized().rotation_difference(d)
    b.matrix = Matrix.Translation(b.head) @ q.to_matrix().to_4x4() @ Matrix.Translation(-b.head) @ b.matrix; bpy.context.view_layer.update()
def limb(up, low, end, target, bend):
    a = rig.matrix_world @ pb(up).head; m = rig.matrix_world @ pb(low).head; e = rig.matrix_world @ pb(end).head
    l1, l2 = (m - a).length, (e - m).length; t = target - a; d = min(t.length, (l1 + l2) * 0.985); t = t.normalized()
    x = (l1 * l1 - l2 * l2 + d * d) / (2 * d); h = max(0.0, l1 * l1 - x * x) ** 0.5; side = (bend - t * bend.dot(t)).normalized()
    knee = a + t * x + side * h; aim(up, knee - a); aim(low, a + t * d - knee)
keep_out, out = out, []
for nm, (k, shirt, legs, lean, hand, fl, fr_, wheel) in SEATED.items():
    c = COL[k]
    cs = [far_part(parts["Sheru_Body"] if k == "leopard" else paws, 700, flat(c["fur"])), far_part(parts["Top_shirt"], 1500, flat(shirt)), far_part(parts["Bot_trousers"], 700, flat(legs)),
          far_part(parts["Shoe_oxford"], 300, flat(LEATHER)), far_part(heads[k], 2600, sampler(pixels(f"{ROOT}/assets/characters/{k}/{k}_{k}_albedo.png")))]
    bpy.ops.object.select_all(action="DESELECT")
    for x in cs: x.select_set(True)
    bpy.context.view_layer.objects.active = cs[0]; bpy.ops.object.join(); o = cs[0]
    if k == "leopard":          # nobody sits on a tail
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y > 0.22 and v.co.z < 1.2], context="VERTS"); bm.to_mesh(o.data); bm.free()
    o.parent = rig; o.matrix_parent_inverse = rig.matrix_world.inverted(); o.modifiers.new("Armature", "ARMATURE").object = rig
    rig.data.pose_position = "POSE"
    for b in rig.pose.bones: b.matrix_basis = Matrix()
    bpy.context.view_layer.update()
    W = lambda p, s: HIP + Vector((s * p[0], -p[1], p[2]))       # the rig faces -Y
    for n in ("Spine", "Spine1"):
        v = Matrix.Rotation(radians(lean / 2), 3, "X") @ (rig.matrix_world.to_3x3() @ (pb(n).tail - pb(n).head)); aim(n, v)
    v = Matrix.Rotation(radians(-lean * 0.8), 3, "X") @ (rig.matrix_world.to_3x3() @ (pb("Neck").tail - pb("Neck").head)); aim("Neck", v)
    for sd, s in (("Left", 1), ("Right", -1)):
        if (rig.matrix_world @ pb(sd + "UpLeg").head).x < 0: s = -1
        else: s = 1
        limb(sd + "Arm", sd + "ForeArm", sd + "Hand", W(hand, s) + Vector((0, 0.09, 0)), Vector((s * 0.7, 0.2, -1.0)))
        aim(sd + "Hand", Vector((0, -1, -0.15)))
        limb(sd + "UpLeg", sd + "Leg", sd + "Foot", W(fl if s > 0 else fr_, s), Vector((s * 0.25, -1, 0.9)))
        aim(sd + "Foot", Vector((s * 0.1, -1, -0.55)))
    ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=bpy.context.evaluated_depsgraph_get())
    d = bpy.data.objects.new("Drive_" + nm, me); bpy.context.scene.collection.objects.link(d)
    me.transform(o.matrix_world); me.transform(Matrix.Rotation(radians(180), 4, "Z") @ Matrix.Translation(-HIP))
    if wheel:                   # his steering wheel comes with him
        bpy.ops.mesh.primitive_torus_add(major_radius=wheel, minor_radius=0.016, major_segments=20, minor_segments=6, location=(0, hand[1] + 0.03, hand[2]), rotation=(radians(62), 0, 0))
        w = bpy.context.object; bpy.ops.object.transform_apply(location=True, rotation=True); at = w.data.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        for x in at.data: x.color = (0.01, 0.01, 0.01, 1)
        while w.data.uv_layers: w.data.uv_layers.remove(w.data.uv_layers[0])
        w.data.materials.append(mat); bpy.ops.object.select_all(action="DESELECT"); w.select_set(True); d.select_set(True); bpy.context.view_layer.objects.active = d; bpy.ops.object.join()
    d.vertex_groups.clear(); me.color_attributes.active_color = me.color_attributes["Col"]
    zs = [v.co.z for v in me.vertices]; print("[heads] driver", nm, sum(len(p.vertices) - 2 for p in me.polygons), "up %.2f..%.2f" % (min(zs), max(zs)))
    bpy.data.objects.remove(o, do_unlink=True); rig.data.pose_position = "REST"; bpy.context.view_layer.update(); out.append(d)
bpy.ops.object.select_all(action="DESELECT")
for o in out: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{ROOT}/assets/characters/drivers.glb", export_format="GLB", use_selection=True, export_vertex_color="ACTIVE", export_animations=False)
print("[heads] WROTE drivers")
for o in out: bpy.data.objects.remove(o, do_unlink=True)
out = keep_out

# ---- the girls: same cloth, re-cut on Zara's own skeleton (narrower shoulders)
had = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f"{ROOT}/assets/characters/zara/zara.glb")
new = [o for o in bpy.data.objects if o not in had]; rig = next(o for o in new if o.type == "ARMATURE")
for o in new:
    if o is not rig: bpy.data.objects.remove(o)
if rig.animation_data: rig.animation_data_clear()
rig.data.pose_position = "REST"; bpy.context.view_layer.update()
B = {b.name.split(":")[-1]: b.name for b in rig.data.bones}; out = []
Z = [0.60, 0.90, 1.00, 1.10, 1.20, 1.25, 1.32, 1.38, 1.45, 1.52, 1.60]      # her measurements, bottom to top (metres)
HALF = [0.165, 0.162, 0.145, 0.122, 0.132, 0.142, 0.152, 0.160, 0.165, 0.100, 0.075]
FRONT = [0.12, 0.115, 0.108, 0.100, 0.115, 0.135, 0.150, 0.128, 0.090, 0.075, 0.070]
BACK = [0.13, 0.125, 0.105, 0.085, 0.085, 0.090, 0.095, 0.095, 0.090, 0.075, 0.070]
def recut(src_name, new_name, kind):
    s = parts[src_name]; o = s.copy(); o.data = s.data.copy(); bpy.context.scene.collection.objects.link(o)
    mw = s.matrix_world.copy(); o.parent = None; o.modifiers.clear(); o.data.transform(mw); o.matrix_world.identity()
    names = {g.index: g.name.split(":")[-1] for g in o.vertex_groups}
    for g in o.vertex_groups: g.name = B.get(names[g.index], g.name)
    P = np.array([v.co for v in o.data.vertices])
    W = np.array([min(1.0, sum(g.weight for g in v.groups if any(t in names[g.group] for t in ("Arm", "Hand")))) for v in o.data.vertices])
    ax = np.abs(P[:, 0]); sg = np.sign(P[:, 0]); Q = P.copy()
    if kind == "torso":
        body = W < 0.3; h, f, b = [], [], []
        for z in Z:                                    # the same measurements on Sheru's cut
            m = body & (np.abs(P[:, 2] - z) < 0.03)
            if m.sum() < 6: h.append(np.nan); f.append(np.nan); b.append(np.nan); continue
            h.append(np.percentile(ax[m], 98)); f.append(-P[m, 1].min()); b.append(P[m, 1].max())
        def fit(cur, want):
            r = np.array(want) / np.array(cur); ok = ~np.isnan(r); return np.interp(P[:, 2], np.array(Z)[ok], r[ok])
        T = np.stack([P[:, 0] * fit(h, HALF), np.where(P[:, 1] < 0, P[:, 1] * fit(f, FRONT), P[:, 1] * fit(b, BACK)), P[:, 2]], 1)
        cz = np.interp(ax, [0.299, 0.547, 0.809], [1.442, 1.461, 1.46]); r = np.interp(ax, [0.25, 0.55, 0.80], [0.60, 0.60, 0.70])
        A = np.stack([sg * np.interp(ax, [0.0, 0.299, 0.547, 0.809, 1.2], [0.0, 0.221, 0.503, 0.801, 1.19]), P[:, 1] * r, cz + (P[:, 2] - cz) * r], 1)
        w = (W * W * (3 - 2 * W))[:, None]; Q = T * (1 - w) + A * w
    elif kind == "hands":
        Q = np.stack([sg * (0.795 + (ax - 0.809) * 0.84), P[:, 1] * 0.84, 1.46 + (P[:, 2] - 1.46) * 0.84], 1)
    elif kind == "legs":
        cx = np.interp(P[:, 2], [0.115, 0.526, 0.942], [0.108, 0.108, 0.101]); k = np.interp(P[:, 2], [0.0, 0.5, 1.0], [0.80, 0.70, 0.66])
        Q = np.stack([sg * (cx * np.interp(P[:, 2], [0.8, 1.0], [1.0, 0.66]) + (ax - cx) * k), P[:, 1] * k, P[:, 2]], 1)
    elif kind == "shoe":
        Q = np.stack([sg * (0.108 + (ax - 0.108) * 0.84), P[:, 1] * 0.84, P[:, 2] * 0.90], 1)
    for v, q in zip(o.data.vertices, Q): v.co = q
    for g in list(o.vertex_groups):                # no spring hem bones on her skeleton
        if g.name.split(":")[-1] in B: continue
        hip = o.vertex_groups.get(B["Hips"]) or o.vertex_groups.new(name=B["Hips"])
        for v in o.data.vertices:
            x = next((e.weight for e in v.groups if e.group == g.index), 0.0)
            if x > 0: hip.add([v.index], x, "ADD")
        o.vertex_groups.remove(g)
    o.name = o.data.name = new_name
    return o
def bind(o):
    o.parent = rig; o.matrix_parent_inverse = rig.matrix_world.inverted(); o.modifiers.new("Armature", "ARMATURE").object = rig; o.data.update(); out.append(o); return o
top = recut("Top_bandhgala", "Girl_Top", "torso")
bm = bmesh.new(); bm.from_mesh(top.data); bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 1.075), plane_no=(0, 0, 1), clear_inner=True)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z < 1.075], context="FACES"); bm.to_mesh(top.data); bm.free()
# her gold: a collar and a longer string with a drop, laid on the bodice
from mathutils.bvhtree import BVHTree
dg = bmesh.new(); dg.from_mesh(top.data); tree = BVHTree.FromBMesh(dg)
cv, cf = [], []
def lay(x, z):
    hit = tree.ray_cast(Vector((x, -1, z)), Vector((0, 1, 0)))[0]
    return Vector((x, (hit.y if hit else -0.05) - 0.005, z))
def string(half, z0, drop, r, n=36):
    pts = [lay(half * np.sin(t), z0 - drop * np.cos(t) ** 2) for t in np.linspace(-np.pi / 2, np.pi / 2, n)]
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized(); u = t.cross(Vector((0, 1, 0))).normalized(); w = t.cross(u); q = r * (1.35 if i % 2 else 0.75)
        for a in np.linspace(0, 2 * np.pi, 6, endpoint=False): cv.append(p + (u * np.cos(a) + w * np.sin(a)) * q)
    b = len(cv) - 6 * n
    for i in range(n - 1):
        for a in range(6): cf.append((b + i * 6 + a, b + i * 6 + (a + 1) % 6, b + i * 6 + 6 + (a + 1) % 6, b + i * 6 + 6 + a))
string(0.075, 1.500, 0.045, 0.0065); string(0.082, 1.495, 0.120, 0.0045)
d = lay(0, 1.365) + Vector((0, -0.004, 0)); b = len(cv)
for x, y, z in ((0, 0, 0.022), (0.014, 0, 0), (0, -0.010, 0), (-0.014, 0, 0), (0, 0.006, 0), (0, 0, -0.026)): cv.append(d + Vector((x, y, z)))
cf += [(b, b + i, b + i % 4 + 1) for i in range(1, 5)] + [(b + 5, b + i % 4 + 1, b + i) for i in range(1, 5)]
dg.free(); cm = bpy.data.meshes.new("_chain"); cm.from_pydata(cv, [], cf); ch = bpy.data.objects.new("_chain", cm); bpy.context.scene.collection.objects.link(ch)
bb = bmesh.new(); bb.from_mesh(cm); bmesh.ops.recalc_face_normals(bb, faces=bb.faces); bb.to_mesh(cm); bb.free()
ch.vertex_groups.new(name=B["Spine2"]).add(range(len(cv)), 1.0, "REPLACE"); cm.materials.append(top.data.materials[0])
cc = top.data.color_attributes.active_color or top.data.color_attributes[0]; ca = cm.color_attributes.new(cc.name, cc.data_type, cc.domain)
for x in ca.data: x.color = (0, 0, 1, 1)
cm.uv_layers.new(name=top.data.uv_layers[0].name)
# the flare: 16 pleats from a sash at the waist to a gold border under the knee
SEG, ROWS = 96, [1.125, 1.095, 1.08, 1.00, 0.88, 0.74, 0.60, 0.485, 0.47, 0.44, 0.425]
def ring(z, inset=0.0):
    t = max(0.0, (1.09 - z) / 0.665); r = 0.134 + 0.215 * t ** 0.70; am = 0.070 * t ** 0.7; res = []
    for i in range(SEG):
        a = 2 * np.pi * i / SEG; q = r * (1 + am * np.cos(16 * a)) - inset
        res.append(((np.cos(a) * q, -0.005 + 0.02 * t + np.sin(a) * q * (0.86 + 0.12 * min(1.0, t * 3)), z + 0.006 * t * np.cos(16 * a)), 0.80 + 0.20 * min(1.0, 0.5 + 0.5 * np.cos(16 * a) + (1 - min(1, t * 4)))))
    return res
co, fa, shade, band = [], [], [], []
def shell(rows, inset, flip):
    base = len(co)
    for z in rows:
        for p, a in ring(z, inset): co.append(p); shade.append(a if not flip else 0.55)
    for j in range(len(rows) - 1):
        for i in range(SEG):
            q = [base + j * SEG + i, base + j * SEG + (i + 1) % SEG, base + (j + 1) * SEG + (i + 1) % SEG, base + (j + 1) * SEG + i]
            fa.append(q if flip else q[::-1]); m = (rows[j] + rows[j + 1]) / 2
            band.append((0, 1, 0) if m > 1.095 else ((0, 0, 1) if m > 1.08 or m < 0.44 or 0.47 < m < 0.485 else ((0, 1, 0) if m < 0.47 else (1, 0, 0))))
shell(ROWS, 0.0, False); shell([0.88, 0.60, 0.425], 0.004, True)
me = bpy.data.meshes.new("skirt"); me.from_pydata(co, [], fa); sk = bpy.data.objects.new("skirt", me); bpy.context.scene.collection.objects.link(sk)
c0 = top.data.color_attributes.active_color or top.data.color_attributes[0]; cn = c0.name
ca = me.color_attributes.new(cn, c0.data_type, c0.domain); ul = me.uv_layers.new(name=top.data.uv_layers[0].name)
for p in me.polygons:
    p.use_smooth = True
    for li in p.loop_indices:
        v = me.loops[li].vertex_index; x, y, z = co[v]
        if c0.domain == "CORNER": ca.data[li].color = (*band[p.index], shade[v])
        i = (v % SEG); i = SEG if i == 0 and any((me.loops[k].vertex_index % SEG) == SEG - 1 for k in p.loop_indices) else i
        ul.data[li].uv = (i / SEG * 2.0, z * 1.25)
if c0.domain == "POINT":
    vb = {}
    for p in me.polygons:
        for v in p.vertices: vb.setdefault(v, band[p.index])
    for v in range(len(co)): ca.data[v].color = (*vb[v], shade[v])
gs = {n: sk.vertex_groups.new(name=B[n]) for n in ("Hips", "LeftUpLeg", "RightUpLeg")}
for v, (x, y, z) in enumerate(co):
    l = 0.95 * min(1.0, max(0.0, (1.06 - z) / 0.26)); s = min(1.0, max(0.0, 0.5 + x / 0.20)); s = s * s * (3 - 2 * s)
    for n, wt in (("Hips", 1 - l), ("LeftUpLeg", l * s), ("RightUpLeg", l * (1 - s))):
        if wt > 0: gs[n].add([v], wt, "REPLACE")
me.materials.append(top.data.materials[0])
bpy.ops.object.select_all(action="DESELECT"); top.select_set(True); sk.select_set(True); ch.select_set(True); bpy.context.view_layer.objects.active = top; bpy.ops.object.join()
top.data.color_attributes.active_color = top.data.color_attributes[cn]
bot, shoe = recut("Bot_churidar", "Girl_Bot", "legs"), recut("Shoe_jutti", "Girl_Shoe", "shoe")
parts["Hands"] = paws; gh_ = recut("Hands", "Girl_Hands", "hands")
for o in (top, bot, shoe, gh_): bind(o); print("[heads]", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))
garments = out[:]
for k in GIRLS:
    c = COL[k]; h = head(k, True)
    far(k, [(gh_, 300, flat(c["fur"])), (top, 1700, flat(c["coat"]), c["shirt"]), (bot, 350, flat(c["legs"])), (shoe, 200, flat(lin((0.86, 0.62, 0.20)))),
            (h, 1100, sampler(pixels(f"{ROOT}/assets/characters/{k}/{k}_{k}_albedo.png")))])
export("girls")
