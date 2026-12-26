extends Node
## Every gun, checked in the real world: `-- --screen=freeroam --rich --demo=gunplay` (GUN_SHOTS=<dir> also saves stills).
## GUN_PART=1..5 runs one part (1-3: a third of the guns each, 4: hold fire, scope, wheel, melee, hits, 5: people, police, bodyguards, cars), so they can run side by side.
## Held right (both paws, barrel on the aim), fires, reloads, runs dry, switches, hits, wheel, scope. Prints "[gun] PASS/FAIL" and quits.

var guns
var fr
var fails := 0


func _ready() -> void:
	fr = guns.fr
	process_priority = 1000   # after the HUD rewrites controls.move
	_run.call_deferred()
	get_tree().create_timer(100.0, true, false, true).timeout.connect(func():
		print("[gun] FAIL timed out")
		get_tree().quit())


func _input(e: InputEvent) -> void:   # nobody should be here: a real key or click spoils the run
	if not (e is InputEventMouseMotion or e is InputEventScreenDrag):
		print("[gun] outside input: ", e.as_text())
	get_viewport().set_input_as_handled()


var _push := Vector2.INF   # a thumb on the joystick


func _process(_d: float) -> void:
	if _push != Vector2.INF:
		fr.controls.move = _push


func ok(good: bool, what: String) -> void:
	fails += 0 if good else 1
	print("[gun] %s %s" % ["PASS" if good else "FAIL", what])


