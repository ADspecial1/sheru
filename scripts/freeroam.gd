extends Node3D
## v0.1 prototype: Royal Heights test block. Builds the whole world in code.

const PlayerScript := preload("res://scripts/player.gd")
const CarScript := preload("res://scripts/car.gd")
const RigScript := preload("res://scripts/camera_rig.gd")
const HudScript := preload("res://scripts/hud.gd")

const BLOCK := 40.0
const ROAR_COOLDOWN := 3.0
const ROAD_W := 11.0
const HALF_BLOCKS := 4          # city spans -4..4 blocks
const VIKRANT_POS := Vector3(-4, 0, 3.5)
const CASH_GOAL := 10000
const PALETTE := [
	Color(0.96, 0.62, 0.25),  # saffron
	Color(0.93, 0.55, 0.62),  # jaipur pink
	Color(0.45, 0.72, 0.86),  # sky blue
	Color(0.72, 0.84, 0.45),  # lime
	Color(0.95, 0.9, 0.76),   # cream
	Color(0.85, 0.82, 0.8),   # concrete
	Color(0.55, 0.45, 0.65),  # lavender
]

var player
var car
var rig
var controls
var money := 50000
var driving := false
var stage := 0
var cash_collected := 0
var game_minutes := 9.0 * 60.0
var roar_cd := 0.0
var air_time := 0.0
var _greeted := false
var vikrant_speech: Label3D
var rng := RandomNumberGenerator.new()
var pickups: Array[Area3D] = []


func _ready() -> void:
	rng.seed = 1947
	_build_environment()
	_build_ground_and_roads()
	_build_city()
	_build_mansion()
	_build_props()

	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.position = Vector3(0, 1, 22)
	add_child(player)

	car = CharacterBody3D.new()
	car.set_script(CarScript)
	car.position = Vector3(8, 0.5, 22)
	car.rotation.y = PI / 2
	add_child(car)

	controls = Control.new()
	controls.set_script(HudScript)
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(controls)
	controls.button_pressed.connect(_on_button)

	rig = Node3D.new()
	rig.set_script(RigScript)
	add_child(rig)
	rig.target = player
	rig.controls = controls
	rig.yaw = 0.0
	rig.exclude(player)
	rig.exclude(car)
	rig.global_position = player.global_position

	player.controls = controls
	player.rig = rig
	car.controls = controls

	_build_vikrant()
	for i in 18:
		_spawn_pickup()
	var rc := []
	for i in range(-HALF_BLOCKS - 1, HALF_BLOCKS + 1):
		rc.append(_road_coord(i))
	controls.road_coords = rc
	controls.road_w = ROAD_W
	controls.mansion_rect = Rect2(-15, -15, 30, 30)
	controls.map_npcs = [{"pos": VIKRANT_POS, "color": Color(1, 0.5, 0.1)}]
	_set_stage(0)
	Audio.music("music_menu")


# ---------------------------------------------------------------- world

func _build_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.35, 0.55, 0.85)
	sky_mat.sky_horizon_color = Color(0.95, 0.78, 0.6)
	sky_mat.ground_horizon_color = Color(0.9, 0.75, 0.6)
	sky_mat.sun_angle_max = 30.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.95, 0.8, 0.65)
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -35, 0)
	sun.light_color = Color(1.0, 0.9, 0.75)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)


func _static_box(pos: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO, rough := 0.85) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation = rot
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	sb.add_child(col)
	Beast.part(sb, Beast.box(size), color, Vector3.ZERO, Vector3.ONE, Vector3.ZERO, rough)
	add_child(sb)
	return sb


func _road_coord(i: int) -> float:
	# Roads run between blocks: at +-20, +-60, ...
	return BLOCK * 0.5 + BLOCK * i


