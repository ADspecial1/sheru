extends SceneTree
## Shader check: plain vs toon side by side.
## Godot --path . -s tools/toon_preview.gd --write-movie OUT/toon.png --fixed-fps 1 --quit-after 3

func _initialize() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.34, 0.4)
	env.environment.ambient_light_color = Color(0.35, 0.35, 0.4)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	root.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 150, 0)
	root.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, -20, 0)
	rim.light_color = Color(1, 0.8, 0.5)
	rim.light_energy = 1.5
	root.add_child(rim)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.3, -4.2), Vector3(0, 1.0, 0))
	for i in 2:
		var b = Beast.build("lion", Color(0.92, 0.89, 0.83), Color(0.9, 0.89, 0.86), Color(1, 0.7, 0.26))
		b.position = Vector3(-0.9 + 1.8 * i, 0, 0)
		root.add_child(b)
		var ball := MeshInstance3D.new()
		ball.mesh = SphereMesh.new()
		ball.scale = Vector3.ONE * 0.35
		ball.position = Vector3(-0.9 + 1.8 * i, 0.2, 0.7)
		var g := StandardMaterial3D.new()
		g.albedo_color = Color(1, 0.7, 0.26)
		g.metallic = 1.0
		g.roughness = 0.25
		ball.material_override = null
		ball.set_surface_override_material(0, g)
		b.add_child(ball)
		ball.position = Vector3(0, 0.2, -0.7)
		if i == 1:
			var mats := Toon.apply(b)
			print("toon materials: ", mats.size())
