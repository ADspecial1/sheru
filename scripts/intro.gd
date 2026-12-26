extends Node3D
## App-start intro (plays once per launch, tap to skip), MONSOON NIGHT look: a neon city in the rain whose towers erupt
## and pulse on every word of Sheru's rage line. TAARAN KARAN MAARAN = three claw cuts, TRILLION = a racing counter,
## GHOP GHOP DOLLAR = notes swirl round him and a giant $ lights up; then the cuts rip open onto the lobby painting.
## Words, cuts, counter and the rip are drawn by intro_fx.gd. The old gold version: art/ui_monsoon/intro_gold.gd.txt.
## Timeline is driven by the voice clips (intro_1..4), so re-recording the lines keeps everything in sync.

const LINES := [   # [voice clip, words shown on the screens/subtitle, one punch each]
	["intro_1", ["TADBAN TADBAN!", "TADAP TADAP KE MAARA!"]],
	["intro_2", ["LET KE MAARA!", "KHADE HOKE MAARA!", "LET KE MAARA!", "SAARE MAARA MUJHE!"]],
	["intro_3", ["TAARAN!", "KARAN!", "MAARAN!"]],
	["intro_4", ["TRILLION!", "BILLION!", "TRILLION!", "GHOP!", "GHOP!", "DOLLAR!"]],
]
const CAM := [   # [position, look-at] through the voice timeline (0..1)
	[Vector3(0, 230, 270), Vector3(0, 0, -120)],
	[Vector3(70, 95, 125), Vector3(0, 40, -90)],
	[Vector3(0, 20, 45), Vector3(0, 28, -130)],
	[Vector3(-12, 42, -70), Vector3(0, 12, -190)],
	[Vector3(0, 7, -205), Vector3(0, 3.5, -262)],
	[Vector3(0.6, 2.3, -256.0), Vector3(0, 3.1, -262)],
]
const CUTS := [   # TAARAN! KARAN! MAARAN!: one hard cut to Sheru per word [camera, look-at] (from his feet)
	[Vector3(0.9, 0.35, 3.2), Vector3(0, 1.35, 0)],
	[Vector3(-1.5, 1.7, 1.9), Vector3(0, 1.72, 0)],
	[Vector3(0.25, 1.75, 1.75), Vector3(0, 1.93, 0)],
]
const SHERU_AT := Vector3(0, 0.6, -262)
const AVENUE := 24.0
const GOLD := UIKit.GOLD
const CYAN := UIKit.CYAN
const PINK := Color(1.0, 0.18, 0.49)
const COUNT := [1000000000000, 1000000000, 1000000000000]   # TRILLION! BILLION! TRILLION!
const FONT := preload("res://assets/fonts/Teko.ttf")

var cam: Camera3D
var t := 0.0
var shake := 0.0
var towers: Array = []        # {mm, i, pos, size, rise_at, pulse_at, flavour}
var _mms: Array = []
var screens: Array = []       # [Label3D, panel MeshInstance3D, tower]
var punches: Array = []       # [time, text, line index, punch index] (filled as clips start)
var _line := -1
var _next_line_at := 0.9
var voice_end := 15.0         # estimate until the last clip starts, then exact
var _cars: MultiMesh
var _car_data: Array = []
var _beams: Array = []
var sheru: Node3D
var fx: Control                # intro_fx.gd
var flash: ColorRect
var _ring: MeshInstance3D      # neon shock ring, one per word
var _ring_t := 9.0
var _notes: MultiMesh          # money swirling round Sheru
var _dollar: Label3D
var _cut := -1                # CUTS index while a close-up is on
var _title_at := -1.0
var _done := false


func _ready() -> void:
	_env()
	_city()
	_avenue()
	_finale_set()
	_ui()
	cam = Camera3D.new()
	cam.fov = 62
	cam.far = 1600
	add_child(cam)
	cam.current = true
	Audio.music("music_fight", 0.3)
	# estimate the total from the clip lengths so the camera path is right from the first frame
	var total := 0.9
	for l in LINES:
		var s: AudioStream = load("res://assets/audio/vo/%s.ogg" % l[0]) if ResourceLoader.exists("res://assets/audio/vo/%s.ogg" % l[0]) else null
		total += (s.get_length() if s else 2.5) + 0.3
	voice_end = total


