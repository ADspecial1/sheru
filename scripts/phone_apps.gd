extends Node
## G7: three SHER PHONE apps on page 2 (appended after sena.apps(); taps routed through guns.gd as "gun_app_*").
##   SHERGRAM: frame a shot (viewfinder), POST → fans for what is in frame (your cars, Zara, Singh Niwas, a gang
##             fight, Sheru himself). Fans saved in Game.social, shown on the profile card.
##   AUTO:     call an auto-rickshaw → it pulls up, Sheru rides (skippable fade ride) to the map waypoint, pays fare.
##   BANK:     balance, income per minute, businesses, and a graph of the balance over the session.

const CarScript := preload("res://scripts/car.gd")
const LifeScript := preload("res://scripts/life.gd")
const POST_CD := 15.0
const FARE_PER_KM := 300

var fr
var ui: Control          # viewfinder / bank / ride overlay (one Control, drawn by mode)
var mode := ""           # "" / cam / bank / ride
var _post_cd := 0.0
var _sample_t := 0.0
var _auto: Node3D
var _phase := ""          # pull / ride / out / leave
var _path: Array = []     # points the auto drives through
var _ride_t := 0.0
var _fare := 0.0
var _model_xf := Transform3D()
var _skip := false
const AUTO_SPEED := 11.0   # m/s; ×2.5 time after the first 4 s of the ride
const FARE_PER_M := 0.3    # ₹ per metre (₹300 / km)


func setup(freeroam) -> Node:
	fr = freeroam
	return self


func _ready() -> void:
	if not Game.social.has("fans"):
		Game.social["fans"] = 0
		Game.social["bank"] = []
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	ui = Overlay.new()
	ui.apps = self
	layer.add_child(ui)
	if "--demo=phone" in Game.args():
		get_tree().create_timer(2.0).timeout.connect(_demo)


func apps() -> Array:
	var wp: bool = fr.controls.has_wp
	return [["gun_app_gram", "", "SHERGRAM", "%s FANS" % _short(int(Game.social["fans"])), _post_cd <= 0.0 and not fr.driving],
		["gun_app_auto", "", "AUTO", "TO WAYPOINT" if wp else "SET A WAYPOINT", wp and not fr.driving and _auto == null],
		["gun_app_bank", "", "BANK", "₹" + LifeScript._fmt(int(fr.money)), true]]


func tap(id: String) -> void:
	fr.controls.phone_open = false
	fr.controls.phone_page = 0
	match id:
		"gram": _open("cam")
		"auto": call_auto()
		"bank": _open("bank")


func _open(m: String) -> void:
	mode = m
	fr.controls.visible = m != "cam"   # clean frame for the photo
	ui.visible = true
	ui.queue_redraw()


func close() -> void:
	mode = ""
	fr.controls.visible = true
	ui.visible = false


func _process(delta: float) -> void:
	_post_cd = maxf(0.0, _post_cd - delta)
	fr.controls.fans = int(Game.social["fans"])
	if fr.controls.phone_open:
		fr.controls.phone_apps = fr.controls.phone_apps + apps()   # freeroam just set sena.apps() this frame
	_sample_t -= delta
	if _sample_t <= 0.0:   # BANK graph: one balance sample every 20 s, last 60 kept
		_sample_t = 20.0
		var b: Array = Game.social["bank"]
		b.append(int(fr.money))
		if b.size() > 60:
			b.pop_front()
	if mode == "ride":
		fr.controls.near_car = false   # no CAR pill for the auto beside us
		_ride_tick(delta)


# ---------------------------------------------------------------- SherGram

## What the camera sees right now → fans earned + a caption.
func score_shot() -> Array:
	var cam := get_viewport().get_camera_3d()
	var pts := 50
	var seen := []
	var in_view := func(p: Vector3, far: float) -> bool:
		return cam and not cam.is_position_behind(p) and cam.global_position.distance_to(p) < far \
			and Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).has_point(cam.unproject_position(p))
	if in_view.call(fr.player.global_position + Vector3.UP, 30.0):
		pts += 150
		seen.append("SHERU")
	for c in fr.cars:
		if c.get("ai") != true and c.kind in Game.garage + ["limo", "supercar", "suv", "redsport", "heli", "jet"] and in_view.call(c.global_position, 45.0):
			pts += 400
			seen.append(c.spec.get("name", "CAR") if c.spec.get("name", "") != "" else "CAR")
			break
	if fr.zara and fr.zara.get("node") and in_view.call(fr.zara.node.global_position + Vector3.UP, 30.0):
		pts += 800
		seen.append("ZARA")
	if in_view.call(Vector3(0, 12, -20), 220.0):   # Singh Niwas
		pts += 300
		seen.append("SINGH NIWAS")
	for g in fr.street.gangs:
		if g["hostile"] and g["members"].any(func(m): return m["state"] != "down" and in_view.call(m["node"].global_position + Vector3.UP, 40.0)):
			pts += 1000
			seen.append("GANG FIGHT")
			break
	return [pts, seen]


