extends Node
## SHER PHONE actions + Sheru's crew in street fights.
##   SHER SENA: 4 fighters arrive in a black SUV, fight any gang that is on Sheru, follow him for SENA_SECS, then go.
##   MISTRI: a mechanic runs to Sheru's damaged (or wrecked) car and fixes it on the spot, for a fee.
## The 3 bodyguards (freeroam.guards) fight too: freeroam._update_guards hands them to fight() while a gang is hostile.
## Gang members pick the nearest of Sheru / guards / sena (street._member asks ally_near); allies only flinch.
## Car blasts (car.explode → on_wreck) knock gangs and cops back, hurt Sheru when close and set off cars nearby.

const CarScript := preload("res://scripts/car.gd")
const SENA := ["panther", "leopard", "bhalu", "rhino"]
const SENA_SECS := 120.0
const SENA_COOLDOWN := 60.0
const MISTRI_FEE := 50000
const WRECK_FEE := 200000
const REACH := 1.9
const FIGHT_R := 25.0   # gang members this close to Sheru are fair game

var fr
var st
var troops: Array = []   # [{node, anim, cd, t}] (same keys as freeroam.guards)
var suv = null
var sena_t := 0.0        # > 0: crew on duty, seconds left
var sena_cd := 0.0       # > 0: crew busy, can't call
var arrive_t := -1.0     # >= 0: SUV on the way
var mistri := {}         # {node, anim, car, state, t, fx}
var _was_driving := false


func setup(freeroam) -> void:
	fr = freeroam
	st = fr.street
	add_to_group("sena")   # car.explode() → on_wreck
	fr.player.punched.connect(_on_punch)


# ---------------------------------------------------------------- phone
## Phone tiles: [button id, icon, title, status line, ready?]
func apps() -> Array:
	var s_sub := "4 FIGHTERS  •  FREE"
	if arrive_t >= 0.0:
		s_sub = "ON THE WAY..."
	elif sena_t > 0.0:
		s_sub = "WITH YOU  %d:%02d" % [int(sena_t) / 60, int(sena_t) % 60]
	elif sena_cd > 0.0:
		s_sub = "BACK IN %ds" % int(ceil(sena_cd))
	var tc = _mistri_target()
	var m_sub := "NO DAMAGE"
	if not mistri.is_empty():
		m_sub = "ON THE WAY..."
	elif tc != null:
		m_sub = ("WRECK  ₹2 L" if tc.wrecked else "REPAIR  ₹50 K") + "  •  %d%%" % int(tc.hp * 100)
	return [["call_sena", "", "SHER SENA", s_sub, arrive_t < 0.0 and sena_t <= 0.0 and sena_cd <= 0.0],
		["call_mistri", "", "MISTRI", m_sub, mistri.is_empty() and tc != null],
		["life", "", "EMPIRE", "JOBS  •  BUSINESS", true],
		["garage", "", "GARAGE", "YOUR CARS", not fr.driving],
		["stories", "\ue153", "MISSIONS", "STORY  •  MAP", true],   # ids routed by hud.gd / street.gd
		["bag", "\uf19c", "BAG", "YOUR ITEMS", true]]


func call_sena() -> void:
	if arrive_t >= 0.0 or sena_t > 0.0:
		fr.controls.notify("SENA IS ALREADY HERE", 1.8)
		return
	if sena_cd > 0.0:
		fr.controls.notify("SENA IS RESTING  •  %ds" % int(ceil(sena_cd)), 1.8)
		return
	Audio.sfx("ring", -4.0, 0.0)
	fr.controls.subtitle("SHERU", "Sena! Jaldi aao, location bhej raha hoon.", 3.0)
	var here := _focus().global_position
	var back := -_fwd() * 28.0
	suv = CharacterBody3D.new()
	suv.set_script(CarScript)
	suv.kind = "suv"
	var at: Vector3 = here + back
	suv.position = Vector3(at.x, fr.terrain.h(at.x, at.z) + 1.0, at.z)
	suv.rotation.y = atan2(back.x, back.z)   # nose towards Sheru
	fr.add_child(suv)
	suv.chase = _focus()
	arrive_t = 0.0