func _env() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.012, 0.02, 0.055)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.25, 0.36, 0.55)
	e.ambient_light_energy = 0.6
	e.fog_enabled = true
	e.fog_light_color = Color(0.05, 0.11, 0.24)
	e.fog_density = 0.0022
	e.glow_enabled = true
	e.glow_intensity = 1.1
	e.glow_bloom = 0.15
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.6, 0.55, 0.9)
	moon.light_energy = 0.5
	moon.rotation = Vector3(-0.9, 0.6, 0)
	add_child(moon)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400, 1400)
	ground.mesh = pm
	ground.position = Vector3(0, 0, -150)
	var wet := ShaderMaterial.new()
	wet.shader = preload("res://assets/shaders/intro_street.gdshader")
	ground.material_override = wet
	add_child(ground)


func _mat(col: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.6
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m


## Night tower: see intro_tower.gdshader. `lit` = room light, `accent` = corner fins and crown.
func _window_mat(lit: Color, accent: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/intro_tower.gdshader")
	m.set_shader_parameter("lit", lit)
	m.set_shader_parameter("accent", accent)
	return m


func _city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var flavours := [_window_mat(Color(0.35, 0.75, 1.0), CYAN), _window_mat(Color(1.0, 0.72, 0.42), PINK), _window_mat(Color(0.6, 0.6, 1.0), Color(0.45, 0.3, 1.0))]
	var lists := [[], [], []]
	var x := -312.0
	while x <= 312.0:
		var z := 96.0
		while z >= -440.0:
			var cross := int(round(z / 36.0)) % 3 == 0
			var plaza := absf(x) < 70.0 and z < -215.0 and z > -360.0
			if absf(x) > AVENUE + 4.0 and not cross and not plaza:
				var w := rng.randf_range(16.0, 26.0)
				var d := rng.randf_range(16.0, 26.0)
				var px := x
				if absf(x) < AVENUE + 40.0:   # front row: flush with the avenue
					px = signf(x) * (AVENUE + w / 2.0 + 1.0)
				var near := absf(px) < 80.0
				var h := rng.randf_range(80.0, 175.0) if near else rng.randf_range(30.0, 120.0)
				var f := rng.randi() % 3
				# erupt in waves: first the far skyline, then towards the camera path, a few per word
				var rise := 0.05 + clampf((-z + 120.0) / 560.0, 0.0, 1.0) * 0.7 + rng.randf() * 1.3 + (absf(px) / 312.0) * 0.6
				if absf(px) > 110.0:   # the skyline already stands: the first second is never an empty field
					rise = -2.0 + rng.randf()
				var tw := {"pos": Vector3(px, 0, z), "size": Vector3(w, h, d), "rise_at": rise, "pulse_at": -9.0, "f": f}
				lists[f].append(tw)
				towers.append(tw)
			z -= 36.0
		x += 36.0
	for f in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = BoxMesh.new()
		mm.instance_count = lists[f].size()
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = flavours[f]
		add_child(mi)
		_mms.append(mm)
		for i in lists[f].size():
			lists[f][i]["mm"] = mm
			lists[f][i]["i"] = i
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.001, 0.001, 0.001)), lists[f][i]["pos"]))
	# talking screens: the front-row towers along the avenue, angled towards the camera
	for tw in towers:
		var p: Vector3 = tw["pos"]
		if absf(p.x) > AVENUE + 16.0 or int(absf(p.z)) % 72 > 36 or p.z < -230.0:
			continue
		var side := signf(p.x)
		var yaw := -side * PI / 2.0 + side * 0.55
		var at := Vector3(side * (AVENUE - 6.2), 30.0 + float(screens.size() % 3) * 8.0, p.z)
		var panel := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(17, 7, 0.4)
		panel.mesh = bm
		panel.material_override = _mat(Color(0.02, 0.02, 0.03), 0.0)
		panel.position = at
		panel.rotation.y = yaw
		add_child(panel)
		var l := Label3D.new()
		l.font = FONT
		l.font_size = 100
		l.pixel_size = 0.03
		l.outline_size = 0
		l.modulate = CYAN
		l.text = "SHERU"
		l.position = at + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.25)
		l.rotation.y = yaw
		l.shaded = false
		l.width = 540
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		add_child(l)
		panel.visible = false
		l.visible = false
		screens.append([l, panel, tw])


