extends Node3D
## Opening cinematic: Bade Sarkar is killed, Vikrant watches, Sheru swears badla.

const FighterScript := preload("res://scripts/fighter.gd")
const S := preload("res://scripts/fighter.gd").S
const BALCONY := Vector3(-13.58, 8.56, -18.8)   # floor of the first-floor balcony left of the portico (niwas.glb at z -37, arena.gd)

var cam: Camera3D
var overlay: Control
var shots: Array = []
var shot_i := -1
var shot_t := 0.0
var cast := {}
var vikrant: Node3D
var shake := 0.0
var finished := false
var bhai := false   # the truce after the Vikrant fight (Game meta "cut" = "bhai", set by fight.gd); else the opening


func _ready() -> void:
	Arena.build(self, "mansion_night")
	cam = Camera3D.new()
	cam.fov = 45
	cam.far = 200
	add_child(cam)
	cam.current = true

	bhai = Game.get_meta("cut", "") == "bhai" or "--cut=bhai" in Game.args()
	Game.set_meta("cut", "")
	if bhai:
		_bhai_cast()
	else:
		_opening_cast()

	var ui := CanvasLayer.new()
	add_child(ui)
	overlay = Control.new()
	overlay.set_script(preload("res://scripts/cutscene_overlay.gd"))
	ui.add_child(overlay)
	overlay.skip_pressed.connect(_finish)

	if bhai:
		_bhai_shots()
	else:
		_build_shots()
	Audio.music("music_menu")
	_next_shot()


func _opening_cast() -> void:
	cast["rana"] = _fighter("old_lion", Color(0.8, 0.62, 0.38), Color(0.95, 0.92, 0.85), Color(1, 0.78, 0.25), -1.5, 1)
	cast["sheru"] = _fighter("lion", Color(0.82, 0.58, 0.28), Color(0.08, 0.08, 0.1), Color(0.85, 0.1, 0.1), 1.5, -1)
	var hy: Dictionary = Campaign.KINDS["hyena"]
	cast["h1"] = _fighter("hyena", hy["fur"], hy["suit"], hy["accent"], -13.0, 1)
	cast["h2"] = _fighter("hyena", hy["fur"], hy["suit"], hy["accent"], 13.0, -1)
	var rh: Dictionary = Campaign.KINDS["rhino"]
	cast["rhino"] = _fighter("rhino", rh["fur"], rh["suit"], rh["accent"], 15.0, -1)
	var ka: Dictionary = Campaign.KINDS["karan"]
	cast["karan"] = _fighter("karan", ka["fur"], ka["suit"], ka["accent"], -15.0, 1)

	vikrant = Beast.glb("tiger")
	if vikrant:
		Beast.anim(vikrant).play("stand")
	else:
		vikrant = Beast.build("tiger", Color(0.95, 0.5, 0.12), Color(0.92, 0.92, 0.95), Color(0.1, 0.1, 0.1))
	vikrant.position = BALCONY
	vikrant.rotation.y = PI
	add_child(vikrant)


func _bhai_cast() -> void:
	cast["sheru"] = _fighter("lion", Color(0.82, 0.58, 0.28), Color(0.08, 0.08, 0.1), Color(0.85, 0.1, 0.1), -1.3, 1)
	var ti: Dictionary = Campaign.KINDS["tiger"]
	cast["vik"] = _fighter("tiger", ti["fur"], ti["suit"], ti["accent"], 1.3, -1)
	cast["vik"].state = S.KNEEL
	var pa: Dictionary = Campaign.KINDS["panther"]
	cast["p1"] = _fighter("panther", pa["fur"], pa["suit"], pa["accent"], -14.0, 1)
	cast["p2"] = _fighter("panther", pa["fur"], pa["suit"], pa["accent"], 14.0, -1)
	vikrant = Beast.glb("meera")   # on the balcony, where Vikrant once stood
	if vikrant:
		Beast.anim(vikrant).play("stand")
		vikrant.position = BALCONY
		vikrant.rotation.y = PI
		add_child(vikrant)


