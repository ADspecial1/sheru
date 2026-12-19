extends Node
## Zara (original snow-leopard character, teen-safe): meet her at the Taaj Tower plaza, raise the DIL meter with
## compliments, gifts, stunts, PAISA UDAO and four rotating dates; she can ride along. Ignore her and she gets jealous.
## Saved in Game.zara {met, dil, dates, last (unix time of last attention)}.

const HOME := Vector3(80, 0, -63.5)          # Taaj Tower plaza, on the sidewalk
const GIFTS := [["FLOWERS", 20000], ["CHOCOLATE", 30000], ["GOLD BRACELET", 500000], ["TEDDY BEAR", 50000], ["PERFUME", 150000]]
const LEVELS := [[0, "FRIEND"], [25, "BEST FRIEND"], [50, "CRUSH"], [80, "SOULMATES"]]
const JEALOUS_AFTER := 1500.0                 # seconds of PLAYED time without attention (not wall clock: a reload must not fire it)
const PINK := Color(1, 0.45, 0.7)

var fr
var node: Node3D
var ap: AnimationPlayer
var following := false
var date := {}            # active date: {name, at: Vector3, need_car, voice}
var _tareef_cd := 0.0
var _gift_cd := 0.0
var _paisa_cd := 0.0
var _air := 0.0
var _jealous_t := 0.0
var _ignored := 0.0    # played seconds since she last got attention
var _dance_t := 0.0
var _hearts: CPUParticles3D


func setup(freeroam) -> void:
	fr = freeroam
	for k in ["met", "dil", "dates", "last"]:
		if not Game.zara.has(k):
			Game.zara[k] = false if k == "met" else 0
	node = Beast.glb("zara")
	node.scale = Vector3.ONE * 0.93   # petite
	node.position = HOME
	node.rotation.y = PI   # face the road
	var l := Label3D.new()
	l.text = "ZARA"
	l.font_size = 56
	l.outline_size = 12
	l.modulate = PINK
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.9
	node.add_child(l)
	fr.add_child(node)
	ap = Beast.anim(node)
	ap.play("idle_casual")
	_hearts = CPUParticles3D.new()   # pink hearts-ish puffs rising around her
	_hearts.emitting = false
	_hearts.one_shot = true
	_hearts.amount = 24
	_hearts.lifetime = 1.6
	_hearts.explosiveness = 0.8
	_hearts.position.y = 2.0
	_hearts.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_hearts.emission_sphere_radius = 0.6
	_hearts.direction = Vector3.UP
	_hearts.initial_velocity_min = 1.0
	_hearts.initial_velocity_max = 2.2
	_hearts.gravity = Vector3(0, 0.5, 0)
	var s := SphereMesh.new()
	s.radius = 0.09
	s.height = 0.14
	s.radial_segments = 8
	s.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = PINK
	s.material = m
	_hearts.mesh = s
	node.add_child(_hearts)
	if Game.zara["last"] == 0:
		Game.zara["last"] = Time.get_unix_time_from_system()


# ---------------------------------------------------------------- API (freeroam buttons)
func near() -> bool:
	return not fr.driving and node.visible and fr.player.global_position.distance_to(node.global_position) < 4.0


func level_name() -> String:
	var n: String = LEVELS[0][1]
	for l in LEVELS:
		if Game.zara["dil"] >= l[0]:
			n = l[1]
	return n


func dil(amount: int, why: String) -> void:
	var before := level_name()
	Game.zara["dil"] = clampi(Game.zara["dil"] + amount, 0, 100)
	if amount > 0:
		Game.zara["last"] = Time.get_unix_time_from_system()
		_ignored = 0.0
		_hearts.restart()
		fr.controls.hearts_t = 1.6
		fr.controls.add_floater("%s +%d LOVE" % [why, amount], PINK)
	else:
		fr.controls.add_floater("%s %d LOVE" % [why, amount], Color(0.7, 0.7, 0.8))
	if level_name() != before and amount > 0:
		fr.controls.notify("ZARA: %s!" % level_name(), 3.0)
		Cloud.track("zara_level")
	Game.save_game()


