# Gang troop variants of the shared base body: head reshape + recolour, saved as art/models/<kind>.blend.
#   hyena from karan.blend; jackal / rhino / leopard from vikrant.blend; rana (old lion) from sheru.blend.
#   /Applications/Blender.app/Contents/MacOS/Blender -b art/models/<src>.blend -P tools/make_troops.py -- <kind>
# Then: bake_character.py -- <kind>, build_fighter.py -- <kind> sheru.
import bpy, bmesh, os, sys
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIND = sys.argv[sys.argv.index("--") + 1]
D = bpy.data

head = max((o for o in bpy.context.scene.objects if o.name.startswith("Head_") and o.type == "MESH"),
           key=lambda o: len(o.data.polygons))  # skip Head_Placeholder
for o in list(bpy.context.scene.objects):  # rename char-specific parts
    for p in ("Head_", "Tail_", "Claws_", "Pin_"):
        if o.name.startswith(p) and "Placeholder" not in o.name: o.name = p + KIND.capitalize()
me = head.data
mats = [m.name if m else "" for m in me.materials]


def bsdf(mn): return next(n for n in D.materials[mn].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
def flat(mn, col, rough=None):
    b = bsdf(mn); b.inputs["Base Color"].default_value = (*col, 1)
    if rough is not None: b.inputs["Roughness"].default_value = rough
def ramp(mn, a, b):  # first ColorRamp of the material = base fur colour
    r = next(n for n in D.materials[mn].node_tree.nodes if n.type == "VALTORGB").color_ramp
    r.elements[0].color = (*a, 1); r.elements[-1].color = (*b, 1)
def tint(mn, a, b):  # ramp if the base colour is procedural, else flat (mane materials vary)
    if bsdf(mn).inputs["Base Color"].is_linked: ramp(mn, a, b)
    else: flat(mn, b)
def pattern(kind, scale=11.0, lo=0.22, hi=0.3):
    """Dark pattern multiplied over M_Fur: 'spots' (voronoi), or None to clear stripes/spots."""
    nt = D.materials["M_Fur"].node_tree
    sr = [n for n in nt.nodes if n.type == "VALTORGB"][-1]
    for n in [n for n in nt.nodes if n.type in ("TEX_WAVE", "TEX_VORONOI")]: nt.nodes.remove(n)
    e = sr.color_ramp.elements
    if kind is None:
        e[0].color = e[1].color = (1, 1, 1, 1); return
    tc = next(n for n in nt.nodes if n.type == "TEX_COORD")
    vo = nt.nodes.new("ShaderNodeTexVoronoi"); vo.inputs["Scale"].default_value = scale
    nt.links.new(tc.outputs["Object"], vo.inputs["Vector"]); nt.links.new(vo.outputs["Distance"], sr.inputs["Fac"])
    e[0].position, e[1].position = lo, hi; e[0].color = (0.06, 0.04, 0.025, 1); e[1].color = (1, 1, 1, 1)

bm = bmesh.new(); bm.from_mesh(me)
def drop(mat):
    if mat in mats:
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == mats.index(mat)], context="FACES")
def ears(fn):  # original (vikrant) round ears, per side, base at their root
    for s in (1, -1):
        base = Vector((0.115 * s, 0.007, 1.81))
        for v in [v for v in bm.verts if v.co.z > 1.81 and v.co.x * s > 0.062 and v.co.y > -0.02]:
            v.co = base + fn(v.co - base)
def snout(stretch, narrow=1.0, widen_from=-0.15):
    for v in bm.verts:
        if v.co.y < widen_from:
            d = widen_from - v.co.y
            v.co.y -= d * stretch; v.co.x *= 1 + (narrow - 1) * min(1.0, d / 0.05)  # blend in: no seam
if KIND != "bhalu": drop("M_Scar")   # Bhalu keeps the scar: gang boss

if KIND == "hyena":   # Karan's head, street clothes
    flat("M_Suit", (0.05, 0.06, 0.035), 0.85); flat("M_Lapel", (0.035, 0.04, 0.025), 0.8)
    flat("M_Shirt", (0.42, 0.4, 0.34), 0.8); flat("M_Trouser", (0.03, 0.03, 0.028), 0.85)
    flat("M_Pocket", (0.6, 0.42, 0.05), 0.4)
    ramp("M_Fur", (0.3, 0.24, 0.14), (0.44, 0.36, 0.22))
    ramp("M_FurChest", (0.4, 0.38, 0.32), (0.5, 0.48, 0.42))
elif KIND == "jackal":  # narrow long snout, tall pointed ears, red-tan, maroon jacket
    snout(0.45, 0.75)
    ears(lambda d: Vector((d.x * 0.7, d.y * 0.8, d.z * 2.1)))
    pattern(None)
    ramp("M_Fur", (0.42, 0.2, 0.07), (0.58, 0.32, 0.12))
    flat("M_Nose", (0.03, 0.025, 0.025), 0.3)
    flat("M_Suit", (0.13, 0.03, 0.02), 0.75); flat("M_Lapel", (0.08, 0.02, 0.015), 0.6)
    flat("M_Shirt", (0.75, 0.74, 0.7), 0.7); flat("M_Trouser", (0.03, 0.03, 0.032), 0.85)
    flat("M_Pocket", (0.8, 0.8, 0.78), 0.5)
    ramp("M_FurChest", (0.7, 0.68, 0.64), (0.8, 0.78, 0.74))
