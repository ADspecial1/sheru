extends Node
## Camera jitter + frame-time probe. `godot --audio-driver Dummy --disable-vsync --max-fps 90 --path . -- --screen=freeroam --demo=jitter[=car]`
## Env: JIT_SECS (sample time, 4), JIT_SHOT=<png> (last frame), JIT_NOHEAD (car: no heading swing),
##   JIT_AT="x,z" (start spot), JIT_MOVE="x,y" (held joystick), JIT_SPRINT (RUN on: walk/run clip flips),
##   JIT_FACING (moonwalk check), JIT_WALLS (NPCs inside walls), JIT_GUARD_SHOT=<png with %d> (guard close-ups),
##   JIT_TEXFIX=<png>|nomip (swap the guards' albedo for a test).
## (needs a real window: headless never builds freeroam). Sheru runs (or drives) straight for 4 s;
## right before each draw it projects his rendered position through the rendered camera.
## A smooth follow keeps him still on screen: JITTER = mean frame-to-frame change of his screen motion (px on a 1000 px screen; smooth ≈ 0).
## Hooked from wasted.gd setup, like perf_probe.gd.

var fr
var _px := []
var _dt := []
var _on := false
var _mv := Vector2(0, -1)   # JIT_MOVE="x,y": joystick vector held for the whole run (diagonal stop-start check)
var _spd := []
var _clips := 0
var _last_clip := ""


func setup(freeroam) -> void:
	fr = freeroam
	if OS.has_environment("JIT_MOVE"):
		var v := OS.get_environment("JIT_MOVE").split(",")
		_mv = Vector2(float(v[0]), float(v[1]))
	process_priority = 1000   # after the HUD rewrites controls.move
	process_physics_priority = -1000
	_run.call_deferred()


