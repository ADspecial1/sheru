extends Node
## Plays a story pack (stories/README.md) inside the open world: one step at a time, missions in order.
## Progress per pack is saved in Game.story_progress (pack id -> next mission index).

var fr
var pack := {}
var pack_id := ""
var mission := 0
var step := -1
var _t := 0.0
var _gang_done := -1
var _npcs: Array = []

## Main storyline: chapters in this order (then any stories published from the Control Panel).
## After Act 1, the next mission waits at a glowing MISSION marker; walking/driving into it starts it.
const CAMPAIGN := ["builtin_sample", "builtin_zara", "builtin_ameeri", "builtin_sher_kaam", "builtin_raat_ka_raja", "builtin_fort", "builtin_hills", "builtin_harbour", "builtin_saap_bhalu", "builtin_bhalu_raj"]
var marker: Node3D
var next := {}            # {story, mission, pos, title}
var _scan := 0.0
var _armed := true        # a marker only starts after Sheru has stepped away from where the last mission ended
var wasted                # G10 wasted.gd: WASTED screen + hospital (street._hurt calls it)
var rivals                # G10 rivals.gd: Naagraj / Bhalu hit squads
var gta                   # G6 gta_missions.gd: phone calls, heists, escorts, payout


func setup(freeroam) -> void:
	fr = freeroam
	fr.street.gang_beaten.connect(func(i): _gang_done = i)
	wasted = preload("res://scripts/wasted.gd").new()
	add_child(wasted)
	wasted.setup(fr)
	rivals = preload("res://scripts/rivals.gd").new()
	add_child(rivals)
	rivals.setup(fr)
	gta = preload("res://scripts/gta_missions.gd").new()
	add_child(gta)
	gta.setup(self)
	if Game.debug_auto and ("--demo=wasted" in Game.args() or "--demo=hunt" in Game.args()):
		_g10_demo.call_deferred()


func running() -> bool:
	return pack_id != ""


func start(story: Dictionary, m := -1) -> void:
	stop()
	pack = story["pack"]
	pack_id = story["id"]
	mission = m if m >= 0 else int(Game.story_progress.get(pack_id, 0))
	Cloud.track("story_starts")
	if mission >= pack["missions"].size():
		mission = 0   # finished before: play again
	_begin_mission()


## Ordered chapter list: [story, done missions, total].
func chapters() -> Array:
	var ids: Array = CAMPAIGN.duplicate()
	for st in Cloud.stories:
		if not st["id"] in ids:
			ids.append(st["id"])
	var out := []
	for id in ids:
		for st in Cloud.stories:
			if st["id"] == id:
				out.append([st, int(Game.story_progress.get(id, 0)), st["pack"]["missions"].size()])
	return out


func _find_next() -> Dictionary:
	if not Game.roam_done.has("faisla"):   # Act 1 (family missions) comes first
		return {}
	for ch in chapters():
		if ch[1] < ch[2]:
			var m: Dictionary = ch[0]["pack"]["missions"][ch[1]]
			var pos := Vector3(0, 0, 0)
			for s in m.get("steps", []):
				if s.get("do") in ["goto", "npc"]:
					pos = place(s)
					break
			return {"story": ch[0], "mission": ch[1], "pos": pos, "title": str(m.get("title", "")).to_upper(), "chapter": str(ch[0]["pack"].get("title", "")).to_upper()}
	return {}


func _update_marker(delta: float) -> void:
	_scan -= delta
	if _scan <= 0.0:
		_scan = 1.0
		next = _find_next()
		if next.is_empty():
			if marker:
				marker.visible = false
			return
		if marker == null:
			marker = _make_marker()
		marker.visible = true
		marker.global_position = next["pos"]
		(marker.get_node("Label") as Label3D).text = "MISSION\n" + next["title"]
	if marker and marker.visible:
		marker.rotation.y += delta * 1.2
		var me: Vector3 = fr.car.global_position if fr.driving else fr.player.global_position
		var dm := Vector2(me.x - marker.global_position.x, me.z - marker.global_position.z).length()
		if dm > 12.0:
			_armed = true
		if _armed and dm < 6.0 and not fr.jobs.active() and fr.turf.war == null:
			marker.visible = false
			fr.controls.banner(next["chapter"], next["title"], 3.0)
			start(next["story"], next["mission"])


