extends Control
## VS overlay: slanted name panels slide in, burning VS emblem, flash, tap prompt.

signal tapped

const K := preload("res://scripts/ui_kit.gd")

var e_name := ""
var e_kind := "hyena"
var e_count := 1
var is_boss := false
var stage_title := ""
var taunt := ""          # Sheru's Hinglish punchline on boss stages
var p_level := 1
var _t := 0.0
var _sparks: Array = []


func _vs() -> Vector2:
	return get_viewport_rect().size


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 40:
		_sparks.append({"x": randf(), "y": randf(), "s": randf_range(0.3, 1.0)})


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		tapped.emit()


func _process(delta: float) -> void:
	_t += delta
	for sp in _sparks:
		sp["y"] -= delta * 0.12 * sp["s"]
		if sp["y"] < -0.05:
			sp["y"] = 1.05
			sp["x"] = randf()
	queue_redraw()


func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


func _draw() -> void:
	var s := _vs()
	# embers
	for sp in _sparks:
		var p := Vector2(sp["x"] * s.x, sp["y"] * s.y)
		draw_circle(p, 2.0 + sp["s"] * 2.5, Color(1, 0.45 + sp["s"] * 0.3, 0.1, 0.5 * sp["s"]))
	# top stage banner
	K.text(self, K.bold(), Vector2(0, 62), stage_title.to_upper(), 46, K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, s.x, 6)
	if taunt != "":
		K.text(self, K.bold(), Vector2(0, 112), taunt, 34, Color(1, 1, 1, clampf((_t - 0.6) * 3.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, s.x, 5)

	# name panels slide in from the sides
	var k := _ease((_t - 0.15) / 0.45)
	var py := s.y - 170.0
	var lw := s.x * 0.46
	var lx := -lw + lw * k
	var lp := PackedVector2Array([Vector2(lx, py), Vector2(lx + lw, py), Vector2(lx + lw - 50, py + 120), Vector2(lx, py + 120)])
	draw_polygon(lp, PackedColorArray([Color(0.45, 0.3, 0.02, 0.92), Color(0.75, 0.55, 0.1, 0.92), Color(0.45, 0.3, 0.02, 0.92), Color(0.2, 0.12, 0.0, 0.92)]))
	draw_line(lp[0], lp[1], K.GOLD_LIGHT, 4, true)
	K.portrait(self, Vector2(lx + 90, py + 60), 48, "lion", K.GOLD_LIGHT)
	K.text(self, K.bold(), Vector2(lx + 160, py + 70), "SHERU", 72, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 7)
	K.text(self, K.ui(), Vector2(lx + 164, py + 106), "SINGH NIVAS KA SHER  •  LVL %d" % p_level, 26, K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, -1, 3)

	var rx := s.x + lw - lw * k - lw
	var rp := PackedVector2Array([Vector2(rx, py), Vector2(rx + lw, py), Vector2(rx + lw, py + 120), Vector2(rx + 50, py + 120)])
	draw_polygon(rp, PackedColorArray([Color(0.7, 0.06, 0.04, 0.92), Color(0.35, 0.0, 0.0, 0.92), Color(0.2, 0.0, 0.0, 0.92), Color(0.5, 0.02, 0.02, 0.92)]))
	draw_line(rp[0], rp[1], K.GOLD, 4, true)
	K.portrait(self, Vector2(rx + lw - 90, py + 60), 48, e_kind, K.RED if is_boss else K.GOLD)
	K.text(self, K.bold(), Vector2(rx, py + 70), e_name, 72 if e_name.length() < 14 else 54, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, lw - 160, 7)
	var sub := "BOSS" if is_boss else ("GANG x%d" % e_count if e_count > 1 else "ENEMIES")
	K.text(self, K.ui(), Vector2(rx, py + 106), sub, 26, K.RED if is_boss else K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_RIGHT, lw - 164, 3)

	# VS emblem: flames + shield + letters, slams in
	var vk := _ease((_t - 0.55) / 0.25)
	if vk > 0.0:
		var c := Vector2(s.x / 2.0, s.y * 0.44)
		var sc := 1.0 + (1.0 - vk) * 1.6
		for i in 14:
			var a := TAU * i / 14.0 + _t * 0.4
			var fl := 120.0 + sin(_t * 9.0 + i * 1.7) * 22.0 + (i % 2) * 30.0
			var tip := c + Vector2(cos(a), sin(a)) * fl * sc
			var b1 := c + Vector2(cos(a - 0.2), sin(a - 0.2)) * 70 * sc
			var b2 := c + Vector2(cos(a + 0.2), sin(a + 0.2)) * 70 * sc
			draw_polygon(PackedVector2Array([b1, tip, b2]), PackedColorArray([Color(1, 0.3, 0.0, 0.8 * vk), Color(1, 0.85, 0.2, 0.0), Color(1, 0.3, 0.0, 0.8 * vk)]))
		draw_circle(c, 92 * sc, Color(0.08, 0.02, 0.02, vk))
		draw_arc(c, 92 * sc, 0, TAU, 48, Color(K.GOLD, vk), 6, true)
		draw_arc(c, 80 * sc, 0, TAU, 48, Color(K.RED, vk), 3, true)
		K.text(self, K.bold(), c + Vector2(-150, 44 * sc), "VS", int(140 * sc), Color(K.GOLD_LIGHT, vk), HORIZONTAL_ALIGNMENT_CENTER, 300, 10)

	# impact flash
	var fa := clampf(1.0 - absf(_t - 0.62) / 0.12, 0.0, 1.0)
	if fa > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0.9, 0.7, fa * 0.7))
	if _t < 0.15:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 1.0 - _t / 0.15))

	if _t > 1.4:
		var pa := 0.55 + sin(_t * 5.0) * 0.45
		K.text(self, K.bold(), Vector2(0, s.y - 196), "TAP  •  FIGHT BEGINS", 32, Color(1, 1, 1, pa), HORIZONTAL_ALIGNMENT_CENTER, s.x, 4)
