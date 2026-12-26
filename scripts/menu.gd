extends Node3D
## Main menu (MONSOON NIGHT): painted Sheru in the rain, all drawn by menu_ui.gd. The old 3D courtyard set is kept in
## art/ui_monsoon/menu_3d_stage.gd.txt.

var ui: Control


func _ready() -> void:
	if Game.debug_screen != "":
		var d := Game.debug_screen
		Game.debug_screen = ""
		Game.boot_intro_done = true
		Game.goto(d)
		return
	if not Game.boot_intro_done:
		Game.boot_intro_done = true
		Game.goto("intro")
		return
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_script(preload("res://scripts/menu_ui.gd"))
	layer.add_child(ui)
	ui.chosen.connect(_on_chosen)
	Audio.music("music_menu")


func _on_chosen(id: String) -> void:
	Audio.sfx("click", 0.0, 0.0)
	match id:
		"story":
			if Game.intro_seen:
				Game.goto("interlude")
			else:   # first time: the story trailer, then the Chapter 1 cutscene
				Game.trailer_next = "cutscene"
				Game.goto("trailer")
		"freeroam":
			Game.goto("freeroam")
		"intro":
			Game.trailer_next = "menu"
			Game.goto("trailer")
		"reset":
			Game.reset()
			ui.queue_redraw()
