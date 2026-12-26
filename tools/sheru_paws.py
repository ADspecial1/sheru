"""Sheru's hands (palm, four loosely curled fingers, thumb, short claws, white shirt cuff) + tail, in fur taken from the owner's
head artwork. Called by sheru_head.py; the hands turn with the hand bones (the rig has no finger bones)."""
import os
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector

TRIS = 1100      # each hand


def _hand():
    """Left hand: x = along the arm, -y = thumb side, z = back of the hand. Metres, wrist at 0."""
    bm = bmesh.new()

    def ball(c, r, sq=(1, 1, 1)):
        bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0, matrix=Matrix.Translation(c) @ Matrix.Diagonal((r * sq[0], r * sq[1], r * sq[2], 1)))

    def limb(a, b, ra, rb):
        n = max(3, int((b - a).length / 0.004))
        for i in range(n + 1):
            ball(a.lerp(b, i / n), ra + (rb - ra) * i / n)

    limb(Vector((-0.045, 0, 0)), Vector((0.015, 0, 0)), 0.034, 0.036)            # wrist
    for y in np.linspace(-0.034, 0.034, 5):                                     # palm
        limb(Vector((0.012, y * 0.75, 0)), Vector((0.098 - abs(y) * 0.25, y, 0.002)), 0.027, 0.023)
    tips = []
    for y, L, w in ((-0.037, 0.95, 0.0165), (-0.0125, 1.06, 0.0172), (0.0125, 1.0, 0.0165), (0.036, 0.82, 0.0148)):
        p, ang = Vector((0.104 - abs(y + 0.008) * 0.28, y, 0.003)), 0.0
        ball(p, w * 1.22)
        for seg, bend in ((0.046, 28), (0.034, 48), (0.024, 38)):
            ang += np.radians(bend)
            q = p + Vector((np.cos(ang), y * 0.25, -np.sin(ang))) * seg * L
            limb(p, q, w, w * 0.94); ball(q, w * 1.02); p = q
        tips.append((p.copy(), Vector((np.cos(ang), 0, -np.sin(ang))), w))
    a, b, c, d = Vector((0.022, -0.030, -0.006)), Vector((0.056, -0.062, -0.020)), Vector((0.086, -0.062, -0.040)), Vector((0.104, -0.050, -0.056))
    limb(a, b, 0.024, 0.0185); limb(b, c, 0.0185, 0.0168); limb(c, d, 0.0168, 0.0150)
    tips.append((d, (d - c).normalized(), 0.0150))
    me = bpy.data.meshes.new("hand"); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new("hand", me); bpy.context.collection.objects.link(ob)
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    me.remesh_voxel_size = 0.0028; bpy.ops.object.voxel_remesh()
    md = ob.modifiers.new("s", "SMOOTH"); md.factor = 0.5; md.iterations = 4; bpy.ops.object.modifier_apply(modifier="s")
    md = ob.modifiers.new("d", "DECIMATE"); md.ratio = TRIS / sum(len(p.vertices) - 2 for p in ob.data.polygons); bpy.ops.object.modifier_apply(modifier="d")
    bm = bmesh.new(); bm.from_mesh(ob.data); k = bm.loops.layers.float_color.new("kind")
    for f in bm.faces:
        for l in f.loops: l[k] = (0, 0, 0, 1)

    def add(fn, col):
        had = set(bm.faces); fn()
        for f in bm.faces:
            if f not in had:
                f.smooth = True
                for l in f.loops: l[k] = col
    for p, dr, w in tips:                                                       # claws: short, dark, from the finger tip
        at = p + dr * (w + 0.004) + Vector((0, 0, 0.002))
        add(lambda: bmesh.ops.create_cone(bm, cap_ends=False, segments=6, radius1=0.0055, radius2=0.0004, depth=0.018, matrix=Matrix.Translation(at) @ dr.to_track_quat("Z", "Y").to_matrix().to_4x4()), (1, 0, 0, 1))
    rot = Vector((1, 0, 0)).to_track_quat("Z", "Y").to_matrix().to_4x4()
    add(lambda: bmesh.ops.create_cone(bm, cap_ends=False, segments=20, radius1=0.043, radius2=0.041, depth=0.060, matrix=Matrix.Translation((-0.014, 0, 0)) @ rot), (0, 1, 0, 1))
    bm.to_mesh(ob.data); bm.free()
    for p in ob.data.polygons: p.use_smooth = True
    return ob


