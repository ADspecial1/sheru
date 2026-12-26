"""H2: Sheru's tailored body. Fits the TRELLIS suit (art/body_v4/trellis/T5.glb, a heavyweight build in an A-pose) to the shared rig.

Each source bone segment maps onto the matching rig bone (turn + stretch), blended with heat weights, so the arms-down
model lands in the rig's T-pose. Then the old puffy Suit_Ref / BodyUnder are shrunk onto it: make_wardrobe.py builds every
other outfit from Suit_Ref, so they all get the slim cut.
  in : art/wardrobe/sheru_base.blend (read-only), art/body_v4/trellis/T5.glb
  out: art/wardrobe/sheru_base_slim.blend (+ Fit_Top, Fit_Bot, Fit_Shoe), assets/characters/sheru/suit_map.png
       (R shade, G leather, B gold)
Then: blender -b art/wardrobe/sheru_base_slim.blend -P tools/make_wardrobe.py -- .   and   … -P tools/sheru_head.py
Run: blender -b art/wardrobe/sheru_base.blend -P tools/sheru_suit.py
"""
import os
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
K = 1.86            # source units (1 = head to toe) -> metres
#        source z, width, depth: one smooth curve, so the build has no lumps (sheru_muscle.py only moves the joints)
TORSO = [(-0.05, 1.13, 1.18), (0.09, 0.99, 1.08), (0.20, 1.22, 1.26), (0.30, 1.30, 1.32), (0.38, 1.10, 1.15)]
ARM, LEG = 1.34, 1.24  # limb thickness
TRIS = 10500
rig = bpy.data.objects["sheru_rig"]
rig.data.pose_position = "REST"
bpy.context.view_layer.update()
J = {b.name.replace("mixamorig:", ""): rig.matrix_world @ b.head_local for b in rig.data.bones}

before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "art/body_v4/trellis/T5.glb"))
new = [o for o in bpy.data.objects if o not in before]
fit = next(o for o in new if o.type == "MESH" and o.name != "Icosphere")
img = next(n.image for n in fit.data.materials[0].node_tree.nodes if n.type == "TEX_IMAGE" and n.outputs["Color"].links
           and n.outputs["Color"].links[0].to_socket.name == "Base Color")
fit.data.transform(fit.matrix_world); fit.parent = None; fit.matrix_world = Matrix.Identity(4); fit.name = "Fit"
for o in new:
    if o is not fit:
        bpy.data.objects.remove(o, do_unlink=True)
fit.data.uv_layers[0].name = "Suit"

