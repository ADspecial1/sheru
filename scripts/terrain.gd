extends Node3D
## W2 countryside terrain. Heights are baked offline (tools/bake_terrain.py) into assets/world/terrain/height.f32:
## int32 width, int32 depth, then width*depth float32 heights / STEP (so the collision map needs no rescale), row-major (z rows, x columns), STEP m apart from
## CoastScript.WORLD.position. Flat value FLAT (= the old countryside grass top) under roads, stops, hamlets and
## near region edges; below FLAT inside regions (their own ground covers it) and the lake.
## Rendering: one shared PlaneMesh per 256 m chunk, lifted in the vertex shader (terrain.gdshader); near/far meshes
## swap with visibility ranges. Collision: one HeightMapShape3D for the whole map.
## Bake: godot --path . -- --screen=freeroam --terrain-dump=<json>  →  uv run --with numpy tools/bake_terrain.py <json>

const CoastScript := preload("res://scripts/coast.gd")
const FILE := "res://assets/world/terrain/height.f32"
const STEP := 8.0
const FLAT := 0.04
const CHUNK := 256.0
const NEAR_END := 450.0
## SHER NADI: spring pond in the hills N of the Sher Dhaba hamlets → winds north to the sea through the open corridor between
## Pine Hills (x < 700) and Sher Nagar (x > 1150). Crosses no road. The bake carves the bed; build() lays the water.
const RIVER := [Vector2(930, -1010), Vector2(880, -1180), Vector2(960, -1380), Vector2(880, -1600),
	Vector2(880, -1850), Vector2(960, -2100), Vector2(910, -2350), Vector2(920, -2560)]
const RIVER_HALF := 14.0
const SPRING_R := 38.0
const WATER_Y := -0.3
const FAR_END := 1300.0

var ok := false
var w := 0
var d := 0
var org := Vector2.ZERO
var heights := PackedFloat32Array()


## Load the baked map (no-op when the file is missing or --noterrain: the world stays flat, as before W2).
func load_map() -> bool:
	for a in Game.args():
		if a == "--noterrain" or a.begins_with("--terrain-dump"):
			return false
	if not FileAccess.file_exists(FILE):
		return false
	var f := FileAccess.open(FILE, FileAccess.READ)
	w = f.get_32()
	d = f.get_32()
	heights = f.get_buffer(w * d * 4).to_float32_array()
	org = CoastScript.WORLD.position
	ok = heights.size() == w * d
	return ok


## Terrain surface height at x,z (bilinear). FLAT when there is no map.
func h(x: float, z: float) -> float:
	if not ok:
		return FLAT
	var tx := clampf((x - org.x) / STEP, 0.0, w - 1.001)
	var tz := clampf((z - org.y) / STEP, 0.0, d - 1.001)
	var ix := int(tx)
	var iz := int(tz)
	var fx := tx - ix
	var fz := tz - iz
	var i := iz * w + ix
	return STEP * lerpf(lerpf(heights[i], heights[i + 1], fx), lerpf(heights[i + w], heights[i + w + 1], fx), fz)


## How far above the old flat ground a countryside object must be lifted.
func lift(x: float, z: float) -> float:
	return maxf(0.0, h(x, z) - FLAT)


