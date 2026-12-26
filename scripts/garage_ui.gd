extends Control
## MERI GAADIYAN: full-screen garage + showroom. Left: car list with tabs; centre: the car turning on a gold turntable
## (own SubViewport world, drag to spin) with paint swatches; right: stats + KHAREEDO / TEST DRIVE (AD) / CHALAO.
## Opened from the HUD (showroom, home garage, pause menu); the game is paused while it is open.
## Layout is computed from the screen size (no hand-placed buttons), so nothing overlaps on wide phones.

signal action(id: String, kind: String, arg: int)   # buy / test / drive / paint, handled by freeroam
signal closed

const CarScript := preload("res://scripts/car.gd")
const TABS := ["ALL", "MINE", "SHOWROOM", "HIDDEN"]
const HINTS := {"sonesher": "Something shines near the docks...", "bhoot": "The far north-east corner of the city...", "barfani": "South-west, the corner above the beach..."}
const PINK := Color(1, 0.45, 0.7)

var kinds: Array = []          # the list in the current tab
var sel := ""
var tab := 0
var forsale: Array = []        # kinds on sale in the showroom (set by freeroam)
var _scroll := 0.0
var _drag_from := Vector2.ZERO
var _drag_scroll := 0.0
var _drag_list := false
var _drag_spin := false
var _spin := 0.0
var _vp: SubViewport
var _pivot: Node3D
var _model: Node3D
var _paint_mats: Array = []
var _btns := {}                # id -> Rect2, rebuilt every draw


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp = SubViewport.new()
	_vp.size = Vector2i(640, 520)
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_2X
	add_child(_vp)
	var cam := Camera3D.new()
	cam.position = Vector3(5.2, 2.3, 5.2)
	cam.fov = 40
	_vp.add_child(cam)
	cam.look_at(Vector3(0, 0.6, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	sun.light_energy = 1.4
	_vp.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.72, 0.7)
	env.ambient_light_energy = 0.7
	var sky := Sky.new()   # chrome / gold need something to reflect (background stays clear)
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.35, 0.5, 0.75)
	sm.sky_horizon_color = Color(0.95, 0.85, 0.7)
	sm.ground_bottom_color = Color(0.25, 0.2, 0.15)
	sm.ground_horizon_color = Color(0.8, 0.65, 0.4)
	sky.sky_material = sm
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)
	var disc := CylinderMesh.new()
	disc.top_radius = 3.2
	disc.bottom_radius = 3.3
	disc.height = 0.12
	disc.radial_segments = 48
	var stage := Node3D.new()
	_vp.add_child(stage)
	Beast.part(stage, disc, Color(0.05, 0.3, 0.36), Vector3(0, -0.06, 0), Vector3.ONE, Vector3.ZERO, 0.25, 0.7)
	visible = false


func open(start_tab: int) -> void:
	tab = start_tab
	_refresh()
	visible = true
	get_tree().paused = true


func close() -> void:
	visible = false
	get_tree().paused = false
	closed.emit()


func _refresh() -> void:
	kinds = []
	for k in CarScript.KINDS:
		var sp: Dictionary = CarScript.KINDS[k]
		if sp["name"] == "" or k.begins_with("traffic") or sp.has("steal") and not ResourceLoader.exists(CarScript.glb(k)):
			continue
		var mine := _owned(k)
		var show: bool = [true, mine, k in forsale or mine and sp.has("price"), sp.get("hidden", false)][tab]
		if show:
			kinds.append(k)
	_scroll = 0.0
	if not sel in kinds:
		_select(kinds[0] if kinds.size() > 0 else "")
	queue_redraw()


func _owned(k: String) -> bool:
	return Game.garage.has(k) or not (CarScript.KINDS[k].has("price") or CarScript.KINDS[k].get("hidden", false))


