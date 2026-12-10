extends Node3D
## Street life: three gangs that ignore you until you hit one of them, police that come when you
## fight in public (WANTED stars), and the thana lockup (wait it out, or watch an ad for jamanat).
## Gangs and cops are plain animated models moved by hand: no physics, so they walk through cars/walls.
## ponytail: no navmesh; fine on the open grid, add NavigationAgent3D if they get stuck visibly.

const BLOCK := 40.0   # = freeroam.BLOCK (block centres sit at BLOCK * index)
const GANGS := [
	{"name": "HYENA GANG", "kind": "hyena", "boss": "rhino", "block": Vector2i(-5, -4)},
	{"name": "JACKAL GANG", "kind": "jackal", "boss": "leopard", "block": Vector2i(5, 4)},
	{"name": "RHINO GANG", "kind": "rhino", "boss": "rhino", "block": Vector2i(-5, 5)},
]
const THANA_BLOCK := Vector2i(-3, 2)
const DEALER_BLOCK := Vector2i(3, 1)
const REWARD := 500000
const FINE := 100000
const JAIL_SECS := 30.0
const GANG_SPEED := 6.8
const COP_SPEED := 7.8
const BLUE := Color(0.15, 0.35, 0.95)

signal gang_beaten(index: int)
signal knocked_out   # Sheru fainted (hospital)

var fr
var gangs: Array = []
var cops: Array = []
var cop_cars: Array = []   # [{car, lights}] while Sheru drives with stars
var heat := 0.0          # WANTED 0..3 stars
var bust := 0.0          # 0..1: cops holding you; full = arrested
var jail_t := 0.0
var offer_t := 0.0       # "2× INAAM" ad button after beating a gang
var _calm := 0.0
var _spawn_cd := 0.0
var _blink := 0.0
var _cell := Vector3.ZERO
var _door := Vector3.ZERO


static func block_pos(b: Vector2i) -> Vector3:
	return Vector3(b.x * BLOCK, 0, b.y * BLOCK)


## Blocks this script builds on (freeroam leaves them empty).
static func special_blocks() -> Array:
	var l := [THANA_BLOCK, DEALER_BLOCK]
	for g in GANGS:
		l.append(g["block"])
	return l


func setup(freeroam) -> void:
	fr = freeroam
	fr.player.punched.connect(_on_punch)
	for g in GANGS:
		_build_adda(g)
	_build_thana()


# ---------------------------------------------------------------- build
func _build_adda(def: Dictionary) -> void:
	var c := block_pos(def["block"])
	Beast.part(self, Beast.box(Vector3(27, 0.06, 27)), Color(0.32, 0.29, 0.27), c + Vector3(0, 0.03, 0))
	fr._static_box(c + Vector3(0, 2.2, -11), Vector3(22, 4.4, 0.6), Color(0.5, 0.42, 0.36))
	fr._static_box(c + Vector3(-11, 2.2, -4), Vector3(0.6, 4.4, 14), Color(0.5, 0.42, 0.36))
	var tag := Label3D.new()   # graffiti (turf.gd rewrites it when Sheru takes the adda)
	tag.text = def["name"]
	tag.font_size = 200
	tag.outline_size = 24
	tag.modulate = Color(1, 0.3, 0.2)
	tag.position = c + Vector3(0, 2.4, -10.6)
	add_child(tag)
	# fire barrel in the middle
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.45
	barrel.bottom_radius = 0.45
	barrel.height = 1.1
	Beast.part(self, barrel, Color(0.25, 0.2, 0.18), c + Vector3(0, 0.55, 0), Vector3.ONE, Vector3.ZERO, 0.6, 0.4)
	var fire := CPUParticles3D.new()
	fire.amount = 30
	fire.lifetime = 0.7
	fire.position = c + Vector3(0, 1.2, 0)
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 0.3
	fire.direction = Vector3.UP
	fire.initial_velocity_min = 1.0
	fire.initial_velocity_max = 2.2
	fire.gravity = Vector3(0, 1, 0)
	var fm := SphereMesh.new()
	fm.radial_segments = 10   # phone budget
	fm.rings = 5
	fm.radius = 0.18
	fm.height = 0.36
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 0.55, 0.1)
	fm.material = mat
	fire.mesh = fm
	fire.scale_amount_curve = Curve.new()
	fire.scale_amount_curve.add_point(Vector2(0, 1))
	fire.scale_amount_curve.add_point(Vector2(1, 0))
	add_child(fire)
	var glow := OmniLight3D.new()
	glow.position = c + Vector3(0, 2, 0)
	glow.light_color = Color(1, 0.55, 0.2)
	glow.omni_range = 9.0
	add_child(glow)
	var g := {"def": def, "home": c, "members": [], "hostile": false, "respawn": 0.0, "tag": tag}
	for i in 5:
		_spawn_member(g, i)
	gangs.append(g)


