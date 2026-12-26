extends Control
## MK-inspired fight HUD (our own art): slanted bars, timer shield, round crests,
## segmented DAHAAD meter, combo counter, announcer band, finisher prompt.

signal pressed(id: String)
signal released(id: String)

const K := preload("res://scripts/ui_kit.gd")
const BLOOD := Color(0.72, 0.05, 0.3)
const BAR_FILL_TOP := Color(0.35, 0.95, 0.95)
const BAR_FILL_BOT := Color(0.04, 0.5, 0.6)

# ---- display state (set by fight.gd)
var doubled := false   # rewarded ad already used on this win screen
var p_name := "SHERU"
var p_kind := "lion"
var p_hp := 1.0
var p_rage := 0.0
var bhai := -1          # Vikrant assist: -1 not yet (chapter 1), 0 used this round, 1 ready
var e_name := ""
var e_kind := "hyena"
var e_hp := 1.0
var e_rage := 0.0
var p_level := 1
var troop_i := 1
var troop_n := 1
var is_boss := false
var rounds_needed := 1
var p_wins := 0
var e_wins := 0
var timer := 60
var stage_title := ""
var mode := "fight"     # fight, cinematic, victory, defeat, paused, final
var finisher_ready := false
var reward := 0
var bonus_lines: Array = []

# ---- input state
var move := 0.0
var block_held := false

var _p_ghost := 1.0
var _e_ghost := 1.0
var _gd_p := 0.0
var _gd_e := 0.0
var _ann := ""
var _ann_sub := ""
var _ann_t := 0.0
var _ann_dur := 0.0
var _ann_col := K.GOLD
var _ann_band := true
var _nums: Array = []
var _held := {}
var _down := {}
var _time := 0.0
var _mode_t := 0.0
var _combo := 0
var _combo_t := 0.0
var _combo_show := 0.0
var _hud_alpha := 1.0


func _vs() -> Vector2:
	return get_viewport_rect().size


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


# ================================================================ API

func announce(txt: String, sub := "", secs := 1.4, col := K.GOLD, band := true) -> void:
	_ann = txt
	_ann_sub = sub
	_ann_t = 0.0
	_ann_dur = secs
	_ann_col = col
	_ann_band = band


func damage_number(screen_pos: Vector2, txt: String, col: Color) -> void:
	_nums.append({"p": screen_pos, "t": 0.0, "txt": txt, "col": col})


func combo_hit() -> void:
	_combo = _combo + 1 if _combo_t > 0.0 else 1
	_combo_t = 1.1
	if _combo >= 2:
		_combo_show = 1.4


func combo_break() -> void:
	_combo_t = 0.0


func set_mode(m: String) -> void:
	mode = m
	_mode_t = 0.0
	_held.clear()
	_down.clear()
	move = 0.0
	block_held = false


# ================================================================ layout

func _fight_buttons() -> Dictionary:
	var s := _vs()
	var b := {
		"left":  {"p": Vector2(120, s.y - 135), "r": 70.0, "ic": K.IC_LEFT, "lbl": "", "st": "dark"},
		"right": {"p": Vector2(290, s.y - 135), "r": 70.0, "ic": K.IC_RIGHT, "lbl": "", "st": "dark"},
		"jump":  {"p": Vector2(205, s.y - 275), "r": 58.0, "ic": preload("res://scripts/hud.gd").IC_JUMP, "lbl": "JUMP", "st": "dark"},
		"punch": {"p": Vector2(s.x - 150, s.y - 140), "r": 86.0, "ic": K.IC_FIST, "lbl": "PUNCH", "st": "dark"},
		"kick":  {"p": Vector2(s.x - 340, s.y - 105), "r": 64.0, "ic": K.IC_KICK, "lbl": "KICK", "st": "dark"},
		"block": {"p": Vector2(s.x - 150, s.y - 345), "r": 60.0, "ic": K.IC_SHIELD, "lbl": "BLOCK", "st": "dark"},
		"dodge": {"p": Vector2(s.x - 490, s.y - 85), "r": 48.0, "ic": K.IC_DODGE, "lbl": "DODGE", "st": "dark"},
		"roar":  {"p": Vector2(s.x - 320, s.y - 290), "r": 64.0, "ic": K.IC_ROAR, "lbl": "ROAR", "st": "red"},
		"paisa": {"p": Vector2(s.x - 490, s.y - 250), "r": 60.0, "ic": K.IC_MONEY, "lbl": "CASH", "st": "gold"},
		"pause": {"p": Vector2(s.x - 70, 150), "r": 24.0, "ic": K.IC_PAUSE, "lbl": "", "st": "dark"},
	}
	if bhai >= 0:
		b["bhai"] = {"p": Vector2(s.x - 625, s.y - 165), "r": 54.0, "ic": "", "lbl": "BHAI", "st": "dark"}
	if finisher_ready:
		b["roar"]["p"] = Vector2(s.x / 2.0, s.y - 150)
		b["roar"]["r"] = 96.0
		b["roar"]["lbl"] = "FINISH!"
	return b


