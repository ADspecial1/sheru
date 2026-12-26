extends Node3D
## Fight mode: Sheru vs a wave of troops for the current campaign stage.

const FighterScript := preload("res://scripts/fighter.gd")
const HudScript := preload("res://scripts/fight_hud.gd")

var stage_idx := 0
var stage: Dictionary
var player
var enemy
var enemy_i := 0
var cam: Camera3D
var hud
var phase := "intro"
var phase_t := 0.0
var shake := 0.0
var rage_phase_done := false
var rounds_needed := 1
var round_no := 0
var p_wins := 0
var e_wins := 0
var round_time := 60.0
var took_damage := false
var finisher_bonus := 0
var finishers := 0
var _orbit := 0.0
var bhai               # Vikrant while he is in the ring (chapter 2 assist)
var _bhai_used := false
var _launched := false
## PAISA BARSAAT punchlines: [Hindi voice clip, Hinglish subtitle] (tools/vo_paisa.py)
const PAISA_LINES := [["sheru_paisa", "Noton ki baarish dekh! Dab ja... crore crore ke neeche!"],
	["sheru_paisa2", "Le, gin le! Poori zindagi ginta rahega!"], ["sheru_paisa3", "Paisa bolta hai... aur aaj chilla raha hai!"],
	["sheru_paisa4", "Itna paisa tune sapne mein bhi nahi dekha hoga!"], ["sheru_paisa5", "Sher ka paisa, sher ki maar!"],
	["sheru_paisa6", "Noton mein dafan ho ja!"]]
var _bands: Node3D   # MoneyStorm bands on a TIED enemy
const ROUND_TIME := 60.0
var _cam_target := Vector3(0, 1.9, 9)


func _ready() -> void:
	Cloud.track("fights")
	stage_idx = clampi(Game.stage, 0, Campaign.STAGES.size() - 1)
	stage = Campaign.STAGES[stage_idx]
	Arena.build(self, stage["arena"])

	cam = Camera3D.new()
	cam.fov = 42
	cam.far = 200
	add_child(cam)
	cam.current = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame in _update_camera
	cam.position = Vector3(0, 2.2, 12)

	var st := Game.player_stats()
	player = _make_fighter("lion", Color(0.82, 0.58, 0.28), Color(0.08, 0.08, 0.1), Color(0.85, 0.1, 0.1), "")
	player.display_name = "SHERU"
	player.set_stats(st["hp"], st["dmg"], st["speed"], st["rage_gain"])
	if Game.weapon != "":
		var w: Dictionary = Game.WEAPONS[Game.weapon]
		player.weapon_dmg = w["dmg"]
		player.weapon_reach = w["reach"]
		Beast.arm(player.model, Game.weapon)
	player.position.x = -3.0
	player.reset_physics_interpolation()
	player.knocked_out.connect(_on_ko)
	player.hit_landed.connect(_on_hit)
	player.attack_started.connect(_on_attack)
	Audio.music("music_fight")

	var ui := CanvasLayer.new()
	add_child(ui)
	hud = Control.new()
	hud.set_script(HudScript)
	ui.add_child(hud)
	hud.pressed.connect(_on_pressed)
	hud.released.connect(_on_released)
	hud.stage_title = stage["title"]
	hud.is_boss = stage.get("boss", false)
	hud.troop_n = stage["enemies"].size()
	hud.p_level = Game.level()

	_spawn_enemy(0)


func _make_fighter(kind: String, fur: Color, suit: Color, accent: Color, model_kind: String):
	var f := Node3D.new()
	f.set_script(FighterScript)
	add_child(f)
	f.setup(kind, fur, suit, accent, model_kind)
	return f