elif KIND == "rhino":  # grey hide, broad snout + horn, tiny ears, navy bouncer suit
    for n in [o.name for o in D.objects if o.name.startswith("Tail_")]:   # the tiger's tail hung over the suit (tools/fix_rhino_tail.py)
        D.objects.remove(D.objects[n])
    for v in bm.verts: v.co.x *= 1.12
    snout(0.25, 1.3, -0.12)
    ears(lambda d: d * 0.6)
    pattern(None)
    ramp("M_Fur", (0.16, 0.16, 0.17), (0.24, 0.24, 0.25))
    ramp("M_FurLight", (0.2, 0.2, 0.21), (0.27, 0.27, 0.28))
    flat("M_FurDark", (0.1, 0.1, 0.11)); flat("M_Nose", (0.12, 0.12, 0.13), 0.6)
    nose = [v for f in bm.faces if f.material_index == mats.index("M_Nose") for v in f.verts]
    top = max(nose, key=lambda v: v.co.z).co
    hy = sum(v.co.y for v in nose) / len(nose)
    ti = mats.index("M_Tooth")
    for h, r, dy in ((0.11, 0.03, 0.02), (0.05, 0.018, 0.08)):  # front horn + small back horn
        res = bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=r, radius2=0.002, depth=h)
        for v in res["verts"]:
            v.co.z += h / 2; v.co.y += v.co.z * 0.35  # sweep back
            v.co += Vector((0, hy + dy, top.z - 0.012))
        for f in {f for v in res["verts"] for f in v.link_faces}: f.material_index = ti
    flat("M_Suit", (0.015, 0.025, 0.06), 0.8); flat("M_Lapel", (0.01, 0.015, 0.04), 0.6)
    flat("M_Shirt", (0.02, 0.02, 0.022), 0.8); flat("M_Trouser", (0.015, 0.02, 0.045), 0.85)
    flat("M_Pocket", (0.75, 0.25, 0.02), 0.4)
    ramp("M_FurChest", (0.18, 0.18, 0.19), (0.24, 0.24, 0.25))
elif KIND == "leopard":  # gold fur with rosettes, black elite suit, gold accents
    pattern("spots", 18.0, 0.16, 0.24)
    ramp("M_Fur", (0.62, 0.38, 0.08), (0.8, 0.55, 0.16))
    flat("M_Nose", (0.3, 0.12, 0.1), 0.4)
    flat("M_Suit", (0.02, 0.02, 0.024), 0.82); flat("M_Lapel", (0.012, 0.012, 0.014), 0.45)
    flat("M_Shirt", (0.05, 0.05, 0.055), 0.6); flat("M_Trouser", (0.024, 0.024, 0.028), 0.82)
    flat("M_Pocket", (0.75, 0.52, 0.1), 0.35)
    ramp("M_FurChest", (0.05, 0.05, 0.055), (0.07, 0.07, 0.075))
elif KIND == "rana":  # Bade Sarkar: Sheru's father. Tawny old lion, silver mane, ivory suit, gold chains, no aviators
    for n in ("Glasses_Sheru",):
        if n in D.objects: D.objects.remove(D.objects[n])
    ramp("M_Fur", (0.2, 0.11, 0.04), (0.3, 0.17, 0.07))      # linear values: golden-brown, not cream
    ramp("M_FurLight", (0.5, 0.42, 0.3), (0.62, 0.54, 0.4))
    for mn in ("M_Mane", "M_Mane2"):
        if mn in D.materials: tint(mn, (0.08, 0.08, 0.085), (0.24, 0.23, 0.22))  # silver-grey
    hm = D.materials.get("M_HairStrand")  # ManeHair curves (renders/stickers only, not in the GLB)
    if hm:
        h = next(n for n in hm.node_tree.nodes if n.type == "BSDF_HAIR_PRINCIPLED")
        modes = [i.identifier for i in h.bl_rna.properties["parametrization"].enum_items]
        h.parametrization = next(m for m in modes if "COLOR" in m)
        h.inputs["Color"].default_value = (0.2, 0.19, 0.18, 1)
    flat("M_Suit", (0.62, 0.55, 0.42), 0.8); flat("M_Lapel", (0.55, 0.47, 0.34), 0.5)
    flat("M_Trouser", (0.58, 0.52, 0.4), 0.82); flat("M_Shirt", (0.12, 0.06, 0.03), 0.6)
    flat("M_Pocket", (0.75, 0.52, 0.1), 0.35)
    ramp("M_FurChest", (0.6, 0.55, 0.47), (0.72, 0.67, 0.58))
elif KIND == "panther":  # (from leopard.blend) Meera's Black Panther guard: black fur, purple suit, gold trim, amber eyes
    pattern(None)
    ramp("M_Fur", (0.012, 0.012, 0.016), (0.035, 0.032, 0.045))
    if "M_FurLight" in D.materials: ramp("M_FurLight", (0.05, 0.05, 0.06), (0.08, 0.08, 0.09))
    ramp("M_FurChest", (0.03, 0.03, 0.04), (0.05, 0.05, 0.06))
    flat("M_Nose", (0.05, 0.04, 0.05), 0.4); flat("M_Pupil", (0.95, 0.6, 0.05), 0.2)
    flat("M_Suit", (0.05, 0.008, 0.09), 0.4); flat("M_Lapel", (0.75, 0.55, 0.12), 0.3)
    flat("M_Shirt", (0.02, 0.02, 0.025), 0.6); flat("M_Trouser", (0.03, 0.005, 0.05), 0.6)
    flat("M_Pocket", (0.75, 0.52, 0.1), 0.35)
