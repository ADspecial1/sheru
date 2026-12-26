class_name UIKit
## Shared drawing helpers for every screen (menu, fight, interlude, cutscene).
## All funcs take the CanvasItem to draw on.

## MONSOON NIGHT look (owner OK 2026-12-25): night blue glass, warm orange actions, ivory text, hot pink + neon teal.
## The names are older than the colours: GOLD = action orange, GOLD_LIGHT = ivory text, GOLD_DARK = quiet glass edge.
const GOLD := Color(1.0, 0.702, 0.22)
const GOLD_LIGHT := Color(1.0, 0.965, 0.914)
const GOLD_DARK := Color(0.27, 0.42, 0.58)
const PANEL := Color(0.035, 0.06, 0.133, 0.82)
const RED := Color(0.98, 0.2, 0.32)
const RED_DARK := Color(0.52, 0.04, 0.2)
const INK := Color(0.17, 0.07, 0.0)
const PINK := Color(0.89, 0.13, 0.42)
const TEAL := Color(0.055, 0.486, 0.549)
const CYAN := Color(0.23, 0.89, 0.91)
const NIGHT := Color(0.027, 0.043, 0.102)      # full-screen backgrounds
const CARD := Color(0.085, 0.13, 0.25, 0.96)   # chosen row / card

const IC_LEFT := ""
const IC_RIGHT := ""
const IC_FIST := ""
const IC_KICK := ""
const IC_SHIELD := ""
const IC_DODGE := ""
const IC_ROAR := ""
const IC_MONEY := ""   # money (banknote "100")
const IC_PAUSE := ""
const IC_PLAY := ""
const IC_REPLAY := ""
const IC_HOME := ""
const IC_SKIP := ""
const IC_TROPHY := ""
const IC_FIRE := ""
const IC_GYM := ""
const IC_HEART := ""
const IC_SPEED := ""
const IC_STAR := ""
const IC_LOCK := ""
const IC_WALLET := ""
const IC_MEDAL := ""

static var _f_ui: Font
static var _f_bold: Font
static var _f_icon: Font
static var _sb := {}


static func _init_fonts() -> void:
	var teko: FontFile = load("res://assets/fonts/Teko.ttf")
	var ts := TextServerManager.get_primary_interface()
	var a := FontVariation.new()
	a.base_font = teko
	a.variation_opentype = {ts.name_to_tag("wght"): 500}
	_f_ui = a
	var b := FontVariation.new()
	b.base_font = teko
	b.variation_opentype = {ts.name_to_tag("wght"): 700}
	_f_bold = b
	_f_icon = load("res://assets/fonts/MaterialIcons.ttf")


static func ui() -> Font:
	if _f_ui == null:
		_init_fonts()
	return _f_ui


static func bold() -> Font:
	if _f_bold == null:
		_init_fonts()
	return _f_bold


static func icons() -> Font:
	if _f_icon == null:
		_init_fonts()
	return _f_icon


static func sb(bg: Color, border: Color, bw: int, radius: int) -> StyleBoxFlat:
	var key := "%s%s%d%d" % [bg.to_html(), border.to_html(), bw, radius]
	if _sb.has(key):
		return _sb[key]
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	shape(s, radius)
	s.anti_aliasing = true
	_sb[key] = s
	return s


## House shape: top-left and bottom-right corners cut straight. Big radii (the phone) stay round.
static func shape(s: StyleBoxFlat, radius: int) -> void:
	if radius >= 34:
		s.set_corner_radius_all(radius)
		return
	s.corner_detail = 1
	s.corner_radius_top_left = mini(radius, 16)
	s.corner_radius_bottom_right = mini(radius, 16)