func _spawn_enemy(i: int) -> void:
	enemy_i = i
	player.is_ai = false
	player.input_move = 0.0
	player.input_block = false
	var e: Dictionary = stage["enemies"][i]
	var kd: String = e["kind"]
	var colors: Dictionary = Campaign.KINDS[kd]
	var model_kind: String = e.get("base", kd)
	enemy = _make_fighter(kd, colors["fur"], colors["suit"], colors["accent"], model_kind)
	enemy.display_name = e["name"]
	enemy.set_stats(e["hp"], e["dmg"], e["speed"], 0.8)
	enemy.ai = e["ai"].duplicate()
	enemy.position.x = player.position.x + 8.0
	enemy.reset_physics_interpolation()
	enemy.facing = -1
	enemy.opponent = player
	player.opponent = enemy
	enemy.knocked_out.connect(_on_ko)
	enemy.hit_landed.connect(_on_hit)
	enemy.attack_started.connect(_on_attack)
	enemy.dazed.connect(_on_dazed)
	enemy.tied.connect(_on_tied)
	rounds_needed = 2 if stage.get("boss", false) else 1
	round_no = 0
	p_wins = 0
	e_wins = 0
	rage_phase_done = false
	hud.e_name = e["name"]
	hud.e_kind = kd
	hud.troop_i = i + 1
	hud.rounds_needed = rounds_needed
	_intro_len = 1.7
	var vs_voiced: bool = Game.get_meta("vs_voiced", false)
	Game.set_meta("vs_voiced", false)
	if not (i == 0 and vs_voiced):
		if stage.get("boss", false):
			Audio.announce("ann_boss")
		elif i > 0:
			Audio.announce("ann_next")
		var vo := _intro_voice(kd, model_kind)
		if kd == "hyena":
			Audio.sfx("hyena_laugh", -4.0)
		get_tree().create_timer(0.9).timeout.connect(func():
			var l := Audio.voice(vo)
			if stage.get("boss", false):
				_intro_len = maxf(_intro_len, 0.9 + l * 0.9))
	_start_round()


func _start_round() -> void:
	round_no += 1
	var last_enemy: bool = enemy_i == stage["enemies"].size() - 1
	if round_no > 1:
		player.reset_round(-2.4, 1)
		enemy.reset_round(2.4, -1)
		rage_phase_done = false
		_intro_len = 1.6
	enemy.can_be_finished = last_enemy and p_wins + 1 >= rounds_needed
	round_time = ROUND_TIME
	_launched = false
	hud.p_wins = p_wins
	hud.e_wins = e_wins
	hud.finisher_ready = false
	_bhai_used = false
	_set_phase("intro")
	var e: Dictionary = stage["enemies"][enemy_i]
	if rounds_needed > 1:
		var final_round := p_wins == rounds_needed - 1 and e_wins == rounds_needed - 1
		var label := "AAKHRI ROUND" if final_round else "ROUND %d" % round_no
		get_tree().create_timer(0.3 if round_no > 1 else 1.0).timeout.connect(func():
			Audio.announce("ann_round3" if final_round else "ann_round%d" % mini(round_no, 2)))
		hud.announce(label, e["name"] + ("  •  BOSS" if stage.get("boss", false) else ""), 1.6, UIKit.RED if final_round else UIKit.GOLD)
	else:
		hud.announce("TROOP %d" % (enemy_i + 1), e["name"], 1.6)


var _intro_len := 1.7


func _intro_voice(kd: String, model_kind: String) -> String:
	match kd:
		"karan":
			return "karan_intro"
		"tiger":
			return "vikrant_intro"
	return model_kind + "_intro"


func _on_attack(f, mv: String) -> void:
	match mv:
		"roar":
			Audio.sfx("roar" if f == player else "roar_small", 0.0, 0.03)
			if f == player:
				Audio.voice("sheru_roar")
				if phase == "fight":
					hud.announce("DAHAAD!", "", 0.8, Color(1, 0.5, 0.1))
					shake = 0.5
		"paisa":  # Sheru's PAISA BARSAAT: money storm, the enemy gets bound in cash (fighter TIED)
			Audio.sfx("roar", -4.0, 0.03)
			var pl: Array = PAISA_LINES[randi() % PAISA_LINES.size()]   # a different punchline each throw
			Audio.voice(pl[0])
			hud.announce("PAISA BARSAAT!", pl[1], 2.6, UIKit.GOLD, false)  # no band: keep the storm visible
			MoneyStorm.spawn(self, Vector3(enemy.position.x, 0.0, enemy.position.z))
			shake = 0.5
			if Game.debug_auto:
				print("[fight] paisa frame=%d" % Engine.get_frames_drawn())
		"kick", "upper", "hook", "knee", "side", "sweep", "round", "air_kick", "air_spin":
			Audio.sfx("whoosh_big", -3.0)
		_:
			Audio.sfx("whoosh", -6.0, 0.15)


