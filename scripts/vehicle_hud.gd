extends Control
## G14: per-vehicle HUD + touch controls (GTA-mobile style). Shown while driving; hud.gd hides its joystick,
## speedo and drive buttons when `controls.vhud` is true.
##   CAR : left ◀ ▶ steer (or a joystick: Game.settings.steer = "stick"); right GAS, BRAKE (hold when stopped
##         = REVERSE, reverse lights + beeper), NITRO (gauge), DRIFT, HORN, EXIT, CAM; centre speedo + gear.
##   HELI: left move pad; right UP / DOWN (hold), ◀ ▶ yaw; altimeter, vertical speed, rotor RPM, LANDING ZONE.
##   JET : left pitch/roll stick; right THROTTLE lever (drag), BRAKE, GEAR, FLAPS, AIRBRAKE; airspeed, altitude,
##         VSI, artificial horizon, throttle %, flaps/gear, STALL warning, runway guide on approach.
## Input goes through what each vehicle already reads (controls.move / controls.held, plane.throttle), plus
## plane.set_controls(dict) when plane.gd has it. Multitouch: every finger is tracked by its touch index.

const GOLD := UIKit.GOLD
const INK := UIKit.INK
const BG := Color(0.035, 0.06, 0.133, 0.66)
const RED := UIKit.RED
const CAM_STEPS := [1.0, 1.7, 0.6]
const FAKE := -7   # touch index we park in controls.held so hud.gd never erases our holds

var fr
var kind := ""            # "" / car / heli / jet
var veh                   # the vehicle being driven
var _touch := {}          # touch index -> control id
var _stick := Vector2.ZERO
var _stick_c := Vector2.ZERO
var _lever := 0.0         # jet throttle lever 0..1
var _gear = null          # jet: null auto / true down / false up
var _flaps := 0
var _airbrake := false
var _cam := 0
var _base_dist := 9.0
var _beep_t := 0.0
var _t := 0.0


func setup(freeroam) -> Control:
	fr = freeroam
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(preload("res://scripts/car_fx.gd").new().setup(freeroam))   # G18 nitro flames + electric cars
	if "--demo=vhud" in Game.args():
		ready.connect(func(): get_tree().create_timer(2.0).timeout.connect(_demo))   # setup runs before add_child
	return self


func _stick_mode() -> bool:
	return kind != "car" or Game.settings.get("steer", "buttons") == "stick"


func pressed(id: String) -> bool:
	return _touch.values().has(id)


# ---------------------------------------------------------------- layout (computed, 720p-safe, no overlaps)

## id -> [centre, radius, label]. Every radius ≥ 36 (72 px buttons at 720p).
func _layout() -> Dictionary:
	var s := get_viewport_rect().size
	var b := {}
	match kind:
		"car":
			if not _stick_mode():
				b["left"] = [Vector2(110, s.y - 130), 78.0, ""]
				b["right"] = [Vector2(290, s.y - 130), 78.0, ""]
			b["steer_mode"] = [Vector2(335, s.y - 268), 36.0, "STICK" if not _stick_mode() else "BUTTONS"]
			b["gas"] = [Vector2(s.x - 115, s.y - 125), 86.0, "GAS"]
			b["brake"] = [Vector2(s.x - 295, s.y - 90), 70.0, "BRAKE"]
			b["nitro"] = [Vector2(s.x - 95, s.y - 300), 60.0, "NITRO"]
			b["drift"] = [Vector2(s.x - 235, s.y - 235), 50.0, "DRIFT"]
			b["horn"] = [Vector2(s.x - 420, s.y - 60), 40.0, "HORN"]
			b["exit"] = [Vector2(s.x - 420, s.y - 155), 40.0, "EXIT"]
			b["cam"] = [Vector2(s.x - 350, s.y - 225), 36.0, "CAM"]
		"heli":
			b["up"] = [Vector2(s.x - 110, s.y - 270), 70.0, "UP"]
			b["down"] = [Vector2(s.x - 110, s.y - 100), 70.0, "DOWN"]
			b["yaw_l"] = [Vector2(s.x - 400, s.y - 90), 58.0, ""]
			b["yaw_r"] = [Vector2(s.x - 265, s.y - 90), 58.0, ""]
			b["exit"] = [Vector2(s.x - 250, s.y - 215), 40.0, "EXIT"]
			b["cam"] = [Vector2(s.x - 360, s.y - 205), 36.0, "CAM"]
		"jet":
			b["brake"] = [Vector2(s.x - 220, s.y - 75), 50.0, "BRAKE"]
			b["gear"] = [Vector2(s.x - 220, s.y - 190), 42.0, "GEAR"]
			b["flaps"] = [Vector2(s.x - 325, s.y - 190), 42.0, "FLAPS"]
			b["airbrake"] = [Vector2(s.x - 325, s.y - 75), 42.0, "A-BRAKE"]
			b["exit"] = [Vector2(s.x - 420, s.y - 75), 38.0, "EXIT"]
			b["cam"] = [Vector2(s.x - 420, s.y - 170), 36.0, "CAM"]
	return b


