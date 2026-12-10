extends Control

signal chosen(id: String)

const K := preload("res://scripts/ui_kit.gd")

var _down := ""
var _t := 0.0
var _reset_armed := 0.0


func _vs() -> Vector2:
	return get_viewport_rect().size


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _slide(i: int) -> float:   # buttons slide in from the right one after another
	var k := clampf((_t - 0.25 - i * 0.09) / 0.35, 0.0, 1.0)
	return (1.0 - pow(1.0 - k, 3)) - 1.0


func _buttons() -> Dictionary:
	var s := _vs()
	var x := s.x * 0.52
	var w := s.x * 0.42
	var off := func(i: int) -> float: return -_slide(i) * s.x * 0.5
	return {
		"freeroam": Rect2(x + off.call(0), s.y * 0.4, w, 96),
		"story": Rect2(x + off.call(1), s.y * 0.4 + 116, w, 84),
		"intro": Rect2(x + off.call(2), s.y * 0.4 + 220, w * 0.48, 64),
		"reset": Rect2(x + w * 0.52 + off.call(3), s.y * 0.4 + 220, w * 0.48, 64),
	}


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var b := _buttons()
		if event.pressed:
			for id in b:
				if (b[id] as Rect2).grow(6).has_point(event.position):
					_down = id
		elif _down != "":
			var id := _down
			_down = ""
			if (b[id] as Rect2).grow(20).has_point(event.position):
				if id == "reset" and _reset_armed <= 0.0:
					_reset_armed = 3.0
				else:
					_reset_armed = 0.0
					chosen.emit(id)


func _process(delta: float) -> void:
	_t += delta
	_reset_armed = maxf(0.0, _reset_armed - delta)
	queue_redraw()


func _draw() -> void:
	var s := _vs()
	# right-side dark gradient for readability
	for i in 12:
		var x := s.x * (0.42 + i * 0.05)
		draw_rect(Rect2(x, 0, s.x * 0.05 + 1, s.y), Color(0, 0, 0, 0.06 * i))
	var x0 := s.x * 0.52
	var w := s.x * 0.42
	# gold dust drifting up
	for i in 26:
		var fx := fposmod(i * 0.381, 1.0)
		var fy := fposmod(i * 0.617 - _t * (0.03 + fposmod(i * 0.13, 0.04)), 1.0)
		draw_circle(Vector2(s.x * (0.45 + fx * 0.55), s.y * fy), 1.5 + fposmod(i * 0.7, 2.5), Color(1, 0.8, 0.35, 0.25 + 0.2 * sin(_t * 2 + i)))
	# title: pop in, float, shine band sweeping across, trophy on top
	var pop := 1.0 + maxf(0.0, 0.5 - _t) * 0.3
	var fl := sin(_t * 1.6) * 4.0
	var ty := s.y * 0.235 + fl
	K.icon(self, "\uea23", Vector2(x0 + w / 2, ty - 120), 48, K.GOLD)
	K.text(self, K.bold(), Vector2(x0, ty), "SHERU", int(150 * pop), K.GOLD, HORIZONTAL_ALIGNMENT_CENTER, w, 10)
	var sweep := fposmod(_t * 0.35, 1.6) - 0.3   # 0..1 across the word, then a pause
	if sweep > 0.0 and sweep < 1.0:
		var sx := x0 + w * 0.2 + w * 0.6 * sweep
		draw_rect(Rect2(sx - 10, ty - 110, 20, 118), Color(1, 1, 0.9, 0.16))
		draw_rect(Rect2(sx - 3, ty - 110, 6, 118), Color(1, 1, 1, 0.22))
	K.text(self, K.bold(), Vector2(x0, ty + 62), "KHOON KA TAAJ", 58, K.RED, HORIZONTAL_ALIGNMENT_CENTER, w, 6)
	K.text(self, K.ui(), Vector2(x0, ty + 100), "Raised under one roof... but only one can wear the crown.", 26, Color(1, 1, 1, 0.65), HORIZONTAL_ALIGNMENT_CENTER, w)
	_draw_world_strip(Rect2(x0, s.y - 96, w, 70))

	var b := _buttons()
	var st := Game.stage
	var total := Campaign.STAGES.size()
	var sub := "Chapter %d  •  Stage %d/%d" % [Campaign.STAGES[mini(st, total - 1)].get("chapter", 1), mini(st + 1, total), total] if st < total else "Chapter 2 complete!"
	if not Game.intro_seen:
		sub = "Start the story"
	K.rect_button(self, b["freeroam"], "OPEN WORLD", true, _down == "freeroam", "The Singh family life  •  never ends", K.IC_PLAY)
	K.rect_button(self, b["story"], "FIGHT MODE", false, _down == "story", sub, K.IC_FIST)
	K.rect_button(self, b["intro"], "WATCH INTRO", false, _down == "intro", "", K.IC_REPLAY)
	K.rect_button(self, b["reset"], "SURE?" if _reset_armed > 0.0 else "NEW GAME", false, _down == "reset", "", K.IC_REPLAY)

	# Wallet + level
	var wr := Rect2(24, 24, 300, 56)
	K.panel(self, wr, 28, K.GOLD, K.PANEL, 2)
	draw_circle(wr.position + Vector2(28, 28), 21, K.GOLD)
	K.icon(self, K.IC_WALLET, wr.position + Vector2(28, 28), 24, K.INK)
	K.text(self, K.bold(), wr.position + Vector2(60, 44), "₹ %d" % Game.coins, 42, K.GOLD_LIGHT)
	K.text(self, K.bold(), wr.position + Vector2(200, 44), "LVL %d" % Game.level(), 34, Color.WHITE)
	K.text(self, K.ui(), Vector2(24, s.y - 24), "v%s" % ProjectSettings.get_setting("application/config/version", "0.24.0"), 20, Color(1, 1, 1, 0.35))