func has_bhai() -> bool:
	return stage.get("chapter", 1) >= 2


## BHAI: once per round Vikrant leaps in behind the enemy, claw - claw - kick, and leaps out (owner 2026-12-24).
const BHAI_BEATS := [[0.32, "punch"], [0.62, "punch2"], [0.98, "kick"]]

func _bhai() -> void:
	if phase != "fight" or not has_bhai() or _bhai_used or bhai != null or enemy.hp <= 0.0:
		return
	_bhai_used = true
	var c: Dictionary = Campaign.KINDS["tiger"]
	bhai = _make_fighter("tiger", c["fur"], c["suit"], c["accent"], "tiger")
	bhai.cinematic = true     # no AI, no bounds, no pushing: the beats below do the hitting
	bhai.dmg_mult = 1.3
	var b = bhai
	var side: int = player.facing
	b.facing = -side   # lands behind the enemy: sandwiched between the brothers, and never hidden behind Sheru
	b._apply_facing(true)
	b.position = Vector3(enemy.position.x + side * 7.0, 2.6, 0.0)
	b.reset_physics_interpolation()
	Audio.sfx("whoosh_big", 0.0)
	Audio.voice("bhai_call")
	hud.announce("BHAI!", "VIKRANT IS HERE", 0.55, Color(1, 0.55, 0.15), false)
	shake = maxf(shake, 0.25)
	var tw: Tween = b.create_tween().set_parallel()
	tw.tween_property(b, "position:x", enemy.position.x + side * 1.5, 0.3)
	tw.tween_property(b, "position:y", 0.0, 0.3).set_ease(Tween.EASE_IN)
	for e in BHAI_BEATS:
		get_tree().create_timer(e[0]).timeout.connect(func():
			if not is_instance_valid(b) or not is_instance_valid(enemy) or phase != "fight":
				return
			b.position.x = enemy.position.x + side * 1.5
			b.force_attack(e[1])
			enemy.invuln = 0.0
			enemy.receive_hit(b, e[1]))
	get_tree().create_timer(1.55).timeout.connect(func():
		if not is_instance_valid(b):
			return
		Audio.sfx("whoosh", -2.0)
		b.facing = side
		var out: Tween = b.create_tween().set_parallel()
		out.tween_property(b, "position:x", b.position.x + side * 9.0, 0.45)
		out.tween_property(b, "position:y", 3.2, 0.45).set_ease(Tween.EASE_OUT)
		out.chain().tween_callback(func():
			b.queue_free()
			bhai = null))


func _set_phase(p: String) -> void:
	phase = p
	phase_t = 0.0
	if Game.debug_auto:
		print("[fight] %s  enemy=%d round=%d wins=%d-%d hp=%.0f/%.0f t=%.1f" % [p, enemy_i, round_no, p_wins, e_wins, player.hp, enemy.hp if is_instance_valid(enemy) else 0.0, round_time])


# ---------------------------------------------------------------- input

func _on_pressed(id: String) -> void:
	match id:
		"punch":
			if phase == "fight":
				player.punch()
		"kick":
			if phase == "fight":
				player.kick()
		"dodge":
			if phase == "fight":
				player.dodge()
		"jump":
			if phase == "fight":
				player.jump()
		"roar":
			if phase == "finish":
				_do_finisher()
			elif phase == "fight":
				player.special(FighterScript.DAHAAD_COST)
		"bhai":
			_bhai()
		"paisa":
			if phase == "fight":
				player.paisa()
		"pause":
			if phase == "fight" or phase == "intro":
				get_tree().paused = true
				hud.set_mode("paused")
		"resume":
			get_tree().paused = false
			hud.set_mode("fight")
		"menu":
			Game.goto("menu")
		"retry":
			Ads.fight_break()
			Game.goto("fight")
		"next":
			Ads.fight_break()
			if stage.get("chapter_end", false):   # Vikrant beaten: the truce scene, then chapter 2
				Game.set_meta("cut", "bhai")
				Game.goto("cutscene")
			else:
				Game.goto("interlude")
		"double":   # opt-in rewarded ad: double this win's money
			Ads.show_rewarded(func() -> void:
				Game.coins += hud.reward
				hud.reward *= 2
				hud.doubled = true
				Game.save_game()
				Audio.sfx("coin"))