func _lever_rect() -> Rect2:
	var s := get_viewport_rect().size
	return Rect2(s.x - 130, s.y - 330, 90, 280)


func _stick_zone() -> Rect2:
	var s := get_viewport_rect().size
	return Rect2(0, s.y * 0.35, s.x * 0.36, s.y * 0.65)


func _stick_home() -> Vector2:
	return Vector2(200, get_viewport_rect().size.y - 175)


func _hit(p: Vector2) -> String:
	var b := _layout()
	for id in b:
		if p.distance_to(b[id][0]) < b[id][1] + 10.0:
			return id
	if kind == "jet" and _lever_rect().grow(16).has_point(p):
		return "lever"
	if _stick_mode() and _stick_zone().has_point(p) and fr.controls._hit_button(p) == "":   # hud pills win
		return "stick"
	return ""


# ---------------------------------------------------------------- input

func _active() -> bool:
	return kind != "" and visible and not fr.controls.paused and not fr.controls.big_map and not fr.controls.phone_open


## Phone, map or pause opened (or the app lost focus) with a thumb on a button: its release never arrives here, so the
## button stayed pressed for good ("the car steers right by itself").
func _let_go() -> void:
	_touch.clear()
	_stick = Vector2.ZERO


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_let_go()
		queue_redraw()   # _process stops while paused: without this the buttons stay drawn over the pause menu


func _input(event: InputEvent) -> void:
	if not _active():
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			var id := _hit(t.position)
			if id == "":
				return
			_touch[t.index] = id
			_press(id, t.position)
			get_viewport().set_input_as_handled()
		elif _touch.has(t.index):
			var id: String = _touch[t.index]
			_touch.erase(t.index)
			if id == "stick":
				_stick = Vector2.ZERO
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if not _touch.has(d.index):
			return
		var id: String = _touch[d.index]
		match id:
			"stick":
				_stick = ((d.position - _stick_c) / 110.0).limit_length(1.0)
			"lever":
				_set_lever(d.position)
			"left", "right":   # slide between the steer buttons without lifting the thumb
				var h := _hit(d.position)
				if h in ["left", "right"]:
					_touch[d.index] = h
		get_viewport().set_input_as_handled()


func _press(id: String, p: Vector2) -> void:
	match id:
		"stick":
			_stick_c = p
			_stick = Vector2.ZERO
		"lever":
			_set_lever(p)
		"horn":
			Audio.sfx("horn", 0.0, 0.03)
		"exit":
			fr._on_button("exit")
		"cam":
			_cam = (_cam + 1) % CAM_STEPS.size()
			fr.rig.dist = _base_dist * CAM_STEPS[_cam]
		"steer_mode":
			Game.settings["steer"] = "buttons" if _stick_mode() else "stick"
			Game.save_game()
		"gear":
			_gear = true if _gear == null else (false if _gear == true else null)   # AUTO → DOWN → UP → AUTO
		"flaps":
			_flaps = (_flaps + 1) % 3
		"airbrake":
			_airbrake = not _airbrake
	if id not in ["stick", "lever"]:
		Audio.sfx("click", -14.0, 0.0)


func _set_lever(p: Vector2) -> void:
	var r := _lever_rect()
	_lever = clampf(1.0 - (p.y - r.position.y) / r.size.y, 0.0, 1.0)


# ---------------------------------------------------------------- drive the vehicle

var _bot: bool = "--auto" in Game.args() or "--demo" in " ".join(Game.args())