## TERI DUNIYA: progress chips (cars, Zara, addas, stories).
func _draw_world_strip(r: Rect2) -> void:
	var named := 0
	for k in preload("res://scripts/car.gd").KINDS:
		if preload("res://scripts/car.gd").KINDS[k]["name"] != "":
			named += 1
	var zara_lvl := "-"
	if Game.zara.get("met", false):
		var d: int = Game.zara.get("dil", 0)
		zara_lvl = "SOULMATES" if d >= 80 else ("CRUSH" if d >= 50 else ("BEST FRIEND" if d >= 25 else "FRIEND"))
	var stories := 0
	for k in Game.story_progress:
		stories += 1
	var chips := [["\ue531", "GARAGE", "%d / %d" % [Game.garage.size() + 4, named]], ["\ue87d", "ZARA", zara_lvl],
		["\ue153", "HIDEOUTS", "%d / 3" % Game.turfs.size()], ["\ue666", "MISSIONS", str(stories)]]
	var cw := (r.size.x - 3 * 10) / 4.0
	for i in chips.size():
		var k := clampf((_t - 0.7 - i * 0.08) / 0.3, 0.0, 1.0)
		var c := Rect2(r.position.x + i * (cw + 10), r.position.y + (1.0 - k) * 40, cw, r.size.y)
		K.panel(self, c, 14, K.GOLD_DARK, Color(0.06, 0.05, 0.04, 0.85 * k), 2)
		K.icon(self, chips[i][0], c.position + Vector2(28, r.size.y / 2), 30, Color(K.GOLD, k))
		K.text(self, K.ui(), c.position + Vector2(52, 28), chips[i][1], 18, Color(1, 1, 1, 0.6 * k))
		var vs := 26 if chips[i][2].length() <= 9 else 20   # long values (BEST FRIEND) fit the chip
		K.text(self, K.bold(), c.position + Vector2(52, 58), chips[i][2], vs, Color(K.GOLD_LIGHT, k), HORIZONTAL_ALIGNMENT_LEFT, cw - 58)