func _make_marker() -> Node3D:
	var m := Node3D.new()
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.2
	cyl.bottom_radius = 2.2
	cyl.height = 26.0
	cyl.radial_segments = 16
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.4, 0.75, 0.32)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cyl.material = mat
	beam.mesh = cyl
	beam.position.y = 13.0
	m.add_child(beam)
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 2.6
	t.outer_radius = 3.1
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(1, 0.8, 0.3)
	rm.emission_enabled = true
	rm.emission = Color(1, 0.7, 0.2)
	rm.emission_energy_multiplier = 2.0
	t.material = rm
	ring.mesh = t
	ring.position.y = 0.3
	m.add_child(ring)
	var l := Label3D.new()
	l.name = "Label"
	l.font_size = 72
	l.outline_size = 16
	l.modulate = Color(1, 0.85, 0.4)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 6.0
	m.add_child(l)
	fr.add_child(m)
	return m


func stop() -> void:
	if gta:
		gta.clear()
	for n in _npcs:
		n.queue_free()
	_npcs.clear()
	pack_id = ""
	fr.controls.story_on = ""
	fr.controls.has_wp = false
	if fr._wp_beam:
		fr._wp_beam.visible = false


func _begin_mission() -> void:
	var m: Dictionary = pack["missions"][mission]
	fr.controls.show_mission("MISSION %d/%d" % [mission + 1, pack["missions"].size()], str(m.get("title", "")).to_upper(), str(m.get("hint", "")))
	step = -1
	_next()