func _process(delta: float) -> void:
	_t += delta
	var k := ""
	if fr.driving and fr.car and fr.car.active and not fr.player.visible:   # on foot by any path (exit, wreck eject, arrest) = hidden
		k = {"heli": "heli", "jet": "jet"}.get(fr.car.kind, "car")
	if k != kind or veh != (fr.car if k != "" else null):   # on foot veh is null: without this it "switched" every frame and zeroed the joystick
		_switch(k)
	if kind == "":
		return
	if not _active():
		_let_go()
	var c = fr.controls
	if _bot and _touch.is_empty() and _stick == Vector2.ZERO:   # a self-test is driving: untouched buttons must not overrule it
		queue_redraw()
		return
	match kind:
		"car":
			var steer := _stick.x if _stick_mode() else float(pressed("right")) - float(pressed("left"))
			c.move = Vector2(steer, 1.0 if pressed("brake") else (-1.0 if pressed("gas") else 0.0))
			_hold("nitro", pressed("nitro"))
			_hold("drift", pressed("drift"))
			var rev: bool = veh.get("speed") != null and veh.speed < -0.5
			_rev_lights(rev)
			_beep_t -= delta
			if rev and _beep_t <= 0.0:
				_beep_t = 0.6
				Audio.sfx("beep", -8.0, 0.0)
		"heli":
			c.move = Vector2(clampf(_stick.x + float(pressed("yaw_r")) - float(pressed("yaw_l")), -1.0, 1.0), _stick.y)
			_hold("nitro", pressed("up"))
			_hold("drift", pressed("down"))
		"jet":
			if veh.has_method("set_controls"):
				c.move = Vector2.ZERO
				_hold("nitro", false)
				_hold("drift", false)
				veh.set_controls({"pitch": _stick.y, "roll": _stick.x, "throttle": _lever, "brake": pressed("brake"),
					"gear": _gear, "flaps": _flaps, "airbrake": _airbrake})
			else:   # until plane.gd has set_controls: the same inputs the joystick gave
				c.move = Vector2(_stick.x, 1.0 if pressed("brake") else 0.0)
				_hold("nitro", _stick.y > 0.35)
				_hold("drift", _stick.y < -0.35)
				veh.throttle = _lever
	queue_redraw()


func _hold(id: String, on: bool) -> void:
	if on:
		fr.controls.held[id] = FAKE
	elif is_same(fr.controls.held.get(id, null), FAKE):   # may hold a bool
		fr.controls.held.erase(id)


func _switch(k: String) -> void:
	queue_redraw()   # also when hiding: otherwise the last drawn buttons stay on screen
	_rev_lights(false)
	for id in ["nitro", "drift"]:
		_hold(id, false)
	_touch.clear()
	_stick = Vector2.ZERO
	kind = k
	veh = fr.car if k != "" else null
	fr.controls.vhud = k != ""
	if k == "":
		fr.controls.move = Vector2.ZERO
		return
	_cam = 0
	_base_dist = fr.rig.dist
	if k == "jet":
		_lever = float(veh.throttle)
		_gear = null
		_flaps = 0
		_airbrake = false


## Two white lamps at the back of the car while reversing (our own child nodes; car.gd untouched).
func _rev_lights(on: bool) -> void:
	if veh == null or not is_instance_valid(veh) or kind != "car":
		return
	var lamps: Node3D = veh.get_node_or_null("RevLights")
	if lamps == null:
		if not on:
			return
		lamps = Node3D.new()
		lamps.name = "RevLights"
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color.WHITE
		mat.emission_enabled = true
		mat.emission = Color(1, 0.98, 0.9)
		mat.emission_energy_multiplier = 4.0
		var spec: Dictionary = veh.spec
		for side in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			mi.mesh = Beast.box(Vector3(0.3, 0.14, 0.05))
			mi.material_override = mat
			mi.position = Vector3(side * float(spec.get("wid", 2.0)) * 0.32, 0.75, float(spec.get("len", 4.5)) / 2.0 + 0.03)
			lamps.add_child(mi)
		var glow := OmniLight3D.new()
		glow.light_color = Color(1, 0.97, 0.9)
		glow.light_energy = 1.2
		glow.omni_range = 5.0
		glow.position = Vector3(0, 0.8, float(spec.get("len", 4.5)) / 2.0 + 1.2)
		lamps.add_child(glow)
		veh.add_child(lamps)
	lamps.visible = on