# ---- shade / leather / gold map from the baked colours
w, h = img.size
px = np.array(img.pixels[:], np.float32).reshape(h, w, 4)[..., :3]
mx, mn = px.max(2), px.min(2)
sat = (mx - mn) / np.maximum(mx, 1e-3)
hue_y = (px[..., 1] - px[..., 2]) / np.maximum(px[..., 0] - px[..., 2], 1e-3)   # 0 red … 1 yellow
gold = (sat > 0.3) & (hue_y > 0.45) & (mx > 0.35)
leather = ((sat > 0.35) & ~gold) | (mx < 0.12)
white = np.median(mx[(sat < 0.12) & (mx > 0.5)])
shade = np.clip(np.where(leather | gold, 0.55 + mx * 0.6, (mx / white) ** 1.3), 0.4, 1.0)
out = np.ones((h, w, 4), np.float32); out[..., 0] = shade; out[..., 1] = leather; out[..., 2] = gold
out = out.reshape(h // 2, 2, w // 2, 2, 4).mean((1, 3))
rows = (np.arange(h // 2) / 0.875).astype(int)
new_ = np.ones_like(out); new_[rows < h // 2] = out[rows[rows < h // 2]]; out = new_
for d_ in fit.data.uv_layers["Suit"].data:
    d_.uv.y *= 0.875
m = bpy.data.images.new("suit_map", w // 2, h // 2, alpha=False); m.colorspace_settings.name = "Non-Color"
m.pixels = out.ravel(); m.filepath_raw = os.path.join(ROOT, "assets/characters/sheru/suit_map.png"); m.file_format = "PNG"; m.save()

# ---- weld, drop head + hands
bm = bmesh.new(); bm.from_mesh(fit.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
P = np.array([v.co for v in bm.verts])


def mid(mask):
    q = P[mask]
    return Vector((q.min(0) + q.max(0)) / 2)


def arm(s, x, z):
    """Middle of the sleeve near (x, z), cut square to the arm."""
    g, d = Vector((s * x, 0, z)), Vector((s * 0.138, 0, -0.243)).normalized()
    q = P - np.array((g.x, 0, g.z))
    c = mid((np.abs(q @ np.array(d)) < 0.009) & (np.hypot(q[:, 0], q[:, 2]) < 0.062) & (P[:, 0] * s > 0.13))
    return c


def leg(s, z):
    c = mid((np.abs(P[:, 2] - z) < 0.01) & (P[:, 0] * s > 0.004)); c.z = z; return c


ty = mid((np.abs(P[:, 2] - 0.2) < 0.02) & (np.abs(P[:, 0]) < 0.1)).y
C = lambda z: Vector((0, ty, z))
SEG = {"Hips": (C(0.0), C(0.09), J["Hips"] - Vector((0, 0, .06)), J["Spine"]), "Spine": (C(0.09), C(0.16), J["Spine"], J["Spine1"]),
       "Spine1": (C(0.16), C(0.24), J["Spine1"], J["Spine2"]), "Spine2": (C(0.24), C(0.335), J["Spine2"], J["Neck"]),
       "Neck": (C(0.335), C(0.40), J["Neck"], J["Neck"] + Vector((0, 0, .12)))}
for n, s in (("Left", 1), ("Right", -1)):
    sh, el, wr = Vector((s * 0.118, ty, 0.290)), arm(s, 0.190, 0.177), arm(s, 0.252, 0.062)
    hip, kn, an = leg(s, -0.06), leg(s, -0.236), leg(s, -0.43)
    hip.z = 0.01
    SEG[n + "Shoulder"] = (Vector((s * 0.04, ty, 0.31)), sh, J[n + "Shoulder"], J[n + "Arm"])
    SEG[n + "Arm"] = (sh, el, J[n + "Arm"], J[n + "ForeArm"])
    SEG[n + "ForeArm"] = (el, wr, J[n + "ForeArm"], J[n + "Hand"] + Vector((s * .02, 0, 0)))
    SEG[n + "UpLeg"] = (hip, kn, J[n + "UpLeg"], J[n + "Leg"])
    SEG[n + "Leg"] = (kn, an, J[n + "Leg"], J[n + "Foot"] + Vector((0, 0, .02)))
    SEG[n + "Foot"] = (an, an + Vector((0, -0.05, -0.05)), J[n + "Foot"] + Vector((0, 0, .02)), J[n + "Foot"] + Vector((0, -.093, -.073)))
    d = (wr - el).normalized()
    dead = [v for v in bm.verts if (v.co - wr).dot(d) > 0.030 and v.co.x * s > 0.2]
    bmesh.ops.delete(bm, geom=dead, context="VERTS")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > 0.378 or (v.co.z > 0.345 and Vector((v.co.x, v.co.y - ty)).length < 0.03)], context="VERTS")
bm.to_mesh(fit.data); bm.free()

# ---- heat weights in the source pose
ad = bpy.data.armatures.new("src"); src = bpy.data.objects.new("src", ad); bpy.context.collection.objects.link(src)
bpy.ops.object.select_all(action="DESELECT")
bpy.context.view_layer.objects.active = src; src.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
for n, (a, b, _, _) in SEG.items():
    e = ad.edit_bones.new(n); e.head, e.tail = a, b
bpy.ops.object.mode_set(mode="OBJECT")
fit.select_set(True)
bpy.ops.object.parent_set(type="ARMATURE_AUTO")
W = np.zeros((len(fit.data.vertices), len(SEG)))
names = list(SEG)
for v in fit.data.vertices:
    for g in v.groups:
        W[v.index, names.index(fit.vertex_groups[g.group].name)] = g.weight
bare = W.sum(1) < 1e-4
print("[suit] verts", len(W), "no heat weight", int(bare.sum()))
V = np.array([v.co for v in fit.data.vertices])
mids = np.array([(a + b) / 2 for a, b, _, _ in SEG.values()])
for i in np.where(bare)[0]:
    W[i, np.argmin(((mids - V[i]) ** 2).sum(1))] = 1
E_ = np.array([e.vertices[:] for e in fit.data.edges])
for _ in range(20):   # soften the shoulder / armpit blend
    acc, cnt = W.copy(), np.ones(len(W))
    np.add.at(acc, E_[:, 0], W[E_[:, 1]]); np.add.at(acc, E_[:, 1], W[E_[:, 0]])
    np.add.at(cnt, E_[:, 0], 1); np.add.at(cnt, E_[:, 1], 1)
    W = acc / cnt[:, None]
W /= W.sum(1, keepdims=True)

R = np.zeros_like(V)
for k, (n, (a, b, c, d)) in enumerate(SEG.items()):
    u, t = (b - a), (d - c)
    q = u.normalized().rotation_difference(t.normalized()).to_matrix()
    ax = np.array(t.normalized())
    th = ARM if "Arm" in n else (LEG if "Leg" in n else (1.12 if "Foot" in n else 1.0))
    p = (V - np.array(a)) @ np.array(q).T * K
    if n in ("Hips", "Spine", "Spine1", "Spine2", "Neck"):
        TT = np.array(TORSO)
        p[:, 0] *= np.interp(V[:, 2], TT[:, 0], TT[:, 1]); p[:, 1] *= np.interp(V[:, 2], TT[:, 0], TT[:, 2])
    else:
        p *= th
    al = p @ ax
    p += np.outer(al * (t.length / u.length / K / th - 1), ax)
    R += (p + np.array(c)) * W[:, k:k + 1]
for v, r in zip(fit.data.vertices, R):
    v.co = r
bpy.data.objects.remove(src, do_unlink=True)
fit.parent = None; fit.matrix_world = Matrix.Identity(4); fit.modifiers.clear(); fit.vertex_groups.clear()
print("[suit] fitted", R.min(0).round(2), R.max(0).round(2), {n: tuple(round(x, 3) for x in v[0]) for n, v in SEG.items() if "Left" in n})

bpy.context.view_layer.objects.active = fit
md = fit.modifiers.new("d", "DECIMATE"); md.ratio = TRIS / sum(len(p.vertices) - 2 for p in fit.data.polygons)
bpy.ops.object.modifier_apply(modifier="d")
fit.data.polygons.foreach_set("use_smooth", [True] * len(fit.data.polygons)); fit.data.update()

# ---- the coat's real front edge, height by height, and a clean shirt panel behind it (the scan's shirt is torn)
tree = BVHTree.FromObject(fit, bpy.context.evaluated_depsgraph_get())
EZ = np.linspace(0.93, 1.56, 43); EDGE = {}
yy_ = lambda x, z: (lambda c: c.y if c else 0.0)(tree.ray_cast(Vector((x, -1, z)), Vector((0, 1, 0)))[0])
XS = np.arange(0.0, 0.17, 0.004)
for s in (1, -1):
    e = []
    for z in EZ:
        Yp = np.array([yy_(s * x, z) for x in XS])
        jump = Yp[:-3] - Yp[3:]                    # cloth stepping forward = the coat begins
        ok = np.where((jump > 0.010) & (XS[3:] > 0.045))[0]
        e.append(XS[ok[0] + 1] if len(ok) else np.nan)
    e = np.array(e); good = ~np.isnan(e); e = np.interp(EZ, EZ[good], e[good])
    e = np.array([np.median(e[max(0, i - 3):i + 4]) for i in range(len(e))])
    EDGE[s] = np.polyval(np.polyfit(EZ - 1.25, e, 4), EZ - 1.25)   # one clean curve
print("[suit] edge", {k: v[::6].round(3).tolist() for k, v in EDGE.items()})
PZ0 = 1.098


def edge_at(x, z):
    return np.where(x >= 0, np.interp(z, EZ, EDGE[1]), np.interp(z, EZ, EDGE[-1]))


pts_ = np.array([(x, z, yy_(x, z)) for z in np.linspace(PZ0, 1.50, 24) for x in np.linspace(-0.06, 0.06, 9)])
fitm = lambda x, z: np.stack([np.ones_like(x), z, z * z, x * x], 1)
sel = np.ones(len(pts_), bool)
for _ in range(4):                                # robust: ignore the torn waistcoat flap
    cf = np.linalg.lstsq(fitm(pts_[sel, 0], pts_[sel, 1]), pts_[sel, 2], rcond=None)[0]
    res = pts_[:, 2] - fitm(pts_[:, 0], pts_[:, 1]) @ cf; sel = np.abs(res) < 1.3 * np.std(res[sel]) + 0.002
bm = bmesh.new(); bm.from_mesh(fit.data)
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, PZ0), plane_no=(0, 0, 1))
dead = []
for f in bm.faces:
    c = f.calc_center_median()
    if c.z > PZ0 and c.y < 0.02 and abs(c.x) < float(edge_at(c.x, c.z)) - 0.004:
        dead.append(f)
    elif c.z > 1.45 and abs(c.x) < 0.105 and c.y < 0.03:   # scraps of the scan's own shirt collar
        dead.append(f)
bmesh.ops.delete(bm, geom=dead, context="FACES")
bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary and e.verts[0].co.y < 0 and 0.88 < e.verts[0].co.z < PZ0 - 0.01], sides=20)
for v in bm.verts:                                # draw the cut into one clean line down the coat
    if v.is_boundary and v.co.z > PZ0 - 0.002 and v.co.y < 0.04:
        e_ = float(edge_at(v.co.x, v.co.z)) * (1 if v.co.x > 0 else -1)
        if abs(v.co.x - e_) < 0.035:
            v.co.x = e_