func _avenue() -> void:
	# gold lane lines + light streams of traffic down the avenue
	for z in range(90, -240, -12):
		var dash := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.4, 0.05, 6)
		dash.mesh = bm
		dash.material_override = _mat(CYAN, 2.0)
		dash.position = Vector3(0, 0.03, z)
		add_child(dash)
	_cars = MultiMesh.new()
	_cars.transform_format = MultiMesh.TRANSFORM_3D
	_cars.use_colors = true
	var cm := BoxMesh.new()
	cm.size = Vector3(1.6, 0.5, 4.5)
	_cars.mesh = cm
	_cars.instance_count = 110
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 110:
		var lane := (i % 4) - 1.5
		var fly := i >= 70   # flying lanes beside the towers, clear of the camera path
		_car_data.append([signf(lane) * 15.0 if fly else lane * 4.5, rng.randf_range(-240.0, 90.0), (1.0 if lane < 0 else -1.0) * rng.randf_range(30.0, 55.0) * (1.6 if fly else 1.0), 15.0 + absf(lane) * 8.0 if fly else 0.4])
		_cars.set_instance_color(i, Color(0.35, 0.95, 1.0) if lane < 0 else Color(1.0, 0.16, 0.45))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _cars
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(3, 3, 3)
	mi.material_override = m
	add_child(mi)
	# searchlights sweeping the sky
	var bm2 := CylinderMesh.new()
	bm2.top_radius = 16.0
	bm2.bottom_radius = 0.8
	bm2.height = 420.0
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.albedo_color = Color(0.3, 0.8, 1.0, 0.07)
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for k in 6:
		var pivot := Node3D.new()
		pivot.position = Vector3([-140, -60, 60, 140, -220, 220][k], 0, [-360, -420, -420, -360, -250, -250][k])
		add_child(pivot)
		var b := MeshInstance3D.new()
		b.mesh = bm2
		b.material_override = beam_mat
		b.position = Vector3(0, 210, 0)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(b)
		_beams.append(pivot)