# ---------------------------------------------------------------- draw

func _draw() -> void:
	if not _active():
		return
	var b := _layout()
	for id in b:
		_button(id, b[id][0], b[id][1], b[id][2])
	if _stick_mode():
		_draw_stick()
	match kind:
		"car": _draw_car()
		"heli": _draw_heli()
		"jet": _draw_jet()


func _button(id: String, c: Vector2, r: float, label: String) -> void:
	var on := pressed(id) or (id == "airbrake" and _airbrake)
	draw_circle(c + Vector2(0, 4), r + 4, Color(0, 0, 0, 0.3))
	draw_circle(c, r, GOLD if on else BG)
	draw_arc(c, r, 0, TAU, 48, Color(UIKit.CYAN, 0.8), 3.0, true)
	var col := INK if on else Color.WHITE
	match id:
		"left", "yaw_l":
			_tri(c, r * 0.42, -1, col)
		"right", "yaw_r":
			_tri(c, r * 0.42, 1, col)
		_:
			var txt := label
			if id == "gear":
				txt = "GEAR\n" + ("AUTO" if _gear == null else ("DOWN" if _gear else "UP"))
			elif id == "flaps":
				txt = "FLAPS\n%d" % _flaps
			var lines := txt.split("\n")
			var fs := int(clampf(r * 0.42, 18.0, 34.0))
			for i in lines.size():
				var y := c.y + fs * 0.35 + (i - (lines.size() - 1) / 2.0) * fs * 0.95
				UIKit.text(self, UIKit.bold(), Vector2(c.x - r, y), lines[i], fs, col, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0)
	if id == "nitro" and veh and "nitro" in veh:   # gauge ring
		draw_arc(c, r + 9, -PI / 2, -PI / 2 + TAU * clampf(float(veh.nitro), 0.0, 1.0), 48, Color(0.3, 0.85, 1.0), 6.0, true)


func _tri(c: Vector2, r: float, dir: int, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(dir * r, 0), c + Vector2(-dir * r * 0.6, -r * 0.9), c + Vector2(-dir * r * 0.6, r * 0.9)]), col)


func _draw_stick() -> void:
	var held := pressed("stick")
	var c := _stick_c if held else _stick_home()
	draw_circle(c, 110, Color(0, 0, 0, 0.25))
	draw_arc(c, 110, 0, TAU, 48, Color(UIKit.CYAN, 0.7), 3.0, true)
	draw_circle(c + _stick * 110.0, 46, UIKit.CYAN if held else Color(UIKit.CYAN, 0.75))
	var hint: String = {"car": "STEER", "heli": "MOVE", "jet": "PITCH / ROLL"}[kind]
	UIKit.text(self, UIKit.bold(), c + Vector2(-110, -124), hint, 22, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, 220)


func _panel(r: Rect2) -> void:
	UIKit.panel(self, r, 14, UIKit.GOLD_DARK, Color(UIKit.NIGHT, 0.72), 2)


func _draw_car() -> void:
	var s := get_viewport_rect().size
	if veh.get("boosting") == true:   # nitro speed streaks at the screen edges (soft, no flashing)
		var seed_i := int(_t * 12.0)
		for i in 16:
			var h := hash(seed_i * 31 + i)
			var y := float(h % 1000) / 1000.0 * s.y
			var left := i % 2 == 0
			var ln := 90.0 + float((h / 1000) % 160)
			var x0 := 0.0 if left else s.x
			var x1 := x0 + (ln if left else -ln)
			draw_line(Vector2(x0, y), Vector2(x1, y + (y - s.y / 2.0) * 0.08), Color(1, 1, 1, 0.16), 3.0)
	var c := Vector2(s.x / 2.0, s.y - 104)
	var r := 78.0
	var kmh: float = absf(float(veh.speed)) * 3.6
	var top: float = (veh.drive_top() if veh.has_method("drive_top") else float(veh.spec.get("speed", 60.0))) * 3.6 * 1.45
	draw_circle(c + Vector2(0, 4), r + 12, Color(0, 0, 0, 0.35))
	draw_circle(c, r + 8, Color(UIKit.NIGHT, 0.8))
	var a0 := deg_to_rad(135.0)
	var sweep := deg_to_rad(270.0)
	draw_arc(c, r, a0, a0 + sweep, 48, Color(1, 1, 1, 0.15), 10.0, true)
	var boost: bool = veh.get("boosting") == true
	draw_arc(c, r, a0, a0 + sweep * clampf(kmh / top, 0.0, 1.0), 48, Color(0.3, 0.85, 1.0) if boost else GOLD, 10.0, true)
	UIKit.text(self, UIKit.bold(), c + Vector2(-r, 14), "%d" % int(kmh), 52, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r * 2)
	UIKit.text(self, UIKit.ui(), c + Vector2(-r, 40), "KM/H", 18, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, r * 2)
	var gear := "N"
	if float(veh.speed) < -0.5:
		gear = "R"
	elif float(veh.speed) > 0.5:
		gear = str(clampi(1 + int(kmh / top * 6.0), 1, 6))
	draw_circle(c + Vector2(0, -r + 4), 22, RED if gear == "R" else GOLD)
	UIKit.text(self, UIKit.bold(), c + Vector2(-22, -r + 15), gear, 30, Color.WHITE if gear == "R" else INK, HORIZONTAL_ALIGNMENT_CENTER, 44)
	if gear == "R":
		UIKit.text(self, UIKit.bold(), c + Vector2(-140, -r - 34), "REVERSE", 28, RED, HORIZONTAL_ALIGNMENT_CENTER, 280)


