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
	# 1 WASTED card (slow-mo)
	phase = "title"
	_card("WASTED", "")
	await _wait(2.4)
	Engine.time_scale = 1.0
	var tw := create_tween().set_ignore_time_scale(true)
	var mat: ShaderMaterial = _grey.material
	tw.tween_method(func(v: float): mat.set_shader_parameter("amount", v), 1.0, 0.0, 0.6)
	tw.parallel().tween_property(_title, "modulate:a", 0.0, 0.4)
	# 2 the ambulance comes (from in front of the camera, so you see it arrive)
	phase = "amb"
	var me: Vector3 = p.global_position
	var fwd: Vector3 = fr.rig.forward_flat()
	var side := Vector3(-fwd.z, 0, fwd.x)
	var stop := me + side * 3.2
	stop.y = _ground(stop)
	var start := stop + fwd * 45.0
	start.y = _ground(start)
	_amb = hospital.ambulance(true)
	fr.add_child(_amb)
	_amb.global_position = start
	_amb.look_at(stop, Vector3.UP)
	_siren_t = 0.0
	var drive := create_tween()
	drive.tween_property(_amb, "global_position", stop, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _wait(3.2)
	drive.kill()
	_amb.global_position = stop
	# paramedics + stretcher
	var back: Vector3 = stop + _amb.global_transform.basis.z * 3.4   # rear doors (cars face -Z)
	var medics: Array = []
	var stretcher := Node3D.new()
	fr.add_child(stretcher)
	Beast.part(stretcher, Beast.box(Vector3(0.7, 0.12, 2.0)), Color(0.75, 0.77, 0.8), Vector3(0, 0.55, 0), Vector3.ONE, Vector3.ZERO, 0.3, 0.7)
	Beast.part(stretcher, Beast.box(Vector3(0.65, 0.12, 1.9)), Color(0.96, 0.97, 1.0), Vector3(0, 0.66, 0))
	for k in 4:
		Beast.part(stretcher, Beast.box(Vector3(0.05, 0.5, 0.05)), Color(0.6, 0.62, 0.66), Vector3(-0.3 + (k % 2) * 0.6, 0.25, -0.85 + (k / 2) * 1.7))
	stretcher.global_position = Vector3(me.x, _ground(me), me.z) + side * 0.9
	for k in 2:
		var m := Beast.glb(["leopard", "jackal"][k])
		if m:
			fr.add_child(m)
			m.global_position = back + side * (k - 0.5) * 1.2
			var ap := Beast.anim(m)
			if ap:
				ap.play("walk" if ap.has_animation("walk") else "run")
			medics.append(m)
	var walk := create_tween().set_parallel(true)
	for k in medics.size():
		var to: Vector3 = stretcher.global_position + Vector3(0, 0, (k - 0.5) * 2.4)
		var d: Vector3 = to - medics[k].global_position
		medics[k].rotation.y = atan2(-d.x, -d.z)   # same facing rule as story_runner's brawl thugs
		walk.tween_property(medics[k], "global_position", to, 1.2)
	await _wait(1.4)
	if not _skip:   # load him: stretcher + Sheru + medics roll to the doors
		var ld := create_tween().set_parallel(true)
		var off: Vector3 = back - stretcher.global_position
		ld.tween_property(stretcher, "global_position", back, 1.3)
		ld.tween_property(p, "global_position", p.global_position + off, 1.3)
		for m in medics:
			ld.tween_property(m, "global_position", m.global_position + off, 1.3)
		await _wait(1.4)
	walk.kill()
	p.set_active(false)
	stretcher.queue_free()
	for m in medics:
		m.queue_free()
	Audio.sfx("block", 0.0, 0.0)   # doors slam
	await _wait(0.25)
	Audio.sfx("block", -2.0, 0.0)
	# ride along: the ambulance pulls away towards the hospital, camera follows
	if not _skip:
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
	# 3 fade → ER
	await _fade(1.0, 0.5)
	phase = "ward"
	_amb.queue_free()
	_amb = null
	_grey.visible = false
	_title.modulate.a = 0.0
	if hospital.inside == null:
		hospital.build_inside()
	p.set_active(true)
	p.set_physics_process(false)
	p.global_position = hospital.bed()
	p.reset_physics_interpolation()
	if p.model:
		p.model.rotation.y = PI / 2
	if p.anim:
		p.anim.play("ko", 0.0)
	fr.rig.target = p
	fr.rig.follow_heading = false
	fr.rig.yaw = PI / 2      # camera in the ER aisle, looking at the bed (+X)
	fr.rig.pitch = -0.35
	fr.rig.dist = 4.5
	p.health = 1.0
	await _fade(0.0, 0.7)
	await _wait(1.2)
	if p.anim:
		p.anim.play("getup", 0.15)
	var line: Array = DOC_LINES[randi() % DOC_LINES.size()]
	var clip := Audio.voice(line[0])
	if clip <= 0.0:
		Audio.speak(line[1])
	fr.controls.subtitle("DR. CHHABRA", line[1], maxf(clip, 3.5))
	fr.controls.visible = true
	await _wait(2.6)
	# 4 the bill
	phase = "bill"
	_show_bill()
	while not _paid:
		await get_tree().process_frame
	_bill.visible = false
	# 5 walk out
	fr.rig.dist = 6.0
	p.global_position = hospital.bed() + Vector3(-1.6, 0.3, 0)   # stand beside the bed, in the aisle
	p.reset_physics_interpolation()
	p.set_physics_process(true)
	if p.anim:
		p.anim.play("idle", 0.2)
	fr.controls.show_mission("FREE ROAM", "SHER CITY HOSPITAL", fr._next_hint())
	fr.controls.banner("SHER CITY HOSPITAL", "Get well soon, Sheru  •  Reception sells FIRST AID", 3.2, 2)
	fr.street.knocked_out.emit()   # turf.gd: a gang war in progress is lost
	phase = ""
	busy = false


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
	_bill_lines = Label.new()
	_bill_lines.add_theme_font_override("font", UIKit.ui())
	_bill_lines.add_theme_font_size_override("font_size", 28)
	_bill_lines.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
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
	var txt := ""
	for it in BILL:
		txt += "%s\n      ₹%s\n" % [it[0], _fmt(it[1])]
	txt += "\nTOTAL   ₹%s" % _fmt(total())
	if fr.money < total():
		txt += "\n\nCash short?  DUBEY INSURANCE covers it!"
	_bill_lines.text = txt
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
