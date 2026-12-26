extends Control

signal chosen(id: String)

const K := preload("res://scripts/ui_kit.gd")

var _down := ""
var _t := 0.0
var _reset_armed := 0.0
var _prof := false        # profile panel open
var _del_armed := 0.0
const PRIVACY := "https://sheru-d1f30.web.app/privacy.html"


func _vs() -> Vector2:
	return get_viewport_rect().size


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Account.changed.connect(queue_redraw)


func _slide(i: int) -> float:   # buttons slide in from the right one after another
	var k := clampf((_t - 0.25 - i * 0.09) / 0.35, 0.0, 1.0)
	return (1.0 - pow(1.0 - k, 3)) - 1.0


func _prof_rect() -> Rect2:
	return Rect2(_vs() / 2.0 - Vector2(300, 205), Vector2(600, 410))


func _buttons() -> Dictionary:
	var s := _vs()
	if _prof:   # the panel is on top: nothing behind it reacts
		var p := _prof_rect()
		return {
			"p_sync": Rect2(p.position + Vector2(30, 170), Vector2(260, 64)),
			"p_out": Rect2(p.position + Vector2(310, 170), Vector2(260, 64)),
			"p_del": Rect2(p.position + Vector2(30, 250), Vector2(540, 56)),
			"p_close": Rect2(p.position + Vector2(170, 326), Vector2(260, 60)),
		}
	var c := _col()
	var off := func(i: int) -> float: return -_slide(i) * s.x * 0.5
	var top := {"privacy": Rect2(130, s.y - 54, 180, 44)}
	if Account.available:
		top["profile"] = Rect2(64, 84, 300, 50)
	return top.merged({
		"freeroam": Rect2(c.position.x + off.call(0), 330, c.size.x, 114),
		"story": Rect2(c.position.x + off.call(1), 458, c.size.x, 90),
		"intro": Rect2(c.position.x + off.call(2), 562, c.size.x / 2 - 6, 52),
		"reset": Rect2(c.position.x + c.size.x / 2 + 6 + off.call(3), 562, c.size.x / 2 - 6, 52),
	})


## The button column on the right, clear of a camera notch.
func _col() -> Rect2:
	var s := _vs()
	return Rect2(s.x - 64 - 516, 0, 516, s.y)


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
			if not b.has(id):   # the panel opened / closed under the finger
				return
			if id.begins_with("p_") or id in ["profile", "privacy"]:
				if (b[id] as Rect2).grow(10).has_point(event.position):
					_profile_tap(id)
				return
			if (b[id] as Rect2).grow(20).has_point(event.position):
				if id == "reset" and _reset_armed <= 0.0:
					_reset_armed = 3.0
				else:
					_reset_armed = 0.0
					chosen.emit(id)


func _process(delta: float) -> void:
	_t += delta
	_reset_armed = maxf(0.0, _reset_armed - delta)
	_del_armed = maxf(0.0, _del_armed - delta)
	if _prof and not Account.signed_in():
		_prof = false
	queue_redraw()


func _profile_tap(id: String) -> void:
	Audio.sfx("click", 0.0, 0.0)
	match id:
		"privacy":
			OS.shell_open(PRIVACY)
		"profile":
			if Account.signed_in():
				_prof = true
			else:
				Account.sign_in()
		"p_close":
			_prof = false
		"p_sync":
			Account.push()
		"p_out":
			Account.sign_out()
		"p_del":
			if _del_armed > 0.0:
				_del_armed = 0.0
				Account.delete_account()
			else:
				_del_armed = 4.0