func _draw_heli() -> void:
	var s := get_viewport_rect().size
	var r := Rect2(s.x / 2.0 - 160, s.y - 150, 320, 132)
	_panel(r)
	var alt: float = veh.global_position.y
	var vs: float = veh.velocity.y
	var rpm: float = clampf(float(veh.rpm), 0.0, 1.0)
	UIKit.text(self, UIKit.ui(), r.position + Vector2(18, 30), "ALT", 20, Color(1, 1, 1, 0.6))
	UIKit.text(self, UIKit.bold(), r.position + Vector2(18, 74), "%d m" % int(alt), 44, Color.WHITE)
	UIKit.text(self, UIKit.ui(), r.position + Vector2(170, 30), "V/S", 20, Color(1, 1, 1, 0.6))
	var vcol := Color(0.5, 1, 0.6) if vs > 0.3 else (Color(1, 0.6, 0.3) if vs < -0.3 else Color.WHITE)
	UIKit.text(self, UIKit.bold(), r.position + Vector2(170, 74), "%+.1f" % vs, 40, vcol)
	_tri(r.position + Vector2(292, 58), 12, 1, vcol) if absf(vs) < 0.3 else draw_colored_polygon(PackedVector2Array(
		[r.position + Vector2(292, 46 if vs > 0 else 70), r.position + Vector2(280, 58 if vs > 0 else 58), r.position + Vector2(304, 58)]), vcol)
	UIKit.text(self, UIKit.ui(), r.position + Vector2(18, 104), "ROTOR", 18, Color(1, 1, 1, 0.6))
	var bar := Rect2(r.position + Vector2(84, 92), Vector2(150, 14))
	draw_rect(bar, Color(1, 1, 1, 0.15))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * rpm, bar.size.y)), Color(0.5, 1, 0.6) if rpm > 0.85 else Color(1, 0.7, 0.3))
	UIKit.text(self, UIKit.bold(), r.position + Vector2(244, 108), "%d%%" % int(rpm * 100), 22, Color.WHITE)
	UIKit.text(self, UIKit.bold(), r.position + Vector2(18, 126), "%d KM/H" % int(absf(float(veh.speed)) * 3.6), 20, GOLD)
	# LANDING ZONE: the home pad, marked on screen when close
	var pad: Vector3 = veh.home.origin
	var flat := Vector2(pad.x - veh.global_position.x, pad.z - veh.global_position.z).length()
	if flat < 80.0 and not veh.is_on_floor():
		var pulse := 0.6 + 0.4 * sin(_t * 6.0)
		UIKit.text(self, UIKit.bold(), Vector2(0, r.position.y - 16), "LANDING ZONE  •  %d m  •  ↓ %d m" % [int(flat), int(maxf(0.0, alt - pad.y))], 30, Color(0.5, 1, 0.6, pulse), HORIZONTAL_ALIGNMENT_CENTER, s.x)
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam and not cam.is_position_behind(pad):
			var sp := cam.unproject_position(pad)
			draw_arc(sp, 34 + 8 * sin(_t * 6.0), 0, TAU, 40, Color(0.5, 1, 0.6, pulse), 5.0, true)
			UIKit.text(self, UIKit.bold(), sp + Vector2(-40, -44), "H", 34, Color(0.5, 1, 0.6, pulse), HORIZONTAL_ALIGNMENT_CENTER, 80)