ul = bm.loops.layers.uv["Suit"]; NX, NZ = 14, 26; grid = {}
for a in range(NZ + 1):
    z = PZ0 - 0.004 + (1.56 - PZ0) * a / NZ; w0, w1 = float(edge_at(-1, z)) + 0.045, float(edge_at(1, z)) + 0.045
    for b in range(NX + 1):
        x = -w0 + (w0 + w1) * b / NX
        y = float((fitm(np.array([x]), np.array([z])) @ cf)[0])
        coat = tree.ray_cast(Vector((x, -1, z)), Vector((0, 1, 0)))[0]
        if abs(x) > float(edge_at(x, z)) - 0.004 and coat:
            y = max(y, coat.y + 0.010)            # tucked behind the coat front
        grid[a, b] = bm.verts.new((x, y, z))
for a in range(NZ):
    for b in range(NX):
        f = bm.faces.new((grid[a, b], grid[a, b + 1], grid[a + 1, b + 1], grid[a + 1, b])); f.smooth = True
        for l, (i, k) in zip(f.loops, ((a, b), (a, b + 1), (a + 1, b + 1), (a + 1, b))):
            l[ul].uv = (0.01 + 0.98 * i / NZ, 0.885 + 0.045 * k / NX)
# real lapels: a folded strip laid over each front edge, hem to collar, notch included; it also covers the scan's torn edge
LZ = np.unique(np.concatenate([np.linspace(0.932, 1.13, 10), np.linspace(1.13, 1.55, 26), [1.392, 1.4035, 1.416]]))
WID = [(0.93, 0.017), (1.13, 0.017), (1.17, 0.034), (1.28, 0.070), (1.391, 0.098), (1.4035, 0.064), (1.416, 0.090), (1.50, 0.072), (1.56, 0.050)]
for si, s in enumerate((1, -1)):
    NC = 7; Yg = np.zeros((len(LZ), NC)); Xg = np.zeros_like(Yg)
    for a, z in enumerate(LZ):
        e = float(edge_at(s, z)) - 0.010; wl = float(np.interp(z, *np.array(WID).T)) + 0.010
        ys = []
        for b in range(NC):
            Xg[a, b] = e + wl * b / (NC - 1)
            pr = [tree.ray_cast(Vector((s * (Xg[a, b] + dx), -1, z + dz)), Vector((0, 1, 0)))[0] for dx in (0, 0.010, 0.018) for dz in (-0.008, 0.008)]
            ys.append(min([c.y for c in pr if c] or [0.0]))
        Yg[a] = np.minimum(ys, np.interp(range(NC), [0, NC - 1], [ys[2], ys[-1]]) + 0.004)
    for _ in range(3):
        q_ = np.pad(Yg, 1, mode="edge"); Yg = np.minimum(Yg, (q_[:-2, 1:-1] + q_[2:, 1:-1] + q_[1:-1, :-2] + q_[1:-1, 2:] + 2 * Yg) / 6)
    Yg -= 0.0085; Yg[:, -1] += 0.0050                # lies on the coat, its outer edge pressed down
    rows_ = []
    for a, z in enumerate(LZ):
        pts__ = [(Xg[a, 0] + 0.012, Yg[a, 0] + 0.030)] + [(Xg[a, 0] - 0.002, Yg[a, 0] + 0.010)] + list(zip(Xg[a], Yg[a]))   # rolls back inside
        rows_.append([bm.verts.new((s * x, y, z)) for x, y in pts__])
    for a in range(len(LZ) - 1):
        for b in range(len(rows_[0]) - 1):
            q = [(a, b), (a, b + 1), (a + 1, b + 1), (a + 1, b)]
            if s < 0: q.reverse()
            f = bm.faces.new([rows_[i][k] for i, k in q]); f.smooth = True
            for l, (i, k) in zip(f.loops, q):
                l[ul].uv = (0.01 + 0.98 * i / (len(LZ) - 1), 0.938 + 0.030 * si + 0.024 * k / (len(rows_[0]) - 1))