func _run() -> void:
	await get_tree().create_timer(4.0).timeout   # world streamed in
	fr.player.global_position = Vector3(-60, 2, 60)   # open city road (z 60), run/drive toward +x
	if OS.has_environment("JIT_AT"):   # "x,z": somewhere else (ground height from the terrain)
		var a := OS.get_environment("JIT_AT").split(",")
		var x := float(a[0])
		var z := float(a[1])
		fr.player.global_position = Vector3(x, (fr.terrain.lift(x, z) if fr.terrain else 0.0) + 1.5, z)
	fr.player.reset_physics_interpolation()
	fr.rig.yaw = -PI / 2
	fr.rig.global_position = fr.player.global_position
	await get_tree().create_timer(0.5).timeout
	if "--demo=jitter=car" in Game.args():
		var car = fr.cars[0]
		car.global_position = fr.player.global_position + Vector3(0, 1, 0)
		car.rotation = Vector3(0, -PI / 2, 0)
		car.reset_physics_interpolation()
		fr.car = car
		fr._enter_car()
		if OS.has_environment("JIT_NOHEAD"):
			fr.rig.follow_heading = false
		await get_tree().create_timer(1.0).timeout
	if OS.has_environment("JIT_SPRINT"):
		fr.controls.sprint_on = true
	if OS.has_environment("JIT_FACING"):
		await _facing_check()
	if OS.has_environment("JIT_WALLS"):
		await _wall_check()
	RenderingServer.frame_pre_draw.connect(_sample)
	await get_tree().create_timer(1.5).timeout   # reach steady speed, camera settles
	_px.clear()
	_dt.clear()
	var p0: Vector3 = fr.rig.target.global_position
	_on = true
	await get_tree().create_timer(float(OS.get_environment("JIT_SECS")) if OS.has_environment("JIT_SECS") else 4.0).timeout
	_on = false
	if OS.has_environment("JIT_TEXFIX"):   # guard albedo from the raw PNG: "mip" (lossless + mipmaps) or "nomip"
		var fx := OS.get_environment("JIT_TEXFIX")
		var img := Image.load_from_file(fx if fx.ends_with(".png") else ProjectSettings.globalize_path("res://assets/characters/rhino/rhino_rhino_albedo.png"))
		if fx != "nomip":
			img.generate_mipmaps()
		var tex := ImageTexture.create_from_image(img)
		var swapped := 0
		for gd in fr.guards:
			for mi in (gd["node"] as Node3D).find_children("*", "MeshInstance3D", true, false):
				for si in mi.get_surface_override_material_count():
					var sm = mi.get_surface_override_material(si)
					if sm is ShaderMaterial and sm.get_shader_parameter("albedo_tex"):
						sm.set_shader_parameter("albedo_tex", tex)
						swapped += 1
		print("[jitter] texfix swapped %d guard materials, image %s" % [swapped, img.get_size()])
	if OS.has_environment("JIT_GUARD_SHOT"):   # close-ups of bodyguard 0 while it walks: front, side, back
		var g: Node3D = fr.guards[0]["node"]
		var c := Camera3D.new()
		c.fov = 40
		add_child(c)
		c.current = true
		for k in 3:
			var ang := g.rotation.y + k * PI / 2
			var at := g.global_position + Vector3(-sin(ang), 0, -cos(ang)) * float(OS.get_environment("JIT_GDIST") if OS.has_environment("JIT_GDIST") else "6") + Vector3(0, 1.6, 0)
			for f in 6:
				c.global_position = at
				c.look_at(g.global_position + Vector3(0, 1.1, 0))
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(OS.get_environment("JIT_GUARD_SHOT") % k)
	if OS.has_environment("JIT_SHOT"):
		get_viewport().get_texture().get_image().save_png(OS.get_environment("JIT_SHOT"))
	print("[jitter] moved %.1f m, target %s, cam current %s" % [fr.rig.target.global_position.distance_to(p0), fr.rig.target.name, fr.rig.cam.current])
	var jit := 0.0
	for i in range(1, _px.size() - 1):   # 2nd difference: smooth drift ~0, back-and-forth stutter large
		jit += (_px[i + 1] - _px[i] * 2.0 + _px[i - 1]).length()
	jit /= maxf(1, _px.size() - 2)
	var spikes := _dt.filter(func(x): return x > 20.0).size()
	_dt.sort()
	var n := _dt.size()
	print("[jitter] JITTER %.2f px  frames %d  ms mean %.1f p95 %.1f max %.1f  spikes>20ms %d" % [jit, n,
		_dt.reduce(func(a, b): return a + b, 0.0) / maxf(1, n), _dt[int(n * 0.95)], _dt[n - 1], spikes])
	if _spd.size() > 0:
		var mean: float = _spd.reduce(func(a, b): return a + b, 0.0) / _spd.size()
		var dips := 0
		for i in range(1, _spd.size()):
			if _spd[i] < mean * 0.6 and _spd[i - 1] >= mean * 0.6:
				dips += 1
		print("[jitter] WALK speed mean %.2f min %.2f max %.2f  dips<60%% %d  clip changes %d (now %s)" % [mean, _spd.min(), _spd.max(), dips, _clips, _last_clip])
	get_tree().quit()


func _physics_process(_d: float) -> void:
	if fr and fr.controls:
		fr.controls.move = _mv   # held joystick, before the player/car read it
	if _on and fr.rig.target == fr.player:
		var sp := Vector2(fr.player.velocity.x, fr.player.velocity.z).length()
		if _spd.size() > 0 and sp < _spd[-1] - 1.0:   # a sudden drop: what is Sheru touching?   # a dip: what is Sheru touching?
			var pl: CharacterBody3D = fr.player
			var hits := []
			for i in pl.get_slide_collision_count():
				var c := pl.get_slide_collision(i)
				var o = c.get_collider()
				hits.append("%s n=%s y=%.2f" % [o.name if o else "?", c.get_normal().snapped(Vector3.ONE * 0.01), c.get_position().y - pl.global_position.y])
			print("[jitter] dip %.2f→%.2f t+%.1fs stamina %.2f at %s floor %s: %s" % [_spd[-1], sp, _spd.size() / 60.0, pl.stamina, pl.global_position.snapped(Vector3.ONE * 0.1), pl.is_on_floor(), hits])
		_spd.append(sp)
		var a = fr.player.anim
		if a and a.current_animation != _last_clip:
			_clips += 1
			_last_clip = a.current_animation


