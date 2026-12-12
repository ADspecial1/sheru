extends SceneTree
## All fighter GLBs side by side in idle (toon shader, warehouse arena), for comparing characters.
## godot --path . -s tools/lineup.gd --write-movie OUT/lineup.png --fixed-fps 2 --quit-after 3 [-- <kind>]  (kind: head close-up)

const KINDS := ["rana", "sheru", "vikrant", "karan", "hyena", "jackal", "rhino", "leopard", "bhalu", "naag"]


func _initialize() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	Arena.build(root, "warehouse")
	for i in KINDS.size():
		var f: Node3D = load("res://assets/characters/%s/%s.glb" % [KINDS[i], KINDS[i]]).instantiate()
		root.add_child(f)
		f.position.x = (i - (KINDS.size() - 1) / 2.0) * 1.15
		if KINDS[i] in ["rhino", "bhalu"]:
			f.scale = Vector3.ONE * 1.12
		Toon.set_fx(Toon.apply(f, 2.0, Color(1.0, 0.8, 0.5)), "back_glow", 0.1)
		var ap: AnimationPlayer = f.find_children("*", "AnimationPlayer", true, false)[0]
		ap.play("idle")
		ap.seek(0.5 + i * 0.13, true)
		ap.pause()
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 38
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:  # head close-up, 3/4 view
		var x: float = (KINDS.find(args[0]) - (KINDS.size() - 1) / 2.0) * 1.15
		cam.look_at_from_position(Vector3(x + 0.55, 2.2, 1.3), Vector3(x, 2.05, 0))
	else:
		cam.look_at_from_position(Vector3(0, 1.4, 7.2), Vector3(0, 1.0, 0))
	cam.current = true
