extends Node
## Owner bug list 2026-12-23, checked in the real world (`--screen=freeroam --auto --demo=h2`, real window, ~45 s).
## Prints "[h2] PASS/FAIL ..." and quits. Hooked from wasted.gd.

const CarScript := preload("res://scripts/car.gd")
var fr
var fails := 0


func setup(freeroam) -> void:
	fr = freeroam
	process_priority = 1000   # after the HUD rewrites controls.move
	_run.call_deferred()
	get_tree().create_timer(75.0).timeout.connect(func():   # a broken check never hangs the machine
		print("[h2] FAIL timed out")
		get_tree().quit())


var _hold := Vector2.INF
func _process(_d: float) -> void:
	if _hold != Vector2.INF:
		fr.controls.move = _hold


func ok(good: bool, what: String) -> void:
	fails += 0 if good else 1
	print("[h2] %s %s" % ["PASS" if good else "FAIL", what])


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func put(p: Vector3) -> void:
	fr.player.global_position = p
	fr.player.reset_physics_interpolation()


## Sideways drift (m) of the gold car over 3 s of full gas from a straight start.
func drift(c) -> float:
	c.global_position = Vector3(-60, 0.6, 57.4)
	c.rotation = Vector3(0, -PI / 2, 0)
	c.speed = 0.0
	c._steer = 0.0
	c.reset_physics_interpolation()
	_hold = Vector2(0, -1)
	await wait(3.0)
	_hold = Vector2.ZERO
	return c.global_position.z - 57.4


## AUTO graphics steps: draws, shadow and view distance per level, with a still of each (H2_SHOTS=<dir>).
func _saver() -> void:
	var draws := []
	for n in [0, 1, 2, 0]:
		Game._saver(n)
		await wait(3.0)
		draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		print("[h2] saver %d: draws %d, shadow %s, view %.0f m" % [n, draws[-1], fr._sun.shadow_enabled, fr.rig.cam.far])
		if OS.has_environment("H2_SHOTS"):
			get_viewport().get_texture().get_image().save_png(OS.get_environment("H2_SHOTS") + "/s%d_%d.png" % [draws.size(), n])
	ok(draws[2] < draws[0] and fr._sun.shadow_enabled and fr.rig.cam.far > 600.0, "saver cuts draws %d to %d and gives everything back" % [draws[0], draws[2]])
	print("[h2] DONE fails=%d" % fails)
	get_tree().quit()


## Chota Sheru: every activity + pills + the quiz, with a still of each (H2_SHOTS=<dir>).
func _chota() -> void:
	var c = fr.guns.chota
	put(Vector3(-26, 1, -23))
	await wait(2.5)
	ok(c.node != null and c.act == "phone", "son is home, on the phone")
	put(c.node.global_position + Vector3(1.6, 0.3, 1.2))
	c._busy = 0.0
	await wait(0.5)
	await _snap("0_pill")
	ok(c.pills().keys() == ["gun_son_open"], "one pill: %s" % [c.pills().values()])
	fr._on_button("gun_son_open")
	await wait(1.0)
	await _snap("1_phone")
	ok(_press(c, "study") and c.act == "study", "card sends him to the books")
	await wait(1.5)
	await _snap("2_talk")
	await wait(7.0)
	c._busy = 0.0
	await wait(0.2)
	await _snap("3_study")
	var m0: int = Game.chota["marks"]
	_press(c, "quiz")
	await wait(0.4)
	await _snap("4_quiz")
	ok(_press(c, "a%d" % c._quiz[2].find(c._quiz[0] * c._quiz[1])) and int(Game.chota["marks"]) > m0, "right answer raises marks %d to %d" % [m0, Game.chota["marks"]])
	c._busy = 0.0
	await wait(0.2)
	_press(c, "play")
	await wait(3.0)
	await _snap("5_play")
	fr.game_minutes = 23.0 * 60.0
	await wait(1.5)
	await _snap("6_sleep")
	ok(c.act == "sleep", "asleep at night")
	_press(c, "close")
	ok(not c.ui.visible and fr.controls.visible and fr.rig.cam.current, "X gives the game back")
	fr.game_minutes = 12.0 * 60.0
	c._nagged = true
	c._go("study", true)
	c._t = 30.0
	put(Vector3(-26, 1, -36))   # Papa leaves the room
	await wait(1.0)
	ok(c.act == "phone", "alone, he sneaks back to the phone")
	print("[h2] DONE fails=%d" % fails)
	get_tree().quit()


