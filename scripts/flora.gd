extends Node3D
## W2 trees + rocks. Countryside forests come baked (tools/bake_terrain.py → assets/world/nature/flora.bin,
## MultiMesh-ready float blocks); gardens/avenues add trees at runtime with plant(). Each tree is drawn once:
## detailed near its camera (< NEAR_END m), as a tinted 30-tri shape beyond (tree.gdshader decides per tree).
## Kit: tools/make_nature.py → assets/world/nature/<species>.glb + <species>_far.glb.

const DIR := "res://assets/world/nature/"
const BIN := DIR + "flora.bin"
const NEAR_END := 130.0
const FAR_END := 1000.0
const FAR := {"blob": "neem_far", "cone": "pine_far"}
## runtime plants: far shape, far scale vs neem_far, far tint (mid leaf colour); keep in step with bake_terrain.py SPECIES
const SPECIES := {"neem": ["blob", Vector3(1, 1, 1), Color(0.180, 0.330, 0.096)], "mango": ["blob", Vector3(1.1, 0.9, 1.1), Color(0.084, 0.216, 0.072)],
	"peepal": ["blob", Vector3(1.33, 1.32, 1.33), Color(0.216, 0.360, 0.120)], "banyan": ["blob", Vector3(2.2, 1.13, 2.2), Color(0.132, 0.276, 0.090)],
	"gulmohar": ["blob", Vector3(1.5, 0.85, 1.5), Color(0.850, 0.120, 0.030)], "pine": ["cone", Vector3(1, 1, 1), Color(0.060, 0.180, 0.120)],
	"ashoka": ["blob", Vector3(0.4, 1.15, 0.4), Color(0.072, 0.192, 0.060)]}
const NO_FAR := ["rock0", "rock1", "rock2", "bed_marigold", "bed_rose", "bed_jasmine", "hedge_block", "topiary_ball"]

var _meshes := {}      # name -> ArrayMesh with tree.gdshader materials (near or far flavour)
var _shader: Shader
var _plants := {}      # runtime: species -> Array[Transform3D]
var trees := 0
var _pending: Array = []   # baked blocks still to turn into nodes: [dist², kind, key, n, off]
var _data := PackedFloat32Array()
const PER_FRAME := 120


func _ready() -> void:
	_shader = load(DIR + "tree.gdshader")


func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		RenderingServer.global_shader_parameter_set("view_pos", cam.global_position)
	for k in mini(PER_FRAME, _pending.size()):   # stream baked blocks in, nearest first (popped from the back)
		_spawn(_pending.pop_back())
	if _pending.is_empty() and not _data.is_empty():
		_data = PackedFloat32Array()


## A tree/rock/garden piece at pos (y = ground), yaw, uniform scale. Built by build().
func plant(sp: String, pos: Vector3, yaw := 0.0, s := 1.0) -> void:
	if not _plants.has(sp):
		_plants[sp] = []
	_plants[sp].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), pos))


func build() -> void:
	_load_bin()
	var far := {"blob": [], "cone": []}
	for sp in _plants:
		var xs: Array = _plants[sp]
		_mmi(_mesh(sp, false), xs, NEAR_END + 60.0 if not sp in NO_FAR else (80.0 if sp.begins_with("bed_") else 160.0), false, PackedFloat32Array())
		if SPECIES.has(sp):
			var info: Array = SPECIES[sp]
			for x: Transform3D in xs:
				far[info[0]].append([Transform3D(x.basis * Basis.from_scale(info[1]), x.origin), info[2]])
		trees += xs.size()
	for shape in far:
		if far[shape].is_empty():
			continue
		var mm := _new_mm(_mesh(FAR[shape], true), far[shape].size(), true)
		for i in far[shape].size():
			mm.set_instance_transform(i, far[shape][i][0])
			mm.set_instance_color(i, far[shape][i][1])
		_add(mm, FAR_END, true)
	print("[flora] %d trees/rocks" % trees)


func _load_bin() -> void:
	if not FileAccess.file_exists(BIN) or "--noterrain" in Game.args():
		return
	var f := FileAccess.open(BIN, FileAccess.READ)
	var hl := f.get_32()
	var head: Dictionary = JSON.parse_string(f.get_buffer(hl).get_string_from_utf8())
	f.seek(4 + hl + (4 - (4 + hl) % 4) % 4)
	_data = f.get_buffer(f.get_length() - f.get_position()).to_float32_array()
	var o2: Array = head["org"]
	var start := Vector2(0, 22)   # Sheru starts at the Singh Niwas gate
	for b: Dictionary in head["blocks"]:
		var cs: float = head["near_cell"] if b["kind"] == "near" else head["far_cell"]
		var c := Vector2(o2[0] + (b["cell"][0] + 0.5) * cs, o2[1] + (b["cell"][1] + 0.5) * cs)
		_pending.append([c.distance_squared_to(start), b["kind"], b["sp"] if b["kind"] == "near" else b["shape"], int(b["n"]), int(b["off"])])
		if b["kind"] == "near":
			trees += int(b["n"])
	_pending.sort_custom(func(x, y): return x[0] > y[0])


func _spawn(p: Array) -> void:
	var n: int = p[3]
	var o: int = p[4]
	if p[1] == "near":
		var mm := _new_mm(_mesh(p[2], false), n, false)
		mm.buffer = _data.slice(o, o + n * 12)
		_add(mm, (NEAR_END if not p[2] in NO_FAR else 100.0) + 181.0, false)   # + half a 256 m cell's diagonal
	else:
		var mm2 := _new_mm(_mesh(FAR[p[2]], true), n, true)
		mm2.buffer = _data.slice(o, o + n * 16)
		_add(mm2, FAR_END, true)


func _new_mm(mesh: Mesh, n: int, colors: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = n
	return mm


func _mmi(mesh: Mesh, xs: Array, vis: float, _far: bool, _buf: PackedFloat32Array) -> void:
	var mm := _new_mm(mesh, xs.size(), false)
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	_add(mm, vis, false)


func _add(mm: MultiMesh, vis: float, far: bool) -> void:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.visibility_range_end = vis
	if far:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## The kit mesh with its flat-colour materials swapped for tree.gdshader (near: per-surface colour;
## far: leaf shade × instance tint, bark untinted). Rocks/garden pieces never fade to a far version.
func _mesh(name: String, far: bool) -> ArrayMesh:
	var key := name + ("#far" if far else "")
	if _meshes.has(key):
		return _meshes[key]
	var src: Node3D = load(DIR + name + ".glb").instantiate()
	var mi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: ArrayMesh = mi.mesh.duplicate()
	src.free()
	for i in mesh.get_surface_count():
		var old := mesh.surface_get_material(i) as StandardMaterial3D
		var m := ShaderMaterial.new()
		m.shader = _shader
		m.set_shader_parameter("near_end", NEAR_END if not name in NO_FAR else 1.0e6)
		var c := old.albedo_color if old else Color.WHITE
		var leaf := old != null and not old.resource_name.begins_with("bark")
		if far and leaf:
			var shade := 0.62 if old.resource_name.ends_with("_dark") else 1.28 if old.resource_name.ends_with("_light") else 1.0
			c = Color.WHITE
			m.set_shader_parameter("shade", shade)
		m.set_shader_parameter("albedo", c)
		m.set_shader_parameter("far_mode", far)
		m.set_shader_parameter("tinted", far and leaf)
		m.set_shader_parameter("sway", not name.begins_with("rock") and not name.begins_with("hedge") and not far)
		mesh.surface_set_material(i, m)
	_meshes[key] = mesh
	return mesh