elif KIND in ("zara", "meera"):  # (from leopard.blend) Zara: snow leopard, royal purple + gold, flared skirt, earrings, flower
    import math
    pattern("spots", 16.0, 0.14, 0.2)
    ramp("M_Fur", (0.62, 0.63, 0.67), (0.9, 0.9, 0.93))
    if "M_FurLight" in D.materials: ramp("M_FurLight", (0.92, 0.92, 0.94), (0.98, 0.98, 0.99))
    ramp("M_FurChest", (0.85, 0.85, 0.88), (0.95, 0.95, 0.97))
    for mn in ("M_Mane", "M_Mane2"):
        if mn in D.materials: tint(mn, (0.7, 0.7, 0.74), (0.9, 0.9, 0.93))
    flat("M_Nose", (0.85, 0.42, 0.5), 0.4); flat("M_Lip", (0.6, 0.12, 0.25), 0.35)
    flat("M_Pupil", (0.15, 0.55, 0.85), 0.2)
    flat("M_Suit", (0.06, 0.004, 0.1), 0.35); flat("M_Lapel", (0.75, 0.55, 0.12), 0.3)
    flat("M_Shirt", (0.95, 0.9, 0.85), 0.5); flat("M_Button", (0.85, 0.65, 0.15), 0.25)
    flat("M_Shoe", (0.8, 0.6, 0.15), 0.3)
    rig = next(o for o in D.objects if o.type == "ARMATURE")
    # softer silhouette: pinch the jacket waist (torso only; arms are out at shoulder height in T-pose)
    # T-pose rest: arms run along x at z~1.47. Slim the arms around their axis, narrow shoulders + chest,
    # pinch the waist. Hands follow the arm ends so they stay attached.
    def slim(me, hands=False):
        for v in me.vertices:
            ax = abs(v.co.x)
            if ax > 0.22 and 1.25 < v.co.z < 1.7:            # arm: thinner sleeve, pulled in
                k = 0.72
                v.co.y *= k; v.co.z = 1.47 + (v.co.z - 1.47) * k
            elif not hands and ax <= 0.3 and 0.85 < v.co.z < 1.62:   # torso
                waist = 0.16 * math.exp(-((v.co.z - 1.1) / 0.14) ** 2)
                chest = 0.1 * math.exp(-((v.co.z - 1.38) / 0.12) ** 2)
                v.co.x *= 1.0 - waist - chest
                v.co.y *= 1.0 - 0.6 * chest
        me.update()
    slim(D.objects["Body_Suit"].data)
    # feminine frame: every body part ~12 % narrower (world space, same transform for all, so hands stay on),
    # gentle chest shape at the front (teen-safe), smaller hands
    from mathutils import Vector
    for name in ("Body_Suit", "Body_Shoes", "Jacket_Hem"):   # torso + legs only: arms/hands keep their length (they stay attached)
        if name not in D.objects:
            continue
        ob = D.objects[name]
        mw = ob.matrix_world.copy()
        inv = mw.inverted()
        for v in ob.data.vertices:
            w = mw @ v.co
            if abs(w.x) > 0.21 and 1.25 < w.z < 1.75:   # arm
                continue
            w.x *= 0.88
            w.y *= 0.9
            if name == "Body_Suit" and 1.2 < w.z < 1.44 and 0.03 < abs(w.x) < 0.17 and w.y < 0.0:
                w.y -= 0.035 * math.sin((w.z - 1.2) / 0.24 * math.pi) * math.sin((abs(w.x) - 0.03) / 0.14 * math.pi)
            v.co = inv @ w
        ob.data.update()


    def part(mesh_obj, bone, mat, col, rough=0.4, metal=0.0):
        m = D.materials.new(mat); m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
        mesh_obj.data.materials.append(m)
        mw = mesh_obj.matrix_world.copy()
        mesh_obj.parent = rig; mesh_obj.parent_type = "BONE"; mesh_obj.parent_bone = bone
        mesh_obj.matrix_world = mw
    # flared skirt from the waist to mid-thigh (rigid on the hips bone), gold hem band
    bpy.ops.mesh.primitive_cone_add(vertices=48, radius1=0.33, radius2=0.19, depth=0.38, location=(0, 0, 0.86))
    sk = bpy.context.active_object; sk.name = "Skirt_Zara"; sk.scale = (1, 0.8, 1)
    bpy.ops.object.transform_apply(scale=True)
    for i, v in enumerate(sk.data.vertices):   # soft pleats on the hem
        if v.co.z < 0.0:
            a = math.atan2(v.co.y, v.co.x)
            v.co.x *= 1 + 0.06 * math.sin(a * 12); v.co.y *= 1 + 0.06 * math.sin(a * 12)
    bpy.ops.object.shade_smooth()
    part(sk, "hips", "M_Skirt", (0.07, 0.005, 0.12), 0.4)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.335, minor_radius=0.015, location=(0, 0, 0.675))
    hem = bpy.context.active_object; hem.name = "Hem_Zara"; hem.scale = (1, 0.8, 1)
    bpy.ops.object.transform_apply(scale=True)
    part(hem, "hips", "M_GoldHem", (0.85, 0.62, 0.15), 0.25, 0.8)
    # gold hoop earrings + a pink flower behind the right ear (head bone)
    for sx in (1, -1):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.035, minor_radius=0.007, location=(0.15 * sx, 0.0, 1.74), rotation=(0, math.pi / 2, 0))
        e = bpy.context.active_object; e.name = "Earring_Zara_%d" % (sx > 0)
        part(e, "head", "M_Earring%d" % (sx > 0), (0.9, 0.68, 0.18), 0.2, 0.9)
    for k in range(5):
        a = k / 5 * math.tau
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.03, location=(-0.13 + 0.03 * math.cos(a), 0.02, 1.86 + 0.03 * math.sin(a)))
        pt = bpy.context.active_object; pt.name = "Petal_Zara_%d" % k; pt.scale = (1, 0.5, 1)
        part(pt, "head", "M_Petal%d" % k, (0.95, 0.35, 0.6), 0.5)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=5, radius=0.02, location=(-0.13, 0.03, 1.86))
    pc = bpy.context.active_object; pc.name = "PetalCore_Zara"
    part(pc, "head", "M_PetalCore", (1.0, 0.85, 0.2), 0.4)
    # ponytail (three tapering lobes down the back of the head) + gold hair band
    hair_col = (0.86, 0.86, 0.9)
    for k, (y, z, r) in enumerate(((0.19, 1.80, 0.095), (0.25, 1.64, 0.085), (0.27, 1.49, 0.065), (0.26, 1.37, 0.045))):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=r, location=(0, y, z))
        hp = bpy.context.active_object
        hp.name = "Hair_Zara_%d" % k
        hp.scale = (1.0, 0.85, 1.6)
        bpy.ops.object.transform_apply(scale=True)
        bpy.ops.object.shade_smooth()
        part(hp, "head", "M_Hair%d" % k, hair_col, 0.6)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.07, minor_radius=0.018, location=(0, 0.2, 1.86), rotation=(math.pi / 2.4, 0, 0))
    band = bpy.context.active_object
    band.name = "HairBand_Zara"
    part(band, "head", "M_HairBand", (0.9, 0.68, 0.18), 0.2, 0.9)
