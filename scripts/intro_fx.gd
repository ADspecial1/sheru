extends Control
## 2D layer of the app-start intro: rain, hologram words, claw slashes, money counter, and the claw rip that opens onto
## the lobby painting. intro.gd sets the state; all times are seconds.

const K := preload("res://scripts/ui_kit.gd")
const PINK := Color(1.0, 0.18, 0.49)
var word := ""
var word_t := 9.0        # since the word landed
var word_col := K.CYAN
var slashes: Array = []  # seconds since each claw cut
var count_to := 0        # the counter races to this many dollars, 0 = hidden
var reveal := -1.0       # since the finale started
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	word_t += delta
	for i in slashes.size():
		slashes[i] += delta
	if reveal >= 0.0:
		reveal += delta
	queue_redraw()


func punch(text: String, col: Color) -> void:
	word = text
	word_col = col
	word_t = 0.0


func _draw() -> void:
	var s := get_viewport_rect().size
	K.fade(self, Rect2(0, s.y * 0.6, s.x, s.y * 0.4), Color(K.NIGHT, 0), Color(K.NIGHT, 0.75))
	K.rain(self, s, _t)
	if reveal < 0.0:
		for i in slashes.size():
			var a := clampf(1.0 - (slashes[i] - 0.45) * 2.0, 0.0, 1.0)
			if a > 0.0:
				_slash(s, i, minf(slashes[i] / 0.09, 1.0), 13.0, a)
		_counter(s)
		_word(s)
	else:
		_rip(s)
	K.text(self, K.ui(), Vector2(0, s.y - 24), "Tap to start" if reveal > 0.6 else "Tap to skip", 26, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, s.x - 40, 4)


