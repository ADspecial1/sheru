extends SceneTree
## Step-4 check: real Sheru GLB with the toon shader, in the game's arenas, under fight lighting.
## godot --path . -s tools/sheru_preview.gd --write-movie OUT/sheru.png --fixed-fps 1 --quit-after 13
## One shot per 2 frames (frame N shows the shot set at N-1).

const GLB := "res://assets/characters/sheru/sheru.glb"
# arena, camera position, look-at, fov
const SHOTS := [
	["street_night", Vector3(0, 2.2, 12), Vector3(0, 1.25, 0), 42.0],     # in-game fight camera
	["street_night", Vector3(1.2, 1.3, 4.2), Vector3(0, 1.05, 0), 40.0],  # full body
	["warehouse", Vector3(-1.4, 0.9, 3.6), Vector3(0, 1.15, 0), 40.0],     # low hero angle
	["mansion_night", Vector3(0.5, 1.75, 1.6), Vector3(0, 1.62, 0), 32.0], # face
	["market", Vector3(1.0, 1.4, 4.0), Vector3(0, 1.05, 0), 40.0],
	["mansion_gate", Vector3(-1.2, 1.4, 4.0), Vector3(0, 1.05, 0), 40.0],
]

var stage: Node3D
var cam: Camera3D
var frame := 0


func _initialize() -> void:
	cam = Camera3D.new()
	get_root().add_child(cam)
	cam.current = true
	_shot(0)


func _process(_dt: float) -> bool:
	frame += 1
	if frame % 2 == 0 and frame / 2 < SHOTS.size():
		_shot(frame / 2)
	return false


func _shot(i: int) -> void:
	var s: Array = SHOTS[i]
	if stage == null or stage.get_meta("arena") != s[0]:
		if stage:
			stage.free()
		stage = _build(s[0])
	cam.fov = s[3]
	cam.look_at_from_position(s[1], s[2])
	print("[preview] shot ", i, " ", s[0])


func _build(arena: String) -> Node3D:
	var root := Node3D.new()
	root.set_meta("arena", arena)
	get_root().add_child(root)
	Arena.build(root, arena)
	var sheru: Node3D = load(GLB).instantiate()
	root.add_child(sheru)
	var mats := Toon.apply(sheru, 2.0, Color(1.0, 0.8, 0.5))
	Toon.set_fx(mats, "back_glow", 0.1)  # white fur blooms at the default 0.25
	for ap in sheru.find_children("*", "AnimationPlayer", true, false):
		ap.play(ap.get_animation_list()[0])
	print("[preview] toon mats ", mats.size(), " anims ", sheru.find_children("*", "AnimationPlayer", true, false).map(func(a): return a.get_animation_list()))
	# old procedural Sheru for comparison, fight-camera distance
	var old = Beast.build("lion", Color(0.92, 0.89, 0.83), Color(0.9, 0.89, 0.86), Color(1, 0.7, 0.26))
	old.position = Vector3(-2.4, 0, 0)
	old.rotation_degrees.y = 180
	root.add_child(old)
	Toon.apply(old)
	return root
