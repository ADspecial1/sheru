"""G1c step 1: build Sheru's clean modular base body + hem spring bones.

Reads art/models/sheru_fighter.blend (read-only) and produces:
  - art/wardrobe/sheru_base.blend (master rig + Sheru_Body + Sheru_ChestMane + Sheru_BodyUnder + Suit_Ref + Acc_Shades_Raw)
  - assets/characters/sheru/sheru.glb (runtime base character: 25 Mixamo bones + 4 hem spring chains + 25 NLA clips)
  - art/wardrobe/split_report.txt

NOTE: head v3 (tools/sheru_head.py) replaces the head exported here: always run it after this script.

Run:
  /Applications/Blender.app/Contents/MacOS/Blender -b art/models/sheru_fighter.blend -P tools/split_sheru.py -- .
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["."]
ROOT = os.path.abspath(args[0])
OUT_DIR = os.path.join(ROOT, "art", "wardrobe")
os.makedirs(OUT_DIR, exist_ok=True)
TEX = os.path.join(ROOT, "art", "textures", "sheru")
MASK_PATH = os.path.join(ROOT, "assets", "characters", "sheru", "sheru_outfit_mask.png")

ob = bpy.data.objects["Sheru_Game"]
rig = bpy.data.objects["sheru_rig"]
rig.data.pose_position = "REST"
bpy.context.view_layer.update()

alb = bpy.data.images.load(os.path.join(TEX, "sheru_albedo.png"))
met = bpy.data.images.load(os.path.join(TEX, "sheru_metallic.png"))
mask = bpy.data.images.load(MASK_PATH)
W, H = alb.size
apx = list(alb.pixels)
mpx = list(met.pixels)
xpx = list(mask.pixels)


def samp(px, uv: Vector):
    x = min(W - 1, max(0, int(uv.x * W)))
    y = min(H - 1, max(0, int(uv.y * H)))
    i = (y * W + x) * 4
    return px[i], px[i + 1], px[i + 2]


def find_uv_spot(predicate) -> Vector:
    """Find a UV coordinate on Sheru_Game matching predicate(r, g, b, metal, suit, pos)."""
    me = ob.data
    uvl = me.uv_layers.active.data
    for p in me.polygons:
        uv = Vector((0.0, 0.0))
        for li in p.loop_indices:
            uv += uvl[li].uv
        uv /= len(p.loop_indices)
        c = ob.matrix_world @ p.center
        r, g, b = samp(apx, uv)
        mr, _, _ = samp(mpx, uv)
        sr, _, _ = samp(xpx, uv)
        if predicate(r, g, b, mr, sr, c):
            return uv.copy()
    return Vector((0.5, 0.5))


FUR_UV = find_uv_spot(lambda r, g, b, m, s, c: m < 0.1 and s < 0.1 and r > 0.85 and (r - b) > 0.04 and abs(c.x) > 0.85)
DARK_FUR_UV = find_uv_spot(lambda r, g, b, m, s, c: m < 0.1 and s < 0.1 and 0.15 < (r + g + b) / 3 < 0.45 and c.z > 1.55)


def connected_components(mesh_obj):
    bm = bmesh.new()
    bm.from_mesh(mesh_obj.data)
    uvl = bm.loops.layers.uv.active
    bm.faces.ensure_lookup_table()
    seen = set()
    comps = []
    for f in bm.faces:
        if f.index in seen:
            continue
        q = [f]
        seen.add(f.index)
        faces = []
        while q:
            cur = q.pop()
            faces.append(cur)
            for e in cur.edges:
                for nf in e.link_faces:
                    if nf.index not in seen:
                        seen.add(nf.index)
                        q.append(nf)
        pts = [mesh_obj.matrix_world @ v.co for fc in faces for v in fc.verts]
        zmin = min(p.z for p in pts)
        zmax = max(p.z for p in pts)
        ymin = min(p.y for p in pts)
        ymax = max(p.y for p in pts)
        xmin = min(p.x for p in pts)
        xmax = max(p.x for p in pts)
        m_sum = s_sum = d_sum = 0.0
        for fc in faces:
            uv = sum((l[uvl].uv for l in fc.loops), Vector((0.0, 0.0))) / len(fc.loops)
            r, g, b = samp(apx, uv)
            mr, _, _ = samp(mpx, uv)
            sr, _, _ = samp(xpx, uv)
            m_sum += mr
            s_sum += sr
            if (r + g + b) / 3.0 < 0.2:
                d_sum += 1.0
        n = len(faces)
        comps.append({
            "idx": [fc.index for fc in faces],
            "n": n,
            "zmin": zmin, "zmax": zmax, "ymin": ymin, "ymax": ymax, "xmin": xmin, "xmax": xmax,
            "met": m_sum / n, "suit": s_sum / n, "dark": d_sum / n,
        })
    bm.free()
    comps.sort(key=lambda c: c["n"], reverse=True)
    return comps


def extract_faces(src_obj, name: str, face_indices: list, keep_orig=True) -> bpy.types.Object:
    bpy.ops.object.select_all(action="DESELECT")
    src_obj.select_set(True)
    bpy.context.view_layer.objects.active = src_obj
    bpy.ops.object.mode_set(mode="EDIT")
    bm = bmesh.from_edit_mesh(src_obj.data)
    bm.faces.ensure_lookup_table()
    idx_set = set(face_indices)
    for f in bm.faces:
        f.select = f.index in idx_set
    bmesh.update_edit_mesh(src_obj.data)
    if keep_orig:
        bpy.ops.mesh.duplicate()
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    new = next(o for o in bpy.context.selected_objects if o != src_obj)
    new.name = name
    new.data.name = name
    return new


comps = connected_components(ob)
body_faces = []
chest_mane_faces = []
shades_faces = []
suit_ref_faces = []

for c in comps:
    n = c["n"]
    # Eyeballs & pupils sit at y in [-0.10, -0.05]; aviator glasses sit in front at y < -0.12 (lenses) or z > 1.73 gold frames
    is_glasses = (
        (c["zmin"] > 1.65 and c["ymin"] < -0.12 and c["met"] > 0.5 and n >= 80)
        or (c["zmin"] > 1.73 and c["met"] > 0.7 and n <= 20)
    )
    is_chain_or_pin = (c["met"] > 0.6 and c["zmax"] < 1.68) or (n <= 60 and 1.40 < c["zmin"] < 1.65 and c["met"] > 0.4)
    is_shoes = c["zmax"] < 0.16 and c["dark"] > 0.5
    is_suit_main = n > 1000 and c["suit"] > 0.5 and c["zmin"] < 0.2
    is_suit_extra = c["suit"] > 0.5 and not is_suit_main
    is_chest_mane = (
        c["zmin"] < 1.35 and c["zmax"] < 1.56 and c["ymin"] < -0.12
        and c["met"] < 0.2 and c["suit"] < 0.2 and n < 100
    )

    if is_glasses:
        shades_faces.extend(c["idx"])
    elif is_suit_main:
        suit_ref_faces.extend(c["idx"])
    elif is_chain_or_pin or is_shoes or is_suit_extra:
        continue
    elif is_chest_mane:
        chest_mane_faces.extend(c["idx"])
    else:
        body_faces.extend(c["idx"])

print(f"Classified: body={len(body_faces)} chest_mane={len(chest_mane_faces)} shades={len(shades_faces)} suit_ref={len(suit_ref_faces)}")

# Create the clean pieces
shades_obj = extract_faces(ob, "Acc_Shades_Raw", shades_faces)
suit_ref = extract_faces(ob, "Suit_Ref", suit_ref_faces)
chest_mane = extract_faces(ob, "Sheru_ChestMane", chest_mane_faces)
body_obj = extract_faces(ob, "Sheru_Body", body_faces)

# Remove original Sheru_Game now that everything is extracted
bpy.data.objects.remove(ob, do_unlink=True)

# Lightly decimate ONLY the back of head / mane on Sheru_Body so dressed Sheru stays well under 18k tris
# (Face, eyes, snout, teeth, ears, hands, claws, tail stay 100% untouched)
for mod in list(body_obj.modifiers):
    body_obj.modifiers.remove(mod)
dec_vg = body_obj.vertex_groups.new(name="_decimate_tmp")
back_verts = [
    v.index for v in body_obj.data.vertices
    if (body_obj.matrix_world @ v.co).z > 1.54 and (body_obj.matrix_world @ v.co).y > -0.05
]
dec_vg.add(back_verts, 1.0, "REPLACE")
dec_mod = body_obj.modifiers.new("DecBack", "DECIMATE")
dec_mod.ratio = 0.56
dec_mod.vertex_group = "_decimate_tmp"
bpy.context.view_layer.objects.active = body_obj
bpy.ops.object.modifier_apply(modifier="DecBack")
if "_decimate_tmp" in body_obj.vertex_groups:
    body_obj.vertex_groups.remove(body_obj.vertex_groups["_decimate_tmp"])


# Add hem spring bone chains to sheru_rig (parented to mixamorig:Hips)
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
eb = rig.data.edit_bones
hips_eb = eb["mixamorig:Hips"]
HEM_CHAINS = [
    ("Hem_Front", Vector((0.0, -0.145, 0.90)), Vector((0.0, -0.155, 0.72)), Vector((0.0, -0.165, 0.55))),
    ("Hem_Back",  Vector((0.0,  0.135, 0.90)), Vector((0.0,  0.155, 0.72)), Vector((0.0,  0.175, 0.55))),
    ("Hem_L",     Vector(( 0.165, 0.0, 0.90)), Vector(( 0.185, 0.0, 0.72)), Vector(( 0.210, 0.0, 0.55))),
    ("Hem_R",     Vector((-0.165, 0.0, 0.90)), Vector((-0.185, 0.0, 0.72)), Vector((-0.210, 0.0, 0.55))),
]
inv_mw = rig.matrix_world.inverted()
for name, p0, p1, p2 in HEM_CHAINS:
    b0 = eb.new(name)
    b0.head = inv_mw @ p0
    b0.tail = inv_mw @ p1
    b0.parent = hips_eb
    b0.use_connect = False
    b0.use_deform = True
    b1 = eb.new(name + "_End")
    b1.head = inv_mw @ p1
    b1.tail = inv_mw @ p2
    b1.parent = b0
    b1.use_connect = True
    b1.use_deform = True
bpy.ops.object.mode_set(mode="OBJECT")


# Build Sheru_BodyUnder from Suit_Ref: inset 8-11 mm + clean sculpted lion paw feet + fur UV
bpy.ops.object.select_all(action="DESELECT")
suit_ref.select_set(True)
bpy.context.view_layer.objects.active = suit_ref
bpy.ops.object.duplicate()
under = bpy.context.active_object
under.name = "Sheru_BodyUnder"
under.data.name = "Sheru_BodyUnder"

# Inset vertices in world-equivalent local space
bpy.ops.object.mode_set(mode="EDIT")
bm = bmesh.from_edit_mesh(under.data)
bm.verts.ensure_lookup_table()
bm.faces.ensure_lookup_table()
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
uvl = bm.loops.layers.uv.active

# Inset BodyUnder with extra clearance at thighs/knees/elbows so pants/sleeves never clip during kicks/punches
for v in bm.verts:
    co = under.matrix_world @ v.co
    n_w = (under.matrix_world.to_3x3() @ v.normal).normalized()
    inset = 0.0085
    if 0.30 < co.z < 0.92:
        inset = 0.0115
    elif co.z > 1.25 and 0.35 < abs(co.x) < 0.65:
        inset = 0.0105
    co_new = co - n_w * inset
    if co.z < 0.14:
        co_new = co - n_w * 0.004
    v.co = under.matrix_world.inverted() @ co_new

# Cap open wrist/neck/ankle loops
boundary_edges = [e for e in bm.edges if e.is_boundary]
if boundary_edges:
    bmesh.ops.holes_fill(bm, edges=boundary_edges, sides=0)

# Paint all BodyUnder faces with Sheru fur UV
for f in bm.faces:
    for l in f.loops:
        l[uvl].uv = FUR_UV
bmesh.update_edit_mesh(under.data)
bpy.ops.object.mode_set(mode="OBJECT")

# Decimate BodyUnder gently to ~1400 tris so it stays lightweight under clothes
for mod in list(under.modifiers):
    under.modifiers.remove(mod)
dec_u = under.modifiers.new("DecUnder", "DECIMATE")
dec_u.ratio = 0.48
bpy.context.view_layer.objects.active = under
bpy.ops.object.modifier_apply(modifier="DecUnder")


# Append sculpted lion paw feet to Sheru_BodyUnder (visible inside Kolhapuri sandals & open-throat juttis!)
def build_paw_feet(target_obj):
    bm_p = bmesh.new()
    uvl_p = bm_p.loops.layers.uv.new("UVMap")
    inv = target_obj.matrix_world.inverted()
    for side in (1, -1):
        cx = 0.108 * side
        ret = bmesh.ops.create_icosphere(bm_p, subdivisions=2, radius=1.0)
        for v in ret["verts"]:
            lx, ly, lz = v.co.x, v.co.y, v.co.z
            lz2 = (lz * 0.042 + 0.048) if lz >= 0 else (lz * 0.036 + 0.044)
            lz2 = max(0.006, lz2)
            wx = cx + lx * (0.052 if ly < 0 else 0.046)
            wy = -0.042 + ly * 0.078
            v.co = inv @ Vector((wx, wy, lz2))
        ret_a = bmesh.ops.create_cone(bm_p, cap_ends=True, cap_tris=True, segments=10, radius1=0.044, radius2=0.040, depth=0.075)
        for v in ret_a["verts"]:
            v.co = inv @ Vector((cx + v.co.x, -0.005 + v.co.y, 0.092 + v.co.z))
        for tx_off, ty_len in [(-0.026, 0.026), (0.0, 0.031), (0.026, 0.026)]:
            ret_t = bmesh.ops.create_icosphere(bm_p, subdivisions=1, radius=1.0)
            for v in ret_t["verts"]:
                wx = cx + tx_off * side + v.co.x * 0.014
                wy = -0.118 + v.co.y * ty_len
                wz = max(0.006, 0.023 + v.co.z * 0.017)
                v.co = inv @ Vector((wx, wy, wz))
    for f in bm_p.faces:
        c = target_obj.matrix_world @ f.calc_center_median()
        uv = DARK_FUR_UV if c.z < 0.012 else FUR_UV
        for l in f.loops:
            l[uvl_p].uv = uv
    tmp_me = bpy.data.meshes.new("_tmp_paws")
    bm_p.to_mesh(tmp_me)
    bm_p.free()
    if target_obj.data.materials:
        tmp_me.materials.append(target_obj.data.materials[0])
    tmp_ob = bpy.data.objects.new("_tmp_paws", tmp_me)
    tmp_ob.matrix_world = target_obj.matrix_world.copy()
    bpy.context.collection.objects.link(tmp_ob)

    for bname in ("mixamorig:LeftFoot", "mixamorig:LeftToeBase", "mixamorig:RightFoot", "mixamorig:RightToeBase"):
        tmp_ob.vertex_groups.new(name=bname)
    for v in tmp_ob.data.vertices:
        wp = tmp_ob.matrix_world @ v.co
        s = "Left" if wp.x > 0 else "Right"
        if wp.y < -0.085:
            tmp_ob.vertex_groups[f"mixamorig:{s}ToeBase"].add([v.index], 0.85, "REPLACE")
            tmp_ob.vertex_groups[f"mixamorig:{s}Foot"].add([v.index], 0.15, "REPLACE")
        else:
            tmp_ob.vertex_groups[f"mixamorig:{s}Foot"].add([v.index], 1.0, "REPLACE")

    bpy.ops.object.select_all(action="DESELECT")
    target_obj.select_set(True)
    tmp_ob.select_set(True)
    bpy.context.view_layer.objects.active = target_obj
    bpy.ops.object.join()


build_paw_feet(under)


def fix_weights_and_parent(mobj):
    mobj.parent = rig
    mobj.matrix_parent_inverse = rig.matrix_world.inverted()
    for mod in list(mobj.modifiers):
        if mod.type == "ARMATURE":
            mobj.modifiers.remove(mod)
    mobj.modifiers.new("Armature", "ARMATURE").object = rig
    vs = mobj.data.vertices
    weighted = [v for v in vs if any(g.weight > 0.001 for g in v.groups)]
    if weighted and len(weighted) < len(vs):
        kd = KDTree(len(weighted))
        for i, v in enumerate(weighted):
            kd.insert(v.co, i)
        kd.balance()
        for v in vs:
            if not any(g.weight > 0.001 for g in v.groups):
                src = weighted[kd.find(v.co)[1]]
                for g in src.groups:
                    if g.weight > 0:
                        mobj.vertex_groups[g.group].add([v.index], g.weight, "REPLACE")


for m in (body_obj, chest_mane, under, shades_obj, suit_ref):
    m.data.validate(verbose=False, clean_customdata=False)
    fix_weights_and_parent(m)

base_blend = os.path.join(OUT_DIR, "sheru_base.blend")
bpy.ops.wm.save_as_mainfile(filepath=base_blend)

rig.animation_data.action = None
rig.data.pose_position = "POSE"
bpy.ops.object.select_all(action="DESELECT")
for o in (rig, body_obj, chest_mane, under):
    o.select_set(True)

sheru_glb = os.path.join(ROOT, "assets", "characters", "sheru", "sheru.glb")
bpy.ops.export_scene.gltf(
    filepath=sheru_glb,
    export_format="GLB",
    use_selection=True,
    export_skins=True,
    export_animations=True,
    export_animation_mode="NLA_TRACKS",
    export_apply=False,
)


def tri_count(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


lines = [
    f"Sheru_Body tris: {tri_count(body_obj)}",
    f"Sheru_ChestMane tris: {tri_count(chest_mane)}",
    f"Sheru_BodyUnder tris: {tri_count(under)}",
    f"Acc_Shades_Raw tris: {tri_count(shades_obj)}",
    f"Suit_Ref tris: {tri_count(suit_ref)}",
    f"Rig bones: {len(rig.data.bones)}",
    f"Actions: {len(bpy.data.actions)}",
]
with open(os.path.join(OUT_DIR, "split_report.txt"), "w") as f:
    f.write("\n".join(lines) + "\n")
print("\n".join(lines))
print("WROTE", base_blend)
print("WROTE", sheru_glb)