func _build_ground_and_roads() -> void:
	var span := BLOCK * (HALF_BLOCKS * 2 + 2)
	_static_box(Vector3(0, -0.5, 0), Vector3(span, 1, span), Color(0.78, 0.7, 0.55))
	var road_col := Color(0.22, 0.22, 0.24)
	var line_col := Color(0.95, 0.9, 0.7)
	for i in range(-HALF_BLOCKS - 1, HALF_BLOCKS + 1):
		var c := _road_coord(i)
		Beast.part(self, Beast.box(Vector3(ROAD_W, 0.04, span)), road_col, Vector3(c, 0.02, 0))
		Beast.part(self, Beast.box(Vector3(span, 0.04, ROAD_W)), road_col, Vector3(0, 0.025, c))
		# centre lines
		Beast.part(self, Beast.box(Vector3(0.25, 0.05, span)), line_col, Vector3(c, 0.04, 0))
		Beast.part(self, Beast.box(Vector3(span, 0.05, 0.25)), line_col, Vector3(0, 0.045, c))


func _build_city() -> void:
	for bx in range(-HALF_BLOCKS, HALF_BLOCKS + 1):
		for bz in range(-HALF_BLOCKS, HALF_BLOCKS + 1):
			if bx == 0 and bz == 0:
				continue  # mansion block
			var center := Vector3(bx * BLOCK, 0, bz * BLOCK)
			var usable := BLOCK - ROAD_W - 3.0
			var n := rng.randi_range(1, 3)
			if n == 1:
				_building(center, Vector2(usable, usable))
			else:
				var w := usable / 2.0 - 1.0
				for q in 4:
					if rng.randf() < 0.75:
						var off := Vector3((q % 2) * 2 - 1, 0, (q / 2) * 2 - 1) * (w / 2.0 + 0.5)
						_building(center + off, Vector2(w, w))
					else:
						_chai_stall(center + Vector3((q % 2) * 2 - 1, 0, (q / 2) * 2 - 1) * (w / 2.0))


func _building(center: Vector3, footprint: Vector2) -> void:
	var h := rng.randf_range(6.0, 30.0)
	var color: Color = PALETTE[rng.randi() % PALETTE.size()]
	var fw := footprint.x * rng.randf_range(0.7, 1.0)
	var fd := footprint.y * rng.randf_range(0.7, 1.0)
	var sb := _static_box(center + Vector3(0, h / 2, 0), Vector3(fw, h, fd), color)
	# Window bands
	var floors := int(h / 3.2)
	for f in range(1, floors):
		Beast.part(sb, Beast.box(Vector3(fw + 0.06, 0.9, fd + 0.06)), Color(0.15, 0.2, 0.28), Vector3(0, -h / 2 + f * 3.2, 0), Vector3.ONE, Vector3.ZERO, 0.15, 0.4)
	# Roof water tank (very desi)
	if rng.randf() < 0.6:
		var tank := CylinderMesh.new()
		tank.top_radius = 0.8
		tank.bottom_radius = 0.8
		tank.height = 1.4
		Beast.part(sb, tank, Color(0.1, 0.1, 0.1), Vector3(fw * 0.25, h / 2 + 0.7, fd * 0.2))


func _chai_stall(pos: Vector3) -> void:
	_static_box(pos + Vector3(0, 1.1, 0), Vector3(3, 2.2, 2), Color(0.55, 0.3, 0.15))
	Beast.part(self, Beast.box(Vector3(3.6, 0.15, 2.8)), Color(0.9, 0.2, 0.2), pos + Vector3(0, 2.6, 0.3))
	var sign_lbl := Label3D.new()
	sign_lbl.text = "CHAI"
	sign_lbl.font_size = 96
	sign_lbl.modulate = Color(1, 0.85, 0.2)
	sign_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_lbl.position = pos + Vector3(0, 3.4, 0)
	add_child(sign_lbl)