func build() -> void:
	if not ok:
		return
	var img := Image.create_from_data(w, d, false, Image.FORMAT_RF, heights.to_byte_array())
	img.convert(Image.FORMAT_RH)   # half float: linear filtering works on phones
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/world/terrain/terrain.gdshader")
	mat.set_shader_parameter("hmap", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("org", org)
	mat.set_shader_parameter("texels", Vector2(w, d))
	mat.set_shader_parameter("step_m", STEP)
	mat.set_shader_parameter("grass_tex", load("res://assets/world/tex/grass.jpg"))
	mat.set_shader_parameter("rock_tex", load("res://assets/world/tex/rock.jpg"))
	mat.set_shader_parameter("rock_relief", load("res://assets/world/tex/rock_n.png"))
	var near := _grid(int(CHUNK / STEP), mat)
	var far := _grid(int(CHUNK / (STEP * 4.0)), mat)
	var W: Rect2 = CoastScript.WORLD
	var n := 0
	for cz in ceili(W.size.y / CHUNK):
		for cx in ceili(W.size.x / CHUNK):
			var c := Vector3(W.position.x + (cx + 0.5) * CHUNK, 0, W.position.y + (cz + 0.5) * CHUNK)
			if _max_h(c) < 0.0:   # wholly under a region / the lake: nothing to show
				continue
			for lod in [[near, 0.0, NEAR_END], [far, NEAR_END, FAR_END]]:
				var mi := MeshInstance3D.new()
				mi.mesh = lod[0]
				mi.position = c
				mi.custom_aabb = AABB(Vector3(-CHUNK / 2, -31, -CHUNK / 2), Vector3(CHUNK, 160, CHUNK))
				mi.visibility_range_begin = lod[1]
				mi.visibility_range_end = lod[2]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)
			n += 1
	# collision: one heightmap; uniform scale STEP (heights pre-divided), centred on the map
	var sh := HeightMapShape3D.new()
	sh.map_width = w
	sh.map_depth = d
	sh.map_data = heights
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.scale = Vector3.ONE * STEP
	sb.position = Vector3(org.x + (w - 1) * STEP / 2.0, 0, org.y + (d - 1) * STEP / 2.0)
	sb.add_child(cs)
	add_child(sb)
	_river()
	print("[terrain] %dx%d map, %d chunks" % [w, d, n])


## Water ribbon along RIVER (Catmull-Rom smoothed) + the spring pond, flat at WATER_Y, plus its name.
func _river() -> void:
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.12, 0.42, 0.55, 0.82)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.04
	wm.metallic = 0.3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var pts := river_points()
	var hw := RIVER_HALF + 3.0
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var na := _side(pts, i) * hw
		var nb := _side(pts, i + 1) * hw
		for v in [a + na, a - na, b - nb, a + na, b - nb, b + nb]:
			st.add_vertex(Vector3(v.x, WATER_Y, v.y))
	var c: Vector2 = RIVER[0]
	for k in 24:   # spring pond
		var a0 := k * TAU / 24.0
		var a1 := (k + 1) * TAU / 24.0
		for v in [c, c + Vector2(cos(a1), sin(a1)) * (SPRING_R + 3.0), c + Vector2(cos(a0), sin(a0)) * (SPRING_R + 3.0)]:
			st.add_vertex(Vector3(v.x, WATER_Y, v.y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = wm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var l := Label3D.new()
	l.text = "SHER NADI"
	l.font_size = 360
	l.outline_size = 40
	l.modulate = Color(0.85, 0.95, 1)
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = Vector3(c.x, 14, c.y - 60)
	add_child(l)


## RIVER smoothed (Catmull-Rom, 8 steps per span). Shared with the bake via the terrain dump.
static func river_points() -> Array:
	var out := []
	for i in RIVER.size() - 1:
		var p0: Vector2 = RIVER[maxi(i - 1, 0)]
		var p1: Vector2 = RIVER[i]
		var p2: Vector2 = RIVER[i + 1]
		var p3: Vector2 = RIVER[mini(i + 2, RIVER.size() - 1)]
		for k in 8:
			var t := k / 8.0
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	out.append(RIVER[-1])
	return out


func _side(pts: Array, i: int) -> Vector2:
	var d: Vector2 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
	return Vector2(-d.y, d.x)


func _grid(div: int, mat: Material) -> PlaneMesh:
	var pm := PlaneMesh.new()
	pm.size = Vector2(CHUNK, CHUNK)
	pm.subdivide_width = div - 1
	pm.subdivide_depth = div - 1
	pm.material = mat
	return pm


func _max_h(c: Vector3) -> float:
	var m := -INF
	for i in 9:
		for j in 9:
			m = maxf(m, h(c.x - CHUNK / 2 + i * CHUNK / 8.0, c.z - CHUNK / 2 + j * CHUNK / 8.0))
	return m
