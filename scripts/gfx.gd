extends Node
## The picture pass: live reflections on cars, motion blur, morning sun shafts, relief on roads and walls.
## Everything follows Game.saver (0 = full, 1 = lighter, 2 = off), which the AUTO graphics setting raises by itself.

const CAR_LAYER := 1 << 11       # only cars take the live reflection
const BLUR_FROM := 11.0          # m/s of camera or traffic before the blur pass is worth its cost
var fr
var probe: ReflectionProbe
var film: MeshInstance3D
var mat: ShaderMaterial
var blur_on := false
var _blur := 0.0                  # 0..1, eased: a plain on/off at BLUR_FROM flashed sharp / smeared from frame to frame
var shafts := 0.0
var _probe_at := Vector3(INF, 0, 0)
var _probe_t := 0.0
var _old_vp := Projection()
var _old_cam := Transform3D()
var _old := {}                   # car -> Transform3D one frame ago
var _tint := false
var range_mesh: MeshInstance3D   # HIMALAYA on the northern horizon


func _ready() -> void:
	process_priority = 1000      # after the camera has moved
	probe = ReflectionProbe.new()
	probe.size = Vector3(90, 40, 90)
	probe.max_distance = 90.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.intensity = 0.6   # lacquer, not chrome
	probe.reflection_mask = CAR_LAYER
	probe.mesh_lod_threshold = 4.0
	fr.add_child(probe)
	film = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	film.mesh = q
	mat = ShaderMaterial.new()
	mat.shader = load("res://assets/world/fx/film.gdshader")
	mat.render_priority = -128   # before smoke, spray and signs: they are not in the screen copy
	film.material_override = mat
	film.extra_cull_margin = 16384.0
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.visible = false
	fr.add_child(film)
	_build_range()


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or delta <= 0.0:
		return
	_sun()
	_range(cam)
	_reflect(cam, delta)
	_film(cam, delta)


## Snow mountains to the north. The world ends 700 m from the camera, so the range hangs on a shell just inside that and
## moves with it: like the real thing, it never gets nearer. One mesh, about 11,000 triangles, no texture.
func _build_range() -> void:
	const COLS := 220
	const ROWS := 26
	const R := 640.0
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 4
	noise.frequency = 0.011
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ROWS + 1:
		for i in COLS + 1:
			var u := float(i) / COLS
			var v := float(j) / ROWS          # 0 = foot, towards us; 1 = behind the crest
			var a := lerpf(-1.75, 1.75, u)    # about 200 degrees, middle = north (-Z)
			var ends := smoothstep(0.0, 0.16, u) * smoothstep(1.0, 0.84, u)
			var peak := 0.5 + 0.5 * noise.get_noise_2d(u * 520.0, v * 38.0)
			var big := 0.55 + 0.45 * sin(u * 9.0 + 1.3) * sin(u * 23.0)
			var h := pow(sin(minf(v * 1.25, 1.0) * PI * 0.5), 1.3) * (0.35 + 0.65 * peak * big + 0.2 * peak) * ends
			st.set_uv(Vector2(u, h))
			st.add_vertex(Vector3(sin(a), 0, -cos(a)) * (R - 30.0 + 30.0 * v) + Vector3(0, -6.0 + h * 92.0, 0))
	for j in ROWS:
		for i in COLS:
			var k := j * (COLS + 1) + i
			for q in [k, k + COLS + 1, k + 1, k + 1, k + COLS + 1, k + COLS + 2]:
				st.add_index(q)
	st.generate_normals()
	range_mesh = MeshInstance3D.new()
	range_mesh.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/world/fx/range.gdshader")
	m.set_shader_parameter("rock_tex", load("res://assets/world/tex/rock.jpg"))
	m.render_priority = -127   # behind smoke and spray
	range_mesh.material_override = m
	range_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	range_mesh.extra_cull_margin = 100.0
	fr.add_child(range_mesh)


func _range(cam: Camera3D) -> void:
	range_mesh.visible = cam.far >= 690.0
	range_mesh.global_position = cam.get_global_transform_interpolated().origin
	var m: ShaderMaterial = range_mesh.material_override
	var e: float = fr._sun.light_energy
	m.set_shader_parameter("air", fr._env.fog_light_color)
	m.set_shader_parameter("sun_col", fr._sun.light_color)
	m.set_shader_parameter("to_sun", fr._sun.global_basis.z)
	m.set_shader_parameter("bright", clampf(e / 1.3, 0.16, 1.0))


## Low, warm sun in the morning that climbs until ten. Night and the story sunset keep their own light.
func _sun() -> void:
	var h: float = fr.game_minutes / 60.0
	var day: bool = fr._sun.light_energy >= 0.5
	var k := smoothstep(5.0, 10.0, h) if day and h < 10.0 else 1.0
	fr._sun.rotation_degrees.x = lerpf(-13.0, -38.0, k)
	if day and h < 10.0 and h > 4.5:
		fr._sun.light_color = Color(1.0, 0.68, 0.42).lerp(Color(1.0, 0.9, 0.75), k)
		_tint = true
	elif _tint and day:
		fr._sun.light_color = Color(1.0, 0.9, 0.75)
		_tint = false