func button(id: String) -> void:
	match id:
		"zara_tareef":
			if _tareef_cd > 0.0:
				fr.controls.notify("Slow down... so many compliments at once? ;)", 1.5)
				return
			_tareef_cd = 20.0
			_say(["zara_t1", "zara_t2", "zara_t3"][randi() % 3])
			_face_sheru()
			dil(3, "COMPLIMENT")
		"zara_gift":
			var g: Array = GIFTS[(Game.zara["dates"] + int(Time.get_unix_time_from_system() / 60.0)) % GIFTS.size()]
			if _gift_cd > 0.0 or fr.money < g[1]:
				fr.controls.notify("Save the gift for later..." if _gift_cd > 0.0 else "PAISE KAM HAIN!", 1.5)
				return
			_gift_cd = 45.0
			fr.money -= g[1]
			_say("zara_gift")
			ap.play("wave", 0.2)
			dil(6 if g[1] < 100000 else 10, g[0])
			Cloud.track("zara_gifts")
		"zara_follow":
			following = not following
			_say("zara_follow" if following else "zara_bye")
			if not following and date.is_empty():
				_go_home()
		"zara_date":
			_start_date()


func hud_buttons() -> Dictionary:
	if not Game.zara["met"] or not near() or not date.is_empty():
		return {}
	return {"zara_tareef": "COMPLIMENT", "zara_gift": "GIFT", "zara_date": "DATE", "zara_follow": "GOODBYE" if following else "COME WITH ME"}


# ---------------------------------------------------------------- dates
func _start_date() -> void:
	var dates := [
		{"name": "LONG DRIVE", "at": fr.DOCKS_POS, "need_car": true, "voice": "zara_drive", "hint": "Drive Zara to the docks (sunset)"},
		{"name": "ROYAL DINNER", "at": Vector3(-26, 0, -33), "need_car": false, "voice": "zara_dinner", "hint": "Dinner in the Singh Mansion dining hall"},
		{"name": "POOL DANCE", "at": fr.palace.root.global_position + fr.palace.POOL + Vector3(0, 0, 8), "need_car": false, "voice": "zara_dance", "hint": "Dance at the pool party!"},
		{"name": "BEACH DATE", "at": Vector3(-60, 0, 505), "need_car": true, "voice": "zb_call", "hint": "Take Zara to the Sheru Beach cafe"},
		{"name": "CROWN TOWER NIGHTS", "at": HOME + Vector3(0, 0, 3), "need_car": false, "voice": "zara_taaj", "hint": "See the Crown Tower lights at night", "night": true},
	]
	date = dates[Game.zara["dates"] % dates.size()]
	following = true
	_say(date["voice"])
	if date.get("night", false):
		fr._set_night(true)
		fr.game_minutes = 21.0 * 60.0
	fr.controls.show_mission("DATE WITH ZARA", date["name"], date["hint"])
	fr.controls.waypoint = date["at"]
	fr.controls.has_wp = true
	fr._set_waypoint()
	Cloud.track("zara_dates")


func _end_date() -> void:
	var d := date
	date = {}
	fr.controls.has_wp = false
	if fr._wp_beam:
		fr._wp_beam.visible = false
	Game.zara["dates"] += 1
	_dance_t = 0.0
	fr.player.emote = ""
	_face_sheru()
	ap.play("wave", 0.2)
	get_tree().create_timer(1.2).timeout.connect(func(): _say("zara_date_end"))
	if d.get("night", false):
		_fireworks()
		get_tree().create_timer(12.0).timeout.connect(func():
			fr._set_night(false)
			fr.game_minutes = 9.0 * 60.0)
	dil(15, d["name"])
	fr.controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", "Hang out with Zara  •  next date whenever you like")


func _fireworks() -> void:
	for i in 6:
		var fw := CPUParticles3D.new()
		fw.one_shot = true
		fw.amount = 60
		fw.lifetime = 1.6
		fw.explosiveness = 1.0
		fw.direction = Vector3.UP
		fw.spread = 180.0
		fw.initial_velocity_min = 6.0
		fw.initial_velocity_max = 10.0
		fw.gravity = Vector3(0, -3, 0)
		var s := SphereMesh.new()
		s.radius = 0.15
		s.height = 0.3
		s.radial_segments = 6
		s.rings = 3
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color.from_hsv(i / 6.0, 0.7, 1.0)
		s.material = m
		fw.mesh = s
		fw.position = HOME + Vector3(randf_range(-20, 20), 40 + randf() * 30, -20 - randf() * 20)
		fw.emitting = false
		fr.add_child(fw)
		get_tree().create_timer(i * 0.6).timeout.connect(func():
			fw.emitting = true
			Audio.sfx("hit_heavy", -10.0, 0.3))
		get_tree().create_timer(i * 0.6 + 3.0).timeout.connect(fw.queue_free)