## Cut-corner picture plate with a colour wash from the left, gloss, neon edge and glow (the two big lobby buttons).
static func plate(ci: CanvasItem, r: Rect2, img: Texture2D, col: Color, pressed := false) -> void:
	if pressed:
		r = r.grow(-3)
	var g := sb(col, col, 0, 17).duplicate() as StyleBoxFlat
	g.corner_radius_top_left = 20
	g.corner_radius_bottom_right = 20
	g.shadow_color = Color(col, 0.45)
	g.shadow_size = 14
	g.draw(ci.get_canvas_item(), r)
	var q := r.grow(-3)
	var c := 19.0
	var pts := func(b: Rect2, tl: float, br: float) -> PackedVector2Array:
		return PackedVector2Array([b.position + Vector2(tl, 0), Vector2(b.end.x, b.position.y), b.end - Vector2(0, br), b.end - Vector2(br, 0), Vector2(b.position.x, b.end.y), b.position + Vector2(0, tl)])
	var ir := Rect2(q.position + Vector2(q.size.x * 0.3, 0), Vector2(q.size.x * 0.7, q.size.y))
	if img:
		var p: PackedVector2Array = pts.call(ir, 0.0, c)
		var vis := ir.size.y / (ir.size.x * img.get_height() / img.get_width())   # cover: crop top and bottom
		var uv := PackedVector2Array()
		for v in p:
			uv.append(Vector2((v.x - ir.position.x) / ir.size.x, 0.42 + ((v.y - ir.position.y) / ir.size.y - 0.42) * vis))
		ci.draw_colored_polygon(p, Color.WHITE, uv, img)
		var x0 := ir.position.x
		var x1 := q.position.x + q.size.x * 0.78
		ci.draw_polygon(PackedVector2Array([Vector2(x0, q.position.y), Vector2(x1, q.position.y), Vector2(x1, q.end.y), Vector2(x0, q.end.y)]), PackedColorArray([col, Color(col, 0), Color(col, 0), col]))
	var gl := Color(1, 1, 1, 0.24)
	ci.draw_polygon(PackedVector2Array([q.position + Vector2(c, 0), Vector2(q.end.x, q.position.y), Vector2(q.end.x, q.position.y + q.size.y * 0.45), q.position + Vector2(0, q.size.y * 0.45), q.position + Vector2(0, c)]),
		PackedColorArray([gl, gl, Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.15)]))


static func panel(ci: CanvasItem, r: Rect2, radius := 16, border := GOLD_DARK, bg := PANEL, bw := 2) -> void:
	sb(bg, border, bw, radius).draw(ci.get_canvas_item(), r)


static func text(ci: CanvasItem, font: Font, pos: Vector2, txt: String, fs: int, col: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 0) -> void:
	if outline > 0:
		ci.draw_string_outline(font, pos, txt, align, width, fs, outline, Color(0, 0, 0, 0.85 * col.a))
	ci.draw_string(font, pos, txt, align, width, fs, col)