## Truce: Vikrant names the real killer, Meera sends her panthers, the brothers fight back to back. Unlocks BHAI.
func _bhai_shots() -> void:
	_shot(3.0, Vector3(0, 6, 15), Vector3(0, 3.4, 9.5), Vector3(0, 1.4, 0), Vector3(0, 1.3, 0), "", "", func():
		overlay.card("SINGH MANSION", "THE FIGHT IS OVER", 3.0))
	_shot(3.6, Vector3(0.4, 1.9, 4.2), Vector3(0.0, 1.9, 3.7), Vector3(-1.3, 1.9, 0), Vector3(-1.3, 1.9, 0), "SHERU",
		"Get up, Vikrant. Papa's blood is on your hands.")
	_shot(4.8, Vector3(-0.2, 1.4, 3.8), Vector3(0.2, 1.3, 3.2), Vector3(1.3, 1.1, 0), Vector3(1.3, 1.1, 0), "VIKRANT",
		"I stood on that balcony and did nothing. That is my crime. But I never gave the order.")
	_shot(4.2, Vector3(0.6, 1.3, 3.0), Vector3(0.8, 1.3, 2.6), Vector3(1.3, 1.1, 0), Vector3(1.3, 1.1, 0), "VIKRANT",
		"It was Meera Devi. My own mother. She wanted Papa gone, and the two of us at war.")
	_shot(4.0, BALCONY + Vector3(-0.6, 1.5, 3.4), BALCONY + Vector3(-0.2, 1.7, 2.7), BALCONY + Vector3(0, 1.7, 0), BALCONY + Vector3(0, 1.7, 0), "MEERA DEVI",
		"Such foolish boys. My panthers will finish you both.", func():
			walk_to("p1", -4.2, 3.4, 1)
			walk_to("p2", 4.2, 3.4, -1))
	_shot(3.4, Vector3(0, 1.8, 6.4), Vector3(0, 1.7, 5.6), Vector3(0, 1.4, 0), Vector3(0, 1.4, 0), "SHERU",
		"Can you still fight... bhai?", func():
			cast["vik"].state = S.IDLE
			cast["vik"].facing = 1
			cast["sheru"].facing = -1)
	_shot(3.4, Vector3(0, 2.0, 8.4), Vector3(0, 1.8, 7.2), Vector3(0, 1.4, 0), Vector3(0, 1.4, 0), "VIKRANT",
		"For you? Until my last breath.", func():
			walk_to("p1", -2.9, 0.5, 1)
			walk_to("p2", 2.9, 0.5, -1)
			get_tree().create_timer(0.7).timeout.connect(func():
				cast["sheru"].force_attack("upper")
				cast["vik"].force_attack("kick")
				Audio.sfx("whoosh_big"))
			get_tree().create_timer(0.95).timeout.connect(func():
				_knock("p1", -1, 8.0)
				_knock("p2", 1, 8.0)
				Audio.sfx("hit_heavy")
				shake = 0.5))
	_shot(4.4, Vector3(-1.6, 1.7, 5.2), Vector3(-0.8, 1.7, 4.4), Vector3(0, 1.6, 0), Vector3(0, 1.6, 0), "VIKRANT",
		"Call me once in every round. I will come.", func():
			cast["sheru"].facing = 1
			cast["vik"].facing = -1)
	_shot(3.6, Vector3(0, 1.3, 5.4), Vector3(0, 1.6, 7.4), Vector3(0, 1.6, 0), Vector3(0, 1.8, 0), "", "", func():
		overlay.card("DO BHAI. EK KHOON.", "BHAI ATTACK UNLOCKED", 3.6)
		cast["sheru"].force_attack("roar")
		cast["vik"].force_attack("roar")
		Audio.sfx("roar", 2.0, 0.0)
		shake = 0.6)


func _fighter(kind: String, fur: Color, suit: Color, accent: Color, x: float, face: int):
	var f := Node3D.new()
	f.set_script(FighterScript)
	add_child(f)
	f.setup(kind, fur, suit, accent, "hyena" if kind == "karan" else kind)
	f.cinematic = true
	f.position.x = x
	f.facing = face
	f._apply_facing(true)
	return f


func walk_to(key: String, x: float, dur: float, face_after := 0) -> void:
	var f = cast[key]
	var dx: float = x - f.position.x
	f.facing = 1 if dx > 0 else -1
	f.speed = absf(dx) / dur
	f.input_move = signf(dx)
	get_tree().create_timer(dur).timeout.connect(func():
		f.input_move = 0.0
		f.position.x = x
		if face_after != 0:
			f.facing = face_after)


func _shot(d: float, cam_from: Vector3, cam_to: Vector3, look_from: Vector3, look_to: Vector3,
		who: String, line: String, act := Callable()) -> void:
	shots.append({"d": d, "cf": cam_from, "ct": cam_to, "lf": look_from, "lt": look_to, "who": who, "line": line, "act": act})