func _next() -> void:
	var steps: Array = pack["missions"][mission].get("steps", [])
	step += 1
	if step >= steps.size():
		_end_mission()
		return
	var s: Dictionary = steps[step]
	_t = float(s.get("secs", 4.0)) if s.get("do") != "say" else 0.0
	_gang_done = -1
	if s.has("text") and not s.get("do") in ["say", "call"]:
		fr.controls.show_mission("MISSION %d/%d" % [mission + 1, pack["missions"].size()], str(pack["missions"][mission].get("title", "")).to_upper(), str(s["text"]))
	match s.get("do", ""):
		"say":
			var clip := Audio.voice(str(s["voice"])) if s.has("voice") else 0.0   # recorded clip (built-in packs)
			if clip <= 0.0:   # no clip (panel stories, or not generated yet): phone text-to-speech
				Audio.speak(str(s.get("text", "")))
			# never shorter than the time it takes to read the line
			_t = maxf(maxf(float(s.get("secs", 0.0)), clip - 0.4), 1.5 + str(s.get("text", "")).length() * 0.06)
			fr.controls.subtitle(str(s.get("who", "")), str(s.get("text", "")), _t)
		"goto":
			var p := place(s)
			fr.controls.waypoint = p
			fr.controls.has_wp = true
			fr._set_waypoint()
		"npc":
			var n := Beast.glb(str(s.get("kind", "leopard")))
			if n:
				n.position = place(s) + Vector3(2, 0, 2)
				var l := Label3D.new()
				l.text = str(s.get("name", ""))
				l.font_size = 52
				l.outline_size = 12
				l.modulate = Color(1, 0.85, 0.35)
				l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				l.position.y = 2.9
				n.add_child(l)
				fr.add_child(n)
				Beast.anim(n).play("idle_casual")
				_npcs.append(n)
			_next()
		"money":
			fr.money += int(s.get("amount", 0))
			fr.controls.add_floater("+₹%s" % s.get("amount", 0), Color(1, 0.85, 0.3))
			_next()
		"zara":   # Zara story beats: meet / follow / home / dil
			var z = fr.zara
			match str(s.get("act", "")):
				"meet":
					Game.zara["met"] = true
					Game.save_game()
				"follow":
					z.following = true
				"home":
					z.following = false
					z._go_home()
				"dil":
					z.dil(int(s.get("amount", 10)), str(s.get("why", "DATE")))
			_next()
		"hunt":   # G10: a rival's hit squad comes for Sheru wherever he is (cars ram him if he drives)
			rivals.hunt(str(s.get("who", "naag")), int(s.get("count", 4)), int(s.get("cars", 0)),
				str(s.get("boss_name", "")), int(s.get("boss_hp", 0)))
		"rival":  # G10: {"who": "naag"|"bhalu", "on": true|false}: ambushes while at war
			rivals.war(str(s.get("who", "naag")), bool(s.get("on", true)))
			_next()
		"brawl":   # story fight: thugs spawn at a place and come for Sheru (no police)
			_brawl_start(place(s), int(s.get("count", 4)), str(s.get("kind", "hyena")),
				str(s.get("boss", "rhino")), str(s.get("boss_name", "BOSS")), int(s.get("boss_hp", 4)))
		"dance":
			_t = float(s.get("secs", 6.0))
			if fr.driving:   # step out of the car to dance (Zara gets out too)
				fr._exit_car()
			fr.player.emote = "win"
			if fr.zara.node.visible:
				(fr.zara.ap as AnimationPlayer).play("win", 0.2)
		"fireworks":
			_fireworks(place(s))
			_next()
		"sunset":   # golden evening light
			fr._set_sunset()
			fr.game_minutes = 18.4 * 60.0
			_next()
		"night", "day":
			fr._set_night(s["do"] == "night")
			fr.game_minutes = (23.0 if s["do"] == "night" else 9.0) * 60.0
			_next()
		"call":   # G6 SHER PHONE call
			_t = gta.call_in(s)
		"intro":   # G6 mission intro cam
			_t = gta.intro(place(s), float(s.get("secs", 3.0)), str(s.get("title", "")))
		"van":
			gta.van_spawn(s)
			_next()
		"convoy":
			gta.convoy_spawn(s)
			_next()
		"steal", "lose", "deliver", "escort", "chase":
			gta.begin(s)
		"fight":
			fr.street.story_gang(gang_index(str(s.get("gang", ""))))
		"drive", "wait":
			pass
		_:
			push_warning("story: unknown step %s" % s)
			_next()


func _process(delta: float) -> void:
	if not running():
		_update_marker(delta)
		return
	if fr.street.jail_t > 0.0:
		return
	var s: Dictionary = pack["missions"][mission]["steps"][step]
	var me: Vector3 = fr.car.global_position if fr.driving else fr.player.global_position
	match s.get("do", ""):
		"steal", "lose", "deliver", "escort", "chase":
			if gta.done(s):
				_next()
		"say", "wait", "call", "intro":
			_t -= delta
			if _t <= 0.0:
				_next()
		"dance":
			_t -= delta
			if fr.zara.node.visible and not (fr.zara.ap as AnimationPlayer).is_playing():
				(fr.zara.ap as AnimationPlayer).play("wave", 0.2)
			if _t <= 0.0:
				fr.player.emote = ""
				_next()
		"brawl":
			if _brawl_update(delta):
				_next()
		"hunt":
			if rivals.left() == 0:
				rivals._finish()   # empty rival cars go too
				fr.controls.notify("ALL DOWN!", 1.5)
				Audio.voice("gang_khatam")
				_next()
		"goto":
			var p := place(s)
			if Vector2(me.x - p.x, me.z - p.z).length() < 7.0:
				fr.controls.has_wp = false
				fr._wp_beam.visible = false
				_next()
		"drive":
			if fr.driving:
				_next()
		"fight":
			if _gang_done == gang_index(str(s.get("gang", ""))):
				_next()