func _reflect(cam: Camera3D, delta: float) -> void:
	probe.visible = Game.saver == 0
	_probe_t -= delta
	if not probe.visible or _probe_t > 0.0:
		return
	var at: Vector3 = fr.car.global_position if fr.driving and fr.car else fr.player.global_position
	if at.distance_to(cam.global_position) > 40.0:
		at = cam.global_position
	if at.distance_to(_probe_at) < 7.0:
		return
	_probe_at = at
	_probe_t = 0.45
	probe.global_position = at + Vector3(0, 2.4, 0)   # moving it makes the engine take the six pictures again


func _film(cam: Camera3D, delta: float) -> void:
	var now := cam.get_global_transform_interpolated()
	var jump := now.origin.distance_to(_old_cam.origin) > 12.0
	var proj := cam.get_camera_projection()
	var o := now.origin
	var rel := Transform3D(Basis(), -o)
	var vp := proj * Projection((rel * now).affine_inverse())
	var was := proj * Projection((rel * _old_cam).affine_inverse())
	var speed := now.origin.distance_to(_old_cam.origin) / delta
	# moving cars near the camera
	var seen := {}
	var movers: Array = []
	if Game.saver == 0:
		var near: Array = fr.get_tree().get_nodes_in_group("cars")
		if fr.driving and fr.car and not fr.car in near:
			near.append(fr.car)   # jet, helicopter, boat: not in the group, and were smeared like passing scenery
		for c in near:
			if not c is Node3D or not c.visible or (c.global_position.distance_squared_to(o) > 3600.0 and c != fr.car):
				continue
			var x: Transform3D = c.get_global_transform_interpolated()
			seen[c] = x
			if _old.has(c) and (x.origin.distance_to(_old[c].origin) / delta > 6.0 or (fr.driving and c == fr.car)):
				movers.append([o.distance_squared_to(x.origin), c, x, _old[c]])
	_old = seen
	movers.sort_custom(func(a, b): return a[0] < b[0] if (a[1] == fr.car) == (b[1] == fr.car) else a[1] == fr.car)   # his own first
	movers = movers.slice(0, 6)
	var goal := 0.0
	if Game.saver == 0:
		goal = smoothstep(BLUR_FROM - 3.0, BLUR_FROM + 9.0, speed)
		for m in movers:
			goal = maxf(goal, smoothstep(6.0, 18.0, m[2].origin.distance_to(m[3].origin) / delta))
	_blur = 0.0 if jump else move_toward(_blur, goal, delta * 1.5)
	blur_on = _blur > 0.01
	# sun shafts: 05:00-09:30, looking roughly at the sun
	var to_sun: Vector3 = fr._sun.global_basis.z
	var h: float = fr.game_minutes / 60.0
	var face := -now.basis.z.dot(to_sun)
	var want := 0.0
	if Game.saver == 0 and fr._sun.light_energy >= 0.5 and face > 0.15:
		want = smoothstep(4.8, 5.6, h) * (1.0 - smoothstep(8.6, 9.8, h)) * smoothstep(0.15, 0.75, face) * 0.6
	shafts = move_toward(shafts, want, delta)
	film.visible = blur_on or shafts > 0.005
	if film.visible:
		film.global_position = o
		mat.set_shader_parameter("origin", o)
		mat.set_shader_parameter("now_vp", vp)
		mat.set_shader_parameter("old_vp", was)
		mat.set_shader_parameter("blur", 0.75 * _blur * clampf(0.01667 / delta, 0.25, 3.0) if blur_on else 0.0)   # same smear at any frame rate
		var inv: Array = []
		var old: Array = []
		var half := PackedVector3Array()
		for m in movers:
			var s: Dictionary = m[1].get("spec") if m[1].get("spec") is Dictionary else {}
			var hh := float(s.get("hgt", 1.9)) * 0.5
			var up := Transform3D(Basis(), Vector3(0, hh, 0))
			inv.append(Projection((rel * m[2] * up).affine_inverse()))
			old.append(Projection(rel * m[3] * up))
			half.append(Vector3(float(s.get("wid", 2.0)) * 0.5 + 0.12, hh, float(s.get("len", 4.5)) * 0.5 + 0.12))
		while half.size() < 6:
			inv.append(Projection())
			old.append(Projection())
			half.append(Vector3.ZERO)
		mat.set_shader_parameter("cars", movers.size())
		mat.set_shader_parameter("car_inv", inv)
		mat.set_shader_parameter("car_old", old)
		mat.set_shader_parameter("car_half", half)
		var sp := proj * Projection(now.basis.inverse()) * Vector4(to_sun.x, to_sun.y, to_sun.z, 0.0)
		mat.set_shader_parameter("shafts", shafts if sp.w > 0.05 else 0.0)
		if sp.w > 0.05:
			mat.set_shader_parameter("sun_uv", Vector2(sp.x, -sp.y) / sp.w * 0.5 + Vector2(0.5, 0.5))
		mat.set_shader_parameter("shaft_col", fr._sun.light_color)
	_old_cam = now