func _build_mansion() -> void:
	var cream := Color(0.97, 0.94, 0.86)
	var gold := Color(1, 0.78, 0.25)
	# Compound wall with gate gap on +Z side
	var w := 30.0
	_static_box(Vector3(0, 1.2, -w / 2), Vector3(w, 2.4, 0.6), cream)
	_static_box(Vector3(-w / 2, 1.2, 0), Vector3(0.6, 2.4, w), cream)
	_static_box(Vector3(w / 2, 1.2, 0), Vector3(0.6, 2.4, w), cream)
	_static_box(Vector3(-9, 1.2, w / 2), Vector3(12, 2.4, 0.6), cream)
	_static_box(Vector3(9, 1.2, w / 2), Vector3(12, 2.4, 0.6), cream)
	for side in [-1, 1]:
		_static_box(Vector3(3 * side, 2.0, w / 2), Vector3(1, 4, 1), gold, Vector3.ZERO, 0.2)
	# Main house
	var house := _static_box(Vector3(0, 5, -5), Vector3(20, 10, 12), cream)
	Beast.part(house, Beast.box(Vector3(20.4, 0.5, 12.4)), gold, Vector3(0, 5.2, 0), Vector3.ONE, Vector3.ZERO, 0.2, 1.0)
	Beast.part(house, Beast.box(Vector3(20.2, 0.3, 12.2)), gold, Vector3(0, 0, 0), Vector3.ONE, Vector3.ZERO, 0.2, 1.0)
	# Dome
	var dome := Beast.sphere(3.5)
	Beast.part(house, dome, gold, Vector3(0, 5.5, 0), Vector3(1, 0.8, 1), Vector3.ZERO, 0.2, 1.0)
	# Pillars
	for i in 6:
		var x := -7.5 + i * 3.0
		_static_box(Vector3(x, 4, 2.2), Vector3(0.8, 8, 0.8), Color.WHITE)
	# Driveway
	Beast.part(self, Beast.box(Vector3(6, 0.05, 14)), Color(0.6, 0.55, 0.5), Vector3(0, 0.03, 9))
	# Name plate
	var plate := Label3D.new()
	plate.text = "SINGH NIWAS"
	plate.font_size = 180
	plate.outline_size = 24
	plate.modulate = gold
	plate.position = Vector3(0, 9, 1.2)
	add_child(plate)
	# Lawn trees
	for p in [Vector3(-10, 0, 8), Vector3(10, 0, 8), Vector3(-10, 0, -12), Vector3(10, 0, -12)]:
		_tree(p)


func _tree(pos: Vector3) -> void:
	_static_box(pos + Vector3(0, 1.5, 0), Vector3(0.5, 3, 0.5), Color(0.4, 0.25, 0.1))
	Beast.part(self, Beast.sphere(2.0), Color(0.2, 0.55, 0.2), pos + Vector3(0, 4, 0))


func _build_props() -> void:
	# Stunt ramps on roads
	var ramps := [Vector3(0, 0, -20 - 0), Vector3(60, 0, 20), Vector3(-60, 0, -60), Vector3(20, 0, 100)]
	for i in ramps.size():
		var p: Vector3 = ramps[i]
		var along_x := i % 2 == 0
		var rot := Vector3(0, PI / 2 if along_x else 0.0, 0.0)
		var r := _static_box(Vector3.ZERO, Vector3(6, 0.5, 9), Color(1, 0.75, 0.1), Vector3.ZERO, 0.4)
		r.rotation = rot
		r.rotate_object_local(Vector3.RIGHT, deg_to_rad(16))
		r.position = p + Vector3(40 if along_x else 0, 1.2, 0)
	# Crate pyramids (smashable chaos)
	for base in [Vector3(-20, 0, 32), Vector3(20, 0, -32), Vector3(-60, 0, 20)]:
		for row in 4:
			for c in 4 - row:
				_crate(base + Vector3(c * 1.25 - (4 - row) * 0.6, 0.6 + row * 1.2, 0))


func _crate(pos: Vector3) -> void:
	var rb := RigidBody3D.new()
	rb.position = pos
	rb.mass = 2.0
	rb.add_to_group("props")
	var col := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(1.1, 1.1, 1.1)
	col.shape = s
	rb.add_child(col)
	Beast.part(rb, Beast.box(s.size), Color(0.6, 0.4, 0.2), Vector3.ZERO)
	add_child(rb)


func _build_vikrant() -> void:
	var v := Beast.build("tiger", Color(0.95, 0.5, 0.12), Color(0.92, 0.92, 0.95), Color(0.1, 0.1, 0.1))
	v.position = Vector3(-4, 0, 3.5)
	v.rotation.y = PI  # face the gate
	add_child(v)
	var tag := Label3D.new()
	tag.text = "VIKRANT"
	tag.font_size = 64
	tag.outline_size = 12
	tag.modulate = Color(1, 0.55, 0.15)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = v.position + Vector3(0, 2.9, 0)
	add_child(tag)
	vikrant_speech = Label3D.new()
	vikrant_speech.text = ""
	vikrant_speech.font_size = 48
	vikrant_speech.outline_size = 10
	vikrant_speech.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	vikrant_speech.position = v.position + Vector3(0, 3.4, 0)
	add_child(vikrant_speech)


