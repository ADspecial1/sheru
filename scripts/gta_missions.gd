extends Node
## G6 "missions that feel like GTA": story steps for story_runner.gd (packs in stories/*.json).
##   call    {who, kind, text, voice?}        SHER PHONE rings, caller card + line
##   intro   {place | x,z, secs, title?}      short orbit cam with cinema bars
##   van     {place | x,z, kind?, name?}      park the vehicle to steal (put it before its intro shot)
##   steal   {place | x,z, kind?, name?, stars?}  a vehicle to take; getting in sets off the alarm (stars)
##   lose    {}                               shake the police (WANTED = 0) in that vehicle
##   deliver {place | x,z, name?}             bring it there (no stars on you)
##   convoy  {route: [[x,z]...], cars: [kinds]}  spawn a convoy at route[0] (first car = the VIP)
##   escort  {attack?: "bhalu", every?: 10}   drive the convoy to the end; rivals hit it when Sheru is far
## Fails (vehicle / VIP car wrecked, busted, left behind) go through story_runner.fail(), which offers RETRY.

const CarScript := preload("res://scripts/car.gd")
var st     # story_runner
var fr
var van = null
const ChaseScript := preload("res://scripts/chase.gd")
var chor = null   # step "chase": CHHAT PE CHOR rooftop thief (chase.gd)
var convoy: Array = []
var route: Array = []
var _ri := 0
var _carrot: Node3D
var _goal := Vector3.ZERO
var _goal_tag: Label3D
var _cam: Camera3D
var _cam_t := 0.0
var _cam_secs := 0.0
var _cam_at := Vector3.ZERO
var _away := 0.0
var _hit_t := 0.0
var _hit_every := 10.0
var _reason := ""
var _retry := {}
var _retry_until := 0.0


func setup(story) -> void:
	st = story
	fr = story.fr
	fr.controls.button_pressed.connect(_on_btn)
	if "--demo=g6" in Game.args():
		set_meta("demo", true)
	if "--demo=chor" in Game.args():   # CHHAT PE CHOR rooftop chase self-test (chase.gd)
		ChaseScript.demo_start(self)


# ---------------------------------------------------------------- steps
## SHER PHONE call: ring + caller card + the line. Returns how long the step waits.
func call_in(s: Dictionary) -> float:
	Audio.sfx("ring", 0.0, 0.0)
	var text := str(s.get("text", ""))
	var clip := Audio.voice(str(s["voice"])) if s.has("voice") else 0.0
	if clip <= 0.0:
		Audio.speak(text)
	var secs := maxf(maxf(float(s.get("secs", 0.0)), clip - 0.4), 1.5 + text.length() * 0.06) + 1.0
	fr.controls.caller = {"name": str(s.get("who", "")), "kind": str(s.get("kind", "")), "until": fr.controls._time + secs}
	fr.controls.subtitle(str(s.get("who", "")), text, secs)
	return secs


## Orbit shot of `at` with cinema bars. Returns the step time.
func intro(at: Vector3, secs: float, title := "") -> float:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 55
		fr.add_child(_cam)
	_cam_at = at
	_cam_t = 0.0
	_cam_secs = secs
	_cam.current = true
	fr.controls.cinema = true
	if title != "":
		fr.controls.banner(title.to_upper(), "", secs, 2)
	_orbit()
	return secs


func _orbit() -> void:
	var a := 0.6 + _cam_t / maxf(_cam_secs, 0.1) * 0.9
	_cam.global_position = _cam_at + Vector3(cos(a) * 14.0, 6.0 - _cam_t * 0.6, sin(a) * 14.0)
	_cam.look_at(_cam_at + Vector3.UP * 1.0)


func _intro_end() -> void:
	_cam_secs = 0.0
	if _cam:
		_cam.current = false
	fr.rig.cam.current = true
	fr.controls.cinema = false


func _car(kind: String, at: Vector3, dir: Vector3, label := "", col := Color(1, 0.85, 0.35)):
	var c := CharacterBody3D.new()
	c.set_script(CarScript)
	c.kind = kind
	c.position = Vector3(at.x, 0.6, at.z)
	c.rotation.y = atan2(-dir.x, -dir.z)   # cars face -Z
	fr.add_child(c)
	fr.rig.exclude(c)
	if label != "":
		var l := Label3D.new()
		l.text = label
		l.font_size = 56
		l.outline_size = 12
		l.modulate = col
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position.y = 3.0
		c.add_child(l)
	return c