bm.to_mesh(fit.data); bm.free(); fit.data.update()

# ---- shrink the old puffy base onto it
tree = BVHTree.FromObject(fit, bpy.context.evaluated_depsgraph_get())


def shrink(o, off, keep):
    mw, inv = o.matrix_world.copy(), o.matrix_world.inverted()
    pos = [mw @ v.co for v in o.data.vertices]
    ed = np.array([e.vertices[:] for e in o.data.edges])
    k = np.array([keep(p) for p in pos])
    A = np.array(pos)
    A0, limb = A.copy(), np.abs(A[:, 0]) > 0.26   # slide only across the limb: cuffs, hems and trims stay where they were
    for it in range(4):
        B = A.copy()
        for i, p in enumerate(A):
            if not k[i]:
                co, no, _, _ = tree.find_nearest(Vector(p))
                B[i] = co + no * off
        if it < 3:   # relax between projections, so folds from the balloon open up
            for _ in range(3):
                acc, cnt = B.copy(), np.ones(len(B))
                np.add.at(acc, ed[:, 0], B[ed[:, 1]]); np.add.at(acc, ed[:, 1], B[ed[:, 0]])
                np.add.at(cnt, ed[:, 0], 1); np.add.at(cnt, ed[:, 1], 1)
                B = np.where(k[:, None], A, acc / cnt[:, None])
        B[limb, 0] = A0[limb, 0]; B[~limb, 2] = A0[~limb, 2]
        A = B
    for v, p in zip(o.data.vertices, A):
        v.co = inv @ Vector(p)