func _arrive() -> void:
	arrive_t = -1.0
	var here := _focus().global_position
	if suv.global_position.distance_to(here) > 25.0:   # stuck behind a building: it "finds a way round"
		var p: Vector3 = here - _fwd() * 9.0
		suv.global_position = Vector3(p.x, fr.terrain.h(p.x, p.z) + 0.5, p.z)
		suv.reset_physics_interpolation()
	suv.chase = null
	suv.speed = 0.0
	fr.cars.append(suv)   # Sheru can take it
	var b: Basis = suv.global_transform.basis
	for i in SENA.size():
		var n := Beast.glb(SENA[i])
		if n == null:
			continue
		fr.add_child(n)
		var side := -1.0 if i % 2 == 0 else 1.0
		_put(n, suv.global_position + b.x * side * 1.9 + b.z * (i / 2 - 0.5) * 1.6)
		n.scale = Vector3.ONE * 0.6
		n.create_tween().tween_property(n, "scale", Vector3.ONE, 0.25).set_delay(0.12 * i)
		var ap := Beast.anim(n)
		ap.play("roar" if i == 0 else "stand")
		if i == 0:
			var l := Label3D.new()
			l.text = "SHER SENA"
			l.font_size = 44
			l.outline_size = 12
			l.modulate = Color(1, 0.8, 0.3)
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.position.y = 2.9
			n.add_child(l)
		troops.append({"node": n, "anim": ap, "cd": 0.0, "t": 0.0})
	sena_t = SENA_SECS
	fr.controls.banner("SHER SENA HAAZIR!", "THEY FIGHT FOR YOU FOR 2 MINUTES", 2.4)
	Audio.sfx("roar_small", 0.0)


func _dismiss() -> void:
	sena_t = 0.0
	sena_cd = SENA_COOLDOWN
	for u in troops:
		var n: Node3D = u["node"]
		var tw := n.create_tween()
		tw.tween_property(n, "scale", Vector3.ONE * 0.05, 0.3)
		tw.tween_callback(n.queue_free)
	troops.clear()
	if suv and is_instance_valid(suv) and not (fr.driving and fr.car == suv):
		fr.cars.erase(suv)
		suv.queue_free()
	suv = null
	fr.controls.notify("SHER SENA HAS GONE BACK", 2.0)


func call_mistri() -> void:
	if not mistri.is_empty():
		fr.controls.notify("MISTRI IS ON THE WAY", 1.6)
		return
	var c = _mistri_target()
	if c == null:
		fr.controls.notify("NO DAMAGED CAR NEARBY", 1.8)
		return
	var fee := WRECK_FEE if c.wrecked else MISTRI_FEE
	if fr.money < fee:
		fr.controls.notify("NOT ENOUGH CASH", 1.8)
		return
	Audio.sfx("ring", -4.0, 0.0)
	fr.controls.subtitle("MISTRI", "Aa raha hoon Sheru bhai, do minute!", 2.6)
	var n := Beast.glb("jackal")
	if n == null:   # no model: fix at once
		_fixed(c, fee)
		return
	fr.add_child(n)
	_put(n, c.global_position - _fwd() * 22.0)
	var l := Label3D.new()
	l.text = "MISTRI"
	l.font_size = 40
	l.outline_size = 10
	l.modulate = Color(0.55, 0.85, 1.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.7
	n.add_child(l)
	mistri = {"node": n, "anim": Beast.anim(n), "car": c, "fee": fee, "state": "run", "t": 0.0, "fx": null}


## The car Sheru is in, or the nearest of his own cars within 80 m, if it has any damage.
func _mistri_target():
	if fr.driving:
		return fr.car if fr.car.get("hp") != null and fr.car.hp < 1.0 else null
	var best = null
	var bd := 80.0
	for c in fr.cars:
		if c in fr.forsale or c.get("hp") == null or c.hp >= 1.0:
			continue
		var d: float = fr.player.global_position.distance_to(c.global_position)
		if d < bd:
			best = c
			bd = d
	return best


func _update_mistri(delta: float) -> void:
	var n: Node3D = mistri["node"]
	var ap: AnimationPlayer = mistri["anim"]
	var c = mistri["car"]
	mistri["t"] += delta
	if not is_instance_valid(c):
		mistri["state"] = "leave"
	match mistri["state"]:
		"run":
			var spot: Vector3 = c.global_position + c.global_transform.basis.x * (c.spec["wid"] / 2.0 + 0.7)
			var to := spot - n.global_position
			to.y = 0.0
			if to.length() < 0.4 or mistri["t"] > 7.0:
				_put(n, spot)
				_face(n, c.global_position - n.global_position, 1.0)
				mistri["state"] = "fix"
				mistri["t"] = 0.0
				mistri["fx"] = _sparks(n.global_position.lerp(c.global_position, 0.5) + Vector3.UP * 0.7)
				Audio.sfx("wrench", 0.0)
				return
			_face(n, to, delta)
			_put(n, n.global_position + to.normalized() * minf(8.0 * delta, to.length()))
			_play(ap, "run")
		"fix":
			c.stun = 0.2   # holds still while he works
			c.spin = 0.0
			if fmod(mistri["t"], 0.7) < delta:
				_play(ap, "punch1" if randf() < 0.5 else "punch2", true)
			if mistri["t"] > 1.6 and mistri["t"] - delta <= 1.6:
				Audio.sfx("wrench", -2.0)
			if mistri["t"] > 3.2:
				mistri["fx"].queue_free()
				_fixed(c, mistri["fee"])
				mistri["state"] = "leave"
				mistri["t"] = 0.0
		"leave":
			var away: Vector3 = -n.global_transform.basis.z
			_put(n, n.global_position + away * 4.0 * delta)
			_play(ap, "walk")
			if mistri["t"] > 3.0:
				n.queue_free()
				mistri = {}


func _fixed(c, fee: int) -> void:
	c.repair()
	fr.money -= fee
	fr.controls.notify("GAADI EKDUM NAYI!  -₹%s" % fr.life._fmt(fee), 2.4)
	Audio.sfx("coin", 0.0)


func _sparks(at: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 24
	p.lifetime = 0.35
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -14, 0)
	var q := SphereMesh.new()
	q.radial_segments = 4
	q.rings = 2
	q.radius = 0.03
	q.height = 0.06
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 0.8, 0.35)
	q.material = m
	p.mesh = q
	fr.add_child(p)
	p.global_position = at
	return p


