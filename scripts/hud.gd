extends Control
## Full game HUD + multi-touch input. Everything is drawn in _draw (no textures needed).
## Theme: black glass panels, gold borders, Teko font, Material icons.

signal button_pressed(id: String)

const GOLD := Color(1.0, 0.78, 0.25)
const GOLD_LIGHT := Color(1.0, 0.9, 0.55)
const GOLD_DARK := Color(0.6, 0.42, 0.08)
const PANEL := Color(0.04, 0.04, 0.06, 0.78)
const PANEL_LIGHT := Color(0.12, 0.12, 0.15, 0.85)
const RED := Color(0.9, 0.15, 0.15)
const JOY_RADIUS := 120.0

const IC_CAR := ""
const IC_FIST := ""
const IC_JUMP := ""
const IC_ROAR := ""
const IC_PAUSE := ""
const IC_HEART := ""
const IC_BOLT := ""
const IC_RUN := ""
const IC_EXIT := ""
const IC_FLAG := ""
const IC_SUN := ""
const IC_WALLET := ""
const IC_ARROW := ""

# ---- input state (read by game)
var move := Vector2.ZERO
var look_delta := Vector2.ZERO
var sprint_on := false

# ---- display state (written by game)
var money := 0
var health := 1.0
var stamina := 1.0
var driving := false
var near_car := false
var speed_kmh := 0.0
var roar_cd := 0.0          # 0..1 remaining
var clock_text := "09:00 AM"
var fps := 0
var mission_tag := "MISSION 1"
var mission_title := "SHER KI WAPSI"
var mission_obj := ""
var paused := false

# minimap
var map_player := Vector3.ZERO
var map_facing := 0.0       # player world yaw
var map_cam_yaw := 0.0
var map_car := Vector3.ZERO
var map_coins: Array = []
var map_npcs: Array = []    # [{pos, color}]
var road_coords: Array = []
var road_w := 11.0
var mansion_rect := Rect2(-15, -15, 30, 30)

# ---- internals
var f_ui: Font
var f_bold: Font
var f_icon: Font
var _joy_index := -1
var _joy_center := Vector2.ZERO
var _joy_knob := Vector2.ZERO
var _look_index := -1
var _flash := {}
var _money_shown := 0.0
var _banner_t := 0.0
var _floaters: Array = []
var _notice := ""
var _notice_t := 0.0
var _time := 0.0
var _sb_cache := {}


func _vs() -> Vector2:
	return get_viewport_rect().size


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var teko: FontFile = load("res://assets/fonts/Teko.ttf")
	var ts := TextServerManager.get_primary_interface()
	var fv := FontVariation.new()
	fv.base_font = teko
	fv.variation_opentype = {ts.name_to_tag("wght"): 500}
	f_ui = fv
	var fb := FontVariation.new()
	fb.base_font = teko
	fb.variation_opentype = {ts.name_to_tag("wght"): 700}
	f_bold = fb
	f_icon = load("res://assets/fonts/MaterialIcons.ttf")
	_money_shown = money


# ================================================================ API

func show_mission(tag: String, title: String, obj: String) -> void:
	mission_tag = tag
	mission_title = title
	mission_obj = obj
	_banner_t = 0.0


func notify(text: String, secs := 2.0) -> void:
	_notice = text
	_notice_t = secs


func add_floater(text: String, color := Color(0.4, 1.0, 0.45)) -> void:
	_floaters.append({"text": text, "t": 0.0, "color": color})


# ================================================================ layout

