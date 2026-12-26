extends Node
## Gang turf wars. At a gang's adda: TURF WAR → 3 waves (the adda crew + extras, then extras, then extras + boss).
## Win = Sheru's gold flag rises, the adda becomes SHERU KA ADDA and pays ₹1 L/min. Every 6-10 min a gang hits
## one of Sheru's addas: get there within 90 s and beat them, or lose it. All 3 = SHEHER KA SULTAN.
## No police during a turf war (it's gang business). Saved in Game.turfs {"0": true, ...}.

const WAVES := [3, 6, 5]       # extra fighters per wave (wave 1 also has the 5-strong adda crew; wave 3 adds the boss)
const INCOME := 20000
const WIN_REWARD := 1000000
const SULTAN_REWARD := 10000000
const DEFEND_SECS := 90.0

var fr
var st
var war = null                 # gang dictionary at war, or null
var wave := 0
var defend := {}               # {g, t}
var flags := {}                # gang index -> {pole, cloth, label}
var _income_t := 0.0
var _attack_t := 420.0
var _wave_t := -1.0


func setup(freeroam) -> void:
	fr = freeroam
	st = fr.street
	st.knocked_out.connect(_fail_war)
	for i in st.gangs.size():
		_build_flag(i)
		if owned(i):
			_claim_visuals(i, false)
			st._reset_gang(st.gangs[i])


func owned(i: int) -> bool:
	return Game.turfs.get(str(i), false)


func owned_count() -> int:
	var n := 0
	for i in st.gangs.size():
		if owned(i):
			n += 1
	return n


# ---------------------------------------------------------------- flag (gang red → Sheru gold)
func _build_flag(i: int) -> void:
	var g: Dictionary = st.gangs[i]
	var base: Vector3 = g["home"] + Vector3(7, 0, -6)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.08
	pole.bottom_radius = 0.1
	pole.height = 9.0
	pole.radial_segments = 8
	Beast.part(st, pole, Color(0.75, 0.75, 0.78), base + Vector3(0, 4.5, 0), Vector3.ONE, Vector3.ZERO, 0.3, 0.8)
	var cloth := MeshInstance3D.new()
	cloth.mesh = Beast.box(Vector3(2.6, 1.6, 0.05))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.08, 0.06)
	m.emission_enabled = true
	m.emission = Color(0.3, 0.02, 0.01)
	cloth.material_override = m
	cloth.position = base + Vector3(1.35, 8.0, 0)
	st.add_child(cloth)
	var l := Label3D.new()
	l.text = g["def"]["name"].split(" ")[0]
	l.font_size = 64
	l.outline_size = 10
	l.position = Vector3(0, 0, 0.04)
	cloth.add_child(l)
	flags[i] = {"cloth": cloth, "mat": m, "label": l, "base": base}


