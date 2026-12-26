# Garage card pictures (320x200, clear background) without a game window: same view as tools/car_thumbs.gd.
#   /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/car_thumbs_blender.py -- <kind> [<kind> ...]
import bpy, os, sys
from mathutils import Vector
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sc = bpy.context.scene
sc.render.resolution_x, sc.render.resolution_y = 320, 200
sc.render.film_transparent = True
sc.view_settings.view_transform = "Standard"
for kind in sys.argv[sys.argv.index("--") + 1:]:   # "shahadbrute:brute" = gang edition of brute
    kind, _, base = kind.partition(":")
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets/world/cars", (base or kind) + ".glb"))
    if base:
        tx = next(n for m in bpy.data.materials if m.name.startswith("Body") and m.users for n in m.node_tree.nodes if n.type == "TEX_IMAGE")
        tx.image = bpy.data.images.load(os.path.join(ROOT, "assets/world/cars", base + "_gang.jpg"))
    ln = max((o.matrix_world @ Vector(c)).y for o in bpy.data.objects if o.type == "MESH" for c in o.bound_box) * 2
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.sensor_fit = "VERTICAL"
    cam.data.angle = 0.5236
    look = Vector((0, 0, 0.7))
    cam.location = look + (Vector((5.0, 6.2, 2.1)) - Vector((0, 0, 0.55))) * max(1.0, ln / 4.7)
    cam.rotation_euler = (look - cam.location).to_track_quat("-Z", "Y").to_euler()
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (0.7, 0.35, 2.4)
    sc.collection.objects.link(sun)
    sc.world = sc.world or bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.8, 0.78, 0.75, 1)
    bg.inputs[1].default_value = 0.9
    sc.render.filepath = os.path.join(ROOT, "assets/ui/cars", kind + ".png")
    bpy.ops.render.render(write_still=True)
    print("THUMB", kind)