old = bpy.data.objects["Suit_Ref"].copy(); old.data = old.data.copy(); old.name = "Suit_Old"   # make_wardrobe moves its details by old → new chest
bpy.context.collection.objects.link(old)
shrink(bpy.data.objects["Suit_Ref"], 0.002, lambda p: False)
sr = bpy.data.objects["Suit_Ref"]                 # then finer, and laid on once more: every outfit inherits the scan's real folds
bpy.context.view_layer.objects.active = sr
md = sr.modifiers.new("s", "SUBSURF"); md.subdivision_type = "SIMPLE"; md.levels = 1
bpy.ops.object.select_all(action="DESELECT"); sr.hide_set(False); sr.select_set(True)
bpy.ops.object.modifier_move_to_index(modifier="s", index=0); bpy.ops.object.modifier_apply(modifier="s")
mw_, im_ = sr.matrix_world.copy(), sr.matrix_world.inverted()
for v in sr.data.vertices:
    p = mw_ @ v.co
    if abs(p.x) < 0.80 and 0.13 < p.z < 1.54:
        co, no, _, d_ = tree.find_nearest(p)
        if d_ < 0.05 and not (abs(p.x) < 0.16 and p.y < 0 and 0.88 < p.z):   # not into the open coat front
            v.co = im_ @ (co + no * 0.002)
bm = bmesh.new(); bm.from_mesh(sr.data)           # a light settle, so no single point stands out
bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if 0.13 < (mw_ @ v.co).z < 1.52 and abs((mw_ @ v.co).x) < 0.79], factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
bm.to_mesh(sr.data); bm.free()
bpy.context.view_layer.update()
sr = bpy.data.objects["Suit_Ref"]
tree = BVHTree.FromPolygons([sr.matrix_world @ v.co for v in sr.data.vertices], [p.vertices[:] for p in sr.data.polygons])
shrink(bpy.data.objects["Sheru_BodyUnder"], -0.022, lambda p: abs(p.x) > 0.79 or p.z < 0.13 or (p.z > 1.54 and abs(p.x) < 0.1))

