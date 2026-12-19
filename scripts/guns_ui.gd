extends Control
## BANDOOK GHAR screen: SHOP (buy guns + ammo) / INVENTORY (equip, holster, restock). Look matches life_ui.gd.

const GunsScript := preload("res://scripts/guns.gd")
const LifeScript := preload("res://scripts/life.gd")
const TABS := ["SHOP", "INVENTORY"]
## SHOP pages: 12 weapons in one list were unreadable on a phone (owner designs 2026-12-13), ≤ 5 rows per page
const CATS := [["GUNS", ["pistol", "revolver", "donali", "toofan", "baaz"]],
	["LAUNCHERS", ["kabaad_top", "brahmastra", "paisa_top", "dahaad"]],
	["BOMBS", ["kabaad_bomb", "sone_bomb", "bijli_gola"]]]
var cat := 0

var tab := 0
var guns      # guns.gd
var _btns := {}
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func open(start_tab := 0) -> void:
	tab = start_tab
	var tip: String = guns.advice() if guns else ""
	for i in CATS.size():   # open on the page with the shopkeeper's pick
		if tip in CATS[i][1]:
			cat = i
	_t = 0.0
	visible = true
	get_tree().paused = true


func close() -> void:
	visible = false
	get_tree().paused = false
	Game.save_game()


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _draw() -> void:
	if not visible:
		return
	_btns = {}
	var s := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.05, 0.035, 0.03, 0.97))
	UIKit.text(self, UIKit.bold(), Vector2(28, 62), "BANDOOK GHAR", 52, UIKit.GOLD)
	UIKit.text(self, UIKit.ui(), Vector2(30, 92), "CASH  ₹%s   •   RANGE BEST  %d" % [LifeScript._fmt(int(guns.fr.money)), int(Game.arsenal["best"])], 24, Color(1, 1, 1, 0.7))
	var tx := s.x * 0.4
	for i in TABS.size():
		var r := Rect2(tx + i * 210, 34, 196, 48)
		UIKit.panel(self, r, 12, UIKit.GOLD if i == tab else UIKit.GOLD_DARK, UIKit.GOLD if i == tab else UIKit.PANEL, 2)
		UIKit.text(self, UIKit.bold(), r.position + Vector2(0, 36), TABS[i], 28, UIKit.INK if i == tab else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		_btns["tab_%d" % i] = r
	var close_r := Rect2(s.x - 80, 30, 56, 56)
	draw_circle(close_r.get_center(), 28, UIKit.RED)
	UIKit.text(self, UIKit.bold(), close_r.position + Vector2(0, 42), "X", 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 56)
	_btns["close"] = close_r
	var area := Rect2(24, 150, s.x - 48, s.y - 174)
	if tab == 0:
		for i in CATS.size():   # category pages
			var cr := Rect2(24 + i * 190, 148, 176, 42)
			UIKit.panel(self, cr, 12, UIKit.GOLD if i == cat else UIKit.GOLD_DARK, Color(UIKit.GOLD, 0.25) if i == cat else UIKit.PANEL, 2)
			UIKit.text(self, UIKit.bold(), cr.position + Vector2(0, 30), CATS[i][0], 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
			_btns["cat_%d" % i] = cr
		area = Rect2(24, 202, s.x - 48, s.y - 226)
		var tip: String = guns.advice()
		var line := "DUKAANDAR: \"%s is the best you can afford, Sheru bhai.\"" % GunsScript.GUNS[tip]["name"] if tip != "" else "DUKAANDAR: \"Save up, Sheru bhai. The good stuff costs crores.\""
		if Game.arsenal["owned"].size() == GunsScript.GUNS.size():
			line = "DUKAANDAR: \"You own my whole shop, bhai!\""
		UIKit.text(self, UIKit.bold(), Vector2(24, 132), line, 26, UIKit.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, s.x - 48)
		_draw_shop(area, tip)
	else:
		_draw_inv(area)


func _row(a: Rect2, i: int, n: int, highlight: bool) -> Rect2:
	var rh := (a.size.y - (n - 1) * 10) / float(n)
	var k := clampf((_t - i * 0.05) / 0.25, 0.0, 1.0)
	var r := Rect2(a.position.x, a.position.y + i * (rh + 10) + (1.0 - k) * 30, a.size.x, rh)
	UIKit.panel(self, r, 14, UIKit.GOLD if highlight else UIKit.GOLD_DARK, Color(0.12, 0.1, 0.07, 0.95) if highlight else UIKit.PANEL, 2)
	return r


func _stats(g: Dictionary) -> String:
	var dmg: int = g["hits"] * g["pellets"]
	return "DMG %d  •  RANGE %dm  •  %s" % [dmg, int(g["range"]), "AREA BLAST" if g["splash"] > 0.0 else "%.1f SHOTS/S" % (1.0 / g["rate"])]


func _draw_shop(a: Rect2, tip: String) -> void:
	var ids: Array = (CATS[cat][1] as Array).filter(func(x): return GunsScript.GUNS.has(x))
	for i in ids.size():
		var id: String = ids[i]
		var g: Dictionary = GunsScript.GUNS[id]
		var mine: bool = Game.arsenal["owned"].has(id)
		var r := _row(a, i, ids.size(), id == tip)
		var cy := r.position.y + r.size.y / 2
		var deal: bool = id == GunsScript.deal_id()
		var tp := "res://assets/ui/weapons/%s.png" % id   # owner's weapon art
		var tx := r.position.x + 20.0
		if UIKit.tex(tp):
			var sz := r.size.y - 6.0
			draw_texture_rect(UIKit.tex(tp), Rect2(r.position.x + 10, cy - sz / 2, sz, sz), false)
			tx += sz + 4.0
		UIKit.text(self, UIKit.bold(), Vector2(tx, cy - 2), g["name"], 26, Color.WHITE)
		UIKit.text(self, UIKit.ui(), Vector2(tx, cy + 20), g["info"], 18, Color(1, 1, 1, 0.55))
		UIKit.text(self, UIKit.bold(), Vector2(r.position.x + r.size.x * 0.42, cy + 9), _stats(g), 22, Color(0.5, 1, 0.6))
		if deal and not mine:
			UIKit.text(self, UIKit.bold(), Vector2(r.end.x - 470, cy + 9), "AAJ KI DEAL −30%", 24, UIKit.RED)
		var br := Rect2(r.end.x - 290, cy - 22, 270, 44)
		if mine and g["box"] == 0:
			UIKit.text(self, UIKit.bold(), br.position + Vector2(0, 32), "OWNED  •  AMMO = CASH", 24, Color(0.5, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
		elif mine:
			UIKit.rect_button(self, br, "+%d AMMO  ₹%s" % [g["box"], LifeScript._fmt(g["box_price"])], guns.fr.money >= g["box_price"])
			_btns["ammo_" + id] = br
		else:
			UIKit.rect_button(self, br, "BUY  ₹%s" % LifeScript._fmt(GunsScript.price(id)), guns.fr.money >= GunsScript.price(id))
			_btns["buy_" + id] = br


func _draw_inv(a: Rect2) -> void:
	var owned: Array = Game.arsenal["owned"]
	if owned.is_empty():
		UIKit.text(self, UIKit.bold(), a.position + Vector2(0, a.size.y * 0.4), "NO GUNS YET. BUY ONE IN THE SHOP TAB.", 34, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, a.size.x)
		return
	var n := maxi(owned.size(), 4)
	for i in owned.size():
		var id: String = owned[i]
		var g: Dictionary = GunsScript.GUNS[id]
		var on: bool = guns.gun() == id
		var r := _row(a, i, n, on)
		var cy := r.position.y + r.size.y / 2
		UIKit.text(self, UIKit.bold(), Vector2(r.position.x + 24, cy + 10), ("> " if on else "") + g["name"], 32, UIKit.GOLD if on else Color.WHITE)
		var am: int = guns.ammo(id)
		var cash: bool = g["box"] == 0
		UIKit.text(self, UIKit.bold(), Vector2(r.position.x + r.size.x * 0.32, cy + 10), "AMMO = CASH" if cash else "AMMO  %d" % am, 28, Color(0.5, 1, 0.6) if am > 0 or cash else UIKit.RED)
		var lv: int = guns.level(id)
		var nxt: String = "MAX" if lv >= GunsScript.MASTERY.size() else "%d/%d" % [guns.xp(id), GunsScript.MASTERY[lv]]
		UIKit.text(self, UIKit.bold(), Vector2(r.position.x + r.size.x * 0.46, cy + 10), "MK %s  %s" % [["I", "II", "III", "IV"][lv], nxt], 26, UIKit.GOLD_LIGHT)
		if not cash:
			var ar := Rect2(r.end.x - 600, cy - 26, 290, 52)
			UIKit.rect_button(self, ar, "+%d  ₹%s" % [g["box"], LifeScript._fmt(g["box_price"])], false)
			_btns["ammo_" + id] = ar
		var er := Rect2(r.end.x - 290, cy - 26, 270, 52)
		UIKit.rect_button(self, er, "HOLSTER" if on else "EQUIP", not on)
		_btns["equip_" + id] = er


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
	Audio.sfx("click", -8.0)
	if id == "close":
		close()
	elif id.begins_with("cat_"):
		cat = int(id.trim_prefix("cat_"))
		_t = 0.0
	elif id.begins_with("tab_"):
		tab = int(id.trim_prefix("tab_"))
		_t = 0.0
	elif id.begins_with("buy_"):
		guns.buy(id.trim_prefix("buy_"))
	elif id.begins_with("ammo_"):
		guns.buy_ammo(id.trim_prefix("ammo_"))
	elif id.begins_with("equip_"):
		guns.equip(id.trim_prefix("equip_"))
