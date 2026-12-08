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


func _buttons() -> Dictionary:
	var s := _vs()
	var x := s.x * 0.52
	var w := s.x * 0.42
	return {
		"story": Rect2(x, s.y * 0.42, w, 96),
		"freeroam": Rect2(x, s.y * 0.42 + 116, w, 84),
		"intro": Rect2(x, s.y * 0.42 + 220, w * 0.48, 64),
		"reset": Rect2(x + w * 0.52, s.y * 0.42 + 220, w * 0.48, 64),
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
	var pop := 1.0 + maxf(0.0, 0.5 - _t) * 0.3
	K.text(self, K.bold(), Vector2(x0, s.y * 0.2), "SHERU", int(150 * pop), K.GOLD, HORIZONTAL_ALIGNMENT_CENTER, w, 10)
	K.text(self, K.bold(), Vector2(x0, s.y * 0.2 + 62), "KHOON KA TAAJ", 58, K.RED, HORIZONTAL_ALIGNMENT_CENTER, w, 6)
	K.text(self, K.ui(), Vector2(x0, s.y * 0.2 + 100), "Ek hi ghar mein pale... par taaj sirf ek ke sar pe hoga.", 26, Color(1, 1, 1, 0.65), HORIZONTAL_ALIGNMENT_CENTER, w)

	var b := _buttons()
	var st := Game.stage
	var total := Campaign.STAGES.size()
	var sub := "Chapter 1  •  Stage %d/%d" % [mini(st + 1, total), total] if st < total else "Chapter 1 complete!"
	if not Game.intro_seen:
		sub = "Kahani shuru karo"
	K.rect_button(self, b["story"], "STORY MODE", true, _down == "story", sub, K.IC_FIST)
	K.rect_button(self, b["freeroam"], "FREE ROAM", false, _down == "freeroam", "Royal Heights ghoomo", K.IC_PLAY)
	K.rect_button(self, b["intro"], "INTRO DEKHO", false, _down == "intro", "", K.IC_REPLAY)
	K.rect_button(self, b["reset"], "PAKKA?" if _reset_armed > 0.0 else "NAYA GAME", false, _down == "reset", "", K.IC_REPLAY)

	# Wallet + level
	var wr := Rect2(24, 24, 300, 56)
	K.panel(self, wr, 28, K.GOLD, K.PANEL, 2)
	draw_circle(wr.position + Vector2(28, 28), 21, K.GOLD)
	K.icon(self, K.IC_WALLET, wr.position + Vector2(28, 28), 24, K.INK)
	K.text(self, K.bold(), wr.position + Vector2(60, 44), "₹ %d" % Game.coins, 42, K.GOLD_LIGHT)
	K.text(self, K.bold(), wr.position + Vector2(200, 44), "LVL %d" % Game.level(), 34, Color.WHITE)
	K.text(self, K.ui(), Vector2(24, s.y - 24), "v0.5.1 prototype", 20, Color(1, 1, 1, 0.35))