func _end_mission() -> void:
	var m: Dictionary = pack["missions"][mission]
	var reward := int(m.get("reward", 0))
	fr.money += reward
	gta.payout(str(m.get("title", "")), reward, int(m.get("respect", 0)))   # MISSION PASSED card
	Audio.voice("ann_passed", false)
	mission += 1
	Cloud.track("missions")
	Game.story_progress[pack_id] = mission
	Game.save_game()
	if mission < pack["missions"].size():   # next mission waits at its marker
		stop()
		_armed = false
		fr.controls.show_mission("NEXT MISSION", str(pack["missions"][mission].get("title", "")).to_upper(), "Follow the pink MISSION marker on the map")
		_scan = 0.0
	else:
		Cloud.track("story_done")
		fr.controls.notify("CHAPTER COMPLETE: %s" % str(pack.get("title", "")).to_upper(), 3.5)
		fr.controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", "Follow the MISSION marker on the map")
		stop()


const GANG_ALIAS := {"lakkadbaggha": "hyena", "geedad": "jackal", "gainda": "rhino"}   # story-pack keys → gang names


# ---- story fights (brawl) + fireworks
var _thugs: Array = []   # [{node, ap, hp, cd, t}]


func _brawl_start(at: Vector3, count: int, kind: String, boss := "rhino", boss_name := "BOSS", boss_hp := 4) -> void:
	for i in count:
		var n := Beast.glb(kind if i > 0 else boss)
		var a := TAU * i / count
		n.position = at + Vector3(cos(a), 0, sin(a)) * 12.0
		if i == 0:
			n.scale = Vector3.ONE * 1.2
		var l := Label3D.new()
		l.text = boss_name if i == 0 else "THUG"
		l.font_size = 44
		l.outline_size = 10
		l.modulate = Color(1, 0.35, 0.25)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position.y = 2.9
		n.add_child(l)
		fr.add_child(n)
		var ap := Beast.anim(n)
		ap.play("run")
		_thugs.append({"node": n, "ap": ap, "hp": boss_hp if i == 0 else 2, "cd": randf(), "t": 0.0})
	if not fr.player.punched.is_connected(_on_brawl_punch):
		fr.player.punched.connect(_on_brawl_punch)
	fr.controls.notify("LADO!", 1.5)
	Audio.voice("gang_panga")


func _brawl_update(delta: float) -> bool:
	var me: Vector3 = fr.player.global_position
	var alive := 0
	for th in _thugs:
		if th["hp"] <= 0:
			continue
		alive += 1
		var n: Node3D = th["node"]
		var ap: AnimationPlayer = th["ap"]
		th["cd"] -= delta
		th["t"] -= delta
		var to := me - n.global_position
		to.y = 0.0
		var d := to.length()
		n.rotation.y = atan2(-to.x, -to.z)
		if th["t"] > 0.0:
			continue
		if d > 1.6:
			fr.stand(n, n.global_position + to / d * minf(5.5 * delta, d - 1.5), delta)
			Beast.gait(ap, 5.5)
		elif th["cd"] <= 0.0 and not fr.driving:
			th["cd"] = 1.3 + randf() * 0.6
			th["t"] = 0.5
			ap.play("punch1", 0.1)
			ap.speed_scale = 1.0
			fr.street._hurt(0.04)
		elif ap.current_animation != "stand":
			ap.play("stand", 0.15)
	if alive == 0:
		for th in _thugs:
			var n2: Node3D = th["node"]
			get_tree().create_timer(4.0).timeout.connect(n2.queue_free)
		_thugs.clear()
		fr.controls.notify("ALL DOWN!", 1.5)
		Audio.voice("gang_khatam")
		return true
	return false


func _on_brawl_punch(hit_pos: Vector3, _fwd: Vector3) -> void:
	for th in _thugs:
		var n: Node3D = th["node"]
		if th["hp"] > 0 and Vector2(hit_pos.x - n.global_position.x, hit_pos.z - n.global_position.z).length() < 2.2:
			hit(th)


func hit(th: Dictionary, n := 1) -> void:
	th["hp"] -= n
	th["t"] = 0.4
	fr.rig.shake = 0.15
	Audio.sfx("hit_heavy", -2.0)
	(th["ap"] as AnimationPlayer).play("knockdown" if th["hp"] <= 0 else "hit_heavy", 0.1)
	if th["hp"] <= 0:
		(th["ap"] as AnimationPlayer).queue("ko")