func post() -> void:
	var r := score_shot()
	var fans: int = int(r[0] * randf_range(0.8, 1.3))
	Game.social["fans"] = int(Game.social["fans"]) + fans
	Game.save_game()
	_post_cd = POST_CD
	close()
	fr.controls.banner("SHERGRAM  +%s FANS" % _short(fans), " • ".join(r[1]) if not r[1].is_empty() else "Nice view!", 3.0)
	Audio.sfx("coin", -4.0)
	Cloud.track("gram_post")


# ---------------------------------------------------------------- Auto ride

func call_auto() -> void:
	if not fr.controls.has_wp:
		fr.controls.notify("SET A WAYPOINT ON THE MAP FIRST", 2.0)
		return
	var me: Vector3 = fr.player.global_position
	var yaw: float = fr.player.model.rotation.y
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var side := fwd.cross(Vector3.UP)
	var a := CharacterBody3D.new()
	a.set_script(CarScript)
	a.kind = "auto"
	fr.add_child(a)
	a.global_position = me - fwd * 22.0 + side * 2.5 + Vector3(0, 0.6, 0)   # comes up from behind Sheru
	a.reset_physics_interpolation()
	fr.rig.exclude(a)
	_auto = a
	a.add_child(CarScript.driver("auto"))   # BHAIYA
	_path = [me + side * 2.5]
	_phase = "pull"
	_fare = 0.0
	_ride_t = 0.0
	_skip = false
	mode = "ride"
	ui.visible = true
	Audio.sfx("horn", -4.0)


## Drive the auto along _path (steer to the next point, brake for cars ahead). Returns true at the last point.
func _drive(delta: float, speed: float) -> bool:
	if _path.is_empty():
		return true
	var p: Vector3 = _auto.global_position
	var to: Vector3 = _path[0] - p
	to.y = 0.0
	if to.length() < 1.5:
		_path.pop_front()
		return _path.is_empty()
	var dir := to.normalized()
	for c in get_tree().get_nodes_in_group("cars"):   # traffic braking
		if c != _auto and c is Node3D:
			var d: Vector3 = (c as Node3D).global_position - p
			d.y = 0.0
			if d.length() < 7.0 and d.normalized().dot(dir) > 0.8:
				return false
	var step := minf(speed * delta, to.length())
	p += dir * step
	p.y = (fr.terrain.lift(p.x, p.z) if fr.terrain else 0.0) + 0.6
	_auto.global_position = p
	_auto.rotation.y = lerp_angle(_auto.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * 6.0))
	if _phase == "ride":
		_fare += step * FARE_PER_M
	return false


func _ride_tick(delta: float) -> void:
	if not is_instance_valid(_auto):
		_end_ride()
		return
	_ride_t += delta
	match _phase:
		"pull":
			if _drive(delta, AUTO_SPEED * 0.8):
				_board()
		"ride":
			if _ride_t > 4.0 and Engine.time_scale < 2.0:
				Engine.time_scale = 2.5   # the long middle of the ride plays fast
			if _skip:   # tap to skip: fade, jump to the end of the route
				_auto.global_position = _path[-1] + Vector3(0, 0.6, 0) if not _path.is_empty() else _auto.global_position
				_path.clear()
			if _drive(delta, AUTO_SPEED) and _path.is_empty():
				_step_out()
		"leave":
			_drive(delta, AUTO_SPEED)
			if _ride_t > 6.0:
				_auto.queue_free()
				_end_ride()
	ui.queue_redraw()


func _board() -> void:
	var m: Node3D = fr.player.model
	_model_xf = m.transform
	fr.player.set_active(false)
	m.reparent(_auto, false)   # Sheru rides in the back seat
	m.transform = Transform3D(Basis(), Vector3(0, 0.15, 0.55))
	var ap := Beast.anim(m)
	if ap and ap.has_animation("sit"):
		ap.play("sit")
	fr.rig.target = _auto
	fr.rig.dist = 7.5
	fr.rig.height = 2.4
	fr.rig.follow_heading = true
	_path = fr.controls._route().slice(1)
	_phase = "ride"
	_ride_t = 0.0
	_say("BHAIYA: Pakad ke baithna, sahab!")
	Audio.sfx("engine_rattle", -6.0)


