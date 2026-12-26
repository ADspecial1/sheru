extends Node
## `-- --screen=freeroam --rich --demo=people`: people, water, guards, airstrip. PC_PART=people|cars|water|jet runs one part
## (they are independent: run them side by side). Prints "[ppl] PASS/FAIL ..." and quits. PC_SHOTS=<dir> saves stills (real window).

var fr
var fails := 0
var _push := Vector2.INF


func _ready() -> void:
	process_priority = 1000
	_run.call_deferred()


func _process(_d: float) -> void:
	if _push != Vector2.INF:
		fr.controls.move = _push


func ok(good: bool, what: String) -> void:
	fails += 0 if good else 1
	print("[ppl] %s %s" % ["PASS" if good else "FAIL", what])


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func until(f: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if f.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return f.call()


func snap(nm: String) -> void:
	var dir := OS.get_environment("PC_SHOTS")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])


## The same moment from outside.
func side(nm: String, off: Vector3, at: Vector3) -> void:
	if OS.get_environment("PC_SHOTS") == "" or DisplayServer.get_name() == "headless":
		return
	var c := Camera3D.new()
	fr.add_child(c)
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	c.look_at_from_position(at + off, at)
	c.current = true
	fr.controls.visible = false
	await get_tree().process_frame
	await snap(nm)
	fr.controls.visible = true
	fr.rig.cam.current = true
	c.queue_free()


func put(p: Vector3, yaw := 0.0) -> void:
	fr.player.global_position = p
	fr.player.velocity = Vector3.ZERO
	fr.player.reset_physics_interpolation()
	fr.rig.yaw = yaw


func _run() -> void:
	await wait(3.0)
	var part := OS.get_environment("PC_PART")
	for p in ["people", "cars", "water", "jet"]:
		if part == "" or part == p:
			await call("_" + p)
	print("[ppl] DONE %s fails=%d" % [part, fails])
	get_tree().quit()


func _walker() -> Dictionary:
	for w in fr.traffic.walkers:
		if w["node"].visible and not w["kid"] and not w["chowk"] and w.get("down", 0) <= 0 and w.get("flee", 0) <= 0 and w.get("mad", 0) <= 0 and w.get("stun", 0) <= 0:
			return w
	return {}


func _punch_at(n: Node3D) -> void:
	put(n.global_position + Vector3(0, 0, 1.4))
	fr.player.model.rotation.y = 0.0
	fr.player.punch()
	await wait(0.2)


func _people() -> void:
	put(Vector3(60, 0.5, 66))
	fr.react.terror = 0.0
	await wait(3.0)
	var w := _walker()
	w["brave"] = false
	await _punch_at(w["node"])
	ok(w.get("hurt", 0) == 1 and fr.street.heat > 0.0, "a punch hurts a passer-by, heat %.2f" % fr.street.heat)
	var at: Vector3 = w["node"].global_position
	await wait(2.0)
	ok(w["node"].global_position.distance_to(at) > 4.0, "the scared one runs (%.1f m)" % w["node"].global_position.distance_to(at))
	fr.react.terror = 0.0
	put(Vector3(-60, 0.5, 66))
	await wait(4.0)
	w = _walker()
	w["brave"] = true
	fr.player.health = 1.0
	await _punch_at(w["node"])
	ok(w.get("mad", 0.0) > 0.0 and not fr.react.fighters().is_empty(), "the brave one gets angry")
	var g0: Array = fr.guards
	fr.guards = []   # alone with him
	ok(await until(func(): return fr.player.health < 1.0, 6.0), "and hits Sheru back, health %.2f" % fr.player.health)
	await side("brave", Vector3(3.2, 1.8, 1.0), fr.player.global_position + Vector3.UP * 1.1)
	fr.guards = g0
	w["hurt"] = 2
	fr.react.strike(w["node"], Vector3.FORWARD)
	ok(w["down"] > 0.0, "third hit: knocked out")
	ok(await until(func(): return w["down"] <= 0.0, 9.0), "and he gets up again")
	fr.react.terror = 0.0
	# villagers
	put(Vector3(2100, 0.5, 1540))
	ok(await until(func(): return not fr.villages.targets().is_empty(), 6.0), "villagers around")
	var v: Dictionary = fr.react._owner_of(fr.villages.targets()[0])[1]
	v["brave"] = true
	g0 = fr.guards
	fr.guards = []
	await _punch_at(v["node"])
	ok(v.get("mad", 0.0) > 0.0, "a villager (%s) fights back" % v["name"])
	v["mad"] = 0.01
	await wait(1.0)
	ok(v.get("flee", 0.0) > 0.0, "then runs")
	fr.guards = g0
	# posts
	var q: Dictionary = fr.react.posted[0]
	put(q["node"].global_position + Vector3(0, 0.5, 6))
	await wait(0.5)
	var home: Vector3 = q["node"].global_position
	fr.guns._shoot(q["node"], Vector3.FORWARD, 1)
	ok(q.get("down", 0.0) > 0.0, "a vendor goes down")
	fr.react.terror = 0.0
	put(Vector3(0, 0.5, 40))
	ok(await until(func(): return q["out"] <= 0.0, 14.0), "is back up")
	await wait(0.8)
	ok(q["node"].global_position.distance_to(home) < 0.2, "and back at his stall")
	ok(fr.villages.npcs.filter(func(n): return n["name"] in fr.villages.CHILDREN and fr.villages.targets().has(n["node"])).is_empty(), "children are never targets")
	# police hit back at one star
	fr.street.heat = 1.0
	fr.street._spawn_cop(fr.player.global_position)
	var c: Dictionary = fr.street.cops[-1]
	c["node"].position = fr.player.global_position + Vector3(0, 0, -1.2)
	fr.street._knock_cop(c)
	fr.street.heat = 1.5
	fr.player.health = 1.0
	c["t"] = 0.0
	g0 = fr.guards
	fr.guards = []
	fr.street.bust = -50.0
	ok(await until(func(): return fr.player.health < 1.0, 6.0), "a punched policeman hits back below 3 stars")
	fr.guards = g0