func _on_released(_id: String) -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).physical_keycode:
		KEY_J: _on_pressed("punch")
		KEY_K: _on_pressed("kick")
		KEY_SPACE: _on_pressed("dodge")
		KEY_W, KEY_UP: _on_pressed("jump")
		KEY_U: _on_pressed("roar")
		KEY_I: _on_pressed("paisa")
		KEY_O: _on_pressed("bhai")
		KEY_ESCAPE: _on_pressed("pause")


# ---------------------------------------------------------------- events

func _on_hit(attacker, target, dmg: float, heavy: bool, blocked: bool) -> void:
	var pos: Vector3 = target.position + Vector3(-target.facing * 0.2, 1.55, 0.3)
	var sp := cam.unproject_position(pos)
	if blocked:
		Audio.sfx("block", -2.0)
		hud.damage_number(sp, "BLOCK", Color(0.5, 0.8, 1.0))
		_spark(pos, Color(0.5, 0.8, 1.0), 0.6)
		shake = maxf(shake, 0.06)
		return
	Audio.sfx("hit_heavy" if heavy else "hit_light", 0.0 if heavy else -2.0)
	if attacker == player or attacker == bhai:
		hud.combo_hit()
	else:
		hud.combo_break()
		took_damage = true
	if attacker == player and heavy and randf() < 0.45:
		Audio.voice(["sheru_le", "sheru_hat", "sheru_bas"][randi() % 3], false)
	var col := Color(1, 0.85, 0.3) if attacker == player else Color(1, 0.3, 0.25)
	hud.damage_number(sp, "%d" % int(round(dmg)), col)
	_spark(pos, Color(1, 0.8, 0.3) if not heavy else Color(1, 0.4, 0.1), 1.3 if heavy else 0.8)
	shake = maxf(shake, 0.28 if heavy else 0.12)
	if target.hp > 0.0:
		_hitstop(0.09 if heavy else 0.05)