func _build_shots() -> void:
	var back := Vector3(0, 4, -8)
	_shot(3.2, Vector3(0, 9, 24), Vector3(0, 8, 21), back, back, "", "", func():
		overlay.card("RUDRAPUR", "2 AM", 3.2))
	_shot(4.6, Vector3(-9, 6, 17), Vector3(-3, 4.5, 12), back, Vector3(0, 3, -6), "NARRATOR",
		"Every great house has a story... some are built on money, some on blood.")
	_shot(4.6, Vector3(0, 1.9, 6.4), Vector3(0.3, 1.8, 5.4), Vector3(0, 1.6, 0), Vector3(0, 1.6, 0), "BADE SARKAR",
		"Sheru... this crown is not worn with strength alone, but with honour.")
	_shot(3.6, Vector3(3.6, 1.9, 3.9), Vector3(3.2, 1.9, 3.5), Vector3(1.5, 1.9, 0), Vector3(1.5, 1.9, 0), "SHERU",
		"You're here, Papa. What do I have to fear?")
	_shot(3.8, Vector3(0, 3.2, 13), Vector3(0, 2.8, 11.5), Vector3(0, 1.4, 0), Vector3(0, 1.4, 0), "KARAN",
		"Rana Singh... your time is up.", func():
			walk_to("h1", -4.4, 1.6, 1)
			walk_to("karan", -6.8, 2.0, 1)
			walk_to("h2", 4.4, 1.6, -1)
			walk_to("rhino", 6.8, 2.0, -1)
			cast["rana"].facing = -1
			cast["sheru"].facing = 1)
	_shot(3.6, Vector3(-1, 2.2, 8.5), Vector3(0, 2.0, 7.5), Vector3(0, 1.4, 0), Vector3(0, 1.4, 0), "BADE SARKAR",
		"You dare walk into Singh Mansion?", func():
			walk_to("h1", -2.9, 0.4, 1)
			walk_to("h2", 2.9, 0.4, -1)
			get_tree().create_timer(0.5).timeout.connect(func():
				cast["rana"].force_attack("punch")
				cast["sheru"].force_attack("kick"))
			get_tree().create_timer(0.75).timeout.connect(func():
				_knock("h1", -1, 6.0)
				_knock("h2", 1, 6.0)
				shake = 0.35))
	_shot(3.0, Vector3(3.5, 1.6, 6.8), Vector3(3.8, 1.5, 6.2), Vector3(2.2, 1.3, 0), Vector3(2.5, 1.3, 0), "SHERU",
		"Papa!! Behind you—", func():
			walk_to("rhino", 3.1, 0.6, -1)
			get_tree().create_timer(0.55).timeout.connect(func():
				cast["rhino"].force_attack("roar"))
			get_tree().create_timer(0.85).timeout.connect(func():
				_knock("sheru", -1, 5.0)
				shake = 0.5))
	_shot(3.6, BALCONY + Vector3(-0.8, -0.4, 6.1), BALCONY + Vector3(-0.8, -0.1, 5.1), BALCONY + Vector3(-0.2, 1.1, 0), BALCONY + Vector3(-0.2, 1.1, 0), "",
		"(From the balcony... someone was watching everything.)")
	_shot(3.6, Vector3(-3.0, 1.8, 5.6), Vector3(-2.6, 1.7, 4.9), Vector3(-2.2, 1.5, 0), Vector3(-2.0, 1.5, 0), "KARAN",
		"You forgot to watch your back, old man.", func():
			cast["karan"].position.x = -3.1
			cast["karan"].facing = 1
			cast["rana"].facing = 1
			get_tree().create_timer(0.7).timeout.connect(func(): cast["rana"].facing = -1)   # turns to the voice, falls away from Karan
			get_tree().create_timer(0.9).timeout.connect(func():
				cast["karan"].force_attack("upper"))
			get_tree().create_timer(1.1).timeout.connect(func():
				cast["rana"].state = S.KO
				cast["rana"].state_t = 0.0
				cast["rana"].vel_x = 0.0
				overlay.flash(Color(0.8, 0, 0), 0.6)
				shake = 0.6))
	_shot(5.2, Vector3(-0.2, 1.4, 4.5), Vector3(0.0, 1.3, 4.0), Vector3(0.2, 0.6, 0), Vector3(0.3, 0.6, 0), "BADE SARKAR",
		"Save... our home... my lion.", func():
			for k in ["h1", "h2", "rhino", "karan"]:
				walk_to(k, -16.0 if cast[k].position.x < 0 else 16.0, 1.5)
			cast["sheru"].position.x = 1.55
			cast["sheru"].facing = -1
			cast["sheru"]._apply_facing(true)
			cast["sheru"].state = S.KNEEL)
	_shot(3.2, BALCONY + Vector3(2.2, -2.6, 9.0), BALCONY + Vector3(1.9, -2.4, 8.2), BALCONY + Vector3(0, 1.0, 0), BALCONY + Vector3(0, 1.0, 0), "",
		"(Vikrant turned away... and vanished into the dark.)", func():
			cast["sheru"].state = S.IDLE
			var tw := create_tween()
			tw.tween_interval(1.2)
			tw.tween_property(vikrant, "rotation:y", 0.0, 0.8))
	_shot(3.0, Vector3(2.85, 1.6, 5.6), Vector3(2.45, 1.8, 4.2), Vector3(1.55, 1.8, 0), Vector3(1.55, 2.0, 0), "SHERU",
		"BADLAAAA!!!", func():
			cast["sheru"].facing = 1
			cast["sheru"].force_attack("roar")
			get_tree().create_timer(0.35).timeout.connect(func():
				overlay.flash(Color(1, 0.9, 0.6), 0.5)
				shake = 0.9))
	_shot(4.5, Vector3(2.45, 1.8, 4.2), Vector3(2.45, 1.8, 4.2), Vector3(1.55, 2.0, 0), Vector3(1.55, 2.0, 0), "", "", func():
		overlay.title_card(4.5))


