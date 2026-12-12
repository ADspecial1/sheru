# Cycles hero renders of a character .blend (run in background; Cycles in the live session crashes Blender):
#   /Applications/Blender.app/Contents/MacOS/Blender -b art/models/sheru.blend -P tools/render_sheru.py -- art/renders [samples] [ui]
# "ui" = UI art set (VS card, HUD portrait, menu key art) with smoke + sparks, as img2img paintover bases.
# "cutout" = full-body hero on a transparent background → <kind>_hero_cut.png (splash).
# "sticker" = head-and-chest bust on a transparent background → <kind>_sticker.png (tools/make_stickers.py).
# Output names use the .blend name as prefix (sheru.blend → sheru_*.png). Works for every character file.
import random
import bpy, sys, os
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
out = os.path.abspath(argv[0] if argv else "art/renders")
samples = int(argv[1]) if len(argv) > 1 else 192
ui = "ui" in argv
sticker = "sticker" in argv
KIND = os.path.splitext(os.path.basename(bpy.data.filepath))[0]
os.makedirs(out, exist_ok=True)

sc = bpy.context.scene
sc.render.engine = "CYCLES"
prefs = bpy.context.preferences.addons["cycles"].preferences
try:
    prefs.compute_device_type = "METAL"
    prefs.get_devices()
    for d in prefs.devices: d.use = True
    sc.cycles.device = "GPU"
except Exception as e:
    print("GPU unavailable, CPU:", e)
sc.cycles.samples = samples
sc.cycles.use_denoising = True
sc.render.resolution_x, sc.render.resolution_y = 1080, 1350
sc.render.image_settings.file_format = "PNG"
sc.view_settings.view_transform = "AgX"
try: sc.view_settings.look = "AgX - Medium High Contrast"
except TypeError: pass

cam = sc.camera
R = (1080, 1350)
SHOTS = {  # name: (camera position, look-at target, focal length mm, resolution)
    "front": ((0.5, -4.4, 1.15), (0, 0, 1.0), 50, R),
    "hero":  ((1.9, -3.4, 0.75), (0, 0, 1.08), 50, R),   # low angle = power
    "face":  ((0.5, -1.35, 1.80), (0, -0.08, 1.71), 100, R),
}
if ui:
    SHOTS = {
        "ui_vs":       ((1.5, -3.5, 1.15), (0, 0, 1.1), 50, (832, 1216)),
        "ui_portrait": ((0.45, -1.3, 1.78), (0, -0.08, 1.69), 85, (1024, 1024)),
        "ui_key":      ((-1.7, -3.3, 1.0), (-0.55, 0, 1.15), 38, (1216, 832)),  # Sheru on the right third
    }
    # smoke: low-density volume box around the set
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0.5, 1.5)); fog = bpy.context.object
    fog.scale = (8, 8, 3.2)
    fm = bpy.data.materials.new("M_Fog"); fm.use_nodes = True; nt = fm.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL": nt.nodes.remove(n)
    vol = nt.nodes.new("ShaderNodeVolumePrincipled"); vol.inputs["Density"].default_value = 0.006
    vol.inputs["Color"].default_value = (0.7, 0.6, 0.5, 1)
    out_n = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"); nt.links.new(vol.outputs[0], out_n.inputs["Volume"])
    fog.data.materials.append(fm)
    # sparks: small stretched emissive embers behind and around him
    sm = bpy.data.materials.new("M_Spark"); sm.use_nodes = True; nt = sm.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL": nt.nodes.remove(n)
    em = nt.nodes.new("ShaderNodeEmission"); em.inputs["Color"].default_value = (1.0, 0.28, 0.02, 1)
    em.inputs["Strength"].default_value = 9
    nt.links.new(em.outputs[0], next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL").inputs["Surface"])
    rnd = random.Random(7)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=4, radius=1); base = bpy.context.object
    base.data.materials.append(sm)
    for i in range(70):
        o = base.copy(); sc.collection.objects.link(o)
        r = rnd.uniform(0.0015, 0.004)
        o.scale = (r, r, r * rnd.uniform(2, 6))
        o.location = (rnd.uniform(-1.8, 1.8), rnd.uniform(0.3, 2.2) if i % 5 else rnd.uniform(-1.2, -0.4), rnd.uniform(0.1, 2.6))
        o.rotation_euler = (rnd.uniform(-0.6, 0.6), rnd.uniform(-0.6, 0.6), 0)
    bpy.data.objects.remove(base)

if "cutout" in argv:   # full-body hero shot on a transparent background (splash key art)
    SHOTS = {"hero_cut": ((1.9, -3.4, 0.75), (0, 0, 1.08), 50, R)}
    sc.render.film_transparent = True
    sc.render.image_settings.color_mode = "RGBA"
    for o in sc.objects:
        if o.name.startswith("Backdrop"): o.hide_render = True

if sticker:
    SHOTS = {"sticker": ((0.55, -1.75, 1.82), (0, -0.08, 1.68), 110, (1024, 1024))}  # face fills the frame
    sc.view_settings.exposure = -0.35  # fur colours were washing out under the key light
    sc.render.film_transparent = True
    sc.render.image_settings.color_mode = "RGBA"
    for o in sc.objects:
        if o.name.startswith("Backdrop"): o.hide_render = True

for name, (pos, tgt, lens, res) in SHOTS.items():
    sc.render.resolution_x, sc.render.resolution_y = res
    cam.location = pos
    cam.rotation_euler = (Vector(tgt) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    sc.render.filepath = os.path.join(out, f"{KIND}_{name}.png")
    bpy.ops.render.render(write_still=True)
    print("WROTE", sc.render.filepath)