# ---------------------------------------------------------------- pickups

func _spawn_pickup() -> void:
	var a := Area3D.new()
	var col := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.4
	col.shape = s
	a.add_child(col)
	var coin := CylinderMesh.new()
	coin.top_radius = 0.55
	coin.bottom_radius = 0.55
	coin.height = 0.12
	Beast.part(a, coin, Color(1, 0.8, 0.2), Vector3.ZERO, Vector3.ONE, Vector3(PI / 2, 0, 0), 0.2, 1.0)
	add_child(a)
	_place_pickup(a)
	a.body_entered.connect(_on_pickup.bind(a))
	pickups.append(a)


func _place_pickup(a: Area3D) -> void:
	var i := rng.randi_range(-HALF_BLOCKS - 1, HALF_BLOCKS)
	var along := rng.randf_range(-BLOCK * HALF_BLOCKS, BLOCK * HALF_BLOCKS)
	if rng.randf() < 0.5:
		a.position = Vector3(_road_coord(i), 1.2, along)
	else:
		a.position = Vector3(along, 1.2, _road_coord(i))


func _on_pickup(body: Node3D, a: Area3D) -> void:
	if body != player and body != car:
		return
	var amt := rng.randi_range(5, 25) * 100
	money += amt
	cash_collected += amt
	controls.add_floater("+₹" + controls._fmt_inr(amt))
	Audio.sfx("coin", -3.0, 0.05)
	_place_pickup.call_deferred(a)


# ---------------------------------------------------------------- input

func _on_button(id: String) -> void:
	match id:
		"roar":
			if roar_cd <= 0.0:
				roar_cd = ROAR_COOLDOWN
				_roar()
		"jump":
			if not driving:
				player.jump()
		"punch":
			player.punch()
			Audio.sfx("whoosh", -6.0, 0.15)
		"car":
			if player.global_position.distance_to(car.global_position) < 4.5:
				_enter_car()
		"exit":
			_exit_car()
		"menu":
			Game.goto("menu")
		"pause":
			get_tree().paused = not get_tree().paused
			controls.paused = get_tree().paused


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_R: _on_button("roar")
			KEY_E: _on_button("exit" if driving else "car")
			KEY_F: _on_button("punch")
			KEY_ESCAPE: _on_button("pause")


func _enter_car() -> void:
	driving = true
	player.set_active(false)
	car.active = true
	rig.target = car
	rig.dist = 9.0
	rig.height = 2.2
	rig.follow_heading = true


func _exit_car() -> void:
	driving = false
	car.active = false
	var side: Vector3 = -car.global_transform.basis.x * 2.4
	player.global_position = car.global_position + side + Vector3.UP * 0.5
	player.set_active(true)
	rig.target = player
	rig.dist = 6.0
	rig.height = 1.7
	rig.follow_heading = false