# ---------------------------------------------------------------- loop
func _process(delta: float) -> void:
	if node == null:
		return
	_tareef_cd = maxf(0.0, _tareef_cd - delta)
	_gift_cd = maxf(0.0, _gift_cd - delta)
	_paisa_cd = maxf(0.0, _paisa_cd - delta)
	var me: Vector3 = fr.player.global_position
	if not Game.zara["met"] and not fr.driving and me.distance_to(node.global_position) < 6.0:
		Game.zara["met"] = true
		_face_sheru()
		ap.play("wave", 0.2)
		_say("zara_hi")
		fr.controls.notify("YOU MET ZARA", 2.5)
		Game.save_game()
	# riding along: hidden in the car, cheers for stunts
	node.visible = not (following and fr.driving)
	if following and fr.driving:
		if not fr.car.is_on_floor():
			_air += delta
		else:
			if _air > 0.7:
				_say("zara_stunt")
				dil(4, "STUNT")
			_air = 0.0
	elif following:
		_follow(me, delta)
	elif ap.current_animation in ["walk", "run"]:
		ap.play("idle_casual", 0.2)
	# date arrival
	if not date.is_empty():
		var at: Vector3 = date["at"]
		var p: Vector3 = fr.car.global_position if fr.driving else me
		if Vector2(p.x - at.x, p.z - at.z).length() < 9.0 and (fr.driving == date["need_car"] or not date["need_car"]):
			if date["name"] == "POOL DANCE" and _dance_t < 8.0:   # dance together for 8 s first
				if _dance_t == 0.0:
					fr.controls.notify("DANCE!", 2.0)
				_dance_t += delta
				fr.player.emote = "win"
				if not ap.is_playing() or ap.current_animation != "win":
					ap.play("win", 0.2)
				return
			if fr.driving and date["need_car"]:
				fr._exit_car()
			_end_date()
	# jealousy: long play without attention
	if Game.zara["met"]:
		_ignored += delta
		_jealous_t += delta
		if _jealous_t > 30.0:
			_jealous_t = 0.0
			var busy: bool = fr.story.step >= 0 or fr.street.heat > 0.0 or fr.driving or (node and node.visible and fr.player.global_position.distance_to(node.global_position) < 30.0)
			if _ignored > JEALOUS_AFTER and Game.zara["dil"] > 0 and not busy:
				_ignored = 0.0
				dil(-5, "ZARA IS UPSET")
				fr.controls.notify("ZARA: \"You forgot about me!\"", 2.5)
				Audio.voice("zara_jealous", false)


## PAISA UDAO near Zara: she's impressed (a bit).
func on_paisa(at: Vector3) -> void:
	if Game.zara["met"] and _paisa_cd <= 0.0 and node.visible and at.distance_to(node.global_position) < 12.0:
		_paisa_cd = 30.0
		_say("zara_paisa")
		dil(3, "SHOW-OFF")


func _follow(me: Vector3, delta: float) -> void:
	var back: Vector3 = fr._guard_fwd if fr._guard_fwd.length() > 0.1 else Vector3(0, 0, -1)
	var target := me - back * 1.6 + back.cross(Vector3.UP) * 1.4
	if node.global_position.distance_to(me) > 40.0:   # left behind (e.g. after driving): catch up
		node.global_position = target
	var to := target - node.global_position
	to.y = 0.0
	var d := to.length()
	if d > 0.4:
		var spd := 7.5 if d > 4.0 else 3.2
		node.global_position += to / d * minf(spd * delta, d)
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 10.0))
		var c := "run" if spd > 5.0 else "walk"
		if ap.current_animation != c:
			ap.play(c, 0.2)
	elif ap.current_animation in ["walk", "run"]:
		ap.play("idle_casual", 0.2)


func _go_home() -> void:
	node.global_position = HOME
	node.rotation.y = PI
	ap.play("idle_casual", 0.2)


func _face_sheru() -> void:
	var to: Vector3 = fr.player.global_position - node.global_position
	node.rotation.y = atan2(-to.x, -to.z)


func _say(id: String) -> void:
	Audio.voice(id)


func marker() -> Dictionary:
	return {"pos": node.global_position, "color": PINK, "name": "ZARA"}
