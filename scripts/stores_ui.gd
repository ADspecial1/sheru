extends Control
## G1 + G1c store panel (KAPDA / KHANA). Left half only: the world (Sheru turned to the camera) is the live 3D fitting room.
## KAPDA HOUSE has TOP / BOTTOM / SHOES / ACC tabs, fabric/colour swatches for TOP & BOTTOM, and drag-to-rotate on the right half.

const StoresScript := preload("res://scripts/stores.gd")

var stores          # stores.gd
var kind := ""      # "kapda" | "khana"
var tab := "top"    # "top" | "bottom" | "shoes" | "acc"
var sel := ""
var _btns := {}
var _t := 0.0
var _cam: Camera3D
var _prev_cam: Camera3D
var _key: SpotLight3D
var _toast := ""
var _toast_t := 0.0
var _dragging := false
var _last_drag_x := 0.0
var _cam_target_y := 1.12
var _cam_dist := 4.1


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
	if k == "kapda":
		tab = "top"
		sel = str(StoresScript.wardrobe_state().get("top", "suit"))
	else:
		sel = "thali"
	_t = 0.0
	visible = true
	stores.fr.controls.visible = false
	_holster(true)
	_preview_cam(true)
	_guards(false)
	get_tree().paused = true


func close() -> void:
	visible = false
	stores.fr.controls.visible = true
	_holster(false)
	_preview_cam(false)
	_guards(true)
	get_tree().paused = false


## The bodyguards wait outside the picture.
var _hid := []
func _guards(on: bool) -> void:
	if not on:
		_hid = stores.fr.guards.map(func(g): return g["node"]).filter(func(n): return is_instance_valid(n) and n.visible)
	for n in _hid:
		if is_instance_valid(n):
			n.visible = on


func _select_tab(new_tab: String) -> void:
	tab = new_tab
	var w := StoresScript.wardrobe_state()
	if tab == "acc":
		var acc: Array = w["acc"]
		sel = str(acc[0]) if acc.size() > 0 else "shades"
	else:
		sel = str(w.get(tab, StoresScript.WARDROBE[tab].keys()[0]))
	_frame_cam_for_tab()


func _frame_cam_for_tab() -> void:
	if not visible or kind != "kapda" or _cam == null:
		return
	var model: Node3D = stores.fr.player.model
	if model == null:
		return
	var p := model.global_position
	var fwd: Vector3 = stores.place(kind).basis * Vector3(-1, 0, 0)
	match tab:
		"shoes":
			_cam_dist = 2.45
			_cam_target_y = 0.42
		"acc":
			_cam_dist = 2.95
			_cam_target_y = 1.55
		"bottom":
			_cam_dist = 3.55
			_cam_target_y = 0.78
		_:
			_cam_dist = 4.1
			_cam_target_y = 1.15
	var cam_y := _cam_target_y + (0.35 if tab != "shoes" else 0.45)
	_cam.global_position = p + fwd * _cam_dist + Vector3.UP * cam_y
	_cam.look_at(p + Vector3.UP * _cam_target_y)
	_cam.global_position -= _cam.global_basis.x * (_cam_dist * 0.28)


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
	var at: Transform3D = stores.place(kind)
	var pl: Node3D = stores.fr.player
	var spot := at * Vector3(-3.0, 0, 1.5)
	pl.global_position = Vector3(spot.x, pl.global_position.y, spot.z)
	model.global_rotation.y = PI / 2 + at.basis.get_euler().y
	var p := model.global_position
	var fwd := at.basis * Vector3(-1, 0, 0)
	if _key == null:
		_key = SpotLight3D.new()
		_key.light_color = Color(1, 0.88, 0.7)
		_key.light_energy = 0.7
		_key.spot_range = 9.0
		_key.spot_angle = 32.0
		stores.fr.add_child(_key)
	_key.visible = true
	_key.global_position = p + fwd * 3.0 + at.basis * Vector3(0, 3.2, -1.5)
	_key.look_at(p + Vector3.UP * 1.1)
	if kind == "kapda":
		_frame_cam_for_tab()
	else:
		_cam.global_position = p + fwd * 4.2 + Vector3.UP * 1.5
		_cam.look_at(p + Vector3.UP * 1.15)
		_cam.global_position -= _cam.global_basis.x * 1.15
	_cam.current = true


