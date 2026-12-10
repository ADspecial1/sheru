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
drop("M_Scar")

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
