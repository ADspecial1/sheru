extends Control
## G1 store panel (KAPDA / KHANA). Left half only: the world (Sheru turned to the camera) is the outfit preview.
## Pauses the tree like life_ui; calls straight into stores.gd.

const StoresScript := preload("res://scripts/stores.gd")

var stores          # stores.gd
var kind := ""      # "kapda" | "khana"
var sel := ""
var _btns := {}
var _t := 0.0
var _cam: Camera3D        # store preview camera (in front of Sheru, frames him in the right half)
var _prev_cam: Camera3D
var _key: SpotLight3D      # warm key light on Sheru while previewing
var _toast := ""
var _toast_t := 0.0


func toast(text: String) -> void:
	_toast = text
	_toast_t = 2.4


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func open(k: String) -> void:
	if k == "":
		return
	kind = k
	sel = Game.outfit if k == "kapda" else "thali"
	_t = 0.0
	visible = true
	stores.fr.controls.visible = false
	_holster(true)
	_preview_cam(true)
	get_tree().paused = true


func close() -> void:
	visible = false
	stores.fr.controls.visible = true
	_holster(false)
	_preview_cam(false)
	get_tree().paused = false


func _preview_cam(on: bool) -> void:
	if not on:
		if _cam:
			_cam.current = false
		if _key:
			_key.visible = false
		if is_instance_valid(_prev_cam):
			_prev_cam.current = true
		return
	var model: Node3D = stores.fr.player.model
	if model == null:
		return
	_prev_cam = get_viewport().get_camera_3d()
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 40
		stores.fr.add_child(_cam)
	# fitting spot in the middle of the shop; Sheru faces the road (-X), the camera looks back into the shop,
	# so the racks + mirror + counter (KAPDA) or tandoor + degchis (BHOJAN) fill the backdrop
	var c: Vector3 = StoresScript.center(kind)
	var pl: Node3D = stores.fr.player
	pl.global_position = Vector3(c.x + 2.0, pl.global_position.y, c.z + 1.5)
	model.global_rotation.y = PI / 2   # model faces -Z → yaw +90° faces -X
	var p := model.global_position
	var fwd := Vector3(-1, 0, 0)
	_cam.global_position = p + fwd * 4.2 + Vector3.UP * 1.5
	_cam.look_at(p + Vector3.UP * 1.15)
	if _key == null:
		_key = SpotLight3D.new()
		_key.light_color = Color(1, 0.88, 0.7)
		_key.light_energy = 1.0
		_key.spot_range = 9.0
		_key.spot_angle = 30.0
		stores.fr.add_child(_key)
	_key.visible = true
	_key.global_position = p + fwd * 3.0 + Vector3(0, 3.2, -1.5)
	_key.look_at(p + Vector3.UP * 1.1)
	_cam.global_position -= _cam.global_basis.x * 1.15   # camera steps left → Sheru sits in the right half, clear of the panel
	_cam.current = true


func _holster(on: bool) -> void:   # hide the equipped gun in the preview (guns.gd owns it)
	var g = stores.fr.get("guns")
	if g and g.has_method("holster"):
		g.holster(on)


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_toast_t = maxf(0.0, _toast_t - delta)
		queue_redraw()


