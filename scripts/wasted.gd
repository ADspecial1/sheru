extends CanvasLayer
## G10/G10b: GTA-style WASTED, played out like RP. street._hurt() calls wasted() when Sheru's health hits 0 on foot:
##   1 grey slow-mo + WASTED   2 SHER CITY 108 ambulance drives in (siren, lights), 2 paramedics stretcher Sheru in,
##   doors slam, the camera rides along (tap = skip)   3 fade → he wakes on the ER bed in SHER CITY HOSPITAL
##   (hospital.gd interior: heart monitor beeping, Dr. Chhabra's line)   4 itemised BILL → PAY (short of cash: Dubey
##   insurance covers it)   5 control back: walk out through the lobby.
## Police/gangs/rival squads are called off, a running story mission fails (it waits at its marker again).
## screen(title, sub, after) = the same grey title card for anything else (the police session uses it for BUSTED).
## Created by story_runner.setup(): freeroam.gd needs no change.

const HospitalScript := preload("res://scripts/hospital.gd")
const HOSPITAL := HospitalScript.C   # story_runner's "hospital" place
const HALF := HospitalScript.HALF
const BILL := [["AMBULANCE  •  SHER CITY 108", 5000], ["EMERGENCY ROOM", 20000], ["VIP SUITE  (bhai ka standard)", 25000]]
const DOC_LINES := [
	["hosp_doc_1", "Sheru bhai, ek aur ghoonsa padta toh aapki ayaal ka hairstyle hi badal jaata! Aaram se, sher."],
	["hosp_doc_2", "Sab theek hai, bhai. Bas ego thoda zakhmi hai... woh free mein theek kar diya."],
	["hosp_doc_3", "Itni jaldi wapas? Aapke liye toh VIP bed reserve kar dete hain!"],
]

var fr
var hospital
var busy := false
var phase := ""             # "", "title", "amb", "ward", "bill"
var _skip := false
var _amb: Node3D
var _siren_t := 0.0
var _grey: ColorRect
var _title: Label
var _sub: Label
var _black: ColorRect
var _bill: PanelContainer
var _bill_lines: Label
var _paid := false