func _claim_visuals(i: int, animate: bool) -> void:
	var f: Dictionary = flags[i]
	var cloth: MeshInstance3D = f["cloth"]
	(f["mat"] as StandardMaterial3D).albedo_color = Color(1, 0.78, 0.2)
	(f["mat"] as StandardMaterial3D).emission = Color(0.4, 0.28, 0.02)
	(f["label"] as Label3D).text = "LION"
	(f["label"] as Label3D).modulate = Color(0.2, 0.05, 0.0)
	var tag: Label3D = st.gangs[i]["tag"]
	tag.text = "SHERU KA ADDA"
	tag.modulate = Color(1, 0.8, 0.25)
	if animate:   # flag raise: from the ground to the top, with a little wave
		cloth.position.y = f["base"].y + 1.0
		var tw := create_tween()
		tw.tween_property(cloth, "position:y", f["base"].y + 8.0, 2.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(cloth, "rotation:y", 0.25, 0.4)
		tw.tween_property(cloth, "rotation:y", -0.15, 0.4)
		tw.tween_property(cloth, "rotation:y", 0.0, 0.4)


func _unclaim_visuals(i: int) -> void:
	var f: Dictionary = flags[i]
	(f["mat"] as StandardMaterial3D).albedo_color = Color(0.75, 0.08, 0.06)
	(f["mat"] as StandardMaterial3D).emission = Color(0.3, 0.02, 0.01)
	(f["label"] as Label3D).text = st.gangs[i]["def"]["name"].split(" ")[0]
	(f["label"] as Label3D).modulate = Color.WHITE
	var tag: Label3D = st.gangs[i]["tag"]
	tag.text = st.gangs[i]["def"]["name"]
	tag.modulate = Color(1, 0.3, 0.2)


# ---------------------------------------------------------------- HUD + buttons
func hud_button() -> Dictionary:
	if war != null or fr.driving:
		return {}
	for i in st.gangs.size():
		var g: Dictionary = st.gangs[i]
		if not owned(i) and not g["hostile"] and fr.player.global_position.distance_to(g["home"]) < 14.0:
			return {"turf_war": "TURF WAR"}
	return {}


func start_war() -> void:
	for i in st.gangs.size():
		var g: Dictionary = st.gangs[i]
		if not owned(i) and fr.player.global_position.distance_to(g["home"]) < 14.0:
			war = g
			wave = 0
			g["war"] = true
			st.heat = 0.0
			st._clear_cops()
			st._reset_gang(g)
			for m in g["members"]:   # the crew wakes up
				m["state"] = "chase"
			g["hostile"] = true
			_spawn_wave()
			fr.controls.notify("TURF WAR: %s" % g["def"]["name"], 2.5)
			Audio.voice("turf_start")
			_slowmo(0.4, 0.8)
			Cloud.track("gang_fights")
			return


func _spawn_wave() -> void:
	var g: Dictionary = war
	fr.controls.show_mission("TURF WAR  •  WAVE %d/%d" % [wave + 1, WAVES.size()], g["def"]["name"], "Beat them all  •  the hideout will be yours")
	var me: Vector3 = fr.player.global_position
	var n: int = WAVES[wave]
	for k in n:   # they come running in from all sides
		var a := TAU * k / n + randf() * 0.4
		st.spawn_fighter(g, g["def"]["kind"], Vector3(me.x, 0, me.z) + Vector3(cos(a), 0, sin(a)) * 16.0)
	if wave == WAVES.size() - 1:
		var bp: Vector3 = g["home"] + Vector3(0, 0, -6)
		var b: Dictionary = st.spawn_fighter(g, g["def"]["boss"], bp, true, 4.0)
		var l := Label3D.new()
		l.text = "BIG BOSS"
		l.font_size = 64
		l.outline_size = 14
		l.modulate = Color(1, 0.25, 0.15)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position.y = 3.2
		b["node"].add_child(l)
		fr.controls.notify("THE BIG BOSS IS HERE!", 2.5)
		Audio.voice("turf_boss")
		fr.rig.shake = 0.5
		_slowmo(0.3, 1.2)


## street.gd calls this when every fighter of a gang is down. True = handled here.
func on_gang_down(g: Dictionary) -> bool:
	if war != null and g == war:
		wave += 1
		st.clear_temp(g)
		if wave < WAVES.size():
			fr.controls.notify("WAVE %d CLEAR!  next wave incoming..." % wave, 2.0)
			_wave_t = 2.5
		else:
			_win(g)
		return true
	if not defend.is_empty() and g == defend["g"]:
		st.clear_temp(g, true)
		defend = {}
		g.erase("war")
		g["hostile"] = false
		fr.money += WIN_REWARD / 4
		fr.controls.notify("HIDEOUT DEFENDED!  +₹2,50,000", 3.0)
		fr.controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", fr._next_hint())
		Audio.voice("gang_khatam")
		return true
	return false


func _win(g: Dictionary) -> void:
	var i: int = st.gangs.find(g)
	war = null
	g.erase("war")
	g["hostile"] = false
	st.gang_beaten.emit(i)   # a story "fight" step counts the hideout war too
	Game.turfs[str(i)] = true
	Game.save_game()
	st._reset_gang(g)
	_claim_visuals(i, true)
	fr.money += WIN_REWARD
	fr.controls.notify("TURF TAKEN!  SHERU'S HIDEOUT  +₹10,00,000", 4.0)
	fr.controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", "The hideout earns ₹20,000 / minute  •  defend it from attacks")
	Audio.voice("turf_win")
	_victory_fx(g["home"])
	Cloud.track("turfs_won")
	if i < 3 and [0, 1, 2].all(owned):   # the city's three; the village hideouts are extra
		get_tree().create_timer(4.5).timeout.connect(func():
			fr.money += SULTAN_REWARD
			fr.controls.notify("SULTAN OF THE CITY!  +₹1 CRORE", 5.0)
			Audio.voice("sultan")
			_victory_fx(fr.player.global_position))


func _fail_war() -> void:
	if war == null:
		return
	var g = war
	war = null
	g.erase("war")
	st._reset_gang(g)
	fr.controls.notify("TURF WAR LOST...  try again", 3.0)
	fr.controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", fr._next_hint())


## Sheru does his victory pose, gold confetti bursts, slow-mo.
func _victory_fx(at: Vector3) -> void:
	fr.player.emote = "win"
	get_tree().create_timer(3.0).timeout.connect(func(): fr.player.emote = "")
	_slowmo(0.35, 1.0)
	fr.rig.shake = 0.4
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 120
	p.lifetime = 2.5
	p.explosiveness = 0.9
	p.position = at + Vector3(0, 3, 0)
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 12.0
	p.gravity = Vector3(0, -6, 0)
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1, 0.8, 0.25)
	q.material = m
	p.mesh = q
	fr.add_child(p)
	p.emitting = true
	get_tree().create_timer(3.5).timeout.connect(p.queue_free)


