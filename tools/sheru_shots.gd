extends Node
## Live on the big screen: … --resolution 1440x900 res://tools/sheru_shots.tscn -- live   (drag = turn, scroll = zoom, space = next move, left/right = next character)
var cam: Camera3D
var anim: AnimationPlayer
var yaw := 0.0
var dist := 5.6
var held := false
var clip := 0
var tag: Label
var body: Node3D
var who_i := 0
const CAST := ["lion", "old_lion", "chota", "tiger", "karan", "hyena", "jackal", "rhino", "leopard", "panther", "zara", "meera", "bear", "snake"]
const NAMES := ["SHERU", "DADA JI", "CHOTA SHERU", "VIKRANT", "KARAN", "HYENA", "JACKAL", "RHINO", "LEOPARD", "PANTHER", "ZARA", "MEERA", "BHALU", "NAAG"]
const SHOW := ["idle_casual", "walk", "run", "idle", "roar", "jump", "punch1", "m_body", "m_elbow", "m_hook", "uppercut", "kick", "m_side", "m_round", "m_sweep", "m_knee", "air_punch", "air_kick", "air_spin"]


func _input(e: InputEvent) -> void:
	if cam == null:
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			held = e.pressed
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			dist = clampf(dist * (0.95 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.05), 1.4, 7.0)
	elif e is InputEventMouseMotion and held:
		yaw += e.relative.x * 0.008
	elif e.is_action_pressed("ui_right") or e.is_action_pressed("ui_left"):
		who_i = posmod(who_i + (1 if e.is_action_pressed("ui_right") else -1), CAST.size())
		var par := body.get_parent()
		body.free()
		body = _make(CAST[who_i])
		par.add_child(body)
		anim = Beast.anim(body)
		_play()
	elif e.is_action_pressed("ui_accept"):
		clip += 1
		_play()


func _make(who: String) -> Node3D:
	var kid := who == "chota"
	var worn: Dictionary = Game.wardrobe
	if kid:
		Game.wardrobe = {"top": "shirt", "bottom": "cargo", "shoes": "sneaker", "acc": [], "top_style": "default", "bottom_style": "default", "owned": []}
	var m := Beast.glb("lion" if kid else who)
	if who == "bear":
		m.scale = Vector3.ONE * 0.77   # bigger than the frame
	Game.wardrobe = worn
	if kid:
		Beast.unscar(m)
		(m.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).add_child(preload("res://scripts/chota.gd").Kid.new())
		m.scale = Vector3.ONE * 0.62
	return m


func _play() -> void:
	var have := SHOW.filter(func(n): return anim.has_animation(n))
	var n: String = have[clip % have.size()]
	anim.play(n)
	tag.text = "%s   (%s)\narrow left / right: character    space: next move    drag: turn    scroll: zoom" % [NAMES[who_i], n]


func _process(d: float) -> void:
	if cam == null:
		return
	if not held:
		yaw += d * 0.35
	if not anim.is_playing():
		anim.play(anim.assigned_animation)
	var at := Vector3(0, lerpf(1.95, 1.17, clampf((dist - 1.8) / 3.0, 0, 1)), 0)
	cam.look_at_from_position(at + Vector3(-sin(yaw), 0.05, -cos(yaw)) * dist, at)

## Final-look check: Sheru dressed, large, 8 angles. godot --path . --resolution 192x108 res://tools/sheru_shots.tscn -- OUTDIR
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var vp := SubViewport.new(); vp.size = Vector2i(900, 1100); vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(vp)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-38, 145, 0); l.shadow_enabled = true; l.light_energy = 1.1; vp.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-15, -60, 0); l2.light_energy = 0.35; vp.add_child(l2)
	var we := WorldEnvironment.new(); we.environment = Environment.new(); we.environment.background_mode = Environment.BG_COLOR; we.environment.background_color = Color(0.32, 0.35, 0.4); we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.environment.ambient_light_color = Color(0.8, 0.85, 1); we.environment.ambient_light_energy = 0.45; vp.add_child(we)
	var c := Camera3D.new(); vp.add_child(c); c.fov = 26; c.current = true
	Game.wardrobe = {"top": "suit", "bottom": "trousers", "shoes": "oxford", "acc": ["chains"], "top_style": "default", "bottom_style": "default", "owned": []}
	var who: String = (OS.get_cmdline_user_args() + PackedStringArray(["", "lion"]))[1] if OS.get_cmdline_user_args().size() > 1 else "lion"
	var m := _make(who); vp.add_child(m)
	var ap := Beast.anim(m)
	if out == "live":
		vp.size = get_window().size * 2      # drawn at double size, then shrunk: smooth edges
		get_window().size_changed.connect(func(): vp.size = get_window().size * 2)
		get_window().title = "Sheru: live view"
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		var r := TextureRect.new(); r.texture = vp.get_texture(); r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.set_anchors_preset(Control.PRESET_FULL_RECT); r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; add_child(r)
		tag = Label.new(); tag.position = Vector2(24, 20); tag.add_theme_font_size_override("font_size", 22); add_child(tag)
		cam = c; anim = ap; body = m; who_i = maxi(0, CAST.find(who)); _play()
		return
	var full := Vector3(0, 1.17, 0); var bust := Vector3(0, 1.95, 0)
	for s in [["a_front", 0, 5.9, full], ["b_34", 35, 5.9, full], ["c_side", 90, 5.9, full], ["d_back", 180, 5.9, full], ["i_torso", 12, 2.9, Vector3(0, 1.25, 0)], ["j_torso34", 50, 2.9, Vector3(0, 1.25, 0)], ["e_face", 0, 2.1, bust], ["f_face34", 35, 2.1, bust], ["g_faceside", 90, 2.1, bust], ["h_faceback", 180, 2.2, bust]]:
		ap.play("idle_casual"); ap.seek(0.1, true); ap.pause()
		var a := deg_to_rad(s[1])
		c.look_at_from_position(s[3] + Vector3(-sin(a), 0.05, -cos(a)) * s[2], s[3])
		for q in (12 if who == "old_lion" else 3):
			await get_tree().process_frame
			RenderingServer.force_draw(false)
		vp.get_texture().get_image().save_png(out + "/" + s[0] + ".png")
	get_tree().quit()