def build(rig, old, root):
    J = {b.name.split(":")[-1]: rig.matrix_world @ b.head_local for b in rig.data.bones}
    # keep only the tail of the old body
    names = {g.index: g.name.split(":")[-1] for g in old.vertex_groups}
    bm = bmesh.new(); bm.from_mesh(old.data); dl = bm.verts.layers.deform.active; seen, drop = set(), []
    for v in bm.verts:
        if v in seen: continue
        q, isl, ws = [v], [], {}; seen.add(v)
        while q:
            c = q.pop(); isl.append(c)
            for i, x in c[dl].items(): ws[names[i]] = ws.get(names[i], 0) + x
            for e in c.link_edges:
                o = e.other_vert(c)
                if o not in seen: seen.add(o); q.append(o)
        if ws and "Hand" in max(ws, key=ws.get) or ws and "Arm" in max(ws, key=ws.get): drop += isl
    bmesh.ops.delete(bm, geom=drop, context="VERTS")
    k = bm.loops.layers.float_color.new("kind")
    for f in bm.faces:
        for l in f.loops: l[k] = (0, 0, 0, 1)
    bm.to_mesh(old.data); bm.free()
    old.data.transform(old.matrix_world); mw = old.matrix_world.copy()
    L = _hand(); R = L.copy(); R.data = L.data.copy(); bpy.context.collection.objects.link(R)
    for o, s, n in ((L, 1, "LeftHand"), (R, -1, "RightHand")):
        h = J[n]
        o.data.transform(Matrix.Translation(h) @ Matrix.Diagonal((s * 1.10, 1.10, 1.10, 1)))
        if s < 0: o.data.flip_normals()
        o.data.transform(mw.inverted()); o.matrix_world = mw
        o.vertex_groups.new(name="mixamorig:" + n).add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    old.data.transform(mw.inverted())
    for me in (old.data, L.data, R.data): me.materials.clear()
    bpy.ops.object.select_all(action="DESELECT")
    for o in (L, R, old): o.select_set(True)
    bpy.context.view_layer.objects.active = old; bpy.ops.object.join()
    for l in list(old.data.uv_layers): old.data.uv_layers.remove(l)
    old.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.2, island_margin=0.006); bpy.ops.object.mode_set(mode="OBJECT")
    # fur patch from the artwork's bust, mirrored so it tiles
    src = bpy.data.images.load(os.path.join(root, "art/head_v3/ref.png")); w, h = src.size
    a = np.array(src.pixels[:], np.float32).reshape(h, w, 4)[::-1, :, :3][505:570, 1010:1110]
    k_ = np.exp(-2 * (np.pi * 6) ** 2 * (np.fft.fftfreq(a.shape[0])[:, None] ** 2 + np.fft.fftfreq(a.shape[1])[None] ** 2))
    a = a / np.maximum(np.fft.ifft2(np.fft.fft2(a, axes=(0, 1)) * k_[..., None], axes=(0, 1)).real, 0.05); a = 1 + 0.28 * (a / a.mean((0, 1)) - 1); a = a * np.array([0.80, 0.735, 0.645])
    a = np.concatenate([a, a[:, ::-1]], 1); a = np.concatenate([a, a[::-1]], 0)
    fur = bpy.data.images.new("paw_fur", a.shape[1], a.shape[0]); fur.pixels = np.dstack([np.clip(a, 0, 1), np.ones(a.shape[:2])]).astype(np.float32).ravel(); fur.pack()
    m = bpy.data.materials.new("M_Sheru_Paw"); m.use_nodes = True; nt = m.node_tree; N, link = nt.nodes.new, nt.links.new
    bs = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"); bs.inputs["Roughness"].default_value = 0.9
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    tc = N("ShaderNodeNewGeometry"); mp = N("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (11, 11, 11); link(tc.outputs["Position"], mp.inputs[0])
    t = N("ShaderNodeTexImage"); t.image = fur; t.projection = "BOX"; t.projection_blend = 0.4; link(mp.outputs[0], t.inputs[0])
    vc = N("ShaderNodeVertexColor"); vc.layer_name = "kind"; sp = N("ShaderNodeSeparateColor"); link(vc.outputs[0], sp.inputs[0])

    def mix(fac, a_, b_, mode="MIX"):
        x = N("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = mode
        for sk, v in ((x.inputs[0], fac), (x.inputs[6], a_), (x.inputs[7], b_)):
            if hasattr(v, "links"): link(v, sk)
            else: sk.default_value = v
        return x.outputs[2]
    col = mix(sp.outputs[0], t.outputs[0], (0.035, 0.028, 0.024, 1)); col = mix(sp.outputs[1], col, (0.80, 0.80, 0.79, 1))
    ao = N("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = 0.03; ao.samples = 32
    g = N("ShaderNodeGamma"); g.inputs[1].default_value = 1.3; link(ao.outputs["Color"], g.inputs[0])
    col = mix(1.0, col, g.outputs[0], "MULTIPLY")
    em = N("ShaderNodeEmission"); link(col, em.inputs[0]); link(em.outputs[0], out.inputs[0])
    old.data.materials.append(m)
    for p in old.data.polygons: p.material_index = 0
    im = bpy.data.images.new("paw_albedo", 1024, 1024); bt = N("ShaderNodeTexImage"); bt.image = im; nt.nodes.active = bt
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; keep = sc.render.bake.use_selected_to_active; sc.render.bake.use_selected_to_active = False; sc.cycles.samples = 8
    others = [o for o in bpy.data.objects if o.type == "MESH" and o is not old and not o.hide_render]
    for o in others: o.hide_render = True
    bpy.ops.object.select_all(action="DESELECT"); old.select_set(True); bpy.context.view_layer.objects.active = old
    bpy.ops.object.bake(type="EMIT")
    for o in others: o.hide_render = False
    sc.render.bake.use_selected_to_active = keep; sc.cycles.samples = 1
    im.filepath_raw = os.path.join(root, "art/head_v3/paw_albedo.png"); im.file_format = "PNG"; im.save()
    link(bs.outputs[0], out.inputs[0]); link(bt.outputs[0], bs.inputs["Base Color"])
    old.data.color_attributes.remove(old.data.color_attributes["kind"])
    tail = [old.matrix_world @ v.co for v in old.data.vertices]
    tip = max((p for p in tail if abs(p.x) < 0.2 and p.z < 0.7), key=lambda p: p.y - 0.5 * p.z)   # tail tip + direction, for the tuft
    near = [p for p in tail if 0.16 < (p - tip).length < 0.24]
    return tip, (tip - sum(near, Vector()) / len(near)).normalized()