func setup(freeroam) -> void:
	fr = freeroam
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D screen: hint_screen_texture, filter_linear;
uniform float amount = 0.0;
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	vec2 d = SCREEN_UV - 0.5;
	COLOR = vec4(mix(c, vec3(g) * (1.0 - dot(d, d) * 1.6), amount), 1.0);
}"""
	_grey = ColorRect.new()
	_grey.material = ShaderMaterial.new()
	_grey.material.shader = sh
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	for r in [_grey, _black]:
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.visible = false
		add_child(r)
	_title = _label(150, Color(0.85, 0.08, 0.06), 0.36)
	_sub = _label(40, Color(1, 1, 1), 0.60)
	_build_bill()
	hospital = HospitalScript.new()
	fr.add_child(hospital)
	hospital.setup(fr)
	if "--demo=g8" in Game.args():   # G8 per-layer perf probe (scripts/perf_probe.gd)
		var probe = load("res://scripts/perf_probe.gd").new()
		fr.add_child(probe)
		probe.setup(fr)
	if "--demo=jitter" in Game.args() or "--demo=jitter=car" in Game.args():   # camera jitter probe (scripts/jitter_probe.gd)
		var jp = load("res://scripts/jitter_probe.gd").new()
		fr.add_child(jp)
		jp.setup(fr)
	if "--demo=h2" in Game.args() or "--demo=chota" in Game.args() or "--demo=saver" in Game.args() or "--demo=feet" in Game.args() or "--demo=map" in Game.args() or "--demo=world" in Game.args():   # owner bug list 2026-12-23: asserts (scripts/h2_check.gd)
		var hc = load("res://scripts/h2_check.gd").new()
		fr.add_child(hc)
		hc.setup(fr)
	if "--demo=people" in Game.args():   # scripts/people_check.gd
		var pc = load("res://scripts/people_check.gd").new()
		pc.fr = fr
		fr.add_child(pc)
	if "--demo=sea" in Game.args():   # scripts/sea_check.gd
		var sc = load("res://scripts/sea_check.gd").new()
		sc.fr = fr
		fr.add_child(sc)
	if "--demo=beauty" in Game.args():   # scripts/beauty.gd
		var lk = load("res://scripts/beauty.gd").new()
		lk.fr = fr
		fr.add_child(lk)
	if "--demo=smooth" in Game.args():   # freezes + flicker (scripts/smooth_probe.gd)
		var sp = load("res://scripts/smooth_probe.gd").new()
		sp.fr = fr
		fr.add_child(sp)
	if "--demo=cpu" in Game.args():   # CPU ms per system (scripts/cpu_probe.gd)
		var cp = load("res://scripts/cpu_probe.gd").new()
		fr.add_child(cp)
		cp.setup(fr)
	if "--census" in Game.args():   # G8 draw census (scripts/draw_census.gd)
		var dc = load("res://scripts/draw_census.gd").new()
		fr.add_child(dc)
		dc.setup(fr)
	fr.controls.map_pois.append.call_deferred({"pos": HOSPITAL, "color": Color(1, 0.25, 0.25), "name": "SHER CITY HOSPITAL"})


func _label(fs: int, col: Color, y: float) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", UIKit.bold())
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", fs / 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.anchor_top = y
	l.anchor_bottom = y
	l.grow_vertical = Control.GROW_DIRECTION_BOTH   # centred on its anchor line
	l.modulate.a = 0.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _input(event: InputEvent) -> void:
	if phase == "amb" and event.is_pressed() and (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey):
		_skip = true
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_rescue_tick()
	if _amb and is_instance_valid(_amb):
		hospital.blink(_amb.get_meta("lights"))
		_siren_t -= delta
		if _siren_t <= 0.0:
			_siren_t = 1.8
			Audio.sfx("siren", -4.0, 0.0)


## Real-time wait; during the ambulance ride it ends early once the player taps to skip.
func _wait(secs: float) -> void:
	var t := 0.0
	while t < secs and not (phase == "amb" and _skip):
		await get_tree().process_frame
		t += get_process_delta_time() / maxf(Engine.time_scale, 0.01)


func _ground(p: Vector3) -> float:
	return fr.terrain.lift(p.x, p.z) if fr.terrain else 0.0


# ---------------------------------------------------------------- WASTED flow
## Sheru is down. Returns false if the flow is already playing.
func wasted() -> bool:
	if busy:
		return false
	busy = true
	_skip = false
	var st = fr.street
	st.heat = 0.0
	st.bust = 0.0
	st._clear_cops()
	st._calm_gangs()
	if fr.story.rivals:
		fr.story.rivals.call_off()
	if fr.story.running():
		fr.story.fail()
	if fr.player.anim:
		fr.player.anim.play("ko", 0.1)
	fr.player.set_physics_process(false)   # lies there; set_active(false) would hide him
	Audio.sfx("hit_heavy", 2.0)
	Input.vibrate_handheld(400)
	Cloud.track("wasted")
	_flow()
	return true


func _flow() -> void:
	var p = fr.player
	fr.controls.visible = false
	if fr.get("guns"):
		fr.guns.holster(true)   # no rocket launcher on the stretcher or in the ER
	var rig_keep: Array = [fr.rig.dist, fr.rig.pitch]
	# 1 WASTED card (slow-mo)
	phase = "title"
	_card("WASTED", "")
	await _wait(2.4)
	Engine.time_scale = 1.0
	var tw := create_tween().set_ignore_time_scale(true)
	var mat: ShaderMaterial = _grey.material
	tw.tween_method(func(v: float): mat.set_shader_parameter("amount", v), 1.0, 0.0, 0.6)
	tw.parallel().tween_property(_title, "modulate:a", 0.0, 0.4)
	# 2 the rescue: ambulance, paramedics, stretcher (tap = skip straight to the ER)
	phase = "amb"
	fr.rig.dist = 7.5
	fr.rig.pitch = -0.4
	# the full rescue (~18 s) the first time and every 5th WASTED; otherwise a 5 s short cut
	var n: int = int(Game.story_progress.get("wasted_n", 0)) + 1
	Game.story_progress["wasted_n"] = n
	if "--short" not in Game.args() and (n == 1 or n % 5 == 0):
		await _pickup()
		if not _skip:
			await _ride_along()
		if not _skip:
			await _arrive()
	else:
		await _shortcut()
	await _fade(1.0, 0.4)
	_clear_rescue()
	if _amb:
		_amb.queue_free()
		_amb = null
	# 3 the ER: he wakes on the bed
	phase = "ward"
	_grey.visible = false
	_title.modulate.a = 0.0
	if hospital.inside == null:
		hospital.build_inside()
	p.set_active(true)
	p.set_physics_process(false)
	var lie: Vector3 = hospital.bed() + Vector3(-1.2, 0.2, 0)   # flat on his back like on the stretcher, head at the pillow (+X)
	var stand_at: Vector3 = hospital.bed() + Vector3(-1.75, -0.75, 0)   # on his feet at the foot of the bed, facing the aisle
	p.global_position = lie
	p.reset_physics_interpolation()
	if p.model:
		p.model.rotation = Vector3(PI / 2, PI / 2, 0)
	if p.anim:
		p.anim.play("stand", 0.0)
	fr.rig.target = p
	fr.rig.follow_heading = false
	fr.rig.yaw = -PI / 2     # camera in the aisle (-X of the bed), looking at the bed and the back wall
	fr.rig.pitch = -0.35
	fr.rig.dist = 4.5
	p.health = 1.0
	await _fade(0.0, 0.7)
	await _wait(1.2)
	# he sits up and swings off the end of the bed onto his feet (feet are the model's origin)
	var m: Node3D = p.model if p.model else p
	var up := create_tween()
	up.tween_method(func(k: float):
		m.rotation.x = lerpf(PI / 2, 0.0, k)
		var pos: Vector3 = lie.lerp(stand_at, k)
		pos.y += sin(k * PI) * 0.25
		p.global_position = pos, 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _wait(0.95)
	if p.anim:
		p.anim.play("idle", 0.3)
	var line: Array = DOC_LINES[randi() % DOC_LINES.size()]
	var clip := Audio.voice(line[0])
	if clip <= 0.0:
		Audio.speak(line[1])
	fr.controls.subtitle("DR. CHHABRA", line[1], maxf(clip, 3.5))
	await _wait(maxf(clip, 2.6))
	# 4 the bill (HUD + subtitle hidden behind it)
	phase = "bill"
	fr.controls.subtitle("", "", 0.0)
	_show_bill()
	while not _paid:
		await get_tree().process_frame
	_bill.visible = false
	# 5 walk out
	fr.controls.visible = true
	fr.rig.dist = rig_keep[0]
	fr.rig.pitch = rig_keep[1]
	p.global_position = stand_at + Vector3(0, 0.05, 0)   # where he got up: no jump
	p.reset_physics_interpolation()
	p.set_physics_process(true)
	if p.anim:
		p.anim.play("idle", 0.2)
	if fr.get("guns"):
		fr.guns.holster(false)
	fr.controls.show_mission("FREE ROAM", "SHER CITY HOSPITAL", fr._next_hint())
	fr.controls.banner("SHER CITY HOSPITAL", "Get well soon, Sheru  •  Reception sells FIRST AID", 3.2, 2)
	fr.street.knocked_out.emit()   # turf.gd: a gang war in progress is lost
	phase = ""
	busy = false


# ---------------------------------------------------------------- rescue (G10b): ambulance, medics, stretcher
## No kneel/lift/carry Mixamo clips, so the medics' arms and legs are posed with TwoBoneIK3D: hands on the stretcher
## handles or under Sheru, feet pinned while they crouch. Walking speeds match the clips' foot speed (no sliding).
const WALK_V := 1.6        # m/s: the walk clip's ground speed at Beast scale (measured from the foot track)
const SL := 2.5            # stretcher length (Sheru is 2.4 m)
const DECK := 0.75         # stretcher deck height
const GRIP_Y := 0.45       # handle bars stand this far above the deck
const LIE_Y := 0.36        # Sheru's origin (his feet) above the deck when he lies on his back
const CROUCH := 0.7
var _S: Node3D             # the stretcher
var _ride := false         # Sheru glued to the stretcher deck
var _medics: Array = []    # {n, ap, arms, legs, h: [L, R], f: [L, R], glue?, back?, hold?}
var _doors: Array = []     # 2 hinge pivots on the ambulance's rear
var _amb_len := 5.6
var _amb_w := 2.2


## Where the ambulance comes from and stops: it parks alongside Sheru with its rear doors near him, and it only drives
## in on a line with a clear ray to Sheru (nothing in between), trying 16 directions around him, the camera's first.
func _route(me: Vector3) -> Array:
	var space: PhysicsDirectSpaceState3D = fr.get_world_3d().direct_space_state
	var excl: Array[RID] = [fr.player.get_rid()]
	var clear := func(a: Vector3, b: Vector3) -> bool:
		var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * 1.2, b + Vector3.UP * 1.2)
		q.exclude = excl
		return space.intersect_ray(q).is_empty()
	var f0: Vector3 = fr.rig.forward_flat()
	var a0 := atan2(f0.x, f0.z)
	for dist in [45.0, 28.0, 16.0]:
		for k in 16:
			var a := a0 + (k / 2) * (TAU / 16.0) * (1.0 if k % 2 == 0 else -1.0)
			var u := Vector3(sin(a), 0, cos(a))          # from Sheru towards where the ambulance comes from
			for side in [1.0, -1.0]:
				var lat = Vector3(-u.z, 0, u.x) * side
				var stop: Vector3 = me + lat * 2.6 - u * (_amb_len / 2.0 - 1.4)   # rear doors ~1.4 m past Sheru
				stop.y = _ground(stop)
				var start: Vector3 = stop + u * dist
				start.y = _ground(start)
				if clear.call(start, stop) and clear.call(stop, me) and clear.call(stop - u * 3.0, stop):
					return [start, stop]
	var st: Vector3 = me + Vector3(2.6, 0, 0)
	return [st + Vector3(0, 0, -20), st]   # ponytail: nothing clear in 96 tries (deep in a building block) → short pull-in


func _amb_dims() -> void:
	var box := AABB()
	var first := true
	for mi in _amb.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var bb: AABB = (_amb.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	if not first and box.size.z > 3.0:
		_amb_len = box.size.z
		_amb_w = box.size.x


## Two white rear doors on hinges at the ambulance's back corners (the GLB has no door parts).
func _add_doors() -> void:
	_doors.clear()
	for sx in [-1.0, 1.0]:
		var hinge := Node3D.new()
		_amb.add_child(hinge)
		hinge.position = Vector3(sx * _amb_w * 0.47, 0.45, _amb_len / 2.0 + 0.03)
		var d := Beast.part(hinge, Beast.box(Vector3(_amb_w * 0.46, 1.7, 0.05)), Color(0.97, 0.97, 0.97), Vector3(-sx * _amb_w * 0.23, 0.85, 0))
		Beast.part(d, Beast.box(Vector3(_amb_w * 0.46, 0.18, 0.06)), Color(1.0, 0.45, 0.1), Vector3(0, -0.1, 0))   # 108 orange band
		Beast.part(d, Beast.box(Vector3(0.36, 0.4, 0.06)), Color(0.3, 0.4, 0.5), Vector3(0, 0.45, 0), Vector3.ONE, Vector3.ZERO, 0.1, 0.4)   # window
		hinge.set_meta("sx", sx)
		_doors.append(hinge)


func _open_doors(open: bool, secs := 0.45) -> void:
	var t := create_tween().set_parallel(true)
	for h in _doors:
		t.tween_property(h, "rotation:y", (h.get_meta("sx") * 1.9) if open else 0.0, secs).set_trans(Tween.TRANS_SINE)
	Audio.sfx("block", -6.0 if open else 0.0, 0.0)


func _stretcher() -> Node3D:
	var s := Node3D.new()
	fr.add_child(s)
	var metal := Color(0.74, 0.76, 0.8)
	var deck := Node3D.new()
	deck.position.y = DECK
	s.add_child(deck)
	Beast.part(deck, Beast.box(Vector3(0.72, 0.07, SL)), metal, Vector3.ZERO, Vector3.ONE, Vector3.ZERO, 0.3, 0.7)
	Beast.part(deck, Beast.box(Vector3(0.66, 0.11, SL - 0.12)), Color(0.96, 0.97, 1.0), Vector3(0, 0.09, 0))
	Beast.part(deck, Beast.box(Vector3(0.52, 0.1, 0.42)), Color(0.85, 0.93, 1.0), Vector3(0, 0.19, -SL / 2.0 + 0.32))   # pillow: head = -Z
	for z in [-1.0, 1.0]:   # handle frames at both ends
		var ez: float = z * (SL / 2.0 + 0.1)
		for x in [-0.33, 0.33]:
			Beast.part(deck, Beast.box(Vector3(0.04, GRIP_Y, 0.04)), metal, Vector3(x, GRIP_Y / 2.0, ez), Vector3.ONE, Vector3.ZERO, 0.3, 0.8)
		Beast.part(deck, Beast.box(Vector3(0.7, 0.05, 0.05)), Color(0.15, 0.15, 0.17), Vector3(0, GRIP_Y, ez), Vector3.ONE, Vector3.ZERO, 0.5)
	var straps := []
	for z in [-0.35, 0.45]:
		var st := Beast.part(deck, Beast.box(Vector3(0.8, 0.06, 0.14)), Color(0.1, 0.2, 0.55), Vector3(0, LIE_Y + 0.05, z))
		st.visible = false
		straps.append(st)
	var legs := Node3D.new()   # pivot under the deck: scale.y folds the legs up into the frame
	legs.position.y = DECK
	s.add_child(legs)
	for x in [-0.28, 0.28]:
		for z in [-SL / 2.0 + 0.25, SL / 2.0 - 0.25]:
			Beast.part(legs, Beast.box(Vector3(0.05, DECK - 0.12, 0.05)), metal, Vector3(x, -(DECK - 0.12) / 2.0, z), Vector3.ONE, Vector3.ZERO, 0.3, 0.8)
			Beast.part(legs, Beast.sphere(0.07), Color(0.1, 0.1, 0.1), Vector3(x, -DECK + 0.07, z))
	s.set_meta("straps", straps)
	s.set_meta("legs", legs)
	return s


func _medic(kind: String) -> Dictionary:
	var n := Beast.glb(kind)
	if n == null:
		return {}
	fr.add_child(n)
	hospital.dress(n, "medic")
	var sks := n.find_children("*", "Skeleton3D", true, false)
	var md := {"n": n, "ap": Beast.anim(n), "h": [], "f": []}
	if sks.is_empty():
		return md
	var sk: Skeleton3D = sks[0]
	# [key, upper, lower, end, targets, pole offset in the model (it faces -Z; its left is -X)]
	for part in [["arms", "Arm", "ForeArm", "Hand", "h", Vector3(0.7, 1.3, 0.9)], ["legs", "UpLeg", "Leg", "Foot", "f", Vector3(0.25, 0.9, -1.4)]]:
		var ik := TwoBoneIK3D.new()
		sk.add_child(ik)
		ik.setting_count = 2
		ik.influence = 0.0
		for i in 2:
			var side: String = ["Left", "Right"][i]
			ik.set_root_bone_name(i, "mixamorig_%s%s" % [side, part[1]])
			ik.set_middle_bone_name(i, "mixamorig_%s%s" % [side, part[2]])
			ik.set_end_bone_name(i, "mixamorig_%s%s" % [side, part[3]])
			var t := Marker3D.new()
			fr.add_child(t)
			md[part[4]].append(t)
			ik.set_target_node(i, ik.get_path_to(t))
			var pole := Marker3D.new()
			n.add_child(pole)
			var o: Vector3 = part[5]
			pole.position = Vector3(o.x * (-1.0 if i == 0 else 1.0), o.y, o.z)
			ik.set_pole_node(i, ik.get_path_to(pole))
		md[part[0]] = ik
	_play(md, "idle")
	return md


func _play(md: Dictionary, clip: String, speed := 1.0) -> void:
	var ap = md.get("ap")
	if ap and is_instance_valid(ap) and ap.has_animation(clip):
		if ap.current_animation != clip:
			ap.play(clip, 0.2)
		ap.speed_scale = speed


func _face(md: Dictionary, dir: Vector3) -> void:
	if dir.length() > 0.01:
		md["n"].rotation.y = atan2(-dir.x, -dir.z)   # same facing rule as story_runner's brawl thugs


## Walk a medic to `to` at the clip's own speed; returns the seconds it takes (the caller awaits).
func _walk(md: Dictionary, to: Vector3, face_after := Vector3.ZERO) -> float:
	var n: Node3D = md["n"]
	to.y = _ground(to)
	var d: Vector3 = to - n.global_position
	d.y = 0.0
	var secs := maxf(d.length() / WALK_V, 0.15)
	_face(md, d)
	_play(md, "walk")
	var t := create_tween()
	t.tween_property(n, "global_position", to, secs)
	t.tween_callback(func():
		_play(md, "stand")
		if face_after != Vector3.ZERO:
			_face(md, face_after))
	return secs


## Medic glued to a stretcher end: `z` in the stretcher frame, facing its -Z (`back` = facing +Z), hands on that end's bar.
func _grab(md: Dictionary, z: float, back: bool) -> void:
	md["glue"] = Vector3(0, 0, z)
	md["back"] = back
	var ez: float = signf(z) * (SL / 2.0 + 0.1)
	var lx := 0.3 if back else -0.3   # the medic's own left hand takes the bar on his left
	md["hold"] = func() -> Array:
		return [_S.to_global(Vector3(lx, DECK + GRIP_Y, ez)), _S.to_global(Vector3(-lx, DECK + GRIP_Y, ez))]
	md["arms"].influence = 1.0


func _release(md: Dictionary) -> void:
	md.erase("glue")
	md.erase("hold")
	if md.has("arms"):
		md["arms"].influence = 0.0


## Hands under Sheru's shoulders and hips, on the medic's side of him.
func _hold_sheru(md: Dictionary) -> void:
	var p = fr.player
	md["hold"] = func() -> Array:
		var m: Node3D = p.model if p.model else p
		var c1: Vector3 = m.to_global(Vector3(0, 1.45, 0))
		var c2: Vector3 = m.to_global(Vector3(0, 0.85, 0))
		var side: Vector3 = md["n"].global_position - (c1 + c2) / 2.0
		side.y = 0.0
		side = side.normalized() * 0.28
		return [c1 + side, c2 + side]
	md["arms"].influence = 1.0


## Crouch (on=true) / stand: the body drops CROUCH metres while leg IK keeps both feet planted where they stand.
func _crouch(md: Dictionary, on: bool, secs: float) -> void:
	var n: Node3D = md["n"]
	if not md.has("legs"):
		return
	if on:
		_play(md, "stand")
		var g := _ground(n.global_position)
		var side := n.global_transform.basis.x.normalized()
		for i in 2:
			var f: Marker3D = md["f"][i]
			f.global_position = n.global_position + side * (0.22 * (-1.0 if i == 0 else 1.0)) + Vector3(0, g - n.global_position.y + 0.1, 0)
	var t := create_tween().set_parallel(true)
	t.tween_property(md["legs"], "influence", 1.0 if on else 0.0, secs)
	t.tween_property(n, "position:y", _ground(n.global_position) - (CROUCH if on else 0.0), secs).set_trans(Tween.TRANS_SINE)


func _glue_sheru() -> void:
	var p = fr.player
	p.global_position = _S.to_global(Vector3(0, DECK + LIE_Y, SL / 2.0 - 0.15))
	if p.model:
		p.model.rotation = Vector3(PI / 2, _S.global_rotation.y + PI, 0)   # flat on his back, head at the -Z (pillow) end


func _rescue_tick() -> void:
	if _S == null or not is_instance_valid(_S):
		return
	for md in _medics:
		var n: Node3D = md["n"]
		if md.has("glue"):
			var at: Vector3 = _S.to_global(md["glue"])
			at.y = _ground(at)
			n.global_position = at
			n.rotation.y = _S.global_rotation.y + (PI if md["back"] else 0.0)
		if md.has("hold"):
			var hp: Array = md["hold"].call()
			md["h"][0].global_position = hp[0]
			md["h"][1].global_position = hp[1]
	if _ride:
		_glue_sheru()


## Move the stretcher (and whoever is glued to it) to `to`, turning to `yaw`, at walking speed. Returns seconds.
func _roll(to: Vector3, yaw: float, rolling := true) -> float:
	to.y = _ground(to)
	var secs := maxf((to - _S.global_position).length() / WALK_V, 0.4)
	var t := create_tween().set_parallel(true)
	t.tween_property(_S, "global_position", to, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(_S, "rotation:y", _S.rotation.y + wrapf(yaw - _S.rotation.y, -PI, PI), secs * 0.5)
	if rolling:
		for md in _medics:
			if md.has("glue"):
				_play(md, "walk")
		t.chain().tween_callback(func():
			for md in _medics:
				if md.has("glue"):
					_play(md, "stand"))
	return secs


func _straps(on: bool) -> void:
	for st in _S.get_meta("straps"):
		st.visible = on
		if on:
			st.scale = Vector3(0.05, 1, 1)
			create_tween().tween_property(st, "scale", Vector3.ONE, 0.3)
	if on:
		Audio.sfx("block", -8.0, 0.2)


func _legs(fold: bool, secs: float) -> void:
	create_tween().tween_property(_S.get_meta("legs"), "scale:y", 0.12 if fold else 1.0, secs)


func _clear_rescue() -> void:
	_ride = false
	for md in _medics:
		for k in ["h", "f"]:
			for t in md.get(k, []):
				t.queue_free()
		if is_instance_valid(md["n"]):
			md["n"].queue_free()
	_medics.clear()
	if _S and is_instance_valid(_S):
		_S.queue_free()
	_S = null


func _mark(step: String) -> void:   # demo frame index per step (the render picks one frame each)
	if Game.debug_auto or "--auto" in Game.args():
		print("[g10] step %s frame=%d" % [step, Engine.get_frames_drawn()])


## Pick-up (about 10 s): ambulance pulls up → doors open → medics step out and pull the stretcher out (legs unfold) →
## roll it beside Sheru → crouch either side, lift him together, lay him on his back, strap in → stand, walk in step
## to the rear doors → stretcher slides in head first (legs fold) → one medic climbs in, the other shuts the doors.
func _pickup() -> void:
	var p = fr.player
	var me: Vector3 = p.global_position
	me.y = _ground(me)
	_amb = hospital.ambulance(true)
	fr.add_child(_amb)
	_amb_dims()
	var r := _route(me)
	var start: Vector3 = r[0]
	var stop: Vector3 = r[1]
	_amb.global_position = start
	_amb.look_at(stop, Vector3.UP)
	_siren_t = 0.0
	var drive := create_tween()
	drive.tween_property(_amb, "global_position", stop, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _wait(3.1)
	drive.kill()
	_amb.global_position = stop
	if _skip:
		return
	var ab: Basis = _amb.global_transform.basis.orthonormalized()
	var back: Vector3 = ab.z                      # out of the rear doors
	var rear: Vector3 = stop + back * (_amb_len / 2.0)
	_add_doors()
	_mark("arrive")
	_open_doors(true)
	await _wait(0.5)
	# medics step down out of the back; the stretcher sits inside, legs folded, head towards the cab
	_S = _stretcher()
	_S.global_position = rear - back * (SL / 2.0 + 0.1)
	_S.global_basis = ab
	_S.get_meta("legs").scale.y = 0.12
	var a := _medic("leopard")
	var b := _medic("jackal")
	if a.is_empty() or b.is_empty():
		return
	_medics = [a, b]
	for k in 2:
		var md: Dictionary = _medics[k]
		md["n"].global_position = rear - back * 0.4 + ab.x * (0.45 if k == 0 else -0.45) + Vector3.UP * 0.6
		_face(md, back)
	var wa := _walk(a, rear + back * 1.0 + ab.x * 0.9, -back)
	var wb := _walk(b, rear + back * (0.12 + 0.35), -back)
	await _wait(maxf(wa, wb))
	if _skip:
		return
	# pull the stretcher out (b walks backwards holding the foot-end bar; the legs drop as it clears the floor)
	_grab(b, SL / 2.0 + 0.1 + 0.35, false)
	var out_to: Vector3 = rear + back * (SL / 2.0 + 0.3)
	var t_out := _roll(out_to, _S.rotation.y, false)
	_play(b, "walk_back")
	_legs(false, t_out * 0.6)
	await _wait(t_out)
	_play(b, "stand")
	_grab(a, -(SL / 2.0 + 0.1 + 0.35), false)
	_mark("stretcher_out")
	await _wait(0.2)
	# roll it foot-first to beside Sheru, parallel to the line it came on
	var dir: Vector3 = me - _S.global_position
	dir.y = 0.0
	var perp := Vector3(-dir.z, 0, dir.x).normalized()
	if (me + perp - _S.global_position).length() > (me - perp - _S.global_position).length():
		perp = -perp
	var spot: Vector3 = me + perp * 1.05
	var head_dir: Vector3 = (_S.global_position - spot)
	head_dir.y = 0.0
	b["back"] = true      # turn round: b leads facing the way they go
	b["glue"] = Vector3(0, 0, SL / 2.0 + 0.1 + 0.35)
	_grab(b, SL / 2.0 + 0.1 + 0.35, true)
	var t_roll := _roll(spot, atan2(head_dir.x, head_dir.z))   # the stretcher's +Z (foot end) leads
	await _wait(t_roll)
	if _skip:
		return
	_mark("beside")
	# medics either side: a beyond Sheru, b beyond the stretcher; crouch, hands under him
	_release(a)
	_release(b)
	var side_a: Vector3 = me - perp * 0.8
	var side_b: Vector3 = spot + perp * 0.75
	var w1 := _walk(a, side_a, perp)
	var w2 := _walk(b, side_b, -perp)
	await _wait(maxf(w1, w2) + 0.05)
	if _skip:
		return
	_hold_sheru(a)
	_hold_sheru(b)
	_crouch(a, true, 0.45)
	_crouch(b, true, 0.45)
	await _wait(0.5)
	_mark("kneel")
	# lift together: he rises, turns flat on his back and settles on the deck; they stand as he comes up
	var m: Node3D = p.model if p.model else p
	var from_pos: Vector3 = p.global_position
	var from_rot: Vector3 = m.rotation
	var to_pos: Vector3 = _S.to_global(Vector3(0, DECK + LIE_Y, SL / 2.0 - 0.15))
	var to_rot := Vector3(PI / 2, _S.global_rotation.y + PI, 0)
	# turn him onto his back where he lies (body centre stays put), 0.4 s, then lift
	var head_w: Vector3 = -_S.global_basis.z.normalized()
	var flat: Vector3 = from_pos - head_w * 1.2
	flat.y = _ground(flat) + 0.2
	if p.anim:
		p.anim.play("stand", 0.3)
	var turn := create_tween()
	turn.tween_method(func(k: float):
		p.global_position = from_pos.lerp(flat, k)
		m.rotation = Vector3(lerpf(from_rot.x, to_rot.x, k), lerp_angle(from_rot.y, to_rot.y, k), lerpf(from_rot.z, 0.0, k)),
		0.0, 1.0, 0.4).set_trans(Tween.TRANS_SINE)
	await _wait(0.45)
	_crouch(a, false, 1.0)
	_crouch(b, false, 1.0)
	var lift := create_tween()
	lift.tween_method(func(k: float):
		var pos: Vector3 = flat.lerp(to_pos, k)
		pos.y += sin(k * PI) * 0.45
		p.global_position = pos
		m.rotation = to_rot,
		0.0, 1.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _wait(0.4)
	_mark("lift")
	await _wait(0.65)
	_ride = true
	_straps(true)
	await _wait(0.4)
	_mark("strapped")
	if _skip:
		return
	# to the ends: b takes the head end (leads into the ambulance), a the foot end; walk in step to the doors
	_release(a)
	_release(b)
	var hz := -(SL / 2.0 + 0.1 + 0.35)
	var fz := SL / 2.0 + 0.1 + 0.35
	var w3 := _walk(b, _S.to_global(Vector3(0, 0, hz)), -_S.global_basis.z)
	var w4 := _walk(a, _S.to_global(Vector3(0, 0, fz)), -_S.global_basis.z)
	await _wait(maxf(w3, w4))
	_grab(b, hz, false)
	_grab(a, fz, false)
	var load_at: Vector3 = rear + back * (SL / 2.0 + 0.1 + 0.35 + 0.9)
	# camera behind the medics, looking at the rear doors (so the loading is in full view)
	var cf: Vector3 = rear - _S.global_position
	cf.y = 0.0
	cf = cf.normalized().rotated(Vector3.UP, 0.5)
	fr.rig.target = _S
	fr.rig.yaw = atan2(-cf.x, -cf.z)
	fr.rig.dist = 7.0
	var t_go := _roll(load_at, atan2(-back.x, -back.z) + PI)   # head (-Z) towards the cab
	await _wait(t_go * 0.5)
	_mark("carry")
	await _wait(t_go * 0.5)
	if _skip:
		return
	# head-end medic steps aside; the foot-end medic pushes it in, legs fold as it rolls onto the floor
	_release(b)
	var w5 := _walk(b, rear + back * 0.8 + ab.x * (_amb_w * 0.5 + 0.7), ab.x)
	var into: Vector3 = rear - back * (SL / 2.0 + 0.2)
	var t_in := _roll(into, _S.rotation.y)
	_legs(true, t_in * 0.5)
	await _wait(t_in * 0.5)
	_mark("load")
	await _wait(maxf(t_in * 0.5, w5 - t_in * 0.5))
	# a climbs in after him, b shuts the doors
	_release(a)
	_play(a, "walk")
	create_tween().tween_property(a["n"], "global_position", rear - back * 0.9 + Vector3.UP * 0.6, 0.7)
	await _wait(0.7)
	_open_doors(false)
	await _wait(0.25)
	Audio.sfx("block", -2.0, 0.0)
	_mark("doors_shut")
	await _wait(0.35)


## Short cut: the ambulance is already at his side, the rear doors shut on the stretcher, siren whoosh, it pulls away.
func _shortcut() -> void:
	var p = fr.player
	var me: Vector3 = p.global_position
	_amb = hospital.ambulance(true)
	fr.add_child(_amb)
	_amb_dims()
	var r := _route(me)
	var stop: Vector3 = r[1]
	var go: Vector3 = stop + (stop - r[0]).normalized() * 10.0
	_amb.global_position = stop
	_amb.look_at(go, Vector3.UP)
	_add_doors()
	for h in _doors:
		h.rotation.y = h.get_meta("sx") * 1.9
	p.set_active(false)   # he is on the stretcher inside
	var back: Vector3 = _amb.global_transform.basis.z
	fr.rig.target = _amb
	fr.rig.yaw = atan2(back.x, back.z) + 0.35   # behind the rear doors
	fr.rig.dist = 7.0
	fr.rig.pitch = -0.3
	_mark("short_doors")
	await _wait(0.5)
	_open_doors(false, 0.35)
	await _wait(0.5)
	Audio.sfx("siren", 2.0, 0.0)
	_mark("short_whoosh")
	var t := create_tween()
	t.tween_property(_amb, "global_position", go, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _wait(1.0)


## The camera rides along as the ambulance pulls away towards the hospital.
func _ride_along() -> void:
	_ride = false
	fr.player.set_active(false)
	_clear_rescue()
	var stop: Vector3 = _amb.global_position
	var to_h: Vector3 = HOSPITAL - stop
	to_h.y = 0.0
	var away: Vector3 = stop + to_h.normalized() * minf(40.0, to_h.length())
	away.y = _ground(away)
	_amb.look_at(away, Vector3.UP)
	fr.rig.target = _amb
	fr.rig.follow_heading = true
	var ride := create_tween()
	ride.tween_property(_amb, "global_position", away, 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _wait(3.4)
	ride.kill()
	fr.rig.follow_heading = false


## At SHER CITY HOSPITAL, the same in reverse: under the canopy the doors open and the stretcher comes out wheels down,
## rolled to the entrance → (cut inside) rolled through the ER to the bed, and the medics lift him across onto it.
func _arrive() -> void:
	var p = fr.player
	await _fade(1.0, 0.4)
	if hospital.inside == null:
		hospital.build_inside()
	var b0: Vector3 = hospital.base()
	var hx: float = HALF.x
	# outside: ambulance under the canopy, rear to the doors (it faces away from the building: -X)
	var park: Vector3 = b0 + Vector3(-hx - 5.2 - _amb_len / 2.0, 0, 0)
	park.y = _ground(park)
	_amb.global_position = park
	_amb.look_at(park + Vector3(-5, 0, 0), Vector3.UP)
	var ab: Basis = _amb.global_transform.basis.orthonormalized()
	var back: Vector3 = ab.z
	var rear: Vector3 = park + back * (_amb_len / 2.0)
	_S = _stretcher()
	_S.global_position = rear - back * (SL / 2.0 + 0.1)
	_S.global_basis = ab
	_S.get_meta("legs").scale.y = 0.12
	p.set_active(true)
	p.set_physics_process(false)
	if p.anim:
		p.anim.play("stand", 0.0)
	_ride = true
	_glue_sheru()
	var a := _medic("leopard")
	var b := _medic("jackal")
	if a.is_empty() or b.is_empty():
		return
	_medics = [a, b]
	b["n"].global_position = rear + back * 0.45
	_grab(b, SL / 2.0 + 0.1 + 0.35, false)
	a["n"].global_position = rear + back * 0.9 + ab.x * 1.0
	_face(a, -back)
	fr.rig.target = _S
	var cf := Vector3(cos(0.55), 0, sin(0.55))   # camera on the road side looking at the building (+X): no wall slab in front
	fr.rig.yaw = atan2(-cf.x, -cf.z)
	fr.rig.dist = 8.0
	await _fade(0.0, 0.4)
	_open_doors(true, 0.01)
	var t_out := _roll(rear + back * (SL / 2.0 + 0.3), _S.rotation.y, false)
	_play(b, "walk_back")
	_legs(false, t_out * 0.6)
	await _wait(t_out)
	if _skip:
		return
	_grab(a, -(SL / 2.0 + 0.1 + 0.35), false)
	_grab(b, SL / 2.0 + 0.1 + 0.35, true)
	_mark("hosp_out")
	var t_door := _roll(b0 + Vector3(-hx - 1.6 - SL / 2.0, 0, 0), _S.rotation.y)   # foot end first towards the doors
	await _wait(t_door)
	if _skip:
		return
	# inside: rolled through the ER to the bed (beds lie along X, head at the back wall)
	await _fade(1.0, 0.35)
	var bp: Vector3 = hospital.bed() - Vector3(0, 0.75, 0)
	var lane: Vector3 = bp + Vector3(0, 0, -1.45)
	_S.global_position = lane + Vector3(-3.0, 0, 0)
	_S.rotation.y = -PI / 2       # head (-Z) towards +X: the back wall, like the bed
	_S.get_meta("legs").scale.y = 1.0
	_amb.visible = false
	fr.rig.target = _S
	fr.rig.yaw = -PI / 2 + 0.5
	fr.rig.pitch = -0.4
	fr.rig.dist = 5.5
	_rescue_tick()
	await _fade(0.0, 0.35)
	var t_ward := _roll(lane, -PI / 2)
	await _wait(t_ward)
	if _skip:
		return
	_mark("er_bed")
	# across onto the bed: a on the lane side, b beyond the bed
	_release(a)
	_release(b)
	var w1 := _walk(a, lane + Vector3(0, 0, -0.75), Vector3(0, 0, 1))
	var w2 := _walk(b, bp + Vector3(-0.5, 0, 1.35), Vector3(0, 0, -1))
	await _wait(maxf(w1, w2))
	_straps(false)
	_hold_sheru(a)
	_hold_sheru(b)
	_ride = false
	var from_pos: Vector3 = p.global_position
	var to_pos: Vector3 = hospital.bed() + Vector3(-1.2, 0.2, 0)   # feet at the bed's foot end, head at the pillow (+X)
	var lift := create_tween()
	lift.tween_method(func(k: float):
		var pos: Vector3 = from_pos.lerp(to_pos, k)
		pos.y += sin(k * PI) * 0.35
		p.global_position = pos, 0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _wait(0.55)
	_mark("onto_bed")
	await _wait(0.6)
	_release(a)
	_release(b)
	_walk(a, lane + Vector3(-3.5, 0, -0.3))
	_walk(b, bp + Vector3(-3.0, 0, 1.6))
	await _wait(0.9)


func _card(title: String, sub: String) -> void:
	_title.text = title
	_sub.text = sub
	_grey.visible = true
	Engine.time_scale = 0.3
	_title.pivot_offset = Vector2(get_viewport().get_visible_rect().size.x / 2.0, 90)
	var tw := create_tween().set_ignore_time_scale(true)
	var mat: ShaderMaterial = _grey.material
	tw.tween_method(func(v: float): mat.set_shader_parameter("amount", v), 0.0, 1.0, 0.8)
	tw.parallel().tween_property(_title, "modulate:a", 1.0, 0.5).set_delay(0.4)
	tw.parallel().tween_property(_title, "scale", Vector2.ONE, 0.5).from(Vector2(1.6, 1.6)).set_delay(0.4)
	if sub != "":
		tw.parallel().tween_property(_sub, "modulate:a", 1.0, 0.4).set_delay(1.0)


func _fade(to: float, secs: float) -> void:
	_black.visible = true
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_black, "color:a", to, secs)
	await tw.finished
	_black.visible = to > 0.0


## Generic grey title card (BUSTED etc.): `after` runs while the screen is black, then back to the game.
func screen(title: String, sub: String, after: Callable) -> void:
	busy = true
	_card(title, sub)
	await _wait(2.4)
	await _fade(1.0, 0.6)
	Engine.time_scale = 1.0
	(_grey.material as ShaderMaterial).set_shader_parameter("amount", 0.0)
	_grey.visible = false
	_title.modulate.a = 0.0
	_sub.modulate.a = 0.0
	after.call()
	await _wait(0.5)
	await _fade(0.0, 0.8)
	busy = false


# ---------------------------------------------------------------- bill
func _build_bill() -> void:
	_bill = PanelContainer.new()
	_bill.anchor_left = 0.3
	_bill.anchor_right = 0.7
	_bill.anchor_top = 0.16
	_bill.anchor_bottom = 0.84
	var bsb := UIKit.sb(Color(0.97, 0.97, 0.95, 0.97), Color(0.85, 0.08, 0.08), 4, 18)
	bsb.set_content_margin_all(26)
	_bill.add_theme_stylebox_override("panel", bsb)
	_bill.visible = false
	add_child(_bill)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_bill.add_child(v)
	var head := Label.new()
	head.text = "SHER CITY HOSPITAL  •  शेर सिटी अस्पताल\nPATIENT: SHERU SINGH"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_override("font", UIKit.bold())
	head.add_theme_font_size_override("font_size", 30)
	head.add_theme_color_override("font_color", Color(0.75, 0.06, 0.06))
	v.add_child(head)
	# items | price, prices right-aligned in their own column; a rule above TOTAL
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	var cell := func(text: String, right: bool, fs := 28, col := Color(0.1, 0.1, 0.12)) -> void:
		var l := Label.new()
		l.text = text
		l.add_theme_font_override("font", UIKit.bold() if fs > 28 else UIKit.ui())
		l.add_theme_font_size_override("font_size", fs)
		l.add_theme_color_override("font_color", col)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not right else Control.SIZE_FILL
		grid.add_child(l)
	for it in BILL:
		cell.call(it[0], false)
		cell.call("₹" + _fmt(it[1]), true)
	var rule := HSeparator.new()
	rule.add_theme_constant_override("separation", 14)
	rule.add_theme_stylebox_override("separator", UIKit.sb(Color(0.2, 0.2, 0.22), Color(0.2, 0.2, 0.22), 0, 0))
	v.add_child(rule)
	var tot := GridContainer.new()
	tot.columns = 2
	v.add_child(tot)
	grid = tot
	cell.call("TOTAL", false, 36)
	cell.call("₹" + _fmt(total()), true, 36, Color(0.75, 0.06, 0.06))
	_bill_lines = Label.new()   # the insurance note (only when cash is short)
	_bill_lines.add_theme_font_override("font", UIKit.ui())
	_bill_lines.add_theme_font_size_override("font_size", 24)
	_bill_lines.add_theme_color_override("font_color", Color(0.1, 0.35, 0.15))
	_bill_lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bill_lines.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_bill_lines)
	var pay := Button.new()
	pay.text = "PAY BILL"
	pay.custom_minimum_size = Vector2(0, 72)
	pay.add_theme_font_override("font", UIKit.bold())
	pay.add_theme_font_size_override("font_size", 38)
	pay.add_theme_color_override("font_color", Color.WHITE)
	pay.add_theme_stylebox_override("normal", UIKit.sb(Color(0.8, 0.08, 0.08), Color(0.5, 0.0, 0.0), 3, 14))
	pay.add_theme_stylebox_override("hover", UIKit.sb(Color(0.9, 0.15, 0.12), Color(0.5, 0.0, 0.0), 3, 14))
	pay.add_theme_stylebox_override("pressed", UIKit.sb(Color(0.6, 0.05, 0.05), Color(0.5, 0.0, 0.0), 3, 14))
	pay.pressed.connect(pay_bill)
	v.add_child(pay)


func total() -> int:
	var t := 0
	for it in BILL:
		t += it[1]
	return t


func _show_bill() -> void:
	_paid = false
	_bill_lines.text = "Cash short?  DUBEY INSURANCE covers it!" if fr.money < total() else ""
	fr.controls.visible = false
	_bill.visible = true


func pay_bill() -> void:
	if not _bill.visible or _paid:
		return
	var t := total()
	if fr.money >= t:
		fr.money -= t
		fr.controls.notify("BILL PAID  -₹%s" % _fmt(t), 2.5)
	else:
		Audio.voice("hosp_dubey")
		fr.controls.subtitle("DUBEY SETH", "Sheru bhai ka claim? Turant pass! Dubey Insurance, bhai ka bharosa!", 3.5)
	Audio.sfx("coin", -2.0)
	_paid = true


static func _fmt(n: int) -> String:   # Indian grouping: 1,25,000
	var s := str(n)
	if s.length() <= 3:
		return s
	var out := s.substr(s.length() - 3)
	s = s.substr(0, s.length() - 3)
	while s.length() > 2:
		out = s.substr(s.length() - 2) + "," + out
		s = s.substr(0, s.length() - 2)
	return s + "," + out