func _draw() -> void:
	if not visible:
		return
	_btns = {}
	var s := get_viewport_rect().size
	var pw := s.x * 0.5
	draw_rect(Rect2(0, 0, pw, s.y), Color(0.04, 0.035, 0.05, 0.94))
	draw_rect(Rect2(pw, 0, 4, s.y), UIKit.GOLD_DARK)
	var kapda := kind == "kapda"
	UIKit.text(self, UIKit.bold(), Vector2(28, 62), "SHER KAPDA HOUSE" if kapda else "SHER BHOJAN", 50, UIKit.GOLD)
	UIKit.text(self, UIKit.ui(), Vector2(30, 94), "CASH  ₹%s" % stores.fr.controls._fmt_inr(int(stores.fr.money)), 26, Color(0.5, 1, 0.6))
	var close := Rect2(pw - 76, 26, 56, 56)
	draw_circle(close.get_center(), 28, UIKit.RED)
	UIKit.text(self, UIKit.bold(), close.position + Vector2(0, 42), "X", 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 56)
	_btns["close"] = close
	var items: Dictionary = StoresScript.OUTFITS if kapda else StoresScript.FOOD
	var ids := items.keys()
	var top := 118.0
	var bottom := s.y - 150.0
	var rh := minf(66.0, (bottom - top) / ids.size() - 6.0)
	for i in ids.size():
		var id: String = ids[i]
		var it: Dictionary = items[id]
		var k := clampf((_t - i * 0.04) / 0.2, 0.0, 1.0)   # slide-in
		var r := Rect2(24 - (1.0 - k) * 40, top + i * (rh + 6), pw - 48, rh)
		var on := id == sel
		UIKit.panel(self, r, 12, UIKit.GOLD if on else UIKit.GOLD_DARK, Color(0.14, 0.11, 0.06, 0.95) if on else UIKit.PANEL, 2)
		if kapda:   # suit swatch + gold-trim chip
			var sw := Rect2(r.position + Vector2(12, 10), Vector2(rh - 20, rh - 20))
			draw_rect(sw, it["suit"])
			draw_rect(Rect2(sw.position + Vector2(sw.size.x - 12, 0), Vector2(12, sw.size.y)), UIKit.GOLD if it["gold"] else Color(0.1, 0.1, 0.1))
		if not kapda:
			_food_icon(id, r.position + Vector2(rh * 0.5 + 6, rh * 0.5), rh * 0.36)
		var tx: float = r.position.x + rh + 8.0
		UIKit.text(self, UIKit.bold(), Vector2(tx, r.position.y + rh * 0.62), it["name"], int(rh * 0.46), Color.WHITE)
		var tag := ""
		var col := Color(1, 1, 1, 0.8)
		if kapda:
			if Game.outfit == id:
				tag = "WEARING"
				col = UIKit.GOLD
			elif StoresScript.owns(id):
				tag = "OWNED"
				col = Color(0.5, 1, 0.6)
		if tag == "":
			tag = "FREE" if int(it["price"]) == 0 else "₹" + stores.fr.controls._fmt_inr(int(it["price"]))
			if int(it["price"]) > stores.fr.money:
				col = Color(1, 0.45, 0.4)
		UIKit.text(self, UIKit.bold(), Vector2(r.position.x, r.position.y + rh * 0.62), tag, int(rh * 0.4), col, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 18)
		_btns["sel_" + id] = r
	if _toast_t > 0.0:   # purchase feedback (the HUD is hidden while the panel is open)
		var tr := Rect2(pw + 40, s.y * 0.12, s.x - pw - 80, 70)
		UIKit.panel(self, tr, 14, UIKit.GOLD, Color(0.05, 0.04, 0.03, minf(1.0, _toast_t * 2.0) * 0.9), 2)
		var tfs := int(minf(34.0, 34.0 * (tr.size.x - 30) / maxf(1.0, UIKit.bold().get_string_size(_toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x)))
		UIKit.text(self, UIKit.bold(), tr.position + Vector2(0, 48), _toast, tfs, Color(1, 0.92, 0.6, minf(1.0, _toast_t * 2.0)), HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
	# detail + action
	var it2: Dictionary = items.get(sel, {})
	if it2.is_empty():
		return
	var info: String = it2["info"] if kapda else "+%d%% HEALTH%s" % [int(it2["heal"] * 100), ("   •   +20%% SPEED %d SEC" % int(it2["boost"])) if it2["boost"] > 0.0 else ""]
	UIKit.text(self, UIKit.ui(), Vector2(28, s.y - 112), info, 26, Color(1, 1, 1, 0.75))
	var br := Rect2(24, s.y - 92, pw - 48, 72)
	var label := ""
	if kapda:
		label = "WEARING" if Game.outfit == sel else ("WEAR" if StoresScript.owns(sel) else "BUY  ₹" + stores.fr.controls._fmt_inr(int(it2["price"])))
	else:
		label = "KHAO  ₹" + stores.fr.controls._fmt_inr(int(it2["price"]))
	UIKit.rect_button(self, br, label, label != "WEARING" and stores.fr.money >= int(it2["price"]) or (kapda and StoresScript.owns(sel) and label != "WEARING"))
	_btns["act"] = br


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		for id: String in _btns:
			if (_btns[id] as Rect2).has_point(event.position):
				_tap(id)
				break
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()


func _tap(id: String) -> void:
	Audio.sfx("click", -6.0)
	if id == "close":
		close()
	elif id.begins_with("sel_"):
		sel = id.trim_prefix("sel_")
	elif id == "act":
		if kind == "kapda":
			if StoresScript.owns(sel):
				stores.wear(sel)
			else:
				stores.buy_outfit(sel)
		else:
			stores.eat(sel)


## Small procedural food icons (no emoji / no image assets), UIKit gold-on-dark style.
func _food_icon(id: String, c: Vector2, r: float) -> void:
	var gold := UIKit.GOLD
	var brown := Color(0.55, 0.3, 0.12)
	var crust := Color(0.92, 0.66, 0.28)
	match id:
		"chai":   # cutting-chai glass: tapered glass, tea, steam
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55, -r * 0.5), c + Vector2(r * 0.55, -r * 0.5), c + Vector2(r * 0.4, r * 0.8), c + Vector2(-r * 0.4, r * 0.8)]), Color(1, 1, 1, 0.25))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.15), c + Vector2(r * 0.5, -r * 0.15), c + Vector2(r * 0.4, r * 0.75), c + Vector2(-r * 0.4, r * 0.75)]), brown)
			for k in 2:
				draw_arc(c + Vector2(-r * 0.2 + k * r * 0.4, -r * 0.9), r * 0.18, PI * 0.5, PI * 1.5, 6, Color(1, 1, 1, 0.5), 2.0)
		"samosa":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.85), c + Vector2(r * 0.9, r * 0.7), c + Vector2(-r * 0.9, r * 0.7)]), crust)
			draw_polyline(PackedVector2Array([c + Vector2(0, -r * 0.85), c + Vector2(0, r * 0.7)]), Color(0.7, 0.45, 0.15), 2.0)
		"vadapav":   # bun + vada + chutney
			draw_circle(c + Vector2(0, -r * 0.2), r * 0.75, Color(0.95, 0.75, 0.45))
			draw_rect(Rect2(c + Vector2(-r * 0.8, -r * 0.05), Vector2(r * 1.6, r * 0.3)), Color(0.85, 0.55, 0.15))
			draw_rect(Rect2(c + Vector2(-r * 0.75, r * 0.2), Vector2(r * 1.5, r * 0.12)), Color(0.3, 0.6, 0.25))
			draw_rect(Rect2(c + Vector2(-r * 0.7, r * 0.32), Vector2(r * 1.4, r * 0.35)), Color(0.95, 0.75, 0.45))
		"thali":     # steel plate with katoris
			draw_circle(c, r, Color(0.78, 0.8, 0.82))
			draw_circle(c, r * 0.82, Color(0.62, 0.64, 0.66))
			for k in 4:
				var a := k * TAU / 4.0 - PI / 4.0
				draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.5, r * 0.24, [Color(0.95, 0.75, 0.2), Color(0.85, 0.3, 0.1), Color(0.35, 0.6, 0.25), Color(0.98, 0.95, 0.88)][k])
		"biryani":   # handi with rice mound
			draw_circle(c + Vector2(0, -r * 0.1), r * 0.62, Color(0.98, 0.86, 0.55))
			draw_rect(Rect2(c + Vector2(-r * 0.85, -r * 0.05), Vector2(r * 1.7, r * 0.8)), Color(0.45, 0.25, 0.12))
			draw_rect(Rect2(c + Vector2(-r * 0.95, -r * 0.12), Vector2(r * 1.9, r * 0.16)), gold)
		"feast":     # gold plate + crown
			draw_circle(c + Vector2(0, r * 0.25), r * 0.8, gold)
			draw_circle(c + Vector2(0, r * 0.25), r * 0.6, Color(0.85, 0.6, 0.15))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.6, -r * 0.2), c + Vector2(-r * 0.6, -r * 0.85), c + Vector2(-r * 0.3, -r * 0.5), c + Vector2(0, -r * 0.95), c + Vector2(r * 0.3, -r * 0.5), c + Vector2(r * 0.6, -r * 0.85), c + Vector2(r * 0.6, -r * 0.2)]), Color(1, 0.88, 0.35))