func _spawn_member(g: Dictionary, i: int) -> void:
	var boss := i == 0
	var n := Beast.glb(g["def"]["boss"] if boss else g["def"]["kind"])
	var ang := TAU * i / 5.0 + 0.3
	var home: Vector3 = g["home"] + Vector3(cos(ang), 0, sin(ang)) * 3.0
	n.position = home
	n.rotation.y = atan2(cos(ang), sin(ang))   # face the barrel
	if boss:
		n.scale = Vector3.ONE * 1.18
		var l := Label3D.new()
		l.text = "BOSS  •  " + g["def"]["name"]
		l.font_size = 48
		l.outline_size = 12
		l.modulate = Color(1, 0.35, 0.25)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position.y = 3.0
		n.add_child(l)
	add_child(n)
	var ap := Beast.anim(n)
	ap.play("talk" if i % 2 == 0 else "idle_casual")
	ap.seek(randf() * 2.0)
	g["members"].append({"node": n, "ap": ap, "hp": 2.0 if boss else 1.0, "boss": boss, "home": home,
		"yaw": n.rotation.y, "state": "idle", "t": 0.0, "cd": randf()})


## Extra fighter for a turf war wave / counter-attack: spawns hostile (or waiting at the adda).
func spawn_fighter(g: Dictionary, kind: String, pos: Vector3, boss := false, hp := 1.0, waiting := false) -> Dictionary:
	var n := Beast.glb(kind)
	n.position = pos
	if boss:
		n.scale = Vector3.ONE * 1.3
	add_child(n)
	var ap := Beast.anim(n)
	ap.play("roar" if boss else "stand")
	var m := {"node": n, "ap": ap, "hp": hp, "boss": boss, "home": pos, "yaw": 0.0,
		"state": "idle" if waiting else "chase", "t": 1.2 if boss else 0.0, "cd": 0.5 + randf(), "temp": true}
	g["members"].append(m)
	return m


## Remove the fallen extra fighters (keeps the scene light between waves).
func clear_temp(g: Dictionary, all := false) -> void:
	for m in g["members"].duplicate():
		if m.get("temp", false) and (all or m["state"] == "down"):
			m["node"].queue_free()
			g["members"].erase(m)


func _build_thana() -> void:
	var c := block_pos(THANA_BLOCK)
	Beast.part(self, Beast.box(Vector3(27, 0.06, 27)), Color(0.6, 0.6, 0.58), c + Vector3(0, 0.03, 0))
	fr._static_box(c + Vector3(0, 4, -7), Vector3(24, 8, 12), Color(0.92, 0.9, 0.84))
	Beast.part(self, Beast.box(Vector3(24.2, 1.0, 12.2)), BLUE, c + Vector3(0, 6.6, -7))
	Beast.part(self, Beast.box(Vector3(24.2, 0.4, 12.2)), Color(0.85, 0.1, 0.1), c + Vector3(0, 7.3, -7))
	var sign := Label3D.new()
	sign.text = "POLICE STATION"
	sign.font_size = 230
	sign.outline_size = 24
	sign.modulate = Color.WHITE
	sign.position = c + Vector3(0, 6.6, -0.85)
	add_child(sign)
	# the cell: 7 x 6 m, three walls + bars facing the street (all solid)
	_cell = c + Vector3(6, 0, 4)
	var wall := Color(0.75, 0.74, 0.7)
	fr._static_box(_cell + Vector3(0, 2, -3), Vector3(7, 4, 0.4), wall)
	fr._static_box(_cell + Vector3(-3.5, 2, 0), Vector3(0.4, 4, 6), wall)
	fr._static_box(_cell + Vector3(3.5, 2, 0), Vector3(0.4, 4, 6), wall)
	fr._static_box(_cell + Vector3(0, 4.1, 0), Vector3(7.4, 0.3, 6.4), wall)
	var bars := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(7, 4, 0.3)
	cs.shape = sh
	bars.add_child(cs)
	bars.position = _cell + Vector3(0, 2, 3)
	add_child(bars)
	for k in 15:
		var bar := CylinderMesh.new()
		bar.top_radius = 0.05
		bar.bottom_radius = 0.05
		bar.height = 4.0
		Beast.part(bars, bar, Color(0.2, 0.2, 0.22), Vector3(-3.3 + k * 0.47, 0, 0), Vector3.ONE, Vector3.ZERO, 0.4, 0.8)
	var lk := Label3D.new()
	lk.text = "LOCKUP"
	lk.font_size = 90
	lk.modulate = Color(1, 0.85, 0.3)
	lk.outline_size = 14
	lk.position = _cell + Vector3(0, 4.6, 3.1)
	add_child(lk)
	_door = c + Vector3(6, 0, 12)
	for k in 2:   # parked police cars
		var pc: Node3D = load("res://assets/world/cars/traffic_police.glb").instantiate()
		pc.position = c + Vector3(-9 + k * 5, 0, 6)
		add_child(pc)