func _ram(n: Node3D, speed: float) -> void:
	var c = fr.car
	c.global_position = n.global_position + Vector3(0, 0.4, 7)
	c.rotation = Vector3.ZERO
	c.reset_physics_interpolation()
	c.speed = speed


func _cars() -> void:
	var c = fr.cars[0]
	c.global_position = Vector3(60, 0.5, 60)
	put(c.global_position + Vector3(2, 0, 0))
	await wait(3.0)
	fr._enter_car()
	var w := {}
	for o in fr.traffic.walkers:   # one with room behind him
		var q: Vector3 = o["node"].global_position
		if o["node"].visible and not o["kid"] and fr._guard_clear(q, q + Vector3(0, 0, -5)).distance_to(q) > 4.9:
			w = o
	w["froze"] = 2
	w["talk"] = true
	fr.react.under_car(w["node"].global_position)
	fr.car.speed = 15.0
	fr.car.global_position = w["node"].global_position + Vector3(0, 0.3, 1.5)
	fr.car.rotation = Vector3.ZERO
	var at: Vector3 = w["node"].global_position
	ok(await until(func(): return w.get("down", 0.0) > 0.0, 1.5), "a car at 54 km/h knocks a passer-by down")
	await wait(0.25)
	await side("car_hit", Vector3(6, 2.6, -3), fr.car.global_position + Vector3(0, 0.8, -2))
	await wait(0.55)
	ok(w["node"].global_position.distance_to(at) > 1.2, "and throws him %.1f m" % w["node"].global_position.distance_to(at))
	ok(fr.street.heat >= 0.6, "people call the police: %.1f" % fr.street.heat)
	fr.street._spawn_cop(fr.car.global_position)
	var cop: Dictionary = fr.street.cops[-1]
	cop["node"].position = fr.car.global_position - fr.car.global_transform.basis.z * 2.5
	fr.car.speed = 15.0
	ok(await until(func(): return cop["t"] > 0.0, 1.5), "a policeman goes down under the car")
	# story gang
	fr.street.lose_police()
	fr.story.rivals.who = "naag"
	fr.story.rivals._spawn_thug(fr.car.global_position - fr.car.global_transform.basis.z * 3.0, false, "", 3)
	var th: Dictionary = fr.story.rivals.thugs[-1]
	fr.car.speed = 15.0
	ok(await until(func(): return th["hp"] <= 0, 1.5), "so does a rival thug")
	fr.story.rivals.thugs.clear()
	fr.story.rivals.who = ""


func _low() -> float:   # lowest guard against Sheru
	return fr.guards.map(func(g): return g["node"].global_position.y).min()


