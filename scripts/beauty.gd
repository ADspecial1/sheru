extends Node
## Beauty stills + cost of the graphics: `-- --screen=freeroam --rich --demo=beauty` with LOOK_SHOTS=<dir> (real window).
## LOOK=a,b,c takes only those. Every still prints its frame time (vsync off: --disable-vsync).

var fr
const SHOTS := {   # name: [camera, look at, minutes of the day (-1 = as is)]
	"trees_near": [Vector3(2060, 2.2, 1500), Vector3(2134, 6, 1540)],
	"tree_close": [Vector3(2122, 2.0, 1529), Vector3(2134, 5, 1540)],
	"leaves": [Vector3(1150, 2.0, 520), Vector3(1165, 5.0, 535)],
	"forest": [Vector3(4300, 3, -480), Vector3(4250, 6, -560)],
	"pines": [Vector3(20, 3, -1290), Vector3(-60, 14, -1420)],
	"woods_far": [Vector3(1000, 26, 330), Vector3(1300, 10, 700)],
	"palms": [Vector3(-30, 2.4, 60), Vector3(40, 3, 62)],
	"road": [Vector3(-34, 1.1, 60), Vector3(-20, 0, 62)],
	"wall": [Vector3(6, 1.7, 40), Vector3(12, 1.4, 47)],
	"car": [Vector3(-36.5, 1.3, 56), Vector3(-40, 0.6, 61)],
	"car_gold": [Vector3(-36.5, 1.3, 56), Vector3(-40, 0.6, 61)],
	"car_white": [Vector3(-36.5, 1.3, 56), Vector3(-40, 0.6, 61)],
	"north": [Vector3(0, 40, -900), Vector3(0, 42, -1000)],
	"slope": [Vector3(60, 14, -1560), Vector3(-20, 14, -1700)],
	"terrain": [Vector3(-600, 26, -700), Vector3(-640, 20, -760)],
	"sun_side": [Vector3(-43.5, 1.2, 66), Vector3(-40, 0.6, 61)],
	"drift": [Vector3(-39, 2.2, 50), Vector3(-42, 0.8, 61)],
	"blur": [Vector3(-34, 1.5, 53), Vector3(-34, 0.9, 61)],
	"morning": [Vector3(60, 2.0, -62), Vector3(39, 9, -32)],
	"morning_trees": [Vector3(1010, 2.0, 330), Vector3(989, 9, 360)],
	"swim": [Vector3(130, 2.4, 742), Vector3(130, -0.3, 750)],
	"ski": [Vector3(116, 4.0, 742), Vector3(130, -0.3, 752)],
	"wheel": [Vector3(-36.8, 1.0, 61), Vector3(-40, 0.5, 61)],
	"boat": [Vector3(130, 3.4, 742), Vector3(130, 0.4, 749)],
	"ski_near": [Vector3(130, 2.0, 745), Vector3(130, 0.4, 749)],
	"suv": [Vector3(-36.5, 1.3, 56), Vector3(-40, 0.6, 61)],
	"red": [Vector3(-36.5, 1.3, 56), Vector3(-40, 0.6, 61)],
	"limo": [Vector3(-36.5, 1.3, 56), Vector3(-40, 0.6, 61)],
	"v_shapua": [Vector3(2060, 2.2, 1500), Vector3(2134, 1.5, 1540)],
	"v_bhalu": [Vector3(4300, 2.2, -480), Vector3(4250, 2, -560)],
	"v_lane": [Vector3(4446, 2.4, -90), Vector3(4450, 1, -150)],
	"ui_map": [Vector3(350, 3, 2500), Vector3(360, 6, 2540)],
	"ui_garage": [Vector3(-25, 3, 20), Vector3(-25, 1, 9)],
	"cruise": [Vector3(450, 16, 2665), Vector3(380, 16, 2580)],
	"cruise_side": [Vector3(520, 12, 2560), Vector3(372, 16, 2550)],
	"terminal": [Vector3(300, 14, 2355), Vector3(345, 8, 2480)],
	"deck": [Vector3(379, 28, 2570), Vector3(369, 24.5, 2541)],
	"deck_pool": [Vector3(366, 28.5, 2548), Vector3(372, 24, 2585)],
	"masti": [Vector3(700, 22, 3560), Vector3(650, 2, 3420)],
	"masti_party": [Vector3(658, 5.0, 3300), Vector3(648, 2.5, 3283)],
	"khazana": [Vector3(-1230, 30, 3180), Vector3(-1280, 18, 3500)],
	"machhi": [Vector3(-290, 9, 4400), Vector3(-300, 3, 4480)],
	"jwala": [Vector3(1700, 45, 3860), Vector3(1760, 60, 4400)],
	"chattaan": [Vector3(2690, 18, 3120), Vector3(2705, 14, 3310)],
	"ride": [Vector3(300, 3, 2700), Vector3(300, 1, 2712)],
	"ride_boat": [Vector3(300, 3, 2700), Vector3(300, 1, 2712)],
	"haze": [Vector3(-35.6, 1.2, 60.2), Vector3(-39, 0.8, 61)],
	"haze_off": [Vector3(-35.6, 1.2, 60.2), Vector3(-39, 0.8, 61)],
	"grass": [Vector3(1010, 1.7, 720), Vector3(1030, 1.0, 745)],
	"grass2": [Vector3(-700, 2.0, 1200), Vector3(-730, 2.0, 1180)],
	"night": [Vector3(-34, 1.4, 60), Vector3(-20, 1, 62)],
	"rain": [Vector3(-34, 1.4, 60), Vector3(-20, 0.6, 62)],
	"gate": [Vector3(0, 3, 24), Vector3(0, 3, 0)],
	"hero": [Vector3(2.7, 1.25, 20.4), Vector3(-1.0, 4.3, 0)],
	"skid": [Vector3(-36.0, 0.9, 53.5), Vector3(-41, 1.0, 61)],
	"jet": [Vector3(0, 150, 0), Vector3(0, 160, -30)],
	"dubey": [Vector3(313.2, 1.1, 0.0), Vector3(330, 4.0, 0.0)],
	"hills": [Vector3(-600, 40, -700), Vector3(-1500, 60, -1200)],
}