# ---------------------------------------------------------------- loop
func _process(delta: float) -> void:
	if fr == null:
		return
	if jail_t > 0.0:
		jail_t -= delta
		if jail_t <= 0.0:
			_release()
		_hud()
		return
	offer_t = maxf(0.0, offer_t - delta)
	var p: Vector3 = fr.car.global_position if fr.driving else fr.player.global_position
	var fighting := false
	for g in gangs:
		if g["respawn"] > 0.0:
			g["respawn"] -= delta
			if g["respawn"] <= 0.0:
				_reset_gang(g)
		for m in g["members"]:
			_member(g, m, p, delta)
		fighting = fighting or g["hostile"]
	_police(p, delta, fighting)
	if not fighting and cops.is_empty():
		fr.player.health = minf(1.0, fr.player.health + delta * 0.03)
	_hud()


func _hud() -> void:
	fr.controls.wanted = heat
	fr.controls.bust = bust
	fr.controls.jail_left = jail_t
	fr.controls.offer_t = offer_t


func _play(m: Dictionary, clip: String) -> void:
	var ap: AnimationPlayer = m["ap"]
	if ap.current_animation != clip:
		ap.play(clip, 0.15)


func _face(n: Node3D, to: Vector3, delta: float) -> void:
	n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 10.0))


func _member(g: Dictionary, m: Dictionary, p: Vector3, delta: float) -> void:
	var n: Node3D = m["node"]
	m["t"] -= delta
	m["cd"] -= delta
	if m["state"] == "down":
		return
	# run over by Sheru's car: down at once (and that is very public)
	if fr.driving and absf(fr.car.speed) > 8.0 and n.position.distance_to(p) < 2.4:
		_damage(g, m, 9.0, -fr.car.global_transform.basis.z * 3.0)
		return
	if m["state"] == "hit":
		if m["t"] <= 0.0:
			m["state"] = "chase" if g["hostile"] else "idle"
		return
	if m["state"] == "chase":
		if n.position.distance_to(g["home"]) > 70.0:   # too far from the adda: give up
			m["state"] = "back"
			return
		var to := p - n.position
		to.y = 0.0
		var d := to.length()
		_face(n, to, delta)
		if m["t"] > 0.0:   # mid-punch
			return
		if d > 1.5:
			n.position += to / d * minf(GANG_SPEED * delta, d - 1.4)
			_play(m, "run")
		elif m["cd"] <= 0.0 and not fr.driving:
			m["cd"] = 1.0 + randf() * 0.7
			m["t"] = 0.55
			_play(m, "punch1" if randf() < 0.5 else ("kick" if m["boss"] else "punch2"))
			get_tree().create_timer(0.25).timeout.connect(func():
				if m["state"] == "chase" and n.position.distance_to(fr.player.global_position) < 2.2:
					_hurt(0.09 if m["boss"] else 0.05))
		else:
			_play(m, "stand")
	elif m["state"] == "back":
		var to: Vector3 = m["home"] - n.position
		to.y = 0.0
		if to.length() < 0.3:
			m["state"] = "idle"
			n.rotation.y = m["yaw"]
			_play(m, "idle_casual")
		else:
			_face(n, to, delta)
			n.position += to.normalized() * minf(3.0 * delta, to.length())
			_play(m, "walk")