func _draw_jet() -> void:
	var s := get_viewport_rect().size
	# throttle lever
	var lr := _lever_rect()
	UIKit.panel(self, lr, 16, UIKit.GOLD_DARK, Color(UIKit.NIGHT, 0.6), 2)
	var fill := Rect2(lr.position.x + 8, lr.end.y - 8 - (lr.size.y - 16) * _lever, lr.size.x - 16, (lr.size.y - 16) * _lever)
	draw_rect(fill, Color(GOLD, 0.45))
	var hy := lr.end.y - 8 - (lr.size.y - 16) * _lever
	draw_rect(Rect2(lr.position.x - 8, hy - 12, lr.size.x + 16, 24), GOLD)
	UIKit.text(self, UIKit.bold(), Vector2(lr.position.x - 20, lr.position.y - 12), "THR %d%%" % int(_lever * 100), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, lr.size.x + 40)
	# instrument panel
	var r := Rect2(s.x / 2.0 - 180, s.y - 170, 360, 156)
	_panel(r)
	var hc := r.get_center() + Vector2(0, 4)
	_horizon(hc, 54.0, float(veh.pitch), float(veh.bank))
	var kmh := absf(float(veh.speed)) * 3.6
	UIKit.text(self, UIKit.ui(), r.position + Vector2(14, 32), "SPD", 18, Color(1, 1, 1, 0.6))
	UIKit.text(self, UIKit.bold(), r.position + Vector2(14, 70), "%d" % int(kmh), 40, Color.WHITE)
	UIKit.text(self, UIKit.ui(), r.position + Vector2(14, 92), "KM/H", 16, Color(1, 1, 1, 0.5))
	UIKit.text(self, UIKit.ui(), r.position + Vector2(14, 122), "GEAR %s" % ("DN" if float(veh.gear) > 0.5 else "UP"), 20, Color(0.5, 1, 0.6) if float(veh.gear) > 0.5 else Color.WHITE)
	UIKit.text(self, UIKit.ui(), r.position + Vector2(14, 144), "FLAPS %d" % int(veh.get("flaps") if veh.get("flaps") != null else _flaps), 20, Color.WHITE)
	var ax := r.end.x - 110
	var alt: float = veh.global_position.y
	UIKit.text(self, UIKit.ui(), Vector2(ax, r.position.y + 32), "ALT", 18, Color(1, 1, 1, 0.6))
	UIKit.text(self, UIKit.bold(), Vector2(ax, r.position.y + 70), "%d m" % int(alt), 36, Color.WHITE)
	var vs: float = veh.velocity.y
	UIKit.text(self, UIKit.ui(), Vector2(ax, r.position.y + 100), "V/S %+.1f" % vs, 20, Color(0.5, 1, 0.6) if vs > 0.5 else (Color(1, 0.6, 0.3) if vs < -3.0 else Color.WHITE))
	UIKit.text(self, UIKit.ui(), Vector2(ax, r.position.y + 124), "AGL %d" % int(veh.agl), 20, Color.WHITE)
	if _airbrake:
		UIKit.text(self, UIKit.bold(), Vector2(ax, r.position.y + 148), "A-BRAKE", 20, Color(1, 0.6, 0.3))
	# STALL: plane.stall when the new flight model has it, else airborne below the stall speed
	var stall: bool = veh.get("stall") if veh.get("stall") != null else (veh.air and absf(float(veh.speed)) < float(veh.STALL) + 4.0)
	if stall and fmod(_t, 0.5) < 0.3:
		UIKit.text(self, UIKit.bold(), Vector2(0, r.position.y - 14), "STALL!", 46, RED, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	_runway_guide()


## Artificial horizon: sky above the tilted line, ground below, clipped to a circle.
func _horizon(c: Vector2, rad: float, pitch: float, bank: float) -> void:
	draw_circle(c, rad, Color(0.45, 0.3, 0.15))
	var up := Vector2(0, -1).rotated(-bank)
	var o := -up * clampf(pitch * 90.0, -rad * 0.9, rad * 0.9)
	var sky := PackedVector2Array()
	for i in 64:
		var p := Vector2.from_angle(TAU * i / 64.0) * rad
		if (p - o).dot(up) > 0.0:
			sky.append(c + p)
	if sky.size() >= 3:
		# keep the arc contiguous: rotate the list so it starts right after a gap
		var arr := Array(sky)
		for i in arr.size():
			if (arr[i] - arr[i - 1]).length() > rad * 0.3:
				arr = arr.slice(i) + arr.slice(0, i)
				break
		draw_colored_polygon(PackedVector2Array(arr), Color(0.3, 0.6, 0.95))
	draw_line(c + Vector2(-rad * 0.55, 0), c + Vector2(-rad * 0.15, 0), GOLD, 4.0)
	draw_line(c + Vector2(rad * 0.15, 0), c + Vector2(rad * 0.55, 0), GOLD, 4.0)
	draw_circle(c, 4, GOLD)
	draw_arc(c, rad, 0, TAU, 48, GOLD, 3.0, true)


## On approach: centreline (left/right) + glide-slope (3°) dots, and the distance to the runway.
func _runway_guide() -> void:
	var rw: Rect2 = veh.runway
	if rw.size == Vector2.ZERO or not veh.air:
		return
	var p := Vector2(veh.global_position.x, veh.global_position.z)
	var along_x := rw.size.x >= rw.size.y
	var axis := Vector2(1, 0) if along_x else Vector2(0, 1)
	var half := (rw.size.x if along_x else rw.size.y) / 2.0
	var rel := p - rw.get_center()
	var a := rel.dot(axis)
	var dist := absf(a) - half   # to the nearer threshold
	if dist < 0.0 or dist > 4000.0 or veh.agl > 400.0:
		return
	var travel := axis * -signf(a)   # towards the runway, from whichever end
	var nose: Vector3 = -veh.global_transform.basis.z
	if Vector2(nose.x, nose.z).dot(travel) < 0.7:   # flying away or past: not an approach
		return
	var right := Vector2(-travel.y, travel.x)   # (x, z) plane, seen from the cockpit
	var lateral := rel.dot(right)   # + = we are right of the centreline, so the needle goes left
	var glide_err: float = float(veh.agl) - dist * 0.0524
	var s := get_viewport_rect().size
	var c := Vector2(s.x / 2.0, 154.0)
	var box := Rect2(c - Vector2(110, 80), Vector2(220, 152))
	UIKit.panel(self, box, 12, UIKit.GOLD_DARK, Color(UIKit.NIGHT, 0.55), 2)
	for i in range(-2, 3):   # dot scales
		draw_circle(c + Vector2(i * 36, 0), 4, Color(1, 1, 1, 0.5))
		draw_circle(c + Vector2(0, i * 24), 4, Color(1, 1, 1, 0.5))
	var lx := clampf(-lateral / 15.0, -2.0, 2.0) * 36.0   # centreline needle
	var gy := clampf(glide_err / 15.0, -2.0, 2.0) * 24.0  # glide needle (above = too high)
	draw_line(c + Vector2(lx, -48), c + Vector2(lx, 60), Color(1, 0.4, 1), 4.0)
	draw_line(c + Vector2(-100, gy), c + Vector2(100, gy), Color(0.4, 1, 0.5), 4.0)
	UIKit.text(self, UIKit.bold(), box.position + Vector2(0, 24), "RUNWAY  %.1f KM" % (dist / 1000.0), 22, GOLD, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)


# ---------------------------------------------------------------- demo

## `-- --screen=freeroam --demo=vhud`: real multi-finger touches through the viewport.
func _finger(idx: int, id: String, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = _stick_home() if id == "stick" else (_lever_rect().get_center() if id == "lever" else _layout()[id][0])
	e.pressed = down
	get_viewport().push_input(e, true)


func _drag(idx: int, to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = to
	get_viewport().push_input(e, true)


func _ride(k: String) -> void:
	if fr.driving:
		fr._on_button("exit")
	for v in fr.cars:
		if v.kind == k:
			fr.player.global_position = v.global_position + Vector3(3, 1, 0)
			fr.car = v
			fr._enter_car()
			return
	print("[vhud] no ", k)


func _demo() -> void:
	var wait := func(secs: float) -> void: await get_tree().create_timer(secs).timeout
	Game.settings["steer"] = "buttons"
	_ride("limo")
	await wait.call(1.0)
	var overlaps := []
	for k in ["car", "heli", "jet"]:   # layout self-check: no two buttons touch, none under 72 px
		var was := kind
		kind = k
		var b := _layout()
		var ids := b.keys()
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				if b[ids[i]][0].distance_to(b[ids[j]][0]) < b[ids[i]][1] + b[ids[j]][1]:
					overlaps.append([k, ids[i], ids[j]])
		kind = was
	print("[vhud] overlaps: ", overlaps)
	_finger(0, "gas", true)
	_finger(1, "nitro", true)
	await wait.call(1.2)
	_finger(2, "right", true)
	await wait.call(0.2)
	print("[vhud] car 3 fingers=%s move=%s speed=%.1f boosting=%s" % [_touch, fr.controls.move, veh.speed, veh.boosting])
	for x in [[0, "gas"], [1, "nitro"], [2, "right"]]:
		_finger(x[0], x[1], false)
	_finger(0, "brake", true)
	await wait.call(3.0)
	print("[vhud] car reverse speed=%.1f lights=%s" % [veh.speed, veh.has_node("RevLights") and veh.get_node("RevLights").visible])
	_finger(0, "brake", false)
	await wait.call(2.0)
	_ride("heli")
	await wait.call(2.5)
	_finger(0, "up", true)
	await wait.call(2.0)
	_finger(1, "stick", true)
	_drag(1, _stick_home() + Vector2(0, -100))
	await wait.call(2.0)
	print("[vhud] heli alt=%.1f speed=%.1f move=%s" % [veh.global_position.y, veh.speed, fr.controls.move])
	fr.player.visible = true   # drop out of the air for the test: HUD must hide
	await wait.call(0.3)
	print("[vhud] hidden on foot: ", kind == "" and not fr.controls.vhud)
	fr.driving = false
	veh = null
	for c in fr.cars:
		c.active = false
	_touch.clear()
	_ride("jet")
	await wait.call(1.0)
	_finger(0, "lever", true)
	_drag(0, _lever_rect().position + Vector2(45, 0))
	_finger(0, "lever", false)
	await wait.call(10.0)
	_finger(1, "stick", true)
	_drag(1, _stick_home() + Vector2(0, 60))
	await wait.call(4.0)
	print("[vhud] jet lever=%.2f kmh=%.0f air=%s alt=%.0f" % [_lever, veh.speed * 3.6, veh.air, veh.global_position.y])
	_finger(1, "stick", false)
	var rw: Rect2 = veh.runway   # put her on final approach: the runway guide must show
	veh.global_position = Vector3(rw.position.x - 900.0, 60.0, rw.get_center().y + 12.0)
	veh.rotation = Vector3(0, -PI / 2, 0)
	veh.reset_physics_interpolation()
	_lever = 0.45
	_press("gear", Vector2.ZERO)
	_press("flaps", Vector2.ZERO)
	await wait.call(2.5)
	print("[vhud] approach agl=%.0f gear=%.1f flaps=%d stall=%s" % [veh.agl, veh.gear, _flaps, veh.get("stall")])
	veh.active = false
	fr.driving = false
	fr.player.visible = true
	await wait.call(0.2)
	var was_steer = Game.settings.get("steer", "buttons")
	Game.settings["steer"] = "stick"   # car with the joystick option
	_ride("limo")
	await wait.call(0.5)
	_finger(0, "gas", true)
	_finger(1, "stick", true)
	_drag(1, _stick_home() + Vector2(-60, 0))
	await wait.call(1.0)
	print("[vhud] car joystick move=%s speed=%.1f" % [fr.controls.move, veh.speed])
	_finger(0, "gas", false)
	_finger(1, "stick", false)
	_press("cam", Vector2.ZERO)
	_press("horn", Vector2.ZERO)
	await wait.call(1.5)
	print("[vhud] cam dist=%.1f (base %.1f)" % [fr.rig.dist, _base_dist])
	Game.settings["steer"] = was_steer
	var limo = veh
	limo.explode()   # the real wreck path: Sheru is thrown out, no vehicle button may stay on screen
	await wait.call(2.0)
	print("[vhud] after wreck: driving=%s on foot=%s vhud=%s" % [fr.driving, fr.player.visible, fr.controls.vhud])