func _draw_profile() -> void:
	var b := _buttons()
	draw_rect(Rect2(Vector2.ZERO, _vs()), Color(0, 0, 0, 0.7))
	var p := _prof_rect()
	K.panel(self, p, 22, K.GOLD, Color(UIKit.NIGHT, 0.98), 3)
	K.text(self, K.bold(), p.position + Vector2(0, 62), Account.player_name.to_upper(), 46, K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
	var mins := Game.play_s / 60
	K.text(self, K.ui(), p.position + Vector2(0, 98), "Played %d h %d min   •   ₹%s" % [mins / 60, mins % 60, preload("res://scripts/life.gd")._fmt(maxi(0, Game.cash))], 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
	var ago := int(Time.get_unix_time_from_system()) - Account.synced_at
	var line := Account.busy if Account.busy != "" else (Account.error if Account.error != "" else ("Saved online %s" % ("just now" if ago < 90 else "%d min ago" % (ago / 60)) if Account.synced_at > 0 else "Not saved online yet"))
	K.text(self, K.ui(), p.position + Vector2(0, 140), line, 23, K.RED if Account.error != "" else Color(1, 1, 1, 0.65), HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
	K.rect_button(self, b["p_sync"], "SAVE NOW", true, _down == "p_sync", "", "")
	K.rect_button(self, b["p_out"], "SIGN OUT", false, _down == "p_out", "", "")
	K.rect_button(self, b["p_del"], "TAP AGAIN: DELETE FOR EVER" if _del_armed > 0.0 else "DELETE ACCOUNT + SAVE", false, _down == "p_del", "", "")
	K.rect_button(self, b["p_close"], "CLOSE", false, _down == "p_close", "", "")


func _draw() -> void:
	var s := _vs()
	var c := _col()
	K.cover(self, K.tex("res://assets/ui/monsoon/bg.jpg"), s, 1.03 + sin(_t * 0.18) * 0.02)   # slow breathing push
	K.fade(self, Rect2(s.x * 0.42, 0, s.x * 0.24, s.y), Color(K.NIGHT, 0), Color(K.NIGHT, 0.84), true)
	draw_rect(Rect2(s.x * 0.66, 0, s.x * 0.34, s.y), Color(K.NIGHT, 0.84))
	K.fade(self, Rect2(0, s.y * 0.76, s.x, s.y * 0.24), Color(K.NIGHT, 0), Color(K.NIGHT, 0.75))
	K.rain(self, s, _t)

	var logo := K.tex("res://assets/ui/monsoon/logo.png")
	var lw := 452.0 * (1.0 + maxf(0.0, 0.35 - _t) * 0.8)
	draw_texture_rect(logo, Rect2(c.position.x - 8, 22, lw, lw * logo.get_height() / logo.get_width()), false, Color(1, 1, 1, clampf(_t * 5.0, 0.0, 1.0)))
	K.text(self, K.ui(), Vector2(c.position.x, 308), "Raised under one roof... but only one can wear the crown.", 27, K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, c.size.x)
	_draw_world_strip(Rect2(c.position.x, s.y - 84, c.size.x, 60))
	if _prof:
		_draw_profile()
		return

	var b := _buttons()
	var st := Game.stage
	var total := Campaign.STAGES.size()
	var sub := "Chapter %d, stage %d of %d" % [Campaign.STAGES[mini(st, total - 1)].get("chapter", 1), mini(st + 1, total), total] if st < total else "Chapter 2 complete!"
	if not Game.intro_seen:
		sub = "Start the story"
	_big(b["freeroam"], "OPEN WORLD", "The Singh family life, never ends", "street", K.PINK, 58, _down == "freeroam")
	_big(b["story"], "FIGHT MODE", sub, "eye", K.TEAL, 46, _down == "story")
	for q in [["intro", "WATCH STORY", K.IC_PLAY], ["reset", "SURE?" if _reset_armed > 0.0 else "NEW GAME", K.IC_REPLAY]]:
		var r: Rect2 = b[q[0]]
		K.panel(self, r.grow(-2) if _down == q[0] else r, 12, K.GOLD_DARK, K.PANEL, 1)
		var tw := K.bold().get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		var x := r.get_center().x - (tw + 34) / 2.0
		K.icon(self, q[2], Vector2(x + 12, r.get_center().y), 26, K.CYAN)
		K.text(self, K.bold(), Vector2(x + 34, r.get_center().y + 10), q[1], 28, K.GOLD_LIGHT)

	# money, level, profile
	var LifeS := preload("res://scripts/life.gd")
	var cash := "%s" % LifeS._fmt(Game.cash if Game.cash >= 0 else LifeS.START_CASH)   # the open world's money (fight mode shows its own coins)
	var ww := K.bold().get_string_size(cash, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 74
	var wr := Rect2(64, 26, ww, 48)
	K.panel(self, wr, 12, K.GOLD_DARK, K.PANEL, 1)
	draw_circle(wr.position + Vector2(32, 24), 15, K.GOLD)
	K.text(self, K.bold(), wr.position + Vector2(17, 33), "₹", 25, K.INK, HORIZONTAL_ALIGNMENT_CENTER, 30)
	K.text(self, K.bold(), wr.position + Vector2(56, 35), cash, 32, K.GOLD_LIGHT)
	var lr := Rect2(wr.end.x + 10, 26, 104, 48)
	K.panel(self, lr, 12, K.GOLD_DARK, K.PANEL, 1)
	K.text(self, K.bold(), lr.position + Vector2(0, 35), "LVL %d" % Game.level(), 32, K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, lr.size.x)
	if Account.available:
		var pr: Rect2 = b["profile"]
		K.panel(self, pr, 12, Color(K.CYAN, 0.55), K.PANEL, 2)
		var who := Account.busy if Account.busy != "" else (Account.player_name if Account.signed_in() else "SIGN IN WITH GOOGLE")
		K.text(self, K.bold(), pr.position + Vector2(14, 35), who.left(20), 27, K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x - 28)
		K.text(self, K.ui(), pr.position + Vector2(4, 74), (Account.error if Account.error != "" else "Keeps your progress on every phone") if not Account.signed_in() else "", 21, K.RED if Account.error != "" else Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	K.text(self, K.ui(), Vector2(64, s.y - 26), "v%s" % ProjectSettings.get_setting("application/config/version", "0.24.0"), 22, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
	K.text(self, K.ui(), b["privacy"].position + Vector2(8, 28), "PRIVACY POLICY", 22, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_LEFT, -1, 3)


func _big(r: Rect2, title: String, sub: String, pic: String, col: Color, fs: int, down: bool) -> void:
	K.plate(self, r, K.tex("res://assets/ui/monsoon/%s.jpg" % pic), col, down)
	var y := r.get_center().y
	K.text(self, K.bold(), Vector2(r.position.x + 30, y + fs * 0.2), title, fs, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
	K.text(self, K.ui(), Vector2(r.position.x + 31, y + fs * 0.2 + 28), sub, 25, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)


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
		["\ue153", "HIDEOUTS", "%d / 5" % Game.turfs.size()], ["\ue666", "MISSIONS", str(stories)]]
	var cw := (r.size.x - 3 * 8) / 4.0
	for i in chips.size():
		var k := clampf((_t - 0.7 - i * 0.08) / 0.3, 0.0, 1.0)
		var c := Rect2(r.position.x + i * (cw + 8), r.position.y + (1.0 - k) * 40, cw, r.size.y)
		K.panel(self, c, 10, Color(K.GOLD_DARK, k), Color(K.PANEL, K.PANEL.a * k), 1)
		K.icon(self, chips[i][0], c.position + Vector2(25, r.size.y / 2), 28, Color(K.CYAN, k))
		K.text(self, K.ui(), c.position + Vector2(46, 24), chips[i][1], 19, Color(0.72, 0.78, 0.86, k))
		var vs := 26 if chips[i][2].length() <= 9 else 20   # long values (BEST FRIEND) fit the chip
		K.text(self, K.bold(), c.position + Vector2(46, 50), chips[i][2], vs, Color(K.GOLD_LIGHT, k), HORIZONTAL_ALIGNMENT_LEFT, cw - 50)
