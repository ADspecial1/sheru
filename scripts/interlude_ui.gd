extends Control

signal chosen(id: String)

const K := preload("res://scripts/ui_kit.gd")

var _down := ""
var _t := 0.0
var _flash_id := ""
var _flash_t := 0.0


func _vs() -> Vector2:
	return get_viewport_rect().size


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ended() -> bool:
	return Game.stage >= Campaign.STAGES.size()


func _left_rect() -> Rect2:
	var s := _vs()
	return Rect2(28, 112, s.x * 0.56 - 42, s.y - 236)


func _right_rect() -> Rect2:
	var s := _vs()
	return Rect2(s.x * 0.56, 112, s.x * 0.44 - 28, s.y - 236)


func _buttons() -> Dictionary:
	var s := _vs()
	var b := {}
	if _ended():
		b["menu"] = Rect2(s.x / 2 - 330, s.y - 110, 300, 80)
		b["freeroam"] = Rect2(s.x / 2 + 30, s.y - 110, 300, 80)
		return b
	b["menu"] = Rect2(28, s.y - 106, 220, 78)
	b["fight"] = Rect2(s.x - 380, s.y - 112, 352, 88)
	var rr := _right_rect()
	var row_h := (rr.size.y - 120) / 4.0
	var i := 0
	for k in Game.UPGRADES:
		b["buy_" + k] = Rect2(rr.end.x - 150, rr.position.y + 108 + i * row_h + row_h / 2 - 26, 130, 52)
		i += 1
	return b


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
				if id.begins_with("buy_"):
					var key := id.substr(4)
					if Game.up[key] < Game.MAX_UPGRADE and Game.coins >= Game.upgrade_cost(key):
						_flash_id = id
						_flash_t = 0.5
					else:
						_flash_id = "no_" + id
						_flash_t = 0.5
				chosen.emit(id)


func _process(delta: float) -> void:
	_t += delta
	_flash_t = maxf(0.0, _flash_t - delta)
	queue_redraw()