var act := ""
var who: Node3D
var _t := 0.0


## The moving part of a still: a car sliding round, traffic passing, Sheru swimming, a jet ski circling.
func _act(id: String, _at: Vector3) -> void:
	if who and act in ["hero", "skid", "drift", "blur", "sun_side", "haze", "haze_off", "car", "car_gold", "car_white", "wheel", "suv", "red", "limo"]:
		who.queue_free()
	act = ""
	_t = 0.0
	fr.player.set_physics_process(id == "swim")
	if id in ["car", "car_gold", "car_white", "drift", "blur", "sun_side", "haze", "haze_off", "wheel", "suv", "red", "limo"]:
		who = CharacterBody3D.new()
		who.set_script(load("res://scripts/car.gd"))
		who.kind = {"haze": "sherx", "haze_off": "sherx", "car": "sherx", "sun_side": "sherx", "car_gold": "sonesher", "car_white": "supercar", "drift": "racer", "blur": "aagbaaz", "wheel": "sherx", "suv": "suv", "red": "redsport", "limo": "limo"}[id]
		fr.add_child(who)
		who.controls = fr.controls
		who.set_physics_process(false)
		who.global_position = Vector3(-40, 0.1, 61)
		who.rotation.y = PI / 2 if id.begins_with("haze") else 0.0 if id == "wheel" else 0.6
		act = id
	elif id == "swim":
		fr.player.visible = true
		fr.player.global_position = Vector3(130, -1.5, 751)
		act = id
	elif id.begins_with("hero"):   # the store's first picture: Sheru, a golden car, Singh Niwas
		who = CharacterBody3D.new()
		who.set_script(load("res://scripts/car.gd"))
		who.kind = "sonesher"
		fr.add_child(who)
		who.set_physics_process(false)
		who.global_position = Vector3(-2.3, 0.1, 14.6)
		who.rotation.y = PI - 0.7
		var c := get_viewport().get_camera_3d().global_position
		fr.player.visible = true
		fr.player.global_position = Vector3(1.75, 0.05, 17.4)
		fr.player.reset_physics_interpolation()
		var d: Vector3 = c - fr.player.global_position
		fr.player.model.rotation.y = atan2(-d.x, -d.z)
	elif id == "dubey":   # Dubey's own cars driven out under the sign, Sheru in the middle
		fr._ensure_showroom()
		_line_up.call_deferred()
		fr.player.visible = true
		fr.player.global_position = Vector3(318.2, 0.05, 0)
		fr.player.reset_physics_interpolation()
		fr.player.model.rotation.y = PI / 2 + 0.18
	elif id == "skid":
		who = CharacterBody3D.new()
		who.set_script(load("res://scripts/car.gd"))
		who.kind = OS.get_environment("LOOK_CAR") if OS.has_environment("LOOK_CAR") else "aagbaaz"
		fr.add_child(who)
		who.controls = fr.controls
		who.set_physics_process(false)
		act = "skid"
	elif id.begins_with("jet"):   # over the city, wheels up
		who = fr.cars.filter(func(c): return c.get("kind") == "jet")[0]
		who.set_physics_process(false)
		for g in [who._gear_nose, who._gear_main]:
			g.visible = false
		var t := Vector3(fr.TAAJ_BLOCK.x * fr.BLOCK, 0, fr.TAAJ_BLOCK.y * fr.BLOCK)
		who.global_transform = Transform3D(Basis.from_euler(Vector3(0.1, PI - 0.75, 0.28)), t + Vector3(-60, 105, 120))
		who.reset_physics_interpolation()
		get_viewport().get_camera_3d().look_at_from_position(who.global_position + Vector3(-4, 5, 19), who.global_position + Vector3(3, -1.5, 0))
	elif id == "ui_map":
		fr.controls.visible = true
		fr.controls.big_map = true
		fr.controls.map_zoom = 1.0
	elif id == "ui_garage":
		fr.controls.big_map = false
		fr.garage.open(0)
		fr.garage._select(OS.get_environment("LOOK_CAR") if OS.has_environment("LOOK_CAR") else "supercar")
		get_tree().create_timer(3.4).timeout.connect(fr.garage.close)
	elif id.begins_with("ride"):
		var k := "boat" if id == "ride_boat" else "jetski"
		fr._ride(fr.cars.filter(func(c): return c.get("kind") == k)[1], Transform3D(Basis(Vector3.UP, 0.7), Vector3(300, 0, 2712)))
		fr.player.visible = true
		act = id
	elif id in ["boat", "ski_near"]:
		who = fr.cars.filter(func(c): return c.get("kind") == ("boat" if id == "boat" else "jetski"))[0]
		who.set_physics_process(false)
		who.global_position = Vector3(130, 0, 749)
		who.rotation.y = 0.7
		who.reset_physics_interpolation()
	elif id == "ski":
		who = get_tree().get_nodes_in_group("boats")[0] if not get_tree().get_nodes_in_group("boats").is_empty() else fr.cars.filter(func(c): return c.get("kind") == "jetski")[0]
		who.set_physics_process(false)
		act = id