func _water() -> void:
	var x := 130.0
	put(Vector3(x, 1.2, 575), PI)   # SHERU PIER, walking out over the lake
	await wait(1.0)
	_push = Vector2(0, -1)
	var worst := 9.0
	for i in 12:
		await wait(0.5)
		worst = minf(worst, _low())
	_push = Vector2.ZERO
	ok(fr.player.global_position.z > 595.0 and fr.player.global_position.y > 0.5, "Sheru walked the pier to z %.0f" % fr.player.global_position.z)
	ok(worst > 0.5, "guards stay on the deck (lowest %.2f, deck 0.70)" % worst)
	await snap("pier")
	# a ramp (Sheru Beach)
	var ramp: Node3D = get_tree().get_nodes_in_group("ramps")[0]
	put(ramp.global_position + Vector3(0, 2.0, 0), ramp.rotation.y)
	await wait(1.5)
	var gy: float = fr.guards.map(func(g): return absf(g["node"].global_position.y - fr.footing(g["node"].global_position, fr.player.global_position.y))).max()
	ok(gy < 0.3, "guards stand on what is under them at a ramp (off by %.2f)" % gy)
	# overboard
	put(Vector3(x + 6.0, 2.5, 640), PI)
	ok(await until(func(): return fr.player.swimming, 3.0), "falls in and swims")
	await wait(2.0)
	var off: float = fr.player.global_position.y + Beast.SWIM_DEPTH - fr.coast.water_y(fr.player.global_position.x, fr.player.global_position.z)
	ok(absf(off) < 0.35 and fr.player.anim.current_animation == "tread", "floats at the surface (%.2f), %s" % [off, fr.player.anim.current_animation])
	await snap("tread")
	var p0: Vector3 = fr.player.global_position
	_push = Vector2(0, -1)
	await wait(3.0)
	await side("swim", Vector3(-3.2, 2.6, 0.6), fr.player.global_position + Vector3.UP * 1.2)
	ok(fr.player.global_position.distance_to(p0) > 5.0 and fr.player.anim.current_animation == "swim", "swims %.1f m in 3 s" % fr.player.global_position.distance_to(p0))
	_push = Vector2.ZERO
	ok(fr.guards.all(func(g): return g["node"].has_meta("afloat")), "the guards swim too")
	fr.guns._since_fire = 9.0
	fr._on_button("punch")
	ok(fr.guns._since_fire >= 9.0 and fr.player._punch_t <= 0.0, "no shooting or punching in the water")
	put(Vector3(x + 4.4, fr.player.global_position.y, 620), PI / 2)   # face the pier (-x)
	_push = Vector2(0, -1)
	ok(await until(func(): return fr.player.global_position.y > 0.6 and fr.player.is_on_floor(), 5.0), "climbs onto the pier (y %.2f)" % fr.player.global_position.y)
	_push = Vector2.ZERO
	await wait(3.0)
	ok(_low() > 0.5, "and so do the guards (%.2f)" % _low())
	await snap("climbed")
	# back to the beach on his own feet
	put(Vector3(40, -1.6, 596), 0.0)
	_push = Vector2(0, -1)
	ok(await until(func(): return fr.player.global_position.z < 556.0, 16.0), "swims ashore (z %.0f, y %.2f)" % [fr.player.global_position.z, fr.player.global_position.y])
	_push = Vector2.ZERO
	ok(not fr.player.swimming and fr.player.global_position.y > -0.3, "and walks out")


func _jet() -> void:
	var j = fr.cars.filter(func(c): return c.kind == "jet" and c.title == "LION ONE")[0]
	put(j.global_position + Vector3(4, 0.5, 0))
	await wait(1.5)
	ok(fr._near_car() == j and absf(j.global_position.y) < 0.6, "LION ONE on the airstrip, y %.2f" % j.global_position.y)
	await side("jet_parked", Vector3(-20, 5, -14), j.global_position + Vector3.UP * 2.0)
	fr._enter_car()
	ok(fr.driving and fr.car == j, "Sheru gets in")
	var z0: float = j.global_position.z
	var off := 0.0
	var t := 0.0
	while t < 26.0 and not j.wrecked:
		j.set_controls({"throttle": 1.0, "pitch": 0.55 if j.speed > 41.0 and j.pitch < 0.17 else 0.0, "roll": 0.0, "yaw": 0.0})
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if j.air and off == 0.0:
			off = z0 - j.global_position.z
			print("[ppl] lift-off after %.0f m at %.0f km/h" % [off, j.speed * 3.6])
		if j.air and j.agl > 30.0 and t < 90.0:
			await snap("jet_air")
			break
	ok(off > 0.0 and off < 455.0, "lifts off inside the strip (%.0f of 460 m)" % off)
	ok(not j.wrecked and j.agl > 30.0, "climbs away, %.0f m up" % j.agl)
