"""H1: Sheru head v3. Puts the owner's lion head (art/head_v3/ref.png) on the existing rig.

art/head_v3/raw_multi.glb (free TRELLIS, from the 3 views in ref.png) gives the shape; ref.png itself is warped onto it
for the colour (eyes, scar, fur). Runs AFTER split_sheru.py (that one exports the OLD head: always re-run this one).
  in : art/wardrobe/sheru_base.blend (read-only), art/head_v3/{ref.png,raw_multi.glb}
  out: assets/characters/sheru/sheru.glb, art/head_v3/{sheru_v3.blend,head_albedo.png,head_normal.png}
Run: /Applications/Blender.app/Contents/MacOS/Blender -b art/wardrobe/sheru_base.blend -P tools/sheru_head.py
"""
import os
import bpy, bmesh
import mathutils.kdtree
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = os.path.join(ROOT, "art", "head_v3")
SCALE, OFFSET = 0.72, Vector((0.0, 0.0, 1.642))   # reshaped head is 1 unit tall → eyes at 1.79 m; a bit over life size reads on a phone
PX = 0.0017                                        # 1 ref.png pixel in head units
TRIS, SIZE, CARDS = 13000, 2048, 420
GAIN = 1.08                                        # the art has soft shading painted in; the toon light adds its own

# landmark pairs: raw-mesh ortho pixel (1000 px = 1 unit, centre 500) → ref.png pixel
OUTLINE = [((270,170),(78,195)),((728,170),(381,195)),((320,105),(107,162)),((680,105),(350,162)),((300,250),(87,235)),
    ((704,250),(374,235)),((500,3),(229,102)),((500,140),(229,175)),((380,60),(135,130)),((620,60),(325,130)),((225,420),(50,400)),
    ((775,420),(412,400)),((211,600),(48,480)),((789,600),(414,480)),((500,988),(229,668)),((330,900),(130,622)),((670,900),(330,622)),
    ((380,300),(135,300)),((625,300),(323,300))]
FACE = [((405.2, 265.2), (152.0, 264.4)), ((462.8, 285.6), (188.4, 282.0)), ((419.6, 259.7), (168.0, 259.0)), ((437.6, 273.6), (179.0, 261.2)),
    ((452.0, 275.5), (185.2, 267.0)), ((434.0, 288.7), (173.0, 275.6)), ((412.4, 280.8), (160.0, 271.0)), ((599.6, 265.2), (309.0, 264.0)),
    ((537.2, 285.6), (268.4, 282.0)), ((584.0, 258.0), (288.0, 258.4)), ((564.8, 273.6), (277.0, 261.6)), ((548.0, 276.0), (271.2, 267.6)),
    ((569.6, 288.7), (283.0, 275.6)), ((592.4, 279.6), (298.0, 270.0)), ((454.4, 354.0), (188.6, 338.0)), ((548.0, 354.0), (268.0, 338.0)),
    ((500.0, 357.6), (228.4, 346.0)), ((476.0, 361.2), (200.0, 343.0)), ((525.2, 361.2), (257.0, 343.0)), ((472.4, 373.2), (210.0, 358.0)),
    ((528.8, 373.2), (248.0, 358.0)), ((500.0, 394.8), (228.0, 373.0)), ((500.0, 416.4), (228.0, 396.6)), ((437.6, 431.3), (192.0, 409.0)),
    ((562.4, 432.0), (264.0, 405.0)), ((418.4, 414.0), (171.0, 399.0)), ((585.2, 414.0), (288.0, 396.0)), ((502.4, 511.9), (231.6, 467.0)),
    ((431.6, 470.4), (178.0, 432.0)), ((567.2, 470.4), (280.0, 432.0)), ((418.4, 384.0), (161.0, 370.0)), ((581.6, 384.0), (299.0, 370.0)),
    ((461.6, 300.0), (194.0, 295.0)), ((538.4, 300.0), (263.0, 295.0))]   # lids, nose leather, nostrils, lips, chin
FRONT = OUTLINE + FACE
SIDE = [((251,270),(561,268)),((105,370),(458,350)),((150,360),(487,345)),((195,418),(566,390)),((150,430),(490,400)),
    ((150,508),(515,450)),((330,465),(580,420)),((420,100),(670,160)),((470,190),(695,200)),((430,258),(685,250)),
    ((330,80),(572,115)),((470,3),(660,102)),((800,150),(805,185)),((860,300),(850,270)),((880,480),(882,370)),
    ((870,760),(872,550)),((640,650),(770,470)),((285,700),(555,480)),((430,988),(595,662)),((350,420),(620,330)),
    ((200,300),(522,250)),((225,215),(552,208))]
BACK = [((270,170),(970,195)),((730,170),(1268,195)),((211,600),(942,440)),((789,600),(1298,440)),((500,3),(1118,98)),
    ((500,850),(1118,585)),((500,400),(1118,330)),((330,60),(1010,130)),((670,60),(1225,130)),((300,740),(975,480)),
    ((700,740),(1262,480))]


def blur(a, s):
    h, w = a.shape[:2]
    g = np.exp(-2 * (np.pi * s) ** 2 * (np.fft.fftfreq(h)[:, None] ** 2 + np.fft.rfftfreq(w)[None] ** 2))
    return np.fft.irfft2(np.fft.rfft2(a, axes=(0, 1)) * g[..., None], s=(h, w), axes=(0, 1))