func _step_out() -> void:
	Engine.time_scale = 1.0
	var m: Node3D = fr.player.model
	var side: Vector3 = -_auto.global_transform.basis.x
	fr.player.global_position = _auto.global_position + side * 1.8 + Vector3(0, 0.6, 0)
	fr.player.reset_physics_interpolation()
	m.reparent(fr.player, false)
	m.transform = _model_xf
	fr.player.set_active(true)
	fr.rig.target = fr.player
	fr.rig.dist = 6.0
	fr.rig.height = 1.7
	fr.rig.follow_heading = false
	fr.money -= int(_fare)
	fr.controls.has_wp = false
	fr.controls.banner("PAHUNCH GAYE!", "AUTO FARE  ₹%d" % int(_fare), 2.5)
	_say("BHAIYA: Aa gaye, sahab! Phir milenge.")
	var fwd: Vector3 = -_auto.global_transform.basis.z
	_path = [_auto.global_position + fwd * 80.0]   # drives off down the street
	_phase = "leave"
	_ride_t = 0.0


func _end_ride() -> void:
	Engine.time_scale = 1.0
	_auto = null
	_phase = ""
	close()


func _say(t: String) -> void:
	if not is_instance_valid(_auto):
		return
	var l := Label3D.new()
	l.text = t
	l.font_size = 72
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	_auto.add_child(l)
	l.position = Vector3(0, 2.6, 0)
	get_tree().create_timer(2.5, true, false, true).timeout.connect(l.queue_free)