func _process(delta: float) -> void:
	if _on:
		_dt.append(delta * 1000.0)
		if delta > 0.02:
			print("[jitter] spike %.0f ms at t+%.2f s, x %.0f" % [delta * 1000.0, _dt.size() / 90.0, fr.rig.target.global_position.x])


func _sample() -> void:
	if not _on:
		return
	var cam: Camera3D = fr.rig.cam
	var t: Node3D = fr.rig.target
	var p := t.get_global_transform_interpolated().origin + Vector3(0, 1, 0)
	var ct := cam.get_global_transform_interpolated()
	var local := ct.affine_inverse() * p   # camera space: x/y over depth = screen position
	_px.append(Vector2(local.x, local.y) / -local.z * 1000.0)   # px on a 1000 px tall screen


## Moonwalk check: every moving walker / guard should face (-Z, the Beast model forward) where it goes.
func _facing_check() -> void:
	var tr = fr.find_child("Traffic", false, false)
	var bodies := []
	if tr:
		for w in tr.walkers:
			bodies.append(w["node"])
	for g in fr.guards:
		bodies.append(g["node"])
	var before := {}
	for b in bodies:
		before[b] = (b as Node3D).global_position
	await get_tree().create_timer(0.5).timeout
	var fwd := 0
	var back := 0
	for b in bodies:
		var n := b as Node3D
		var mv: Vector3 = n.global_position - before[b]
		mv.y = 0.0
		if not n.is_visible_in_tree() or mv.length() < 0.2:
			continue
		if (-n.global_transform.basis.z).dot(mv.normalized()) > 0.0:
			fwd += 1
		else:
			back += 1
			print("[jitter]   backward: %s guard=%s moved %s yaw %.2f" % [n.name, fr.guards.any(func(g): return g["node"] == n), mv.snapped(Vector3.ONE * 0.01), n.rotation.y])
	print("[jitter] FACING moving NPCs: %d forward, %d BACKWARD (moonwalk)" % [fwd, back])


## Through-walls check: sample 120 frames, count NPC bodies whose chest point is inside static world geometry.
func _wall_check() -> void:
	var tr = fr.find_child("Traffic", false, false)
	var q := PhysicsPointQueryParameters3D.new()
	q.collision_mask = 1
	q.collide_with_areas = false
	var inside := {"walker": 0, "guard": 0}
	var total := {"walker": 0, "guard": 0}
	var ex := []
	for f in 120:
		await get_tree().physics_frame
		var space: PhysicsDirectSpaceState3D = fr.get_world_3d().direct_space_state
		var list := []
		for w in tr.walkers:
			list.append(["walker", w["node"]])
		for g in fr.guards:
			list.append(["guard", g["node"]])
		for e in list:
			var n: Node3D = e[1]
			if not n.is_visible_in_tree():
				continue
			total[e[0]] += 1
			q.position = n.global_position + Vector3(0, 1.0, 0)
			var hit: Array = space.intersect_point(q, 4).filter(func(h): return h["collider"] is StaticBody3D)
			if hit.size() > 0:
				inside[e[0]] += 1
				if ex.size() < 6 and not ex.any(func(x): return x.ends_with(str(n.global_position.snapped(Vector3.ONE * 0.1)))):
					var c: Node = hit[0]["collider"]
					ex.append("%s in %s (%s, body at %s, talk=%s) at %s" % [e[0], c.name, c.get_children().map(func(k): return str(k.name)).slice(0, 5), c.global_position.snapped(Vector3.ONE * 0.1),
						tr.walkers.filter(func(w): return w["node"] == n).map(func(w): return w["talk"]), n.global_position.snapped(Vector3.ONE * 0.1)])
	print("[jitter] WALLS walker %d/%d samples inside, guard %d/%d  e.g. %s" % [inside["walker"], total["walker"], inside["guard"], total["guard"], ex])
