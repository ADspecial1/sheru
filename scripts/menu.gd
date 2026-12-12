extends Node3D
## Main menu: Sheru under a spotlight, Vikrant in the shadows, big gold title.

var sheru: Node3D
var vikrant: Node3D
var ui: Control
var _t := 0.0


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
	Arena.build(self, "mansion_night")
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam.position = Vector3(2.6, 1.7, 6.2)
	cam.look_at(Vector3(2.6, 1.5, 0))
	cam.current = true

	sheru = _model("lion", Color(0.82, 0.58, 0.28), Color(0.08, 0.08, 0.1), Color(0.85, 0.1, 0.1), "stand")
	sheru.position = Vector3(0.9, 0, 0.5)
	sheru.rotation.y = PI + 0.35
	add_child(sheru)
	if not Beast.anim(sheru):  # arms crossed (box model)
		sheru.get_node("ArmL").rotation = Vector3(1.3, 0, 0.8)
		sheru.get_node("ArmR").rotation = Vector3(1.2, 0, -0.8)

	vikrant = _model("tiger", Color(0.95, 0.5, 0.12), Color(0.92, 0.92, 0.95), Color(0.1, 0.1, 0.1), "idle")
	vikrant.position = Vector3(-0.9, 0, -2.2)
	vikrant.rotation.y = PI - 0.4
	add_child(vikrant)

	var spot := SpotLight3D.new()
	spot.position = Vector3(0.9, 6, 3)
	spot.look_at_from_position(spot.position, Vector3(0.9, 1, 0.5))
	spot.light_color = Color(1, 0.85, 0.6)
	spot.light_energy = 6.0
	spot.spot_angle = 22
	spot.spot_range = 12
	spot.shadow_enabled = true
	add_child(spot)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.5, 2.5, -3)
	rim.light_color = Color(1, 0.3, 0.15)
	rim.light_energy = 1.5
	rim.omni_range = 4
	add_child(rim)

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


func _process(delta: float) -> void:
	_t += delta
	if not Beast.anim(sheru):
		sheru.get_node("Head").rotation.y = sin(_t * 0.6) * 0.15
		sheru.position.y = sin(_t * 1.6) * 0.015
		sheru.get_node("Tail").rotation.z = sin(_t * 1.2) * 0.5
		vikrant.get_node("Head").rotation.y = sin(_t * 0.4 + 1.0) * 0.2


## Baked GLB playing `clip` (looping), or the old box model if the GLB is missing.
func _model(kind: String, fur: Color, suit: Color, accent: Color, clip: String) -> Node3D:
	var m := Beast.glb(kind)
	if not m:
		return Beast.build(kind, fur, suit, accent)
	Beast.anim(m).play(clip)
	return m