func _on_punch(hit_pos: Vector3, fwd: Vector3) -> void:
	_hit_area(hit_pos, 1.9, 0.34, fwd)


## Dahaad shockwave: knocks everyone near Sheru back.
func on_roar(origin: Vector3) -> void:
	for g in gangs:
		for m in g["members"]:
			var d: Vector3 = m["node"].position - origin
			d.y = 0.0
			if m["state"] != "down" and d.length() < 9.0:
				_damage(g, m, 0.5, d.normalized() * 2.5)
	for c in cops:
		var d: Vector3 = c["node"].position - origin
		if d.length() < 9.0:
			_knock_cop(c)


func _hit_area(at: Vector3, r: float, dmg: float, fwd: Vector3) -> void:
	var flat := Vector3(at.x, 0, at.z)
	for g in gangs:
		for m in g["members"]:
			if m["state"] != "down" and m["node"].position.distance_to(flat) < r:
				_damage(g, m, dmg, fwd)
	for c in cops:
		if c["node"].position.distance_to(flat) < r:
			_knock_cop(c)


func _damage(g: Dictionary, m: Dictionary, dmg: float, push: Vector3) -> void:
	var n: Node3D = m["node"]
	push.y = 0.0
	m["hp"] -= dmg
	n.position += push * 0.6
	fr.rig.shake = maxf(fr.rig.shake, 0.12)
	Audio.sfx("hit_heavy" if dmg > 0.45 else "hit_light", -2.0)
	if not g.has("war"):
		heat = maxf(heat, minf(2.0, heat + 0.15))   # fighting in public: someone calls the police (gang fights cap at 2 stars)
	_calm = 0.0
	if not g["hostile"]:
		g["hostile"] = true
		fr.controls.notify("YOU PICKED A FIGHT WITH THE %s!" % g["def"]["name"], 2.0)
		Audio.voice("gang_panga")
		Cloud.track("gang_fights")
		for o in g["members"]:
			if o["state"] != "down":
				o["state"] = "chase"
	if m["hp"] <= 0.0:
		m["state"] = "down"
		(m["ap"] as AnimationPlayer).play("knockdown", 0.1)
		(m["ap"] as AnimationPlayer).queue("ko")
		for o in g["members"]:
			if o["state"] != "down":
				return
		_gang_beaten(g)
	else:
		m["state"] = "hit"
		m["t"] = 0.45
		_play(m, "hit_heavy" if dmg > 0.45 else "hit_light")


func _gang_beaten(g: Dictionary) -> void:
	if fr.turf and fr.turf.on_gang_down(g):   # turf war wave / defence handled there
		return
	g["hostile"] = false
	g["respawn"] = 180.0
	gang_beaten.emit(gangs.find(g))
	fr.money += REWARD
	fr.controls.notify("%s DEFEATED!  +₹5,00,000" % g["def"]["name"], 3.0)
	Audio.sfx("coin", 0.0)
	Audio.voice("gang_khatam")
	Cloud.track("gangs_beaten")
	offer_t = 10.0


## Rewarded ad on the "2× INAAM" button: pay the gang reward again.
func double_reward() -> void:
	offer_t = 0.0
	Ads.show_rewarded(func():
		fr.money += REWARD
		fr.controls.notify("REWARD DOUBLED!  +₹5,00,000", 2.5)
		Audio.sfx("coin", 0.0))


func _reset_gang(g: Dictionary) -> void:
	clear_temp(g, true)
	if fr.turf and fr.turf.owned(gangs.find(g)):   # Sheru's adda now: the gang is gone from here
		for m in g["members"]:
			m["state"] = "down"
			m["node"].visible = false
		return
	g["hostile"] = false
	for m in g["members"]:
		m["hp"] = 2.0 if m["boss"] else 1.0
		m["state"] = "idle"
		m["node"].position = m["home"]
		m["node"].rotation.y = m["yaw"]
		m["node"].visible = true
		_play(m, "idle_casual")


func _calm_gangs() -> void:
	for g in gangs:
		if g["hostile"]:
			g["hostile"] = false
			g["respawn"] = 60.0   # the knocked-down ones get back up later
			for m in g["members"]:
				if m["state"] != "down":
					m["state"] = "back"