func _panel_rect() -> Rect2:
	var s := _vs()
	return Rect2(s.x / 2 - 340, s.y / 2 - 230, 680, 460)


func _result_buttons() -> Dictionary:
	var r := _panel_rect()
	var y := r.end.y - 98
	match mode:
		"victory", "final", "chapter_end":
			if doubled or not Ads.rewarded_ready():
				return {"next": Rect2(r.position.x + 140, y, 400, 76)}
			return {"double": Rect2(r.position.x + 55, y, 270, 76), "next": Rect2(r.position.x + 355, y, 270, 76)}
		"defeat":
			return {"retry": Rect2(r.position.x + 55, y, 270, 76), "menu": Rect2(r.position.x + 355, y, 270, 76)}
		"paused":
			return {"resume": Rect2(r.position.x + 55, y, 270, 76), "menu": Rect2(r.position.x + 355, y, 270, 76)}
	return {}


func _hit(p: Vector2) -> String:
	if mode == "fight":
		var b := _fight_buttons()
		for id in b:
			if p.distance_to(b[id]["p"]) <= b[id]["r"] * 1.12:
				return id
	elif mode != "cinematic":
		var rb := _result_buttons()
		for id in rb:
			if (rb[id] as Rect2).grow(8).has_point(p):
				return id
	return ""


# ================================================================ input

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			var id := _hit(t.position)
			if id == "":
				return
			if mode != "fight" and _mode_t < 0.6:
				return
			_held[t.index] = id
			_down[id] = true
			_update_axes()
			pressed.emit(id)
		else:
			if _held.has(t.index):
				var id: String = _held[t.index]
				_held.erase(t.index)
				if not _held.values().has(id):
					_down.erase(id)
				_update_axes()
				released.emit(id)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _held.has(d.index) and mode == "fight":
			var cur: String = _held[d.index]
			if cur == "left" or cur == "right":
				var id := _hit(d.position)
				if (id == "left" or id == "right") and id != cur:
					_held[d.index] = id
					_down.erase(cur)
					_down[id] = true
					_update_axes()


func _update_axes() -> void:
	move = 0.0
	if _down.has("left"):
		move -= 1.0
	if _down.has("right"):
		move += 1.0
	block_held = _down.has("block")


func _process(delta: float) -> void:
	_time += delta
	_mode_t += delta
	_ann_t += delta
	_combo_t = maxf(0.0, _combo_t - delta)
	_combo_show = maxf(0.0, _combo_show - delta)
	_gd_p = _gd_p - delta if _p_ghost > p_hp else 0.45
	_gd_e = _gd_e - delta if _e_ghost > e_hp else 0.45
	if _p_ghost < p_hp:
		_p_ghost = p_hp
	elif _gd_p <= 0.0:
		_p_ghost = move_toward(_p_ghost, p_hp, delta * 0.7)
	if _e_ghost < e_hp:
		_e_ghost = e_hp
	elif _gd_e <= 0.0:
		_e_ghost = move_toward(_e_ghost, e_hp, delta * 0.7)
	var want_alpha := 0.0 if mode == "cinematic" else 1.0
	_hud_alpha = move_toward(_hud_alpha, want_alpha, delta * 3.0)
	for n in _nums:
		n["t"] += delta
	_nums = _nums.filter(func(n): return n["t"] < 0.9)
	queue_redraw()


# ================================================================ draw helpers

func _para(x0: float, x1: float, y: float, h: float, slant: float, u0: float, u1: float, mirror: bool) -> PackedVector2Array:
	## Parallelogram slice [u0..u1] of a slanted bar spanning x0 (outer) .. x1 (inner).
	var w := x1 - x0 - slant
	var tx0 := x0 + slant + w * u0
	var tx1 := x0 + slant + w * u1
	var bx0 := x0 + w * u0
	var bx1 := x0 + w * u1
	var pts := PackedVector2Array([Vector2(tx0, y), Vector2(tx1, y), Vector2(bx1, y + h), Vector2(bx0, y + h)])
	if mirror:
		var sx := _vs().x
		for i in pts.size():
			pts[i].x = sx - pts[i].x
	return pts