## Word-wrapped paragraph. Returns height used.
static func paragraph(ci: CanvasItem, font: Font, pos: Vector2, txt: String, fs: int, col: Color, width: float, line_h := 1.15) -> float:
	var words := txt.split(" ")
	var line := ""
	var y := pos.y
	for w in words:
		var trial := w if line == "" else line + " " + w
		if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and line != "":
			ci.draw_string(font, Vector2(pos.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
			y += fs * line_h
			line = w
		else:
			line = trial
	if line != "":
		ci.draw_string(font, Vector2(pos.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		y += fs * line_h
	return y - pos.y


static func icon(ci: CanvasItem, code: String, center: Vector2, fs: int, col: Color) -> void:
	var f := icons()
	var w := f.get_string_size(code, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := center + Vector2(-w / 2.0, (f.get_ascent(fs) - f.get_descent(fs)) / 2.0)
	ci.draw_string(f, base, code, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


static func bar(ci: CanvasItem, r: Rect2, frac: float, col: Color, ghost := -1.0, flip := false) -> void:
	panel(ci, r, 6, Color(0, 0, 0, 0.7), Color(0, 0, 0, 0.6), 2)
	var inner := Rect2(r.position + Vector2(3, 3), r.size - Vector2(6, 6))
	if ghost > frac:
		var gw := inner.size.x * clampf(ghost, 0, 1)
		var gr := Rect2(inner.position + Vector2(inner.size.x - gw if flip else 0.0, 0), Vector2(gw, inner.size.y))
		sb(Color(1, 1, 1, 0.85), Color(0, 0, 0, 0), 0, 4).draw(ci.get_canvas_item(), gr)
	if frac > 0.001:
		var fw := inner.size.x * clampf(frac, 0, 1)
		var fr := Rect2(inner.position + Vector2(inner.size.x - fw if flip else 0.0, 0), Vector2(fw, inner.size.y))
		sb(col, col, 0, 4).draw(ci.get_canvas_item(), fr)
		sb(Color(1, 1, 1, 0.22), Color(0, 0, 0, 0), 0, 4).draw(ci.get_canvas_item(), Rect2(fr.position, Vector2(fr.size.x, fr.size.y * 0.42)))


static func pie(ci: CanvasItem, center: Vector2, r: float, frac: float, col: Color) -> void:
	if frac <= 0.0:
		return
	var pts := PackedVector2Array([center])
	var steps := int(36 * frac) + 2
	for i in steps + 1:
		var a := -PI / 2 + TAU * frac * float(i) / steps
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	ci.draw_colored_polygon(pts, col)


## style: "dark", "red", "gold"
static func round_button(ci: CanvasItem, p: Vector2, r: float, code: String, label: String,
		style := "dark", pressed := false, disabled := false, cd := 0.0) -> void:
	if pressed:
		r *= 0.9
	ci.draw_circle(p + Vector2(0, 5), r, Color(0, 0, 0, 0.35))
	var gold_fill := pressed or style == "gold"
	if gold_fill:
		ci.draw_circle(p, r, GOLD)
		ci.draw_circle(p + Vector2(0, -r * 0.25), r * 0.7, Color(1, 1, 1, 0.18))
	elif style == "red":
		ci.draw_circle(p, r, RED_DARK)
		ci.draw_circle(p + Vector2(0, -r * 0.25), r * 0.7, Color(PINK, 0.55))
	else:
		ci.draw_circle(p, r, PANEL)
		ci.draw_circle(p + Vector2(0, -r * 0.2), r * 0.75, Color(1, 1, 1, 0.05))
	ci.draw_arc(p, r, 0, TAU, 48, Color(0.5, 0.5, 0.5) if disabled else (GOLD if gold_fill else (PINK if style == "red" else CYAN)), 3.0, true)
	var icol := INK if gold_fill else (Color.WHITE if style == "red" else GOLD_LIGHT)
	if disabled:
		icol = Color(1, 1, 1, 0.3)
	icon(ci, code, p, int(r * 0.95), icol)
	if cd > 0.0:
		pie(ci, p, r - 2, cd, Color(0, 0, 0, 0.6))
	if label != "":
		text(ci, bold(), p + Vector2(-r - 30, r + 24), label, 24, Color.WHITE if not disabled else Color(1, 1, 1, 0.4), HORIZONTAL_ALIGNMENT_CENTER, r * 2 + 60, 4)


static func rect_button(ci: CanvasItem, r: Rect2, label: String, primary := true, pressed := false, sub := "", code := "") -> void:
	var rr := r.grow(-3) if pressed else r
	ci.draw_rect(Rect2(rr.position + Vector2(0, 5), rr.size), Color(0, 0, 0, 0))
	sb(Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), 0, 14).draw(ci.get_canvas_item(), Rect2(rr.position + Vector2(0, 5), rr.size))
	if primary:
		panel(ci, rr, 14, GOLD_LIGHT, GOLD, 3)
		sb(Color(1, 1, 1, 0.18), Color(0, 0, 0, 0), 0, 12).draw(ci.get_canvas_item(), Rect2(rr.position + Vector2(4, 4), Vector2(rr.size.x - 8, rr.size.y * 0.42)))
	else:
		panel(ci, rr, 14, Color(CYAN, 0.55), PANEL, 2)
	var col := INK if primary else GOLD_LIGHT
	var fs := int(minf(rr.size.y * 0.55, 46))
	var cy := rr.position.y + rr.size.y / 2.0
	var tx := rr.position.x
	var tw := rr.size.x
	if code != "":
		icon(ci, code, Vector2(rr.position.x + 36, cy), int(fs * 1.0), col)
		tx += 50
		tw -= 60
	var lw := bold().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if lw > tw - 16.0:   # long label: shrink to fit instead of cutting it
		fs = int(fs * (tw - 16.0) / lw)
	if sub != "":
		text(ci, bold(), Vector2(tx, cy + 2), label, fs, col, HORIZONTAL_ALIGNMENT_CENTER, tw)
		text(ci, ui(), Vector2(tx, cy + fs * 0.62), sub, int(fs * 0.5), Color(col, 0.75), HORIZONTAL_ALIGNMENT_CENTER, tw)
	else:
		text(ci, bold(), Vector2(tx, cy + fs * 0.36), label, fs, col, HORIZONTAL_ALIGNMENT_CENTER, tw)


const PORTRAIT := {
	"lion": [Color(0.85, 0.6, 0.3), Color(0.36, 0.2, 0.08)],
	"old_lion": [Color(0.8, 0.62, 0.38), Color(0.7, 0.68, 0.64)],
	"tiger": [Color(0.95, 0.5, 0.12), null],
	"hyena": [Color(0.62, 0.55, 0.42), Color(0.3, 0.25, 0.2)],
	"jackal": [Color(0.78, 0.6, 0.38), null],
	"rhino": [Color(0.55, 0.55, 0.58), null],
	"leopard": [Color(0.95, 0.78, 0.35), null],
}


static var _tex_cache := {}
## Texture for _draw(): cached, because a texture load()ed into a local inside _draw() is freed before the
## frame renders and draws as a WHITE box (weapon cards, 2026-12-13). null if the file doesn't exist.
static func tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


static var _portrait_cache := {}


## Painted portrait (assets/ui/portraits/<name>.png, round with alpha, from tools/make_stickers.py) or null.
static func portrait_tex(kind: String) -> Texture2D:
	if not _portrait_cache.has(kind):
		var n: String = Beast.GLB_KINDS.get(kind, kind)
		var path := "res://assets/ui/portraits/%s.png" % n
		_portrait_cache[kind] = load(path) if ResourceLoader.exists(path) else null
	return _portrait_cache[kind]


## HUD portrait: painted character face in a ring; flat drawn face as fallback.
static func portrait(ci: CanvasItem, c: Vector2, r: float, kind: String, ring := GOLD) -> void:
	var tex := portrait_tex(kind)
	if tex:
		ci.draw_circle(c, r + 4, ring)
		ci.draw_texture_rect(tex, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)
		return
	var data: Array = PORTRAIT.get(kind, PORTRAIT["lion"])
	var fur: Color = data[0]
	ci.draw_circle(c, r + 4, ring)
	ci.draw_circle(c, r, Color(0.1, 0.07, 0.05))
	var s := r / 50.0
	if data[1] != null:
		ci.draw_circle(c + Vector2(0, -2) * s, 44 * s, data[1])
	var ear := 9.0 * s
	if kind == "jackal":
		for sx in [-1, 1]:
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(20 * sx, -18) * s, c + Vector2(34 * sx, -46) * s, c + Vector2(8 * sx, -28) * s]), fur.darkened(0.2))
	elif kind == "hyena":
		for sx in [-1, 1]:
			ci.draw_circle(c + Vector2(25 * sx, -27) * s, 12 * s, fur.darkened(0.2))
	else:
		for sx in [-1, 1]:
			ci.draw_circle(c + Vector2(24 * sx, -26) * s, ear, fur.darkened(0.1))
	ci.draw_circle(c + Vector2(0, 4) * s, 30 * s, fur)
	if kind == "tiger":
		for i in 3:
			ci.draw_rect(Rect2(c + Vector2(-9 + i * 7, -26) * s, Vector2(3, 12) * s), Color(0.1, 0.05, 0.02))
		for sx in [-1, 1]:
			ci.draw_rect(Rect2(c + Vector2(24 * sx - 2, 0) * s, Vector2(6, 3) * s), Color(0.1, 0.05, 0.02))
	if kind == "leopard" or kind == "hyena":
		for p in [Vector2(-14, -12), Vector2(12, -16), Vector2(-18, 10), Vector2(17, 8), Vector2(0, -22)]:
			ci.draw_circle(c + p * s, 3.2 * s, Color(0.2, 0.12, 0.05))
	var snout := fur.lightened(0.4)
	if kind == "rhino":
		ci.draw_circle(c + Vector2(0, 18) * s, 18 * s, fur.lightened(0.1))
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 8) * s, c + Vector2(7, 8) * s, c + Vector2(0, -16) * s]), Color(0.9, 0.88, 0.8))
	else:
		ci.draw_circle(c + Vector2(0, 18) * s, 14 * s, snout)
		ci.draw_rect(Rect2(c + Vector2(-6, 10) * s, Vector2(12, 7) * s), Color(0.08, 0.05, 0.05))
	# eyes
	if kind == "lion" or kind == "tiger":
		for sx in [-1, 1]:
			sb(Color(0.05, 0.05, 0.07), Color(0.4, 0.4, 0.45), 1, 5).draw(ci.get_canvas_item(), Rect2(c + Vector2(-23 + (sx + 1) * 12.5, -6) * s, Vector2(21, 12) * s))
	else:
		for sx in [-1, 1]:
			ci.draw_circle(c + Vector2(11 * sx, -4) * s, 4.5 * s, Color(1, 0.85, 0.2) if kind != "old_lion" else Color(0.2, 0.15, 0.1))
			ci.draw_circle(c + Vector2(11 * sx, -4) * s, 2 * s, Color.BLACK)