func _hurt(amount: float) -> void:
	if fr.driving or jail_t > 0.0:
		return
	fr.player.health -= amount
	fr.rig.shake = maxf(fr.rig.shake, 0.18)
	Audio.sfx("hit_light", -3.0)
	if fr.player.health <= 0.0:
		fr.player.health = 1.0
		fr.money -= 50000
		heat = 0.0
		bust = 0.0
		_clear_cops()
		_calm_gangs()
		fr.player.global_position = Vector3(0, 1, 10)
		fr.player.reset_physics_interpolation()
		fr.controls.notify("KNOCKED OUT!  Hospital bill ₹50,000", 3.0)
		knocked_out.emit()


# ---------------------------------------------------------------- police
func _police(p: Vector3, delta: float, fighting: bool) -> void:
	_spawn_cd -= delta
	_blink += delta
	var want := int(ceil(heat)) * 2 if not fr.driving else 0   # foot cops; cars below
	if cops.size() < want and _spawn_cd <= 0.0:
		_spawn_cop(p)
		_spawn_cd = 1.2
	var near := 1e9
	var holding := 0
	for c in cops:
		var n: Node3D = c["node"]
		c["lights"][0].visible = fmod(_blink, 0.5) < 0.25
		c["lights"][1].visible = not c["lights"][0].visible
		c["t"] -= delta
		var to := p - n.position
		to.y = 0.0
		var d := to.length()
		near = minf(near, d)
		if c["t"] > 0.0:   # knocked down
			continue
		_face(n, to, delta)
		if d > 1.4:
			if d > 90.0:   # left far behind (Sheru drove off): this one gives up the chase
				continue
			n.position += to / d * minf(COP_SPEED * delta, d - 1.3)
			_play(c, "run")
		else:
			_play(c, "block")
			if not fr.driving:
				holding += 1
	# police cars: only while Sheru is driving with stars; box him in at low speed = arrest
	var want_cars := mini(int(ceil(heat)), 3) if fr.driving else 0
	if cop_cars.size() < want_cars and _spawn_cd <= 0.0:
		_spawn_cop_car()
		_spawn_cd = 2.0
	var near_car := 1e9
	for cc in cop_cars.duplicate():
		var c: CharacterBody3D = cc["car"]
		if c.global_position.distance_to(p) > 200.0:   # stuck or lost: a fresh car comes from behind
			c.queue_free()
			cop_cars.erase(cc)
			continue
		cc["lights"][0].visible = fmod(_blink, 0.4) < 0.2
		cc["lights"][1].visible = not cc["lights"][0].visible
		c.chase = fr.car if fr.driving else fr.player
		var d := c.global_position.distance_to(p)
		near_car = minf(near_car, d)
		if fr.driving and d < 7.0 and absf(fr.car.speed) < 6.0:
			holding += 1
	if holding > 0:
		bust += delta * 0.4 * holding
		if bust >= 1.0:
			_arrest()
			return
	elif near_car > 10.0:
		bust = maxf(0.0, bust - delta * 0.6)
	if heat > 0.0:
		if near > 45.0 and near_car > 120.0 and not fighting:
			_calm += delta
			if _calm > 5.0:
				heat = maxf(0.0, heat - delta * 0.35)
				if heat <= 0.0:
					_clear_cops()
					fr.controls.notify("YOU LOST THE POLICE", 2.0)
		else:
			_calm = 0.0


func _spawn_cop(p: Vector3) -> void:
	var n := Beast.glb("jackal")
	var a := randf() * TAU
	n.position = Vector3(p.x, 0, p.z) + Vector3(cos(a), 0, sin(a)) * 30.0
	var cap := CylinderMesh.new()
	cap.top_radius = 0.26
	cap.bottom_radius = 0.3
	cap.height = 0.16
	Beast.part(n, cap, Color(0.08, 0.12, 0.35), Vector3(0, 2.38, 0))
	var lights := []
	for k in 2:
		var s := SphereMesh.new()
		s.radial_segments = 10   # phone budget
		s.rings = 5
		s.radius = 0.09
		s.height = 0.18
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1, 0.1, 0.1) if k == 0 else Color(0.2, 0.4, 1)
		s.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = s
		mi.position = Vector3(-0.12 + k * 0.24, 2.5, 0)
		n.add_child(mi)
		lights.append(mi)
	var l := Label3D.new()
	l.text = "POLICE"
	l.font_size = 44
	l.outline_size = 10
	l.modulate = Color(0.5, 0.7, 1)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.9
	n.add_child(l)
	add_child(n)
	cops.append({"node": n, "ap": Beast.anim(n), "t": 0.0, "lights": lights})
	if cops.size() == 1:
		fr.controls.notify("POLICE!  Run or go to jail", 2.5)
		Audio.voice("cop_ruk")