# ---------------------------------------------------------------- crew
func _process(delta: float) -> void:
	if fr == null:
		return
	sena_cd = maxf(0.0, sena_cd - delta)
	if not mistri.is_empty():
		_update_mistri(delta)
	if arrive_t >= 0.0:
		arrive_t += delta
		if not is_instance_valid(suv):
			arrive_t = -1.0
		elif suv.global_position.distance_to(_focus().global_position) < 11.0 or arrive_t > 8.0:
			_arrive()
		return
	if sena_t <= 0.0:
		return
	sena_t -= delta
	if sena_t <= 0.0:
		_dismiss()
		return
	for u in troops:
		u["node"].visible = not fr.driving   # they ride along
	if fr.driving:
		_was_driving = true
		return
	if _was_driving:   # step out round Sheru
		_was_driving = false
		for i in troops.size():
			_put(troops[i]["node"], fr.player.global_position + Vector3(cos(i * 1.6), 0, sin(i * 1.6)) * 2.6)
	var cf := _fwd()   # camera-relative: flanks stay out of the shot
	var right := cf.cross(Vector3.UP)
	for i in troops.size():
		var u: Dictionary = troops[i]
		if fight(u, delta):
			continue
		var slot: Vector3 = fr.player.global_position + right * (3.4 + (i / 2) * 1.8) * (-1.0 if i % 2 == 0 else 1.0) + cf * (3.2 - (i / 2) * 1.2)
		var n: Node3D = u["node"]
		var to := slot - n.global_position
		to.y = 0.0
		var d := to.length()
		if d > 45.0:
			_put(n, slot)
		elif d > 0.4:
			var spd := minf(d * 2.8, 9.5)
			_put(n, n.global_position + to / d * minf(spd * delta, d))
			_face(n, to, delta)
			_play(u["anim"], "run" if spd > 4.5 else "walk")
		else:
			_face(n, cf, delta)
			_play(u["anim"], "stand")


## One crew member (guard or sena) takes on the nearest gang member near Sheru. false = nobody to fight.
func fight(u: Dictionary, delta: float) -> bool:
	if fr.driving:
		return false
	var n: Node3D = u["node"]
	var tg := _target(n.global_position)
	if tg.is_empty():
		return false
	var ap: AnimationPlayer = u["anim"]
	ap.speed_scale = 1.0
	var m: Dictionary = tg["m"]
	u["t"] = u.get("t", 0.0) - delta
	u["cd"] = u.get("cd", 0.0) - delta
	var to: Vector3 = m["node"].position - n.global_position
	to.y = 0.0
	var d := maxf(to.length(), 0.01)
	_face(n, to, delta)
	if u["t"] > 0.0:   # mid-punch or flinching
		return true
	if d > REACH:
		_put(n, n.global_position + to / d * minf(7.5 * delta, d - REACH + 0.2))
		_play(ap, "run")
	elif u["cd"] <= 0.0:
		u["cd"] = 0.75 + randf() * 0.6
		u["t"] = 0.5
		_play(ap, ["punch1", "punch2", "kick"].pick_random(), true)
		var g: Dictionary = tg["g"]
		var push := to / d * 1.6
		get_tree().create_timer(0.22).timeout.connect(func():
			if is_instance_valid(n) and m["state"] != "down" and n.global_position.distance_to(m["node"].position) < REACH + 0.8:
				st._damage(g, m, 0.3, push, false))
	else:
		_play(ap, "stand")
	return true


