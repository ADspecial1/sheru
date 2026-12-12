extends Control
## ZINDAGI screen: KAAM (jobs) / BUSINESS / AMEER LIST. Same look + computed layout as the garage screen.

signal action(id: String, arg: String)   # job / cancel / buy_biz / gps, handled by freeroam

const LifeScript := preload("res://scripts/life.gd")
const JobsScript := preload("res://scripts/jobs.gd")
const TABS := ["JOBS", "BUSINESS", "RICH LIST"]
const ICONS := {"sawaari": "", "delivery": "", "race": "", "goonda": ""}

var tab := 0
var life      # life.gd
var jobs      # jobs.gd
var _btns := {}
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func open(start_tab := 0) -> void:
	tab = start_tab
	_t = 0.0
	visible = true
	get_tree().paused = true


func close() -> void:
	visible = false
	get_tree().paused = false


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _draw() -> void:
	if not visible:
		return
	_btns = {}
	var s := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.04, 0.035, 0.05, 0.97))
	UIKit.text(self, UIKit.bold(), Vector2(28, 62), "EMPIRE", 52, UIKit.GOLD)
	UIKit.text(self, UIKit.ui(), Vector2(30, 92), "NET WORTH  ₹%s   •   INCOME  ₹%s / MIN" % [LifeScript._fmt(life.net_worth()), LifeScript._fmt(life.income_per_min())], 24, Color(1, 1, 1, 0.7))
	var tx := s.x * 0.36
	for i in TABS.size():
		var r := Rect2(tx + i * 190, 34, 178, 48)
		UIKit.panel(self, r, 12, UIKit.GOLD if i == tab else UIKit.GOLD_DARK, UIKit.GOLD if i == tab else UIKit.PANEL, 2)
		UIKit.text(self, UIKit.bold(), r.position + Vector2(0, 36), TABS[i], 28, UIKit.INK if i == tab else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		_btns["tab_%d" % i] = r
	var close := Rect2(s.x - 80, 30, 56, 56)
	draw_circle(close.get_center(), 28, UIKit.RED)
	UIKit.text(self, UIKit.bold(), close.position + Vector2(0, 42), "X", 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 56)
	_btns["close"] = close
	var area := Rect2(24, 110, s.x - 48, s.y - 134)
	match tab:
		0: _draw_jobs(area)
		1: _draw_biz(area)
		2: _draw_rich(area)


func _card(r: Rect2, i: int, highlight := false) -> Rect2:   # slide-up entrance
	var k := clampf((_t - i * 0.05) / 0.25, 0.0, 1.0)
	var rr := Rect2(r.position + Vector2(0, (1.0 - k) * 30), r.size)
	UIKit.panel(self, rr, 16, UIKit.GOLD if highlight else UIKit.GOLD_DARK, Color(0.12, 0.1, 0.07, 0.95) if highlight else UIKit.PANEL, 2)
	return rr


func _draw_jobs(a: Rect2) -> void:
	var ids := JobsScript.JOBS.keys()
	var n := ids.size()
	var cw := (a.size.x - (n - 1) * 12) / float(n)
	var ts := 34 if n <= 4 else 27
	for i in ids.size():
		var id: String = ids[i]
		var j: Array = JobsScript.JOBS[id]
		var running: bool = jobs.job == id
		var r := _card(Rect2(a.position.x + i * (cw + 12), a.position.y, cw, a.size.y * 0.8), i, running)
		draw_circle(r.position + Vector2(cw / 2, 80), 46, Color(1, 1, 1, 0.06))
		UIKit.icon(self, ICONS.get(id, "\ue52f"), r.position + Vector2(cw / 2, 80), 56, UIKit.GOLD)
		UIKit.text(self, UIKit.bold(), r.position + Vector2(0, 170), j[0], ts, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, cw)
		UIKit.paragraph(self, UIKit.ui(), r.position + Vector2(16, 200), j[1], 24 if n <= 4 else 21, Color(1, 1, 1, 0.7), cw - 32)
		UIKit.text(self, UIKit.bold(), r.position + Vector2(0, r.size.y - 110), j[2], 30 if n <= 4 else 24, Color(0.5, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, cw)
		var br := Rect2(r.position.x + 14, r.end.y - 78, cw - 28, 62)
		UIKit.rect_button(self, br, "QUIT" if running else "START", not running)
		_btns[("cancel_" if running else "job_") + id] = br


func _draw_biz(a: Rect2) -> void:
	var ids := LifeScript.BUSINESSES.keys()
	var rh := (a.size.y - (ids.size() - 1) * 10) / float(ids.size())
	for i in ids.size():
		var id: String = ids[i]
		var b: Array = LifeScript.BUSINESSES[id]
		var mine: bool = Game.business.has(id)
		var r := _card(Rect2(a.position.x, a.position.y + i * (rh + 10), a.size.x, rh), i, mine)
		UIKit.icon(self, "", r.position + Vector2(44, rh / 2), 40, UIKit.GOLD if mine else Color(1, 1, 1, 0.5))
		UIKit.text(self, UIKit.bold(), r.position + Vector2(84, rh / 2 - 2), b[0], 32, Color.WHITE)
		UIKit.text(self, UIKit.ui(), r.position + Vector2(84, rh / 2 + 26), b[4], 22, Color(1, 1, 1, 0.55))
		UIKit.text(self, UIKit.bold(), r.position + Vector2(r.size.x * 0.48, rh / 2 + 10), "+₹%s / MIN" % LifeScript._fmt(b[2]), 30, Color(0.5, 1, 0.6))
		var gps := Rect2(r.end.x - 420, r.position.y + rh / 2 - 26, 120, 52)
		UIKit.rect_button(self, gps, "GPS", false)
		_btns["gps_" + id] = gps
		var br := Rect2(r.end.x - 290, r.position.y + rh / 2 - 26, 270, 52)
		if mine:
			UIKit.text(self, UIKit.bold(), br.position + Vector2(0, 38), "OWNED", 32, Color(0.5, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
		else:
			UIKit.rect_button(self, br, "BUY  ₹%s" % LifeScript._fmt(b[1]), Game.cash >= b[1] or life.fr.money >= b[1])
			_btns["buy_" + id] = br


func _draw_rich(a: Rect2) -> void:
	var nw: int = life.net_worth()
	var rows := []
	for t in LifeScript.TYCOONS:
		rows.append([t[0], t[1], false])
	rows.append(["SHERU SINGH (YOU)", nw, true])
	rows.sort_custom(func(x, y): return x[1] > y[1])
	var rh := minf(52.0, (a.size.y - 60) / rows.size() - 4.0)
	var rival: Array = life.next_rival()
	if rival.size() > 0:
		UIKit.text(self, UIKit.bold(), Vector2(a.position.x, a.position.y + 30), "NEXT TARGET: %s  •  ₹%s more to go" % [rival[0], LifeScript._fmt(rival[1] - nw)], 30, UIKit.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, a.size.x)
	else:
		UIKit.text(self, UIKit.bold(), Vector2(a.position.x, a.position.y + 30), "YOU ARE THE RICHEST IN THE CITY!", 32, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, a.size.x)
	for i in rows.size():
		var row: Array = rows[i]
		var r := Rect2(a.position.x + a.size.x * 0.15, a.position.y + 50 + i * (rh + 4), a.size.x * 0.7, rh)
		var k := clampf((_t - i * 0.04) / 0.25, 0.0, 1.0)
		r.position.x += (1.0 - k) * 60
		UIKit.panel(self, r, 10, UIKit.GOLD if row[2] else UIKit.GOLD_DARK, UIKit.GOLD if row[2] else UIKit.PANEL, 2)
		var col := UIKit.INK if row[2] else Color.WHITE
		UIKit.text(self, UIKit.bold(), r.position + Vector2(16, rh * 0.72), "#%d" % (i + 1), 30, col)
		UIKit.text(self, UIKit.bold(), r.position + Vector2(90, rh * 0.72), row[0], 30, col)
		UIKit.text(self, UIKit.bold(), r.position + Vector2(0, rh * 0.72), "₹" + LifeScript._fmt(row[1]), 30, col, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 20)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		for id: String in _btns:
			if (_btns[id] as Rect2).has_point(event.position):
				_tap(id)
				break
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()


func _tap(id: String) -> void:
	Audio.sfx("coin", -14.0)
	if id == "close":
		close()
	elif id.begins_with("tab_"):
		tab = int(id.trim_prefix("tab_"))
		_t = 0.0
	elif id.begins_with("job_"):
		close()
		action.emit("job", id.trim_prefix("job_"))
	elif id.begins_with("cancel_"):
		action.emit("cancel", "")
	elif id.begins_with("buy_"):
		action.emit("buy_biz", id.trim_prefix("buy_"))
	elif id.begins_with("gps_"):
		close()
		action.emit("gps", id.trim_prefix("gps_"))