func _buttons() -> Dictionary:
	var s := _vs()
	var b := {}
	b["pause"] = {"pos": Vector2(s.x - 300, 46), "r": 26.0, "icon": IC_PAUSE, "label": ""}
	if paused:
		return b
	if driving:
		b["roar"] = {"pos": Vector2(s.x - 150, s.y - 150), "r": 80.0, "icon": IC_ROAR, "label": "DAHAAD", "cd": roar_cd, "hot": true}
		b["exit"] = {"pos": Vector2(s.x - 150, s.y - 340), "r": 54.0, "icon": IC_EXIT, "label": "UTRO"}
	else:
		b["punch"] = {"pos": Vector2(s.x - 150, s.y - 150), "r": 82.0, "icon": IC_FIST, "label": "MAAR"}
		b["roar"] = {"pos": Vector2(s.x - 320, s.y - 255), "r": 62.0, "icon": IC_ROAR, "label": "DAHAAD", "cd": roar_cd, "hot": true}
		b["jump"] = {"pos": Vector2(s.x - 345, s.y - 105), "r": 54.0, "icon": IC_JUMP, "label": "JUMP"}
		b["sprint"] = {"pos": Vector2(s.x - 150, s.y - 345), "r": 50.0, "icon": IC_RUN, "label": "DAUD", "on": sprint_on}
		if near_car:
			b["car"] = {"pos": Vector2(s.x - 480, s.y - 190), "r": 58.0, "icon": IC_CAR, "label": "GAADI", "pulse": true}
	return b


func _hit_button(p: Vector2) -> String:
	var b := _buttons()
	for id in b:
		if p.distance_to(b[id]["pos"]) <= b[id]["r"] * 1.15:
			return id
	return ""


# ================================================================ input

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if paused:
				button_pressed.emit("menu" if _pause_menu_rect().grow(10).has_point(t.position) else "pause")
				return
			var id := _hit_button(t.position)
			if id != "":
				_flash[id] = 0.18
				if id == "sprint":
					sprint_on = not sprint_on
				button_pressed.emit(id)
			elif t.position.x < _vs().x * 0.42 and t.position.y > _vs().y * 0.3 and _joy_index == -1:
				_joy_index = t.index
				_joy_center = t.position
				_joy_knob = t.position
			elif _look_index == -1:
				_look_index = t.index
		else:
			if t.index == _joy_index:
				_joy_index = -1
				move = Vector2.ZERO
			if t.index == _look_index:
				_look_index = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _joy_index:
			var off := d.position - _joy_center
			if off.length() > JOY_RADIUS:
				off = off.normalized() * JOY_RADIUS
			_joy_knob = _joy_center + off
			move = off / JOY_RADIUS
		elif d.index == _look_index:
			look_delta += d.relative


func _process(delta: float) -> void:
	_time += delta
	_banner_t += delta
	_money_shown = lerpf(_money_shown, float(money), minf(1.0, delta * 6.0))
	if absf(_money_shown - money) < 1.0:
		_money_shown = money
	for k in _flash.keys():
		_flash[k] -= delta
		if _flash[k] <= 0:
			_flash.erase(k)
	for f in _floaters:
		f["t"] += delta
	_floaters = _floaters.filter(func(f): return f["t"] < 1.4)
	if _notice_t > 0:
		_notice_t -= delta
	queue_redraw()


# ================================================================ draw helpers