func _finale_set() -> void:
	# dark glass steps with neon edges, Taaj tower behind, Sheru
	for k in 3:
		for edge in [false, true]:
			var pod := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 1.7 + k * 0.75 + (0.03 if edge else 0.0)
			cy.bottom_radius = cy.top_radius
			cy.height = 0.03 if edge else 0.2
			cy.radial_segments = 48
			pod.mesh = cy
			var pm := _mat((CYAN if k % 2 == 0 else PINK) if edge else Color(0.02, 0.03, 0.06), 2.0 if edge else 0.0)
			pm.roughness = 0.15
			pm.metallic = 0.3
			pod.material_override = pm
			pod.position = SHERU_AT - Vector3(0, 0.1 + k * 0.2 + (-0.06 if edge else 0.0), 0)
			add_child(pod)
	var taaj := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3.ONE
	taaj.mesh = tb
	taaj.scale = Vector3(46, 300, 46)   # the tower shader reads the size from the scale
	taaj.material_override = _window_mat(Color(0.5, 0.8, 1.0), PINK)
	taaj.position = Vector3(0, 150, -400)
	add_child(taaj)
	var crown := MeshInstance3D.new()
	var cn := CylinderMesh.new()
	cn.top_radius = 0.0
	cn.bottom_radius = 26.0
	cn.height = 60.0
	cn.radial_segments = 8
	crown.mesh = cn
	crown.material_override = _mat(GOLD, 3.0)
	crown.position = Vector3(0, 330, -400)
	add_child(crown)
	var l := Label3D.new()
	l.font = FONT
	l.text = "TAAJ"
	l.font_size = 400
	l.pixel_size = 0.12
	l.modulate = PINK
	l.shaded = false
	l.position = Vector3(0, 250, -376.5)
	add_child(l)
	sheru = Beast.glb("lion")
	if sheru == null:
		sheru = Beast.build("lion", Color(0.95, 0.94, 0.9), Color(0.96, 0.96, 0.96), GOLD)
	sheru.position = SHERU_AT
	sheru.rotation.y = PI
	add_child(sheru)
	if Beast.anim(sheru):
		Beast.anim(sheru).play("stand")
	var key := OmniLight3D.new()
	key.light_color = Color(1.0, 0.9, 0.8)
	key.light_energy = 2.6
	key.omni_range = 14.0
	key.position = SHERU_AT + Vector3(1.5, 3.5, 5.0)
	add_child(key)
	var rim := OmniLight3D.new()
	rim.light_color = PINK
	rim.light_energy = 4.0
	rim.omni_range = 10.0
	rim.position = SHERU_AT + Vector3(-2.0, 3.0, -3.0)
	add_child(rim)
	var rim2: OmniLight3D = rim.duplicate()
	rim2.light_color = CYAN
	rim2.position = SHERU_AT + Vector3(2.6, 2.4, -2.2)
	add_child(rim2)
	_money_set()


## GHOP GHOP DOLLAR: glowing notes in a whirl round Sheru and a giant neon $ behind him, hidden until their word.
func _money_set() -> void:
	_notes = MultiMesh.new()
	_notes.transform_format = MultiMesh.TRANSFORM_3D
	_notes.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3(0.34, 0.012, 0.16)
	_notes.mesh = bm
	_notes.instance_count = 270
	_notes.visible_instance_count = 0
	for i in 270:
		_notes.set_instance_color(i, [Color(0.1, 0.9, 0.42), Color(0.08, 0.7, 0.85), Color(1.0, 0.55, 0.1)][i % 3])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _notes
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.62, 0.62, 0.62)
	mi.material_override = m
	mi.custom_aabb = AABB(SHERU_AT - Vector3(8, 1, 8), Vector3(16, 10, 16))
	add_child(mi)
	_dollar = Label3D.new()
	_dollar.font = UIKit.bold()
	_dollar.text = "$"
	_dollar.font_size = 400
	_dollar.pixel_size = 0.024
	_dollar.outline_size = 26
	_dollar.outline_modulate = PINK
	_dollar.modulate = GOLD
	_dollar.shaded = false
	_dollar.position = SHERU_AT + Vector3(0, 3.4, -7.0)
	_dollar.visible = false
	add_child(_dollar)
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.96
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 6
	_ring.mesh = tm
	_ring.material_override = _mat(CYAN, 4.0)
	_ring.visible = false
	add_child(_ring)


func _animate_money(delta: float) -> void:
	_ring_t += delta
	_ring.visible = _ring_t < 0.7
	if _ring.visible:
		var k := 2.0 + _ring_t * (12.0 if _cut >= 0 or _line == 3 else 130.0)
		_ring.scale = Vector3(k, k * 0.4, k)
	for i in _notes.visible_instance_count:
		var u := fposmod(i * 0.6180339 + t * 0.16, 1.0)   # climbs while it turns
		var a := i * 2.399 + t * (2.6 - u)
		var rad := 2.0 + u * 3.2 + float(i % 5) * 0.25
		_notes.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(t * 3.0 + i, a, t * 2.0 + i * 0.7)), SHERU_AT + Vector3(cos(a) * rad, -0.2 + u * 6.0, sin(a) * rad)))
	if _dollar.visible:
		_dollar.rotation.y = sin(t * 1.8) * 0.5
		_dollar.scale = _dollar.scale.lerp(Vector3.ONE, minf(delta * 9.0, 1.0))


