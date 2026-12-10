# Recolour/stretch CC0 Quaternius cars (art/world_src, see LICENSES.md) into Sheru's garage + traffic GLBs.
# Run: Blender -b -P tools/make_cars.py   → assets/world/cars/<kind>.glb (front = +Y in Blender = -Z in Godot)
import bpy, os, math
from mathutils import Vector, Matrix
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art/world_src")
OUT = os.path.join(ROOT, "assets/world/cars")
os.makedirs(OUT, exist_ok=True)
GOLD = (1.0, 0.62, 0.12)
# kind: (source, {material: colour}, metallic materials, stretch metres)
JOBS = {
	"limo":     ("car_Cz6yDaUcM9.glb", {"Blue": (0.85, 0.84, 0.8), "Grey": GOLD}, {"Grey"}, 2.8),
	"supercar": ("sports_car_1mkmFkAz5v.glb", {"White": GOLD, "Grey": (0.02, 0.02, 0.02)}, {"White"}, 0.0),
	"suv":      ("suv_xsMtZhBkxL.glb", {"White": (0.015, 0.015, 0.018), "Grey": GOLD}, {"Grey"}, 0.0),
	"redsport": ("sports_car_OyqKvX9xNh.glb", {"Orange": (0.5, 0.02, 0.03), "DarkOrange": (0.3, 0.01, 0.02)}, set(), 0.0),
	"traffic_sedan": ("car_Cz6yDaUcM9.glb", {}, set(), 0.0),
	"traffic_hatch": ("car_unqqkULtRU.glb", {}, set(), 0.0),
	"traffic_pickup": ("pickup_truck_qn4grQgHm8.glb", {}, set(), 0.0),
	"traffic_police": ("police_car_BwwnUrWGmV.glb", {}, set(), 0.0),
	# hyper + racer are now owner concept cars built by tools/make_hypercar.py
}
import sys
ONLY = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def clear():
	for o in list(bpy.data.objects):
		bpy.data.objects.remove(o)
	for m in list(bpy.data.materials):
		bpy.data.materials.remove(m)


def face_center_y(obj, matname):
	ys = []
	for p in obj.data.polygons:
		if obj.material_slots[p.material_index].name.startswith(matname):
			ys.append((obj.matrix_world @ p.center).y)
	return sum(ys) / len(ys) if ys else None


for kind, job in JOBS.items():
	if ONLY and kind not in ONLY:
		continue
	src, cols, metal, stretch = job[:4]
	clear()
	bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, src))
	objs = [o for o in bpy.data.objects if o.type == "MESH"]
	body = max(objs, key=lambda o: o.dimensions.x * o.dimensions.y * o.dimensions.z)   # biggest = body (wheels can have more verts)
	# bake every transform into the mesh data (glTF imports use quaternions; editing data is safer)
	for o in bpy.data.objects:
		o.select_set(True)
	bpy.context.view_layer.objects.active = body
	bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
	bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	for o in [o for o in bpy.data.objects if o.type != "MESH"]:
		bpy.data.objects.remove(o)
	if len(job) > 4:
		for o in objs:
			o.data.transform(Matrix.Rotation(job[4], 4, "Z"))
	ys = lambda o: [v.co.y for v in o.data.vertices]
	# face front = +Y (Blender) = -Z (Godot forward). Front wheels tell us where the front is.
	front = [y for o in objs if "Front" in o.name for y in ys(o)]
	if front and sum(front) / len(front) < 0:
		for o in objs:
			o.data.transform(Matrix.Rotation(math.pi, 4, "Z"))
	if stretch > 0:   # limo: cut at the middle, pull the back half (and back wheels) rearwards
		for o in objs:
			if o is body or "Back" in o.name:
				for v in o.data.vertices:
					if v.co.y < 0.0 or o is not body:
						v.co.y -= stretch
	# centre on the ground under the car's middle
	pts = [v.co for o in objs for v in o.data.vertices]
	c = Vector(((min(p.x for p in pts) + max(p.x for p in pts)) / 2, (min(p.y for p in pts) + max(p.y for p in pts)) / 2, min(p.z for p in pts)))
	dims = [max(p[i] for p in pts) - min(p[i] for p in pts) for i in range(3)]
	for o in objs:
		o.data.transform(Matrix.Translation(-c))
		o.data.update()
	# wheels pivot on their own centre so Godot can spin them
	bpy.ops.object.select_all(action="DESELECT")
	for o in objs:
		if o is not body:
			o.select_set(True)
	bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")
	for m in bpy.data.materials:
		b = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None) if m.node_tree else None
		if not b:
			continue
		base = m.name.split(".")[0]
		if base in cols:
			b.inputs["Base Color"].default_value = (*cols[base], 1)
		if base in metal:
			b.inputs["Metallic"].default_value = 0.5
			b.inputs["Roughness"].default_value = 0.3
		elif base in cols:
			b.inputs["Roughness"].default_value = 0.35
	for o in objs:   # names Godot can find: Body / WheelFL / WheelFR / WheelsBack
		n = o.name.lower()
		o.name = "Body" if o is body else ("WheelsBack" if "back" in n else ("WheelFL" if "left" in n or n.endswith("_l") else "WheelFR"))
	bpy.ops.object.select_all(action="SELECT")
	bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, kind + ".glb"), use_selection=True, export_apply=True)
	print("CAR", kind, [round(d, 2) for d in dims], [o.name for o in objs])