func _waypoint(p: Vector3) -> void:
	fr.controls.waypoint = p
	fr.controls.has_wp = true
	fr._set_waypoint()


func _tag(p: Vector3, text: String) -> void:
	if _goal_tag == null:
		_goal_tag = Label3D.new()
		_goal_tag.font_size = 90
		_goal_tag.outline_size = 16
		_goal_tag.modulate = Color(1, 0.85, 0.35)
		_goal_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		fr.add_child(_goal_tag)
	_goal_tag.text = text
	_goal_tag.global_position = p + Vector3.UP * 5.0
	_goal_tag.visible = true


## Condition steps start here (story_runner._next).
func begin(s: Dictionary) -> void:
	match str(s.get("do", "")):
		"chase":
			chor = ChaseScript.new()
			fr.add_child(chor)
			chor.start(self, s)
		"steal":
			if van == null:
				van_spawn(s)
			_waypoint(van.global_position)
		"deliver":
			_goal = st.place(s)
			_waypoint(_goal)
			_tag(_goal, str(s.get("name", "SHER GODOWN")))
		"escort":
			_ri = 1
			_away = 0.0
			_hit_every = float(s.get("every", 10.0))
			_hit_t = _hit_every
			_waypoint(route[-1])
			_tag(route[-1], str(s.get("name", "SHAADI HALL")))
			if s.has("attack"):
				st.rivals.hunt(str(s["attack"]), int(s.get("count", 3)), int(s.get("cars", 1)))
				fr.controls.notify("%s IS COMING FOR THE BARAAT!" % str(s["attack"]).to_upper(), 2.5, 2)


func van_spawn(s: Dictionary) -> void:
	van = _car(str(s.get("kind", "traffic_delivery")), st.place(s) + Vector3(0, 0, 6), Vector3.RIGHT, str(s.get("name", "CASH VAN")))
	fr.cars.append(van)   # freeroam only lets Sheru into cars on this list


## Take the mission vehicle away: never leave freeroam.car pointing at a freed car.
func _van_gone(secs: float) -> void:
	var v = van
	van = null
	if fr.driving and fr.car == v:
		fr._exit_car()
	fr.cars.erase(v)
	if fr.car == v:
		fr.car = fr.cars[0]
	get_tree().create_timer(secs).timeout.connect(v.queue_free)


func convoy_spawn(s: Dictionary) -> void:
	route = []
	for p in s.get("route", []):
		route.append(Vector3(float(p[0]), 0, float(p[1])))
	if route.size() < 2:
		push_warning("convoy: route needs 2+ points")
		return
	var dir: Vector3 = (route[1] - route[0]).normalized()
	var kinds: Array = s.get("cars", ["limo", "suv", "suv"])
	for i in kinds.size():
		var c = _car(str(kinds[i]), route[0] - dir * 11.0 * i, dir, str(s.get("vip", "DULHE KI GAADI")) if i == 0 else "")
		c.chase_top = 12.0
		convoy.append(c)
	_carrot = Node3D.new()
	fr.add_child(_carrot)


func done(s: Dictionary) -> bool:
	var me: Vector3 = fr.car.global_position if fr.driving else fr.player.global_position
	match str(s.get("do", "")):
		"chase":
			return chor != null and chor.caught
		"steal":
			if van and fr.driving and fr.car == van:
				fr.street.heat = maxf(fr.street.heat, float(s.get("stars", 3)))
				fr.street._calm = 0.0
				fr.controls.notify("ALARM!  THE COPS ARE COMING", 2.5, 2)
				Audio.sfx("siren", -2.0, 0.0)
				return true
		"lose":
			if fr.street.heat <= 0.0:
				fr.controls.notify("COPS LOST!", 2.0, 2)
				return true
		"deliver":
			if van and van.global_position.distance_to(_goal) < 9.0:
				if fr.street.heat > 0.0:
					fr.controls.notify("LOSE THE COPS FIRST!", 1.0, 1, "deliver")
					return false
				_van_gone(1.0)
				if _goal_tag:
					_goal_tag.visible = false
				return true
		"escort":
			if _ri >= route.size():
				st.rivals.call_off()
				st._fireworks(route[-1] + Vector3(0, 0, -20))
				for c in convoy:
					c.chase = null
				if _goal_tag:
					_goal_tag.visible = false
				return true
	return false