def fill(img, keep):
    """Replace pixels outside `keep` with the nearest kept colours."""
    out, done = img * keep[..., None], keep.astype(bool).copy()
    for s in (2, 4, 8, 16, 32, 64, 128):
        k = blur(keep[..., None].astype(float), s)
        new = (k[..., 0] > 0.02) & ~done
        out[new] = (blur(img * keep[..., None], s) / np.maximum(k, 1e-4))[new]
        done |= new
    return out


def spline(pairs):
    """Thin-plate spline from raw-mesh ortho space (0..1) to ref.png pixels."""
    P = np.array([p for p, _ in pairs], float) / 1000
    Q = np.array([q for _, q in pairs], float)
    U = lambda a, b: (lambda r2: r2 * np.log(r2 + 1e-12))(((a[:, None] - b[None]) ** 2).sum(-1))
    m = len(P); L = np.zeros((m + 3, m + 3)); L[:m, :m] = U(P, P) + np.eye(m) * 1e-4
    L[:m, m] = 1; L[:m, m + 1:] = P; L[m:, :m] = L[:m, m:].T
    W = np.linalg.solve(L, np.vstack([Q, np.zeros((3, 2))]))
    return lambda g: U(g, P) @ W[:m] + W[m] + g @ W[m + 1:]


def warp(ref, pairs, n=2048):
    """The artwork seen in mesh-ortho space."""
    f = spline(pairs)
    g = (np.stack(np.meshgrid(np.arange(n), np.arange(n)), -1).reshape(-1, 2) + 0.5) / n
    xy = np.vstack([f(c) for c in np.array_split(g, 32)])
    x = np.clip(xy[:, 0], 0, ref.shape[1] - 1.01); y = np.clip(xy[:, 1], 0, ref.shape[0] - 1.01)
    i, j = x.astype(int), y.astype(int); fx, fy = (x - i)[:, None], (y - j)[:, None]
    c = (ref[j, i] * (1 - fx) + ref[j, i + 1] * fx) * (1 - fy) + (ref[j + 1, i] * (1 - fx) + ref[j + 1, i + 1] * fx) * fy
    return c.reshape(n, n, 3)


def to_image(name, a):
    n = a.shape[0]
    im = bpy.data.images.new(name, n, n)
    im.pixels.foreach_set(np.dstack([np.clip(a, 0, 1), np.ones((n, n))])[::-1].astype(np.float32).ravel())
    im.pack()
    return im


src = bpy.data.images.load(os.path.join(D, "ref.png"))
w, h = src.size
ref = np.array(src.pixels[:], np.float32).reshape(h, w, 4)[::-1, :, :3].astype(float)
keep = (blur((np.abs(ref - ref[5, 5]).sum(2, keepdims=True) > 0.17).astype(float), 2)[..., 0] > 0.75)
ref = fill(ref, keep)
ref = np.clip(ref + 0.6 * (ref - blur(ref, 1.2)), 0, 1)     # crisp hair after upscaling
noscar = np.ones((h, w), bool)      # the side view is used on BOTH sides: heal its scar, the front view carries the only one
yy, xx = np.mgrid[0:h, 0:w]
for (x0, y0), (x1, y1) in (((560, 208), (554, 256)), ((563, 280), (567, 305)), ((567, 305), (585, 345))):
    t = np.clip(((xx - x0) * (x1 - x0) + (yy - y0) * (y1 - y0)) / ((x1 - x0) ** 2 + (y1 - y0) ** 2), 0, 1)
    noscar &= np.hypot(xx - x0 - t * (x1 - x0), yy - y0 - t * (y1 - y0)) > 5
side = warp(fill(ref, noscar), SIDE)
ART = {"front": warp(ref, FRONT), "left": side, "right": side[:, ::-1], "back": warp(ref, BACK)}
IMGS = {k: to_image("p_" + k, a) for k, a in ART.items()}
ART["top"], IMGS["top"] = ART["back"], IMGS["back"]     # no top view in the art: the crown continues the back-of-head fur, mirrored forward
# direction to the viewer, and the ortho (u, v) of a raw vertex in that view
VIEWS = {"front": (Vector((0, -1, 0)), lambda c: (0.5 + c.x, 0.5 + c.z)), "left": (Vector((1, 0, 0)), lambda c: (0.5 + c.y, 0.5 + c.z)),
         "right": (Vector((-1, 0, 0)), lambda c: (0.5 - c.y, 0.5 + c.z)), "back": (Vector((0, 1, 0)), lambda c: (0.5 - c.x, 0.5 + c.z)),
         "top": (Vector((0, 0, 1)), lambda c: (0.5 - c.x, 0.62 + c.y * 0.8))}

# --- high-res source -------------------------------------------------------------------------------------------------
rig = bpy.data.objects["sheru_rig"]
rig.data.pose_position = "REST"
bpy.context.view_layer.update()
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=os.path.join(D, "raw_multi.glb"))
new = set(bpy.data.objects) - before
hi = next(o for o in new if o.type == "MESH")
hi.data.transform(hi.matrix_world); hi.parent = None; hi.matrix_world.identity()
for o in new - {hi}:
    bpy.data.objects.remove(o)