func _physics_process(delta: float) -> void:
	_t += delta
	if act.begins_with("haze"):
		who.boosting = act == "haze"
		who.nitro = 1.0
	elif act in ["drift", "skid"]:
		who._smoke.emitting = true
		var a := _t * 1.1
		who.global_position = Vector3(-42 + cos(a) * 6.0, 0.1, 61 + sin(a) * 4.0)
		who.rotation.y = -a - 0.6 if act == "drift" else 2.05
	elif act.begins_with("ride"):
		fr.controls.move = Vector2(0.25, -1.0)
	elif act == "wheel":
		for i in who._wheels.size():
			who._wheels[i].rotation.x -= 80.0 * delta
			who._discs[i].visible = true
			((who._discs[i].get_child(0) as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("turn", 1.3)
	elif act == "blur":
		who.global_position = Vector3(-34 + sin(_t * 9.0) * 1.6, 0.1, 61)
		who.rotation.y = -PI / 2
	elif act == "swim":
		fr.controls.move = Vector2(0.0, -0.8)
		var c := get_viewport().get_camera_3d()
		c.look_at_from_position(fr.player.global_position + Vector3(3.6, 3.4, 4.0), fr.player.global_position + Vector3(0, 1.2, 0))
	elif act == "ski":
		var a := _t * 1.5
		var p := Vector3(130 + cos(a) * 9.0, 0, 755 + sin(a) * 9.0)
		who.speed = 13.0
		who.active = true
		who.global_position = p
		who.rotation.y = -a - PI + 0.1
		who._physics_process(0.0001)
		who.global_position = Vector3(p.x, who.global_position.y, p.z)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _process(_d: float) -> void:
	if act == "skid":   # low and close, keeps pace with the slide
		var w: Vector3 = who.get_global_transform_interpolated().origin
		get_viewport().get_camera_3d().look_at_from_position(w + Vector3(-3.5, 0.9, 3.7), w + Vector3(0.5, 0.85, 0))
	if act.begins_with("ride") and fr.driving:   # every drawn frame, like camera_rig: in physics steps the blur saw a shaking camera
		var drawn: Transform3D = fr.car.get_global_transform_interpolated()   # like camera_rig: raw physics steps look like a shaking camera to the blur
		var c := drawn.origin
		var b := drawn.basis
		get_viewport().get_camera_3d().look_at_from_position(c + b * Vector3(3.6, 1.9, -3.4) * (1.0 if act == "ride" else 1.7), c + Vector3(0, 0.9, 0))


func _line_up() -> void:
	await get_tree().create_timer(2.5).timeout   # the hall fills up one car at a time
	var spots := {"hyper": [321.0, -3.0, 0.5], "rajav12": [321.0, 3.0, -0.5], "sherx": [324.0, -6.4, 0.6], "vajra": [324.0, 6.4, -0.6]}
	for c in fr.cars + fr.forsale:
		if spots.has(c.get("kind")) and c.global_position.distance_to(Vector3(358, 0, 0)) < 60.0:
			var q: Array = spots[c.kind]
			c.set_physics_process(false)
			c.visible = true
			c.global_transform = Transform3D(Basis(Vector3.UP, PI / 2 + q[2]), Vector3(q[0], 0.1, q[1]))
			c.reset_physics_interpolation()


func _run() -> void:
	await get_tree().create_timer(3.0).timeout
	var only := OS.get_environment("LOOK")
	var cam := Camera3D.new()
	cam.near = 0.25
	cam.far = 700.0
	cam.fov = 60.0
	add_child(cam)
	fr.player.set_physics_process(false)
	for id: String in SHOTS:
		if only != "" and not id in only.split(","):
			continue
		var at: Vector3 = SHOTS[id][0]
		var to: Vector3 = SHOTS[id][1]
		if id.begins_with("grass") or id == "morning_trees":   # eye height over the hills
			at.y += fr.terrain.lift(at.x, at.z)
			to.y += fr.terrain.lift(at.x, at.z)
		fr.player.global_position = at
		fr.player.reset_physics_interpolation()
		fr.rig.global_position = at
		cam.look_at_from_position(at, to)
		cam.current = true
		fr.controls.visible = false
		fr.controls.move = Vector2.ZERO
		fr.player.visible = id == "swim"
		if fr.driving:
			fr.car.active = false
			fr.driving = false
		for g in fr.guards:
			g["node"].visible = false
		fr.game_minutes = 6.6 * 60.0 if id.begins_with("morning") else 12.0 * 60.0
		fr._set_night(id == "night")
		if id == "rain":
			fr.weather._forced = "monsoon"
			fr.weather.state = "monsoon"
			fr.weather.k = 1.0
			fr.weather.wet = 1.0
		if OS.get_environment("LOOK_SAVER") != "":
			Game._saver(int(OS.get_environment("LOOK_SAVER")))
		_act(id, at)
		if OS.has_environment("LOOK_CLEAN"):   # no floating name tags on store pictures
			for l in fr.find_children("*", "Label3D", true, false):
				l.visible = l.billboard == BaseMaterial3D.BILLBOARD_DISABLED
		await get_tree().create_timer(5.0 if id == "dubey" else 2.6 if act != "" else 1.6).timeout
		var t0 := Time.get_ticks_usec()
		for k in 40:
			await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - t0) / 40000.0
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("LOOK_SHOTS"), id], 0.92)
		print("[look] %s %.1f ms, %d draws, %dk tris" % [id, ms, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	print("[look] done")
	get_tree().quit()
