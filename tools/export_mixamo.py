# Mixamo upload file: the baked game mesh in rest T-pose, no armature (Mixamo auto-rigs), textures embedded.
#   /Applications/Blender.app/Contents/MacOS/Blender -b art/models/sheru_game.blend -P tools/export_mixamo.py -- art/mixamo/obj/sheru.obj
import bpy, sys, os
out = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
os.makedirs(os.path.dirname(out), exist_ok=True)
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
mesh = next(o for o in bpy.data.objects if o.type == "MESH")
rig.data.pose_position = "REST"; bpy.context.view_layer.update()
mw = mesh.matrix_world.copy(); mesh.parent = None; mesh.matrix_world = mw
for m in list(mesh.modifiers): mesh.modifiers.remove(m)
mesh.vertex_groups.clear()
bpy.data.objects.remove(rig)
bpy.ops.object.select_all(action="DESELECT"); mesh.select_set(True); bpy.context.view_layer.objects.active = mesh
if out.endswith(".obj"):  # Mixamo rejects some Blender FBX ("unable to map existing skeleton"); zip obj+mtl+png
    bpy.ops.wm.obj_export(filepath=out, export_selected_objects=True, path_mode="COPY", export_materials=True,
                          forward_axis="NEGATIVE_Z", up_axis="Y")
else:
    bpy.ops.export_scene.fbx(filepath=out, use_selection=True, path_mode="COPY", embed_textures=True,
                             apply_scale_options="FBX_SCALE_ALL", mesh_smooth_type="FACE")
print("WROTE", out)
