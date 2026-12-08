extends Control
## Cinematic overlay: letterbox, typewriter subtitles, flashes, title cards, skip.

signal skip_pressed

const K := preload("res://scripts/ui_kit.gd")

var _who := ""
var _line := ""
var _line_t := 0.0
var _flash_col := Color.WHITE
var _flash_t := 0.0
var _flash_d := 1.0
var _card_a := ""
var _card_b := ""
var _card_t := 0.0
var _card_d := 0.0
var _title_t := -1.0
var _title_d := 0.0
var _time := 0.0
var _bars := 0.0


func _vs() -> Vector2:
	return get_viewport_rect().size


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func subtitle(who: String, line: String) -> void:
	_who = who
	_line = line
	_line_t = 0.0


func flash(col: Color, secs: float) -> void:
	_flash_col = col
	_flash_t = secs
	_flash_d = secs


func card(a: String, b: String, secs: float) -> void:
	_card_a = a
	_card_b = b
	_card_t = 0.0
	_card_d = secs


func title_card(secs: float) -> void:
	_title_t = 0.0
	_title_d = secs


func _skip_rect() -> Rect2:
	var s := _vs()
	return Rect2(s.x - 210, 24, 180, 60)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		if _skip_rect().grow(10).has_point(event.position):
			skip_pressed.emit()


func _process(delta: float) -> void:
	_time += delta
	_line_t += delta
	_card_t += delta
	_bars = minf(1.0, _bars + delta * 1.5)
	if _flash_t > 0.0:
		_flash_t -= delta
	if _title_t >= 0.0:
		_title_t += delta
	queue_redraw()


func _draw() -> void:
	var s := _vs()
	var bar_h := s.y * 0.12 * _bars
	draw_rect(Rect2(0, 0, s.x, bar_h), Color.BLACK)
	draw_rect(Rect2(0, s.y - bar_h, s.x, bar_h), Color.BLACK)

	# Intro card (full black)
	if _card_t < _card_d:
		var a := clampf(minf(_card_t, _card_d - _card_t) * 1.5, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 1.0 if _card_t < _card_d - 0.6 else clampf((_card_d - _card_t) / 0.6, 0, 1)))
		K.text(self, K.bold(), Vector2(0, s.y / 2), _card_a, 96, Color(K.GOLD, a), HORIZONTAL_ALIGNMENT_CENTER, s.x)
		K.text(self, K.ui(), Vector2(0, s.y / 2 + 56), _card_b, 40, Color(1, 1, 1, a * 0.8), HORIZONTAL_ALIGNMENT_CENTER, s.x)

	# Subtitle with typewriter
	if _line != "" and _title_t < 0.0:
		var n := int(_line_t * 40.0)
		var shown := _line.substr(0, mini(n, _line.length()))
		var y := s.y - bar_h - 30
		if _who != "":
			var col := K.GOLD
			if _who == "KARAN" or _who == "VIKRANT":
				col = Color(1, 0.35, 0.3)
			elif _who == "NARRATOR":
				col = Color(0.7, 0.8, 1.0)
			K.text(self, K.bold(), Vector2(0, y - 46), _who, 34, col, HORIZONTAL_ALIGNMENT_CENTER, s.x, 5)
		K.text(self, K.ui(), Vector2(60, y), shown, 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x - 120, 6)

	# Flash
	if _flash_t > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(_flash_col, 0.75 * _flash_t / _flash_d))

	# Title card
	if _title_t >= 0.0:
		var a := clampf(_title_t * 1.2, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, a))
		var pop := 1.0 + maxf(0.0, 0.4 - _title_t) * 0.6
		K.text(self, K.bold(), Vector2(0, s.y / 2 - 20), "SHERU", int(180 * pop), Color(K.GOLD, a), HORIZONTAL_ALIGNMENT_CENTER, s.x, 10)
		var a2 := clampf((_title_t - 0.8) * 1.5, 0.0, 1.0)
		K.text(self, K.bold(), Vector2(0, s.y / 2 + 50), "KHOON KA TAAJ", 64, Color(K.RED, a2), HORIZONTAL_ALIGNMENT_CENTER, s.x, 6)
		var a3 := clampf((_title_t - 1.8) * 1.5, 0.0, 1.0)
		K.text(self, K.ui(), Vector2(0, s.y / 2 + 120), "CHAPTER 1  —  BADLA KI SHURUAAT", 40, Color(1, 1, 1, a3), HORIZONTAL_ALIGNMENT_CENTER, s.x)

	# Skip
	var r := _skip_rect()
	K.panel(self, r, 30, K.GOLD_DARK, Color(0, 0, 0, 0.55), 2)
	K.text(self, K.bold(), r.position + Vector2(20, 42), "SKIP", 34, Color(1, 1, 1, 0.85))
	K.icon(self, K.IC_SKIP, r.position + Vector2(140, 30), 34, K.GOLD)