func _draw() -> void:
	var s := _vs()
	# Background: deep maroon to black with gold rays
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.06, 0.03, 0.03))
	for i in 10:
		var a := TAU * i / 10.0 + _t * 0.03
		var c := Vector2(s.x * 0.5, s.y * 1.2)
		draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a), sin(a)) * 2000, c + Vector2(cos(a + 0.12), sin(a + 0.12)) * 2000]), Color(1, 0.6, 0.2, 0.035))
	if _ended():
		_draw_ending()
		return
	var idx := Game.stage
	var st: Dictionary = Campaign.STAGES[idx]
	# Header
	K.text(self, K.ui(), Vector2(30, 40), "CHAPTER 1  •  BADLA KI SHURUAAT", 26, Color(1, 1, 1, 0.6))
	K.text(self, K.bold(), Vector2(30, 92), "STAGE %d/%d:  %s" % [idx + 1, Campaign.STAGES.size(), st["title"]], 56, K.RED if st.get("boss", false) else K.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
	# Stage progress pips
	for i in Campaign.STAGES.size():
		var p := Vector2(s.x - 360 + i * 56, 56)
		var done := i < idx
		var cur := i == idx
		draw_circle(p, 20, K.GOLD if done else (K.RED if cur else Color(0.2, 0.2, 0.22)))
		draw_arc(p, 20, 0, TAU, 24, K.GOLD, 2, true)
		if done:
			K.icon(self, K.IC_STAR, p, 24, K.INK)
		else:
			K.text(self, K.bold(), p + Vector2(-20, 11), str(i + 1), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 40)

	# Left: story + lineup
	var lr := _left_rect()
	K.panel(self, lr, 20, K.GOLD_DARK, Color(0, 0, 0, 0.55), 2)
	K.text(self, K.bold(), lr.position + Vector2(26, 46), "KAHANI", 34, K.GOLD)
	K.paragraph(self, K.ui(), lr.position + Vector2(26, 90), st["pre"], 30, Color(1, 1, 1, 0.92), lr.size.x - 52, 1.08)
	# Lineup
	var enemies: Array = st["enemies"]
	var ly := lr.end.y - 92
	K.text(self, K.bold(), Vector2(lr.position.x + 26, ly - 30), "DUSHMAN", 26, K.RED)
	var cell := (lr.size.x - 52) / 3.0
	for i in enemies.size():
		var e: Dictionary = enemies[i]
		var c := Vector2(lr.position.x + 26 + 36 + i * cell, ly + 26)
		K.portrait(self, c, 32, e.get("base", e["kind"]), K.RED if st.get("boss", false) else K.GOLD_DARK)
		K.text(self, K.bold(), c + Vector2(42, -2), e["name"], 22, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, cell - 84)
		K.text(self, K.ui(), c + Vector2(42, 22), "HP %d" % e["hp"], 20, Color(1, 1, 1, 0.6))

	# Right: Sheru + upgrades
	var rr := _right_rect()
	K.panel(self, rr, 20, K.GOLD, Color(0, 0, 0, 0.6), 2)
	K.portrait(self, rr.position + Vector2(62, 58), 40, "lion")
	K.text(self, K.bold(), rr.position + Vector2(116, 50), "SHERU  •  LVL %d" % Game.level(), 36, K.GOLD)
	var stats := Game.player_stats()
	K.text(self, K.ui(), rr.position + Vector2(116, 82), "HP %d   DMG x%.2f" % [stats["hp"], stats["dmg"]], 24, Color(1, 1, 1, 0.7))
	var wr := Rect2(rr.end.x - 200, rr.position.y + 22, 180, 50)
	K.panel(self, wr, 25, K.GOLD, K.PANEL, 2)
	K.text(self, K.bold(), wr.position + Vector2(0, 38), "₹ %d" % Game.coins, 38, K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, wr.size.x)
	var row_h := (rr.size.y - 120) / 4.0
	var i := 0
	var b := _buttons()
	for k in Game.UPGRADES:
		var u: Dictionary = Game.UPGRADES[k]
		var y := rr.position.y + 108 + i * row_h
		var ic := rr.position + Vector2(48, 108 + i * row_h + row_h / 2)
		draw_circle(ic, 26, K.PANEL)
		draw_arc(ic, 26, 0, TAU, 24, K.GOLD, 2, true)
		K.icon(self, u["icon"], ic, 30, K.GOLD)
		K.text(self, K.bold(), Vector2(rr.position.x + 88, y + row_h / 2 - 2), u["name"], 30, Color.WHITE)
		K.text(self, K.ui(), Vector2(rr.position.x + 88, y + row_h / 2 + 24), u["desc"], 22, Color(1, 1, 1, 0.55))
		var lvl: int = Game.up[k]
		for p in Game.MAX_UPGRADE:
			var pc := Vector2(rr.position.x + 230 + p * 24, y + row_h / 2 - 10)
			draw_circle(pc, 8, K.GOLD if p < lvl else Color(0.25, 0.25, 0.27))
		var maxed := lvl >= Game.MAX_UPGRADE
		var cost := Game.upgrade_cost(k)
		var afford := Game.coins >= cost
		var br: Rect2 = b["buy_" + k]
		var label := "MAX" if maxed else "₹%d" % cost
		if _flash_t > 0.0 and _flash_id == "no_buy_" + k:
			br = br.grow(sin(_flash_t * 40) * 3)
		K.rect_button(self, br, label, afford and not maxed, _down == "buy_" + k)
		if _flash_t > 0.0 and _flash_id == "buy_" + k:
			K.text(self, K.bold(), br.position + Vector2(-90, 36), "+1!", 34, Color(0.4, 1, 0.45, _flash_t * 2), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		i += 1

	K.rect_button(self, b["menu"], "MENU", false, _down == "menu", "", K.IC_HOME)
	var fr: Rect2 = b["fight"]
	var pulse := 1.0 + sin(_t * 5) * 0.02
	fr = Rect2(fr.get_center() - fr.size * pulse / 2, fr.size * pulse)
	K.rect_button(self, fr, "LADO!", true, _down == "fight", "", K.IC_FIST)


func _draw_ending() -> void:
	var s := _vs()
	K.icon(self, K.IC_TROPHY, Vector2(s.x / 2, 90), 90, K.GOLD)
	K.text(self, K.bold(), Vector2(0, 200), "CHAPTER 1 — KHATAM", 78, K.GOLD, HORIZONTAL_ALIGNMENT_CENTER, s.x, 6)
	var w := minf(1100.0, s.x - 120)
	var r := Rect2(s.x / 2 - w / 2, 236, w, s.y - 380)
	K.panel(self, r, 20, K.GOLD_DARK, Color(0, 0, 0, 0.6), 2)
	K.paragraph(self, K.ui(), r.position + Vector2(30, 56), Campaign.ENDING, 34, Color.WHITE, w - 60, 1.1)
	var b := _buttons()
	K.rect_button(self, b["menu"], "MENU", false, _down == "menu", "", K.IC_HOME)
	K.rect_button(self, b["freeroam"], "FREE ROAM", true, _down == "freeroam", "", K.IC_PLAY)