func _fireworks(at: Vector3) -> void:
	for i in 8:
		var fw := CPUParticles3D.new()
		fw.one_shot = true
		fw.amount = 70
		fw.lifetime = 1.8
		fw.explosiveness = 1.0
		fw.spread = 180.0
		fw.initial_velocity_min = 7.0
		fw.initial_velocity_max = 11.0
		fw.gravity = Vector3(0, -3, 0)
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		sm.radial_segments = 6
		sm.rings = 3
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color.from_hsv(i / 8.0, 0.7, 1.0)
		sm.material = m
		fw.mesh = sm
		fw.position = at + Vector3(randf_range(-25, 25), 30 + randf() * 25, randf_range(10, 45))
		fw.emitting = false
		fr.add_child(fw)
		get_tree().create_timer(i * 0.5).timeout.connect(func():
			fw.emitting = true
			Audio.sfx("hit_heavy", -12.0, 0.3))
		get_tree().create_timer(i * 0.5 + 3.0).timeout.connect(fw.queue_free)


func gang_index(name: String) -> int:
	name = GANG_ALIAS.get(name.to_lower(), name)
	for i in fr.street.GANGS.size():
		if fr.street.GANGS[i]["name"].to_lower().begins_with(name.to_lower()):
			return i
	return -1


func place(s: Dictionary) -> Vector3:
	if s.has("x"):
		return Vector3(float(s["x"]), 0, float(s.get("z", 0)))
	var S = fr.street
	match str(s.get("place", "palace")):
		"palace": return Vector3(0, 0, 0)
		"pool": return Vector3(36, 0, 4)
		"taaj": return Vector3(fr.TAAJ_BLOCK.x * 40.0, 0, fr.TAAJ_BLOCK.y * 40.0 + 20.0)
		"dealer": return S.DEALER_POS + Vector3(-36, 0, 0)
		"thana": return S.block_pos(S.THANA_BLOCK) + Vector3(0, 0, 14)
		"docks": return fr.DOCKS_POS
		"zara": return fr.zara.HOME + Vector3(0, 0, 4)
		"beach": return Vector3(-60, 0, 505)
		"pier": return Vector3(130, 0, 665)
		"fort": return fr.CoastScript.FORT + Vector3(110, 0, 0)
		"fortin": return fr.CoastScript.FORT + Vector3(20, 0, 0)
		"hills": return fr.CoastScript.HILLS + Vector3(20, 0, 380)
		"lake": return fr.CoastScript.HILLS + Vector3(-60, 0, -80)
		"village": return fr.CoastScript.HILLS + Vector3(0, 0, 360)
		"harbour": return fr.CoastScript.HARBOUR + Vector3(-200, 0, -380)
		"quay": return fr.CoastScript.HARBOUR + Vector3(-120, 0, 560)
		"hospital": return wasted.HOSPITAL + Vector3(-wasted.HALF.x - 6, 0, 0)
	for vp in fr.villages._places:   # village spots by name: "SHAPUA CHAUPAL", "BHALU MELA", "SHAHAD GHAR", ...
		if vp[0] == str(s.get("place", "")).to_upper():
			return vp[1] + Vector3(0, 0, vp[2] * 0.5)
	var gi := gang_index(str(s.get("place", "")))
	if gi >= 0:
		return S.home_of(S.GANGS[gi]) + Vector3(0, 0, 8)
	return Vector3.ZERO


## G10: Sheru was WASTED during a mission: it fails and waits at its marker again (progress is kept).
func fail() -> void:
	if running():
		gta.on_fail(pack_id, pack, mission)   # reason banner + RETRY pill
	for th in _thugs:
		(th["node"] as Node3D).queue_free()
	_thugs.clear()
	rivals.call_off()
	stop()
	_armed = false
	_scan = 0.0
	fr.controls.notify("MISSION FAILED", 3.0)


