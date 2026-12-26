extends Node
## Everything on the southern ocean: `godot --headless --path . -- --screen=freeroam --rich --demo=sea`
## SEA_PART = ship | isles | boats runs one part (they can run side by side).

var fr
var fails := 0


func ok(c: bool, what: String) -> void:
	print("[sea] %s %s" % ["PASS" if c else "FAIL", what])
	if not c:
		fails += 1


func _ready() -> void:
	_run.call_deferred()


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func put(p: Vector3) -> void:
	fr.player.global_position = p
	fr.player.velocity = Vector3.ZERO
	fr.player.reset_physics_interpolation()


func _run() -> void:
	await wait(4.0)
	var part := OS.get_environment("SEA_PART")
	if part in ["", "ship"]:
		await _ship()
	if part in ["", "isles"]:
		await _isles()
	if part in ["", "boats"]:
		await _boats()
	print("[sea] DONE %s fails=%d" % [part, fails])
	get_tree().quit()


func _ship() -> void:
	var s = fr.sea.ship
	var pl = fr.player
	put(fr.sea.QUAY + Vector3(5.5, 1.2, 97))
	await wait(1.0)
	ok(pl.global_position.y > 0.5, "stands on the terminal pier (y %.2f)" % pl.global_position.y)
	ok(fr._near_car() == s, "the ship can be boarded from the pier")
	fr._on_button("car")
	await wait(2.0)
	ok(s.aboard(pl.global_position) and absf(pl.global_position.y - (s.global_position.y + 24.0)) < 0.4, "on the lido deck (y %.2f)" % pl.global_position.y)
	ok(not fr.driving, "boarding is not driving")
	ok(fr._area_at(pl.global_position) == "SHERU SAMRAT", "area name aboard")
	for g in fr.guards:
		ok(s.aboard(g["node"].global_position), "a guard is aboard too (y %.2f)" % g["node"].global_position.y)
	put(s.to_global(Vector3(0, 24.3, 16)))
	await wait(1.0)
	ok(fr.sea._in == "SHERU SAMRAT DECK PARTY!" and fr._party_music, "the deck party plays (%s)" % fr.sea._in)
	put(s.to_global(Vector3(0, 24.3, -21)))
	await wait(1.0)
	ok(not fr._party_music, "the music ends away from the dance floor")
	ok(fr._near_car() == s, "the helm is in reach")
	fr._on_button("car")
	await wait(0.5)
	ok(fr.driving and fr.car == s, "takes the helm")
	var a: Vector3 = s.global_position
	for k in 300:
		fr.controls.move = Vector2(0.0, -1.0)
		await get_tree().physics_frame
	ok(s.global_position.z - a.z > 15.0, "she sails out (%.0f m, %.0f km/h)" % [a.distance_to(s.global_position), s.speed * 3.6])
	fr.controls.move = Vector2.ZERO
	fr._on_button("exit")
	await wait(1.5)
	ok(not fr.driving and s.aboard(pl.global_position), "back on deck at the helm (y %.2f)" % pl.global_position.y)
	ok(s.global_position.distance_to(a) > 15.0, "she stays where he left her")
	put(s.to_global(Vector3(-14.5, 1.0, 0)))
	await wait(2.5)
	ok(pl.swimming, "overboard: he swims (y %.2f)" % pl.global_position.y)
	ok(fr._near_car() == s, "and can climb back up")
	fr._on_button("car")
	await wait(1.5)
	ok(s.aboard(pl.global_position), "climbed back aboard")
	var isle: Vector3 = fr.sea.ISLES[0][0]   # head on to an island
	fr._ride(s, Transform3D(Basis(Vector3.UP, PI), Vector3(isle.x, 0, isle.z - 330.0)))
	for k in 600:
		fr.controls.move = Vector2(0.0, -1.0)
		await get_tree().physics_frame
	var bow: Vector3 = s.global_position - s.global_transform.basis.z * 85.5
	ok(fr.sea.shore(bow) > 0.0, "stops before the beach (bow %.0f m off)" % fr.sea.shore(bow))
	for k in 240:
		fr.controls.move = Vector2(0.0, 1.0)
		await get_tree().physics_frame
	ok(isle.z - s.global_position.z > 290.0, "and backs away (%.0f m from the middle)" % (isle.z - s.global_position.z))
	fr.controls.move = Vector2.ZERO
	fr._on_button("exit")