# ---------------------------------------------------------------- per frame
func _process(delta: float) -> void:
	if has_meta("demo"):
		_demo(delta)
	if _cam_secs > 0.0:
		_cam_t += delta
		_orbit()
		if _cam_t >= _cam_secs:
			_intro_end()
	if fr.controls.story_pills.size() > 0 and fr.controls._time > _retry_until:
		fr.controls.story_pills = []
	if not st.running():
		return
	if van and (van.wrecked or fr.street.jail_t > 0.0):
		fail("THE CASH VAN IS GONE" if van.wrecked else "BUSTED WITH THE CASH")
		return
	if convoy.is_empty() or _carrot == null:
		return
	var lead = convoy[0]
	if lead.wrecked:
		fail("THE DULHA'S CAR WAS WRECKED")
		return
	var me: Vector3 = fr.car.global_position if fr.driving else fr.player.global_position
	var d_me: float = me.distance_to(lead.global_position)
	if _ri < 1:
		return   # convoy parked until the escort step
	if d_me > 90.0:
		_away += delta
		if _away > 8.0:
			fail("YOU LEFT THE BARAAT ALONE")
			return
	else:
		_away = 0.0
	# the lead drives towards a carrot 18 m ahead on the route; it waits for Sheru (> 45 m = stop)
	if _ri < route.size():
		var to: Vector3 = route[_ri] - lead.global_position
		to.y = 0.0
		if to.length() < 12.0:
			_ri += 1
		else:
			_carrot.global_position = lead.global_position + to.normalized() * minf(18.0, to.length())
		lead.chase = _carrot if d_me < 45.0 else null
	for i in range(1, convoy.size()):
		convoy[i].chase = convoy[i - 1]
	# Bhalu Sena takes shots at the VIP car while Sheru isn't close
	_hit_t -= delta
	if _hit_t <= 0.0:
		_hit_t = _hit_every
		if d_me > 25.0:
			var side: Vector3 = lead.global_transform.basis.x * (1.0 if randf() < 0.5 else -1.0)
			lead.damage(0.12, lead.global_position + side * 1.2 + Vector3.UP * 0.7, -side)
			fr.controls.notify("THEY'RE HITTING THE DULHA'S CAR!  STAY CLOSE", 2.2, 2)


func fail(reason: String) -> void:
	_reason = reason
	st.fail()


## story_runner.fail() calls this first (pack still set): reason banner + RETRY pill.
func on_fail(pack_id: String, pack: Dictionary, mission: int) -> void:
	if OS.is_debug_build():
		print("[g6] mission failed: ", _reason)
	fr.controls.banner("MISSION FAILED", _reason, 3.0, 3)
	_reason = ""
	_retry = {"story": {"id": pack_id, "pack": pack}, "mission": mission}
	_retry_until = fr.controls._time + 15.0
	fr.controls.story_pills = [["retry", "", "RETRY", true]]


func _on_btn(id: String) -> void:
	if id == "retry" and not _retry.is_empty():
		fr.controls.story_pills = []
		st.start(_retry["story"], _retry["mission"])
		_retry = {}


## Mission passed: payout card (₹ + respect).
func payout(title: String, cash: int, respect: int) -> void:
	Game.respect += respect
	fr.controls.payout = {"title": title.to_upper(), "cash": cash, "respect": respect, "until": fr.controls._time + 4.5}
	Audio.sfx("coin", 0.0)


## Everything this mission spawned goes (story_runner.stop()). The convoy rolls off for a few seconds first.
func clear() -> void:
	if chor:
		chor.queue_free()
		chor = null
	if _cam_secs > 0.0:
		_intro_end()
	if van:
		_van_gone(4.0)
	for c in convoy:
		c.chase = null
		get_tree().create_timer(6.0).timeout.connect(c.queue_free)   # not on freeroam.cars: Sheru can't be in one
	convoy.clear()
	route = []
	_ri = 0
	if _carrot:
		_carrot.queue_free()
		_carrot = null
	if _goal_tag:
		_goal_tag.visible = false