## A real tap on a card of the panel.
func _press(c, id: String) -> bool:
	if not c.ui._btns.has(id):
		print("[h2] no card ", id, " in ", c.ui._btns.keys())
		return false
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = (c.ui._btns[id] as Rect2).get_center()
		e.pressed = down
		c.ui._input(e)
	return true


func _snap(nm: String) -> void:
	if DisplayServer.get_name() == "headless":   # no pictures there
		return
	await get_tree().process_frame   # not frame_post_draw: a covered window never draws, the check would hang
	RenderingServer.force_draw(false)   # or it hands back an old frame
	if OS.has_environment("H2_SHOTS"):
		get_viewport().get_texture().get_image().save_png(OS.get_environment("H2_SHOTS") + "/" + nm + ".png")


func _run() -> void:
	await wait(4.0)
	Game.debug_auto = false
	if "--demo=saver" in Game.args():
		await _saver()
		return
	if "--demo=chota" in Game.args():
		await _chota()
		return
	if "--demo=map" in Game.args():
		await _map()
		print("[h2] done, fails ", fails)
		get_tree().quit()
		return
	if "--demo=feet" in Game.args():
		await _feet()
		return
	if "--demo=world" in Game.args():
		await _world()
		return
	# guards: walk 3 s, none ahead of Sheru
	put(Vector3(-60, 1, 57))
	_hold = Vector2(0, -0.7)
	await wait(4.0)
	var ahead := -99.0
	for g in fr.guards:
		ahead = maxf(ahead, (g["node"].global_position - fr.player.global_position).dot(fr._guard_fwd))
	ok(ahead < 0.6, "guards left / right / behind (furthest ahead %.1f m)" % ahead)
	await _front("walk")
	# stamina
	fr.player.stamina = 1.0
	fr.controls.sprint_on = true
	await wait(4.0)
	await _front("run")
	fr.controls.sprint_on = false
	_hold = Vector2.ZERO
	ok(fr.player.stamina > 0.7, "stamina after a 5 s sprint: %.2f" % fr.player.stamina)
	# party: gate, street, hall = off; pool lawn on foot = on
	for t in [["street", Vector3(20, 1, 20), false], ["gate", Vector3(0, 1, 8), false], ["pool", fr.palace.root.global_position + Vector3(36, 1, 4), true]]:
		put(t[1])
		await wait(0.4)
		ok(fr._party_music == t[2], "party music at the %s = %s" % [t[0], fr._party_music])
	# walkers: body faces its motion, feet match the ground speed
	put(Vector3(60, 1, 57))
	await wait(1.5)
	var from := []   # [walker, position] (a changing Dictionary is no good as a key)
	for w in fr.find_children("*", "Node", true, false).filter(func(n): return n.name == "Traffic")[0].walkers:
		if w["node"].visible and not w["talk"] and w["dodge"] <= 0.0:
			from.append([w, w["node"].global_position])
	await wait(0.5)
	var bad := 0
	for e in from:
		var w: Dictionary = e[0]
		var d: Vector3 = w["node"].global_position - e[1]
		if d.length() < 0.2 or d.length() > 2.0:   # turned round / recycled
			continue
		var clip_v: float = w["ap"].speed_scale * 1.6 * (0.6 if w["kid"] else 1.0)
		if (-w["node"].global_basis.z).normalized().dot(d.normalized()) < 0.7 or absf(clip_v - d.length() / 0.5) > 0.6:
			bad += 1
			print("[h2]   kid=%s clip=%s x%.2f moved=%.2f m facing=%.2f scale=%.2f" % [w["kid"], w["ap"].current_animation, w["ap"].speed_scale, d.length(), (-w["node"].global_basis.z).normalized().dot(d.normalized()), w["node"].global_basis.get_scale().x])
	ok(bad == 0 and from.size() > 3, "pedestrians walk forwards, feet in step (%d checked, %d bad)" % [from.size(), bad])
	# gold car: straight when clean, still straight with a scraped side; a held button lets go when the phone opens
	var c = fr.cars.filter(func(x): return x.kind == "supercar")[0]
	put(c.global_position + Vector3(1.5, 0.5, 0))
	fr.car = c
	fr._enter_car()
	await wait(0.5)
	ok(absf(await drift(c)) < 0.15, "gold car, clean: drifts %.2f m in 3 s" % (c.global_position.z - 57.4))
	c.dmg.zone.right = 0.6
	ok(absf(await drift(c)) < 0.15, "gold car, scraped right side: drifts %.2f m in 3 s" % (c.global_position.z - 57.4))
	c.dmg.zone.right = 1.0
	var vh = fr.find_children("*", "Control", true, false).filter(func(n): return n.get_script() and n.get_script().resource_path.ends_with("vehicle_hud.gd"))
	vh = vh[0] if vh.size() else fr.controls.get_parent().get_children().filter(func(n): return n.get_script() and n.get_script().resource_path.ends_with("vehicle_hud.gd"))[0]
	vh._touch[0] = "right"
	fr.controls.phone_open = true
	await wait(0.2)
	fr.controls.phone_open = false
	ok(not vh.pressed("right"), "RIGHT lets go when the phone opens")
	# speeds + sleeping cars
	ok(is_equal_approx(CarScript.KINDS["sonesher"]["speed"], 70.0) and absf(CarScript.KINDS["limo"]["speed"] * 3.6 - 110.0) < 1.0, "limo 110 km/h, best car 252 km/h")
	var asleep := 0
	var all := 0
	for n in fr.get_children():
		if n is CharacterBody3D and n.get_script() == CarScript:
			all += 1
			asleep += int(n._asleep(0.0))
	ok(asleep > all / 2, "%d of %d cars on the cheap path" % [asleep, all])
	print("[h2] DONE fails=%d" % fails)
	get_tree().quit()