func _isles() -> void:
	var sea = fr.sea
	for i in sea.ISLES.size():
		var c: Vector3 = sea.ISLES[i][0]
		var bad := 0
		for k in 8:
			var a := k * TAU / 8.0 + 0.3
			var r: float = sea.edge(i, wrapf(a, -PI, PI)) * [0.9, 0.55][k % 2]
			var p := Vector3(c.x + cos(a) * r, 0, c.z + sin(a) * r)
			var y: float = fr.footing(p, 200.0)
			if absf(y - sea.ground(i, p.x, p.z)) > 6.0 or fr.coast.over_water(p) or not fr.coast.on_land(p):
				bad += 1
		ok(bad == 0, "%s: ground under 8 places (%d bad)" % [sea.ISLES[i][2], bad])
		var q := c + Vector3(0, 0, -sea.edge(i, -PI / 2) + 22.0)
		put(Vector3(q.x, sea.ground(i, q.x, q.z) + 1.5, q.z))
		await wait(1.6)
		ok(absf(fr.player.global_position.y - fr.footing(fr.player.global_position, fr.player.global_position.y + 1.0)) < 0.3 and not fr.player.swimming, "%s: Sheru stands (y %.2f)" % [sea.ISLES[i][2], fr.player.global_position.y])
		ok(fr._area_at(fr.player.global_position) == sea.ISLES[i][2], "%s: area name" % sea.ISLES[i][2])
	var c0: Vector3 = sea.ISLES[0][0]
	put(Vector3(c0.x, sea.ground(0, c0.x, c0.z - 58.0) + 1.0, c0.z - 58.0))
	await wait(1.0)
	ok(sea._in == "MASTI TAPU BEACH PARTY!", "beach party plays")
	var had: int = fr.money
	Game.roam_done.erase("khazana")
	put(sea._chest.global_position + Vector3(2.0, 1.5, 0))
	await wait(1.0)
	ok(fr.money - had >= 500000 and Game.roam_done.has("khazana"), "the treasure pays once (+%d)" % (fr.money - had))
	had = fr.money
	await wait(0.6)
	ok(fr.money - had < 500000, "only once")
	var e: Vector3 = sea.landing(0) + Vector3(20, -1.6, -30)   # into the surf and out again
	put(e)
	await wait(1.2)
	ok(fr.player.swimming, "swims off the beach")
	ok(fr.coast.over_water(Vector3(200, 0, 3000)) and not fr.coast.on_land(Vector3(200, 0, 3000)), "open sea is sea")
	ok(fr.coast.on_land(Vector3(0, 0, 0)) and not fr.coast.over_water(Vector3(0, 0, 2000)), "the continent is still land")


func _boats() -> void:
	var sea = fr.sea
	var ski = fr.cars.filter(func(c): return c.kind == "jetski" and c.global_position.z > 2400.0)[0]
	put(sea.QUAY + Vector3(-6.0, 1.2, 120))
	await wait(1.0)
	ok(fr._near_car() == ski, "a jet ski waits at the terminal")
	fr._on_button("car")
	await wait(0.4)
	ok(fr.driving and fr.car == ski and fr.player.visible, "Sheru rides it, in view")
	var a: Vector3 = ski.global_position
	for k in 240:
		fr.controls.move = Vector2(0.0, -1.0)
		await get_tree().physics_frame
	ok(ski.global_position.distance_to(a) > 50.0, "out to sea (%.0f m, %.0f km/h)" % [ski.global_position.distance_to(a), ski.speed * 3.6])
	var c: Vector3 = sea.ISLES[0][0]
	fr._ride(ski, Transform3D(Basis(Vector3.UP, PI), Vector3(c.x + 30.0, 0, sea.landing(0).z - 70.0)))
	for k in 300:
		fr.controls.move = Vector2(0.0, -1.0)
		await get_tree().physics_frame
	ok(sea.shore(ski.global_position) > 0.0 and sea.shore(ski.global_position) < 40.0, "the island stops it (%.1f m off)" % sea.shore(ski.global_position))
	fr.controls.move = Vector2.ZERO
	fr._on_button("exit")
	await wait(1.5)
	ok(sea.at(fr.player.global_position) == 0 and not fr.player.swimming, "steps ashore on MASTI TAPU (y %.2f)" % fr.player.global_position.y)
	ok(ski.global_position.distance_to(fr.player.global_position) < 60.0, "the jet ski waits there")
	var b = fr.cars.filter(func(x): return x.kind == "boat" and x.global_position.z > 2400.0)[0]
	var s = sea.ship
	fr._ride(b, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(s.global_position.x + 70.0, 0, s.global_position.z)))
	for k in 300:
		fr.controls.move = Vector2(0.0, -1.0)
		await get_tree().physics_frame
	ok(s.hull_dist(b.global_position) > 0.0, "the ship's side stops the boat (%.1f m)" % s.hull_dist(b.global_position))
	fr.controls.move = Vector2.ZERO
	fr._on_button("exit")
	await wait(1.5)
	ok(s.aboard(fr.player.global_position), "from the boat up onto her deck")
	var old = fr.cars.filter(func(x): return x.kind == "jetski")[0]   # the lake rides as before
	fr._ride(old, null)
	await wait(0.3)
	ok(fr.coast.LAKE.has_point(Vector2(old.global_position.x, old.global_position.z)), "the lake jet ski is still at SHERU PIER")
	fr._on_button("exit")
	await wait(1.0)
	ok(fr.player.global_position.y > 0.5 and old.global_transform.origin.distance_to(old.home.origin) < 2.0, "and goes back to its mooring")