# ---------------------------------------------------------------- `--screen=freeroam --demo=g6 [--part=escort|retry]` (no --auto)
var _dt := 0.0
var _dstep := 0
var _dlog := 0.0
var _punch_t := 0.0


func _put(p: Vector3) -> void:
	fr.player.global_position = Vector3(p.x, p.y + 0.6, p.z)
	fr.player.reset_physics_interpolation()


func _drive(c) -> void:   # as a player does: walk up, press CAR
	_put(c.global_position + c.global_transform.basis.x * 2.5)
	if fr._near_car() == c:
		fr.car = c
		fr._on_button("car")


func _demo(delta: float) -> void:
	_dt += delta
	_dlog -= delta
	fr.player.health = 1.0
	var story := {}
	for x in Cloud.stories:
		if x["id"] == "builtin_sher_kaam":
			story = x
	var s: Dictionary = st.pack["missions"][st.mission]["steps"][st.step] if st.running() else {}
	if _dlog <= 0.0:
		_dlog = 1.0
		print("[g6] t=%.0f run=%s m=%d step=%d do=%s heat=%.1f van=%s ri=%d/%d lead_hp=%.2f rivals=%d money=%d respect=%d pills=%s" % [_dt, st.running(), st.mission, st.step, s.get("do", "-"),
			fr.street.heat, van != null, _ri, route.size(), convoy[0].hp if not convoy.is_empty() else -1.0, st.rivals.left(), fr.money, Game.respect, fr.controls.story_pills.size()])
	match _dstep:
		0:
			if _dt > 1.0 and not story.is_empty():
				Engine.time_scale = 3.0   # fit a phase in ≤160 movie frames
				Engine.max_physics_steps_per_frame = 32   # else the 8-step cap slows the sim
				if "--part=escort" in Game.args():
					st.start(story, 1)
					_dstep = 2
				else:
					st.start(story, 0)
					_dstep = 3 if "--part=retry" in Game.args() else 1
		1:   # heist: walk-on steps
			match s.get("do", ""):
				"goto":
					_put(st.place(s))
				"steal":
					if van:
						_drive(van)
				"lose":
					pass   # parked under 3 cop cars for 5 s: must survive that
					if _dt > 0.0 and fr.street.heat > 0.0 and not has_meta("lose_t"):
						set_meta("lose_t", _dt)
					if has_meta("lose_t") and _dt - get_meta("lose_t") > 5.0:   # pretend we shook them
						fr.street.heat = 0.0
						fr.street._clear_cops()
				"deliver":
					van.global_position = _goal + Vector3(0, 0.6, 3)
					van.reset_physics_interpolation()
			if not st.running() and _dt > 5.0:
				print("[g6] HEIST DONE money=%d respect=%d" % [fr.money, Game.respect])
				st.start(story, 1)
				_dstep = 2
		2:   # escort: Sheru stays beside the lead car
			if s.get("do", "") == "goto":
				_put(st.place(s))
			elif not convoy.is_empty() and _ri >= 1:
				var l = convoy[0]
				_put(l.global_position - l.global_transform.basis.z * -6.0 + l.global_transform.basis.x * 4.0)
				_punch_t -= delta
				if _punch_t <= 0.0:   # fight the Bhalu Sena off like a player: their ring round Sheru blocks the baraat
					_punch_t = 0.4
					for t in st.rivals.thugs:
						if t["hp"] > 0:
							fr.player.punched.emit(t["node"].global_position, Vector3.FORWARD)
							break
			if not st.running():
				print("[g6] ESCORT DONE money=%d respect=%d" % [fr.money, Game.respect])
				st.start(story, 0)
				_dstep = 3
		3:   # fail + retry: blow up the van once Sheru is in it
			if s.get("do", "") == "goto":
				_put(st.place(s))
			elif s.get("do", "") == "steal" and van:
				van.explode()
			if not st.running() and fr.controls.story_pills.size() > 0:
				print("[g6] FAILED, retry pill shown; pressing RETRY")
				_on_btn("retry")
				print("[g6] RETRY running=%s mission=%d step=%d" % [st.running(), st.mission, st.step])
				_dstep = 4
