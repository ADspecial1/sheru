extends SceneTree
## Two characters full-body (front 3/4 + back), playing an animation — character QA stills.
## godot --path . -s tools/pair_view.gd --write-movie OUT/p.png --fixed-fps 10 --quit-after 30 -- bhalu naag [walk]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var kinds := [a[0], a[1]] if a.size() >= 2 else ["bhalu", "naag"]
	var clip: String = a[2] if a.size() >= 3 else "idle"
	var root := Node3D.new()
	get_root().add_child(root)
	Arena.build(root, "warehouse")
	for i in 4:
		var k: String = kinds[i % 2]
		var f: Node3D = load("res://assets/characters/%s/%s.glb" % [k, k]).instantiate()
		root.add_child(f)
		f.position.x = (i - 1.5) * 1.3
		f.scale = Vector3.ONE * (1.3 if k == "bhalu" else 1.0)
		f.rotation.y = 0.5 if i < 2 else PI + 0.4
		Toon.set_fx(Toon.apply(f, 2.0, Color(1.0, 0.8, 0.5)), "back_glow", 0.1)
		var ap: AnimationPlayer = f.find_children("*", "AnimationPlayer", true, false)[0]
		ap.play(clip if ap.has_animation(clip) else "idle")
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 40
	cam.look_at_from_position(Vector3(0, 1.3, 6.0), Vector3(0, 0.95, 0))
	cam.current = true
