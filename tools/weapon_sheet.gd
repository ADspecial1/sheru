extends Node
## Every weapon model on one sheet: godot --path . --audio-driver Dummy --resolution 192x108 res://tools/weapon_sheet.tscn -- OUT.png
const IDS := ["pistol", "revolver", "donali", "toofan", "baaz", "paisa_top", "kabaad_top", "brahmastra", "dahaad", "kabaad_bomb", "sone_bomb", "bijli_gola", "talwar", "hathoda", "kaanta", "bijli_gada", "chhadi", "mukke"]


## Second argument = a folder: also writes shop cards (see-through, 512 px) for the six guns that have no owner picture.


func _ready() -> void:
	Game.set_process(false)
	var vp := SubViewport.new()
	vp.size = Vector2i(560, 340)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.62, 0.65, 0.7)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.85, 0.9, 1.0)
	we.environment.ambient_light_energy = 0.8
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 60, 0)
	sun.light_energy = 1.4
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var sheet := Image.create(560 * 3, 340 * 6, false, Image.FORMAT_RGBA8)
	for i in IDS.size():
		var m: Node3D = preload("res://scripts/weapon_models.gd").make(IDS[i])
		m.scale = Vector3.ONE
		vp.add_child(m)
		var mi: MeshInstance3D = m.find_children("*", "MeshInstance3D", true, false)[0]
		var b := mi.get_aabb()
		var c := b.get_center()
		cam.size = maxf(b.size.y, b.size.z * 0.62) * 1.15
		cam.look_at_from_position(c + Vector3(3, 1.0, -1.4), c)
		if IDS[i] == "mukke":
			cam.look_at_from_position(c + Vector3(0.6, 3, 1.2), c)
			cam.size = 0.1
		for k in 4:
			await get_tree().process_frame
		RenderingServer.force_draw(false)
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(im, Rect2i(0, 0, 560, 340), Vector2i(i % 3 * 560, i / 3 * 340))
		if i < 6 and OS.get_cmdline_user_args().size() > 1:
			vp.size = Vector2i(512, 512)
			vp.transparent_bg = true
			cam.size = maxf(b.size.y, b.size.z) * 1.02
			for k in 4:
				await get_tree().process_frame
			RenderingServer.force_draw(false)
			vp.get_texture().get_image().save_png(OS.get_cmdline_user_args()[1] + "/%s.png" % IDS[i])
			vp.transparent_bg = false
			vp.size = Vector2i(560, 340)
		m.free()
	sheet.save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
