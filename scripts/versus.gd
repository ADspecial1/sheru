extends Node3D
## VS screen between interlude and fight: Sheru vs this stage's enemies, burning VS emblem.

var ui: Control
var sheru: Node3D
var foes: Array = []
var cam: Camera3D
var _t := 0.0
var _len := 4.2
var _gone := false


func _ready() -> void:
	var stage: Dictionary = Campaign.STAGES[clampi(Game.stage, 0, Campaign.STAGES.size() - 1)]
	Arena.env(self, Color(0.01, 0.015, 0.045), Color(0.05, 0.08, 0.2), 0.3, Color(0.05, 0.07, 0.18), 0.04)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	floor_mi.mesh = pm
	floor_mi.material_override = Beast.mat(Color(0.03, 0.05, 0.1), 0.95)
	add_child(floor_mi)

	cam = Camera3D.new()
	cam.fov = 38
	add_child(cam)
	cam.position = Vector3(0, 1.6, 8.5)
	cam.look_at(Vector3(0, 1.3, 0))
	cam.current = true

	sheru = _model("lion", "lion", Color(0.82, 0.58, 0.28), Color(0.08, 0.08, 0.1), Color(0.85, 0.1, 0.1))
	sheru.position = Vector3(-2.3, 0, 0.6)
	sheru.rotation.y = PI + 0.55
	add_child(sheru)
	if Beast.anim(sheru):
		Beast.anim(sheru).play("idle")
	else:
		sheru.get_node("ArmL").rotation = Vector3(1.3, 0, 0.8)
		sheru.get_node("ArmR").rotation = Vector3(1.2, 0, -0.8)
	_light(Vector3(-2.3, 5, 3), Vector3(-2.3, 1, 0.6), Color(1, 0.9, 0.75), 3.8)   # clean look: white suit stays white, not a gold blob

	var enemies: Array = stage["enemies"]
	for i in enemies.size():
		var e: Dictionary = enemies[i]
		var kd: String = e["kind"]
		var colors: Dictionary = Campaign.KINDS[kd]
		var mk: String = e.get("base", kd)
		var m := _model(kd, mk, colors["fur"], colors["suit"], colors["accent"])
		# leader in front, the rest of the gang behind
		var lead := enemies.size() - 1 if stage.get("boss", false) else 0
		if i == lead:
			m.position = Vector3(2.3, 0, 0.6)
		else:
			var j := i - 1 if i > lead else i  # 0-based among the gang
			m.position = Vector3(2.3 + (1.3 if j % 2 == 0 else -0.5), 0, -0.9 - j * 0.5)
		m.rotation.y = PI - 0.55
		add_child(m)
		if Beast.anim(m):  # leader roars, the gang idles out of step
			Beast.anim(m).play("roar" if i == lead else "idle")
			Beast.anim(m).seek(0.0 if i == lead else 0.37 * i, true)
		foes.append(m)
	_light(Vector3(2.3, 5, 3), Vector3(2.3, 1, 0.6), Color(1, 0.72, 0.8), 5.0)
	var back := OmniLight3D.new()
	back.position = Vector3(0, 2.5, -4)
	back.light_color = Color(0.45, 0.6, 1.0)
	back.light_energy = 2.5
	back.omni_range = 9
	add_child(back)

	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_script(preload("res://scripts/versus_ui.gd"))
	layer.add_child(ui)
	var lead_e: Dictionary = enemies[enemies.size() - 1] if stage.get("boss", false) else enemies[0]
	ui.e_name = lead_e["name"]
	ui.e_kind = lead_e["kind"]
	ui.e_count = enemies.size()
	ui.is_boss = stage.get("boss", false)
	ui.stage_title = stage["title"]
	ui.taunt = stage.get("taunt", "")
	ui.p_level = Game.level()
	ui.tapped.connect(_go)

	Audio.stop_music(0.5)
	Audio.sfx("roar", -2.0, 0.0)
	Audio.sfx("hit_heavy", 0.0, 0.0)
	# taunt of the first enemy you'll face (fight.gd skips it when vs_voiced is set)
	var first: Dictionary = enemies[0]
	var vo := _intro_voice(first["kind"], first.get("base", first["kind"]))
	get_tree().create_timer(1.1).timeout.connect(func():
		var l := Audio.voice(vo)
		_len = maxf(_len, 1.4 + l + 0.8))
	Game.set_meta("vs_voiced", true)


func _model(kd: String, mk: String, fur: Color, suit: Color, accent: Color) -> Node3D:
	var m := Beast.glb(kd, mk)
	return m if m else Beast.build(mk, fur, suit, accent)


func _intro_voice(kd: String, mk: String) -> String:
	match kd:
		"karan":
			return "karan_intro"
		"tiger":
			return "vikrant_intro"
	return mk + "_intro"


func _light(pos: Vector3, at: Vector3, col: Color, e: float) -> void:
	var s := SpotLight3D.new()
	s.position = pos
	s.look_at_from_position(pos, at)
	s.light_color = col
	s.light_energy = e
	s.spot_angle = 24
	s.spot_range = 12
	add_child(s)


func _go() -> void:
	if _gone or _t < 1.2:
		return
	_gone = true
	Audio.sfx("click", 0.0, 0.0)
	Game.goto("fight")


func _process(delta: float) -> void:
	_t += delta
	# slow push-in
	cam.position.z = 8.5 - minf(_t, 4.0) * 0.25
	if not Beast.anim(sheru):
		sheru.get_node("Head").rotation.y = 0.25 + sin(_t * 0.8) * 0.08
		sheru.get_node("Tail").rotation.z = sin(_t * 1.4) * 0.5
	for f in foes:
		if Beast.anim(f):
			continue
		f.get_node("Tail").rotation.z = sin(_t * 1.7 + f.position.z) * 0.4
		f.position.y = absf(sin(_t * 2.2 + f.position.x)) * 0.03
	if _t > _len:
		_go()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		_go()