static func _short(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (n / 1000000.0)
	if n >= 1000:
		return "%.1fK" % (n / 1000.0)
	return str(n)


## Test: `-- --screen=freeroam --demo=phone --rich`: SherGram post (car + palace), BANK, auto ride to a waypoint.
func _demo() -> void:
	var wait := func(s: float) -> void: await get_tree().create_timer(s).timeout
	fr.controls.phone_open = true
	await wait.call(0.5)
	fr.controls.phone_page = 1
	await wait.call(1.0)
	print("[phone] apps on page 2: ", fr.controls.phone_apps.slice(5).map(func(a): return a[0]))
	fr.controls.phone_open = false
	var limo = fr.cars[0]
	fr.player.global_position = limo.global_position + Vector3(4, 1, 4)
	await wait.call(1.0)
	var before: int = Game.social["fans"]
	tap("gram")
	await wait.call(1.5)
	print("[phone] shot sees: ", score_shot())
	post()
	print("[phone] fans %d -> %d" % [before, Game.social["fans"]])
	await wait.call(2.0)
	tap("bank")
	await wait.call(2.5)
	close()
	fr.controls.waypoint = fr.player.global_position + Vector3(300, 0, 0)
	fr.controls.has_wp = true
	var cash: int = fr.money
	var start: Vector3 = fr.player.global_position
	tap("auto")
	var t := 0.0
	while _phase != "" and t < 40.0:
		await get_tree().process_frame
		t += get_process_delta_time() / maxf(Engine.time_scale, 1.0)
		if _phase == "ride" and int(t * 10) % 20 == 0:
			print("[phone] riding: auto at %s, model in auto=%s, meter ₹%d, x%.1f" % [_auto.global_position, fr.player.model.get_parent() == _auto, int(_fare), Engine.time_scale])
	print("[phone] auto: %.0f m from start, paid %d, on foot=%s, time_scale=%.1f" % [fr.player.global_position.distance_to(start), cash - int(fr.money), fr.player.visible, Engine.time_scale])


class Overlay extends Control:
	var apps

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _btns() -> Dictionary:
		var s := get_viewport_rect().size
		match apps.mode:
			"cam":
				return {"snap": [Vector2(s.x - 120, s.y / 2), 64.0, "POST"], "x": [Vector2(s.x - 70, 70), 32.0, "X"]}
			"bank":
				return {"x": [Vector2(s.x / 2 + 330, s.y / 2 - 210), 30.0, "X"]}
		return {}

	func _input(e: InputEvent) -> void:
		if not visible or apps.mode == "":
			return
		if apps.mode == "ride":
			if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed and apps._phase == "ride":
				apps._skip = true
				get_viewport().set_input_as_handled()
			return
		if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
			for id in _btns():
				var b: Array = _btns()[id]
				if e.position.distance_to(b[0]) < b[1] + 10:
					if id == "snap":
						apps.post()
					else:
						apps.close()
					break   # the mode (and its buttons) may be gone now
			get_viewport().set_input_as_handled()

	func _process(_d: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		var s := get_viewport_rect().size
		match apps.mode:
			"cam": _draw_cam(s)
			"bank": _draw_bank(s)
			"ride": _draw_ride(s)
		for id in _btns():
			var b: Array = _btns()[id]
			draw_circle(b[0], b[1], UIKit.RED if id == "x" else UIKit.GOLD)
			UIKit.text(self, UIKit.bold(), b[0] + Vector2(-b[1], b[1] * 0.3), b[2], int(b[1] * 0.6), Color.WHITE if id == "x" else UIKit.INK, HORIZONTAL_ALIGNMENT_CENTER, b[1] * 2)

	func _draw_cam(s: Vector2) -> void:
		var m := 40.0
		for c in [Vector2(m, m), Vector2(s.x - m, m), Vector2(m, s.y - m), Vector2(s.x - m, s.y - m)]:   # frame corners
			var dx := 50.0 * (1 if c.x < s.x / 2 else -1)
			var dy := 50.0 * (1 if c.y < s.y / 2 else -1)
			draw_line(c, c + Vector2(dx, 0), Color.WHITE, 4.0)
			draw_line(c, c + Vector2(0, dy), Color.WHITE, 4.0)
		draw_arc(s / 2, 26, 0, TAU, 32, Color(1, 1, 1, 0.7), 2.0)
		UIKit.text(self, UIKit.bold(), Vector2(0, 70), "SHERGRAM  •  frame your shot", 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		var r: Array = apps.score_shot()
		UIKit.text(self, UIKit.ui(), Vector2(0, s.y - 60), ("IN FRAME: " + " • ".join(r[1])) if not r[1].is_empty() else "Nothing special in frame", 24, UIKit.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, s.x)

	func _draw_bank(s: Vector2) -> void:
		var r := Rect2(s / 2 - Vector2(360, 240), Vector2(720, 480))
		UIKit.panel(self, r, 24, UIKit.GOLD, Color(UIKit.NIGHT, 0.97), 3)
		UIKit.text(self, UIKit.bold(), r.position + Vector2(30, 56), "SHER BANK", 40, UIKit.GOLD_LIGHT)
		UIKit.text(self, UIKit.bold(), r.position + Vector2(30, 116), "₹ " + LifeScript._fmt(int(apps.fr.money)), 52, Color.WHITE)
		UIKit.text(self, UIKit.ui(), r.position + Vector2(30, 150), "BUSINESS INCOME  ₹%s / MIN  •  %d BUSINESSES" % [LifeScript._fmt(apps.fr.life.income_per_min()), Game.business.size()], 22, Color(0.5, 1, 0.6))
		var g := Rect2(r.position + Vector2(30, 180), Vector2(660, 260))
		draw_rect(g, Color(1, 1, 1, 0.05))
		var b: Array = Game.social["bank"] + [int(apps.fr.money)]
		var lo: float = b.min()
		var hi: float = maxf(b.max(), lo + 1.0)
		var pts := PackedVector2Array()
		for i in b.size():
			pts.append(g.position + Vector2(g.size.x * i / maxf(1.0, b.size() - 1), g.size.y * (1.0 - (b[i] - lo) / (hi - lo)) * 0.9 + g.size.y * 0.05))
		if pts.size() >= 2:
			draw_polyline(pts, UIKit.GOLD, 4.0, true)
		UIKit.text(self, UIKit.ui(), g.position + Vector2(8, g.size.y - 8), "BALANCE, LAST %d MIN" % ceili(b.size() / 3.0), 18, Color(1, 1, 1, 0.5))

	func _draw_ride(s: Vector2) -> void:
		if apps._phase not in ["pull", "ride"]:
			return
		var r := Rect2(24, 268, 240, 92)   # left column, under the money pill: free of every button
		UIKit.panel(self, r, 14, UIKit.GOLD, Color(UIKit.NIGHT, 0.9), 2)
		UIKit.text(self, UIKit.ui(), r.position + Vector2(16, 30), "AUTO METER", 20, Color(1, 1, 1, 0.6))
		UIKit.text(self, UIKit.bold(), r.position + Vector2(16, 76), "₹ %d" % int(apps._fare), 42, UIKit.GOLD_LIGHT)
		if apps._phase == "ride":
			UIKit.text(self, UIKit.ui(), Vector2(0, s.y - 40), "TAP TO SKIP", 22, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, s.x)