bm = bmesh.new(); bm.from_mesh(hi.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
bm.normal_update()
tree = BVHTree.FromBMesh(bm)
uvs = {k: bm.loops.layers.uv.new("uv_" + k) for k in VIEWS}
wl = bm.loops.layers.float_color.new("w")
wt5 = bm.loops.layers.float_color.new("w_top")
weight = {}
for v in bm.verts:
    ws = []
    for k, (d, _) in VIEWS.items():
        facing = max(0.0, v.normal.dot(d)) ** 3
        if facing > 0 and tree.ray_cast(v.co + v.normal * 0.004 + d * 0.004, d)[0] is not None:
            facing *= 0.02
        if k == "front" and abs(v.co.x) < 0.125 and -0.02 < v.co.z < 0.36 and v.co.y < -0.12:
            facing *= 12.0                      # the face comes from the front view
        ws.append(facing + (0.004 if k not in ("front", "top") else 0.0))   # hidden folds: take what the side/back shows there
    s = sum(ws); weight[v] = [x / s for x in ws]
for f in bm.faces:
    for l in f.loops:
        l[wl] = weight[l.vert][:4]
        l[wt5] = [weight[l.vert][4]] * 4
        for k, (_, uv) in VIEWS.items():
            l[uvs[k]].uv = uv(l.vert.co)

# reshape the head to the artwork: front view gives x/z, side view gives y; `face` 1 = muzzle/eyes (rigid on the head bone)
co = np.array([v.co[:] for v in bm.verts])
uvf = np.stack([0.5 + co[:, 0], 0.5 - co[:, 2]], 1)
fine, coarse, prof = spline(FRONT)(uvf), spline(OUTLINE + FACE[-7:-6])(uvf), spline(SIDE)(np.stack([0.5 + co[:, 1], 0.5 - co[:, 2]], 1))
mixf = np.clip((-0.06 - co[:, 1]) / 0.08, 0, 1)[:, None]
q = coarse * (1 - mixf) + fine * mixf
muz = np.clip((-0.19 - co[:, 1]) / 0.06, 0, 1) * np.clip((co[:, 2] + 0.03) / 0.02, 0, 1)
new_y = -0.03 + (prof[:, 0] - 697) * PX
for v, a, y in zip(bm.verts, q, new_y):
    v.co = ((a[0] - 229) * PX, y, (388 - a[1]) * PX)
bm.normal_update()
soft = {k: blur(a, 10) for k, a in ART.items()}       # local fur colour per vertex, for the hair strands
FUR = np.zeros((len(co), 3))
for i, v in enumerate(bm.verts):
    c = Vector(co[i])
    for (k, (_, uv)), x in zip(VIEWS.items(), weight[v]):
        a, b = uv(c); FUR[i] += x * soft[k][int(np.clip((1 - b) * 2048, 0, 2047)), int(np.clip(a * 2048, 0, 2047))]
FUR = np.clip(FUR * GAIN * 1.16, 0, 1) ** 2.2   # the lock texture averages about 0.8
bm.to_mesh(hi.data); bm.free()
fg = hi.vertex_groups.new(name="_face")
for i, x in enumerate(muz):
    fg.add([i], float(x), "REPLACE")

mat = bpy.data.materials.new("bake_src"); mat.use_nodes = True
nt = mat.node_tree; nt.nodes.clear(); N = nt.nodes.new; link = nt.links.new
att = N("ShaderNodeVertexColor"); att.layer_name = "w"
sep = N("ShaderNodeSeparateColor"); link(att.outputs["Color"], sep.inputs[0])
att5 = N("ShaderNodeVertexColor"); att5.layer_name = "w_top"
acc = None
for k, wt in zip(VIEWS, (sep.outputs[0], sep.outputs[1], sep.outputs[2], att.outputs["Alpha"], att5.outputs["Alpha"])):
    u = N("ShaderNodeUVMap"); u.uv_map = "uv_" + k
    t = N("ShaderNodeTexImage"); t.image = IMGS[k]; t.extension = "EXTEND"; link(u.outputs[0], t.inputs[0])
    m = N("ShaderNodeVectorMath"); m.operation = "SCALE"; link(t.outputs[0], m.inputs[0]); link(wt, m.inputs["Scale"])
    if acc is None:
        acc = m
    else:
        a = N("ShaderNodeVectorMath"); a.operation = "ADD"; link(acc.outputs[0], a.inputs[0]); link(m.outputs[0], a.inputs[1]); acc = a
g = N("ShaderNodeVectorMath"); g.operation = "SCALE"; g.inputs["Scale"].default_value = GAIN; link(acc.outputs[0], g.inputs[0])
em = N("ShaderNodeEmission"); link(g.outputs[0], em.inputs[0])
out = N("ShaderNodeOutputMaterial"); link(em.outputs[0], out.inputs[0])
hi.data.materials.clear(); hi.data.materials.append(mat)
hi.data.transform(__import__("mathutils").Matrix.Translation(OFFSET) @ __import__("mathutils").Matrix.Scale(SCALE, 4))
for p in hi.data.polygons:
    p.use_smooth = True
suit = bpy.data.objects["Suit_Ref"]
bv, bf = [], []
for o in (suit, bpy.data.objects["Fit_Top"]):
    n0 = len(bv); bv += [o.matrix_world @ v.co for v in o.data.vertices]; bf += [[i + n0 for i in p.vertices] for p in o.data.polygons]
body = BVHTree.FromPolygons(bv, bf)
# the bust's front mane curls in under the chin: lay it over Sheru's chest (outside the suit), ending above the medallion
co = np.array([v.co[:] for v in hi.data.vertices])
Z = np.linspace(co[:, 2].min(), 1.60, 14); PUSH = []
for z in Z:
    m = (np.abs(co[:, 2] - z) < 0.02) & (np.abs(co[:, 0]) < 0.05) & (muz < 0.05)
    hit = body.ray_cast(Vector((0, -1, max(1.33, z))), Vector((0, 1, 0)))[0]
    front = np.percentile(co[m, 1], 5) if m.any() else 0.0
    PUSH.append(min(0.0, (hit.y if hit else 0.0) - 0.035 - front) * min(1.0, (1.60 - z) / 0.10))
for v, mz in zip(hi.data.vertices, muz):
    c = v.co
    if c.z < 1.60 and mz < 1:
        t = min(1.0, max(0.0, (0.06 - c.y) / 0.14)); t = t * t * (3 - 2 * t) * (1 - mz)
        c.y += float(np.interp(c.z, Z, PUSH)) * t
        if c.z < 1.50:
            c.z = 1.50 - (1.50 - c.z) * (1 - 0.22 * t)

# --- game mesh -------------------------------------------------------------------------------------------------------
low = hi.copy(); low.data = hi.data.copy(); low.name = low.data.name = "Sheru_Head"
bpy.context.collection.objects.link(low)
# the scan's mane is a pile of torn sheets: weld it into one smooth closed skin, the bake keeps the strands
bpy.ops.object.select_all(action="DESELECT")
low.select_set(True); bpy.context.view_layer.objects.active = low
low.data.remesh_voxel_size = 0.0045; low.data.use_remesh_fix_poles = False
bpy.ops.object.voxel_remesh()
bm = bmesh.new(); bm.from_mesh(low.data)
kt = mathutils.kdtree.KDTree(len(hi.data.vertices))
for v in hi.data.vertices:
    kt.insert(v.co, v.index)
kt.balance()
mzl = np.array([muz[kt.find(v.co)[1]] for v in bm.verts])
mane = [v for v, m in zip(bm.verts, mzl) if m < 0.05]
for _ in range(6):
    bmesh.ops.smooth_vert(bm, verts=mane, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
bm.normal_update(); lt = BVHTree.FromBMesh(bm)
SKY = [Vector((np.cos(a) * np.cos(e), np.sin(a) * np.cos(e), np.sin(e))) for e in (-0.25, 0.15, 0.6, 1.2) for a in np.arange(0, 6.28, 0.52)]
hid = []                                          # inner walls: nothing outside can see them
for f in bm.faces:
    c = f.calc_center_median() + f.normal * 0.002
    if not any(d.dot(f.normal) > 0.05 and lt.ray_cast(c, d)[0] is None for d in SKY):
        hid.append(f)
bmesh.ops.delete(bm, geom=hid, context="FACES")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
bm.to_mesh(low.data); bm.free()
muz_low = np.array([muz[kt.find(v.co)[1]] for v in low.data.vertices])
low.vertex_groups.clear(); fg = low.vertex_groups.new(name="_face")
for i, x in enumerate(muz_low):
    fg.add([i], float(x), "REPLACE")
for p in low.data.polygons:
    p.use_smooth = True
print("[head] skin", len(low.data.polygons), "hidden dropped", len(hid))


def inside(co, depth):
    hit, n, _, dist = body.find_nearest(co)
    return hit is not None and (co - hit).dot(n) < 0 and dist > depth and co.z < 1.56


for o, mzs in ((hi, muz), (low, muz_low)):       # the mane always lies ON the jacket, never through it, all the way round
    for v, mz in zip(o.data.vertices, mzs):
        c = v.co
        band = min(1.0, max(0.0, (1.62 - c.z) / 0.04))
        if mz > 0.05 or band <= 0 or (abs(c.x) < 0.10 and -0.10 < c.y < 0.05):
            continue
        hit, n, _, dist = body.find_nearest(c)
        sd = dist if (c - hit).dot(n) > 0 else -dist
        if -0.07 < sd < 0.028:
            v.co = c.lerp(hit + n * (0.030 + 0.2 * (sd + 0.07)), band)
bm = bmesh.new(); bm.from_mesh(low.data); bm.verts.ensure_lookup_table()   # settle the mane where it lies on the shoulders: no wings
rest = [v for v, mz in zip(bm.verts, muz_low) if mz < 0.05 and v.co.z < 1.72]
for it in range(14):
    bmesh.ops.smooth_vert(bm, verts=rest, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for v in rest:
        hit, n, _, dist = body.find_nearest(v.co)
        sd = dist if (v.co - hit).dot(n) > 0 else -dist
        if v.co.z < 1.60 and -0.07 < sd < 0.020 and not (abs(v.co.x) < 0.10 and -0.10 < v.co.y < 0.05):
            v.co = hit + n * 0.020
        elif v.co.y > 0.0 and abs(v.co.x) > 0.12 and 0.045 < sd < 0.12 and v.co.z < 1.58:
            v.co = hit + n * (0.045 + (sd - 0.045) * 0.85)     # lie down
buried = {v for v in bm.verts if inside(v.co, 0.012)}
bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(v in buried for v in f.verts)], context="FACES")
seen, crumbs = set(), []                          # loose specks
for f in bm.faces:
    if f in seen:
        continue
    q, isl = [f], []; seen.add(f)
    while q:
        c = q.pop(); isl.append(c)
        for e in c.edges:
            for o in e.link_faces:
                if o not in seen:
                    seen.add(o); q.append(o)
    if len(isl) < 40:
        crumbs += isl
bmesh.ops.delete(bm, geom=crumbs, context="FACES")
bm.to_mesh(low.data); bm.free()
bpy.ops.object.select_all(action="DESELECT")
low.select_set(True); bpy.context.view_layer.objects.active = low
vg = low.vertex_groups.new(name="_dec")           # eyes, nose, mouth keep twice the detail of the mane
for v in low.data.vertices:
    fw = max([g.weight for g in v.groups if g.group == 0] or [0.0])
    vg.add([v.index], 1.0 - 0.7 * fw, "REPLACE")
tris = lambda: sum(len(p.vertices) - 2 for p in low.data.polygons)
for _ in range(4):
    if tris() <= TRIS * 1.02:
        break
    dm = low.modifiers.new("dec", "DECIMATE"); dm.ratio = max(0.05, TRIS / tris()); dm.vertex_group = "_dec"
    bpy.ops.object.modifier_apply(modifier="dec")
low.vertex_groups.remove(low.vertex_groups["_dec"])
for l in list(low.data.uv_layers):
    low.data.uv_layers.remove(l)
low.data.uv_layers.new(name="UVMap")
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=1.25, island_margin=0.003)
bpy.ops.object.mode_set(mode="OBJECT")