## G10 self-check: `--screen=freeroam --auto --demo=hunt` (ambush on foot → Sheru beaten → WASTED → hospital),
## `--demo=wasted` (straight to the screen). Prints [g10] lines; FAIL lines mean a broken step.
func _g10_demo() -> void:
	Game.debug_auto = false   # stop freeroam's default auto tour (it drives a car, and _hurt ignores a driving Sheru)
	if fr.driving:
		fr._exit_car()
	var wait := func(secs: float) -> void:
		await get_tree().create_timer(secs, true, false, true).timeout
	await wait.call(2.0)
	var ok := func(cond: bool, what: String) -> void:
		print("[g10] %s %s" % ["ok  " if cond else "FAIL", what])
	ok.call(wasted.HOSPITAL.distance_to(place({"place": "hospital"})) < 30.0, "hospital place")
	fr.player.global_position = Vector3(150, 1, 150)
	fr.player.reset_physics_interpolation()
	if "--demo=hunt" in Game.args():
		for u in fr.guards:   # this check is Sheru alone against the squad
			(u["node"] as Node3D).visible = false
		fr.guards.clear()
		rivals.war("bhalu", true)
		ok.call(rivals.at_war("bhalu"), "bhalu at war (saved)")
		rivals._ambush_t = 0.5
		await wait.call(1.5)
		ok.call(rivals.who == "bhalu" and rivals.left() > 0, "ambush started: %d left, %d cars" % [rivals.left(), rivals.cars.size()])
		await wait.call(6.0)
		var near: float = rivals._nearest()
		ok.call(near < 12.0, "squad reached Sheru (%.1f m)" % near)
		ok.call(fr.player.health < 1.0, "Sheru took hits (hp %.2f)" % fr.player.health)
		for i in 6:   # punch the nearest thug down
			fr.player.punch()
			await wait.call(0.5)
		var down: int = rivals.thugs.filter(func(t): return t["hp"] <= 0).size()
		print("[g10] info thugs down after 6 punches: %d" % down)
		fr.player.health = 0.05
		for i in 30:   # the squad finishes him (cars' crews may still be arriving)
			if wasted.busy:
				break
			if i % 4 == 0:
				print("[g10] info t=%.1f hp=%.2f left=%d near=%.1f drv=%s states=%s" % [i * 0.5, fr.player.health, rivals.left(), rivals._nearest(), fr.driving,
					rivals.thugs.map(func(t): return "%d/%.1f/%.1f" % [t["hp"], t["t"], t["node"].global_position.distance_to(fr.player.global_position)])])
			await wait.call(0.5)
		ok.call(wasted.busy, "squad beat Sheru: WASTED")
	else:
		fr.street._hurt(2.0)
		await wait.call(0.5)
		ok.call(wasted.busy and wasted.phase == "title", "WASTED card up")
	var hp = wasted.hospital
	var hand_err := func(md: Dictionary) -> float:   # IK check: left hand bone vs its target
		var sk: Skeleton3D = md["n"].find_children("*", "Skeleton3D", true, false)[0]
		var bi := sk.find_bone("mixamorig_LeftHand")
		return (sk.global_transform * sk.get_bone_global_pose(bi)).origin.distance_to(md["h"][0].global_position)
	for i in 400:   # the RP chain: ambulance → medics + stretcher → ride → hospital → ER bed → bill (0.1 s polls)
		if wasted.phase == "amb" and wasted._amb and wasted._amb.global_position.distance_to(fr.player.global_position) < 6.0 and not has_meta("g10_amb"):
			set_meta("g10_amb", true)
			ok.call(true, "ambulance pulled up next to Sheru")
		if wasted.phase == "amb" and "--skip" in Game.args() and wasted._amb and not wasted._skip:
			wasted._skip = true   # the player taps: straight to the ER
			print("[g10] info tapped skip")
		if wasted.phase == "amb" and not has_meta("g10_gun"):
			set_meta("g10_gun", true)
			var gn = fr.guns._gun_node if fr.get("guns") else null
			ok.call(gn == null or not is_instance_valid(gn) or not gn.visible, "gun holstered during the rescue")
		if wasted._ride and wasted._S and not has_meta("g10_ride"):
			set_meta("g10_ride", true)
			var deck: Vector3 = wasted._S.to_global(Vector3(0, wasted.DECK, 0))
			ok.call(fr.player.global_position.distance_to(deck) < 1.6 and wasted._S.get_meta("straps")[0].visible, "Sheru strapped on the stretcher (%.2f m from deck)" % fr.player.global_position.distance_to(deck))
		if wasted._medics.size() == 2 and wasted._medics[0].has("glue") and wasted._ride and not has_meta("g10_ik"):
			set_meta("g10_ik", true)
			await wasted._medics[0]["arms"].modification_processed   # measure each pose right after its own IK pass
			var e0: float = hand_err.call(wasted._medics[0])
			await wasted._medics[1]["arms"].modification_processed
			var e1: float = hand_err.call(wasted._medics[1])
			ok.call(e0 < 0.25 and e1 < 0.25, "medics' hands on the handles (IK err %.2f / %.2f m)" % [e0, e1])
		if wasted.phase == "ward" and not has_meta("g10_ward"):
			set_meta("g10_ward", true)
			ok.call(hp.is_inside(fr.player.global_position) and hp.inside != null and hp.doctor != null, "woke in the ER (interior + doctor built)")
		if wasted.phase == "bill":
			break
		await wait.call(0.1)
	ok.call(has_meta("g10_amb"), "ambulance arrived (seen)")
	ok.call(wasted.phase == "bill" and wasted._bill.visible, "bill on screen: ₹%s" % wasted._fmt(wasted.total()))
	ok.call(not fr.controls.visible, "HUD hidden behind the bill")
	ok.call(Engine.time_scale == 1.0, "time scale restored")
	ok.call(rivals.who == "" and rivals.thugs.is_empty(), "squad called off")
	print("[g10] step bill frame=%d" % Engine.get_frames_drawn())
	await wait.call(1.5)   # leave the bill up long enough for a review frame
	var cash: int = fr.money
	wasted.pay_bill()
	await wait.call(1.0)
	ok.call(cash - int(fr.money) == wasted.total() or cash < wasted.total(), "bill paid (-₹%s)" % wasted._fmt(cash - int(fr.money)))
	ok.call(not wasted.busy and fr.player.is_physics_processing() and fr.player.visible, "walks free")
	ok.call(is_equal_approx(fr.player.health, 1.0), "health full")
	await wait.call(1.0)
	ok.call(not fr.get("guns") or not fr.guns._forced, "forced holster released after walking out (gun shows on next FIRE)")
	fr.rig.yaw = -PI / 2 + 0.35   # the ER from the aisle (frame for the review)
	fr.rig.pitch = -0.25
	fr.rig.dist = 6.5
	print("[g10] step er_view frame=%d" % Engine.get_frames_drawn())
	await wait.call(1.5)   # reception: heal + first-aid kit
	fr.player.global_position = hp.base() + Vector3(-hp.HALF.x + 3.8, 1.0, -6.0)
	fr.player.reset_physics_interpolation()
	fr.player.health = 0.4
	await wait.call(1.0)
	ok.call(hp._ui.visible, "reception buttons shown at the desk")
	var kits := int(Game.items.get("dawa", 0))
	ok.call(hp.service("heal") and is_equal_approx(fr.player.health, 1.0), "reception HEAL")
	ok.call(hp.service("kit") and int(Game.items.get("dawa", 0)) == kits + 1, "reception FIRST AID → BAG")
	await wait.call(1.5)
	fr.player.global_position = hp.out() + Vector3(-12, 1, 0)   # look back at the building
	fr.player.reset_physics_interpolation()
	fr.rig.yaw = -PI / 2
	fr.rig.pitch = 0.05
	fr.rig.dist = 18.0
	print("[g10] step exterior frame=%d" % Engine.get_frames_drawn())
	await wait.call(3.0)
	rivals.war("bhalu", false)
	Game.story_progress.erase("rival_bhalu")
	print("[g10] done")