func _slowmo(scale: float, secs: float) -> void:
	Engine.time_scale = scale
	get_tree().create_timer(secs, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)


# ---------------------------------------------------------------- loop: next wave, income, counter-attacks
func _process(delta: float) -> void:
	if st == null or st.jail_t > 0.0:
		return
	if _wave_t > 0.0:
		_wave_t -= delta
		if _wave_t <= 0.0 and war != null:
			_spawn_wave()
	if war != null and fr.player.global_position.distance_to(war["home"]) > 90.0:
		_fail_war()   # ran away
	var n := owned_count()
	if n > 0:
		_income_t += delta
		if _income_t >= 60.0:
			_income_t = 0.0
			fr.money += INCOME * n
			fr.controls.add_floater("HIDEOUT INCOME  +₹%s" % preload("res://scripts/life.gd")._fmt(INCOME * n), Color(1, 0.8, 0.3))
		if defend.is_empty() and war == null:
			_attack_t -= delta
			if _attack_t <= 0.0:
				_attack_t = randf_range(360.0, 600.0)
				_start_attack()
	if not defend.is_empty():
		defend["t"] -= delta
		var g: Dictionary = defend["g"]
		var me: Vector3 = fr.car.global_position if fr.driving else fr.player.global_position
		if not g["hostile"] and me.distance_to(g["home"]) < 30.0:   # they see Sheru coming
			g["hostile"] = true
			for m in g["members"]:
				if m.get("temp", false) and m["state"] != "down":
					m["state"] = "chase"
		if int(defend["t"] * 10) % 10 == 0:
			fr.controls.show_mission("ATTACK!", "SHERU KA ADDA", "The %s took over  •  save it within %d sec" % [g["def"]["name"], int(defend["t"])])
		if defend["t"] <= 0.0:
			_lose(g)


func _start_attack() -> void:
	var mine := []
	for i in st.gangs.size():
		if owned(i):
			mine.append(i)
	var i: int = mine[randi() % mine.size()]
	var g: Dictionary = st.gangs[i]
	defend = {"g": g, "t": DEFEND_SECS + fr.player.global_position.distance_to(g["home"]) / 20.0}   # the villages are a long drive
	g["hostile"] = false
	g["war"] = true   # gang business: no police
	for k in 5:
		var a := TAU * k / 5.0
		st.spawn_fighter(g, g["def"]["kind"], g["home"] + Vector3(cos(a), 0, sin(a)) * 3.0, false, 1.0, true)
	fr.controls.notify("THE %s IS ATTACKING YOUR HIDEOUT!" % g["def"]["name"], 3.0)
	Audio.voice("turf_attack")
	fr.controls.waypoint = g["home"]
	fr.controls.has_wp = true
	fr._set_waypoint()


func _lose(g: Dictionary) -> void:
	var i: int = st.gangs.find(g)
	defend = {}
	g.erase("war")
	Game.turfs.erase(str(i))
	Game.save_game()
	_unclaim_visuals(i)
	st._reset_gang(g)
	fr.controls.notify("HIDEOUT LOST: the %s is back" % g["def"]["name"], 3.0)
	fr.controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", "Take the hideout back: TURF WAR")
	Audio.voice("turf_lost")
	Cloud.track("turfs_lost")
