extends Node3D
## Between stages: story text, enemy lineup, upgrade shop, FIGHT button.

var ui: Control


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_script(preload("res://scripts/interlude_ui.gd"))
	layer.add_child(ui)
	ui.chosen.connect(_on_chosen)
	Audio.music("music_menu")


func _on_chosen(id: String) -> void:
	Audio.sfx("click", 0.0, 0.0)
	match id:
		"fight":
			Game.goto("versus")
		"menu":
			Game.goto("menu")
		"freeroam":
			Game.goto("freeroam")
		_:
			if id.begins_with("wpn_"):
				if Game.weapon_action(id.substr(4)):
					Audio.sfx("coin", 0.0, 0.0)
			elif id.begins_with("buy_"):
				if Game.buy(id.substr(4)):
					Audio.sfx("coin", 0.0, 0.0)
