"""G1c step 2: generate all 19 modelled 3D garments & accessories for Sheru on the shared rig.

Reads art/wardrobe/sheru_base.blend and produces:
  - assets/characters/sheru/wardrobe.glb (all 19 skinned meshes + shared sheru_rig, no animations)
  - art/wardrobe/wardrobe.blend
  - art/wardrobe/wardrobe_report.txt

Each mesh uses 1 shared material (M_Wardrobe) + UVMap (real cylindrical/planar fabric UVs) +
FLOAT_COLOR vertex attribute "Col":
  R = primary fabric zone (0..1)
  G = trim / lapel / accent / border / midsole zone (0..1)
  B = metallic gold / hardware zone (0..1)
  A = baked geometric AO (0.55..1.0)

Run:
  /Applications/Blender.app/Contents/MacOS/Blender -b art/wardrobe/sheru_base.blend -P tools/make_wardrobe.py -- .
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector
from mathutils.kdtree import KDTree

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["."]
ROOT = os.path.abspath(args[0])
OUT_DIR = os.path.join(ROOT, "art", "wardrobe")
GLB_OUT = os.path.join(ROOT, "assets", "characters", "sheru", "wardrobe.glb")

rig = bpy.data.objects["sheru_rig"]
suit_ref = bpy.data.objects["Suit_Ref"]
shades_raw = bpy.data.objects["Acc_Shades_Raw"]
rig.data.pose_position = "REST"
bpy.context.view_layer.update()

# Shared single material for all modular garments (Godot Toon.apply converts it to toon_character.gdshader)
mat_w = bpy.data.materials.new("M_Wardrobe")
nt = mat_w.node_tree
bsdf = nt.nodes.get("Principled BSDF")
if bsdf:
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"
    nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.82

# Build KDTree over Suit_Ref vertices for smooth Mixamo bone weight transfer
ref_verts = list(suit_ref.data.vertices)
ref_kd = KDTree(len(ref_verts))
for i, v in enumerate(ref_verts):
    ref_kd.insert(suit_ref.matrix_world @ v.co, i)
ref_kd.balance()
ref_vg_names = [vg.name for vg in suit_ref.vertex_groups]

# Load albedo & metallic maps only for classifying Acc_Shades_Raw (gold frame vs dark lens)
TEX = os.path.join(ROOT, "art", "textures", "sheru")
met_img = bpy.data.images.load(os.path.join(TEX, "sheru_metallic.png"))
MW, MH = met_img.size
mpx = list(met_img.pixels)


def samp_metal(uv: Vector) -> float:
    x = min(MW - 1, max(0, int(uv.x * MW)))
    y = min(MH - 1, max(0, int(uv.y * MH)))
    return mpx[(y * MW + x) * 4]


# --------------------------------------------------------------------------- mesh helpers

def new_obj_from_bmesh(name: str, bm: bmesh.types.BMesh) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat_w)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def clone_suit_ref(name: str) -> bpy.types.Object:
    bpy.ops.object.select_all(action="DESELECT")
    suit_ref.select_set(True)
    bpy.context.view_layer.objects.active = suit_ref
    bpy.ops.object.duplicate()
    ob = bpy.context.active_object
    ob.name = name
    ob.data.name = name
    for m in list(ob.modifiers):
        ob.modifiers.remove(m)
    ob.parent = None
    ob.matrix_world = suit_ref.matrix_world.copy()
    ob.data.materials.clear()
    ob.data.materials.append(mat_w)
    return ob


def bisect_keep(ob: bpy.types.Object, point: Vector, normal: Vector, clear_inner: bool, clear_outer: bool) -> None:
    """Slice mesh cleanly along a plane and delete one side."""
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bm = bmesh.from_edit_mesh(ob.data)
    geom = list(bm.verts) + list(bm.edges) + list(bm.faces)
    inv = ob.matrix_world.inverted()
    p_l = inv @ point
    n_l = (inv.to_3x3().transposed() @ normal).normalized()
    bmesh.ops.bisect_plane(
        bm, geom=geom, plane_co=p_l, plane_no=n_l,
        clear_inner=clear_inner, clear_outer=clear_outer,
    )
    bmesh.update_edit_mesh(ob.data)
    bpy.ops.object.mode_set(mode="OBJECT")


def offset_verts(ob: bpy.types.Object, offset_fn) -> None:
    """Displace vertices along smooth normals using offset_fn(world_pos) -> float."""
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bm = bmesh.from_edit_mesh(ob.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    inv = ob.matrix_world.inverted()
    m3 = ob.matrix_world.to_3x3()
    for v in bm.verts:
        wp = ob.matrix_world @ v.co
        wn = (m3 @ v.normal).normalized()
        d = offset_fn(wp)
        v.co = inv @ (wp + wn * d)
    bmesh.update_edit_mesh(ob.data)
    bpy.ops.object.mode_set(mode="OBJECT")


def cut_v_opening(ob: bpy.types.Object, z_bot: float, z_top: float, w_top: float, w_bot: float = 0.015) -> None:
    """Open a clean V-neck on the front chest (y < -0.05) for open-chest jackets/shirts."""
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bm = bmesh.from_edit_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    to_del = []
    for f in bm.faces:
        c = ob.matrix_world @ f.calc_center_median()
        if c.y < -0.05 and z_bot <= c.z <= z_top:
            t = (c.z - z_bot) / max(0.01, z_top - z_bot)
            hw = w_bot + (w_top - w_bot) * t
            if abs(c.x) < hw:
                to_del.append(f)
    if to_del:
        bmesh.ops.delete(bm, geom=to_del, context="FACES")
    bmesh.update_edit_mesh(ob.data)
    bpy.ops.object.mode_set(mode="OBJECT")


def add_cylinder_skirt(
    bm: bmesh.types.BMesh,
    inv_mw: Matrix,
    z_levels: list,
    rx_fn,
    ry_front_fn,
    ry_back_fn,
    segs: int = 24,
    back_vent_z: float = 0.94,
    front_slit_z: float = -1.0,
) -> list:
    """Add a cleanly contoured flared skirt/hem ring stack (with optional back tail-vent & front slit).
    Returns list of newly created BMFace objects.
    """
    rings = []
    # Leave a small rear vent around |x| < 0.042 for Sheru's tail, and optional front center slit
    angles = [i * 2.0 * math.pi / segs for i in range(segs)]
    for zi, z in enumerate(z_levels):
        ring_v = []
        rx = rx_fn(z)
        ryf = ry_front_fn(z)
        ryb = ry_back_fn(z)
        for a in angles:
            # angle 0 = +X, pi/2 = +Y (back), -pi/2 = -Y (front)
            cx = math.cos(a) * rx
            sy = math.sin(a)
            cy = sy * (ryb if sy >= 0 else ryf)
            # Push back center slightly inward near tail root or split at back vent
            if z < back_vent_z and sy > 0.85 and abs(cx) < 0.042:
                cy = min(cy, 0.115)
            wp = Vector((cx, cy, z))
            ring_v.append(bm.verts.new(inv_mw @ wp))
        rings.append(ring_v)

    faces = []
    for ri in range(len(rings) - 1):
        r0 = rings[ri]
        r1 = rings[ri + 1]
        z_mid = 0.5 * (z_levels[ri] + z_levels[ri + 1])
        for s in range(segs):
            sn = (s + 1) % segs
            a_mid = (s + 0.5) * 2.0 * math.pi / segs
            # Skip back tail vent faces below back_vent_z
            if z_mid < back_vent_z and math.sin(a_mid) > 0.92:
                continue
            # Skip front slit faces below front_slit_z
            if z_mid < front_slit_z and math.sin(a_mid) < -0.95:
                continue
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            faces.append(f)
    return faces


def add_box_part(bm: bmesh.types.BMesh, inv_mw: Matrix, center: Vector, size: Vector, rot_deg=(0, 0, 0), segs_bevel=0) -> list:
    mat_t = Matrix.Translation(center) @ Euler([math.radians(a) for a in rot_deg], "XYZ").to_matrix().to_4x4()
    mat_s = Matrix.Diagonal((size.x, size.y, size.z, 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=inv_mw @ mat_t @ mat_s)
    verts = ret["verts"]
    faces = list({f for v in verts for f in v.link_faces})
    if segs_bevel > 0:
        edges = list({e for f in faces for e in f.edges})
        ret_b = bmesh.ops.bevel(bm, geom=edges, offset=0.004, segments=segs_bevel, affect="EDGES")
        faces = [f for f in faces if f.is_valid] + list(ret_b.get("faces", []))
    return faces


def add_tube_loop(bm: bmesh.types.BMesh, inv_mw: Matrix, pts: list, radii: list, segs: int = 8, closed: bool = False) -> list:
    """Sweep a circular cross-section along 3D world-space centerline points."""
    rings = []
    n = len(pts)
    for i, p in enumerate(pts):
        if closed:
            t = (pts[(i + 1) % n] - pts[(i - 1) % n]).normalized()
        elif i == 0:
            t = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            t = (pts[-1] - pts[-2]).normalized()
        else:
            t = (pts[i + 1] - pts[i - 1]).normalized()
        up = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        u = t.cross(up).normalized()
        v = t.cross(u).normalized()
        r = radii[i]
        ring = []
        for s in range(segs):
            a = s * 2.0 * math.pi / segs
            wp = p + (u * math.cos(a) + v * math.sin(a)) * r
            ring.append(bm.verts.new(inv_mw @ wp))
        rings.append(ring)

    faces = []
    rc = len(rings) if closed else len(rings) - 1
    for i in range(rc):
        r0 = rings[i]
        r1 = rings[(i + 1) % len(rings)]
        for s in range(segs):
            sn = (s + 1) % segs
            faces.append(bm.faces.new((r0[s], r0[sn], r1[sn], r1[s])))
    if not closed and len(rings) >= 2:
        faces.append(bm.faces.new(list(reversed(rings[0]))))
        faces.append(bm.faces.new(rings[-1]))
    return faces


def add_collar_band(bm: bmesh.types.BMesh, inv_mw: Matrix, z0: float, z1: float, rx: float, ry: float, thick: float = 0.010, segs: int = 20, gap_front: float = 0.0, center_x: float = 0.0, center_y: float = -0.006) -> list:
    """Build a crisp double-walled mandarin / folded collar band around the neck."""
    faces = []
    inner_r0, inner_r1, outer_r0, outer_r1 = [], [], [], []
    angles = []
    for s in range(segs + 1):
        a = -math.pi * 0.5 + gap_front + (2.0 * math.pi - 2.0 * gap_front) * (s / segs)
        angles.append(a)
    for a in angles:
        ca, sa = math.cos(a), math.sin(a)
        inner_r0.append(bm.verts.new(inv_mw @ Vector((center_x + ca * rx, sa * ry + center_y, z0))))
        inner_r1.append(bm.verts.new(inv_mw @ Vector((center_x + ca * rx * 0.96, sa * ry * 0.96 + center_y, z1))))
        outer_r0.append(bm.verts.new(inv_mw @ Vector((center_x + ca * (rx + thick), sa * (ry + thick) + center_y, z0))))
        outer_r1.append(bm.verts.new(inv_mw @ Vector((center_x + ca * (rx + thick) * 0.96, sa * (ry + thick) * 0.96 + center_y, z1))))
    for s in range(segs):
        faces.append(bm.faces.new((outer_r0[s], outer_r0[s + 1], outer_r1[s + 1], outer_r1[s])))
        faces.append(bm.faces.new((inner_r1[s], inner_r1[s + 1], inner_r0[s + 1], inner_r0[s])))
        faces.append(bm.faces.new((outer_r1[s], outer_r1[s + 1], inner_r1[s + 1], inner_r1[s])))
    if gap_front > 0.01:
        faces.append(bm.faces.new((inner_r0[0], outer_r0[0], outer_r1[0], inner_r1[0])))
        faces.append(bm.faces.new((outer_r0[-1], inner_r0[-1], inner_r1[-1], outer_r1[-1])))
    return faces


def unwrap_cloth_uvs(ob: bpy.types.Object) -> None:
    """Assign clean cylindrical/planar garment UVs aligned with fabric grain (V vertical, U around)."""
    me = ob.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    bm = bmesh.new()
    bm.from_mesh(me)
    uvl = bm.loops.layers.uv.active
    for f in bm.faces:
        c = ob.matrix_world @ f.calc_center_median()
        is_arm = c.z > 1.25 and abs(c.x) > 0.23
        for l in f.loops:
            wp = ob.matrix_world @ l.vert.co
            if is_arm:
                # Sleeve UV: u around arm axis, v along sleeve length
                ang = math.atan2(wp.z - 1.45, wp.y) / (2.0 * math.pi) + 0.5
                l[uvl].uv = Vector((ang * 0.65, abs(wp.x) * 1.25))
            elif wp.z < 0.96 and abs(wp.x) > 0.015:
                # Leg UV: u around leg axis, v along height
                cx = 0.108 if wp.x > 0 else -0.108
                ang = math.atan2(wp.y, wp.x - cx) / (2.0 * math.pi) + 0.5
                l[uvl].uv = Vector((ang * 0.75 + (0.2 if wp.x < 0 else 0.0), wp.z * 1.25))
            else:
                # Torso / head / shoe UV: continuous cylindrical around Z
                ang = math.atan2(wp.y, wp.x) / (2.0 * math.pi) + 0.5
                l[uvl].uv = Vector((ang * 1.15, wp.z * 1.25))
    bm.to_mesh(me)
    bm.free()


def set_vertex_colors(ob: bpy.types.Object, color_fn) -> None:
    """Paint FLOAT_COLOR attribute 'Col' using color_fn(world_pos, face_normal, face_idx) -> (r,g,b,a)."""
    me = ob.data
    while me.color_attributes:
        me.color_attributes.remove(me.color_attributes[0])
    ca = me.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="CORNER")
    me.color_attributes.active_color = ca
    m3 = ob.matrix_world.to_3x3()
    for pi, p in enumerate(me.polygons):
        wn = (m3 @ p.normal).normalized()
        for li in p.loop_indices:
            vi = me.loops[li].vertex_index
            wp = ob.matrix_world @ me.vertices[vi].co
            ca.data[li].color = color_fn(wp, wn, pi)


def transfer_weights(ob: bpy.types.Object, hem_z_start: float = -1.0, hem_strength: float = 0.78, force_bone: str = "") -> None:
    """Assign smooth Mixamo + optional Hem spring-bone weights, then bind Armature."""
    for vg in list(ob.vertex_groups):
        ob.vertex_groups.remove(vg)
    if force_bone:
        vg = ob.vertex_groups.new(name=force_bone)
        vg.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    else:
        for bname in ref_vg_names + ["Hem_Front", "Hem_Back", "Hem_L", "Hem_R"]:
            ob.vertex_groups.new(name=bname)
        for v in ob.data.vertices:
            wp = ob.matrix_world @ v.co
            # Query 4 nearest verts on Suit_Ref
            hits = ref_kd.find_n(wp, 4)
            w_map = {}
            tot = 0.0
            for _co, idx, dist in hits:
                inv_d = 1.0 / max(0.002, dist)
                tot += inv_d
                for g in ref_verts[idx].groups:
                    if g.weight > 0.0:
                        bn = ref_vg_names[g.group]
                        w_map[bn] = w_map.get(bn, 0.0) + g.weight * inv_d
            if tot > 0:
                for bn in list(w_map.keys()):
                    w_map[bn] /= tot

            # Blend lower coat/skirt/drape verts onto directional Hem_* spring bones
            if hem_z_start > 0.0 and wp.z < hem_z_start:
                t = min(1.0, max(0.0, (hem_z_start - wp.z) / 0.24)) * hem_strength
                # Keep legs clean if this is a garment skirt: replace leg influence with Hips + Hem_*
                w_hips = sum(val for k, val in w_map.items() if "UpLeg" in k or "Leg" in k or k == "mixamorig:Hips")
                for k in list(w_map.keys()):
                    if "UpLeg" in k or "Leg" in k or k == "mixamorig:Hips":
                        del w_map[k]
                w_map["mixamorig:Hips"] = w_hips * (1.0 - t)
                ang = math.atan2(wp.y, wp.x)
                # Blend smoothly across the 4 directional hem bones
                wf = max(0.0, -math.sin(ang))
                wb = max(0.0, math.sin(ang))
                wl = max(0.0, math.cos(ang))
                wr = max(0.0, -math.cos(ang))
                wsum = max(1e-5, wf + wb + wl + wr)
                w_map["Hem_Front"] = w_map.get("Hem_Front", 0.0) + w_hips * t * (wf / wsum)
                w_map["Hem_Back"] = w_map.get("Hem_Back", 0.0) + w_hips * t * (wb / wsum)
                w_map["Hem_L"] = w_map.get("Hem_L", 0.0) + w_hips * t * (wl / wsum)
                w_map["Hem_R"] = w_map.get("Hem_R", 0.0) + w_hips * t * (wr / wsum)

            # Normalize and assign (top 4 influences)
            top4 = sorted(w_map.items(), key=lambda kv: kv[1], reverse=True)[:4]
            s = sum(val for _, val in top4) or 1.0
            for bn, val in top4:
                ob.vertex_groups[bn].add([v.index], val / s, "REPLACE")

    ob.data.validate(verbose=False, clean_customdata=False)
    ob.parent = rig
    ob.matrix_parent_inverse = rig.matrix_world.inverted()
    for m in list(ob.modifiers):
        ob.modifiers.remove(m)
    ob.modifiers.new("Armature", "ARMATURE").object = rig


def decimate_if_over(ob: bpy.types.Object, max_tris: int) -> None:
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if tris <= max_tris:
        return
    for m in list(ob.modifiers):
        ob.modifiers.remove(m)
    dm = ob.modifiers.new("Dec", "DECIMATE")
    dm.ratio = max_tris / float(tris)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier="Dec")


def add_details_to_object(ob: bpy.types.Object, build_fn) -> set:
    """Run build_fn(bm, inv_mw) and return the set of newly added face indices (after joining)."""
    bm = bmesh.new()
    inv = ob.matrix_world.inverted()
    build_fn(bm, inv)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    tmp_me = bpy.data.meshes.new("_tmp_det")
    bm.to_mesh(tmp_me)
    bm.free()
    tmp_me.materials.append(mat_w)
    tmp_ob = bpy.data.objects.new("_tmp_det", tmp_me)
    tmp_ob.matrix_world = ob.matrix_world.copy()
    bpy.context.collection.objects.link(tmp_ob)

    orig_faces = len(ob.data.polygons)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    tmp_ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    return set(range(orig_faces, len(ob.data.polygons)))


# --------------------------------------------------------------------------- TOPS (6)

def build_top_suit() -> bpy.types.Object:
    ob = clone_suit_ref("Top_suit")
    bisect_keep(ob, Vector((0, 0, 0.90)), Vector((0, 0, 1)), clear_inner=True, clear_outer=False)
    offset_verts(ob, lambda p: 0.006 if abs(p.x) < 0.24 else 0.005)
    cut_v_opening(ob, 1.15, 1.56, 0.105, 0.018)

    def details(bm, inv):
        # Flared suit jacket skirt (z=0.77..0.90) with back tail-vent
        add_cylinder_skirt(
            bm, inv, [0.905, 0.84, 0.77],
            rx_fn=lambda z: 0.175 + (0.905 - z) * 0.18,
            ry_front_fn=lambda z: 0.135 + (0.905 - z) * 0.12,
            ry_back_fn=lambda z: 0.145 + (0.905 - z) * 0.14,
            segs=24, back_vent_z=0.90, front_slit_z=0.81,
        )
        # Peaked lapels along V-opening + shawl neck collar
        for side in (1, -1):
            pts = [
                Vector((0.022 * side, -0.160, 1.16)),
                Vector((0.068 * side, -0.182, 1.33)),
                Vector((0.105 * side, -0.172, 1.48)),
                Vector((0.088 * side, -0.090, 1.56)),
                Vector((0.030 * side,  0.070, 1.57)),
            ]
            add_tube_loop(bm, inv, pts, [0.014, 0.026, 0.032, 0.024, 0.018], segs=6)
        # Pocket square + welt on left chest (+X)
        add_box_part(bm, inv, Vector((0.115, -0.172, 1.38)), Vector((0.065, 0.014, 0.016)), (0, 0, -10))
        add_box_part(bm, inv, Vector((0.115, -0.174, 1.40)), Vector((0.045, 0.012, 0.026)), (12, 0, -10))
        # 2 gold jacket buttons + cuff buttons
        for bz in (1.12, 1.01):
            add_box_part(bm, inv, Vector((0.0, -0.156, bz)), Vector((0.022, 0.014, 0.022)), (0, 45, 0))
        for side in (1, -1):
            add_box_part(bm, inv, Vector((0.77 * side, -0.055, 1.45)), Vector((0.022, 0.012, 0.014)))

    extra = add_details_to_object(ob, details)
    unwrap_cloth_uvs(ob)

    def col(wp, wn, pi):
        # Gold buttons/pocket hardware
        if pi in extra and (
            (abs(wp.x) < 0.025 and wp.y < -0.13 and 0.98 < wp.z < 1.16)
            or (abs(wp.x) > 0.72 and wp.z < 1.48)
        ):
            return (0.0, 0.0, 1.0, 0.95)
        # Satin lapels, cuffs, pocket square, collar
        is_lapel = pi in extra and wp.z > 1.14 and wp.y < -0.02
        is_cuff = abs(wp.x) > 0.72
        if is_lapel or is_cuff:
            return (0.1, 1.0, 0.0, 0.88)
        ao = 0.72 if wp.z < 0.80 else (0.78 if abs(wp.x) > 0.22 and wp.z < 1.38 else 0.94)
        return (1.0, 0.0, 0.0, ao)

    set_vertex_colors(ob, col)
    transfer_weights(ob, hem_z_start=0.90, hem_strength=0.65)
    return ob


def build_top_sherwani() -> bpy.types.Object:
    ob = clone_suit_ref("Top_sherwani")
    bisect_keep(ob, Vector((0, 0, 0.90)), Vector((0, 0, 1)), clear_inner=True, clear_outer=False)
    offset_verts(ob, lambda p: 0.010 if abs(p.x) < 0.24 else 0.008)

    def details(bm, inv):
        # Long royal knee-length coat skirt (z=0.905 -> 0.56) with front overlap slit + back tail-vent
        add_cylinder_skirt(
            bm, inv, [0.905, 0.82, 0.73, 0.64, 0.56],
            rx_fn=lambda z: 0.180 + (0.905 - z) * 0.24,
            ry_front_fn=lambda z: 0.140 + (0.905 - z) * 0.20,
            ry_back_fn=lambda z: 0.155 + (0.905 - z) * 0.22,
            segs=24, back_vent_z=0.90, front_slit_z=0.76,
        )
        # Tall mandarin collar (z=1.50..1.585)
        add_collar_band(bm, inv, 1.495, 1.585, 0.085, 0.088, thick=0.014, segs=20, gap_front=0.06)
        # Central vertical gold-embroidered placket strip (z=0.80..1.52)
        add_box_part(bm, inv, Vector((0.0, -0.178, 1.16)), Vector((0.038, 0.016, 0.72)))
        # 7 royal gold buttons down the front placket
        for i in range(7):
            bz = 1.48 - i * 0.095
            by = -0.165 - (0.025 if 1.25 < bz < 1.45 else 0.008)
            add_box_part(bm, inv, Vector((0.0, by, bz)), Vector((0.020, 0.016, 0.020)), (0, 45, 0))
        # Zari cuff rings
        for side in (1, -1):
            add_tube_loop(bm, inv, [
                Vector((0.77 * side, 0.0, 1.46)),
                Vector((0.77 * side, 0.062, 1.46)),
                Vector((0.77 * side, 0.0, 1.522)),
                Vector((0.77 * side, -0.062, 1.46)),
                Vector((0.77 * side, 0.0, 1.398)),
            ], [0.012] * 5, segs=6, closed=True)

    extra = add_details_to_object(ob, details)
    unwrap_cloth_uvs(ob)

    def col(wp, wn, pi):
        # Buttons = gold metal
        if pi in extra and abs(wp.x) < 0.015 and wp.y < -0.155 and 0.88 < wp.z < 1.51:
            return (0.0, 0.0, 1.0, 0.98)
        # Zari trim on mandarin collar, front placket, cuffs, and bottom hem border
        is_trim = (
            wp.z > 1.495
            or (wp.z < 0.62)
            or abs(wp.x) > 0.71
            or (abs(wp.x) < 0.032 and wp.y < -0.13 and wp.z > 0.78)
        )
        if is_trim:
            return (0.5, 1.0, 0.0, 0.92)
        ao = 0.72 if wp.z < 0.60 else 0.94
        return (1.0, 0.0, 0.0, ao)

    set_vertex_colors(ob, col)
    transfer_weights(ob, hem_z_start=0.90, hem_strength=0.82)
    return ob


def build_top_bandhgala() -> bpy.types.Object:
    ob = clone_suit_ref("Top_bandhgala")
    bisect_keep(ob, Vector((0, 0, 0.90)), Vector((0, 0, 1)), clear_inner=True, clear_outer=False)
    offset_verts(ob, lambda p: 0.008 if abs(p.x) < 0.24 else 0.006)

    def details(bm, inv):
        # Tailored crisp mid-hip hem (z=0.905..0.78)
        add_cylinder_skirt(
            bm, inv, [0.905, 0.84, 0.78],
            rx_fn=lambda z: 0.175 + (0.905 - z) * 0.14,
            ry_front_fn=lambda z: 0.135 + (0.905 - z) * 0.08,
            ry_back_fn=lambda z: 0.145 + (0.905 - z) * 0.10,
            segs=24, back_vent_z=0.88, front_slit_z=-1.0,
        )
        # Structured closed mandarin collar
        add_collar_band(bm, inv, 1.50, 1.585, 0.084, 0.086, thick=0.013, segs=20, gap_front=0.0)
        # Angled welt pocket + pocket square on chest
        add_box_part(bm, inv, Vector((0.11, -0.178, 1.38)), Vector((0.068, 0.015, 0.014)), (0, 0, -12))
        add_box_part(bm, inv, Vector((0.11, -0.180, 1.40)), Vector((0.044, 0.010, 0.024)), (10, 0, -12))
        # 5 metal buttons
        for i in range(5):
            bz = 1.47 - i * 0.115
            by = -0.168 - (0.022 if 1.25 < bz < 1.45 else 0.006)
            add_box_part(bm, inv, Vector((0.0, by, bz)), Vector((0.018, 0.014, 0.018)), (0, 45, 0))

    extra = add_details_to_object(ob, details)
    unwrap_cloth_uvs(ob)

    def col(wp, wn, pi):
        if pi in extra and abs(wp.x) < 0.015 and wp.y < -0.155 and 0.98 < wp.z < 1.50:
            return (0.0, 0.0, 1.0, 0.96)
        if wp.z > 1.50 or abs(wp.x) > 0.73 or (pi in extra and wp.x > 0.07 and wp.z > 1.36):
            return (0.2, 1.0, 0.0, 0.90)
        return (1.0, 0.0, 0.0, 0.93)

    set_vertex_colors(ob, col)
    transfer_weights(ob, hem_z_start=0.90, hem_strength=0.60)
    return ob


def build_top_kurta() -> bpy.types.Object:
    # Inner flowing kurta (torso + sleeves + long slit skirt) + outer sleeveless Nehru vest!
    ob = clone_suit_ref("Top_kurta")
    bisect_keep(ob, Vector((0, 0, 0.90)), Vector((0, 0, 1)), clear_inner=True, clear_outer=False)
    offset_verts(ob, lambda p: 0.005 if abs(p.x) < 0.24 else 0.006)

    def details(bm, inv):
        # Kurta long skirt (z=0.905 -> 0.65) with side slits + back tail-vent
        add_cylinder_skirt(
            bm, inv, [0.905, 0.82, 0.73, 0.65],
            rx_fn=lambda z: 0.175 + (0.905 - z) * 0.20,
            ry_front_fn=lambda z: 0.135 + (0.905 - z) * 0.16,
            ry_back_fn=lambda z: 0.145 + (0.905 - z) * 0.18,
            segs=24, back_vent_z=0.90, front_slit_z=0.73,
        )
        # Kurta collar
        add_collar_band(bm, inv, 1.50, 1.565, 0.082, 0.084, thick=0.010, segs=20, gap_front=0.08)

    kurta_extra = add_details_to_object(ob, details)

    # Outer sleeveless Nehru Vest (built from a second torso-only shell +11 mm proud of kurta!)
    vest = clone_suit_ref("_tmp_vest")
    bisect_keep(vest, Vector((0, 0, 0.91)), Vector((0, 0, 1)), clear_inner=True, clear_outer=False)
    bisect_keep(vest, Vector(( 0.215, 0, 0)), Vector((1, 0, 0)), clear_inner=False, clear_outer=True)
    bisect_keep(vest, Vector((-0.215, 0, 0)), Vector((-1, 0, 0)), clear_inner=False, clear_outer=True)
    offset_verts(vest, lambda p: 0.013)

    def vest_details(bm, inv):
        # Vest mandarin collar + front pocket + 5 buttons
        add_collar_band(bm, inv, 1.49, 1.575, 0.089, 0.091, thick=0.013, segs=20, gap_front=0.05)
        add_box_part(bm, inv, Vector((0.10, -0.184, 1.37)), Vector((0.064, 0.014, 0.014)), (0, 0, -8))
        add_box_part(bm, inv, Vector((0.10, -0.186, 1.39)), Vector((0.042, 0.010, 0.022)), (10, 0, -8))
        for i in range(5):
            bz = 1.47 - i * 0.115
            by = -0.175 - (0.024 if 1.25 < bz < 1.45 else 0.008)
            add_box_part(bm, inv, Vector((0.0, by, bz)), Vector((0.018, 0.014, 0.018)), (0, 45, 0))

    vest_extra = add_details_to_object(vest, vest_details)

    # Color vest BEFORE joining into ob so vest gets G=1 (contrast Nehru bandi) & kurta gets R=1!
    unwrap_cloth_uvs(ob)
    unwrap_cloth_uvs(vest)
    set_vertex_colors(ob, lambda wp, wn, pi: (1.0, 0.25 if wp.z < 0.70 else 0.0, 0.0, 0.90 if wp.z > 0.70 else 0.78))
    set_vertex_colors(vest, lambda wp, wn, pi: (
        (0.0, 0.0, 1.0, 0.98) if (pi in vest_extra and abs(wp.x) < 0.015 and wp.y < -0.16 and wp.z < 1.50)
        else (0.15, 1.0, 0.0, 0.92 if wp.z > 0.95 else 0.80)
    ))

    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    vest.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()

    transfer_weights(ob, hem_z_start=0.90, hem_strength=0.75)
    return ob


def build_top_shirt() -> bpy.types.Object:
    ob = clone_suit_ref("Top_shirt")
    # Waist length + sleeves rolled up cleanly at |x| = 0.58 (reveals Sheru's fur forearms & watch!)
    bisect_keep(ob, Vector((0, 0, 0.85)), Vector((0, 0, 1)), clear_inner=True, clear_outer=False)
    bisect_keep(ob, Vector(( 0.58, 0, 0)), Vector((1, 0, 0)), clear_inner=False, clear_outer=True)
    bisect_keep(ob, Vector((-0.58, 0, 0)), Vector((-1, 0, 0)), clear_inner=False, clear_outer=True)
    offset_verts(ob, lambda p: 0.005)
    # Deep open-collar V revealing chest fur + chains
    cut_v_opening(ob, 1.18, 1.56, 0.115, 0.025)

    def details(bm, inv):
        # Rolled-up cuff bands at x = ±0.57
        for side in (1, -1):
            add_tube_loop(bm, inv, [
                Vector((0.57 * side, 0.0, 1.545)),
                Vector((0.57 * side, 0.085, 1.46)),
                Vector((0.57 * side, 0.0, 1.375)),
                Vector((0.57 * side, -0.085, 1.46)),
            ], [0.022] * 4, segs=8, closed=True)
        # Wide turned-down open Bollywood shirt collar flaps
        for side in (1, -1):
            pts = [
                Vector((0.028 * side, -0.165, 1.20)),
                Vector((0.082 * side, -0.180, 1.38)),
                Vector((0.112 * side, -0.145, 1.52)),
                Vector((0.080 * side, -0.030, 1.57)),
                Vector((0.020 * side,  0.075, 1.57)),
            ]
            add_tube_loop(bm, inv, pts, [0.012, 0.024, 0.030, 0.024, 0.018], segs=6)
        # Curved casual shirt hem (z=0.85 -> 0.79)
        add_cylinder_skirt(
            bm, inv, [0.855, 0.80],
            rx_fn=lambda z: 0.172,
            ry_front_fn=lambda z: 0.132,
            ry_back_fn=lambda z: 0.142,
            segs=24, back_vent_z=0.85, front_slit_z=0.82,
        )
        # Lower placket buttons
        for bz in (1.14, 1.03, 0.92):
            add_box_part(bm, inv, Vector((0.0, -0.152, bz)), Vector((0.014, 0.010, 0.014)))

    extra = add_details_to_object(ob, details)
    unwrap_cloth_uvs(ob)

    def col(wp, wn, pi):
        if pi in extra and abs(wp.x) < 0.012 and wp.z < 1.16:
            return (0.0, 0.0, 1.0, 0.95)
        if pi in extra and (abs(wp.x) > 0.52 or wp.z > 1.30):
            return (0.2, 1.0, 0.0, 0.90)
        return (1.0, 0.0, 0.0, 0.94 if wp.z > 0.86 else 0.84)

    set_vertex_colors(ob, col)
    transfer_weights(ob, hem_z_start=0.86, hem_strength=0.45)
    return ob


def build_top_jacket() -> bpy.types.Object:
    ob = clone_suit_ref("Top_jacket")
    bisect_keep(ob, Vector((0, 0, 0.87)), Vector((0, 0, 1)), clear_inner=True, clear_outer=False)
    offset_verts(ob, lambda p: 0.010 if abs(p.x) < 0.24 else 0.008)
    cut_v_opening(ob, 1.24, 1.56, 0.100, 0.025)

    def details(bm, inv):
        # Asymmetric biker lapels + studs
        for side in (1, -1):
            pts = [
                Vector((0.030 * side, -0.175, 1.25)),
                Vector((0.095 * side, -0.188, 1.39)),
                Vector((0.115 * side, -0.165, 1.51)),
                Vector((0.075 * side, -0.050, 1.57)),
                Vector((0.025 * side,  0.075, 1.57)),
            ]
            add_tube_loop(bm, inv, pts, [0.016, 0.030, 0.034, 0.022, 0.016], segs=6)
            # Shoulder epaulettes
            add_box_part(bm, inv, Vector((0.20 * side, 0.0, 1.545)), Vector((0.11, 0.065, 0.018)), (0, 10 * side, 0))
            # Zipped cuffs
            add_box_part(bm, inv, Vector((0.77 * side, -0.055, 1.46)), Vector((0.055, 0.014, 0.022)))
        # Diagonal metallic biker front zipper + waist biker belt + buckle
        add_box_part(bm, inv, Vector((-0.04, -0.178, 1.07)), Vector((0.016, 0.016, 0.36)), (0, 12, 0))
        add_cylinder_skirt(
            bm, inv, [0.905, 0.865],
            rx_fn=lambda z: 0.182,
            ry_front_fn=lambda z: 0.145,
            ry_back_fn=lambda z: 0.155,
            segs=24, back_vent_z=0.86, front_slit_z=-1.0,
        )
        add_box_part(bm, inv, Vector((0.0, -0.155, 0.885)), Vector((0.055, 0.022, 0.042)))

    extra = add_details_to_object(ob, details)
    unwrap_cloth_uvs(ob)

    def col(wp, wn, pi):
        # Metallic zipper, belt buckle, shoulder studs, cuff zips
        is_metal = pi in extra and (
            (wp.z < 0.91 and abs(wp.x) < 0.035 and wp.y < -0.13)
            or (0.91 < wp.z < 1.25 and wp.y < -0.15 and abs(wp.x + 0.04) < 0.025)
            or (abs(wp.x) > 0.73 and wp.y < -0.04)
        )
        if is_metal:
            return (0.0, 0.0, 1.0, 0.98)
        if pi in extra and (wp.z > 1.24 or abs(wp.x) > 0.17):
            return (0.3, 1.0, 0.0, 0.88)
        return (1.0, 0.0, 0.0, 0.90 if wp.z > 0.90 else 0.78)

    set_vertex_colors(ob, col)
    transfer_weights(ob, hem_z_start=0.89, hem_strength=0.35)
    return ob


# --------------------------------------------------------------------------- BOTTOMS (4)

def build_bot_trousers() -> bpy.types.Object:
    ob = clone_suit_ref("Bot_trousers")
    bisect_keep(ob, Vector((0, 0, 0.98)), Vector((0, 0, 1)), clear_inner=False, clear_outer=True)
    offset_verts(ob, lambda p: 0.005)

    def details(bm, inv):
        # Tailored waistband + belt + gold buckle
        add_cylinder_skirt(
            bm, inv, [0.985, 0.945],
            rx_fn=lambda z: 0.172,
            ry_front_fn=lambda z: 0.134,
            ry_back_fn=lambda z: 0.145,
            segs=24, back_vent_z=1.0, front_slit_z=-1.0,
        )
        add_box_part(bm, inv, Vector((0.0, -0.145, 0.965)), Vector((0.045, 0.018, 0.036)))

    extra = add_details_to_object(ob, details)
    unwrap_cloth_uvs(ob)

    def col(wp, wn, pi):
        if pi in extra and abs(wp.x) < 0.03 and wp.y < -0.12:
            return (0.0, 0.0, 1.0, 0.95)
        if wp.z > 0.94:
            return (0.2, 0.6, 0.0, 0.80)
        return (1.0, 0.0, 0.0, 0.85 if wp.z > 0.82 else 0.94)

    set_vertex_colors(ob, col)
    transfer_weights(ob)
    return ob


def build_bot_churidar() -> bpy.types.Object:
    ob = clone_suit_ref("Bot_churidar")
    bisect_keep(ob, Vector((0, 0, 0.98)), Vector((0, 0, 1)), clear_inner=False, clear_outer=True)

    # Taper calves slim and add iconic churidar stacked ankle folds (z=0.11..0.34)
    def churidar_disp(wp: Vector) -> float:
        if wp.z > 0.62:
            return 0.006   # slightly fuller thigh
        if wp.z > 0.34:
            return 0.001   # slim fitted calf
        # Signature horizontal stacked fabric gathers at ankle
        wave = math.sin((wp.z - 0.11) * 2.0 * math.pi / 0.036)
        return 0.005 + max(0.0, wave) * 0.012

    offset_verts(ob, churidar_disp)

    def details(bm, inv):
        # Sculpted ankle churi rings for silhouette punch
        for side in (1, -1):
            for zi in range(5):
                zz = 0.13 + zi * 0.040
                r_ring = 0.062 + (zi % 2) * 0.007
                cx = 0.108 * side
                pts = [
                    Vector((cx + r_ring, 0.0, zz)),
                    Vector((cx, r_ring, zz)),
                    Vector((cx - r_ring, 0.0, zz)),
                    Vector((cx, -r_ring, zz)),
                ]
                add_tube_loop(bm, inv, pts, [0.011] * 4, segs=6, closed=True)

    add_details_to_object(ob, details)
    unwrap_cloth_uvs(ob)
    set_vertex_colors(ob, lambda wp, wn, pi: (1.0, 0.25 if wp.z < 0.18 else 0.0, 0.0, 0.82 if wp.z < 0.32 else 0.94))
    transfer_weights(ob)
    return ob


def build_bot_dhoti() -> bpy.types.Object:
    ob = clone_suit_ref("Bot_dhoti")
    bisect_keep(ob, Vector((0, 0, 0.98)), Vector((0, 0, 1)), clear_inner=False, clear_outer=True)

    # Dramatic billowing dhoti thigh drape tapering cleanly to narrow ankle cuffs
    def dhoti_disp(wp: Vector) -> float:
        if wp.z < 0.24:
            return 0.004
        if wp.z > 0.88:
            return 0.012
        # Peak billow around z=0.58 (mid-thigh/knee fold)
        t = math.sin(min(1.0, max(0.0, (wp.z - 0.24) / 0.64)) * math.pi)
        pleat = 0.008 * math.sin(wp.y * 28.0)
        return 0.006 + t * 0.042 + pleat * t

    offset_verts(ob, dhoti_disp)

    def details(bm, inv):
        # Gold zari waistband + central pleated front dhoti drape apron (weighted partly to Hem_Front!)
        add_cylinder_skirt(
            bm, inv, [0.985, 0.935],
            rx_fn=lambda z: 0.178,
            ry_front_fn=lambda z: 0.145,
            ry_back_fn=lambda z: 0.152,
            segs=24, back_vent_z=1.0, front_slit_z=-1.0,
        )
        # Front pleated apron panel (z=0.94 -> 0.50)
        rows = []
        for zi, z in enumerate([0.94, 0.82, 0.70, 0.58, 0.48]):
            w_ap = 0.075 - (0.94 - z) * 0.055
            y_ap = -0.158 - math.sin((0.94 - z) / 0.46 * math.pi) * 0.025
            r = []
            for xi in range(5):
                tx = -1.0 + xi * 0.5
                rib = 0.008 if xi % 2 == 1 else 0.0
                r.append(bm.verts.new(inv @ Vector((tx * w_ap, y_ap - rib, z))))
            rows.append(r)
        for ri in range(len(rows) - 1):
            for ci in range(4):
                bm.faces.new((rows[ri][ci], rows[ri][ci + 1], rows[ri + 1][ci + 1], rows[ri + 1][ci]))

    extra = add_details_to_object(ob, details)
    unwrap_cloth_uvs(ob)

    def col(wp, wn, pi):
        if wp.z > 0.93 or wp.z < 0.15 or (pi in extra and wp.z < 0.53):
            return (0.2, 1.0, 0.0, 0.90)
        return (1.0, 0.0, 0.0, 0.88 if wp.y < -0.12 else 0.94)

    set_vertex_colors(ob, col)
    transfer_weights(ob, hem_z_start=0.88, hem_strength=0.45)
    return ob


def build_bot_cargo() -> bpy.types.Object:
    ob = clone_suit_ref("Bot_cargo")
    bisect_keep(ob, Vector((0, 0, 0.98)), Vector((0, 0, 1)), clear_inner=False, clear_outer=True)
    offset_verts(ob, lambda p: 0.011 if p.z > 0.18 else 0.008)

    def details(bm, inv):
        # 3D side cargo pockets + top flaps + snap buttons on outer thighs + belt
        for side in (1, -1):
            cx = 0.195 * side
            add_box_part(bm, inv, Vector((cx, -0.01, 0.62)), Vector((0.042, 0.13, 0.16)), (0, 4 * side, 0))
            add_box_part(bm, inv, Vector((cx + 0.005 * side, -0.01, 0.705)), Vector((0.048, 0.138, 0.024)), (0, 4 * side, 0))
            add_box_part(bm, inv, Vector((cx + 0.025 * side, -0.04, 0.705)), Vector((0.012, 0.014, 0.014)))
            add_box_part(bm, inv, Vector((cx + 0.025 * side,  0.02, 0.705)), Vector((0.012, 0.014, 0.014)))
            # Knee gusset pads
            add_box_part(bm, inv, Vector((0.108 * side, -0.095, 0.51)), Vector((0.09, 0.026, 0.10)))
        add_cylinder_skirt(
            bm, inv, [0.985, 0.940],
            rx_fn=lambda z: 0.178,
            ry_front_fn=lambda z: 0.142,
            ry_back_fn=lambda z: 0.150,
            segs=24, back_vent_z=1.0, front_slit_z=-1.0,
        )
        add_box_part(bm, inv, Vector((0.0, -0.152, 0.962)), Vector((0.056, 0.020, 0.042)))

    extra = add_details_to_object(ob, details)
    unwrap_cloth_uvs(ob)

    def col(wp, wn, pi):
        is_hw = pi in extra and (
            (wp.z > 0.93 and abs(wp.x) < 0.035 and wp.y < -0.12)
            or (0.69 < wp.z < 0.72 and abs(wp.x) > 0.21)
        )
        if is_hw:
            return (0.0, 0.0, 1.0, 0.96)
        if pi in extra and wp.z < 0.92:
            return (0.3, 1.0, 0.0, 0.86)
        return (1.0, 0.0, 0.0, 0.92)

    set_vertex_colors(ob, col)
    transfer_weights(ob)
    return ob


# --------------------------------------------------------------------------- SHOES (5)

def build_shoe_pair(name: str, builder_fn, color_fn, max_tris: int = 750) -> bpy.types.Object:
    bm = bmesh.new()
    inv = Matrix.Identity(4)
    for side in (1, -1):
        builder_fn(bm, inv, side)
    ob = new_obj_from_bmesh(name, bm)
    unwrap_cloth_uvs(ob)
    set_vertex_colors(ob, color_fn)
    decimate_if_over(ob, max_tris)

    # Weight each shoe vertex strictly to LeftFoot / LeftToeBase / LeftLeg (for boots)
    for s in ("Left", "Right"):
        for part in ("Leg", "Foot", "ToeBase"):
            ob.vertex_groups.new(name=f"mixamorig:{s}{part}")
    for v in ob.data.vertices:
        wp = ob.matrix_world @ v.co
        s = "Left" if wp.x > 0 else "Right"
        if wp.z > 0.12:
            t = min(1.0, max(0.0, (wp.z - 0.12) / 0.10))
            ob.vertex_groups[f"mixamorig:{s}Leg"].add([v.index], t, "REPLACE")
            ob.vertex_groups[f"mixamorig:{s}Foot"].add([v.index], 1.0 - t, "REPLACE")
        elif wp.y < -0.085:
            ob.vertex_groups[f"mixamorig:{s}ToeBase"].add([v.index], 0.85, "REPLACE")
            ob.vertex_groups[f"mixamorig:{s}Foot"].add([v.index], 0.15, "REPLACE")
        else:
            ob.vertex_groups[f"mixamorig:{s}Foot"].add([v.index], 1.0, "REPLACE")
    ob.data.validate(verbose=False, clean_customdata=False)
    ob.parent = rig
    ob.matrix_parent_inverse = rig.matrix_world.inverted()
    ob.modifiers.new("Armature", "ARMATURE").object = rig
    return ob


def build_shoe_oxford() -> bpy.types.Object:
    def one(bm, inv, side):
        cx = 0.108 * side
        # Sole + heel
        add_box_part(bm, inv, Vector((cx, -0.055, 0.010)), Vector((0.108, 0.210, 0.020)), segs_bevel=1)
        add_box_part(bm, inv, Vector((cx,  0.015, 0.020)), Vector((0.102, 0.068, 0.024)))
        # Sleek almond upper
        ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
        for v in ret["verts"]:
            lx, ly, lz = v.co.x, v.co.y, v.co.z
            wz = max(0.015, 0.056 + lz * (0.044 if ly > -0.2 else 0.028))
            wx = cx + lx * (0.054 if ly > -0.5 else 0.045)
            wy = -0.055 + ly * 0.105
            v.co = Vector((wx, wy, wz))
        # Ankle collar
        add_collar_band(bm, inv, 0.075, 0.115, 0.048, 0.055, thick=0.008, segs=12, center_x=cx, center_y=-0.005)

    def col(wp, wn, pi):
        if wp.z < 0.022:
            return (0.0, 0.0, 0.0, 0.78)   # dark sole
        return (0.0, 0.0, 0.0, 0.92)       # sleek patent dark leather (keep classic Sheru shoe look!)

    return build_shoe_pair("Shoe_oxford", one, col, 650)


def build_shoe_jutti() -> bpy.types.Object:
    def one(bm, inv, side):
        cx = 0.108 * side
        # Thin leather sole
        add_box_part(bm, inv, Vector((cx, -0.060, 0.008)), Vector((0.104, 0.215, 0.014)), segs_bevel=1)
        # Low-cut curved mojari upper + iconic upturned curled nokh toe tip!
        pts = [
            Vector((cx,  0.035, 0.042)),
            Vector((cx, -0.045, 0.040)),
            Vector((cx, -0.125, 0.038)),
            Vector((cx, -0.175, 0.055)),
            Vector((cx, -0.195, 0.095)),
            Vector((cx, -0.180, 0.120)),
        ]
        radii = [0.052, 0.055, 0.048, 0.026, 0.012, 0.005]
        add_tube_loop(bm, inv, pts, radii, segs=10, closed=False)

    def col(wp, wn, pi):
        if wp.z < 0.016:
            return (0.0, 0.0, 0.0, 0.80)
        # Gold embroidery tip & edge trim
        if wp.y < -0.16 or wp.z > 0.068:
            return (0.2, 0.9, 1.0, 0.96)
        return (0.5, 1.0, 0.0, 0.92)   # rich cream/gold embroidered mojari

    return build_shoe_pair("Shoe_jutti", one, col, 650)


def build_shoe_sneaker() -> bpy.types.Object:
    def one(bm, inv, side):
        cx = 0.108 * side
        # Thick chunky white rubber midsole
        add_box_part(bm, inv, Vector((cx, -0.058, 0.022)), Vector((0.118, 0.225, 0.038)), segs_bevel=1)
        # Upper + chunky high-top ankle cuff + tongue
        add_box_part(bm, inv, Vector((cx, -0.062, 0.065)), Vector((0.108, 0.205, 0.058)), segs_bevel=1)
        add_box_part(bm, inv, Vector((cx, -0.005, 0.125)), Vector((0.102, 0.115, 0.088)), segs_bevel=1)
        add_box_part(bm, inv, Vector((cx, -0.065, 0.135)), Vector((0.068, 0.024, 0.080)), (-16, 0, 0))

    def col(wp, wn, pi):
        if wp.z < 0.009:
            return (0.0, 0.0, 0.0, 0.80)   # dark tread bottom
        if wp.z < 0.041:
            return (0.0, 1.0, 0.0, 0.96)   # crisp bright midsole
        if wp.z > 0.145:
            return (0.0, 1.0, 0.0, 0.92)   # collar accent
        return (1.0, 0.0, 0.0, 0.92)       # cloth/leather upper

    return build_shoe_pair("Shoe_sneaker", one, col, 650)


def build_shoe_boot() -> bpy.types.Object:
    def one(bm, inv, side):
        cx = 0.108 * side
        # Lugged thick boot sole + heel
        add_box_part(bm, inv, Vector((cx, -0.058, 0.018)), Vector((0.120, 0.228, 0.034)), segs_bevel=1)
        add_box_part(bm, inv, Vector((cx,  0.015, 0.024)), Vector((0.116, 0.075, 0.032)))
        # Toe box + rugged mid-calf boot shaft (z=0.04..0.26, wide enough to wrap cleanly)
        add_box_part(bm, inv, Vector((cx, -0.088, 0.058)), Vector((0.110, 0.155, 0.056)), segs_bevel=1)
        ret = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=12, radius1=0.066, radius2=0.074, depth=0.22)
        for v in ret["verts"]:
            v.co = Vector((cx + v.co.x, -0.005 + v.co.y, 0.155 + v.co.z))
        # Twin ankle & cuff straps + gold buckles
        for sz in (0.11, 0.23):
            add_box_part(bm, inv, Vector((cx, -0.005, sz)), Vector((0.146, 0.146, 0.022)))
            add_box_part(bm, inv, Vector((cx + 0.074 * side, -0.005, sz)), Vector((0.016, 0.028, 0.028)))

    def col(wp, wn, pi):
        if wp.z < 0.034:
            return (0.0, 0.0, 0.0, 0.78)
        if abs(wp.x - (0.108 if wp.x > 0 else -0.108)) > 0.068 and (abs(wp.z - 0.11) < 0.02 or abs(wp.z - 0.23) < 0.02):
            return (0.0, 0.0, 1.0, 0.98)   # gold boot buckles
        return (0.0, 0.0, 0.0, 0.88)       # tough dark leather

    return build_shoe_pair("Shoe_boot", one, col, 720)


def build_shoe_kolhapuri() -> bpy.types.Object:
    def one(bm, inv, side):
        cx = 0.108 * side
        # Sculpted open leather sole + heel pad (leaves Sheru's fur toes/paws visibly exposed!)
        add_box_part(bm, inv, Vector((cx, -0.055, 0.006)), Vector((0.114, 0.224, 0.012)), segs_bevel=1)
        add_box_part(bm, inv, Vector((cx,  0.020, 0.013)), Vector((0.104, 0.066, 0.012)))
        # Braided wide midfoot strap over the instep (y=-0.045, z=0.01..0.09)
        add_tube_loop(bm, inv, [
            Vector((cx - 0.056, -0.050, 0.012)),
            Vector((cx - 0.048, -0.048, 0.072)),
            Vector((cx,         -0.045, 0.096)),
            Vector((cx + 0.048, -0.048, 0.072)),
            Vector((cx + 0.056, -0.050, 0.012)),
        ], [0.012, 0.015, 0.017, 0.015, 0.012], segs=6, closed=False)
        # Toe-ring loop around big inner toe
        tx = cx - 0.026 * side
        add_tube_loop(bm, inv, [
            Vector((tx - 0.018, -0.125, 0.014)),
            Vector((tx,         -0.128, 0.044)),
            Vector((tx + 0.018, -0.125, 0.014)),
        ], [0.007, 0.009, 0.007], segs=5, closed=False)

    def col(wp, wn, pi):
        if wp.z < 0.014:
            return (0.1, 0.3, 0.0, 0.85)   # tan leather sole
        return (0.1, 1.0, 0.0, 0.92)       # braided gold/tan kolhapuri strap

    return build_shoe_pair("Shoe_kolhapuri", one, col, 550)


# --------------------------------------------------------------------------- ACCESSORIES (4)

def build_acc_shades() -> bpy.types.Object:
    bpy.ops.object.select_all(action="DESELECT")
    shades_raw.select_set(True)
    bpy.context.view_layer.objects.active = shades_raw
    bpy.ops.object.duplicate()
    ob = bpy.context.active_object
    ob.name = "Acc_shades"
    ob.data.name = "Acc_shades"
    for m in list(ob.modifiers):
        ob.modifiers.remove(m)
    ob.parent = None
    ob.matrix_world = shades_raw.matrix_world.copy()

    # Classify frame (gold) vs lenses (dark smoked) from original baked UVs BEFORE overwriting UVs!
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    uvl = bm.loops.layers.uv.active
    face_is_metal = []
    for f in bm.faces:
        uv = sum((l[uvl].uv for l in f.loops), Vector((0.0, 0.0))) / len(f.loops)
        # Temple bars/bridges or metal rim vertices
        c = ob.matrix_world @ f.calc_center_median()
        is_rim_or_bar = samp_metal(uv) > 0.5 and (c.y > -0.155 or abs(c.x) < 0.024 or c.z > 1.772)
        # Note: in baked glasses, lens & rim share an island, so outer ring verts are gold frame, center is dark lens
        face_is_metal.append(is_rim_or_bar or samp_metal(uv) > 0.75)
    bm.free()

    ob.data.materials.clear()
    ob.data.materials.append(mat_w)
    unwrap_cloth_uvs(ob)
    set_vertex_colors(ob, lambda wp, wn, pi: (0.0, 0.0, 1.0, 0.98) if face_is_metal[pi] else (0.0, 0.0, 0.0, 0.92))
    transfer_weights(ob, force_bone="mixamorig:Head")
    return ob


def build_acc_chains() -> bpy.types.Object:
    bm = bmesh.new()
    inv = Matrix.Identity(4)
    # Upper thick gold rope chain + lower heavy medallion chain draped naturally across the chest
    chain1 = [
        Vector(( 0.092, -0.02, 1.54)),
        Vector(( 0.088, -0.125, 1.50)),
        Vector(( 0.048, -0.175, 1.41)),
        Vector(( 0.000, -0.192, 1.37)),
        Vector((-0.048, -0.175, 1.41)),
        Vector((-0.088, -0.125, 1.50)),
        Vector((-0.092, -0.02, 1.54)),
    ]
    chain2 = [
        Vector(( 0.100, -0.01, 1.53)),
        Vector(( 0.095, -0.130, 1.47)),
        Vector(( 0.055, -0.188, 1.33)),
        Vector(( 0.000, -0.205, 1.27)),
        Vector((-0.055, -0.188, 1.33)),
        Vector((-0.095, -0.130, 1.47)),
        Vector((-0.100, -0.01, 1.53)),
    ]
    # Use 10-segment smooth chains + double-sided star pendant
    add_tube_loop(bm, inv, chain1, [0.0085] * len(chain1), segs=8, closed=False)
    add_tube_loop(bm, inv, chain2, [0.0110] * len(chain2), segs=8, closed=False)
    # Chunky royal Sheru medallion at bottom of chain 2
    add_box_part(bm, inv, Vector((0.0, -0.212, 1.245)), Vector((0.056, 0.018, 0.056)), (0, 45, 0), segs_bevel=1)
    add_box_part(bm, inv, Vector((0.0, -0.212, 1.245)), Vector((0.056, 0.018, 0.056)), (0, 0, 0), segs_bevel=1)

    ob = new_obj_from_bmesh("Acc_chains", bm)
    unwrap_cloth_uvs(ob)
    set_vertex_colors(ob, lambda wp, wn, pi: (0.0, 0.0, 1.0, 0.98))
    transfer_weights(ob, force_bone="mixamorig:Spine2")
    return ob


def build_acc_watch() -> bpy.types.Object:
    bm = bmesh.new()
    inv = Matrix.Identity(4)
    # Luxury gold watch on LeftForeArm wrist (x = +0.76, y = 0, z = 1.46)
    wx = 0.765
    pts = [
        Vector((wx,  0.000, 1.525)),
        Vector((wx,  0.068, 1.460)),
        Vector((wx,  0.000, 1.395)),
        Vector((wx, -0.068, 1.460)),
    ]
    add_tube_loop(bm, inv, pts, [0.016, 0.014, 0.016, 0.014], segs=6, closed=True)
    # Gold watch bezel + dark face on top/front of wrist
    add_box_part(bm, inv, Vector((wx, -0.010, 1.534)), Vector((0.052, 0.052, 0.022)))
    add_box_part(bm, inv, Vector((wx, -0.010, 1.544)), Vector((0.036, 0.036, 0.010)))

    ob = new_obj_from_bmesh("Acc_watch", bm)
    unwrap_cloth_uvs(ob)
    set_vertex_colors(ob, lambda wp, wn, pi: (0.0, 0.0, 0.0, 0.95) if wp.z > 1.545 else (0.0, 0.0, 1.0, 0.98))
    transfer_weights(ob, force_bone="mixamorig:LeftForeArm")
    return ob


def build_acc_safa() -> bpy.types.Object:
    bm = bmesh.new()
    inv = Matrix.Identity(4)
    # Ornate Royal Rajput Safa (turban) wrapped around Sheru's crown (z=1.79..1.98)
    # Clears ears (|x|>0.12, z=1.81..1.89) and shades (z<1.78)
    for band, z_off, y_off, rx, ry, r_t in [
        (0, 1.835, -0.015, 0.132, 0.155, 0.028),
        (1, 1.875, -0.012, 0.138, 0.160, 0.027),
        (2, 1.915, -0.008, 0.125, 0.145, 0.026),
        (3, 1.950, -0.005, 0.095, 0.110, 0.024),
    ]:
        pts = []
        segs = 18
        for s in range(segs):
            a = s * 2.0 * math.pi / segs
            # Slight diagonal wrap tilt
            tz = z_off + math.sin(a + band * 0.7) * 0.010
            pts.append(Vector((math.cos(a) * rx, y_off + math.sin(a) * ry, tz)))
        add_tube_loop(bm, inv, pts, [r_t] * segs, segs=6, closed=True)
    # Top crown cap
    ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
    for v in ret["verts"]:
        v.co = Vector((v.co.x * 0.11, -0.01 + v.co.y * 0.125, 1.925 + v.co.z * 0.045))
    # Side royal kalgi jewel brooch + plume on left temple (+X)
    add_box_part(bm, inv, Vector((0.065, -0.155, 1.895)), Vector((0.036, 0.022, 0.048)), (0, 0, -18))
    add_box_part(bm, inv, Vector((0.075, -0.150, 1.965)), Vector((0.024, 0.016, 0.095)), (10, -12, -18))

    ob = new_obj_from_bmesh("Acc_safa", bm)
    unwrap_cloth_uvs(ob)

    def col(wp, wn, pi):
        # Gold jewel brooch
        if wp.x > 0.04 and wp.y < -0.135 and 1.86 < wp.z < 1.93:
            return (0.0, 0.0, 1.0, 0.98)
        # Gold border band + kalgi plume
        if wp.z > 1.94 or wp.z < 1.83:
            return (0.2, 1.0, 0.0, 0.92)
        return (1.0, 0.0, 0.0, 0.94)

    set_vertex_colors(ob, col)
    transfer_weights(ob, force_bone="mixamorig:Head")
    return ob


# --------------------------------------------------------------------------- build & export

items = [
    build_top_suit(),
    build_top_sherwani(),
    build_top_bandhgala(),
    build_top_kurta(),
    build_top_shirt(),
    build_top_jacket(),
    build_bot_trousers(),
    build_bot_churidar(),
    build_bot_dhoti(),
    build_bot_cargo(),
    build_shoe_oxford(),
    build_shoe_jutti(),
    build_shoe_sneaker(),
    build_shoe_boot(),
    build_shoe_kolhapuri(),
    build_acc_shades(),
    build_acc_chains(),
    build_acc_watch(),
    build_acc_safa(),
]

# Remove temporary base-only helpers from wardrobe export scene
for drop_name in ("Sheru_Body", "Sheru_ChestMane", "Sheru_BodyUnder", "Suit_Ref", "Acc_Shades_Raw"):
    if drop_name in bpy.data.objects:
        bpy.data.objects.remove(bpy.data.objects[drop_name], do_unlink=True)

# Strip animations from wardrobe.glb so clips aren't duplicated
for act in list(bpy.data.actions):
    bpy.data.actions.remove(act)
if rig.animation_data:
    for tr in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(tr)
    rig.animation_data.action = None
rig.data.pose_position = "REST"

wardrobe_blend = os.path.join(OUT_DIR, "wardrobe.blend")
bpy.ops.wm.save_as_mainfile(filepath=wardrobe_blend)

bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
for o in items:
    o.select_set(True)

bpy.ops.export_scene.gltf(
    filepath=GLB_OUT,
    export_format="GLB",
    use_selection=True,
    export_skins=True,
    export_animations=False,
    export_apply=False,
)


def tri_count(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


report = []
by_slot = {"Top": [], "Bot": [], "Shoe": [], "Acc": []}
for o in items:
    tc = tri_count(o)
    report.append(f"  {o.name:16s} tris={tc:4d}")
    for k in by_slot:
        if o.name.startswith(k):
            by_slot[k].append((o.name, tc))

max_top = max(t for _, t in by_slot["Top"])
max_bot = max(t for _, t in by_slot["Bot"])
max_shoe = max(t for _, t in by_slot["Shoe"])
sum_acc = sum(t for _, t in by_slot["Acc"])
base_tris = 8493 + 1842 + 524  # Sheru_Body + Sheru_BodyUnder + Sheru_ChestMane
worst_total = base_tris + max_top + max_bot + max_shoe + sum_acc
report.append(f"Base (Body+Under+ChestMane): {base_tris} tris")
report.append(f"Worst-case dressed (all 4 ACC + heaviest Top/Bot/Shoe): {worst_total} tris (budget <= 18000)")

with open(os.path.join(OUT_DIR, "wardrobe_report.txt"), "w") as f:
    f.write("\n".join(report) + "\n")
print("\n".join(report))
print("WROTE", GLB_OUT)