func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func snap(nm: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.has_environment("GUN_SHOTS"):
		return
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(OS.get_environment("GUN_SHOTS") + "/" + nm + ".png")


## Side camera for the stills: the game's own camera sits behind his back.
func side_shot(nm: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.has_environment("GUN_SHOTS"):
		return
	var cam := Camera3D.new()
	fr.add_child(cam)
	var p: Vector3 = fr.player.global_position + Vector3.UP * 1.3
	var f: Vector3 = guns._facing()
	cam.fov = 45.0
	cam.look_at_from_position(p + f * 2.0 + f.cross(Vector3.UP) * 1.9 + Vector3.UP * 0.4, p + f * 0.3 + Vector3.UP * 0.1)
	cam.current = true
	fr.controls.visible = false
	await wait(0.1)
	await snap(nm)
	fr.controls.visible = true
	fr.rig.cam.current = true
	cam.queue_free()


func _run() -> void:
	get_window().unfocusable = true   # whoever is typing elsewhere must not steer Sheru
	fr.set_process_unhandled_input(false)
	await wait(4.0)
	Game.debug_auto = false
	var gang: Dictionary = fr.street.gangs[0]
	var spot: Vector3 = gang["home"] + Vector3(0, 0.3, 14)
	for id in guns.GUNS:
		if not Game.arsenal["owned"].has(id):
			Game.arsenal["owned"].append(id)
		Game.arsenal["ammo"][id] = 500
	Game.arsenal["clip"] = {}
	fr.money = 90000000
	fr.street.set_physics_process(false)   # the crew stands still while the holds are measured
	fr.street.set_process(false)
	fr.player.global_position = spot
	fr.player.reset_physics_interpolation()
	for gd in fr.guards:   # they would stand in the picture
		gd["node"].process_mode = Node.PROCESS_MODE_DISABLED
		gd["node"].scale = Vector3.ONE * 0.01
	fr.rig.yaw = PI   # look away from the crew: free line of fire
	fr.rig.pitch = -0.05
	var part := int(OS.get_environment("GUN_PART")) if OS.has_environment("GUN_PART") else 0
	var ids: Array = [] if part == 5 else guns.GUNS.keys().filter(func(i): return not guns.THROWN.has(i))
	for k in ids.size():
		var id: String = ids[k]
		if part != 0 and k % 3 != part - 1:
			continue
		var g: Dictionary = guns.GUNS[id]
		print("[gun] %s: moved %.2f m" % [id, fr.player.global_position.distance_to(spot)])
		guns.select(id)
		guns.aiming = true
		await wait(0.9)
		var m: Node3D = guns._gun_model
		var r: float = guns._pose.miss.x
		var l: float = guns._pose.miss.y
		var off := rad_to_deg((-m.global_basis.z).normalized().angle_to(guns._aim_dir))
		ok(guns._gun_node.visible and guns._pose.weight > 0.99 and r < 0.03 and l < 0.03 and off < 4.0, "%s held: right paw %.2f m, left paw %.2f m, barrel off %.1f deg" % [id, r, l, off])
		await snap(id + "_aim")
		guns.aiming = false
		guns._since_fire = 0.0
		await wait(0.35)
		await side_shot(id + "_side")
		guns.aiming = true
		await wait(0.3)
		var a0: int = guns.ammo(id)
		var c0: int = guns.clip(id)
		var cash: int = fr.money
		guns.fire()
		var spent: bool = fr.money == cash - g["cash_shot"] if g.has("cash_shot") else (guns.ammo(id) == a0 - 1 and guns.clip(id) == c0 - 1)
		ok(spent, "%s fires: ammo %d>%d clip %d>%d" % [id, a0, guns.ammo(id), c0, guns.clip(id)])
		await snap(id + "_fire")
		if g.has("clip"):
			Game.arsenal["clip"][id] = 0
			guns._cd = 0.0
			guns.fire()
			ok(guns._reload_t > 0.0 and guns.ammo(id) == a0 - 1, "%s empty clip: reloads, no free shot" % id)
			await wait(g["reload"] * 0.4)
			await snap(id + "_reload")
			await wait(g["reload"] * 0.6 + 0.3)
			ok(guns.clip(id) == g["clip"], "%s reloaded: %s" % [id, guns.ammo_text()])
			Game.arsenal["ammo"][id] = 0
			guns._cd = 0.0
			ok(guns.fire() == false and guns.ammo(id) == 0 and guns.clip(id) == 0, "%s dry: %s" % [id, guns.hud_label()])
			Game.arsenal["ammo"][id] = 500
	if part in [1, 2, 3]:
		_end()
		return
	if part == 5:
		await _town(gang)
		_end()
		return
	# hold FIRE
	guns.select("toofan")
	guns.aiming = true
	Game.arsenal["clip"]["toofan"] = 30
	await wait(0.5)
	fr.controls.held[77] = "punch"
	fr.controls.held["punch"] = 77
	await wait(1.0)
	fr.controls.held.erase("punch")
	fr.controls.held.erase(77)
	var shot: int = 30 - guns.clip("toofan")
	ok(shot >= 5 and shot <= 14, "hold FIRE: %d rounds in 1 s" % shot)
	await wait(0.4)
	var still: int = guns.clip("toofan")
	await wait(0.4)
	ok(guns.clip("toofan") == still, "let go: stops")
	# FIRE without AIM while the joystick pulls sideways: shots stay on the camera line, his feet strafe
	guns.aiming = false
	guns._spray = 0.0
	fr.player.global_position = spot
	fr.player.reset_physics_interpolation()
	fr.rig.yaw = PI
	fr.rig.pitch = -0.3
	await wait(1.0)
	Game.arsenal["clip"]["toofan"] = 30
	fr.controls.held[77] = "punch"
	fr.controls.held["punch"] = 77
	guns.fire()
	var worst := 0.0
	var p0: Vector3 = fr.player.global_position
	for k in 24:
		_push = Vector2(1, 0) if k > 3 else Vector2.ZERO
		await wait(0.05)
		if k > 5:
			var a: Vector3 = guns._aim_dir
			var v: Vector3 = fr.rig.forward_flat()
			worst = maxf(worst, rad_to_deg(Vector2(a.x, a.z).angle_to(Vector2(v.x, v.z)) * signf(Vector2(a.x, a.z).angle_to(Vector2(v.x, v.z)))))
		if k == 18:
			await snap("spray")
			await side_shot("spray_side")
	var side: float = absf((fr.player.global_position - p0).dot(fr.rig.right_flat()))
	_push = Vector2.INF
	fr.controls.held.erase("punch")
	fr.controls.held.erase(77)
	ok(worst < 12.0 and side > 1.0 and guns.clip("toofan") < 26 and fr.controls.cross == 1, "spray while strafing: gun stays within %.0f deg of the crosshair, he moved %.1f m sideways, %d rounds" % [worst, side, 30 - guns.clip("toofan")])
	await wait(1.6)
	ok(not fr.rig.aim and fr.rig.pitch < -0.2, "let go: camera back behind him (pitch %.2f)" % fr.rig.pitch)
	# scope
	guns.select("baaz")
	guns.aiming = true
	await wait(0.8)
	print("[gun] scope state aim=%s scope=%s busy=%s gun=%s" % [guns.aiming, fr.rig.scope, guns._busy(), guns.gun()])
	ok(fr.rig.cam.fov < 20.0 and fr.controls.cross == 2, "sniper scope: fov %.0f" % fr.rig.cam.fov)
	await snap("scope")
	guns.aiming = false
	await wait(1.2)
	ok(is_equal_approx(fr.rig.cam.fov, 70.0) and fr.controls.cross == 0, "scope off: fov %.0f" % fr.rig.cam.fov)
	# wheel: pick by touch, slow time, back to normal
	guns.button("gun_wheel")
	await wait(0.3)
	ok(guns.wheel.visible and Engine.time_scale < 0.5, "wheel opens, time slows")
	await snap("wheel")
	var w = guns.wheel
	var at := func(s: int) -> Vector2: return w.get_viewport_rect().size / 2.0 + Vector2.from_angle(-PI / 2 + s * TAU / 8.0) * w.radius() * 0.7
	ok(range(8).all(func(s): return w.slot_at(at.call(s)) == s), "wheel slices under the finger")
	w.tap(w.slot_at(at.call(1)))
	ok(guns.held() == "pistol", "wheel picks " + guns.held())
	w.tap(1)
	ok(guns.held() == "revolver", "same slice again: " + guns.held())
	w.tap(0)
	ok(guns.held() == "" and not w.visible and Engine.time_scale == 1.0, "fists: closed, time normal")
	# a melee weapon in the street
	Game.owned.append("talwar")
	guns.select("talwar")
	await wait(0.3)
	ok(guns.held() == "talwar" and guns._gun_node != null and guns.gun() == "" and guns.fire() == false, "talwar in hand, the button punches")
	await side_shot("talwar_side")
	# aimed shot hits the one under the crosshair
	guns.select("revolver")
	var foe: Dictionary = gang["members"][0]
	var n: Node3D = foe["node"]
	fr.player.global_position = n.global_position + Vector3(0, 0.3, 10)
	fr.player.reset_physics_interpolation()
	fr.rig.yaw = 0.0
	fr.rig.pitch = -0.05
	guns.aiming = true
	await wait(0.8)
	for k in 30:   # thumb: turn the view on to him
		var d: Vector3 = (guns._chest(n) - fr.rig.cam.global_position).normalized()
		fr.rig.yaw = lerp_angle(fr.rig.yaw, atan2(-d.x, -d.z), 0.5)
		fr.rig.pitch = lerpf(fr.rig.pitch, asin(d.y), 0.5)
		await get_tree().physics_frame
	await wait(0.1)
	ok(guns._aim_at.get("node") != null and fr.controls.cross_hot, "crosshair turns red on an enemy")
	await snap("on_enemy")
	var hp: float = foe["hp"]
	guns.fire()
	await wait(0.2)
	ok(foe["hp"] < hp, "aimed shot lands: hp %.1f>%.1f" % [hp, foe["hp"]])
	# cover: the crew reacts to a raised gun
	fr.street.set_physics_process(true)
	fr.street.set_process(true)
	ok(guns.threat(gang["members"][1]["node"]) or gang["members"].size() < 2, "crew sees the gun")
	# walking while aiming is slower, and he keeps facing the aim
	guns.aiming = true
	fr.player.global_position = spot
	fr.player.reset_physics_interpolation()
	fr.rig.yaw = PI
	await wait(0.4)
	guns.toggle_aim()
	ok(not guns.aiming, "AIM button lets go")
	guns.select("")
	await wait(0.3)
	ok(guns._gun_node == null and guns._pose == null, "gun away")
	await _wall()
	_end()


## Gunfire in the city: passers-by, police, bodyguards, cars.
func _town(gang: Dictionary) -> void:
	for gd in fr.guards:
		gd["node"].process_mode = Node.PROCESS_MODE_INHERIT
		gd["node"].scale = Vector3.ONE
	guns.select("pistol")
	fr.player.global_position = Vector3(20, 0.3, 27)   # city pavement
	fr.player.reset_physics_interpolation()
	await wait(2.0)
	var t = fr.traffic
	var seen: Array = t.walkers.filter(func(w): return w["node"].visible and w["node"].position.distance_to(fr.player.global_position) < 36.0)
	var was := seen.map(func(w): return w["node"].position.distance_to(fr.player.global_position))
	var kids: Array = t.walkers.filter(func(w): return w["kid"]).map(func(w): return w["node"])
	ok(kids.size() > 0 and not kids.any(func(k): return k in guns._bodies()), "no bullet can touch a child (%d kids)" % kids.size())
	guns.fire()
	await wait(0.2)
	ok(seen.size() > 2 and seen.all(func(w): return w["flee"] > 0.0), "%d passers-by run at the shot" % seen.size())
	await wait(1.6)
	await snap("panic")
	var gone := 0
	for i in seen.size():
		gone += int(seen[i]["node"].position.distance_to(fr.player.global_position) > was[i] + 3.0)
	ok(gone >= seen.size() * 0.6, "they get away (%d of %d further off)" % [gone, seen.size()])
	# one passer-by: down, then up
	var ws: Array = t.walkers.filter(func(w): return w["node"] in t.targets())
	if ok_has(ws, "someone to test"):
		var w: Dictionary = ws[0]
		fr.street.heat = 0.0
		guns._shoot(w["node"], Vector3.FORWARD, 1)
		ok(w["down"] > 0.0 and w["ap"].current_animation == "knockdown" and fr.street.heat >= 1.0, "passer-by hit: knocked out, police called (%.1f stars)" % fr.street.heat)
		await wait(6.2)
		ok(w["node"].visible and w["ap"].current_animation in ["getup", "run", "walk"], "and up again: " + w["ap"].current_animation)
	# police: aimed bullet floors one, only one; then the guards take over
	fr.street._clear_cops()
	fr.street.heat = 3.0
	fr.street._spawn_cop(fr.player.global_position)
	fr.street._spawn_cop(fr.player.global_position)
	fr.street.cops[0]["node"].position = fr.player.global_position + Vector3(0, 0, -7)
	fr.street.cops[1]["node"].position = fr.player.global_position + Vector3(1.4, 0, -7)
	var c0: Dictionary = fr.street.cops[0]
	var c1: Dictionary = fr.street.cops[1]
	var o: Vector3 = fr.player.global_position + Vector3.UP * 1.5
	var hit: Dictionary = guns._trace(o, (guns._chest(c0["node"]) - o).normalized(), 30.0)
	ok(hit["node"] == c0["node"], "bullet finds the officer in its way")
	guns._shoot(c0["node"], Vector3.FORWARD, 1)
	ok(c0["t"] > 4.0 and c1["t"] <= 0.0, "he goes down, the one beside him does not")
	guns.hot = 0.0
	fr.street.set_physics_process(true)
	fr.street.set_process(true)
	fr.player.health = 1.0
	var floored := 0
	var brawl := 0
	for k in 60:
		await wait(0.15)
		fr.player.health = 1.0
		fr.street.bust = 0.0
		brawl += int(fr.guards.any(func(g): return g["anim"].current_animation in ["punch1", "punch2", "kick"]))
		floored = maxi(floored, fr.street.cops.filter(func(c): return c["t"] > 0.0 and c != c0).size())
		if k == 20:
			await side_shot("guards_police")
	ok(brawl > 0 and floored > 0, "bodyguards fight the police: %d punching moments, %d officers down at once" % [brawl, floored])
	fr.street.heat = 0.0
	fr.street._clear_cops()
	# gang: guards draw pistols once shots are fired
	fr.player.global_position = gang["home"] + Vector3(0, 0.3, 13)
	fr.player.reset_physics_interpolation()
	await wait(0.5)
	gang["hostile"] = true
	for m in gang["members"]:
		m["state"] = "chase"
	guns.hot = 10.0
	var drawn := false
	for k in 40:
		await wait(0.1)
		guns.hot = 10.0
		fr.player.health = 1.0
		if fr.guards.any(func(g): return g.has("gun") and g["gun"].visible) and not drawn:
			drawn = true
			await wait(0.4)
			await side_shot("guards_guns")
	var hurt: int = gang["members"].filter(func(m): return m["state"] == "down" or m["hp"] < 1.0).size()
	ok(drawn and hurt > 0, "bodyguards draw pistols on a gang: %d hit" % hurt)
	# head and body
	fr.street._reset_gang(gang)
	var b: Dictionary = gang["members"][1]
	b["hp"] = 1.0   # the gangs are tougher than this now (street.gd GANGS "hp")
	var hp: float = b["hp"]
	guns._shoot(b["node"], Vector3.FORWARD, 1)
	var body: float = hp - b["hp"]
	guns._shoot(b["node"], Vector3.FORWARD, 1, true)
	ok(is_equal_approx(body, 0.34) and b["state"] == "down", "body shot %.2f, head shot finishes him" % body)
	# cars: a real aimed ray, dents, then boom
	var car = get_tree().get_nodes_in_group("cars").filter(func(c): return not c.ai and not c.active and not c.wrecked and c.visible)[0]
	fr.street.heat = 0.0
	fr.player.global_position = car.global_position + car.global_basis.x * 6.0 + Vector3.UP * 0.3
	fr.player.reset_physics_interpolation()
	await wait(0.4)
	var from: Vector3 = fr.player.global_position + Vector3.UP * 1.4
	var h: Dictionary = guns._trace(from, (car.global_position + Vector3.UP * 0.7 - from).normalized(), 30.0)
	ok(h["body"] == car, "bullet meets the car body")
	guns._shoot_car(car, h["point"], (h["point"] - from).normalized(), 0.05)
	ok(car.hp < 1.0 and car.dmg._decals.size() > 0, "bullet dents it: health %.2f" % car.hp)
	for k in 8:
		guns._shoot_car(car, h["point"], (h["point"] - from).normalized(), 0.05)
	await side_shot("car_shot")
	var n := 9
	while not car.wrecked and n < 80:
		guns._shoot_car(car, h["point"], (h["point"] - from).normalized(), 0.05)
		n += 1
	ok(car.wrecked and n > 12, "blows up after %d pistol bullets" % n)
	await wait(0.3)
	await snap("car_boom")


func ok_has(a: Array, what: String) -> bool:
	if a.is_empty():
		ok(false, what)
	return not a.is_empty()


## The gun shop's back wall and the lane behind it.
func _wall() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cam := Camera3D.new()
	fr.add_child(cam)
	var c: Vector3 = guns.SHOP_POS
	fr.player.global_position = c + Vector3(-4, 0.3, 5)
	fr.player.reset_physics_interpolation()
	cam.look_at_from_position(c + Vector3(-1.5, 3.0, 0), c + Vector3(8, 2.6, 0))
	cam.current = true
	fr.controls.visible = false
	await wait(0.8)
	await snap("wall")
	var r: Vector3 = guns.RANGE_POS
	cam.look_at_from_position(r + Vector3(-3, 3.2, 0), r + Vector3(15, 1.5, 0))
	await wait(0.4)
	await snap("lane")


func _end() -> void:
	print("[gun] DONE fails=%d" % fails)
	get_tree().quit()