func _ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	flash = ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1, 1, 1, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(flash)
	fx = Control.new()
	fx.set_script(preload("res://scripts/intro_fx.gd"))
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(fx)


func _unhandled_input(e: InputEvent) -> void:
	if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	Audio._dialog.stop()
	Game.goto("menu")


func _process(delta: float) -> void:
	t += delta
	_voice_track()
	_animate_towers()
	_animate_traffic(delta)
	_animate_money(delta)
	for k in _beams.size():
		_beams[k].rotation = Vector3(sin(t * 0.7 + k) * 0.35, 0, cos(t * 0.5 + k * 1.7) * 0.3)
	_camera(delta)
	_overlay(delta)
	if _title_at > 0.0 and t > _title_at + 3.6:
		_finish()


## Starts the next clip when the last one ends; splits it into punches timed by word length.
func _voice_track() -> void:
	if _line + 1 < LINES.size() and t >= _next_line_at:
		_line += 1
		var len := Audio.voice(LINES[_line][0])
		if len <= 0.0:
			len = 2.0
		var words: Array = LINES[_line][1]
		var chars := 0
		for w: String in words:
			chars += w.length()
		var at := t
		for k in words.size():
			punches.append([at, words[k], _line, k])
			at += len * float(words[k].length()) / float(chars)
		_next_line_at = t + len + 0.3
		if _line == LINES.size() - 1:
			voice_end = _next_line_at
	# fire due punches
	for p in punches:
		if p.size() == 4 and t >= p[0]:
			p.append(true)
			_punch(p[1], p[2], p[3])
	if _line == LINES.size() - 1 and _title_at < 0.0 and t >= voice_end:
		_title_at = t
		shake = 0.8
		fx.reveal = 0.0
		Audio.sfx("whoosh_big", 0.0, 0.0)
		get_tree().create_timer(0.62).timeout.connect(func() -> void: Audio.sfx("boom", 0.0, 0.0))   # the logo lands
		if Beast.anim(sheru):
			Beast.anim(sheru).play("roar")


func _punch(text: String, line_i: int, k: int) -> void:
	var col: Color = [CYAN, PINK, GOLD][(k + line_i) % 3]
	fx.punch(text, col)
	fx.count_to = COUNT[k] if line_i == 3 and k < COUNT.size() else 0
	shake = 0.55 if line_i < 2 else 0.8
	flash.color = Color(col, 0.16)
	_cut = k if line_i == 2 else -1
	if cam:
		cam.fov = 54.0   # zoom kick on every word, eased back in _camera
	_ring_t = 0.0
	_ring.position = SHERU_AT + Vector3(0, 0.1, 0) if line_i >= 2 else Vector3(0, 1.0, cam.global_position.z - 90.0)
	for s in screens:
		s[0].text = text
		s[0].modulate = col
	# the city answers: a wave of towers pulses (squash and stretch) on every word
	var cp := cam.global_position if cam else Vector3.ZERO
	for tw in towers:
		if (tw["pos"] as Vector3).distance_to(cp) < 260.0 and (int(tw["pos"].x + tw["pos"].z) / 36 + k) % 2 == 0:
			tw["pulse_at"] = t + absf(tw["pos"].x) / 400.0
	if line_i == 2:   # TAARAN! KARAN! MAARAN!: three claw cuts
		fx.slashes.append(0.0)
		Audio.sfx("hit_heavy", 0.0, 0.1)
	if line_i == 3 and k >= 3:   # GHOP! GHOP! DOLLAR!
		_notes.visible_instance_count = 90 * (k - 2)
		cam.fov = 46.0
		Audio.sfx("hit_heavy" if k < 5 else "boom", 0.0, 0.0)
		if k == 5:
			_dollar.visible = true
			_dollar.scale = Vector3.ONE * 2.2
	if line_i == 3:   # money
		var fwd := -cam.global_transform.basis.z
		MoneyStorm.spawn(self, cam.global_position + fwd * 9.0 + Vector3(0, 3.5, 0), false)
		MoneyStorm.spawn(self, cam.global_position + fwd * 14.0 + Vector3(randf_range(-4, 4), 5.0, 0), false)
		if Beast.anim(sheru):
			Beast.anim(sheru).play("paisa")
		if k >= 3:
			MoneyStorm.spawn(self, SHERU_AT + Vector3(0, 3.5, 2.5), false)