func _select(k: String) -> void:
	sel = k
	if _model:
		_model.queue_free()
		_model = null
	_paint_mats = []
	if k == "":
		return
	_model = load(CarScript.glb(k)).instantiate()
	CarScript.wrap_model(_model, k)
	_pivot.add_child(_model)
	var locked_hidden: bool = CarScript.KINDS[k].get("hidden", false) and not _owned(k) and not k in forsale   # on sale in the showroom = shown
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			var sm := mesh.surface_get_material(si)
			if locked_hidden:   # silhouette until found
				(mi as MeshInstance3D).material_overlay = null
				var dark := StandardMaterial3D.new()
				dark.albedo_color = Color(0.02, 0.02, 0.025)
				(mi as MeshInstance3D).set_surface_override_material(si, dark)
			elif sm and sm.resource_name == "Paint":
				var own: StandardMaterial3D = CarScript.lacquer(sm)
				(mi as MeshInstance3D).set_surface_override_material(si, own)
				_paint_mats.append(own)
			else:
				(mi as MeshInstance3D).set_surface_override_material(si, CarScript.showroom(sm))
	if Game.paint.has(k):
		_preview_paint(int(Game.paint[k]))


func _preview_paint(i: int) -> void:
	for pm in _paint_mats:
		CarScript.apply_paint(pm, i)


func _process(delta: float) -> void:
	if not visible:
		return
	if not _drag_spin:
		_spin += delta * 0.5
	_pivot.rotation.y = _spin
	queue_redraw()


# ---------------------------------------------------------------- layout
func _vs() -> Vector2:
	return get_viewport_rect().size


func _cols() -> Array:
	var s := _vs()
	var pad := 24.0
	var left := Rect2(pad, 110, s.x * 0.26, s.y - 134)
	var right := Rect2(s.x - s.x * 0.27 - pad, 110, s.x * 0.27, s.y - 134)
	var mid := Rect2(left.end.x + pad, 110, right.position.x - left.end.x - pad * 2, s.y - 134)
	return [left, mid, right]


