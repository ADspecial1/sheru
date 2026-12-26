extends Node
## Rival villages: `-- --screen=freeroam --rich --allguns --demo=bases` (BASE=naag|bhalu, default naag; BASE_SHOTS=<dir> saves stills in a real window).
## Prints "[base] PASS/FAIL" and quits.

var fr
var fails := 0
var who := "naag"


func _ready() -> void:
	if OS.get_environment("BASE") != "":
		who = OS.get_environment("BASE")
	_run.call_deferred()
	get_tree().create_timer(100.0, true, false, true).timeout.connect(func():
		print("[base] FAIL timed out")
		get_tree().quit())


func ok(good: bool, what: String) -> void:
	fails += 0 if good else 1
	print("[base] %s %s %s" % ["PASS" if good else "FAIL", who, what])


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func go(p: Vector3) -> void:
	fr.player.global_position = p + Vector3.UP
	fr.player.reset_physics_interpolation()
	fr.rig.global_position = p


func snap(nm: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	var dir := OS.get_environment("BASE_SHOTS")
	if dir == "":
		return
	var cam: Camera3D = null
	if from != Vector3.INF:
		cam = Camera3D.new()
		cam.far = 2000.0
		add_child(cam)
		cam.look_at_from_position(from, at)
		cam.current = true
		fr.controls.visible = false
		await wait(0.5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [dir, who, nm])
	if cam:
		cam.queue_free()
		fr.rig.cam.current = true
		fr.controls.visible = true


func blocked(p: Vector3, r := 0.5) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = r
	q.shape = s
	q.transform.origin = p + Vector3.UP * 1.3
	q.collision_mask = 1
	q.exclude = [fr.player.get_rid()]
	return not fr.get_world_3d().direct_space_state.intersect_shape(q).is_empty()


func _run() -> void:
	await wait(3.0)
	var V = fr.villages
	var st = fr.street
	Game.turfs = {}
	var gi: int = st.rival_index(who)
	var g: Dictionary = st.gangs[gi]
	var home: Vector3 = g["home"]
	var gar: Vector3 = V.RIVAL_GARAGE[who]
	var village: Vector3 = V.C_SHAPUA if who == "naag" else V.C_BHALU
	ok(g["members"].is_empty(), "crew not loaded while Sheru is far")
	# map
	var names: Array = fr.controls.map_pois.map(func(n): return n["name"])
	var want := ["SAAP GANG", "BHALU SENA", "SAAP GARAGE", "BHALU GARAGE", "MUNNA MOTOR WORKS", "SHERU GARAGE", "BHALU MOTORS", "SAANP MOTORS",
		"SHAPUA HAAT", "SHIV MANDIR", "BHALU MELA", "BHALU BABA", "MACHAAN"]
	ok(want.all(func(n): return n in names), "map names every base, garage and village place (%d pins)" % names.size())
	ok(want.all(func(n): return fr.controls.POI_ICONS.has(n)), "each has its own icon")
	# the rival's dealer stands in his own village on a clear plot, and its cars are there when Sheru comes
	var hall: Vector3 = V.DEALER[who]
	ok(fr.coast.region_at(hall) == ("shapua" if who == "naag" else "bhalu"), "his dealer is in his village: %s" % fr.coast.region_at(hall))
	Game.garage = Game.garage.filter(func(k): return not (fr.BHALU_ROOM + fr.SAANP_ROOM).any(func(r): return r[0] == k))   # --rich owns them all
	while fr._demo_step < 4 or fr.driving:   # the --auto tour drives first and would take him home
		await wait(0.25)
	await wait(0.5)
	go(hall + Vector3(-40, 0, 0))
	await wait(3.0)
	var plot := PhysicsShapeQueryParameters3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(56, 6, 48)
	plot.shape = bx
	plot.transform.origin = hall + Vector3(-8, 4, 0)
	var inside: Array = fr.get_world_3d().direct_space_state.intersect_shape(plot, 64).map(func(h): return h["collider"])
	ok(not inside.any(func(b): return V.is_ancestor_of(b)), "no house, stall or wall of the village in the hall or its drive")
	var stock: Array = fr.forsale.filter(func(c): return c.global_position.distance_to(hall) < 30.0)
	ok(stock.size() == (fr.BHALU_ROOM if who == "bhalu" else fr.SAANP_ROOM).size(), "cars on show: %d" % stock.size())
	if not stock.is_empty():
		fr.money = 2000000000
		go(stock[0].global_position + Vector3(-3.8, 0, 0))
		await wait(0.6)
		ok(fr._at_dealer() and fr._near_forsale() != null, "Sheru can buy the car he stands at")
		var had: int = fr.money
		var kind: String = fr._near_forsale().kind
		fr._buy_car()
		ok(kind in Game.garage and fr.money < had and not kind in fr._forsale_kinds(), "bought %s: paid, his, off sale" % kind)
	await snap("dealer", hall + Vector3(-52, 11, 26), hall + Vector3(0, 3, 0))
	if OS.get_environment("BASE_PART") != "base":
		await _bazaar(V, village, names)
	if OS.get_environment("BASE_PART") == "bazaar":
		print("[base] DONE fails=%d" % fails)
		get_tree().quit()
		return
	# people first (nobody is angry yet)
	var vp: Vector3 = village + (Vector3(150, 0, 3) if who == "naag" else Vector3(230, 0, -208))
	go(vp)
	await wait(5.0)
	var folk: Array = V.targets()
	ok(folk.size() >= 3, "%d villagers around him" % folk.size())
	fr.guns._alarm_t = 0.0
	fr.guns._alarm(vp)
	var was: Array = folk.map(func(n): return n.position.distance_to(vp))
	await wait(2.0)
	var ran := 0
	for k in folk.size():
		if is_instance_valid(folk[k]) and folk[k].position.distance_to(vp) > was[k] + 3.0:
			ran += 1
	ok(ran * 2 >= folk.size(), "gunfire: %d of %d run away" % [ran, folk.size()])
	await snap("panic")
	folk = V.targets()
	var v: Node3D = folk[0]
	var rec: Dictionary = V.npcs.filter(func(n): return n["node"] == v)[0]
	fr.guns._shoot(v, Vector3.FORWARD, 1)
	await wait(0.6)
	ok(rec["down"] > 0.0 and not v in V.targets() and st.heat > 0.0, "shot villager is knocked out, police called")
	st.heat = 0.0
	st._clear_cops()
	await wait(7.0)
	st.heat = 0.0
	st._clear_cops()
	ok(rec["down"] <= 0.0, "gets up again")
	for kid in V.npcs.filter(func(n): return n["name"] in V.CHILDREN):
		var had = kid["node"]
		kid["node"] = v
		ok(V.knock(v, Vector3.FORWARD) and kid.get("down", 0.0) <= 0.0, "%s cannot be hurt" % kid["name"])
		kid["node"] = had
		break
	# hideout
	go(home + Vector3(0, 0, 16))
	await wait(1.5)
	ok(g["members"].size() == 7 and g["members"][0]["boss"], "%d in the crew" % g["members"].size())
	ok(g["members"].all(func(m): return not blocked(m["home"])) and not blocked(home + Vector3(0, 0, 12)), "nobody stands in a wall, the way in is open")
	ok(fr._area_at(home) == g["def"]["name"], "area name %s" % fr._area_at(home))
	fr.rig.yaw = 0.0
	await wait(0.8)
	await snap("yard")
	await snap("wide", home + Vector3(26, 13, 40), home + Vector3(0, 3, -8))
	await snap("statue", home + Vector3(15, 4, 22), home + Vector3(20, 4, 9))
	# garage
	ok(not blocked(gar + Vector3(0, 0, 5), 1.2), "garage drive-in is clear")
	await snap("garage", gar + Vector3(14, 6, 22), gar + Vector3(3, 2, 0))
	var mine = fr.cars[2]
	go(gar + Vector3(0, 0, 9))
	mine.global_position = gar + Vector3(0, 0.5, 5)
	mine.reset_physics_interpolation()
	await wait(0.3)
	fr._enter_car()
	await wait(0.3)
	fr.car.damage(0.5, fr.car.global_position + Vector3(0, 0.6, 1.5), Vector3.FORWARD)
	V._garage_cd = 0.0
	await wait(0.6)
	ok(fr.car == mine and mine.hp > 0.99 and mine.nitro > 0.97, "%s repairs the car (hp %.2f)" % [names[names.find("SAAP GARAGE" if who == "naag" else "BHALU GARAGE")], mine.hp])
	mine.global_position += Vector3(-30, 0, 6)
	await wait(0.2)
	fr._exit_car()
	await wait(0.4)
	# take his car
	var his = fr.cars.filter(func(c): return c.has_meta("rival") and c.get_meta("rival") == who and not c.spec.has("steal"))
	ok(his.size() == 2 and his[0].global_position.distance_to(gar) < 20.0, "2 gang cars parked at the garage")
	go(his[1].global_position + Vector3(-2.0, 0, 0))   # the outer side
	await wait(0.3)
	fr._enter_car()
	await wait(1.0)
	ok(fr.car == his[1] and fr.story.rivals.who == who, "took his car: %s chase him" % R_name())
	fr.story.rivals.call_off()
	fr._exit_car()
	await _shed(gar, who)
	# turf war
	go(home + Vector3(0, 0, 11))
	await wait(1.0)
	ok(fr.turf.hud_button().has("turf_war"), "TURF WAR button at the hideout")
	fr.turf.start_war()
	await wait(2.0)
	await snap("war")
	ok(fr.turf.war == g and g["members"].size() == 10, "wave 1: %d fighters" % g["members"].size())
	for k in 60:
		if fr.turf.owned(gi):
			break
		fr.player.health = 1.0
		for m in g["members"].duplicate():
			if m["state"] != "down":
				st._damage(g, m, 9.0, Vector3.ZERO, false)
		await wait(0.5)
	ok(fr.turf.owned(gi), "three waves beaten: hideout is Sheru's")
	await wait(0.5)
	ok(fr._area_at(home) == "SHERU KA ADDA" and fr.controls.map_pois.any(func(n): return n["name"] == "SHERU KA ADDA" and n["pos"] == home), "map and banner say SHERU KA ADDA")
	if OS.get_environment("BASE_SHOTS") != "":
		fr.controls.big_map = true
		await wait(0.6)
		await snap("map")
	print("[base] DONE fails=%d" % fails)
	get_tree().quit()


## The bazaar lane: every place is on the map, can be reached, and works.
func _bazaar(V, village: Vector3, names: Array) -> void:
	var b: Dictionary = V.BAZAAR[who]
	var L: Vector3 = village + Vector3(0, 0, b["z"])
	var want: Array = [b["name"], b["gun"], b["kapda"], b["khana"], b["clinic"], b["talkies"], b["maidan"], "SHAPUA RACE" if who == "naag" else "BHALU RACE"]
	want += ["SAPERA CHOWK", "SHAPUA NAUTANKI"] if who == "naag" else ["VAN DEVI MANDIR", "BHALU GAON SCHOOL"]
	ok(want.all(func(n): return n in names and fr.controls.POI_ICONS.has(n)), "bazaar: %d places on the map with icons" % want.size())
	var shut := []
	for x in range(-190, 191, 10):
		if blocked(L + Vector3(x, 0, 0), 1.1):
			shut.append(x)
	ok(shut.is_empty(), "the lane is open end to end %s" % [shut])
	# gun shop
	var gs: Vector3 = V.gun_shops[0 if who == "naag" else 1]
	go(gs + Vector3(0, 0, 3))
	await wait(1.2)
	ok(fr.guns.at_shop() and fr.controls.gun_btn.has("gun_shop") and not fr.controls.gun_btn.has("gun_range"), "gun shop button")
	ok(fr._area_at(gs) == b["gun"], "area name %s" % fr._area_at(gs))
	await snap("gunshop", gs + Vector3(7, 3.2, 17), gs + Vector3(0, 2.4, 0))
	# clothes + food: the screen opens right here, not in the city
	for q in V.shops.filter(func(s): return s[1].origin.distance_to(L) < 250.0):
		var t: Transform3D = q[1]
		go(t * Vector3(-5.0, 0, 0))
		await wait(1.0)
		ok(fr.stores.at() == q[0] and fr.controls.store_btn.has("store"), "%s button" % q[0])
		var me: Vector3 = fr.player.global_position
		fr._on_button("store")
		await get_tree().create_timer(0.6, true, false, true).timeout
		ok(fr.stores_ui.visible and fr.player.global_position.distance_to(me) < 8.0, "%s opens here (moved %.1f m)" % [q[0], fr.player.global_position.distance_to(me)])
		await snap("ui_" + q[0])
		fr.stores_ui.close()
		await wait(0.3)
	# everyone with a job or something to sell stands free and can be spoken to
	var stuck := []
	for n in V.npcs:
		if n["village"] == village and n["pos"].distance_to(L) < 260.0 and n["name"] != "" and blocked(n["pos"], 0.4):
			stuck.append(n["name"])
	ok(stuck.is_empty(), "nobody stands inside a wall %s" % [stuck])
	var vaid: Dictionary = V.npcs.filter(func(n): return n["name"] == "VAID JI" and n["village"] == village)[0]
	go(vaid["pos"] + Vector3(0, 0, 2.2))
	await wait(1.5)
	fr.player.health = 0.2
	ok(fr._near_npc() != "", "VAID JI is there")
	fr._talk(fr._near_npc())
	ok(fr.player.health > 0.99, "VAID JI heals him")
	var ill: Array = V.npcs.filter(func(n): return n["name"] == b["sick"])
	ok(ill.size() == 1, "medicine goes to %s" % b["sick"])
	ok(V._pumps.any(func(p): return p.distance_to(L + Vector3(-172, 0, 13)) < 1.0) and not blocked(L + Vector3(-172, 0, 13), 1.2), "petrol pump is open")
	print("[base] draws %d, %.1f M triangles" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
	await snap("bz_west", L + Vector3(-62, 7, 3), L + Vector3(-125, 2, -4))
	await snap("bz_east", L + Vector3(22, 6, 6), L + Vector3(70, 3, -8))
	await snap("bz_south", L + Vector3(-60, 6, -4), L + Vector3(-130, 2, 6))
	await snap("bz_top", L + Vector3(-30, 45, 95), L + Vector3(-60, 0, 0))
	await snap("bz_special", L + Vector3(26, 3.4, 0), L + Vector3(37, 2.4, 17))
	await snap("bz_last", L + Vector3(154, 5, -4), L + Vector3(168, 3, 18))
	await snap("bz_maidan", L + Vector3(74, 9, 6), L + Vector3(94, 1, 46))


func R_name() -> String:
	return fr.story.rivals.R[who]["gang"]


## A gang's ten-car shed: all there, straight in their bays, not on sale; steal one, lose the gang, it is his.
func _shed(gar: Vector3, who: String) -> void:
	var CarS := preload("res://scripts/car.gd")
	var V = fr.villages
	var mid: Vector3 = (V.bay(0, who) + V.bay(9, who)) / 2.0
	var names: Array = V.YARD[who]
	var made: int = names.filter(func(k): return ResourceLoader.exists(CarS.glb(k))).size()   # SONE KA NAAG waits for the free 3D quota
	go(mid + Vector3(0, 0, 11))
	for i in 40:
		await wait(0.25)
		if fr._yard_q.is_empty():
			break
	await wait(1.0)
	var row: Array = fr.cars.filter(func(c): return c.kind in names and c.global_position.distance_to(mid) < 60.0)
	ok(made >= 9 and row.size() == made, "%d of %d cars in the shed" % [row.size(), names.size()])
	ok(row.all(func(c): return Vector2(c.global_position.x - V.bay(names.find(c.kind), who).x, c.global_position.z - V.bay(0, who).z).length() < 0.3 and c.global_position.y < 0.6 and c.global_basis.y.y > 0.99), "every car stands straight in its own bay")
	ok(row.all(func(c): return not c in fr.forsale and not c.kind in fr.SHOWROOM.map(func(s): return s[0])), "none of them is sold at Dubey Cars")
	await snap("shed", mid + Vector3(-30, 9, 27), mid + Vector3(-4, 1.5, 0))
	await snap("shed_l", mid + Vector3(-15, 3.2, 15), mid + Vector3(-15, 1.2, -3))
	await snap("shed_r", mid + Vector3(15, 3.2, 15), mid + Vector3(15, 1.2, -3))
	if row.is_empty():
		return
	var loot = row.filter(func(c): return not Game.garage.has(c.kind))[0]   # not the one he just bought
	go(loot.global_position + Vector3(0, 0, CarS.KINDS[loot.kind]["len"] / 2.0 + 1.2))
	await wait(0.3)
	fr._enter_car()
	await wait(0.6)
	ok(fr.car == loot and fr.story.rivals.who == who and not Game.garage.has(loot.kind), "stole %s: the gang chases, not his yet" % loot.spec["name"])
	loot.global_position = gar + Vector3(-140, 0.6, 13)
	loot.reset_physics_interpolation()
	fr.story.rivals.call_off()
	await wait(0.6)
	ok(Game.garage.count(loot.kind) == 1 and fr._forsale_of(loot.kind) == null, "gang lost: %s is Sheru's for good" % loot.spec["name"])
	fr._exit_car()
	Game.garage.erase(loot.kind)
