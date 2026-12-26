extends Control
## GTA-style weapon wheel: opens on the weapon button, the world slows down, tap a slice. Tap the chosen slice again = next one of that kind.

const WM := preload("res://scripts/weapon_models.gd")
const SLOTS := [["FISTS", [""]], ["PISTOLS", ["pistol", "revolver"]], ["SHOTGUN", ["donali"]], ["RAPID", ["toofan", "dahaad"]], ["SNIPER", ["baaz"]],
	["LAUNCHERS", ["kabaad_top", "brahmastra", "paisa_top"]], ["BOMBS", ["kabaad_bomb", "sone_bomb", "bijli_gola"]], ["MELEE", ["mukke", "chhadi", "hathoda", "kaanta", "talwar", "bijli_gada"]]]
const SLOW := 0.15
var guns
var _t := 0.0
var _pick := {}   # slot -> index into owned()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func owned(slot: int) -> Array:
	return SLOTS[slot][1].filter(func(id): return id == "" or Game.arsenal["owned"].has(id) or Game.owned.has(id))


func open() -> void:
	var now: String = guns.held()
	for s in SLOTS.size():
		var o := owned(s)
		if now in o:
			_pick[s] = o.find(now)
	_t = 0.0
	visible = true
	Engine.time_scale = SLOW
	Audio.sfx("click", -4.0, 0.0)


func close() -> void:
	if visible:
		visible = false
		Engine.time_scale = 1.0


func _exit_tree() -> void:
	close()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_PAUSED]:
		close()


func radius() -> float:
	return minf(get_viewport_rect().size.y * 0.43, 330.0)


func slot_at(p: Vector2) -> int:
	var d := p - get_viewport_rect().size / 2.0
	if d.length() < radius() * 0.36 or d.length() > radius() * 1.12:
		return -1
	return posmod(roundi((d.angle() + PI / 2) / (TAU / SLOTS.size())), SLOTS.size())


func tap(s: int) -> void:
	if s < 0:
		close()
		return
	var o := owned(s)
	if o.is_empty():
		Audio.sfx("block", -8.0)
		return
	var i: int = _pick.get(s, 0) % o.size()
	if guns.held() == o[i]:
		if o.size() > 1:   # next of this kind, stay open
			_pick[s] = (i + 1) % o.size()
			guns.select(o[_pick[s]])
		else:
			close()
		return
	guns.select(o[i])
	if o.size() == 1:
		close()


func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			tap(slot_at(e.position))
			get_viewport().set_input_as_handled()   # releases still go to the HUD: a held FIRE must let go
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_TAB, KEY_ESCAPE]:
		close()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if visible:
		_t += delta / maxf(Engine.time_scale, 0.05)
		queue_redraw()


func _draw() -> void:
	var s := get_viewport_rect().size
	var c := s / 2.0
	var k := clampf(_t / 0.12, 0.0, 1.0)
	var r := radius() * (0.85 + 0.15 * k)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.015, 0.01, 0.55 * k))
	var step := TAU / SLOTS.size()
	var now: String = guns.held()
	for i in SLOTS.size():
		var o := owned(i)
		var id: String = o[_pick.get(i, 0) % o.size()] if not o.is_empty() else ""
		var on: bool = not o.is_empty() and id == now
		var a := -PI / 2 + i * step
		var pts := PackedVector2Array()
		for j in 11:
			pts.append(c + Vector2.from_angle(a - step * 0.485 + step * 0.97 * j / 10.0) * r)
		for j in 11:
			pts.append(c + Vector2.from_angle(a + step * 0.47 - step * 0.94 * j / 10.0) * r * 0.38)
		draw_colored_polygon(pts, Color(UIKit.PINK, 0.93) if on else Color(UIKit.NIGHT, 0.9 if not o.is_empty() else 0.55))
		pts.append(pts[0])
		draw_polyline(pts, UIKit.GOLD if on else UIKit.GOLD_DARK, 3.0 if on else 1.5, true)
		var p := c + Vector2.from_angle(a) * r * 0.72
		var dim := Color(1, 1, 1, 1.0 if not o.is_empty() else 0.25)
		var tex: Texture2D = UIKit.tex("res://assets/ui/weapons/%s.png" % id) if id != "" else null
		if tex:
			var sz := r * 0.36
			draw_texture_rect(tex, Rect2(p - Vector2(sz, sz) / 2 - Vector2(0, 12), Vector2(sz, sz)), false, dim)
		UIKit.text(self, UIKit.bold(), p + Vector2(-90, r * 0.19), SLOTS[i][0] if o.size() < 2 else "%s  %d/%d" % [SLOTS[i][0], _pick.get(i, 0) % o.size() + 1, o.size()], 20, Color(1, 1, 1, 0.9) * dim, HORIZONTAL_ALIGNMENT_CENTER, 180)
	draw_circle(c, r * 0.35, Color(UIKit.NIGHT, 0.95))
	draw_arc(c, r * 0.35, 0, TAU, 48, UIKit.GOLD, 2.5, true)
	var g: Dictionary = guns.GUNS.get(now, Game.WEAPONS.get(now, {}))
	UIKit.text(self, UIKit.bold(), c + Vector2(-r * 0.33, -4), g.get("name", "BARE PAWS"), 21, UIKit.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, r * 0.66)
	UIKit.text(self, UIKit.ui(), c + Vector2(-r * 0.33, 24), guns.ammo_text(), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r * 0.66)