# --- bake ------------------------------------------------------------------------------------------------------------
gm = bpy.data.materials.new("M_Sheru_Head"); gm.use_nodes = True
low.data.materials.clear(); low.data.materials.append(gm)
gn = gm.node_tree; bsdf = next(n for n in gn.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Roughness"].default_value = 0.9
sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 1; sc.cycles.device = "CPU"
sc.render.bake.use_selected_to_active = True; sc.render.bake.cage_extrusion = 0.035; sc.render.bake.max_ray_distance = 0.09
sc.render.bake.margin = 8; sc.render.bake.use_clear = False   # texels the rays miss stay fur-coloured, not black
hi.select_set(True); low.select_set(True); bpy.context.view_layer.objects.active = low
nodes = {}
for name, kind, space in (("head_albedo", "EMIT", "sRGB"), ("head_normal", "NORMAL", "Non-Color")):
    im = bpy.data.images.new(name, SIZE, SIZE); im.colorspace_settings.name = space
    im.generated_color = (0.62, 0.55, 0.45, 1) if kind == "EMIT" else (0.5, 0.5, 1, 1)
    t = gn.nodes.new("ShaderNodeTexImage"); t.image = im; gn.nodes.active = t; nodes[kind] = t
    bpy.ops.object.bake(type=kind)
    im.filepath_raw = os.path.join(D, name + ".png"); im.file_format = "PNG"; im.save()
    if kind == "EMIT":                            # the same face without the scar (Chota Sheru, Dada ji)
        hurt = np.ones((h, w), bool); gy, gx = np.mgrid[0:h, 0:w]
        for (x0, y0), (x1, y1) in (((264, 202), (281, 232)), ((281, 232), (292, 256)), ((294, 280), (302, 304)), ((302, 304), (304, 334))):
            q = np.clip(((gx - x0) * (x1 - x0) + (gy - y0) * (y1 - y0)) / ((x1 - x0) ** 2 + (y1 - y0) ** 2), 0, 1)
            hurt &= np.hypot(gx - x0 - q * (x1 - x0), gy - y0 - q * (y1 - y0)) > 5
        IM2 = to_image("p_front_clean", warp(fill(ref, hurt), FRONT))
        for n_ in nt.nodes:
            if n_.type == "TEX_IMAGE" and n_.image == IMGS["front"]: n_.image = IM2
        im2 = bpy.data.images.new("head_clean", SIZE, SIZE); im2.generated_color = (0.62, 0.55, 0.45, 1); t.image = im2
        bpy.ops.object.bake(type=kind); im2.scale(1024, 1024)
        im2.filepath_raw = os.path.join(ROOT, "assets/characters/sheru/head_clean.png"); im2.file_format = "PNG"; im2.save(); t.image = im
gn.links.new(nodes["EMIT"].outputs[0], bsdf.inputs["Base Color"])
nm = gn.nodes.new("ShaderNodeNormalMap"); gn.links.new(nodes["NORMAL"].outputs[0], nm.inputs["Color"])
gn.links.new(nm.outputs[0], bsdf.inputs["Normal"])

# --- swap on the rig -------------------------------------------------------------------------------------------------
old = bpy.data.objects["Sheru_Body"]              # keep hands, claws, cuffs, tail; drop every part that hangs on the head
names = {g.index: g.name for g in old.vertex_groups}
bm = bmesh.new(); bm.from_mesh(old.data); dl = bm.verts.layers.deform.active
seen, drop = set(), []
for v in bm.verts:
    if v in seen:
        continue
    q, isl, wsum = [v], [], {}; seen.add(v)
    while q:
        c = q.pop(); isl.append(c)
        for i, x in c[dl].items():
            wsum[names[i]] = wsum.get(names[i], 0) + x
        for e in c.link_edges:
            o = e.other_vert(c)
            if o not in seen:
                seen.add(o); q.append(o)
    if wsum and max(wsum, key=wsum.get).split(":")[-1] in ("Head", "Neck", "HeadTop_End", "Spine2"):   # Spine2 = a torn lapel-pin scrap
        drop += isl
bmesh.ops.delete(bm, geom=drop, context="VERTS")
bm.to_mesh(old.data); bm.free()
bpy.data.objects.remove(bpy.data.objects["Sheru_ChestMane"])   # the new mane covers the open collar

import sys
sys.path.insert(0, os.path.join(ROOT, "tools"))
import sheru_paws
TAIL = sheru_paws.build(rig, old, ROOT)

gh, gnk, gs = (low.vertex_groups.new(name="mixamorig:" + b) for b in ("Head", "Neck", "Spine2"))
for v in low.data.vertices:                       # face and crown follow the head; the hanging mane drapes on the chest
    fw = max([g.weight for g in v.groups if g.group == 0] or [0.0])
    t = min(1.0, max(0.0, (v.co.z - 1.40) / 0.21)); t = max(fw, t * t * (3 - 2 * t))
    neck = 2 * t * (1 - t) * 0.6
    for gr, x in ((gh, t - neck / 2), (gnk, neck), (gs, 1 - t - neck / 2)):
        if x > 0.001:
            gr.add([v.index], x, "REPLACE")
low.vertex_groups.remove(low.vertex_groups["_face"])

# --- hair strands + whiskers: alpha cards cut from the artwork's own mane ---------------------------------------------------
rng = np.random.default_rng(7)
TW, TH = 1024, 1024                               # 4 locks side by side, last 16 px column = whisker colour
yy, xx = np.mgrid[0:TH, 0:TW]
lum, alpha = np.full((TH, TW), 0.92), np.zeros((TH, TW))
t = yy[:, 0] / TH
for lock in range(4):
    tip = rng.uniform(0.35, 0.65)
    for _ in range(95):                           # many fine hairs that gather into a soft point
        x0 = np.clip(rng.normal(0, 0.20), -0.42, 0.42); start = rng.uniform(0, 0.22) + 0.25 * abs(x0); end = 0.93 - 1.1 * abs(x0) * rng.uniform(0.7, 1.2) - rng.uniform(0, 0.12); wd = rng.uniform(0.005, 0.010)
        cx = (lock + 0.5 + x0 * (1 - 0.80 * t ** 1.3) + (tip - 0.5) * t ** 2 * 0.6 + 0.035 * np.sin(t * 5 + lock * 1.7)) * 252
        half = wd * 252 * np.clip((t - start) / 0.10, 0, 1) * np.clip((end - t) / max(0.1, end - start), 0, 1) ** 0.6
        a = np.clip(half[:, None] - np.abs(xx - cx[:, None]) + 0.5, 0, 1) * (half[:, None] > 0.15)
        lum = lum * (1 - a) + a * rng.uniform(0.80, 1.0); alpha = np.maximum(alpha, a)
art_ = src.pixels[:]                              # the strands themselves: long locks cut from the artwork, brightness only
art_ = np.array(art_, np.float32).reshape(h, w, 4)[::-1, :, :3].mean(2)
for lock, (px_, py_, pw_, ph_) in enumerate(((1010, 200, 62, 270), (1165, 200, 62, 270), (75, 330, 56, 220), (720, 230, 62, 250))):
    pt = art_[py_:py_ + ph_, px_:px_ + pw_]; pt = pt / np.maximum(blur(pt[..., None], 14)[..., 0], 0.05)
    gy, gx = np.linspace(0, ph_ - 1.01, TH), np.linspace(0, pw_ - 1.01, 252); iy, ix = gy.astype(int), gx.astype(int); fy, fx = (gy - iy)[:, None], (gx - ix)[None]
    big = (pt[iy][:, ix] * (1 - fx) + pt[iy][:, ix + 1] * fx) * (1 - fy) + (pt[iy + 1][:, ix] * (1 - fx) + pt[iy + 1][:, ix + 1] * fx) * fy
    lum[:, lock * 252:lock * 252 + 252] = np.clip((0.90 + 0.35 * (np.clip(big, 0.6, 1.3) - 1)) * lum[:, lock * 252:lock * 252 + 252], 0.2, 1)
rgb = np.repeat(lum[..., None], 3, 2)              # strand shading only; colour comes from the vertices
rgb[:, 1008:], alpha[:, 1008:] = 1, 1
him = bpy.data.images.new("head_hair", TW, TH, alpha=True)
him.pixels.foreach_set(np.dstack([rgb, alpha])[::-1].astype(np.float32).ravel())
him.filepath_raw = os.path.join(D, "head_hair.png"); him.file_format = "PNG"; him.save()
hm = bpy.data.materials.new("M_Sheru_Hair"); hm.use_nodes = True
hb = next(n for n in hm.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); hb.inputs["Roughness"].default_value = 0.9
ht = hm.node_tree.nodes.new("ShaderNodeTexImage"); ht.image = him
hm.node_tree.links.new(ht.outputs[0], hb.inputs["Base Color"]); hm.node_tree.links.new(ht.outputs[1], hb.inputs["Alpha"])
tree = BVHTree.FromPolygons([v.co for v in low.data.vertices], [p.vertices[:] for p in low.data.polygons])
vs, fs, uv, nrm, col = [], [], [], [], []
hk = mathutils.kdtree.KDTree(len(hi.data.vertices))
for v in hi.data.vertices:
    hk.insert(v.co, v.index)
hk.balance()


def strip(pts, side, widths, u0, u1, n, tint=None):
    b = len(vs)
    for i, (p, wd) in enumerate(zip(pts, widths)):
        vs.extend([p - side * wd, p + side * wd]); nrm.extend([n, n])
        cc = tint if tint is not None else FUR[hk.find(p)[1]] * jitter * (0.86 + 0.24 * i / (len(pts) - 1))   # shaded root, light tip
        col.extend([cc, cc])
        uv.extend([(u0, 1 - i / (len(pts) - 1)), (u1, 1 - i / (len(pts) - 1))])
    for i in range(len(pts) - 1):
        fs.append((b + 2 * i, b + 2 * i + 2, b + 2 * i + 3, b + 2 * i + 1))


polys = [p for p in low.data.polygons if p.area > 1e-6 and not (p.normal.z > 0.55 and p.center.z < 1.62 and p.center.y < 0.0) and p.normal.z > -0.35 and p.center.z > 1.36
         and not (p.center.y < -0.10 and p.center.z > 1.53 and abs(p.center.x) < 0.125)       # face
         and not (abs(p.center.x) > 0.10 and p.center.z > 1.80 and p.center.y < 0.02)]        # ears
ec = {}
for p in low.data.polygons:
    for k in p.edge_keys: ec[k] = ec.get(k, 0) + 1
rim = mathutils.kdtree.KDTree(sum(1 for c in ec.values() if c == 1) + 1); rim.insert(Vector((0, 0, 9)), 0)
for k, c in ec.items():
    if c == 1: rim.insert((low.data.vertices[k[0]].co + low.data.vertices[k[1]].co) / 2, 1)
rim.balance()                                     # the baked photo fur carries the mane; locks mostly soften its lower edge
area = np.array([p.area * (7.0 if rim.find(p.center)[2] < 0.07 else 1.0) for p in polys])
for p in rng.choice(polys, CARDS, replace=False, p=area / area.sum()):
    n = p.normal.copy()
    hit = tree.ray_cast(p.center + n * 0.004, n)[0]
    if hit is not None and (hit - p.center).length < 0.05:
        continue                                  # buried fold
    d = Vector((0.25 * p.center.x, 0.55 if p.center.z > 1.86 else 0.12 * (p.center.y > 0), -1.0))
    quiff = p.center.z > 1.86 and p.center.y < 0.06   # the crown stands up and sweeps back
    if quiff:
        d = Vector((0.8 * p.center.x, 1.0, 0.25))
    d = (d - n * d.dot(n)).normalized(); jitter = rng.uniform(0.95, 1.07)
    sd = n.cross(d).normalized(); L = rng.uniform(0.08, 0.11) if quiff else rng.uniform(0.13, 0.20); wd = rng.uniform(0.020, 0.032)
    off = False
    pts, q0, dd = [p.center + n * 0.001], p.center.copy(), d.copy()
    lifts = (0.007, 0.014) if quiff else (0.005, 0.007, 0.010)
    if rim.find(p.center)[2] < 0.05 and p.center.z < 1.60:
        L *= 0.62                                 # short, soft ends along the hem of the mane
    for lift in lifts:                   # follow the mane, tips stand off a little
        q0 = q0 + dd * L / len(lifts)
        near, nn, _, _ = tree.find_nearest(q0)
        if near is not None and (near - q0).length > 0.014 and q0.z < 1.60:   # past the edge of the mane: hang down over the jacket
            on, bn, _, _ = body.find_nearest(q0); off = off or (q0.y < 0.08 and abs(q0.x) > 0.05)
            q0 = on + bn * 0.030                    # clear of the lapels: nothing leaks through the shoulder
        elif near is not None and (near - q0).length < 0.05:
            q0 = near + (nn if nn.dot(n) > 0.2 else n) * lift
        elif near is not None:
            q0 = near + (q0 - near).normalized() * 0.03   # past the edge of the mane: hang close, no loose feathers
        pts.append(q0.copy())
    if off:
        continue                                  # over the lapels: only a loose scrap would show
    k = int(rng.integers(4)) * 252 / TW
    strip(pts, sd, (wd * 0.8, wd, wd, wd * 0.8)[:len(pts)], k, k + 252 / TW, n)
tail0 = len(vs)
for i in range(26):                               # soft tuft at the tail tip
    a = rng.uniform(0, 6.28); out_ = (TAIL[1].orthogonal().normalized() * np.cos(a) + TAIL[1].cross(TAIL[1].orthogonal().normalized()) * np.sin(a)); L = rng.uniform(0.11, 0.17); c0 = TAIL[0] - TAIL[1] * rng.uniform(0.07, 0.13)
    p0 = c0 + out_ * 0.012; p1 = c0 + out_ * rng.uniform(0.030, 0.044) + TAIL[1] * L * 0.5; p2 = c0 + out_ * rng.uniform(0.0, 0.014) + TAIL[1] * L
    k = int(rng.integers(4)) * 252 / TW
    strip([p0, p1, p2], out_.cross(TAIL[1]), (0.016, 0.022, 0.012), k, k + 252 / TW, out_, np.array([0.60, 0.50, 0.38]) * rng.uniform(0.85, 1.05))
tail1 = len(vs)
for sx in (-1, 1):                                # whiskers: 7 a side, fanning out and drooping
    for i in range(7):
        rx, rz = 0.052 + 0.010 * (i % 3), 1.655 - 0.010 * (i // 3) - 0.004 * (i % 3)
        root, n, _, _ = tree.ray_cast(Vector((sx * rx, -1, rz)), Vector((0, 1, 0)))
        if root is None:
            continue
        L = rng.uniform(0.09, 0.13); up = 0.012 - 0.006 * i
        pts = [root + Vector((sx * L * u, 0.040 * u ** 2, 1.6 * up * u - (0.6 * up + 0.026) * u ** 2)) for u in (0, 0.2, 0.4, 0.6, 0.8, 1)]   # a soft arc
        strip(pts, Vector((0, 0, 1)), (0.0007, 0.00065, 0.0006, 0.0005, 0.0003, 0.0001), 1012 / TW, 1020 / TW, Vector((0, -1, 0)), (0.9, 0.87, 0.8))
me = bpy.data.meshes.new("Sheru_Hair"); me.from_pydata(vs, [], fs)
ul = me.uv_layers.new(name="UVMap")
for l in me.loops:
    ul.data[l.index].uv = uv[l.vertex_index]
for pl in me.polygons:
    pl.use_smooth = True
me.normals_split_custom_set_from_vertices(nrm)
me.materials.append(hm)
ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
for i, c in enumerate(col):
    ca.data[i].color = (*[float(min(1, x)) for x in c], 1.0)
me.color_attributes.active_color = ca
hair = bpy.data.objects.new("Sheru_Hair", me); bpy.context.collection.objects.link(hair)
kd = __import__("mathutils").kdtree.KDTree(len(low.data.vertices))
for v in low.data.vertices:
    kd.insert(v.co, v.index)
kd.balance()
gn2 = [hair.vertex_groups.new(name=g.name) for g in low.vertex_groups]
hips = next(b.name for b in rig.data.bones if b.name.endswith("Hips")); gt = hair.vertex_groups.get(hips) or hair.vertex_groups.new(name=hips)
for i, c in enumerate(vs):
    if tail0 <= i < tail1:
        gt.add([i], 1.0, "REPLACE"); continue
    for g in low.data.vertices[kd.find(c)[1]].groups:
        gn2[g.group].add([i], g.weight, "REPLACE")
hair.parent = rig; hair.matrix_parent_inverse = rig.matrix_world.inverted()
hair.modifiers.new("Armature", "ARMATURE").object = rig
low.parent = rig; low.matrix_parent_inverse = rig.matrix_world.inverted()
low.modifiers.new("Armature", "ARMATURE").object = rig
bpy.data.objects.remove(hi)
bt = bpy.data.objects["Sheru_BodyUnder"].data.materials[0].node_tree               # hands + tail: white fur → the new head's cream (exports as baseColorFactor)
bb = next(n for n in bt.nodes if n.type == "BSDF_PRINCIPLED")
mx = bt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs[0].default_value = 1.0
bt.links.new(bb.inputs["Base Color"].links[0].from_socket, mx.inputs[6]); mx.inputs[7].default_value = (0.80, 0.70, 0.56, 1)
bt.links.new(mx.outputs[2], bb.inputs["Base Color"])
count = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons)
keepers = [rig, old, bpy.data.objects["Sheru_BodyUnder"], low, hair]
total = sum(count(o) for o in keepers[1:])
print("TRIS", {o.name: count(o) for o in keepers[1:]}, "total", total)
assert total < 21500 and all(v.groups for v in low.data.vertices), "over budget or unweighted verts"
import sys
rig.data.pose_position = "REST"
bpy.context.view_layer.update()
sys.path.insert(0, os.path.join(ROOT, "tools"))
import sheru_muscle
sheru_muscle.apply(rig, keepers[1:])
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(D, "sheru_v3.blend"))
rig.animation_data.action = None
rig.data.pose_position = "POSE"
bpy.ops.object.select_all(action="DESELECT")
for o in keepers:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets", "characters", "sheru", "sheru.glb"), export_format="GLB",
    use_selection=True, export_skins=True, export_animations=True, export_animation_mode="NLA_TRACKS", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_apply=False)
print("WROTE sheru.glb")