## Stills of Sheru from the front and the side while he moves (H2_SHOTS=<dir>).
func _front(nm: String) -> void:
	if not OS.has_environment("H2_SHOTS"):
		await wait(1.0)
		return
	var cam := Camera3D.new()
	cam.fov = 40
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fr.add_child(cam)
	cam.current = true
	fr.controls.visible = false
	for i in 4:
		var f: Vector3 = fr._guard_fwd
		var side := f.cross(Vector3.UP)
		for k in 15:
			var p: Vector3 = fr.player.global_position + Vector3(0, 1.2, 0)
			cam.look_at_from_position(p + [f * 4.2 + side, f * 3.0 + side * 3.0, side * 4.0, side * 2.5 - f * 3.2][i], p)
			await get_tree().process_frame
		await _snap("%s%d" % [nm, i])
	fr.controls.visible = true
	fr.rig.cam.current = true
	cam.queue_free()


## Do the soles stand on what is drawn? Close stills at typical places (`--demo=feet`, H2_SHOTS=<dir>).
func _feet() -> void:
	var cam := Camera3D.new()
	cam.fov = 30
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fr.add_child(cam)
	for t in [["street", Vector3(20, 1, 20)], ["road", Vector3(-45, 1, 20)], ["pool", fr.palace.root.global_position + Vector3(36, 1, 4)], ["hall", Vector3(-26, 1, -23)], ["gate", Vector3(0, 1, 8)], ["park", Vector3(60, 1, 57)]]:
		put(t[1])
		await wait(1.2)
		cam.current = true
		var p: Vector3 = fr.player.global_position
		cam.look_at_from_position(p + Vector3(1.2, 0.5, 2.6), p + Vector3(0, 0.25, 0))
		await wait(0.2)
		await _snap(t[0])
		var sk: Skeleton3D = fr.player.model.find_children("*", "Skeleton3D", true, false)[0]
		var fy := 9.0
		for i in sk.get_bone_count():
			if sk.get_bone_name(i).ends_with("Foot"):
				fy = minf(fy, (sk.global_transform * sk.get_bone_global_pose(i)).origin.y)
		var hit: Dictionary = fr.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN * 2.0, 0xFFFFFFFF, [fr.player.get_rid()]))
		ok(absf(p.y - hit.get("position", Vector3.ZERO).y) < 0.03 and (not t[0] in ["hall", "gate"] or p.y > 0.08), "stands on the drawn floor: " + t[0])
		print("[h2] feet %s: body y %.3f, floor %.3f, ankle %.3f, model scale %.2f" % [t[0], p.y, hit.get("position", Vector3.ZERO).y, fy, fr.player.model.scale.x])
	# jump and roar: real clips, back to normal afterwards
	fr.controls.visible = false
	put(Vector3(60, 1, 57))   # open junction: the follow camera must not be squeezed into him
	await wait(1.0)
	for g in fr.guards:
		g["node"].scale = Vector3.ONE * 0.01   # out of the picture
	var y0: float = fr.player.global_position.y
	var top := 0.0
	var seen := {}
	for act in ["jump", "roar"]:
		fr._on_button(act)
		for i in 12:
			for k in 5:
				await get_tree().physics_frame
				top = maxf(top, fr.player.global_position.y - y0)
				seen[fr.player.anim.current_animation] = true
			var p2: Vector3 = fr.player.global_position
			cam.look_at_from_position(Vector3(p2.x + 2.2, y0 + 1.5, p2.z + 5.0), Vector3(p2.x, y0 + 1.5, p2.z))
			await _snap("z_%s%d" % [act, i])
		await wait(1.2)
	ok(top > 1.1 and top < 1.8, "jump height %.2f m" % top)
	ok(seen.has("jump") and seen.has("land") and seen.has("roar"), "clips played: %s" % [seen.keys()])
	ok(fr.player.model.scale == Vector3.ONE and fr.player.anim.current_animation == "idle_casual" and Engine.time_scale == 1.0, "back to normal after the roar")
	print("[h2] DONE fails=%d" % fails)
	get_tree().quit()


