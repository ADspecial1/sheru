# Step 3 (materials + bake): join a character's game meshes into one skinned mesh, UV it, bake the
# procedural Cycles materials to 1024² textures, write art/models/<kind>_game.blend (input of build_fighter.py).
# Parts = every visible mesh parented to the rig. Background only (Cycles in the live session crashes Blender):
#   /Applications/Blender.app/Contents/MacOS/Blender -b art/models/<kind>.blend -P tools/bake_character.py -- <kind>
import bpy, os, math, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIND = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "sheru"
TEX = os.path.join(ROOT, f"art/textures/{KIND}"); os.makedirs(TEX, exist_ok=True)
RES = 1024

sc = bpy.context.scene; vl = bpy.context.view_layer
rig = next(o for o in sc.objects if o.type == "ARMATURE")
def rigged(o):
    p = o.parent
    while p and p != rig: p = p.parent
    return p == rig
PARTS = sorted((o.name for o in sc.objects if o.type == "MESH" and o.visible_get() and rigged(o)),
               key=lambda n: n != "Body_Suit")  # Body_Suit first: the join keeps its name/transform
print("PARTS", PARTS)
rig.data.pose_position = "REST"; vl.update()

def only(objs, active):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    vl.objects.active = active

# 1. duplicate + apply modifiers (armature kept: it is re-added after the join)
dups = []
for n in PARTS:
    src = bpy.data.objects[n]
    d = src.copy(); d.data = src.data.copy(); sc.collection.objects.link(d)
    for m in list(d.modifiers):
        if m.type == "ARMATURE": d.modifiers.remove(m)
    if d.parent_type == "BONE":  # rigid part: weight everything to its bone
        mw = d.matrix_world.copy(); bone = d.parent_bone
        d.parent = None; d.matrix_world = mw
        d.vertex_groups.new(name=bone); vg = bone; vl.update()
    else:
        vg = None
    only([d], d); bpy.ops.object.convert(target="MESH")
    if vg: d.vertex_groups[vg].add(range(len(d.data.vertices)), 1.0, "REPLACE")
    dups.append(d)

# 2. join into one mesh, skin to the rig
game = dups[0]
only(dups, game); bpy.ops.object.join()
game.name = game.data.name = f"{KIND}_Game"
mw = game.matrix_world.copy(); game.parent = rig; game.matrix_world = mw
game.modifiers.new("Armature", "ARMATURE").object = rig
for uv in list(game.data.uv_layers): game.data.uv_layers.remove(uv)
game.data.uv_layers.new(name="UVMap")
only([game], game)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.004)
bpy.ops.object.mode_set(mode="OBJECT")

# 3. bake
sc.render.engine = "CYCLES"; sc.cycles.samples = 64
try:
    p = bpy.context.preferences.addons["cycles"].preferences
    p.compute_device_type = "METAL"; p.get_devices()
    for dv in p.devices: dv.use = True
    sc.cycles.device = "GPU"
except Exception as e: print("CPU bake:", e)
sc.render.bake.margin = 6

mats = [m for m in game.data.materials if m]
def target(name, noncolor):
    img = bpy.data.images.new(f"{KIND}_{name}", RES, RES, alpha=False)
    if noncolor: img.colorspace_settings.name = "Non-Color"
    for m in mats:
        nt = m.node_tree
        n = nt.nodes.get("_bake") or nt.nodes.new("ShaderNodeTexImage"); n.name = "_bake"
        n.image = img; nt.nodes.active = n
    return img

def save(img, name):
    img.filepath_raw = os.path.join(TEX, f"{KIND}_{name}.png"); img.file_format = "PNG"; img.save()
    print("BAKED", img.filepath_raw)
    return img

imgs = {}
def emit_bake(name, socket, noncolor):
    """Route each Principled input (its link or its value) into an emission shader and bake EMIT.
    DIFFUSE bakes read black on metals, so albedo and metallic both go through here."""
    restore = []
    for m in mats:
        nt = m.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output)
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        em = nt.nodes.new("ShaderNodeEmission")
        if bsdf and bsdf.inputs[socket].links:
            nt.links.new(bsdf.inputs[socket].links[0].from_socket, em.inputs["Color"])
        else:
            v = bsdf.inputs[socket].default_value if bsdf else 0.0
            em.inputs["Color"].default_value = tuple(v)[:4] if hasattr(v, "__len__") else (v, v, v, 1)
        old = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].links else None
        nt.links.new(em.outputs[0], out.inputs["Surface"]); restore.append((nt, out, old, em))
    imgs[name] = target(name, noncolor); bpy.ops.object.bake(type="EMIT"); save(imgs[name], name)
    for nt, out, old, em in restore:
        if old: nt.links.new(old, out.inputs["Surface"])
        nt.nodes.remove(em)

emit_bake("albedo", "Base Color", False)
emit_bake("metallic", "Metallic", True)
imgs["roughness"] = target("roughness", True); bpy.ops.object.bake(type="ROUGHNESS"); save(imgs["roughness"], "roughness")
imgs["normal"] = target("normal", True); bpy.ops.object.bake(type="NORMAL"); save(imgs["normal"], "normal")
imgs["ao"] = target("ao", True); bpy.ops.object.bake(type="AO"); save(imgs["ao"], "ao")

# 4. one baked material
bm = bpy.data.materials.new(f"M_{KIND}_Baked"); bm.use_nodes = True
nt = bm.node_tree; bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
def tex(name, x, y):
    n = nt.nodes.new("ShaderNodeTexImage"); n.image = imgs[name]; n.location = (x, y); return n
nt.links.new(tex("albedo", -600, 300).outputs[0], bsdf.inputs["Base Color"])
nt.links.new(tex("metallic", -600, 0).outputs[0], bsdf.inputs["Metallic"])
nt.links.new(tex("roughness", -600, -300).outputs[0], bsdf.inputs["Roughness"])
nm = nt.nodes.new("ShaderNodeNormalMap"); nm.location = (-250, -600)
nt.links.new(tex("normal", -600, -600).outputs[0], nm.inputs["Color"]); nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
game.data.materials.clear(); game.data.materials.append(bm)

# 5. keep only rig + game mesh, save game file and GLB
for o in list(sc.objects):
    if o not in (rig, game): bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.outliner.orphans_purge(do_recursive=True) if bpy.context.area else None
rig.location.z = 0
for img in imgs.values(): img.filepath = img.filepath_raw
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, f"art/models/{KIND}_game.blend"), relative_remap=True)
print("TRIS", sum(len(p.vertices) - 2 for p in game.data.polygons))
print("DONE")
