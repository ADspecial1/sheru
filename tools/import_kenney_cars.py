# Kenney Car Kit 3.1 (CC0, art/world_src/kenney_cars, via opengameart.org/content/car-kit) → game cars.
# Front to +Y (= -Z in Godot), real-world length, wheels renamed for car.gd (WheelFL/WheelFR/WheelsBack),
# smooth-by-angle shading (soft panels, crisp creases).
#   /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/import_kenney_cars.py [-- kind ...]
import bpy, os, sys, math
from mathutils import Vector, Matrix
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art/world_src/kenney_cars")
OUT = os.path.join(ROOT, "assets/world/cars")
# game kind: (kenney file, length in metres)
JOBS = {
    "traffic_sedan": ("sedan", 4.5), "traffic_taxi": ("taxi", 4.5), "traffic_suv": ("suv", 4.7),
    "traffic_lux": ("suv-luxury", 4.9), "traffic_van": ("van", 5.0), "traffic_police": ("police", 4.6),
    "traffic_delivery": ("delivery", 6.0), "traffic_ambulance": ("ambulance", 6.0), "traffic_fire": ("firetruck", 8.0),
    "traffic_garbage": ("garbage-truck", 7.5), "traffic_pickup": ("truck", 5.3), "traffic_hatch": ("hatchback-sports", 4.0),
    "k_sedansport": ("sedan-sports", 4.6), "k_race": ("race", 4.4), "k_racefuture": ("race-future", 4.6),
}
only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(JOBS)
for kind in only:
    src, length = JOBS[kind]
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, src + ".glb"))
    objs = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in bpy.data.objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in [o for o in bpy.data.objects if o.type != "MESH"]:
        bpy.data.objects.remove(o)
    ys = lambda o: [v.co.y for v in o.data.vertices]
    front = [y for o in objs if "front" in o.name for y in ys(o)]
    if front and sum(front) / len(front) < 0:
        for o in objs:
            o.data.transform(Matrix.Rotation(math.pi, 4, "Z"))
    pts = [v.co for o in objs for v in o.data.vertices]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    s = length / (hi.y - lo.y)
    c = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    for o in objs:
        o.data.transform(Matrix.Scale(s, 4) @ Matrix.Translation(-c))
        o.data.update()
    body = next(o for o in objs if o.name.startswith("body"))
    back = [o for o in objs if "back" in o.name]
    bpy.ops.object.select_all(action="DESELECT")
    for o in back:
        o.select_set(True)
    bpy.context.view_layer.objects.active = back[0]
    bpy.ops.object.join()
    back[0].name = "WheelsBack"
    for o in bpy.data.objects:
        if "front-left" in o.name: o.name = "WheelFL"
        elif "front-right" in o.name: o.name = "WheelFR"
    body.name = "Body"
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.data.objects:
        if o.name.startswith("Wheel"):
            o.select_set(True)
    bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")
    for o in bpy.data.objects:   # soft panels, crisp creases
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        try:
            bpy.ops.object.shade_auto_smooth(angle=math.radians(35))
        except Exception:
            bpy.ops.object.shade_smooth()
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, kind + ".glb"), use_selection=True, export_apply=True)
    print("KENNEY", kind, round(length, 1), [o.name for o in bpy.data.objects])