## Full-screen picture that always covers `s`; `zoom` ≥ 1 pushes in from the left centre.
static func cover(ci: CanvasItem, t: Texture2D, s: Vector2, zoom: float) -> void:
	if t == null:
		return
	var k := maxf(s.x / t.get_width(), s.y / t.get_height()) * zoom
	var z := t.get_size() * k
	ci.draw_texture_rect(t, Rect2(Vector2((s.x - z.x) * 0.2, (s.y - z.y) * 0.35), z), false)


## Smooth colour fade over a rectangle, top to bottom (or left to right).
static func fade(ci: CanvasItem, r: Rect2, a: Color, b: Color, sideways := false) -> void:
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([a, b, b, a] if sideways else [a, a, b, b]))


## Thin slanted rain, one draw call.
static func rain(ci: CanvasItem, s: Vector2, t: float) -> void:
	var pts := PackedVector2Array()
	for i in 46:
		var sp := 900.0 + (i * 37 % 7) * 130.0
		var p := Vector2(fposmod(i * 0.6180339, 1.0) * (s.x + 200.0), fposmod(i * 0.37 * s.y + t * sp, s.y + 120.0) - 60.0)
		p.x -= p.y * 0.18
		pts.append(p)
		pts.append(p + Vector2(-7, 40 + i % 5 * 9))
	ci.draw_multiline(pts, Color(0.75, 0.93, 1.0, 0.17), 1.5)


