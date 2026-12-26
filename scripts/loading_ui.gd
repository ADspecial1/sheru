extends Control
## Loading screen (MONSOON NIGHT): painted Sheru, logo, real progress, one tip. game.gd sets `goal` (0..1).

const K := preload("res://scripts/ui_kit.gd")
const TIPS := ["hold BLOCK when the enemy attacks, then hit back with a combo.",
	"lose the police: get out of sight and stay hidden until the stars go out.",
	"guns are sold at BANDOOK GHAR. Cash first, bhai.",
	"businesses earn money even while you are away.",
	"every rival garage has cars you can steal. Their gang will not like it."]
var goal := 0.0
var shown := 0.0
var _tip := ""
var _t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_tip = TIPS[randi() % TIPS.size()]


func _process(delta: float) -> void:
	_t += delta
	shown = move_toward(shown, goal, maxf(0.4, (goal - shown) * 6.0) * delta)
	queue_redraw()


func _draw() -> void:
	var s := get_viewport_rect().size   # not `size`: it is still 0 right after being added to the root window
	K.cover(self, K.tex("res://assets/ui/monsoon/bg.jpg"), s, 1.0)
	K.fade(self, Rect2(0, s.y * 0.5, s.x, s.y * 0.5), Color(K.NIGHT, 0), Color(K.NIGHT, 0.95))
	K.rain(self, s, _t)
	var logo := K.tex("res://assets/ui/monsoon/logo.png")
	var w := minf(560.0, s.x * 0.44)
	draw_texture_rect(logo, Rect2(s.x - 80 - w, s.y * 0.2, w, w * logo.get_height() / logo.get_width()), false)
	var x0 := 72.0
	var x1 := s.x - 72.0
	K.text(self, K.ui(), Vector2(x0, s.y - 70), "Tip: " + _tip, 30, K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, x1 - x0 - 140, 4)
	K.text(self, K.bold(), Vector2(x1 - 160, s.y - 66), "%d%%" % roundi(shown * 100.0), 56, K.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_RIGHT, 160, 4)
	K.neon_bar(self, Rect2(x0, s.y - 52, x1 - x0, 16), shown)