func _knock(key: String, dir: int, force: float) -> void:
	var f = cast[key]
	f.state = S.DOWN
	f.state_t = 0.0
	f.vel_x = dir * force
	f.input_move = 0.0


const VO := {1: "cut_narr", 2: "cut_rana1", 3: "cut_sheru1", 4: "cut_karan1", 5: "cut_rana2",
	6: "cut_sheru2", 8: "cut_karan2", 9: "cut_rana3", 11: "cut_sheru3"}


const VO_BHAI := {1: "bhai_s1", 2: "bhai_v1", 3: "bhai_v2", 4: "bhai_m1", 5: "bhai_s2", 6: "bhai_v3", 7: "bhai_v4"}


func _next_shot() -> void:
	shot_i += 1
	shot_t = 0.0
	if shot_i >= shots.size():
		_finish()
		return
	var s: Dictionary = shots[shot_i]
	var vo: Dictionary = VO_BHAI if bhai else VO
	if vo.has(shot_i):
		var l := Audio.voice(vo[shot_i])
		s["d"] = maxf(s["d"], l + 0.6)
	match -1 if bhai else shot_i:   # sound beats of the opening
		5:
			get_tree().create_timer(0.75).timeout.connect(func(): Audio.sfx("hit_heavy"); Audio.sfx("hit_light"))
		6:
			get_tree().create_timer(0.55).timeout.connect(func(): Audio.sfx("roar_small"))
			get_tree().create_timer(0.85).timeout.connect(func(): Audio.sfx("hit_heavy"))
		8:
			get_tree().create_timer(1.05).timeout.connect(func(): Audio.sfx("hit_heavy"); Audio.sfx("ko", -4.0))
		11:
			get_tree().create_timer(0.3).timeout.connect(func(): Audio.sfx("roar", 2.0, 0.0))
		12:
			Audio.sfx("ko", -6.0, 0.0)
	overlay.subtitle(s["who"], s["line"])
	var speaker: String = {"BADE SARKAR": "rana", "SHERU": "sheru", "KARAN": "karan", "VIKRANT": "vik"}.get(s["who"], "")
	for k in cast:
		cast[k].talking = k == speaker
	var act: Callable = s["act"]
	if act.is_valid():
		act.call()


func _finish() -> void:
	if finished:
		return
	finished = true
	if not bhai:
		Game.intro_seen = true
	Game.save_game()
	Game.goto("interlude")


func _process(delta: float) -> void:
	if finished or shot_i < 0 or shot_i >= shots.size():
		return
	shot_t += delta
	var s: Dictionary = shots[shot_i]
	var k := smoothstep(0.0, 1.0, clampf(shot_t / s["d"], 0.0, 1.0))
	cam.position = (s["cf"] as Vector3).lerp(s["ct"], k)
	var look: Vector3 = (s["lf"] as Vector3).lerp(s["lt"], k)
	cam.look_at(look)
	if shake > 0.0:
		cam.h_offset = randf_range(-1, 1) * shake * 0.25
		cam.v_offset = randf_range(-1, 1) * shake * 0.25
		shake = maxf(0.0, shake - delta * 1.5)
	else:
		cam.h_offset = 0
		cam.v_offset = 0
	if shot_t >= s["d"]:
		_next_shot()
