extends Node
## G8 census: `--demo=perf --perf-only=N --census` (windowed). 5 s in, lists every visible GeometryInstance3D
## under freeroam's direct StaticBody3D children that is in the camera frustum and inside its visibility range,
## grouped by (kind, mesh class, why the Batcher skipped it), biggest first. Hooked from wasted.gd setup.

var fr


func setup(freeroam) -> void:
	fr = freeroam
	_run.call_deferred()


func _run() -> void:
	await get_tree().create_timer(5.0).timeout
	var pr := 0.0
	var ph := 0.0
	var nav := 0.0
	for i in 120:   # CPU ms per frame, averaged over 120 frames
		await get_tree().process_frame
		pr += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		nav += Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	print("[census] CPU ms/frame: process %.2f  physics %.2f  nodes %d  bodies active %d  pairs %d" % [pr / 120.0, ph / 120.0, nav / 120.0,
		Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)])
	if OS.has_environment("CENSUS_SHOT"):
		get_viewport().get_texture().get_image().save_png(OS.get_environment("CENSUS_SHOT"))
	if "--census-cpu" in Game.args():
		await _cpu_by_script()
	var cam := get_viewport().get_camera_3d()
	var planes := cam.get_frustum()
	var cp := cam.global_position
	var tally := {}
	var where := {}
	for sb in fr.get_children():
		if not (sb is StaticBody3D) or not sb.visible:
			continue
		for g in sb.find_children("*", "GeometryInstance3D", true, false):
			if not g.is_visible_in_tree():
				continue
			var p: Vector3 = g.global_position
			var d := p.distance_to(cp)
			if g.visibility_range_end > 0.0 and d > g.visibility_range_end:
				continue
			var inside := true
			for pl in planes:
				if pl.distance_to(p) > 30.0:   # generous: centre may sit outside while the mesh is seen
					inside = false
					break
			if not inside:
				continue
			var m = g.get("mesh")
			var why := "deep" if g.get_parent() != sb else ""
			if g is MeshInstance3D:
				if not (m is PrimitiveMesh): why += " not-primitive"
				if g.material_override == null: why += " no-override"
				if g.get_child_count() > 0: why += " has-children"
				if g.is_in_group("nobatch"): why += " nobatch"
			var k := "%s %s |%s| range=%s" % [g.get_class(), (m.resource_path.get_file() if m and m.resource_path != "" else (m.get_class() if m else "-")), why, "yes" if g.visibility_range_end > 0.0 else "NO"]
			tally[k] = tally.get(k, 0) + 1
			if not where.has(k):
				where[k] = "%s/%s @%.0f m" % [sb.name, g.name, d]
	if OS.has_environment("CENSUS_TREE"):   # dump the body behind the first "deep BoxMesh" example
		for sb in fr.get_children():
			if sb is StaticBody3D and str(sb.name) == OS.get_environment("CENSUS_TREE"):
				print("[census] tree %s at %s" % [sb.name, sb.global_position])
				for c in sb.find_children("*", "", true, false):
					print("[census]   %s %s mesh=%s range=%s" % [sb.get_path_to(c), c.get_class(), c.get("mesh"), c.get("visibility_range_end")])
	var keys := tally.keys()
	keys.sort_custom(func(a, b): return tally[a] > tally[b])
	print("[census] %d groups" % keys.size())
	for k in keys.slice(0, 30):
		print("[census] %4d  %s   e.g. %s" % [tally[k], k, where[k]])


func _avg_process(frames: int) -> float:
	var t := 0.0
	for i in frames:
		await get_tree().process_frame
		t += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	return t / frames


## Real _process cost per script: stop processing every node with that script for 30 frames, read the drop.
func _cpu_by_script() -> void:
	var by := {}
	for n in get_tree().root.find_children("*", "", true, false):   # engine classes that tick on their own
		if n is AnimationMixer or n is CPUParticles3D or n is GPUParticles3D or n is AudioStreamPlayer3D or n is Skeleton3D or n is Label3D or n is SpringArm3D:
			var k: String = n.get_class() + (" playing" if n is AnimationPlayer and n.is_playing() else "")
			by[k] = by.get(k, []) + [n]
	var res := []
	for k in by:
		var base: float = await _avg_process(30)
		for n in by[k]:
			n.set_meta("_pm", n.process_mode)
			n.process_mode = Node.PROCESS_MODE_DISABLED
		var off: float = await _avg_process(30)
		for n in by[k]:
			if is_instance_valid(n):
				n.process_mode = n.get_meta("_pm")
		res.append([base - off, k, by[k].size()])
	res.sort_custom(func(a, b): return a[0] > b[0])
	for r in res.slice(0, 15):
		print("[census] cpu %-22s %5.2f ms  (%d nodes)" % [r[1], r[0], r[2]])