## Slanted hologram word: neon slab, cyan and pink ghosts that snap together, ivory face, scan lines.
func _word(s: Vector2) -> void:
	if word == "" or word_t > 1.6:
		return
	var f := K.bold()
	var a := clampf((1.6 - word_t) * 4.0, 0.0, 1.0)
	var fs := 230
	var w := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > s.x * 0.86:
		fs = int(fs * s.x * 0.86 / w)
		w = s.x * 0.86
	var hit := exp(-word_t * 13.0)
	var z := 1.0 + hit * 0.9
	var split := 5.0 + hit * 46.0
	# lean like the logo, grow from the middle
	draw_set_transform_matrix(Transform2D(Vector2(z, 0), Vector2(-0.14 * z, z), Vector2(s.x / 2.0, s.y * 0.8)))
	var p := Vector2(-w / 2.0, fs * 0.3)
	var open := minf(word_t / 0.12, 1.0)
	var hw := (w / 2.0 + 46.0) * open
	K.fade(self, Rect2(-hw, -fs * 0.34, hw, fs * 0.72), Color(word_col, 0.0), Color(word_col, 0.3 * a), true)
	K.fade(self, Rect2(0, -fs * 0.34, hw, fs * 0.72), Color(word_col, 0.3 * a), Color(word_col, 0.0), true)
	for y: float in [-fs * 0.34, fs * 0.38]:
		draw_line(Vector2(-hw, y), Vector2(hw, y), Color(word_col, a), 3.0)
	draw_string_outline(f, p, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 26, Color(word_col, 0.22 * a))
	draw_string(f, p + Vector2(-split, 0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(K.CYAN, 0.85 * a))
	draw_string(f, p + Vector2(split, 3), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(PINK, 0.85 * a))
	draw_string_outline(f, p, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(K.NIGHT, a))
	draw_string(f, p, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(K.GOLD_LIGHT, a))
	var scan := PackedVector2Array()
	var y0 := -fs * 0.34 + fposmod(_t * 30.0, 7.0)
	while y0 < fs * 0.38:
		scan.append(Vector2(-hw, y0))
		scan.append(Vector2(hw, y0))
		y0 += 7.0
	draw_multiline(scan, Color(K.NIGHT, 0.3 * a), 2.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _counter(s: Vector2) -> void:
	if count_to <= 0:
		return
	var k := 1.0 - pow(1.0 - clampf(word_t / 0.45, 0.0, 1.0), 3.0)
	var n := str(int(count_to * k))
	var txt := ""
	for i in n.length():
		if i > 0 and (n.length() - i) % 3 == 0:
			txt += ","
		txt += n[i]
	var fs := 76
	var w := K.bold().get_string_size("$" + txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 60.0
	var r := Rect2(s.x / 2.0 - w / 2.0, s.y * 0.1, w, 92)
	K.panel(self, r, 16, K.CYAN, K.PANEL, 2)
	K.text(self, K.bold(), r.position + Vector2(0, 72), "$" + txt, fs, K.GOLD, HORIZONTAL_ALIGNMENT_CENTER, w)


## One claw cut, tapered at both ends. Three of them lie side by side like the cuts in the logo.
func _claw(s: Vector2, i: int, grow: float, half: float, long: float) -> PackedVector2Array:
	var c := Vector2(s.x * (0.36 + 0.15 * i), s.y * 0.46)
	var d := Vector2(-0.36, 1.0).normalized()
	var a := c - d * s.y * long
	var b := a + d * s.y * long * 2.0 * grow
	var m := a.lerp(b, 0.45)
	var n := d.orthogonal() * half
	return PackedVector2Array([a, m + n, b, m - n])


func _slash(s: Vector2, i: int, grow: float, half: float, a: float) -> void:
	for l in [[half * 3.2, Color(PINK, 0.25 * a)], [half * 1.7, Color(PINK, 0.7 * a)], [half * 0.7, Color(1, 1, 1, a)]]:
		if grow > 0.02:
			draw_colored_polygon(_claw(s, i, grow, l[0], 0.62), l[1])


## The three cuts tear open onto the lobby painting (same framing as menu_ui.gd), then the logo lands.
func _rip(s: Vector2) -> void:
	var bg := K.tex("res://assets/ui/monsoon/bg.jpg")
	var k := clampf((reveal - 0.16) / 0.55, 0.0, 1.0)
	if k >= 1.0:
		K.cover(self, bg, s, 1.03)
		K.rain(self, s, _t)
	else:
		var zk := maxf(s.x / bg.get_width(), s.y / bg.get_height()) * 1.03
		var z := bg.get_size() * zk
		var o := Vector2((s.x - z.x) * 0.2, (s.y - z.y) * 0.35)
		var half := 16.0 + pow(k, 2.2) * s.x * 1.3
		var long := 0.65 + pow(k, 1.6) * 4.0
		for i in 3:
			var g := clampf((reveal - i * 0.05) / 0.08, 0.0, 1.0)
			if g <= 0.02:
				continue
			draw_colored_polygon(_claw(s, i, g, half + 14.0, long), Color(PINK, 0.8))
			draw_colored_polygon(_claw(s, i, g, half + 5.0, long), Color.WHITE)
		for i in 3:   # pictures after all the edges, so no edge crosses a picture
			var g := clampf((reveal - i * 0.05) / 0.08, 0.0, 1.0)
			if g <= 0.02:
				continue
			var p := _claw(s, i, g, half, long)
			var uv := PackedVector2Array()
			for v in p:
				uv.append((v - o) / z)
			draw_colored_polygon(p, Color.WHITE, uv, bg)
	var lt := reveal - 0.62
	if lt > 0.0:
		var logo := K.tex("res://assets/ui/monsoon/logo.png")
		var w := minf(600.0, s.x * 0.47) * (1.0 + exp(-lt * 11.0) * 1.3)
		var sz := Vector2(w, w * logo.get_height() / logo.get_width())
		var c := Vector2(s.x * 0.735, s.y * 0.44)
		var gh := exp(-lt * 9.0) * 60.0
		if gh > 1.0:
			draw_texture_rect(logo, Rect2(c - sz / 2.0 - Vector2(gh, 0), sz), false, Color(K.CYAN, 0.5))
			draw_texture_rect(logo, Rect2(c - sz / 2.0 + Vector2(gh, 0), sz), false, Color(PINK, 0.5))
		draw_texture_rect(logo, Rect2(c - sz / 2.0, sz), false, Color(1, 1, 1, minf(lt * 12.0, 1.0)))