func _poly_grad(pts: PackedVector2Array, top: Color, bot: Color) -> void:
	draw_polygon(pts, PackedColorArray([top, top, bot, bot]))


# ================================================================ draw

func _draw() -> void:
	if _hud_alpha > 0.01:
		_draw_bars()
		if mode == "fight":
			_draw_controls()
		_draw_combo()
	_draw_numbers()
	_draw_announcer()
	if mode not in ["fight", "cinematic"]:
		_draw_result()


func _draw_side(mirror: bool) -> void:
	var s := _vs()
	var a := _hud_alpha
	var x0 := 132.0
	var x1 := s.x / 2.0 - 78.0
	var y := 30.0
	var h := 36.0
	var slant := 20.0
	var hp := e_hp if mirror else p_hp
	var ghost := _e_ghost if mirror else _p_ghost
	var rage := e_rage if mirror else p_rage
	var nm := e_name if mirror else p_name
	var kind := e_kind if mirror else p_kind
	# frame
	var frame := _para(x0 - 6, x1 + 6, y - 5, h + 10, slant, 0.0, 1.0, mirror)
	draw_colored_polygon(frame, Color(0, 0, 0, 0.75 * a))
	draw_polyline(frame + PackedVector2Array([frame[0]]), Color(K.GOLD_DARK, a), 3.0, true)
	# ghost (damage taken) + fill
	if ghost > hp:
		_poly_grad(_para(x0, x1, y, h, slant, 0.0, ghost, mirror), Color(1, 0.2, 0.1, a), Color(0.6, 0.02, 0.02, a))
	if hp > 0.0:
		var top := BAR_FILL_TOP if hp > 0.3 else Color(1, 0.35, 0.2)
		var bot := BAR_FILL_BOT if hp > 0.3 else Color(0.7, 0.05, 0.05)
		_poly_grad(_para(x0, x1, y, h, slant, 0.0, hp, mirror), Color(top, a), Color(bot, a))
		# shine
		draw_colored_polygon(_para(x0, x1, y + 3, h * 0.28, slant * 0.28, 0.0, hp, mirror), Color(1, 1, 1, 0.28 * a))
	# portrait
	var pc := Vector2(s.x - 70 if mirror else 70.0, 56)
	K.portrait(self, pc, 46, kind, K.RED if (mirror and is_boss) else K.GOLD)
	# name plate under bar (outer side)
	var nx := x0 + 4.0
	var name_w := K.bold().get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	var npos := Vector2(s.x - nx - name_w if mirror else nx, y + h + 34)
	K.text(self, K.bold(), npos, nm, 34, Color(K.RED if (mirror and is_boss) else Color.WHITE, a), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
	# round crests (inner side)
	var wins := e_wins if mirror else p_wins
	for i in rounds_needed:
		var cx := x1 - 26.0 - i * 40.0
		var c := Vector2(s.x - cx if mirror else cx, y + h + 22)
		draw_circle(c, 15, Color(0, 0, 0, 0.7 * a))
		draw_arc(c, 15, 0, TAU, 24, Color(K.GOLD, a), 2.5, true)
		if i < wins:
			K.portrait(self, c, 11, "lion" if not mirror else kind, K.GOLD)
	# segmented DAHAAD meter (3 segments)
	var seg_w := 74.0
	var sy := y + h + 50
	for i in 3:
		var fill := clampf(rage * 3.0 - i, 0.0, 1.0)
		var sx0 := x0 + 4 + i * (seg_w + 8)
		var seg := _para(sx0, sx0 + seg_w, sy, 14, 8, 0.0, 1.0, mirror)
		draw_colored_polygon(seg, Color(0, 0, 0, 0.7 * a))
		if fill > 0.0:
			var col := Color(1, 0.45, 0.05) if rage < 1.0 else Color(1, 0.75 + sin(_time * 10) * 0.2, 0.15)
			_poly_grad(_para(sx0, sx0 + seg_w, sy, 14, 8, 0.0, fill, mirror), Color(col.lightened(0.3), a), Color(col, a))
		draw_polyline(seg + PackedVector2Array([seg[0]]), Color(K.GOLD_DARK, a), 1.5, true)
	if not mirror:
		K.icon(self, K.IC_FIRE, Vector2(x0 + 4 + 3 * (seg_w + 8) + 14, sy + 7), 22, Color(1, 0.5, 0.1, a))


func _draw_bars() -> void:
	var s := _vs()
	var a := _hud_alpha
	_draw_side(false)
	_draw_side(true)
	# Timer shield
	var c := Vector2(s.x / 2.0, 66)
	var shield := PackedVector2Array([c + Vector2(-58, -48), c + Vector2(58, -48), c + Vector2(64, 0), c + Vector2(0, 56), c + Vector2(-64, 0)])
	draw_colored_polygon(shield, Color(UIKit.NIGHT, 0.92 * a))
	draw_polyline(shield + PackedVector2Array([shield[0]]), Color(K.GOLD, a), 4.0, true)
	var tcol := Color.WHITE if timer > 10 else Color(1, 0.3 + sin(_time * 12) * 0.2, 0.2)
	if mode == "fight" or mode == "cinematic":
		K.text(self, K.bold(), c + Vector2(-60, 24), str(timer), 70, Color(tcol, a), HORIZONTAL_ALIGNMENT_CENTER, 120, 5)
	var sub := "BOSS" if is_boss else "TROOP %d/%d" % [troop_i, troop_n]
	K.text(self, K.bold(), c + Vector2(-80, 84), sub, 22, Color(K.RED if is_boss else K.GOLD_LIGHT, a), HORIZONTAL_ALIGNMENT_CENTER, 160, 4)


func _draw_controls() -> void:
	var b := _fight_buttons()
	for id in b:
		if finisher_ready and id != "roar":
			continue
		var d: Dictionary = b[id]
		var st: String = d["st"]
		var disabled := false
		var p: Vector2 = d["p"]
		var r: float = d["r"]
		var need := 1.0 if id == "paisa" else 1.0 / 3.0   # DAHAAD: one segment, PAISA BARSAAT: full meter
		if id == "roar" or id == "paisa":
			disabled = p_rage < need - 0.001 and not finisher_ready
			if not disabled:
				r *= 1.0 + sin(_time * 8.0) * 0.07
				draw_circle(p, r + 16, Color(1, 0.4, 0.05, 0.25 + sin(_time * 8.0) * 0.1))
			if finisher_ready:
				st = "gold"
		if id == "block" and block_held:
			st = "gold"
		var empty := clampf(1.0 - p_rage / need, 0.0, 1.0) if (id == "roar" or id == "paisa") and disabled else 0.0
		K.round_button(self, p, r, d["ic"], d["lbl"], st, _down.has(id), disabled, empty)
		if id == "bhai":
			K.portrait(self, p, r - 5.0, "tiger", K.GOLD if bhai == 1 else Color(0.4, 0.4, 0.4))
			if bhai == 0:
				draw_circle(p, r, Color(0, 0, 0, 0.6))


func _draw_combo() -> void:
	if _combo_show <= 0.0 or _combo < 2:
		return
	var s := _vs()
	var a := clampf(_combo_show * 2.0, 0.0, 1.0) * _hud_alpha
	var pop := 1.0 + maxf(0.0, _combo_show - 1.2) * 1.5
	var p := Vector2(36, s.y * 0.42)
	K.text(self, K.bold(), p, "%d HIT" % _combo, int(64 * pop), Color(K.GOLD_LIGHT, a), HORIZONTAL_ALIGNMENT_LEFT, -1, 7)
	K.text(self, K.bold(), p + Vector2(4, 40), "COMBO", 34, Color(K.RED, a), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)


func _draw_numbers() -> void:
	for n in _nums:
		var t: float = n["t"]
		var a := clampf(1.0 - t / 0.9, 0.0, 1.0)
		var col: Color = n["col"]
		var pop := 1.0 + maxf(0.0, 0.25 - t) * 2.0
		K.text(self, K.bold(), n["p"] + Vector2(-60, -t * 70), n["txt"], int(42 * pop), Color(col, a), HORIZONTAL_ALIGNMENT_CENTER, 120, 6)


func _draw_announcer() -> void:
	if _ann == "" or _ann_t > _ann_dur:
		return
	var s := _vs()
	var t := _ann_t
	var a := clampf((_ann_dur - t) * 3.0, 0.0, 1.0)
	var cy := s.y * 0.42
	if _ann_band:
		var grow := clampf(t / 0.18, 0.0, 1.0)
		var hw := s.x * 0.5 * grow
		var cx := s.x / 2.0
		var band := PackedVector2Array([Vector2(cx - hw, cy - 70), Vector2(cx + hw, cy - 92), Vector2(cx + hw, cy + 50), Vector2(cx - hw, cy + 72)])
		draw_polygon(band, PackedColorArray([Color(BLOOD, 0.85 * a), Color(BLOOD, 0.85 * a), Color(0.3, 0.0, 0.16, 0.85 * a), Color(0.3, 0.0, 0.16, 0.85 * a)]))
		draw_line(band[0], band[1], Color(K.GOLD, a), 4.0, true)
		draw_line(band[3], band[2], Color(K.GOLD, a), 4.0, true)
	var pop := 1.0 + maxf(0.0, 0.18 - t) * 3.0
	var fs := int(118 * pop)
	K.text(self, K.bold(), Vector2(0, cy + 30), _ann, fs, Color(K.GOLD_LIGHT if _ann_col.g < 0.6 and _ann_col.r > 0.7 else _ann_col, a), HORIZONTAL_ALIGNMENT_CENTER, s.x, 12)
	if _ann_sub != "":
		K.text(self, K.ui(), Vector2(0, cy + 112), _ann_sub, 38, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, s.x, 6)


func _draw_result() -> void:
	var s := _vs()
	var fade := clampf(_mode_t * 3.0, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.6 * fade))
	if _mode_t < 0.5 and mode != "paused":
		return
	var r := _panel_rect()
	var lose := mode == "defeat"
	K.panel(self, r, 18, K.RED if lose else K.GOLD, Color(UIKit.NIGHT, 0.96), 3)
	# slanted header band
	var hb := PackedVector2Array([r.position + Vector2(0, 30), r.position + Vector2(r.size.x, 14), r.position + Vector2(r.size.x, 118), r.position + Vector2(0, 134)])
	draw_colored_polygon(hb, Color(BLOOD, 0.9) if lose or mode == "paused" else Color(UIKit.TEAL, 0.95))
	draw_line(hb[0], hb[1], K.GOLD, 3, true)
	draw_line(hb[3], hb[2], K.GOLD, 3, true)
	var cx := r.position.x
	var w := r.size.x
	match mode:
		"victory", "final", "chapter_end":
			K.text(self, K.bold(), Vector2(cx, r.position.y + 106), ("CHAPTER 2 COMPLETE" if mode == "final" else ("CHAPTER 1 COMPLETE" if mode == "chapter_end" else "SHERU JEETA")), 80, K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, w, 8)
			K.text(self, K.ui(), Vector2(cx, r.position.y + 176), stage_title, 30, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, w)
			var y := r.position.y + 224
			for line in bonus_lines:
				K.text(self, K.bold(), Vector2(cx, y), line, 32, K.GOLD, HORIZONTAL_ALIGNMENT_CENTER, w, 4)
				y += 36
			K.text(self, K.bold(), Vector2(cx, y + 26), "+ ₹%d" % reward, 54, Color(0.4, 1.0, 0.45), HORIZONTAL_ALIGNMENT_CENTER, w, 5)
		"defeat":
			K.text(self, K.bold(), Vector2(cx, r.position.y + 106), "HAAR GAYE", 92, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w, 8)
			K.text(self, K.ui(), Vector2(cx, r.position.y + 196), "Sher girta hai... par phir uthta hai.", 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
			K.text(self, K.ui(), Vector2(cx, r.position.y + 244), "TIP: hold BLOCK when the enemy attacks, then hit back with a combo.", 26, K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, w)
			K.text(self, K.ui(), Vector2(cx, r.position.y + 282), "Raise POWER and BODY in the upgrade shop.", 26, K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, w)
		"paused":
			K.text(self, K.bold(), Vector2(cx, r.position.y + 106), "HOLD ON", 90, K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, w, 8)
			K.text(self, K.ui(), Vector2(cx, r.position.y + 196), stage_title, 32, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, w)
	var rb := _result_buttons()
	for id in rb:
		var label: String = {"next": "NEXT", "retry": "RETRY", "menu": "MENU", "resume": "LET'S GO", "double": "2× CASH"}[id]
		var ic: String = {"next": K.IC_PLAY, "retry": K.IC_REPLAY, "menu": K.IC_HOME, "resume": K.IC_PLAY, "double": K.IC_MONEY}[id]
		K.rect_button(self, rb[id], label, id != "menu", _down.has(id), "", ic)