func _sb(bg: Color, border: Color, bw: int, radius: int) -> StyleBoxFlat:
	var key := "%s%s%d%d" % [bg.to_html(), border.to_html(), bw, radius]
	if _sb_cache.has(key):
		return _sb_cache[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	_sb_cache[key] = sb
	return sb


func _panel(r: Rect2, radius := 16, border := GOLD_DARK, bg := PANEL, bw := 2) -> void:
	_sb(bg, border, bw, radius).draw(get_canvas_item(), r)


func _text(font: Font, pos: Vector2, text: String, fs: int, col: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 0) -> void:
	if outline > 0:
		draw_string_outline(font, pos, text, align, width, fs, outline, Color(0, 0, 0, 0.85))
	draw_string(font, pos, text, align, width, fs, col)


func _icon(code: String, center: Vector2, fs: int, col: Color) -> void:
	var w := f_icon.get_string_size(code, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := center + Vector2(-w / 2.0, (f_icon.get_ascent(fs) - f_icon.get_descent(fs)) / 2.0)
	draw_string(f_icon, base, code, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _bar(r: Rect2, frac: float, col: Color) -> void:
	_panel(r, 6, Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.55), 1)
	if frac > 0.001:
		var fr := Rect2(r.position + Vector2(2, 2), Vector2((r.size.x - 4) * clampf(frac, 0, 1), r.size.y - 4))
		_sb(col, col, 0, 4).draw(get_canvas_item(), fr)
		var hl := Rect2(fr.position, Vector2(fr.size.x, fr.size.y * 0.4))
		_sb(Color(1, 1, 1, 0.25), Color(1, 1, 1, 0), 0, 4).draw(get_canvas_item(), hl)


func _pie(center: Vector2, r: float, frac: float, col: Color) -> void:
	if frac <= 0.0:
		return
	var pts := PackedVector2Array([center])
	var steps := int(36 * frac) + 2
	for i in steps + 1:
		var a := -PI / 2 + TAU * frac * float(i) / steps
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, col)


func _fmt_inr(n: int) -> String:
	var s := str(absi(n))
	if s.length() > 3:
		var last := s.substr(s.length() - 3)
		var rest := s.substr(0, s.length() - 3)
		var out := ""
		while rest.length() > 2:
			out = "," + rest.substr(rest.length() - 2) + out
			rest = rest.substr(0, rest.length() - 2)
		s = rest + out + "," + last
	return ("-" if n < 0 else "") + s


# ================================================================ draw

func _draw() -> void:
	_draw_profile()
	_draw_minimap()
	_draw_banner()
	if not paused:
		_draw_joystick()
	_draw_buttons()
	if driving and not paused:
		_draw_speedo()
	_draw_floaters()
	_draw_notice()
	if paused:
		_draw_pause()


func _draw_profile() -> void:
	var o := Vector2(18, 16)
	_panel(Rect2(o, Vector2(370, 128)), 20)
	# Avatar
	var c := o + Vector2(66, 64)
	draw_circle(c, 54, GOLD)
	draw_circle(c, 50, Color(0.12, 0.08, 0.05))
	draw_circle(c + Vector2(0, -2), 44, Color(0.36, 0.2, 0.08))   # mane
	for sx in [-1, 1]:
		draw_circle(c + Vector2(24 * sx, -26), 9, Color(0.72, 0.5, 0.24))
	draw_circle(c + Vector2(0, 4), 30, Color(0.85, 0.6, 0.3))      # face
	draw_circle(c + Vector2(0, 18), 14, Color(0.97, 0.85, 0.65))   # snout
	draw_rect(Rect2(c + Vector2(-6, 10), Vector2(12, 7)), Color(0.08, 0.05, 0.05))
	for sx in [-1, 1]:
		_sb(Color(0.05, 0.05, 0.07), Color(0.4, 0.4, 0.45), 1, 5).draw(get_canvas_item(), Rect2(c + Vector2(-23 + (sx + 1) * 12.5, -6), Vector2(21, 12)))
	draw_line(c + Vector2(-2, -1), c + Vector2(2, -1), Color(0.4, 0.4, 0.45), 2)
	# Level badge
	draw_circle(c + Vector2(40, 40), 15, RED)
	draw_arc(c + Vector2(40, 40), 15, 0, TAU, 24, GOLD, 2, true)
	_text(f_bold, c + Vector2(25, 48), "1", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 30)
	# Name
	_text(f_bold, o + Vector2(134, 42), "SHERU SINGH", 34, GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	# Health
	_icon(IC_HEART, o + Vector2(146, 66), 22, RED)
	_bar(Rect2(o + Vector2(162, 56), Vector2(190, 18)), health, Color(0.85, 0.12, 0.12))
	# Stamina
	_icon(IC_BOLT, o + Vector2(146, 94), 22, Color(0.3, 0.85, 1.0))
	_bar(Rect2(o + Vector2(162, 84), Vector2(190, 18)), stamina, Color(0.2, 0.7, 0.95))
	_text(f_ui, o + Vector2(162, 120), "ROYAL HEIGHTS", 20, Color(1, 1, 1, 0.55))
	# Money pill
	var m := o + Vector2(0, 138)
	_panel(Rect2(m, Vector2(300, 58)), 29, GOLD, PANEL, 2)
	draw_circle(m + Vector2(29, 29), 22, GOLD)
	_icon(IC_WALLET, m + Vector2(29, 29), 26, Color(0.1, 0.07, 0.02))
	_text(f_bold, m + Vector2(62, 46), "₹ " + _fmt_inr(int(_money_shown)), 46, GOLD_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)


func _clip_to_circle(a: Vector2, b: Vector2, c: Vector2, r: float) -> PackedVector2Array:
	var d := b - a
	var f := a - c
	var A := d.dot(d)
	var B := 2.0 * f.dot(d)
	var C := f.dot(f) - r * r
	var disc := B * B - 4.0 * A * C
	if disc <= 0.0 or A == 0.0:
		return PackedVector2Array()
	var sq := sqrt(disc)
	var t1 := clampf((-B - sq) / (2.0 * A), 0.0, 1.0)
	var t2 := clampf((-B + sq) / (2.0 * A), 0.0, 1.0)
	if t2 - t1 <= 0.0:
		return PackedVector2Array()
	return PackedVector2Array([a + d * t1, a + d * t2])


func _draw_minimap() -> void:
	var r := 112.0
	var c := Vector2(_vs().x - 140, 140)
	var px := 0.85  # px per metre
	var to_map := func(w: Vector3) -> Vector2:
		return c + Vector2(w.x - map_player.x, w.z - map_player.z).rotated(map_cam_yaw) * px
	# Shadow + base
	draw_circle(c + Vector2(0, 4), r + 8, Color(0, 0, 0, 0.35))
	draw_circle(c, r + 6, GOLD_DARK)
	draw_circle(c, r, Color(0.78, 0.72, 0.58, 0.95))
	# Roads
	var far := 2000.0
	for rc in road_coords:
		for horizontal in [false, true]:
			var a: Vector3 = Vector3(rc, 0, -far) if not horizontal else Vector3(-far, 0, rc)
			var b: Vector3 = Vector3(rc, 0, far) if not horizontal else Vector3(far, 0, rc)
			var seg := _clip_to_circle(to_map.call(a), to_map.call(b), c, r - 2)
			if seg.size() == 2:
				draw_line(seg[0], seg[1], Color(0.25, 0.25, 0.28), road_w * px)
	# Mansion
	var mr := mansion_rect
	var corners := PackedVector2Array()
	for p in [Vector3(mr.position.x, 0, mr.position.y), Vector3(mr.end.x, 0, mr.position.y), Vector3(mr.end.x, 0, mr.end.y), Vector3(mr.position.x, 0, mr.end.y)]:
		corners.append(to_map.call(p))
	var inside := true
	for p in corners:
		if p.distance_to(c) > r:
			inside = false
	if inside:
		draw_colored_polygon(corners, Color(1, 0.82, 0.35, 0.9))
	# Coins
	for w in map_coins:
		var p: Vector2 = to_map.call(w)
		if p.distance_to(c) < r - 6:
			draw_circle(p, 4.5, GOLD)
			draw_arc(p, 4.5, 0, TAU, 12, Color(0.4, 0.25, 0), 1.2)
	# NPCs
	for n in map_npcs:
		var p: Vector2 = to_map.call(n["pos"])
		if p.distance_to(c) < r - 6:
			draw_circle(p, 6, n["color"])
	# Car
	if not driving:
		var pc: Vector2 = to_map.call(map_car)
		if pc.distance_to(c) < r - 10:
			draw_circle(pc, 11, Color(0.75, 0.05, 0.05))
			_icon(IC_CAR, pc, 15, Color.WHITE)
	# Player arrow
	var fdir := Vector2(-sin(map_facing), -cos(map_facing)).rotated(map_cam_yaw)
	var ang := fdir.angle() + PI / 2
	var tri := PackedVector2Array([Vector2(0, -12), Vector2(9, 9), Vector2(0, 4), Vector2(-9, 9)])
	var tri_t := PackedVector2Array()
	for p in tri:
		tri_t.append(c + p.rotated(ang))
	draw_colored_polygon(tri_t, Color(0.1, 0.6, 1.0))
	draw_polyline(tri_t + PackedVector2Array([tri_t[0]]), Color.WHITE, 2, true)
	# Ring + north
	draw_arc(c, r + 3, 0, TAU, 64, GOLD, 4, true)
	var npos := c + Vector2(0, -1).rotated(map_cam_yaw) * (r + 2)
	draw_circle(npos, 13, Color(0.1, 0.1, 0.12))
	draw_arc(npos, 13, 0, TAU, 20, GOLD, 2, true)
	_text(f_bold, npos + Vector2(-10, 9), "N", 24, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 20)
	# Clock
	var cp := c + Vector2(-78, r + 22)
	_panel(Rect2(cp, Vector2(156, 38)), 19)
	_icon(IC_SUN, cp + Vector2(22, 19), 22, GOLD)
	_text(f_bold, cp + Vector2(38, 31), clock_text, 30, Color.WHITE)
	_text(f_ui, cp + Vector2(0, 62), "FPS %d" % fps, 18, Color(1, 1, 1, 0.4), HORIZONTAL_ALIGNMENT_CENTER, 156)


func _draw_banner() -> void:
	if mission_obj == "":
		return
	var expanded := _banner_t < 6.0
	var w := 490.0 if expanded else 440.0
	var h := 96.0 if expanded else 50.0
	var slide := clampf(_banner_t / 0.35, 0.0, 1.0)
	var y := lerpf(-h - 10, 18.0, 1.0 - pow(1.0 - slide, 3))
	var x := _vs().x / 2.0 - w / 2.0
	_panel(Rect2(x, y, w, h), 14, GOLD, PANEL, 2)
	draw_rect(Rect2(x + 2, y + 10, 6, h - 20), GOLD)
	if expanded:
		_text(f_bold, Vector2(x + 24, y + 36), "%s  •  %s" % [mission_tag, mission_title], 30, GOLD)
		_text(f_ui, Vector2(x + 24, y + 78), mission_obj, 30, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, w - 40)
	else:
		_icon(IC_FLAG, Vector2(x + 30, y + h / 2), 26, GOLD)
		_text(f_ui, Vector2(x + 52, y + 36), mission_obj, 28, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, w - 64)


func _draw_joystick() -> void:
	var active := _joy_index != -1
	var center := _joy_center if active else Vector2(200, _vs().y - 190)
	var knob := _joy_knob if active else center
	var a := 1.0 if active else 0.65
	draw_circle(center, JOY_RADIUS + 6, Color(0, 0, 0, 0.25 * a))
	draw_circle(center, JOY_RADIUS, Color(0.06, 0.06, 0.08, 0.5 * a))
	draw_arc(center, JOY_RADIUS, 0, TAU, 64, Color(GOLD, 0.8 * a), 3, true)
	draw_arc(center, JOY_RADIUS * 0.55, 0, TAU, 48, Color(1, 1, 1, 0.12 * a), 2, true)
	for i in 4:
		var dir := Vector2.UP.rotated(i * PI / 2)
		var tip := center + dir * (JOY_RADIUS - 14)
		var side := dir.orthogonal() * 9
		draw_colored_polygon(PackedVector2Array([tip, tip - dir * 12 + side, tip - dir * 12 - side]), Color(GOLD, 0.7 * a))
	draw_circle(knob + Vector2(0, 5), 50, Color(0, 0, 0, 0.35))
	draw_circle(knob, 50, GOLD_DARK)
	draw_circle(knob, 45, GOLD)
	draw_circle(knob + Vector2(-12, -14), 18, Color(1, 1, 1, 0.3))


func _draw_buttons() -> void:
	var b := _buttons()
	for id in b:
		var d: Dictionary = b[id]
		var p: Vector2 = d["pos"]
		var r: float = d["r"]
		if _flash.has(id):
			r *= 0.9
		if d.get("pulse", false):
			r *= 1.0 + sin(_time * 6.0) * 0.06
		var on: bool = d.get("on", false)
		var hot: bool = d.get("hot", false)
		draw_circle(p + Vector2(0, 5), r, Color(0, 0, 0, 0.35))
		if on or _flash.has(id):
			draw_circle(p, r, GOLD)
		elif hot:
			draw_circle(p, r, Color(0.55, 0.06, 0.05, 0.9))
			draw_circle(p + Vector2(0, -r * 0.25), r * 0.7, Color(0.75, 0.12, 0.08, 0.6))
		else:
			draw_circle(p, r, PANEL)
			draw_circle(p + Vector2(0, -r * 0.2), r * 0.75, Color(1, 1, 1, 0.05))
		draw_arc(p, r, 0, TAU, 48, GOLD, 3.0, true)
		var icol := Color(0.1, 0.07, 0.02) if (on or _flash.has(id)) else (GOLD_LIGHT if not hot else Color.WHITE)
		_icon(d["icon"], p, int(r * 0.95), icol)
		var cd: float = d.get("cd", 0.0)
		if cd > 0.0:
			_pie(p, r - 2, cd, Color(0, 0, 0, 0.6))
		if d["label"] != "":
			_text(f_bold, p + Vector2(-r - 20, r + 24), d["label"], 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r * 2 + 40, 4)


func _draw_speedo() -> void:
	var c := Vector2(_vs().x / 2.0, _vs().y - 40)
	var r := 92.0
	var frac := clampf(speed_kmh / 120.0, 0.0, 1.0)
	_panel(Rect2(c.x - 120, c.y - 112, 240, 140), 70, GOLD_DARK, PANEL)
	draw_arc(c, r, PI, TAU, 48, Color(1, 1, 1, 0.15), 12, true)
	if frac > 0.0:
		var col := GOLD if frac < 0.75 else RED
		draw_arc(c, r, PI, PI + PI * frac, 48, col, 12, true)
	_text(f_bold, c + Vector2(-80, -14), "%d" % int(speed_kmh), 64, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 160, 4)
	_text(f_ui, c + Vector2(-80, 14), "KM/H", 22, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 160)


func _draw_floaters() -> void:
	for f in _floaters:
		var t: float = f["t"]
		var a := clampf(1.4 - t, 0.0, 1.0)
		var pos := Vector2(330, 200 - t * 40)
		var col: Color = f["color"]
		_text(f_bold, pos, f["text"], 38, Color(col, a), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)


func _draw_notice() -> void:
	if _notice_t <= 0.0 or _notice == "":
		return
	var a := clampf(_notice_t * 2.0, 0.0, 1.0)
	var y := _vs().y * 0.34
	_text(f_bold, Vector2(0, y), _notice, 54, Color(GOLD_LIGHT, a), HORIZONTAL_ALIGNMENT_CENTER, _vs().x, 8)


func _pause_menu_rect() -> Rect2:
	return Rect2(_vs().x / 2 - 130, _vs().y / 2 + 150, 260, 70)


func _draw_pause() -> void:
	draw_rect(Rect2(Vector2.ZERO, _vs()), Color(0, 0, 0, 0.65))
	var w := 520.0
	var r := Rect2(_vs().x / 2 - w / 2, _vs().y / 2 - 140, w, 280)
	_panel(r, 24, GOLD, Color(0.05, 0.05, 0.07, 0.95), 3)
	_text(f_bold, r.position + Vector2(0, 90), "SHERU: KHOON KA TAAJ", 52, GOLD, HORIZONTAL_ALIGNMENT_CENTER, w)
	_text(f_ui, r.position + Vector2(0, 140), "PAUSED", 36, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
	_text(f_ui, r.position + Vector2(0, 230), "Tap anywhere to resume", 28, Color(1, 1, 1, 0.6 + sin(_time * 4) * 0.3), HORIZONTAL_ALIGNMENT_CENTER, w)
	var mr := _pause_menu_rect()
	_panel(mr, 14, GOLD, PANEL, 2)
	_text(f_bold, mr.position + Vector2(0, 50), "MAIN MENU", 40, GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, mr.size.x)