func _on_ko(f) -> void:
	Engine.time_scale = 0.25
	get_tree().create_timer(0.9, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
	shake = 0.6
	Audio.sfx("ko", 0.0, 0.0)
	if not _launched:
		Audio.announce("ann_ko")
		hud.announce("K.O.", "", 1.6, UIKit.RED if f == player else UIKit.GOLD)
	_round_over(f)


func _round_over(loser) -> void:
	hud.finisher_ready = false
	hud.combo_break()
	player.input_move = 0.0
	player.input_block = false
	player.is_ai = false
	enemy.is_ai = false
	if loser == player:
		e_wins += 1
		enemy.state = FighterScript.S.WIN
		enemy.input_move = 0.0
		if e_wins >= rounds_needed:
			get_tree().create_timer(1.2).timeout.connect(func(): Audio.voice("sheru_lose"))
	else:
		p_wins += 1
	hud.p_wins = p_wins
	hud.e_wins = e_wins
	_set_phase("round_end")


func _on_dazed(_f) -> void:
	_set_phase("finish")
	player.input_move = 0.0
	player.input_block = false
	player.is_ai = false
	hud.combo_break()
	hud.finisher_ready = true
	hud.announce("KHATAM KARO!", "Press ROAR!", 2.0, UIKit.RED)
	Audio.announce("ann_khatam")
	Audio.sfx("roar_small", -4.0)
	shake = 0.3


## G21: one finisher per boss, from existing clips. beats = [real seconds, move]; the last beat + 0.25 launches.
## r = camera distance, spin = orbit speed, push = how far the boss flies. A dazed boss ignores the hits (visual only).
const FINISHERS := {
	"KARAN": {"name": "PAISE KI MAAR", "beats": [[0.0, "paisa"], [1.9, "upper"]], "r": 5.2, "spin": 0.5, "push": 14.0, "col": Color(0.4, 1.0, 0.45)},
	"VIKRANT": {"name": "KHOON KA FAISLA", "beats": [[0.0, "punch"], [0.5, "punch2"], [1.0, "punch"], [1.5, "upper"]], "r": 3.9, "spin": 0.8, "push": 18.0, "col": Color(1, 0.2, 0.12)},
	"BHAIRAV": {"name": "PAHAAD TOD", "beats": [[0.0, "kick"], [0.8, "kick"], [1.6, "roar"]], "r": 5.6, "spin": 0.35, "push": 9.0, "col": Color(1, 0.65, 0.2)},
	"SHAMSHER": {"name": "REGISTAN KI AANDHI", "beats": [[0.0, "punch"], [0.4, "kick"], [1.0, "punch2"], [1.4, "kick"]], "r": 4.6, "spin": 1.3, "push": 20.0, "col": Color(1, 0.8, 0.4)},
	"MEERA DEVI": {"name": "SINHASAN KA INSAAF", "beats": [[0.0, "roar"], [1.4, "roar"]], "r": 6.0, "spin": 0.3, "push": 5.0, "col": Color(1, 0.35, 0.75)},
}
const FINISHER_DEFAULT := {"name": "SHER KA FAISLA", "beats": [[0.0, "roar"]], "r": 5.2, "spin": 0.55, "push": 16.0, "col": Color(1, 0.45, 0.1)}
var _fin := FINISHER_DEFAULT
var _fin_beat := 0


func _do_finisher() -> void:
	if phase != "finish":
		return
	_set_phase("finisher")
	hud.finisher_ready = false
	hud.set_mode("cinematic")
	_orbit = 0.0
	player.rage = 0.0
	_fin = FINISHERS.get(enemy.display_name, FINISHER_DEFAULT)
	_fin_beat = 0
	if _fin["beats"][-1][1] != "roar":   # step into punching range
		var x: float = enemy.position.x - signf(enemy.position.x - player.position.x) * 1.45
		create_tween().set_ignore_time_scale(true).tween_property(player, "position:x", x, 0.2)
	Engine.time_scale = 0.55
	shake = 0.4


func _finisher_tick() -> void:
	var beats: Array = _fin["beats"]
	var pos: Vector3 = enemy.position + Vector3(0, 1.5, 0.3)
	if _fin_beat < beats.size() and phase_t >= beats[_fin_beat][0]:
		if _fin_beat > 0:   # the previous blow has landed
			_spark(pos, _fin["col"], 1.2)
			Audio.sfx("hit_light", 0.0, 0.1)
			shake = maxf(shake, 0.3)
			enemy.flash = 0.12
		player.force_attack(beats[_fin_beat][1])
		_fin_beat += 1
	var launch: float = beats[-1][0] + (1.25 if beats[-1][1] == "roar" else 0.35)
	if not _launched and phase_t > launch:
		_launched = true
		_spark(pos, _fin["col"], 2.2)
		_spark(pos + Vector3(0, 0.4, 0), Color(1, 0.85, 0.3), 1.6)
		Audio.sfx("hit_heavy", 2.0, 0.0)
		Audio.sfx("roar", 0.0, 0.0)
		shake = 0.9
		Engine.time_scale = 0.3
		enemy.finish_ko(_fin["push"], false)
		get_tree().create_timer(0.35, true, false, true).timeout.connect(func():
			Audio.announce("ann_faisla")
			hud.announce(_fin["name"], "FINISHER  +₹150", 2.2, UIKit.GOLD))
	if phase_t > launch + 2.15:
		Engine.time_scale = 1.0
		finisher_bonus += 150
		finishers += 1
		hud.set_mode("fight")
		Audio.sfx("ko", 0.0, 0.0)
		_round_over(enemy)


func _time_up() -> void:
	Audio.announce("ann_timeup")
	var pf: float = player.hp / player.max_hp
	var ef: float = enemy.hp / enemy.max_hp
	var loser = enemy if pf >= ef else player
	hud.announce("SAMAY KHATAM", ("SHERU" if loser == enemy else enemy.display_name) + " WAS AHEAD", 1.8, UIKit.RED)
	loser.finish_ko(3.0, false)
	shake = 0.3
	_round_over(loser)


func _hitstop(secs: float) -> void:
	Engine.time_scale = 0.05
	get_tree().create_timer(secs, true, false, true).timeout.connect(func():
		if Engine.time_scale < 0.2:
			Engine.time_scale = 1.0)


func _spark(pos: Vector3, col: Color, size: float) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 3.0
	for i in 6:
		var mi := MeshInstance3D.new()
		mi.mesh = Beast.box(Vector3(0.06, 0.06, 0.5) * size)
		mi.material_override = m
		mi.position = pos
		var dir := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-0.3, 0.3)).normalized()
		mi.look_at_from_position(pos, pos + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
		add_child(mi)
		var tw := create_tween().set_ignore_time_scale(true)
		tw.set_parallel(true)
		tw.tween_property(mi, "position", pos + dir * 0.9 * size, 0.18)
		tw.tween_property(mi, "scale", Vector3(0.2, 0.2, 0.2), 0.18)
		tw.chain().tween_callback(mi.queue_free)
	var ring := MeshInstance3D.new()
	ring.mesh = Beast.sphere(0.25 * size)
	ring.material_override = m
	ring.position = pos
	add_child(ring)
	var t2 := create_tween().set_ignore_time_scale(true)
	t2.tween_property(ring, "scale", Vector3.ONE * 2.2, 0.12)
	t2.tween_callback(ring.queue_free)


# ---------------------------------------------------------------- loop

func _on_tied(f) -> void:
	_bands = MoneyStorm.bind(f)
	if Game.debug_auto:
		print("[fight] tied frame=%d" % Engine.get_frames_drawn())
	Audio.sfx("hit_heavy", 2.0, 0.0)
	_hitstop(0.12)


func _process(delta: float) -> void:
	if _bands and (not is_instance_valid(_bands) or enemy.state != FighterScript.S.TIED):
		MoneyStorm.burst(_bands)   # freed (or KO'd): the bands fly off
		_bands = null
	var real_dt := delta / maxf(Engine.time_scale, 0.05)
	phase_t += real_dt

	match phase:
		"intro":
			# enemy walks in from the right
			if enemy.position.x - player.position.x > 3.2:
				enemy.input_move = -1.0
			else:
				enemy.input_move = 0.0
			if phase_t > _intro_len:
				_set_phase("fight")
				Audio.announce("ann_lado")
				hud.announce("LADO!", "", 0.8, Color(1, 0.4, 0.1))
				enemy.is_ai = true
				if Game.debug_auto:
					player.is_ai = true
					player.ai = {"aggr": 0.7, "block": 0.4, "react": 0.7, "combo": 0.5, "kick": 0.3, "dodge": 0.2}
		"fight":
			if not Game.debug_auto:
				player.input_move = hud.move
				player.input_block = hud.block_held
				var km := 0.0
				if Input.is_physical_key_pressed(KEY_A): km -= 1.0
				if Input.is_physical_key_pressed(KEY_D): km += 1.0
				if km != 0.0:
					player.input_move = km
				if Input.is_physical_key_pressed(KEY_L):
					player.input_block = true
			_check_rage_phase()
			if Game.debug_auto and phase_t > 2.5:
				_bhai()
			if "--demo=finisher" in Game.args() and phase_t > 0.2:   # G21 check: straight to this stage's finisher
				p_wins = rounds_needed - 1
				enemy.can_be_finished = true
				enemy.invuln = 0.0
				enemy.state = FighterScript.S.IDLE
				enemy.hp = 1.0
				enemy.receive_hit(player, "upper")
			round_time -= delta
			if round_time <= 0.0:
				round_time = 0.0
				_time_up()
		"finish":
			if Game.debug_auto and phase_t > 0.8:
				_do_finisher()
			elif phase_t > 4.0:
				hud.finisher_ready = false
				enemy.finish_ko(6.0)
		"finisher":
			_finisher_tick()
		"round_end":
			if phase_t > 3.0:
				if p_wins >= rounds_needed:
					if enemy_i + 1 < stage["enemies"].size():
						enemy.queue_free()
						player.hp = minf(player.max_hp, player.hp + player.max_hp * 0.3)
						hud.announce("+30% HEALTH", "", 1.0, Color(0.4, 1, 0.45))
						_spawn_enemy(enemy_i + 1)
					else:
						_win()
				elif e_wins >= rounds_needed:
					_set_phase("done")
					hud.set_mode("defeat")
					Audio.announce("ann_lose")
				else:
					_start_round()

	return_hud()
	_update_camera(real_dt)


func return_hud() -> void:
	hud.p_hp = player.hp / player.max_hp
	hud.p_rage = player.rage
	hud.bhai = -1 if not has_bhai() else (0 if _bhai_used else 1)
	hud.e_hp = enemy.hp / enemy.max_hp if is_instance_valid(enemy) else 0.0
	hud.e_rage = enemy.rage if is_instance_valid(enemy) else 0.0
	hud.timer = int(ceil(round_time))


func _check_rage_phase() -> void:
	var e: Dictionary = stage["enemies"][enemy_i]
	if e.get("rage_phase", false) and not rage_phase_done and enemy.hp < enemy.max_hp * 0.5:
		rage_phase_done = true
		var rt: Array = e.get("rage_text", ["VIKRANT KA GUSSA", "\"The crown is mine alone, Sheru!\""])
		hud.announce(rt[0], rt[1], 2.2, UIKit.RED)
		enemy.speed *= 1.25
		enemy.dmg_mult *= 1.15
		enemy.ai["aggr"] = minf(0.95, enemy.ai["aggr"] + 0.2)
		enemy.rage = 1.0
		shake = 0.4
		Audio.voice("vikrant_rage" if e["kind"] == "tiger" else "turf_boss")
		Audio.sfx("roar_small")


func _win() -> void:
	_set_phase("done")
	player.state = FighterScript.S.WIN
	var reward: int = stage["reward"]
	var lines: Array = []
	if finisher_bonus > 0:
		lines.append("SHER KA FAISLA x%d   +₹%d" % [finishers, finisher_bonus])
		reward += finisher_bonus
	if not took_damage:
		lines.append("BEDAAG JEET   +₹200")
		reward += 200
	Game.coins += reward
	if Game.stage <= stage_idx:
		Game.stage = stage_idx + 1
	Game.save_game()
	hud.reward = reward
	hud.bonus_lines = lines
	if not took_damage:
		var l := Audio.announce("ann_bedaag")
		hud.announce("BEDAAG JEET", "Ek kharoch bhi nahi!", 1.6)
		get_tree().create_timer(l + 0.2).timeout.connect(func(): Audio.announce("ann_sheru_jeeta"))
	else:
		Audio.announce("ann_sheru_jeeta")
	get_tree().create_timer(2.2).timeout.connect(func(): Audio.voice("sheru_win"))
	if stage.has("after"):   # the loser's last words carry the story to the next stage; then the result panel
		await get_tree().create_timer(2.6).timeout
		if not is_inside_tree():
			return
		var af: Array = stage["after"]
		hud.announce(af[0], af[1], 3.8, UIKit.GOLD)
		await get_tree().create_timer(3.8).timeout
		if not is_inside_tree():
			return
	hud.set_mode("final" if stage.get("final", false) else ("chapter_end" if stage.get("chapter_end", false) else "victory"))


func _update_camera(dt: float) -> void:
	var px: float = player.get_global_transform_interpolated().origin.x   # drawn position, not the last physics tick
	var ex: float = enemy.get_global_transform_interpolated().origin.x if is_instance_valid(enemy) else px
	var mid := (px + ex) / 2.0
	var gap := absf(px - ex)
	var dist := clampf(5.8 + gap * 0.6, 7.0, 11.5)
	if phase == "round_end" or phase == "finish":
		dist = 6.0
	if phase == "finisher" and is_instance_valid(enemy):
		_orbit += dt * _fin["spin"]
		var c := Vector3((px + ex) / 2.0, 1.2, 0)
		var a := -0.9 + _orbit
		var r: float = _fin["r"] - minf(_orbit, 1.0) * 1.2
		cam.position = cam.position.lerp(c + Vector3(sin(a) * r, 1.0 + _orbit * 0.25, cos(a) * r), minf(1.0, dt * 5.0))
		cam.look_at(c + Vector3(0, 0.3, 0))
	else:
		_cam_target = Vector3(mid, 1.75 + dist * 0.06, dist)
		cam.position = cam.position.lerp(_cam_target, minf(1.0, dt * 4.0))
		cam.look_at(Vector3(cam.position.x, 1.25, 0))
	if shake > 0.0:
		cam.h_offset = randf_range(-1, 1) * shake * 0.3
		cam.v_offset = randf_range(-1, 1) * shake * 0.3
		shake = maxf(0.0, shake - dt * 1.8)
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