func _finger(at: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = 3
	t.position = at
	t.pressed = down
	fr.controls._input(t)


func _map_tap(at: Vector2) -> void:
	_finger(at, true)
	_finger(at, false)
	await wait(0.25)


## The map, with real touches (`--demo=map`, H2_SHOTS=<dir>).
func _map() -> void:
	var c = fr.controls
	await wait(2.0)
	put(Vector3(20, 0.3, 60))
	await wait(1.0)
	await _map_shot("mini")
	await _map_tap(c._minimap_c())
	ok(c.big_map, "a tap on the minimap opens the map")
	ok(c.map_roads.size() > 40, "region roads on the map: %d" % c.map_roads.size())
	await _map_shot("zoom1")
	for i in 3:
		await _map_tap(c._buttons()["bm_in"]["pos"])
	ok(is_equal_approx(c.map_zoom, 8.0), "zoom button: %.0fx" % c.map_zoom)
	await _map_shot("zoom8")
	var before: Vector2 = c._bm_xf().origin
	c.has_wp = false
	_finger(Vector2(700, 300), true)
	for i in 6:
		var d := InputEventScreenDrag.new()
		d.index = 3
		d.relative = Vector2(-30, 10)
		d.position = Vector2(700, 300) + d.relative * (i + 1)
		c._input(d)
	_finger(Vector2(520, 360), false)
	ok(c._bm_xf().origin.distance_to(before) > 120.0 and not c.has_wp, "a drag moves the map and sets no route")
	c.map_pan = Vector2.ZERO
	for n in c.map_pois:
		if n["name"] == "DUBEY CARS":
			c.map_pan = Vector2(n["pos"].x - c.map_player.x, n["pos"].z - c.map_player.z)
			var p: Vector2 = c._bm_xf() * Vector2(n["pos"].x, n["pos"].z)
			await _map_tap(p + Vector2(12, -9))
			ok(c.has_wp and Vector2(c.waypoint.x - n["pos"].x, c.waypoint.z - n["pos"].z).length() < 1.0, "a tap near DUBEY CARS snaps the route to it")
	await _map_shot("route")
	await _map_tap(c._bm_xf() * Vector2(c.waypoint.x, c.waypoint.z))
	ok(not c.has_wp, "a tap on the flag removes the route")
	c.waypoint = Vector3(150, 0, -150)
	c.has_wp = true
	await _map_tap(c._bm_close())
	ok(not c.big_map, "X closes the map")
	await _map_shot("mini_route")
	c.has_wp = false
	put(Vector3(1700, 0.5, 220))
	await wait(0.6)
	await _map_shot("mini_country")


func _map_shot(tag: String) -> void:
	await wait(0.3)
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(OS.get_environment("H2_SHOTS") + "/map_" + tag + ".png")


## Ramps stand clear of everything, walls round the house are solid (`--demo=world`, H2_SHOTS=<dir>).
func _world() -> void:
	if OS.has_environment("H2_SHOTS"):   # stills: [name, camera, look at]
		var cam := Camera3D.new()
		cam.fov = 60
		cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		fr.add_child(cam)
		fr.controls.visible = false
		for t in [["gate", Vector3(0, 5, 30), Vector3(0, 3, 0)], ["gate2", Vector3(26, 6, 22), Vector3(0, 1, 18)], ["ramp1", Vector3(160, 14, 8), Vector3(160, 1, -20)], ["ramp2", Vector3(-20, 9, 135), Vector3(-20, 0, 170)]]:
			put(t[1] + Vector3(0, -t[1].y + 1.0, 0) + (t[1] - t[2]).normalized() * Vector3(12, 0, 12))
			cam.current = true
			cam.look_at_from_position(t[1], t[2])
			await wait(0.8)
			await _snap("w_" + t[0])
		put(Vector3(60, 1, 57))
		await wait(2.0)
		var near: Array = get_tree().get_nodes_in_group("cars").filter(func(c): return c.get("ai") == true)
		near.sort_custom(func(a, b): return a.global_position.distance_to(fr.player.global_position) < b.global_position.distance_to(fr.player.global_position))
		var shot := {}
		for c in near:
			if shot.has(c.kind) or shot.size() >= 12:
				continue
			shot[c.kind] = true
			put(c.global_position + Vector3(4, 1, 14) * Vector3(signf(randf() - 0.5), 1, 1))
			await wait(0.6)
			var b: Basis = c.global_basis
			cam.look_at_from_position(c.global_position + b * Vector3(2.6, 1.9, -c.spec["len"] / 2.0 - 3.2), c.global_position + Vector3(0, 1.0, 0))
			await _snap("t%02d" % (shot.size() - 1))
		var empty: Array = near.filter(func(c): return c.global_position.distance_to(fr.player.global_position) < 90.0 and not c.wrecked and (c._driver == null or not c._driver.visible))
		ok(empty.is_empty() and shot.size() > 5, "every moving vehicle nearby has a driver (%d kinds seen, empty: %s)" % [shot.size(), empty.map(func(c): return c.kind)])
	var ramps: Array = get_tree().get_nodes_in_group("ramps")
	var bad := 0
	for r in ramps:
		var why := _ramp_trouble(r)
		bad += int(why != "")
		print("[h2]   ramp (%.0f, %.1f, %.0f) yaw %.0f: %s" % [r.global_position.x, r.global_position.y, r.global_position.z, rad_to_deg(r.global_rotation.y), why if why else "clear"])
	ok(bad == 0, "%d ramps, %d badly placed" % [ramps.size(), bad])
	var holes := _fake_walls(Rect2(-90, -90, 180, 150))
	for k in holes:
		print("[h2]   walk-through: %s" % k)
	ok(holes.is_empty(), "walls round Singh Niwas are solid (%d walk-through)" % holes.size())
	var sick = fr.cars[1]   # a car whose numbers went bad must come back by itself
	put(sick.global_position + Vector3(4, 0.5, 0))
	sick.speed = 1.0
	sick.global_position += Vector3(0, 0.2, 0)
	await wait(1.0)
	var was: Vector3 = sick.global_position
	sick.speed = NAN
	await wait(0.5)
	ok(sick.global_transform.is_finite() and sick.velocity.is_finite() and sick.global_position.distance_to(was) < 5.0, "a car with bad numbers recovers (%s)" % sick.global_position.snapped(Vector3.ONE))
	put(Vector3(-20, 0.6, 130))   # a thumb that rests on the joystick without moving keeps him walking
	await wait(0.5)
	var from: Vector3 = fr.player.global_position
	fr.controls.move = Vector2(0, -1)
	await wait(2.0)
	fr.controls.move = Vector2.ZERO
	var walked: float = (fr.player.global_position - from).length()
	ok(walked > 6.0, "a still thumb keeps him walking (%.1f m in 2 s)" % walked)
	print("[h2] DONE fails=%d" % fails)
	get_tree().quit()


## What is wrong with a ramp's place ("" = nothing): something in it, on its run-up or landing, or it blocks a crossing.
func _ramp_trouble(r: Node3D) -> String:
	var sp: PhysicsDirectSpaceState3D = fr.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	q.shape = b
	q.collision_mask = 3
	q.exclude = [r.get_rid()]
	var out := []
	for t in [["inside it", 0.0, 13.0], ["on the run-up", 21.5, 30.0], ["on the landing", -24.0, 35.0]]:   # high end at local -X
		b.size = Vector3(t[2], 1.6, 4.0 if t[0] != "inside it" else 6.4)
		q.transform = r.global_transform * Transform3D(Basis(), Vector3(t[1], 0.4, 0))
		for h in sp.intersect_shape(q, 16):
			var c: Object = h["collider"]
			if c is StaticBody3D and not c.get_child(0) is HeightMapShape3D and not str(c.name).contains("errain") and not str(c.name).contains("round"):
				out.append("%s: %s %s %s" % [t[0], "RAMP" if c.is_in_group("ramps") else str(c.get_path()).right(40), c.global_position.snapped(Vector3.ONE), (c.get_child(0) as CollisionShape3D).shape.get("size") if c.get_child(0) is CollisionShape3D else ""])
	var p := r.global_position
	if maxf(absf(p.x), absf(p.z)) < fr.BLOCK * (fr.HALF_BLOCKS + 1):
		var along: float = p.x if absf(r.global_basis.x.x) > 0.5 else p.z
		var cross: float = absf(along - fr._road_coord(roundi(along / fr.BLOCK - 0.5)))
		var road: float = p.z if absf(r.global_basis.x.x) > 0.5 else p.x
		if cross < 13.0:
			out.append("on a crossing (%.0f m)" % cross)
		if absf(road - fr._road_coord(roundi(road / fr.BLOCK - 0.5))) < 2.0:
			out.append("blocks both lanes")
		if absf(road - fr._road_coord(roundi(road / fr.BLOCK - 0.5))) > 3.0:
			out.append("not on a road")
	return ", ".join(out)


## Drawn upright surfaces between knee and chest with nothing solid within half a metre: [text per object].
func _fake_walls(area: Rect2) -> Array:
	var sp: PhysicsDirectSpaceState3D = fr.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.5
	q.shape = s
	q.collision_mask = 1 | 2 | 256
	var found := {}
	var tested := {}
	for g in fr.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or g is Label3D or g is CPUParticles3D or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var mesh: Mesh = null
		var xfs := []
		if g is MeshInstance3D:
			mesh = g.mesh
			xfs = [g.global_transform]
		elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh:
			mesh = g.multimesh.mesh
			for i in g.multimesh.instance_count:
				xfs.append(g.global_transform * g.multimesh.get_instance_transform(i))
		var tag := str(g.get_path()) + (mesh.resource_path if mesh else "")
		if tag.contains("/Flora/") or tag.contains("palm_") or tag.contains("lounge_chair") or (g is MeshInstance3D and g.get_active_material(0) is BaseMaterial3D and g.get_active_material(0).transparency != 0):   # plants, pool chairs, mission beams: not walls
			continue
		if mesh == null or (g is MeshInstance3D and g.skin != null):
			continue
		var faces := PackedVector3Array()
		for xf: Transform3D in xfs:
			var bb: AABB = xf * mesh.get_aabb()
			if bb.position.y > 1.0 or bb.end.y < 1.6 or not area.intersects(Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z)):
				continue
			if faces.is_empty():
				faces = mesh.get_faces()
			for i in range(0, faces.size(), 3):
				var a := xf * faces[i]
				var b := xf * faces[i + 1]
				var c := xf * faces[i + 2]
				if maxf(a.y, maxf(b.y, c.y)) < 1.0 or minf(a.y, minf(b.y, c.y)) > 1.0 or absf((b - a).cross(c - a).normalized().y) > 0.5:
					continue
				var pts := []   # the triangle cut at 1 m height
				for e in [[a, b], [b, c], [c, a]]:
					if (e[0].y - 1.0) * (e[1].y - 1.0) < 0.0:
						pts.append(e[0].lerp(e[1], (1.0 - e[0].y) / (e[1].y - e[0].y)))
				if pts.size() < 2:
					continue
				var n := ceili(pts[0].distance_to(pts[1]) / 0.5)
				for k in n + 1:
					var p: Vector3 = pts[0].lerp(pts[1], float(k) / maxi(n, 1))
					if not area.has_point(Vector2(p.x, p.z)):
						continue
					var cell := Vector2i(roundi(p.x * 2), roundi(p.z * 2))
					if not tested.has(cell):
						q.transform = Transform3D(Basis(), Vector3(p.x, 1.0, p.z))
						tested[cell] = sp.intersect_shape(q, 1).is_empty()
					if tested[cell]:
						var key := "%s @ %d,%d" % [str(g.get_path()).right(50), roundi(bb.get_center().x), roundi(bb.get_center().z)]
						if not found.has(key):
							found[key] = [Rect2(p.x, p.z, 0, 0), {}, mesh.resource_path.get_file()]
						found[key][0] = found[key][0].expand(Vector2(p.x, p.z))
						found[key][1][cell] = true
	var out := []
	for k in found:
		if found[k][1].size() >= 4:   # at least ~1.5 m of it
			out.append("%s %s cells %d, x %.1f..%.1f z %.1f..%.1f" % [k, found[k][2], found[k][1].size(), found[k][0].position.x, found[k][0].end.x, found[k][0].position.y, found[k][0].end.y])
	return out