## Slanted progress bar, teal to pink to orange, with a glow.
static func neon_bar(ci: CanvasItem, r: Rect2, f: float) -> void:
	var sl := r.size.y * 0.45
	var quad := func(x0: float, x1: float, g: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(x0 + sl, r.position.y - g), Vector2(x1 + sl, r.position.y - g), Vector2(x1, r.end.y + g), Vector2(x0, r.end.y + g)])
	ci.draw_colored_polygon(quad.call(r.position.x, r.end.x, 0.0), Color(1, 1, 1, 0.17))
	if f <= 0.002:
		return
	var x := r.position.x + r.size.x * f
	var m := r.position.x + r.size.x * f * 0.7
	for g: float in [7.0, 4.0]:
		ci.draw_colored_polygon(quad.call(r.position.x, x, g), Color(PINK, 0.16))
	var hot := Color(1.0, 0.18, 0.49)
	ci.draw_polygon(quad.call(r.position.x, m, 0.0), PackedColorArray([Color(0.06, 0.62, 0.69), hot, hot, Color(0.06, 0.62, 0.69)]))
	ci.draw_polygon(quad.call(m, x, 0.0), PackedColorArray([hot, GOLD, GOLD, hot]))


## Phone-style app icon: rounded, own colour, lit from above.
static func app_icon(ci: CanvasItem, c: Vector2, half: float, code: String, col: Color, on := true) -> void:
	var r := Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0)
	var rad := int(half * 0.55)
	for l in [[r.grow(1).size.y, Color(col.darkened(0.45), 1.0), 5.0], [0.0, col if on else col.darkened(0.55), 0.0]]:
		var b := StyleBoxFlat.new()
		b.bg_color = l[1]
		b.set_corner_radius_all(rad)
		b.draw(ci.get_canvas_item(), Rect2(r.position + Vector2(0, l[2]), r.size))
	sb(Color(1, 1, 1, 0.2 if on else 0.06), Color(0, 0, 0, 0), 0, 40 + rad).draw(ci.get_canvas_item(), Rect2(r.position + Vector2(3, 3), Vector2(r.size.x - 6, half * 0.9)))
	icon(ci, code, c, int(half * 1.1), Color(1, 1, 1, 1.0 if on else 0.45))
