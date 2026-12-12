"""Bake Sheru's game-mesh surface position into his UV atlas (for region masks in make_sheru_mask.py).

Headless only, on a COPY of art/models/sheru_game.blend (never saved back):
  cp art/models/sheru_game.blend /tmp/x.blend
  blender -b /tmp/x.blend --python tools/bake_sheru_pos.py -- <repo>
Out: art/textures/sheru/sheru_pos.png (8-bit, non-colour). R = (x+1)/2, G = (y+0.5), B = z/2 (metres, T-pose,
front = -Y). Alpha 0 where no UV island.
"""
import sys
import bpy

repo = sys.argv[-1].rstrip("/") + "/"
ob = bpy.data.objects["Sheru_Game"]
for o in bpy.data.objects:
    o.select_set(o == ob)
bpy.context.view_layer.objects.active = ob
mat = ob.material_slots[0].material
nt = mat.node_tree
geo = nt.nodes.new("ShaderNodeNewGeometry")
mapn = nt.nodes.new("ShaderNodeMapping")       # position → 0..1
mapn.inputs["Location"].default_value = (0.5, 0.5, 0.0)
mapn.inputs["Scale"].default_value = (0.5, 1.0, 0.5)
em = nt.nodes.new("ShaderNodeEmission")
out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
nt.links.new(geo.outputs["Position"], mapn.inputs["Vector"])
nt.links.new(mapn.outputs["Vector"], em.inputs["Color"])
nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
img = bpy.data.images.new("pos", 1024, 1024, alpha=True, float_buffer=True)
img.colorspace_settings.name = "Non-Color"
tex = nt.nodes.new("ShaderNodeTexImage")
tex.image = img
nt.nodes.active = tex
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.samples = 1
sc.render.bake.margin = 4
bpy.ops.object.bake(type="EMIT")
img.filepath_raw = repo + "art/textures/sheru/sheru_pos.png"
img.file_format = "PNG"
img.save()
print("wrote", img.filepath_raw)
