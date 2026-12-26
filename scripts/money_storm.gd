class_name MoneyStorm
## Sheru's special "PAISA BARSAAT": a storm of banknotes over the target, then a pile of cash on it.
## Our own note design (green paper, dark border, gold seal), drawn in code. Cleans itself up.

const NOTE := Vector2(0.3, 0.13)   # metres: oversized on purpose, must read on a phone
static var _note_mat: StandardMaterial3D


static func note_material() -> StandardMaterial3D:
	if _note_mat:
		return _note_mat
	var w := 64
	var h := 28
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.55, 0.78, 0.5))
	for x in w:
		for y in h:
			var edge := mini(mini(x, w - 1 - x), mini(y, h - 1 - y))
			if edge < 2:
				img.set_pixel(x, y, Color(0.12, 0.32, 0.16))
			elif edge < 4:
				img.set_pixel(x, y, Color(0.85, 0.92, 0.75))
			elif Vector2(x - w * 0.68, y - h * 0.5).length() < 7.5:
				img.set_pixel(x, y, Color(0.95, 0.75, 0.25))   # gold seal
			elif x > 8 and x < 30 and (y == 9 or y == 13 or y == 17):
				img.set_pixel(x, y, Color(0.2, 0.42, 0.22))    # print lines
	_note_mat = StandardMaterial3D.new()
	_note_mat.albedo_texture = ImageTexture.create_from_image(img)
	_note_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_note_mat.roughness = 0.9
	return _note_mat


## Rain notes over `pos` (target's feet) and grow a cash pile there. Returns after spawning.
static func spawn(parent: Node3D, pos: Vector3, heap := true) -> void:
	var rain := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = NOTE
	q.material = note_material()
	rain.mesh = q
	rain.amount = 320
	rain.lifetime = 1.9
	rain.one_shot = true
	rain.explosiveness = 0.25
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(2.0, 0.6, 1.2)
	rain.direction = Vector3(0, -1, 0)
	rain.spread = 25.0
	rain.initial_velocity_min = 0.5
	rain.initial_velocity_max = 2.0
	rain.gravity = Vector3(0, -4.0, 0)
	rain.damping_min = 1.0
	rain.damping_max = 2.5        # flutter instead of dropping like rocks
	rain.angular_velocity_min = -360.0
	rain.angular_velocity_max = 360.0
	rain.particle_flag_rotate_y = true
	rain.angle_min = -180.0
	rain.angle_max = 180.0
	parent.add_child(rain)
	rain.global_position = pos + Vector3(0, 4.2, 0)
	rain.emitting = true
	if not heap:   # in mid-air there is nothing to pile up on
		rain.get_tree().create_timer(rain.lifetime + 0.6, false).timeout.connect(rain.queue_free)
		return

	# cash pile: thin note slabs heaped into a mound, grows as the rain lands, then melts away
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var slab := BoxMesh.new()
	slab.size = Vector3(NOTE.x, 0.012, NOTE.y)
	slab.material = note_material()
	mm.mesh = slab
	mm.instance_count = 260
	var rng := RandomNumberGenerator.new()
	for i in mm.instance_count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 1.0
		var y := (1.0 - r) * 1.15 * rng.randf_range(0.55, 1.0)   # mound ~1.1 m: buries a downed fighter
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5))
		mm.set_instance_transform(i, Transform3D(b, Vector3(cos(a) * r * 1.5, y, sin(a) * r * 0.8)))
	var pile := MultiMeshInstance3D.new()
	pile.multimesh = mm
	parent.add_child(pile)
	pile.global_position = pos
	pile.scale = Vector3(1, 0.01, 1)
	var tw := pile.create_tween()
	tw.tween_interval(0.45)
	tw.tween_property(pile, "scale", Vector3.ONE, 0.6).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.4)
	tw.tween_property(pile, "scale", Vector3(1, 0.01, 1), 0.5).set_ease(Tween.EASE_IN)
	tw.tween_callback(pile.queue_free)
	rain.get_tree().create_timer(rain.lifetime + 0.6, false).timeout.connect(rain.queue_free)


## Bands of cash wrapped around a PAISA BARSAAT victim: three spinning rings of notes that snap tight,
## plus a slow drizzle of notes. Child of `target` (follows it). Free with burst().
static func bind(target: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "MoneyBands"
	target.add_child(root)
	var q := QuadMesh.new()
	q.size = NOTE
	q.material = note_material()
	var heights := [0.95, 1.45, 1.95]   # thighs, waist, chest of a 2.35 m fighter
	for k in heights.size():
		var ring := Node3D.new()
		ring.position.y = heights[k]
		root.add_child(ring)
		var n := 14
		for i in n:
			var a := TAU * i / n
			var mi := MeshInstance3D.new()
			mi.mesh = q
			mi.position = Vector3(cos(a), 0, sin(a)) * 0.48
			mi.rotation = Vector3(0.25 * (1 if i % 2 else -1), -a + PI / 2, 0)  # tangent, slightly crumpled
			ring.add_child(mi)
		# snap tight from wide, then keep spinning (alternate directions)
		ring.scale = Vector3(2.4, 1, 2.4)
		var tw := ring.create_tween()
		tw.tween_interval(0.08 * k)
		tw.tween_property(ring, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var spin := ring.create_tween().set_loops()
		var dir := 1.0 if k % 2 == 0 else -1.0
		spin.tween_property(ring, "rotation:y", TAU * dir, 1.1).as_relative()
	var drizzle := CPUParticles3D.new()
	drizzle.mesh = q
	drizzle.amount = 24
	drizzle.lifetime = 1.4
	drizzle.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drizzle.emission_box_extents = Vector3(0.7, 0.1, 0.5)
	drizzle.gravity = Vector3(0, -2.5, 0)
	drizzle.damping_min = 1.5
	drizzle.damping_max = 3.0
	drizzle.angular_velocity_min = -300.0
	drizzle.angular_velocity_max = 300.0
	drizzle.position.y = 3.0
	root.add_child(drizzle)
	return root


## Bands fly off in a burst of notes, then everything frees itself.
static func burst(bands: Node3D) -> void:
	if not is_instance_valid(bands):
		return
	var parent := bands.get_parent().get_parent() as Node3D   # fighter's parent = the fight scene
	var pop := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = NOTE
	q.material = note_material()
	pop.mesh = q
	pop.amount = 90
	pop.lifetime = 1.2
	pop.one_shot = true
	pop.explosiveness = 0.95
	pop.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	pop.emission_sphere_radius = 0.5
	pop.direction = Vector3(0, 1, 0)
	pop.spread = 180.0
	pop.initial_velocity_min = 3.0
	pop.initial_velocity_max = 6.5
	pop.gravity = Vector3(0, -7.0, 0)
	pop.damping_min = 0.5
	pop.damping_max = 1.5
	pop.angular_velocity_min = -600.0
	pop.angular_velocity_max = 600.0
	parent.add_child(pop)
	pop.global_position = bands.global_position + Vector3(0, 1.45, 0)
	pop.emitting = true
	pop.get_tree().create_timer(1.8, false).timeout.connect(pop.queue_free)
	bands.queue_free()
