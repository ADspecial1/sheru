extends Node
## Dressed Sheru through the real game path (Beast.glb + wardrobe + toon), rendered offscreen to PNGs.
## godot --path . --audio-driver Dummy --resolution 192x108 --position 0,0 --always-on-top res://tools/sheru_look.tscn -- OUTDIR
## → OUTDIR/looks.png (outfits: face + 3/4) and OUTDIR/clips.png (one tile per animation clip)

const LOOKS := [
	["suit", "trousers", "oxford", ["chains"]], ["suit", "trousers", "oxford", ["shades", "chains"]],
	["sherwani", "churidar", "jutti", ["safa", "shades", "chains"]], ["kurta", "dhoti", "kolhapuri", ["chains"]],
	["jacket", "cargo", "boot", ["shades"]], ["shirt", "cargo", "sneaker", ["chains"]], ["bandhgala", "churidar", "jutti", ["safa"]],
]
const VIEWS := [[Vector3(0, 2.2, -1.75), Vector3(0, 2.0, 0)], [Vector3(-1.5, 2.45, -1.4), Vector3(0, 1.95, 0)],
	[Vector3(1.9, 2.1, 0.2), Vector3(0, 1.95, 0)], [Vector3(0.9, 2.7, 1.9), Vector3(0, 1.9, 0)], [Vector3(-1.6, 1.5, -4.2), Vector3(0, 1.2, 0)]]
const T := 360


func _ready() -> void:
	Game.set_process(false)
	var out: String = OS.get_cmdline_user_args()[0]
	var vp := SubViewport.new()
	vp.size = Vector2i(T, T)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	var sun := DirectionalLight3D.new()      # neutral daylight: true colours
	sun.rotation_degrees = Vector3(-38, 155, 0)
	root.add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.42, 0.46, 0.52)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.8, 0.85, 0.95)
	we.environment.ambient_light_energy = 0.45
	root.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 38
	vp.add_child(cam)
	cam.current = true
	var sheet := Image.create(T * VIEWS.size(), T * LOOKS.size(), false, Image.FORMAT_RGB8)
	for i in LOOKS.size():
		var l: Array = LOOKS[i]
		Game.wardrobe = {"top": l[0], "bottom": l[1], "shoes": l[2], "acc": l[3], "top_style": "default", "bottom_style": "default", "owned": []}
		var m := Beast.glb("lion")
		root.add_child(m)
		Beast.anim(m).play("idle")
		for j in VIEWS.size():
			cam.look_at_from_position(VIEWS[j][0], VIEWS[j][1])
			await _shot(vp, sheet, j, i)
		if i < LOOKS.size() - 1:
			m.free()
		else:
			sheet.save_png(out + "/looks.png")
			m.free()
	Game.wardrobe = {"top": "suit", "bottom": "trousers", "shoes": "oxford", "acc": ["chains"], "top_style": "default", "bottom_style": "default", "owned": []}
	var s := Beast.glb("lion")
	root.add_child(s)
	var ap := Beast.anim(s)
	var clips := ap.get_animation_list()
	var cs := Image.create(T * 6, T * ceili(clips.size() / 6.0), false, Image.FORMAT_RGB8)
	cam.look_at_from_position(Vector3(-2.2, 1.7, -3.6), Vector3(0, 1.2, 0))
	for i in clips.size():
		ap.play(clips[i])
		ap.seek(ap.get_animation(clips[i]).length * 0.45, true)
		ap.pause()
		await _shot(vp, cs, i % 6, i / 6)
	cs.save_png(out + "/clips.png")
	# UI cut-out: suit bust, transparent background → OUTDIR/bust.png
	we.environment.background_mode = Environment.BG_CLEAR_COLOR
	vp.transparent_bg = true
	vp.size = Vector2i(1024, 1024)
	vp.msaa_3d = Viewport.MSAA_8X
	ap.play("idle_casual")
	ap.seek(0.1, true)
	ap.pause()
	cam.fov = 24
	cam.look_at_from_position(Vector3(-0.75, 2.25, -3.6), Vector3(0, 1.98, 0))
	for k in 4:
		await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out + "/bust.png")
	# splash key art: full body → OUTDIR/hero.png (copy to art/renders/sheru_hero_cut.png, run make_splash_icon.py)
	vp.size = Vector2i(1200, 1800)
	cam.fov = 26
	cam.look_at_from_position(Vector3(-1.6, 1.7, -6.0), Vector3(0, 1.25, 0))
	for k in 4:
		await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out + "/hero.png")
	print("[look] ok ", clips.size(), " ", clips)
	get_tree().quit()


func _shot(vp: SubViewport, sheet: Image, x: int, y: int) -> void:
	for k in 3:
		await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	sheet.blit_rect(im, Rect2i(0, 0, T, T), Vector2i(x * T, y * T))
