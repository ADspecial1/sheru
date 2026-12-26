extends Control
## CHOTA SHERU close-up (opened by chota.gd): the camera moves in on him, a report card and big action cards on the right.
## The world keeps running (he walks to the desk, plays…); the controls are hidden while it is open.

const K := preload("res://scripts/ui_kit.gd")

var son
var _cam: Camera3D
var _btns := {}
var _down := ""
var _t := 0.0
var _who := ""
var _line := ""
var _line_t := 0.0
var _marks := 0.0      # bar follows the real value


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func open(chota) -> void:
	son = chota
	_t = 0.0
	_marks = float(Game.chota["marks"])
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 38
		_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame, like camera_rig
		son.fr.add_child(_cam)
	_frame(1.0)
	_cam.current = true
	son.fr.controls.visible = false
	son.fr.player.model.visible = false   # Papa is the camera
	son.fr.player.set_physics_process(false)
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	_down = ""
	son.fr.rig.cam.current = true
	son.fr.controls.visible = true
	son.fr.player.model.visible = true
	son.fr.player.set_physics_process(true)


func say(who: String, line: String, secs: float) -> void:
	_who = who
	_line = line
	_line_t = secs


## Camera: in front of him, at his eye height, he stands left of the panel.
func _frame(k: float) -> void:
	var p: Vector3 = son.node.global_position + Vector3(0, 0.35 if son.act == "sleep" else 0.85, 0)
	var f: Vector3 = Vector3(-0.8, 0.9, -0.5) if son.act == "sleep" else -son.node.global_basis.z.normalized()
	var side := f.cross(Vector3.UP).normalized()
	var at := p + (f + side * 0.45).normalized() * 2.7 + Vector3(0, 0.35, 0)
	at.x = clampf(at.x, son.ROOM.position.x + 0.7, son.ROOM.end.x - 0.7)     # never inside a wall
	at.z = clampf(at.z, son.ROOM.position.y + 0.7, son.ROOM.end.y - 0.7)
	_cam.global_position = _cam.global_position.lerp(at, k)
	var look := p + (p - _cam.global_position).cross(Vector3.UP).normalized() * 0.62
	_cam.look_at(look)


func _process(delta: float) -> void:
	if not visible:
		return
	if son.fr.driving or son.fr.controls.hide_context or not is_instance_valid(son.node):
		close()
		return
	_t += delta
	_line_t = maxf(0.0, _line_t - delta)
	_marks = move_toward(_marks, float(Game.chota["marks"]), delta * 30.0)
	_frame(minf(1.0, delta * 4.0))
	queue_redraw()


func _input(e: InputEvent) -> void:
	if not visible or not (e is InputEventScreenTouch):
		return
	get_viewport().set_input_as_handled()
	if e.pressed:
		_down = _hit(e.position)
		return
	var id := _hit(e.position)
	if id != "" and id == _down:
		Audio.sfx("click", -6.0)
		if id == "close":
			close()
		elif son._busy <= 0.0:
			son.tap(id)
	_down = ""


func _hit(p: Vector2) -> String:
	for id in _btns:
		if (_btns[id] as Rect2).grow(6).has_point(p):
			return id
	return ""