func _roar() -> void:
	var origin: Vector3 = car.global_position if driving else player.global_position
	rig.shake = 0.35
	Audio.sfx("roar", 0.0, 0.05)
	# Shockwave ring
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.9
	t.outer_radius = 1.0
	ring.mesh = t
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.8, 0.3, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = m
	ring.position = origin + Vector3.UP
	add_child(ring)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * 14, 0.6)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.6)
	tw.chain().tween_callback(ring.queue_free)
	# Lion pose punch
	if not driving:
		var mdl: Node3D = player.model
		var pt := create_tween()
		pt.tween_property(mdl, "scale", Vector3.ONE * 1.25, 0.12)
		pt.tween_property(mdl, "scale", Vector3.ONE, 0.3)
	# Blast props
	for p in get_tree().get_nodes_in_group("props"):
		var rb := p as RigidBody3D
		var d := rb.global_position - origin
		if d.length() < 14.0:
			var push := d.normalized() * (14.0 - d.length()) * 2.2 + Vector3.UP * 6.0
			rb.apply_central_impulse(push * rb.mass)
	# Slow-mo
	Engine.time_scale = 0.35
	get_tree().create_timer(0.45, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
	# Vikrant reacts if near
	if origin.distance_to(VIKRANT_POS) < 15:
		_vikrant_say("Dahaad se taaj nahi milta, Sheru...")
		Audio.voice("vik_roar", false)


func _vikrant_say(text: String) -> void:
	vikrant_speech.text = text
	get_tree().create_timer(3.0).timeout.connect(func(): vikrant_speech.text = "")


# ---------------------------------------------------------------- mission

func _set_stage(n: int) -> void:
	stage = n
	match n:
		0:
			controls.show_mission("MISSION 1", "SHER KI WAPSI", "Sheher se ₹%s cash uthao" % controls._fmt_inr(CASH_GOAL))
		1:
			controls.notify("SHABASH, SHER!")
			Audio.announce("sheru_shabash")
			controls.show_mission("MISSION 1", "SHER KI WAPSI", "Apni laal gaadi mein baitho")
		2:
			controls.show_mission("MISSION 1", "SHER KI WAPSI", "Peeli ramp se stunt jump maaro")
		3:
			controls.notify("KYA STUNT HAI!")
			Audio.announce("sheru_stunt")
			controls.show_mission("MISSION 1", "SHER KI WAPSI", "Singh Niwas jao — Vikrant se milo")
		4:
			money += 25000
			controls.notify("MISSION PASSED  +₹25,000", 4.0)
			Audio.announce("ann_passed")
			controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", "Ghoomo, stunt maaro, paisa banao")
			_vikrant_say("Wapas aa gaya, Sheru? Ab sab kuch badlega.")
			Audio.voice("vik_back")


func _update_mission(delta: float) -> void:
	match stage:
		0:
			if controls._banner_t > 6.0:
				controls.mission_obj = "Cash: ₹%s / ₹%s" % [controls._fmt_inr(mini(cash_collected, CASH_GOAL)), controls._fmt_inr(CASH_GOAL)]
			if cash_collected >= CASH_GOAL:
				_set_stage(1)
		1:
			if driving:
				_set_stage(2)
		2:
			if driving and not car.is_on_floor():
				air_time += delta
				if air_time > 0.5:
					_set_stage(3)
			else:
				air_time = 0.0
		3:
			if player.global_position.distance_to(VIKRANT_POS) < 7 and not driving:
				_set_stage(4)
			elif driving and car.global_position.distance_to(VIKRANT_POS) < 12:
				controls.notify("Gaadi se utro", 0.5)


# ---------------------------------------------------------------- frame

func _process(delta: float) -> void:
	roar_cd = maxf(0.0, roar_cd - delta)
	game_minutes = fmod(game_minutes + delta * 2.0, 24.0 * 60.0)
	var hh := int(game_minutes / 60.0)
	var mm := int(game_minutes) % 60
	var h12 := hh % 12
	if h12 == 0:
		h12 = 12
	var hud = controls
	hud.clock_text = "%02d:%02d %s" % [h12, mm, "AM" if hh < 12 else "PM"]
	hud.money = money
	hud.health = player.health
	hud.stamina = player.stamina
	hud.driving = driving
	hud.near_car = not driving and player.global_position.distance_to(car.global_position) < 4.5
	hud.speed_kmh = absf(car.speed) * 3.6
	hud.roar_cd = roar_cd / ROAR_COOLDOWN
	Audio.engine(driving, clampf(absf(car.speed) / 32.0, 0.0, 1.0))
	hud.fps = Engine.get_frames_per_second()
	var focus: Node3D = car if driving else player
	hud.map_player = focus.global_position
	hud.map_facing = car.global_rotation.y if driving else player.model.global_rotation.y
	hud.map_cam_yaw = rig.yaw
	hud.map_car = car.global_position
	var coins := []
	for a in pickups:
		a.rotate_y(delta * 3.0)
		coins.append(a.global_position)
	hud.map_coins = coins
	_update_mission(delta)
	if not _greeted and stage < 3 and not driving and player.global_position.distance_to(VIKRANT_POS) < 7:
		_greeted = true
		_vikrant_say("Pehle shehar ghoom le, Sheru. Phir baat karenge.")
		Audio.voice("vik_greet")


func _exit_tree() -> void:
	Audio.engine(false)