func _spawn_cop_car() -> void:
	var c := CharacterBody3D.new()
	c.set_script(load("res://scripts/car.gd"))
	c.kind = "traffic_police"
	var back: Vector3 = fr.car.global_transform.basis.z
	var at: Vector3 = fr.car.global_position + back * 60.0
	at.x = fr.controls._nearest_road(at.x) if absf(back.x) < 0.5 else at.x   # put it on the road behind us
	at.z = fr.controls._nearest_road(at.z) if absf(back.z) < 0.5 else at.z
	c.position = Vector3(at.x, 0.6, at.z)
	c.chase = fr.car
	fr.add_child(c)
	c.look_at(fr.car.global_position, Vector3.UP)
	c.rotation.x = 0.0
	c.rotation.z = 0.0
	var lights := []
	for k in 2:
		var s := SphereMesh.new()
		s.radial_segments = 10   # phone budget
		s.rings = 5
		s.radius = 0.2
		s.height = 0.4
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1, 0.1, 0.1) if k == 0 else Color(0.2, 0.4, 1)
		s.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = s
		mi.position = Vector3(-0.35 + k * 0.7, 1.75, 0)
		c.add_child(mi)
		lights.append(mi)
	fr.rig.exclude(c)
	cop_cars.append({"car": c, "lights": lights})
	if cop_cars.size() == 1:
		fr.controls.notify("POLICE CAR ON YOUR TAIL!", 2.0)
		Audio.voice("cop_ruk")


func _knock_cop(c: Dictionary) -> void:
	if c["t"] > 0.0:
		return
	c["t"] = 2.5
	(c["ap"] as AnimationPlayer).play("knockdown", 0.1)
	(c["ap"] as AnimationPlayer).queue("getup")
	heat = minf(3.0, heat + 1.0)   # hitting police: big trouble
	_calm = 0.0
	Audio.sfx("hit_heavy", -2.0)


func _clear_cops() -> void:
	for c in cops:
		c["node"].queue_free()
	cops.clear()
	for cc in cop_cars:
		cc["car"].queue_free()
	cop_cars.clear()


func _arrest() -> void:
	bust = 0.0
	heat = 0.0
	_clear_cops()
	_calm_gangs()
	if fr.driving:
		fr._exit_car()
	fr.player.global_position = _cell + Vector3(0, 0.6, 0)
	fr.player.reset_physics_interpolation()
	fr.money -= FINE
	jail_t = JAIL_SECS
	fr.controls.show_mission("LOCKUP", "POLICE STATION", "30 second sentence  •  BAIL = watch an ad")
	fr.controls.notify("BUSTED!  Fine ₹1,00,000", 3.0)
	Audio.voice("cop_pakda")
	Cloud.track("arrests")
	Audio.sfx("hit_heavy", 0.0)


## Rewarded ad on the "JAMANAT" button: out of the lockup now.
func bail() -> void:
	Ads.show_rewarded(func(): jail_t = 0.01)


func _release() -> void:
	jail_t = 0.0
	fr.player.global_position = _door + Vector3(0, 0.6, 0)
	fr.player.reset_physics_interpolation()
	fr.controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", fr._next_hint())
	fr.controls.notify("FREE!  Try to behave... a little", 2.5)
	Audio.voice("cop_azaad")


## Map markers: gang addas (red), cops (blue), thana.
func markers() -> Array:
	var l := []
	for g in gangs:
		var mine: bool = fr.turf != null and fr.turf.owned(gangs.find(g))
		l.append({"pos": g["home"], "color": Color(1, 0.8, 0.25) if mine else Color(0.9, 0.15, 0.1), "name": "SHERU KA ADDA" if mine else g["def"]["name"]})
	l.append({"pos": block_pos(THANA_BLOCK), "color": BLUE, "name": "POLICE STATION"})
	for c in cops:
		l.append({"pos": c["node"].position, "color": Color(0.3, 0.55, 1)})
	for cc in cop_cars:
		l.append({"pos": cc["car"].global_position, "color": Color(0.3, 0.55, 1)})
	return l