# ---------------------------------------------------------------- draw
func _draw() -> void:
	if not visible:
		return
	_btns = {}
	var s := _vs()
	draw_rect(Rect2(Vector2.ZERO, s), Color(UIKit.NIGHT, 0.97))
	UIKit.text(self, UIKit.bold(), Vector2(28, 62), "MY GARAGE", 52, UIKit.GOLD)
	UIKit.text(self, UIKit.ui(), Vector2(30, 92), "%d cars owned" % Game.garage.size(), 24, Color(1, 1, 1, 0.6))
	# tabs
	var tx := s.x * 0.36
	for i in TABS.size():
		var r := Rect2(tx + i * 150, 34, 140, 48)
		UIKit.panel(self, r, 12, UIKit.GOLD if i == tab else UIKit.GOLD_DARK, UIKit.GOLD if i == tab else UIKit.PANEL, 2)
		UIKit.text(self, UIKit.bold(), r.position + Vector2(0, 36), TABS[i], 28, UIKit.INK if i == tab else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		_btns["tab_%d" % i] = r
	var close := Rect2(s.x - 80, 30, 56, 56)
	draw_circle(close.get_center(), 28, UIKit.RED)
	UIKit.text(self, UIKit.bold(), close.position + Vector2(0, 42), "X", 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 56)
	_btns["close"] = close
	var cols := _cols()
	_draw_list(cols[0])
	if sel != "":
		_draw_stage(cols[1])
		_draw_info(cols[2])


func _draw_list(r: Rect2) -> void:
	UIKit.panel(self, r, 16)
	var row_h := 88.0
	var max_scroll := maxf(0.0, kinds.size() * (row_h + 8) - r.size.y + 16)
	_scroll = clampf(_scroll, 0.0, max_scroll)
	for i in kinds.size():
		var k: String = kinds[i]
		var sp: Dictionary = CarScript.KINDS[k]
		var y := r.position.y + 8 + i * (row_h + 8) - _scroll
		if y + row_h < r.position.y or y > r.end.y:
			continue
		var card := Rect2(r.position.x + 8, y, r.size.x - 16, row_h)
		var mine := _owned(k)
		var hidden_locked: bool = sp.get("hidden", false) and not mine and not k in forsale
		UIKit.panel(self, card, 12, UIKit.GOLD if k == sel else UIKit.GOLD_DARK, UIKit.CARD if k == sel else UIKit.PANEL, 2 if k == sel else 1)
		var th := Rect2(card.position + Vector2(6, 6), Vector2(122, 76))   # studio thumbnail (tools/car_thumbs.gd)
		draw_rect(th, Color(1, 1, 1, 0.04))
		var tp := "res://assets/ui/cars/%s.png" % k
		var tex := _thumb(k)
		if tex:
			draw_texture_rect(tex, th, false, Color(0, 0, 0, 0.9) if hidden_locked else Color.WHITE)
		if Game.paint.has(k) and not hidden_locked:   # current paint chip
			draw_circle(th.position + Vector2(10, 10), 7, CarScript.PAINTS[int(Game.paint[k])][1])
		UIKit.text(self, UIKit.bold(), card.position + Vector2(136, 40), "???" if hidden_locked else sp["name"], 28, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 140)
		var tag := "OWNED" if mine else ("HIDDEN CAR" if hidden_locked else CarScript.price_text(sp.get("price", 0)))
		UIKit.text(self, UIKit.ui(), card.position + Vector2(136, 72), tag, 24, Color(0.5, 1, 0.6) if mine else (PINK if hidden_locked else UIKit.GOLD_LIGHT))
		_btns["car_" + k] = card.intersection(r)


var _thumbs := {}


## Car thumbnail as a plain ImageTexture (cached once).
func _thumb(k: String) -> Texture2D:
	if not _thumbs.has(k):
		var tp := "res://assets/ui/cars/%s.png" % k
		_thumbs[k] = ImageTexture.create_from_image((load(tp) as Texture2D).get_image()) if ResourceLoader.exists(tp) else null
	return _thumbs[k]


func _draw_stage(r: Rect2) -> void:
	var tex := _vp.get_texture()
	var h := r.size.y - 120
	var w := minf(r.size.x, h * 640.0 / 520.0)
	var img := Rect2(r.position.x + (r.size.x - w) / 2.0, r.position.y, w, w * 520.0 / 640.0)
	draw_texture_rect(tex, img, false)
	_btns["stage"] = img
	var sp: Dictionary = CarScript.KINDS[sel]
	var can_paint := _owned(sel) and not _paint_mats.is_empty()
	if can_paint:   # paint swatches row
		var n := CarScript.PAINTS.size()
		var size := minf(44.0, (r.size.x - 20) / n - 6)
		var x0 := r.position.x + (r.size.x - n * (size + 6)) / 2.0
		var y := img.end.y + 18
		var cur := int(Game.paint.get(sel, 0))
		for i in n:
			var c := Vector2(x0 + i * (size + 6) + size / 2, y + size / 2)
			draw_circle(c, size / 2 + (4 if i == cur else 1), UIKit.GOLD if i == cur else Color(1, 1, 1, 0.3))
			draw_circle(c, size / 2, CarScript.PAINTS[i][1])
			if not CarScript.paint_unlocked(i):   # premium finish: one ad unlocks it for every car
				draw_circle(c, size / 2, Color(0, 0, 0, 0.55))
				UIKit.icon(self, "\ue897", c, int(size * 0.6), Color.WHITE)
			_btns["paint_%d" % i] = Rect2(c - Vector2(size, size) / 2, Vector2(size, size))
		UIKit.text(self, UIKit.ui(), Vector2(r.position.x, y + size + 30), "PAINT: " + CarScript.paint_name(cur) + "   •   lock = watch one ad, unlocked forever", 24, UIKit.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	elif sp.get("hidden", false) and not _owned(sel):
		UIKit.text(self, UIKit.bold(), Vector2(r.position.x, img.end.y + 40), "HINT: " + HINTS.get(sel, "%s Take it and lose his gang." % ("Bhalu Sardar keeps it in the shed beside BHALU GARAGE, Bhalu Gaon." if sp.has("wrap") else "Naagraj keeps it in the shed beside SAAP GARAGE, Shapua.")), 28, PINK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	else:
		UIKit.text(self, UIKit.ui(), Vector2(r.position.x, img.end.y + 40), "Buy it or take a TEST DRIVE  •  drag to spin the car", 24, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw_info(r: Rect2) -> void:
	UIKit.panel(self, r, 16)
	var sp: Dictionary = CarScript.KINDS[sel]
	var mine := _owned(sel)
	var hidden_locked: bool = sp.get("hidden", false) and not mine and not sel in forsale
	var x := r.position.x + 20
	var y := r.position.y + 52
	UIKit.text(self, UIKit.bold(), Vector2(x, y), "???" if hidden_locked else sp["name"], 44, UIKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40)
	y += 40
	UIKit.text(self, UIKit.ui(), Vector2(x, y), "OWNED" if mine else ((("Steal it from BHALU GARAGE" if sp.has("wrap") else "Steal it from SAAP GARAGE") if sp.has("steal") else "Hidden somewhere in the city") if hidden_locked else CarScript.price_text(sp.get("price", 0))), 28, Color(0.5, 1, 0.6) if mine else UIKit.GOLD_LIGHT)
	y += 28
	var stats := [["TOP SPEED", sp["speed"] / 70.0, "%d KM/H" % int(sp["speed"] * 3.6)],
		["ACCELERATION", clampf((sp["speed"] - 20.0) / 50.0, 0.1, 1.0), ""],
		["HANDLING", clampf(sp["turn"] / 3.1, 0.1, 1.0), ""],
		["NITRO", 1.0 if sp.has("price") or sp.get("hidden", false) else 0.7, ""]]
	for st in stats:
		y += 46
		UIKit.text(self, UIKit.ui(), Vector2(x, y), st[0], 24, Color(1, 1, 1, 0.75))
		UIKit.text(self, UIKit.bold(), Vector2(x, y), st[2], 24, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 40)
		UIKit.bar(self, Rect2(x, y + 8, r.size.x - 40, 14), 0.0 if hidden_locked else st[1], UIKit.GOLD)
	# actions (stacked from the bottom)
	var bw := r.size.x - 40
	var by := r.end.y - 20 - 64
	var acts := []
	if mine:
		acts.append(["drive", "DRIVE", true])
	elif not hidden_locked and sel in forsale:
		acts.append(["buy", "BUY  " + CarScript.price_text(sp.get("price", 0)).replace("CRORE", "CR"), true])
		acts.append(["test", "TEST DRIVE (AD)", false])
		if Game.cards > 0:   # car card (starter pack): this car free
			acts.append(["card", "USE CAR CARD  •  %d LEFT" % Game.cards, true])
		elif Shop.can_buy_starter():
			acts.append(["pack", "STARTER PACK %s  •  3 CAR CARDS" % Shop.price, false])
	for a in acts:
		var br := Rect2(x, by, bw, 64)
		UIKit.rect_button(self, br, a[1], a[2])
		_btns["act_" + a[0]] = br
		by -= 76


# ---------------------------------------------------------------- input
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		var pressed: bool = event.pressed
		var pos: Vector2 = event.position
		if event is InputEventMouseButton and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if pressed:
				_scroll += -60.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 60.0
			get_viewport().set_input_as_handled()
			return
		if pressed:
			_drag_from = pos
			_drag_scroll = _scroll
			_drag_list = _cols()[0].has_point(pos)
			_drag_spin = _btns.has("stage") and (_btns["stage"] as Rect2).has_point(pos)
		else:
			if pos.distance_to(_drag_from) < 14.0:
				_tap(pos)
			_drag_list = false
			_drag_spin = false
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		var pos: Vector2 = event.position
		if _drag_list:
			_scroll = _drag_scroll - (pos.y - _drag_from.y)
		elif _drag_spin:
			_spin += event.relative.x * 0.012
		get_viewport().set_input_as_handled()


func _tap(pos: Vector2) -> void:
	for id: String in _btns:
		if not (_btns[id] as Rect2).has_point(pos):
			continue
		if id == "close":
			close()
		elif id.begins_with("tab_"):
			tab = int(id.trim_prefix("tab_"))
			_refresh()
		elif id.begins_with("car_"):
			_select(id.trim_prefix("car_"))
		elif id.begins_with("paint_"):
			var i := int(id.trim_prefix("paint_"))
			if CarScript.paint_unlocked(i):
				_preview_paint(i)
				action.emit("paint", sel, i)
			else:   # rewarded ad, then apply
				var k := sel
				Ads.show_rewarded(func():
					Game.unlocked_paints.append(i)
					Game.save_game()
					_preview_paint(i)
					action.emit("paint", k, i)
					Cloud.track("paint_unlocks"))
		elif id.begins_with("act_"):
			var a := id.trim_prefix("act_")
			if a == "buy" or a == "card":
				action.emit(a, sel, 0)
				_refresh()
				_select(sel)
			elif a == "pack":
				Shop.buy_starter()
			else:
				action.emit(a, sel, 0)
				close()
		Audio.sfx("coin", -14.0)
		return