elif KIND in ("bhalu", "naag"):   # (from vikrant.blend) owner's art: village outfit — white vest (sando), blue check
    # lungi, red check gamchha round the neck, round wire glasses. bhalu = brown bear; naag = green cobra-man + tail.
    import math
    rig = next(o for o in D.objects if o.type == "ARMATURE")
    for n in [o.name for o in D.objects if o.name.startswith(("Pin_", "Jacket_Hem", "Tail_"))]:
        D.objects.remove(D.objects[n])

    def newmat(name, col, rough=0.8, metal=0.0):
        m = D.materials.new(name); m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
        return m

    def plaid(name, a, b, line, s1, s2):
        """Check cloth: two checkers (big + small) multiplied, plus thin coloured lines (object space)."""
        m = newmat(name, a, 0.9); nt = m.node_tree
        bs = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        tc = nt.nodes.new("ShaderNodeTexCoord")
        c1 = nt.nodes.new("ShaderNodeTexChecker"); c1.inputs["Scale"].default_value = s1
        c1.inputs["Color1"].default_value = (*a, 1); c1.inputs["Color2"].default_value = (*b, 1)
        c2 = nt.nodes.new("ShaderNodeTexChecker"); c2.inputs["Scale"].default_value = s2
        c2.inputs["Color1"].default_value = (1, 1, 1, 1); c2.inputs["Color2"].default_value = (*line, 1)
        mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"
        mx.inputs["Factor"].default_value = 0.55
        for c in (c1, c2): nt.links.new(tc.outputs["Object"], c.inputs["Vector"])
        nt.links.new(c1.outputs["Color"], mx.inputs[6]); nt.links.new(c2.outputs["Color"], mx.inputs[7])
        nt.links.new(mx.outputs[2], bs.inputs["Base Color"])
        return m

    def on_bone(ob, bone, mat):
        ob.data.materials.clear(); ob.data.materials.append(mat)
        mw = ob.matrix_world.copy()
        ob.parent = rig; ob.parent_type = "BONE"; ob.parent_bone = bone
        ob.matrix_world = mw
        bpy.ops.object.shade_smooth()

    if KIND == "bhalu":
        pattern(None)
        ramp("M_Fur", (0.07, 0.035, 0.015), (0.15, 0.075, 0.032))
        for mn in ("M_FurLight", "M_FurChest"):
            if mn in D.materials: ramp(mn, (0.3, 0.18, 0.09), (0.42, 0.27, 0.14))
        if "M_FurDark" in D.materials: flat("M_FurDark", (0.04, 0.02, 0.01))
        flat("M_Nose", (0.015, 0.012, 0.012), 0.35); flat("M_Pupil", (0.12, 0.06, 0.02), 0.2)
        piv = Vector((0, 0.0, 1.6))                             # bigger head (was tiny on the huge frame)
        for v in bm.verts: v.co = piv + (v.co - piv) * 1.13; v.co.x *= 1.08
        snout(0.34, 1.1, -0.13)                                 # longer broad bear muzzle
        ears(lambda d: Vector((d.x * 0.8, d.y * 0.8, d.z * 0.62)))   # small low round ears (not antenna ears)
        skin = (0.1, 0.05, 0.022); feet = (0.06, 0.03, 0.014)
    else:
        # green scales: dark seams between voronoi cells (distance to edge) over a green ramp, yellow belly
        nt = D.materials["M_Fur"].node_tree
        sr = [n for n in nt.nodes if n.type == "VALTORGB"][-1]
        for n in [n for n in nt.nodes if n.type in ("TEX_WAVE", "TEX_VORONOI")]: nt.nodes.remove(n)
        tc = next(n for n in nt.nodes if n.type == "TEX_COORD")
        vo = nt.nodes.new("ShaderNodeTexVoronoi"); vo.feature = "DISTANCE_TO_EDGE"; vo.inputs["Scale"].default_value = 42.0
        nt.links.new(tc.outputs["Object"], vo.inputs["Vector"]); nt.links.new(vo.outputs["Distance"], sr.inputs["Fac"])
        e = sr.color_ramp.elements; e[0].position, e[1].position = 0.0, 0.07
        e[0].color = (0.25, 0.3, 0.12, 1); e[1].color = (1, 1, 1, 1)
        ramp("M_Fur", (0.06, 0.16, 0.025), (0.13, 0.3, 0.04))
        for mn in ("M_FurLight", "M_FurChest"):
            if mn in D.materials: ramp(mn, (0.45, 0.5, 0.1), (0.62, 0.66, 0.16))
        if "M_FurDark" in D.materials: flat("M_FurDark", (0.04, 0.1, 0.015))
        for mn in ("M_Mane", "M_Mane2"):
            if mn in D.materials: tint(mn, (0.06, 0.16, 0.025), (0.13, 0.3, 0.04))
        flat("M_Nose", (0.05, 0.12, 0.02), 0.4); flat("M_Pupil", (0.2, 0.1, 0.02), 0.2)
        ears(lambda d: d * 0.02)                                # no ears
        for v in bm.verts:                                      # flat, broad cobra skull
            v.co.x *= 1.12
            if v.co.z > 1.74: v.co.z = 1.74 + (v.co.z - 1.74) * 0.55
        snout(0.16, 0.9, -0.12)                                 # short blunt snake snout (long one read as a croc)
        flat("M_Eye", (0.85, 0.72, 0.08), 0.25)                 # yellow snake eyes, black slit pupils
        flat("M_Pupil", (0.01, 0.01, 0.01), 0.2)
        pi_ = mats.index("M_Pupil") if "M_Pupil" in mats else -1
        for sd in (1, -1):
            pv = {v for f in bm.faces if f.material_index == pi_ for v in f.verts if v.co.x * sd > 0}
            if pv:
                cc = sum((v.co for v in pv), Vector()) / len(pv)
                for v in pv: v.co.x = cc.x + (v.co.x - cc.x) * 0.3; v.co.z = cc.z + (v.co.z - cc.z) * 1.35
        skin = (0.09, 0.22, 0.03); feet = (0.05, 0.12, 0.02)
        # tail: tapered tube from the lower back down to the ground and trailing behind (rigid on hips)
        tb = bmesh.new(); rings = []
        N, S = 26, 12
        for i in range(N):
            t = i / (N - 1)
            ctr = Vector((0.12 * math.sin(t * 5.0) * t, 0.12 + 1.35 * t, 0.07 + 0.78 * max(0.0, 1 - t * 1.6) ** 2))
            r = 0.095 * (1 - t) ** 0.7 + 0.012
            ring = [tb.verts.new(ctr + Vector((r * math.cos(a), 0, r * math.sin(a)))) for a in (k / S * math.tau for k in range(S))]
            rings.append(ring)
        for a, b2 in zip(rings, rings[1:]):
            for k in range(S):
                tb.faces.new((a[k], a[(k + 1) % S], b2[(k + 1) % S], b2[k]))
        tb.faces.new(list(reversed(rings[-1])))
        bmesh.ops.recalc_face_normals(tb, faces=tb.faces)   # outward (the ring winding pointed them in)
        tme = D.meshes.new("Tail_Naag"); tb.to_mesh(tme); tb.free()
        tail = D.objects.new("Tail_Naag", tme); bpy.context.scene.collection.objects.link(tail)
        bpy.context.view_layer.objects.active = tail; tail.select_set(True)
        on_bone(tail, "hips", D.materials["M_Fur"])
        snake_extras = True

    GANG = KIND == "bhalu"   # owner: Bhalu = over-strong gangster boss (huge frame, black leather, gold, shades)
    if GANG:   # bulk up the shared body in world space: wider torso + hips, arms pushed out and thickened, thick legs
        def bulk(w):
            ax = abs(w.x); sg = 1 if w.x >= 0 else -1
            fade = min(1.0, max(0.0, (w.z - 0.6) / 0.25))           # hips blend into the legs
            if ax < 0.18: w.x *= 1 + 0.16 * fade
            else: w.x += sg * 0.03 * fade
            if ax > 0.2 and 1.2 < w.z < 1.75:                        # arm: thick biceps, slightly less forearm
                k = 1.22 if ax < 0.6 else 1.14   # strong, not balloon arms
                w.y *= k; w.z = 1.47 + (w.z - 1.47) * k
            elif w.z > 0.6:                                          # torso: deep chest
                chest = math.exp(-((w.z - 1.35) / 0.15) ** 2)
                w.y *= 1.08 + 0.08 * chest
            else:                                                    # legs: thick around their own axis
                lx = 0.105 * sg * 1.0
                w.x = lx + (w.x - lx) * 1.16; w.y *= 1.16
            return w
        for n in ("Body_Suit", "Body_Hands", "Body_Shoes", "Claws_Bhalu"):
            if n not in D.objects: continue
            ob = D.objects[n]; mw0 = ob.matrix_world.copy(); inv = mw0.inverted()
            for v in ob.data.vertices: v.co = inv @ bulk(mw0 @ v.co)
            ob.data.update()

    # body: arms + neck scoop = skin, torso = white vest, legs = lungi check
    M_SKIN = newmat("M_Skin", skin, 0.75)
    if KIND == "naag":   # scales on the arms too (same node tree as the head)
        M_SKIN = D.materials["M_Fur"]
    M_VEST = newmat("M_Vest", (0.8, 0.79, 0.74), 0.9) if not GANG else newmat("M_Vest", (0.025, 0.02, 0.018), 0.55)
    M_LUNGI = plaid("M_Lungi", (0.06, 0.16, 0.5), (0.3, 0.45, 0.75), (0.55, 0.05, 0.05), 28.0, 7.0) if not GANG \
        else newmat("M_Pants", (0.03, 0.03, 0.035), 0.7)
    M_GAM = plaid("M_Gamchha", (0.65, 0.04, 0.05), (0.85, 0.82, 0.78), (0.9, 0.9, 0.9), 34.0, 8.5)
    suit = D.objects["Body_Suit"]; sme = suit.data
    sb = bmesh.new(); sb.from_mesh(sme)   # jacket decorations sit as layers over the suit: drop them (no shreds)
    deco = [sme.materials.find(n) for n in ("M_Lapel", "M_Pocket", "M_Button") if sme.materials.find(n) >= 0]
    bmesh.ops.delete(sb, geom=[f for f in sb.faces if f.material_index in deco], context="FACES")
    sb.to_mesh(sme); sb.free()
    for m in (M_SKIN, M_VEST, M_LUNGI): sme.materials.append(m)
    iS, iV, iL = (sme.materials.find(m.name) for m in (M_SKIN, M_VEST, M_LUNGI))
    mw = suit.matrix_world
    front = min((mw @ v.co).y for v in sme.vertices if 1.3 < (mw @ v.co).z < 1.4 and abs((mw @ v.co).x) < 0.1)
    for p in sme.polygons:
        c = mw @ p.center
        if abs(c.x) > 0.19 and c.z > 1.2: p.material_index = iS          # bare arms (sleeveless vest)
        elif c.z > 0.93:
            scoop = c.y < 0 and abs(c.x) < 0.085 and c.z > 1.43 + abs(c.x)   # U neckline at the front
            if GANG: scoop = c.y < 0 and abs(c.x) < 0.07 + 0.12 * (c.z - 0.95)   # open leather vest: bare chest
            p.material_index = iS if (scoop or c.z > 1.53) else iV
        else: p.material_index = iL
    for n in ("Body_Hands", "Claws_Vikrant"):
        if n in D.objects:
            for i in range(len(D.objects[n].data.materials)):
                if n == "Body_Hands": D.objects[n].data.materials[i] = M_SKIN
    if "Body_Shoes" in D.objects:   # bare feet / paws
        sh = D.objects["Body_Shoes"].data
        fm = newmat("M_Feet", feet, 0.8) if not GANG else newmat("M_Boot", (0.02, 0.018, 0.018), 0.5)
        for i in range(len(sh.materials)): sh.materials[i] = fm
    if "M_Claw" in D.materials: flat("M_Claw", (0.03, 0.03, 0.03) if KIND == "bhalu" else (0.04, 0.08, 0.02), 0.4)

    if GANG:
        bpy.ops.mesh.primitive_torus_add(major_radius=0.25, minor_radius=0.02, location=(0, 0, 0.95))
        bl = bpy.context.active_object; bl.name = "Belt_Bhalu"; bl.scale = (1, 0.8, 0.9)
        bpy.ops.object.transform_apply(scale=True); on_bone(bl, "hips", newmat("M_Belt", (0.05, 0.025, 0.012), 0.4))
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -0.205, 0.95))
        bk = bpy.context.active_object; bk.name = "Buckle_Bhalu"; bk.scale = (0.1, 0.02, 0.07)
        bpy.ops.object.transform_apply(scale=True); on_bone(bk, "hips", newmat("M_Buckle", (0.9, 0.65, 0.15), 0.2, 1.0))
    # lungi wrap: waist to below the knee, rigid on the hips, gathered knot band at the waist
    if not GANG: bpy.ops.mesh.primitive_cone_add(vertices=40, radius1=0.25, radius2=0.205, depth=0.58, location=(0, 0, 0.67))
    if not GANG:
        lw = bpy.context.active_object; lw.name = "Lungi_" + KIND.capitalize(); lw.scale = (1, 0.78, 1)
        bpy.ops.object.transform_apply(scale=True)
        for v in lw.data.vertices:   # soft folds
            a = math.atan2(v.co.y, v.co.x); k = 1 + 0.035 * math.sin(a * 9) * (0.5 - v.co.z / 0.58)
            v.co.x *= k; v.co.y *= k
        on_bone(lw, "hips", M_LUNGI)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.205, minor_radius=0.03, location=(0, 0, 0.955))
        kb = bpy.context.active_object; kb.name = "LungiBand_" + KIND.capitalize(); kb.scale = (1, 0.78, 1)
        bpy.ops.object.transform_apply(scale=True)
        on_bone(kb, "hips", M_LUNGI)

    # gamchha: loop round the neck + two ends hanging down the chest (rigid on the spine)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.135 * (1.2 if GANG else 1), minor_radius=0.035, location=(0, 0.0, 1.5), rotation=(0.25, 0, 0))
    g = bpy.context.active_object; g.name = "Gamchha_" + KIND.capitalize(); g.scale = (1.05, 0.95, 1)
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    on_bone(g, "spine", M_GAM)
    if GANG:
        front = min((mw @ v.co).y for v in sme.vertices if 1.3 < (mw @ v.co).z < 1.4 and abs((mw @ v.co).x) < 0.1)
        M_GOLD = newmat("M_GoldChain", (0.95, 0.68, 0.18), 0.18, 1.0)
        for zc, rr, mn in ((1.47, 0.14, 0.01), (1.43, 0.17, 0.012)):   # snug on the chest (big hoops floated)
            bpy.ops.mesh.primitive_torus_add(major_radius=rr, minor_radius=mn, location=(0, front + 0.02 + 0.5 * rr, zc), rotation=(1.25, 0, 0))
            ch = bpy.context.active_object; ch.name = "Chain_Bhalu_%d" % int(zc * 100); ch.scale = (1.0, 0.85, 1.0)
            bpy.ops.object.transform_apply(scale=True, rotation=True); on_bone(ch, "spine", M_GOLD)
        bpy.ops.mesh.primitive_cylinder_add(radius=0.045, depth=0.012, location=(0, front - 0.012, 1.27), rotation=(math.pi / 2 - 0.3, 0, 0))
        md = bpy.context.active_object; md.name = "Medallion_Bhalu"; on_bone(md, "spine", M_GOLD)
    for sx in ((1, -1) if not GANG else ()):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0.095 * sx, front + 0.005, 1.33), rotation=(-0.08, 0, -0.12 * sx))
        e2 = bpy.context.active_object; e2.name = "GamchhaEnd_%s_%d" % (KIND.capitalize(), sx > 0)
        e2.scale = (0.11, 0.02, 0.3); bpy.ops.object.transform_apply(scale=True, rotation=True)
        on_bone(e2, "spine", M_GAM)

    if KIND == "naag":   # cobra hood (scaled back, pale belly inside, spectacle mark) + forked tongue
        hv = [head.matrix_world @ v.co for v in bm.verts]
        back = max(v.y for v in hv if 1.55 < v.z < 1.85) + 0.015
        nose_i = mats.index("M_Nose")
        nv = [head.matrix_world @ v.co for f in bm.faces if f.material_index == nose_i for v in f.verts]
        tip = sum(nv, Vector()) / len(nv)
        hb = bmesh.new(); grid = []
        NU, NV = 17, 12
        for j in range(NV):
            t = j / (NV - 1)
            w = 0.07 + 0.22 * math.sin(math.pi * 0.5 * min(1.0, t / 0.62)) ** 0.8   # neck → widest at 62 %
            if t > 0.62: w = 0.07 + 0.22 * math.sqrt(max(0.0, 1 - ((t - 0.62) / 0.38) ** 2)) * 0.95 + 0.03 * (1 - t)   # round top
            z = 1.34 + 0.5 * t
            row = []
            for i in range(NU):
                u = i / (NU - 1) * 2 - 1
                row.append(hb.verts.new((w * u, back + 0.01 - 0.2 * (w / 0.29) * u * u, z)))
            grid.append(row)
        for j in range(NV - 1):
            for i in range(NU - 1):
                hb.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
        bmesh.ops.recalc_face_normals(hb, faces=hb.faces)
        if sum(f.normal.y for f in hb.faces) < 0: bmesh.ops.reverse_faces(hb, faces=hb.faces)   # face backwards
        hme = D.meshes.new("Hood_Naag"); hb.to_mesh(hme); hb.free()
        hood = D.objects.new("Hood_Naag", hme); bpy.context.scene.collection.objects.link(hood)
        hme.materials.append(D.materials["M_Fur"]); hme.materials.append(D.materials["M_FurChest"] if "M_FurChest" in D.materials else D.materials["M_Fur"])
        so = hood.modifiers.new("t", "SOLIDIFY"); so.thickness = 0.022; so.offset = -1; so.material_offset = 1
        bpy.ops.object.select_all(action="DESELECT"); bpy.context.view_layer.objects.active = hood; hood.select_set(True)
        bpy.ops.object.modifier_apply(modifier="t"); bpy.ops.object.shade_smooth()
        mwh = hood.matrix_world.copy(); hood.parent = rig; hood.parent_type = "BONE"; hood.parent_bone = "neck"; hood.matrix_world = mwh
        M_MARK = newmat("M_HoodMark", (0.02, 0.035, 0.01), 0.6)
        M_MARKIN = newmat("M_HoodMarkIn", (0.75, 0.7, 0.2), 0.6)
        for sx in (1, -1):   # spectacle mark on the back of the hood
            bpy.ops.mesh.primitive_cylinder_add(radius=0.045, depth=0.006, location=(0.075 * sx, back + 0.018, 1.62), rotation=(math.pi / 2, 0, 0))
            d1 = bpy.context.active_object; d1.name = "HoodEyeIn_%d" % (sx > 0); on_bone(d1, "neck", M_MARKIN)
            bpy.ops.mesh.primitive_torus_add(major_radius=0.045, minor_radius=0.011, location=(0.075 * sx, back + 0.02, 1.62), rotation=(math.pi / 2, 0, 0))
            d2 = bpy.context.active_object; d2.name = "HoodEye_%d" % (sx > 0); on_bone(d2, "neck", M_MARK)
        M_TONGUE = newmat("M_Tongue", (0.75, 0.03, 0.06), 0.4)
        base = tip + Vector((0, 0.03, -0.055))
        bpy.ops.mesh.primitive_cylinder_add(radius=0.007, depth=0.08, location=base + Vector((0, -0.04, 0)), rotation=(math.pi / 2, 0, 0))
        tg = bpy.context.active_object; tg.name = "Tongue_Naag"; on_bone(tg, "head", M_TONGUE)
        for sx in (1, -1):   # forked tip
            bpy.ops.mesh.primitive_cone_add(radius1=0.006, radius2=0.0, depth=0.045, location=base + Vector((0.011 * sx, -0.098, 0)), rotation=(math.pi / 2, 0, 0.32 * sx))
            fk = bpy.context.active_object; fk.name = "TongueFork_%d" % (sx > 0); on_bone(fk, "head", M_TONGUE)

    # round wire glasses in front of the eyes (head bone)
    head_ob = head
    eye_i = mats.index("M_Eye")
    ev = [head_ob.matrix_world @ v.co for f in bm.faces if f.material_index == eye_i for v in f.verts]
    ez = sum(v.z for v in ev) / len(ev); ey = min(v.y for v in ev) - 0.022
    ex = sum(abs(v.x) for v in ev) / len(ev)
    M_WIRE = newmat("M_Wire", (0.35, 0.25, 0.08) if not GANG else (0.9, 0.65, 0.15), 0.3, 1.0)
    M_GLASS = newmat("M_GlassLens", (0.75, 0.82, 0.85), 0.05)
    for sx in (1, -1):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.038, minor_radius=0.0035, location=(ex * sx * 1.05, ey, ez), rotation=(math.pi / 2, 0, 0))
        r = bpy.context.active_object; r.name = "GlassRim_%s_%d" % (KIND.capitalize(), sx > 0); on_bone(r, "head", M_WIRE)
        if GANG:
            bpy.ops.mesh.primitive_cylinder_add(radius=0.036, depth=0.004, location=(ex * sx * 1.05, ey, ez), rotation=(math.pi / 2, 0, 0))
            ln = bpy.context.active_object; ln.name = "Shade_Bhalu_%d" % (sx > 0)
            on_bone(ln, "head", newmat("M_Shade%d" % (sx > 0), (0.01, 0.01, 0.012), 0.05, 0.6))
        bpy.ops.mesh.primitive_cylinder_add(radius=0.004, depth=0.16, location=(ex * sx * 1.05 + 0.038 * sx, ey + 0.08, ez + 0.01), rotation=(math.pi / 2, 0, 0))
        tm = bpy.context.active_object; tm.name = "GlassArm_%s_%d" % (KIND.capitalize(), sx > 0); on_bone(tm, "head", M_WIRE)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.004, depth=ex * 2.1 - 0.076, location=(0, ey, ez + 0.012), rotation=(0, math.pi / 2, 0))
    br = bpy.context.active_object; br.name = "GlassBridge_" + KIND.capitalize(); on_bone(br, "head", M_WIRE)
