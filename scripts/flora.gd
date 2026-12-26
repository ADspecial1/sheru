extends Node3D
## W2 trees + rocks. Countryside forests come baked (tools/bake_terrain.py → assets/world/nature/flora.bin,
## MultiMesh-ready float blocks); gardens/avenues add trees at runtime with plant(). Each tree is drawn once:
## detailed near its camera (< NEAR_END m), as a tinted 30-tri shape beyond (tree.gdshader decides per tree).
## Kit: tools/make_nature.py → assets/world/nature/<species>.glb + <species>_far.glb.

const DIR := "res://assets/world/nature/"
const BIN := DIR + "flora.bin"
const NEAR_END := 90.0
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
		var cells := {}   # one group per 128 m block: the range is measured from a group's middle, so one group for the whole map was never near
		for x: Transform3D in xs:
			var key := Vector2i((Vector2(x.origin.x, x.origin.z) / 128.0).floor())
			if not cells.has(key):
				cells[key] = []
			cells[key].append(x)
		for part in cells.values():
			_mmi(_mesh(sp, false), part, (NEAR_END if not sp in NO_FAR else (80.0 if sp.begins_with("bed_") else 160.0)) + 91.0)   # + half a block's diagonal
		if SPECIES.has(sp):
			var info: Array = SPECIES[sp]
			for x: Transform3D in xs:
				far[info[0]].append([Transform3D(x.basis * Basis.from_scale(info[1]), x.origin), info[2]])
		trees += xs.size()
	for shape in far:
		if far[shape].is_empty():
			continue
		var blocks := {}   # 512 m blocks, like the baked ones: the range counts from a block's middle
		for f in far[shape]:
			blocks.get_or_add(Vector2i((Vector2(f[0].origin.x, f[0].origin.z) / 512.0).floor()), []).append(f)
		for list: Array in blocks.values():
			var mm := _new_mm(_mesh(FAR[shape], true), list.size(), true)
			for i in list.size():
				mm.set_instance_transform(i, list[i][0])
				mm.set_instance_color(i, list[i][1])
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
		_near_parts(p[2], o, n)
	else:
		var mm2 := _new_mm(_mesh(FAR[p[2]], true), n, true)
		mm2.buffer = _data.slice(o, o + n * 16)
		_add(mm2, FAR_END, true)


## One MultiMesh per 128 m block of a baked 256 m one.
func _near_parts(sp: String, o: int, n: int) -> void:
	var rows := {}
	for i in n:
		var k := o + i * 12   # row-major 3 x 4: x at 3, z at 11
		var key := Vector2i(floori(_data[k + 3] / 128.0), floori(_data[k + 11] / 128.0))
		if not rows.has(key):
			rows[key] = []
		rows[key].append(k)
	for list: Array in rows.values():
		var buf := PackedFloat32Array()
		for k: int in list:
			buf.append_array(_data.slice(k, k + 12))
		var mm := _new_mm(_mesh(sp, false), list.size(), false)
		mm.buffer = buf
		_add(mm, (NEAR_END if not sp in NO_FAR else 100.0) + 91.0, false)


func _new_mm(mesh: Mesh, n: int, colors: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = n
	return mm


func _mmi(mesh: Mesh, xs: Array, vis: float) -> void:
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


## Trees with real leaves (tools/make_trees.py): leaf cards + bark. The tint lands every species near its far colour.
const PALE := ["peepal", "banyan", "palm", "palm2"]
static var _reals := {}


static func _real(part: String, name: String, far: bool, near_end: float) -> ShaderMaterial:
	var pale := name in PALE
	var key := "%s %s %s %s" % [part, far, pale, near_end]
	if not _reals.has(key):
		var m := ShaderMaterial.new()
		if part == "bark":
			m.shader = load(DIR + "tree.gdshader")
			m.set_shader_parameter("bark_tex", load(DIR + "bark.jpg"))
			m.set_shader_parameter("barky", true)
			m.set_shader_parameter("albedo", Color(1.25, 1.22, 1.16) if pale else Color(0.8, 0.76, 0.72))
		else:
			m.shader = load(DIR + "leaf.gdshader")
			m.set_shader_parameter("tex", load(DIR + ("frond.png" if part == "frond" else "leaves.png")))
		m.set_shader_parameter("near_end", near_end)
		m.set_shader_parameter("far_mode", far)
		_reals[key] = m
	return _reals[key]


## The old low-poly props, by the real plant that stands in for them: [file, height old / new].
const STAND_IN := {"palm_a": ["palm", 0.38], "palm_b": ["palm2", 0.45], "tree_lo": ["neem", 0.3], "bush": ["shrub", 1.0], "bush_flowers": ["shrub_flower", 1.05]}
static var _stand := {}


## Mesh for a prop used in a MultiMesh: null = keep the prop's own.
static func stand_in(prop: String) -> ArrayMesh:
	if not STAND_IN.has(prop):
		return null
	if not _stand.has(prop):
		var src: Node3D = load(DIR + STAND_IN[prop][0] + ".glb").instantiate()
		_stand[prop] = (src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate()
		src.free()
		for i in _stand[prop].get_surface_count():
			_stand[prop].surface_set_material(i, _real(_stand[prop].surface_get_material(i).resource_name, STAND_IN[prop][0], false, 1.0e6))
	return _stand[prop]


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
		if old and old.resource_name in ["leaf", "frond", "bark"]:
			mesh.surface_set_material(i, _real(old.resource_name, name, far, NEAR_END))
			continue
		if name.begins_with("rock"):
			mesh.surface_set_material(i, Beast.tex_mat("rock", 2.6, Color(1.0, 0.97, 0.92), 0.95))
			continue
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