ft = bpy.data.objects["Sheru_BodyUnder"].copy(); ft.data = ft.data.copy(); ft.name = ft.data.name = "Fit_Feet"; bpy.context.collection.objects.link(ft)   # bare feet for the open sandal
under = bpy.data.objects["Sheru_BodyUnder"]   # legs, back and armpits are always covered: drop them instead of hiding them
bm = bmesh.new(); bm.from_mesh(under.data)
cs = [(f, under.matrix_world @ f.calc_center_median()) for f in bm.faces]
bmesh.ops.delete(bm, geom=[f for f, c in cs if c.z < 1.14 or ((0.17 if c.y < -0.03 else 0.1) < abs(c.x) < 0.45 and c.z > 1.14) or (abs(c.x) < 0.36 and 0.16 < c.z < 1.5 and not (c.y < -0.03 and abs(c.x) < 0.17))], context="FACES")
bm.to_mesh(under.data); bm.free()

# ---- jacket / trousers + belt / shoes
HEM, ANKLE = 0.915, 0.112
bm = bmesh.new(); bm.from_mesh(fit.data)
for co, no in (((0, 0, ANKLE), (0, 0, 1)), ((0, 0, HEM), (0, 0, 1)), ((0.80, 0, 0), (1, 0, 0)), ((-0.80, 0, 0), (-1, 0, 0))):   # clean hem and cuffs
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no, clear_outer=no[2] == 0)
bm.to_mesh(fit.data); bm.free()


def lapel(p):
    return fit.data.uv_layers["Suit"].data[p.loop_start].uv.y > 0.93


def part(p):
    c = p.center
    if c.z < ANKLE:
        return "Fit_Shoe"
    if (c.z < HEM and not lapel(p)) or (not lapel(p) and c.z < PZ0 and abs(c.x) < float(edge_at(c.x, c.z)) and c.y < -0.03):
        return "Fit_Bot"
    return "Fit_Top"


tag = [part(p) for p in fit.data.polygons]

