extends SceneTree
## Renders a 3/4 studio thumbnail of every named car → assets/ui/cars/<kind>.png (garage cards).
## Run windowed (needs a GPU): godot --path . -s res://tools/car_thumbs.gd
const CarScript := preload("res://scripts/car.gd")


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(320, 200)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 30
	cam.position = Vector3(5.0, 2.1, -6.2)   # front three-quarter (cars face -Z)
	vp.add_child(cam)
	cam.look_at(Vector3(0, 0.55, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 1.5
	vp.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.35, 0.5, 0.75)
	sm.sky_horizon_color = Color(0.95, 0.85, 0.7)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.78, 0.75)
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	for kind in CarScript.KINDS:
		if CarScript.KINDS[kind]["name"] == "":
			continue
		if FileAccess.file_exists("res://assets/ui/cars/%s.png" % kind) and not "--all" in OS.get_cmdline_user_args():
			continue   # only new cars (pass -- --all to redo every thumbnail)
		var m: Node3D = load("res://assets/world/cars/%s.glb" % kind).instantiate()
		vp.add_child(m)
		for f in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("res://assets/ui/cars/%s.png" % kind)
		print("THUMB ", kind)
		m.free()
	quit()