else:
    raise SystemExit("unknown kind " + KIND)

if KIND == "meera":   # Meera Devi: panther queen on Zara's frame, crimson + gold, black hair, amber eyes
    pattern(None)
    def setc(mn, col, rough=None):
        if mn not in D.materials: return
        b = bsdf(mn)
        if b.inputs["Base Color"].is_linked: ramp(mn, tuple(c * 0.6 for c in col), col)
        else: flat(mn, col, rough)
    for mn in ("M_Fur", "M_FurLight", "M_FurChest", "M_Mane", "M_Mane2"): setc(mn, (0.03, 0.028, 0.04))
    setc("M_Nose", (0.06, 0.04, 0.05)); setc("M_Lip", (0.5, 0.02, 0.05)); setc("M_Pupil", (0.95, 0.6, 0.05))
    setc("M_Suit", (0.15, 0.004, 0.012), 0.3); setc("M_Skirt", (0.15, 0.004, 0.012), 0.3); setc("M_Shirt", (0.02, 0.02, 0.02))
    for mn in [m.name for m in D.materials if m.name.startswith(("M_Hair", "M_Petal"))]:
        if mn.startswith("M_Hair") and mn != "M_HairBand": setc(mn, (0.02, 0.02, 0.025), 0.5)
        else: setc(mn, (0.85, 0.62, 0.12), 0.25)
bm.to_mesh(me); bm.free(); me.update()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, f"art/models/{KIND}.blend"))
print("TROOP", KIND, len(me.polygons))
