# Phone budget: tree.glb (Quaternius CC0) bark is ~5k tris per tree. Decimate only the bark (leaf cards untouched)
# → assets/world/props/tree_lo.glb (same 5 trees, same materials).
#   /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/make_tree_lo.py
import bpy, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
bpy.ops.wm.read_homefile(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets/world/props/tree.glb"))
for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bark = [i for i, m in enumerate(o.data.materials) if "Bark" in m.name]
    for i in bark:
        o.active_material_index = i
        bpy.ops.object.material_slot_select()
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    part = [p for p in bpy.context.selected_objects if p != o][0]
    d = part.modifiers.new("d", "DECIMATE")
    d.ratio = 0.15
    bpy.context.view_layer.objects.active = part
    bpy.ops.object.modifier_apply(modifier="d")
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    part.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.join()
    print("TREE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons))
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets/world/props/tree_lo.glb"))