func _target(from: Vector3) -> Dictionary:
	var best := {}
	var bd := 1e9
	var sp: Vector3 = fr.player.global_position
	for g in st.gangs:
		if not g["hostile"]:
			continue
		for m in g["members"]:
			var mp: Vector3 = m["node"].position
			if m["state"] == "down" or not m["node"].visible or mp.distance_to(sp) > FIGHT_R:
				continue
			var d := mp.distance_to(from)
			if d < bd:
				bd = d
				best = {"g": g, "m": m}
	return best


## Nearest visible ally (guard or sena) closer to `pos` than `than` (street._member: who a gang member goes for).
func ally_near(pos: Vector3, than: float) -> Node3D:
	if fr.driving:
		return null
	var best: Node3D = null
	var bd := than - 1.0
	for u in troops + fr.guards:
		var n: Node3D = u["node"]
		var d := n.global_position.distance_to(pos)
		if n.visible and d < bd:
			best = n
			bd = d
	return best


func ally_hit(n: Node3D) -> void:
	for u in troops + fr.guards:
		if u["node"] == n:
			u["t"] = 0.4
			_play(u["anim"], "hit_light", true)
			Audio.sfx("hit_light", -6.0)
			return


# ---------------------------------------------------------------- cars as things you can hit
func _on_punch(hit_pos: Vector3, fwd: Vector3) -> void:
	for c in get_tree().get_nodes_in_group("cars"):
		var to: Vector3 = c.global_position - hit_pos
		to.y = 0.0
		if to.length() < c.spec["len"] / 2.0 + 0.6 and not c.active:
			c.damage(0.08, hit_pos, fwd)   # that side dents (car_damage.gd)
			if c.ai:
				c.bump(fwd * 4.0, randf_range(-1.5, 1.5))
			Audio.sfx("hit_heavy", -3.0)
			fr.rig.shake = maxf(fr.rig.shake, 0.15)
			return


## DAHAAD: cars near Sheru get shoved and dented.
func on_roar(origin: Vector3) -> void:
	for c in get_tree().get_nodes_in_group("cars"):
		var to: Vector3 = c.global_position - origin
		to.y = 0.0
		if to.length() < 10.0 and not c.active:
			c.damage(0.12, c.global_position - to.normalized() * 1.2 + Vector3.UP * 0.7, to.normalized())   # side facing Sheru
			if c.ai:
				c.bump(to.normalized() * 9.0, randf_range(-3.0, 3.0))


## A car blew up (car.explode).
func on_wreck(c) -> void:
	var at: Vector3 = c.global_position
	st.on_roar(at)   # knocks gangs + cops back
	fr.rig.shake = maxf(fr.rig.shake, 0.6)
	Input.vibrate_handheld(250)
	if fr.driving and fr.car == c:
		fr._exit_car()
		fr.player.health = maxf(0.05, fr.player.health - 0.25)
		fr.controls.notify("GAADI KHATAM!  PHONE → MISTRI fixes it", 3.0)
	elif not fr.driving and fr.player.global_position.distance_to(at) < 7.0:
		st._hurt(0.25)
	elif not c.ai and c != suv:
		fr.controls.notify("YOUR %s WAS WRECKED!  PHONE → MISTRI" % (c.spec["name"] if c.spec.get("name", "") != "" else "CAR"), 2.6)
	for o in get_tree().get_nodes_in_group("cars"):   # chain reaction
		if o != c and not o.wrecked and not o.active and o.global_position.distance_to(at) < 7.0:
			var away: Vector3 = (o.global_position - at).normalized()   # the side facing the blast takes it
			get_tree().create_timer(randf_range(0.25, 0.6)).timeout.connect(o.damage.bind(0.6, o.global_position - away * 1.5 + Vector3.UP * 0.7, away))


# ---------------------------------------------------------------- helpers
func _focus() -> Node3D:
	return fr.car if fr.driving else fr.player


func _fwd() -> Vector3:
	var f: Vector3 = -fr.rig.cam.global_transform.basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD


func _put(n: Node3D, p: Vector3) -> void:
	n.global_position = Vector3(p.x, fr.terrain.lift(p.x, p.z), p.z)


func _face(n: Node3D, to: Vector3, delta: float) -> void:
	if Vector2(to.x, to.z).length() > 0.01:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 10.0))


func _play(ap: AnimationPlayer, clip: String, restart := false) -> void:
	if ap == null or not ap.has_animation(clip):
		return
	if restart or ap.current_animation != clip:
		ap.play(clip, 0.12)
		if restart:
			ap.seek(0.0, true)