func _holster(on: bool) -> void:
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
	draw_rect(Rect2(0, 0, pw, s.y), Color(UIKit.NIGHT, 0.94))
	draw_rect(Rect2(pw, 0, 4, s.y), UIKit.GOLD_DARK)
	var kapda := kind == "kapda"
	UIKit.text(self, UIKit.bold(), Vector2(28, 58), "SHER KAPDA HOUSE" if kapda else "SHER BHOJAN", 48, UIKit.GOLD)
	UIKit.text(self, UIKit.ui(), Vector2(30, 88), "CASH  ₹%s" % stores.fr.controls._fmt_inr(int(stores.fr.money)), 24, Color(0.5, 1, 0.6))
	var close_r := Rect2(pw - 76, 22, 54, 54)
	draw_circle(close_r.get_center(), 27, UIKit.RED)
	UIKit.text(self, UIKit.bold(), close_r.position + Vector2(0, 40), "X", 38, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 54)
	_btns["close"] = close_r

	if kapda:
		_draw_kapda(s, pw)
	else:
		_draw_khana(s, pw)

	if _toast_t > 0.0:
		var tr := Rect2(pw + 40, s.y * 0.12, s.x - pw - 80, 70)
		UIKit.panel(self, tr, 14, UIKit.GOLD, Color(UIKit.NIGHT, minf(1.0, _toast_t * 2.0) * 0.92), 2)
		var tfs := int(minf(34.0, 34.0 * (tr.size.x - 30) / maxf(1.0, UIKit.bold().get_string_size(_toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x)))
		UIKit.text(self, UIKit.bold(), tr.position + Vector2(0, 48), _toast, tfs, Color(1, 0.92, 0.6, minf(1.0, _toast_t * 2.0)), HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)


func _draw_kapda(s: Vector2, pw: float) -> void:
	# 4 Tabs: TOP | BOTTOM | SHOES | ACC
	var tab_w := (pw - 48 - 18) / 4.0
	for ti in StoresScript.SLOTS.size():
		var sl: String = StoresScript.SLOTS[ti]
		var tr := Rect2(24 + ti * (tab_w + 6), 104, tab_w, 42)
		var active := sl == tab
		UIKit.panel(self, tr, 10, UIKit.GOLD if active else UIKit.GOLD_DARK,
			UIKit.CARD if active else Color(0.08, 0.07, 0.10, 0.9), 2)
		UIKit.text(self, UIKit.bold(), tr.position + Vector2(0, 30), StoresScript.SLOT_NAMES[sl], 24,
			UIKit.GOLD if active else Color(0.85, 0.85, 0.88), HORIZONTAL_ALIGNMENT_CENTER, tab_w)
		_btns["tab_" + sl] = tr

	var items: Dictionary = StoresScript.WARDROBE[tab]
	var ids := items.keys()
	var has_fabric := tab in ["top", "bottom"]
	var top := 158.0
	var bottom := s.y - (210.0 if has_fabric else 148.0)
	var rh := minf(64.0, (bottom - top) / maxf(1.0, float(ids.size())) - 6.0)
	for i in ids.size():
		var id: String = ids[i]
		var it: Dictionary = items[id]
		var k := clampf((_t - i * 0.03) / 0.18, 0.0, 1.0)
		var r := Rect2(24 - (1.0 - k) * 32, top + i * (rh + 6), pw - 48, rh)
		var on := id == sel
		UIKit.panel(self, r, 12, UIKit.GOLD if on else UIKit.GOLD_DARK,
			UIKit.CARD if on else UIKit.PANEL, 2)
		# Swatch
		var sw := Rect2(r.position + Vector2(10, 10), Vector2(rh - 20, rh - 20))
		draw_rect(sw, it.get("swatch", Color.WHITE))
		draw_rect(Rect2(sw.position + Vector2(sw.size.x - 10, 0), Vector2(10, sw.size.y)), it.get("accent", UIKit.GOLD))
		var tx: float = r.position.x + rh + 6.0
		UIKit.text(self, UIKit.bold(), Vector2(tx, r.position.y + rh * 0.64), it["name"], int(rh * 0.44), Color.WHITE)
		var tag: String = ""
		var col := Color(1, 1, 1, 0.82)
		var equipped := StoresScript.is_equipped(tab, id)
		var owned := StoresScript.owns_item(tab, id)
		if equipped:
			tag = "ON" if tab == "acc" else "WEARING"
			col = UIKit.GOLD
		elif owned:
			tag = "OFF" if tab == "acc" else "OWNED"
			col = Color(0.5, 1, 0.6)
		else:
			tag = "FREE" if int(it["price"]) == 0 else "₹" + stores.fr.controls._fmt_inr(int(it["price"]))
			if int(it["price"]) > stores.fr.money:
				col = Color(1, 0.45, 0.4)
		UIKit.text(self, UIKit.bold(), Vector2(r.position.x, r.position.y + rh * 0.64), tag, int(rh * 0.38), col, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 16)
		_btns["sel_" + id] = r

	# Fabric / colour swatches for TOP & BOTTOM
	if has_fabric:
		var w := StoresScript.wardrobe_state()
		var cur_style := str(w.get(tab + "_style", "default"))
		var fy := s.y - 196.0
		UIKit.text(self, UIKit.ui(), Vector2(26, fy + 26), "FABRIC:", 20, Color(0.9, 0.85, 0.7))
		var f_ids: Array = ["default"] + StoresScript.OUTFITS.keys()
		var x0 := 104.0
		var sw_w := minf(46.0, (pw - x0 - 24 - (f_ids.size() - 1) * 5.0) / f_ids.size())
		for fi in f_ids.size():
			var fid: String = f_ids[fi]
			var fr_rect := Rect2(x0 + fi * (sw_w + 5.0), fy, sw_w, 36)
			var is_cur := fid == cur_style
			var sw_col: Color = Color(0.32, 0.30, 0.34) if fid == "default" else StoresScript.OUTFITS[fid]["suit"]
			draw_rect(fr_rect, sw_col)
			var border := UIKit.GOLD if is_cur else (Color(0.5, 0.9, 0.6) if (fid == "default" or StoresScript.owns(fid)) else Color(0.35, 0.35, 0.35))
			draw_rect(fr_rect, border, false, 3.0 if is_cur else 1.5)
			if fid == "default":
				UIKit.text(self, UIKit.bold(), fr_rect.position + Vector2(0, 25), "DEF", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, sw_w)
			_btns["fab_" + fid] = fr_rect

	# Info + action button
	var it2: Dictionary = items.get(sel, {})
	if it2.is_empty():
		return
	UIKit.text(self, UIKit.ui(), Vector2(26, s.y - 116), it2["info"], 23, Color(1, 1, 1, 0.78))
	var br := Rect2(24, s.y - 90, pw - 48, 68)
	var eq2 := StoresScript.is_equipped(tab, sel)
	var own2 := StoresScript.owns_item(tab, sel)
	var label: String = ""
	var enabled := true
	if own2:
		if tab == "acc":
			label = "REMOVE" if eq2 else "WEAR"
		else:
			label = "WEARING" if eq2 else "WEAR"
			enabled = not eq2
	else:
		label = "BUY  ₹" + stores.fr.controls._fmt_inr(int(it2["price"]))
		enabled = stores.fr.money >= int(it2["price"])
	UIKit.rect_button(self, br, label, enabled)
	_btns["act"] = br
	# Hint on right side
	UIKit.text(self, UIKit.ui(), Vector2(pw, s.y - 26), "DRAG TO ROTATE SHERU  •  %d TRIS" % StoresScript.dressed_tris(stores.fr.player.model), 20, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, s.x - pw)


func _draw_khana(s: Vector2, pw: float) -> void:
	var items: Dictionary = StoresScript.FOOD
	var ids := items.keys()
	var top := 118.0
	var bottom := s.y - 150.0
	var rh := minf(66.0, (bottom - top) / ids.size() - 6.0)
	for i in ids.size():
		var id: String = ids[i]
		var it: Dictionary = items[id]
		var k := clampf((_t - i * 0.04) / 0.2, 0.0, 1.0)
		var r := Rect2(24 - (1.0 - k) * 40, top + i * (rh + 6), pw - 48, rh)
		var on := id == sel
		UIKit.panel(self, r, 12, UIKit.GOLD if on else UIKit.GOLD_DARK, UIKit.CARD if on else UIKit.PANEL, 2)
		_food_icon(id, r.position + Vector2(rh * 0.5 + 6, rh * 0.5), rh * 0.36)
		var tx: float = r.position.x + rh + 8.0
		UIKit.text(self, UIKit.bold(), Vector2(tx, r.position.y + rh * 0.62), it["name"], int(rh * 0.46), Color.WHITE)
		var col := Color(1, 1, 1, 0.8) if stores.fr.money >= int(it["price"]) else Color(1, 0.45, 0.4)
		var tag: String = "FREE" if int(it["price"]) == 0 else "₹" + stores.fr.controls._fmt_inr(int(it["price"]))
		UIKit.text(self, UIKit.bold(), Vector2(r.position.x, r.position.y + rh * 0.62), tag, int(rh * 0.4), col, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 18)
		_btns["sel_" + id] = r
	var it2: Dictionary = items.get(sel, {})
	if it2.is_empty():
		return
	var info := "+%d%% HEALTH%s" % [int(it2["heal"] * 100), ("   •   +20%% SPEED %d SEC" % int(it2["boost"])) if it2["boost"] > 0.0 else ""]
	UIKit.text(self, UIKit.ui(), Vector2(28, s.y - 112), info, 26, Color(1, 1, 1, 0.75))
	var br := Rect2(24, s.y - 92, pw - 48, 72)
	var label: String = "KHAO  ₹" + stores.fr.controls._fmt_inr(int(it2["price"]))
	UIKit.rect_button(self, br, label, stores.fr.money >= int(it2["price"]))
	_btns["act"] = br


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var pw := get_viewport_rect().size.x * 0.5
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed:
			if event.position.x > pw:
				_dragging = true
				_last_drag_x = event.position.x
			else:
				for id: String in _btns:
					if (_btns[id] as Rect2).has_point(event.position):
						_tap(id)
						break
		else:
			_dragging = false
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		if _dragging and stores.fr.player and stores.fr.player.model:
			var dx: float = event.position.x - _last_drag_x
			_last_drag_x = event.position.x
			stores.fr.player.model.rotation.y += dx * 0.012
		get_viewport().set_input_as_handled()


func _tap(id: String) -> void:
	Audio.sfx("click", -6.0)
	if id == "close":
		close()
	elif id.begins_with("tab_"):
		_select_tab(id.trim_prefix("tab_"))
	elif id.begins_with("sel_"):
		sel = id.trim_prefix("sel_")
		if kind == "kapda" and StoresScript.owns_item(tab, sel) and tab != "acc":
			stores.equip_item(tab, sel)
	elif id.begins_with("fab_"):
		stores.set_fabric(tab, id.trim_prefix("fab_"))
	elif id == "act":
		if kind == "kapda":
			if StoresScript.owns_item(tab, sel):
				stores.equip_item(tab, sel)
			else:
				stores.buy_item(tab, sel)
		else:
			stores.eat(sel)


## Small procedural food icons (no emoji / no image assets), UIKit gold-on-dark style.
func _food_icon(id: String, c: Vector2, r: float) -> void:
	var gold := UIKit.GOLD
	var brown := Color(0.55, 0.3, 0.12)
	var crust := Color(0.92, 0.66, 0.28)
	match id:
		"chai":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55, -r * 0.5), c + Vector2(r * 0.55, -r * 0.5), c + Vector2(r * 0.4, r * 0.8), c + Vector2(-r * 0.4, r * 0.8)]), Color(1, 1, 1, 0.25))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.15), c + Vector2(r * 0.5, -r * 0.15), c + Vector2(r * 0.4, r * 0.75), c + Vector2(-r * 0.4, r * 0.75)]), brown)
			for k in 2:
				draw_arc(c + Vector2(-r * 0.2 + k * r * 0.4, -r * 0.9), r * 0.18, PI * 0.5, PI * 1.5, 6, Color(1, 1, 1, 0.5), 2.0)
		"samosa":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.85), c + Vector2(r * 0.9, r * 0.7), c + Vector2(-r * 0.9, r * 0.7)]), crust)
			draw_polyline(PackedVector2Array([c + Vector2(0, -r * 0.85), c + Vector2(0, r * 0.7)]), Color(0.7, 0.45, 0.15), 2.0)
		"vadapav":
			draw_circle(c + Vector2(0, -r * 0.2), r * 0.75, Color(0.95, 0.75, 0.45))
			draw_rect(Rect2(c + Vector2(-r * 0.8, -r * 0.05), Vector2(r * 1.6, r * 0.3)), Color(0.85, 0.55, 0.15))
			draw_rect(Rect2(c + Vector2(-r * 0.75, r * 0.2), Vector2(r * 1.5, r * 0.12)), Color(0.3, 0.6, 0.25))
			draw_rect(Rect2(c + Vector2(-r * 0.7, r * 0.32), Vector2(r * 1.4, r * 0.35)), Color(0.95, 0.75, 0.45))
		"thali":
			draw_circle(c, r, Color(0.78, 0.8, 0.82))
			draw_circle(c, r * 0.82, Color(0.62, 0.64, 0.66))
			for k in 4:
				var a := k * TAU / 4.0 - PI / 4.0
				draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.5, r * 0.24, [Color(0.95, 0.75, 0.2), Color(0.85, 0.3, 0.1), Color(0.35, 0.6, 0.25), Color(0.98, 0.95, 0.88)][k])
		"biryani":
			draw_circle(c + Vector2(0, -r * 0.1), r * 0.62, Color(0.98, 0.86, 0.55))
			draw_rect(Rect2(c + Vector2(-r * 0.85, -r * 0.05), Vector2(r * 1.7, r * 0.8)), Color(0.45, 0.25, 0.12))
			draw_rect(Rect2(c + Vector2(-r * 0.95, -r * 0.12), Vector2(r * 1.9, r * 0.16)), gold)
		"feast":
			draw_circle(c + Vector2(0, r * 0.25), r * 0.8, gold)
			draw_circle(c + Vector2(0, r * 0.25), r * 0.6, Color(0.85, 0.6, 0.15))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.6, -r * 0.2), c + Vector2(-r * 0.6, -r * 0.85), c + Vector2(-r * 0.3, -r * 0.5), c + Vector2(0, -r * 0.95), c + Vector2(r * 0.3, -r * 0.5), c + Vector2(r * 0.6, -r * 0.85), c + Vector2(r * 0.6, -r * 0.2)]), Color(1, 0.88, 0.35))