func _animate_towers() -> void:
	for tw in towers:
		var r: float = clampf((t - float(tw["rise_at"])) / 0.75, 0.0, 1.0)
		if r <= 0.0:
			continue
		var e := 1.0 + 2.70158 * pow(r - 1.0, 3) + 1.70158 * pow(r - 1.0, 2)   # ease-out-back: overshoot then settle
		var sz: Vector3 = tw["size"]
		var pt := t - float(tw["pulse_at"])
		var pulse := 0.0
		if pt > 0.0 and pt < 1.0:
			pulse = sin(pt * 18.0) * exp(-pt * 5.0) * 0.12
		var s := Vector3(sz.x * (1.0 - pulse * 0.5), sz.y * maxf(e, 0.001) * (1.0 + pulse), sz.z * (1.0 - pulse * 0.5))
		var mm: MultiMesh = tw["mm"]
		mm.set_instance_transform(tw["i"], Transform3D(Basis.from_scale(s), tw["pos"] + Vector3(0, s.y / 2.0, 0)))
	for s in screens:
		var on: bool = t > float(s[2]["rise_at"]) + 0.8
		# only while the whole board fits in the picture: never a cropped word at the edge
		if on and cam:
			var b: Transform3D = s[1].global_transform
			for cx in [-8.5, 8.5]:
				var q := b * Vector3(cx, 0, 0)
				var v := get_viewport().get_visible_rect().size
				on = on and not cam.is_position_behind(q) and Rect2(Vector2.ZERO, v).grow(-12).has_point(cam.unproject_position(q))
		s[0].visible = on
		s[1].visible = on


func _animate_traffic(delta: float) -> void:
	for i in _car_data.size():
		var c: Array = _car_data[i]
		c[1] += c[2] * delta
		if c[1] > 90.0:
			c[1] = -240.0
		elif c[1] < -240.0:
			c[1] = 90.0
		_cars.set_instance_transform(i, Transform3D(Basis(), Vector3(c[0], c[3], c[1])))


func _camera(delta: float) -> void:
	var u := clampf(t / maxf(voice_end, 1.0), 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65   # ease in/out, but keep moving
	var n := CAM.size() - 1
	var f := u * n
	var i := mini(int(f), n - 1)
	var s := f - i
	var p0: Array = CAM[maxi(i - 1, 0)]
	var p1: Array = CAM[i]
	var p2: Array = CAM[i + 1]
	var p3: Array = CAM[mini(i + 2, n)]
	var pos: Vector3 = (p1[0] as Vector3).cubic_interpolate(p2[0], p0[0], p3[0], s)
	var look: Vector3 = (p1[1] as Vector3).cubic_interpolate(p2[1], p0[1], p3[1], s)
	if _title_at > 0.0:   # slow push in on Sheru under the title
		pos = CAM[n][0] + Vector3(0, 0, -minf(t - _title_at, 3.5) * 0.25)
		look = CAM[n][1]
	elif _cut >= 0:
		pos = SHERU_AT + CUTS[_cut][0]
		look = SHERU_AT + CUTS[_cut][1]
	cam.fov = lerpf(cam.fov, 62.0, minf(delta * 5.0, 1.0))
	shake = maxf(shake - delta * 2.2, 0.0)
	var j := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * shake * (0.05 if _cut >= 0 else 0.9)
	cam.global_position = pos + j
	cam.look_at(look + j * 0.5)


func _overlay(delta: float) -> void:
	flash.color.a = maxf(flash.color.a - delta * 2.5, 0.0)