# ---- tailoring drawn on the map: position + part per texel, then lapels, belt, pockets, creases as crisp lines
H, WD = h // 2, w // 2
T = np.array(m.pixels[:], np.float32).reshape(H, WD, 4)
pos, nrm, kind = np.full((H, WD, 3), 9.0, np.float32), np.zeros((H, WD, 3), np.float32), np.zeros((H, WD), np.int8)
uv = fit.data.uv_layers["Suit"].data
fit.data.calc_loop_triangles()
for t in fit.data.loop_triangles:
    q = np.array([uv[l].uv[:] for l in t.loops]) * (WD, H) - 0.5
    lo, hi = np.floor(q.min(0) - 1.5).astype(int), np.ceil(q.max(0) + 1.5).astype(int)
    lo, hi = np.maximum(lo, 0), np.minimum(hi, (WD - 1, H - 1))
    a, b, c = q
    det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
    if abs(det) < 1e-9 or (hi < lo).any():
        continue
    xx, yy = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
    u = ((xx - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (yy - a[1])) / det
    v = ((b[0] - a[0]) * (yy - a[1]) - (xx - a[0]) * (b[1] - a[1])) / det
    e = 1.5 / max(abs(det) ** 0.5, 1.0)          # bleed past the seams
    ins = (u > -e) & (v > -e) & (u + v < 1 + e)
    core = (u >= 0) & (v >= 0) & (u + v <= 1)
    ins &= core | (kind[yy, xx] == 0)
    V3 = [np.array(fit.data.vertices[i].co) for i in t.vertices]
    pos[yy[ins], xx[ins]] = V3[0] + np.outer(u[ins], V3[1] - V3[0]) + np.outer(v[ins], V3[2] - V3[0])
    nrm[yy[ins], xx[ins]] = t.normal[:]
    kind[yy[ins], xx[ins]] = {"Fit_Top": 1, "Fit_Bot": 2, "Fit_Shoe": 3}[tag[t.polygon_index]]
X, Y, Z = np.abs(pos[..., 0]), pos[..., 1], pos[..., 2]
front, top, bot = (nrm[..., 1] < 0.15) & (Y < 0.0), kind == 1, kind == 2


def line(pts, r):
    d = np.full((H, WD), 9.0)
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        dx, dz = x1 - x0, z1 - z0
        s = np.clip(((X - x0) * dx + (Z - z0) * dz) / (dx * dx + dz * dz), 0, 1)
        d = np.minimum(d, np.hypot(X - x0 - s * dx, Z - z0 - s * dz))
    return np.clip(1.5 - d / r, 0, 1)


belt_z = 1.074
print("[suit] belt at", round(belt_z, 3))
cloth = (kind != 3) & (Z < 5)
T[..., 0] = np.where(cloth & ((T[..., 1] > 0.05) | (T[..., 2] > 0.05)), 0.9, T[..., 0])   # painted chain / belt scraps out
plain = (kind == 1) & (Y > 0.03) & (X < 0.26)   # back: plain cloth, the scan's shading there is patchy
T[..., 0] = np.where(plain, 0.97, T[..., 0]); T[..., 1] = np.where(plain, 0, T[..., 1]); T[..., 2] = np.where(plain, 0, T[..., 2])
T[..., 1] = np.where(cloth, 0, T[..., 1]); T[..., 2] = np.where(cloth, 0, T[..., 2])
shade_ = T[..., 0]
torso = X < 0.26
dark = lambda mask, k: np.where(mask, shade_ * k, shade_)
ED = edge_at(pos[..., 0], Z)                     # jacket front edge
panel = np.zeros((H, WD), bool); panel[int(H * 0.878):int(H * 0.934)] = True
strip_ = np.zeros((H, WD), bool); strip_[int(H * 0.934):] = True   # the lapel strips
shirt = top & panel
XE = X - ED                                       # distance outside the front edge
shade_ = dark(shirt, 0.80)
seam = np.zeros((H, WD))
lap = top & front & torso & ~shirt & ~strip_
seam = np.maximum(seam, np.clip(1.5 - np.abs(X - 0.745) / 0.003, 0, 1) * top)                                        # cuff
seam = np.maximum(seam, np.clip(1.5 - X / 0.0025, 0, 1) * (shirt | (top & (Y > 0.05)) | (bot & front & (Z > 0.93))))   # placket, back seam, fly
seam *= 0.38
legx = np.interp(Z, [0.11, 0.53, 0.94], [0.112, 0.112, 0.105])
seam = np.maximum(seam, 0.20 * np.clip(1.5 - np.abs(X - legx) / 0.0035, 0, 1) * (bot & (Z < 0.9)))                    # pressed crease
T[..., 0] = np.clip(shade_ * (1 - seam), 0.3, 1)
belt = (np.abs(Z - belt_z) < 0.021) & (Y < 0.02) & torso & bot & (XE < 0.012)
buckle = belt & (X < 0.03)
T[..., 1] = np.where(belt & ~buckle, 1, T[..., 1]); T[..., 0] = np.where(belt, 0.95, T[..., 0])
hole = buckle & (X < 0.019) & (np.abs(Z - belt_z) < 0.010)
gold_ = buckle & ~hole
for bz in (1.17, 1.25, 1.33):
    gold_ |= shirt & (np.hypot(X, Z - bz) < 0.0055)
gold_ |= lap & (pos[..., 0] < 0) & (np.hypot(XE - 0.034, Z - 1.125) < 0.010)
gold_ |= lap & (np.abs(pos[..., 0] - 0.205) < 0.024) & (np.abs(Z - 1.335 - (0.024 - np.abs(pos[..., 0] - 0.205)) * 0.45) < 0.008)   # pocket square
gold_ |= top & (nrm[..., 1] > 0.2) & (np.hypot((X % 0.018) - 0.009, Z - 1.44) < 0.006) & (X > 0.75) & (X < 0.80)
T[..., 2] = np.where(gold_, 1, T[..., 2]); T[..., 1] = np.where(hole, 1, T[..., 1])
shoe = kind == 3
sole = shoe & (Z < 0.022)
cap = np.clip(1.5 - np.abs(Y + 0.125) / 0.0025, 0, 1) * shoe * (Z > 0.022)
T[..., 0] = np.where(shoe, np.where(sole, 0.30, 1.0 - 0.45 * cap), T[..., 0]); T[..., 1] = np.where(shoe, 1, T[..., 1]); T[..., 2] = np.where(shoe, 0, T[..., 2])
m.pixels = T.ravel(); m.save()
# real contact shadows (under the lapels, the coat over the shirt, armpits, folds) baked into the shade channel
sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 48; sc.render.bake.margin = 6
wd = sc.world or bpy.data.worlds.new("w"); sc.world = wd; wd.light_settings.distance = 0.16
aom = bpy.data.materials.new("ao"); aom.use_nodes = True; ni = aom.node_tree.nodes.new("ShaderNodeTexImage")
aoi = bpy.data.images.new("ao", WD, H); aoi.colorspace_settings.name = "Non-Color"; ni.image = aoi; aom.node_tree.nodes.active = ni
fit.data.materials.clear(); fit.data.materials.append(aom); fit.data.uv_layers["Suit"].active_render = True; fit.data.uv_layers.active = fit.data.uv_layers["Suit"]
for o in bpy.data.objects:
    o.hide_render = o is not fit
bpy.ops.object.select_all(action="DESELECT"); fit.hide_set(False); fit.select_set(True); bpy.context.view_layer.objects.active = fit
bpy.ops.object.bake(type="AO")
for o in bpy.data.objects:
    o.hide_render = False
AO = np.array(aoi.pixels[:], np.float32).reshape(H, WD, 4)[..., 0]
print("[suit] shadows", np.percentile(AO[kind > 0], [5, 25, 50, 75]).round(2))
T[..., 0] = np.where(kind > 0, T[..., 0] * np.clip(0.42 + 0.62 * AO, 0, 1), T[..., 0])
for ch in (1, 2):
    T[..., ch] = np.where(kind == 0, 0, T[..., ch])   # empty texels are cloth, or they shine gold along the seams
m.pixels = T.ravel(); m.save()
for name in ("Fit_Top", "Fit_Bot", "Fit_Shoe"):
    o = fit.copy(); o.data = fit.data.copy(); o.name = o.data.name = name; bpy.context.collection.objects.link(o)
    bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if tag[f.index] != name], context="FACES")
    if name != "Fit_Shoe":   # the scan is lumpy at its hems: cut above them and draw a straight hem down over the seam
        z0, drop = (HEM + 0.03, 0.045) if name == "Fit_Top" else (ANKLE + 0.045, 0.06)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, z0), plane_no=(0, 0, 1), clear_inner=True)
        for v in bm.verts:
            if v.co.z < z0 + 0.03:
                v.co.z -= drop * (1 - (v.co.z - z0) / 0.03)
    left = set(bm.faces)   # scraps left by the cuts
    while left:
        isle, todo = set(), [left.pop()]
        while todo:
            f = todo.pop(); isle.add(f)
            for v in f.verts:
                for g in v.link_faces:
                    if g in left:
                        left.discard(g); todo.append(g)
        zs = [v.co.z for f in isle for v in f.verts]
        if len(isle) < 40 or (name == "Fit_Bot" and max(zs) - min(zs) < 0.1):   # also the coat's old hem ring: the arms dragged it out as white spikes
            bmesh.ops.delete(bm, geom=list(isle), context="FACES")
    if name == "Fit_Shoe":   # shorter, rounder, fuller toe: the scan's is a needle
        for s in (1, -1):
            foot = [v for v in bm.verts if v.co.x * s > 0]   # the scan stands like a duck: turn each shoe straight along its foot bone
            heel = J[("Left" if s > 0 else "Right") + "Foot"].copy()
            C = np.array([v.co[:2] for v in foot]); C = C - C.mean(0)
            ax = np.linalg.svd(C, full_matrices=False)[2][0]; ax = ax if ax[1] < 0 else -ax
            turn = -np.arctan2(ax[0], -ax[1])
            c_, s_ = np.cos(turn), np.sin(turn)
            for v in foot:
                dx, dy = v.co.x - heel.x, v.co.y - heel.y
                v.co.x, v.co.y = heel.x + dx * c_ - dy * s_, heel.y + dx * s_ + dy * c_
            print("[suit] shoe turned", round(float(np.degrees(turn)), 1))
            yb = np.linspace(min(v.co.y for v in foot), max(v.co.y for v in foot), 14)   # flat sole: the scan's toe curls up
            lo = np.array([min([v.co.z for v in foot if abs(v.co.y - y) < 0.02] or [0.0]) for y in yb])
            for v in foot:
                v.co.z -= float(np.interp(v.co.y, yb, lo)) * max(0.0, 1 - v.co.z / 0.12)
    bm.to_mesh(o.data); bm.free()
    print("[suit]", name, len(o.data.polygons))
snk = bpy.data.objects["Fit_Shoe"].copy(); snk.data = snk.data.copy(); snk.name = snk.data.name = "Fit_Sneak"; bpy.context.collection.objects.link(snk)
bpy.data.objects.remove(fit, do_unlink=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "art/wardrobe/sheru_base_slim.blend"))