func _draw() -> void:
	if son == null:
		return
	_btns = {}
	var s := get_viewport_rect().size
	var ease_in := 1.0 - pow(1.0 - clampf(_t / 0.3, 0.0, 1.0), 3.0)
	var body: float = 276.0 if not son._quiz.is_empty() else son.choices().size() * 104.0
	var h: float = 244.0 + body   # as tall as its cards
	var r := Rect2(s.x - 500.0 + (1.0 - ease_in) * 520.0, (s.y - h) / 2.0, 476, h)
	K.panel(self, r, 22, K.GOLD, Color(UIKit.NIGHT, 0.94), 3)
	# header: face, name, what he is doing
	K.portrait(self, r.position + Vector2(66, 70), 42, "lion")
	K.text(self, K.bold(), r.position + Vector2(126, 66), "CHOTA SHERU", 42, K.GOLD_LIGHT)
	var bad: bool = son.act == "phone"
	var chip := Rect2(r.position + Vector2(126, 80), Vector2(0, 30))
	chip.size.x = K.bold().get_string_size(son.SPOT[son.act][3], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 28
	K.panel(self, chip, 15, Color(0, 0, 0, 0), Color(0.7, 0.13, 0.1) if bad else Color(0.13, 0.45, 0.24), 0)
	K.text(self, K.bold(), chip.position + Vector2(14, 22), son.SPOT[son.act][3], 20, Color.WHITE)
	var x := Rect2(r.end.x - 66, r.position.y + 18, 48, 48)
	_btns["close"] = x
	draw_circle(x.get_center(), 24, K.RED)
	K.text(self, K.bold(), x.position + Vector2(0, 36), "X", 32, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 48)
	# report card
	var y := r.position.y + 146
	K.text(self, K.bold(), Vector2(r.position.x + 24, y), "SCHOOL MARKS", 24, Color(1, 1, 1, 0.75))
	K.text(self, K.bold(), Vector2(r.position.x + 24, y), "%d / 100" % roundi(_marks), 28, K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 48)
	K.bar(self, Rect2(r.position.x + 24, y + 12, r.size.x - 48, 24), _marks / 100.0, Color(0.95, 0.72, 0.25))
	var tops := int(Game.chota["tops"])
	K.text(self, K.ui(), Vector2(r.position.x + 24, y + 62), "Class topper: %d time%s" % [tops, "" if tops == 1 else "s"] if tops > 0 else "Reach 100 to top the class: +10 respect", 21, Color(1, 1, 1, 0.6))
	y += 86
	var w := r.size.x - 48
	var wait: bool = son._busy > 0.0
	if not son._quiz.is_empty():
		var q := Rect2(r.position.x + 24, y, w, 150)
		K.panel(self, q, 16, K.GOLD_DARK, Color(0.08, 0.2, 0.14, 0.95), 3)   # blackboard
		K.text(self, K.bold(), q.position + Vector2(0, 104), "%d × %d = ?" % [son._quiz[0], son._quiz[1]], 84, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
		for i in 3:
			var a := Rect2(r.position.x + 24 + i * (w + 12) / 3.0, y + 168, (w - 24) / 3.0, 96)
			_btns["a%d" % i] = a
			K.rect_button(self, a, str(son._quiz[2][i]), true, _down == "a%d" % i)
	else:
		for c in son.choices():
			var b := Rect2(r.position.x + 24, y, w, 92)
			_btns[c[0]] = b
			var br := b.grow(-3) if _down == c[0] else b
			K.panel(self, br, 16, K.GOLD_DARK if wait else K.GOLD, UIKit.CARD, 2)
			var ic := br.position + Vector2(48, br.size.y / 2)
			draw_circle(ic, 30, Color(K.GOLD, 0.35 if wait else 1.0))
			K.icon(self, c[3], ic, 34, K.INK)
			var al := 0.45 if wait else 1.0
			K.text(self, K.bold(), br.position + Vector2(94, 44), c[1], 32, Color(1, 1, 1, al))
			K.text(self, K.ui(), br.position + Vector2(94, 72), c[2], 21, Color(1, 1, 1, 0.6 * al))
			y += 104
	# what they say, under him
	if _line_t > 0.0:
		var a := clampf(_line_t * 3.0, 0.0, 1.0)
		var d := Rect2(40, s.y - 150, s.x - 580, 118)
		K.panel(self, d, 18, Color(K.GOLD, a), Color(UIKit.NIGHT, 0.85 * a), 2)
		K.text(self, K.bold(), d.position + Vector2(24, 38), "PAPA" if _who == "SHERU" else _who, 26, Color(K.GOLD_LIGHT, a))
		K.paragraph(self, K.ui(), d.position + Vector2(24, 74), _line, 30, Color(1, 1, 1, a), d.size.x - 48)
