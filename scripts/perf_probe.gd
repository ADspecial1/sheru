extends Node
## G8 per-layer cost probe (`--screen=freeroam --auto --demo=g8`, needs a real window, not headless).
## At each spot: a fixed camera, a baseline draws/tris, then hide one layer at a time (freeroam's top-level children
## grouped by name; one level deeper for the biggest groups) and print what hiding it saves. Quits when done.
## Hooked from wasted.gd setup so freeroam.gd needs no change.

var fr
var cam: Camera3D
var _last := Vector2i.ZERO
const SPOTS := {   # name: [camera, look-at]; Sheru is parked under the look-at point so streamed layers load
	"palace_street": [Vector3(0, 9, 27), Vector3(0, 13, -35)],
	"palace_aerial": [Vector3(45, 55, 30), Vector3(0, 5, -20)],
	"city_aerial": [Vector3(120, 60, 150), Vector3(120, 0, 40)],
	"shapua_haat": [Vector3(2180, 14, 1530), Vector3(2180, 1, 1490)],
	"airport": [Vector3(1650, 30, -880), Vector3(1900, 2, -962)],
	"bhalu_showroom": [Vector3.INF, Vector3.INF],   # filled from StreetScript.DEALER_POS + BHALU_WING at run time
}


func setup(freeroam) -> void:
	fr = freeroam
	_run.call_deferred()


func _info() -> Vector2i:
	return Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))


func _measure() -> Vector2i:   # median of 5 frames
	var d := []
	var t := []
	for i in 5:
		await get_tree().process_frame
		var v := _info()
		d.append(v.x)
		t.append(v.y)
	d.sort()
	t.sort()
	return Vector2i(d[2], t[2])


func _key(n: Node) -> String:
	return n.name.rstrip("0123456789@_").lstrip("@") if n.name != "" else n.get_class()


## Children of `parent` grouped by name, biggest (visible geometry count) first.
func _groups(parent: Node) -> Array:
	var g := {}
	for c in parent.get_children():
		if not (c is Node3D) or not c.visible or c == cam:
			continue
		var k := _key(c)
		if not g.has(k):
			g[k] = {"k": k, "nodes": [], "geo": 0}
		g[k]["nodes"].append(c)
		g[k]["geo"] += 1 if c is GeometryInstance3D else c.find_children("*", "GeometryInstance3D", true, false).size()
	var out := g.values()
	out.sort_custom(func(a, b): return a["geo"] > b["geo"])
	return out


func _cost(spot: String, label: String, nodes: Array, base: Vector2i) -> void:
	for n in nodes:
		n.visible = false
	var v: Vector2i = await _measure()
	for n in nodes:
		n.visible = true
	_last = base - v
	print("[g8] %-15s %-34s n=%3d  draws -%4d  tris -%7d" % [spot, label, nodes.size(), base.x - v.x, base.y - v.y])


func _run() -> void:
	await get_tree().create_timer(3.0).timeout
	Game.debug_auto = false
	fr.controls.visible = false
	cam = Camera3D.new()
	cam.fov = 72
	cam.far = 2000
	fr.add_child(cam)
	cam.current = true
	# why loose meshes escaped the Batcher: mesh class / material / children, and MultiMesh fill
	var why := {}
	for c in fr.get_children():
		var ms: Array = [c] if c is MeshInstance3D else (c.get_children().filter(func(x): return x is MeshInstance3D) if c is StaticBody3D else [])
		for mi in ms:
			var k: String = "%s mat=%s kids=%d" % [mi.mesh.get_class() if mi.mesh else "null", "override" if mi.material_override else ("surface" if mi.mesh and mi.mesh.surface_get_material(0) else "none"), mi.get_child_count()]
			why[k] = why.get(k, 0) + 1
	for k in why:
		print("[g8why] %5d  %s" % [why[k], k])
	var fill := {}
	for mmi in fr.find_children("*", "MultiMeshInstance3D", true, false):
		var n: int = mmi.multimesh.instance_count if mmi.multimesh else 0
		var b := "1" if n <= 1 else ("2-4" if n <= 4 else ("5-20" if n <= 20 else "21+"))
		fill[b] = fill.get(b, 0) + 1
	print("[g8why] multimesh fill ", fill)
	if "--why" in Game.args():
		get_tree().quit()
		return
	var only: String = ""
	for a in Game.args():
		if a.begins_with("--spot="):
			only = a.substr(7)
	if "--traffic" in Game.args():
		await _traffic()
		get_tree().quit()
		return
	for spot in SPOTS:
		if only != "" and spot != only:
			continue
		var at: Array = SPOTS[spot]
		if spot == "bhalu_showroom":
			if fr.has_method("_ensure_showroom"):
				fr._ensure_showroom()
			var w: Vector3 = fr.StreetScript.DEALER_POS + fr.BHALU_WING
			at = [w + Vector3(-40, 6, 0), w + Vector3(0, 4, 0)]
		var p = fr.player
		if fr.driving:
			fr._exit_car()
		p.set_physics_process(false)
		p.global_position = Vector3(at[1].x, at[1].y + 0.5, at[1].z)
		p.reset_physics_interpolation()
		cam.global_position = at[0]
		cam.look_at(at[1])
		await get_tree().create_timer(3.0).timeout   # streaming / LOD settle
		var base: Vector2i = await _measure()
		print("[g8] %-15s BASE draws %5d  tris %8d" % [spot, base.x, base.y])
		_top(spot)
		if "--top" in Game.args():
			continue
		var gs := _groups(fr)
		for g in gs.slice(0, 14):
			await _cost(spot, g["k"], g["nodes"], base)
			g["tris"] = _last.y + _last.x * 200   # rank by tris, draws weighted
		gs.sort_custom(func(a, b): return a.get("tris", 0) > b.get("tris", 0))
		for g in gs.slice(0, 4):   # one level deeper inside the costliest layers (single-node ones)
			if g["nodes"].size() == 1:
				for sub in _groups(g["nodes"][0]).slice(0, 12):
					await _cost(spot, g["k"] + "/" + sub["k"], sub["nodes"], base)
		if fr.get("_sun"):
			fr._sun.shadow_enabled = false
			var v: Vector2i = await _measure()
			fr._sun.shadow_enabled = true
			print("[g8] %-15s %-34s        draws -%4d  tris -%7d" % [spot, "(sun shadows)", base.x - v.x, base.y - v.y])
		get_viewport().get_texture().get_image().save_png("user://g8_%s.png" % spot)
	print("[g8] done")
	get_tree().quit()


## Biggest triangle sources in view: mesh (with its owner chain) → tris × copies, shadow casters marked.
func _top(spot: String) -> void:
	var tally := {}
	var tri_cache := {}
	for gi in fr.find_children("*", "GeometryInstance3D", true, false):
		if not gi.is_visible_in_tree():
			continue
		var mesh: Mesh = null
		var copies := 1
		if gi is MeshInstance3D:
			mesh = gi.mesh
		elif gi is MultiMeshInstance3D and gi.multimesh:
			mesh = gi.multimesh.mesh
			copies = gi.multimesh.visible_instance_count if gi.multimesh.visible_instance_count >= 0 else gi.multimesh.instance_count
		if mesh == null:
			continue
		var vr: float = gi.visibility_range_end
		var d: float = cam.global_position.distance_to(gi.global_position)
		if vr > 0.0 and d > vr:
			continue
		if gi is MeshInstance3D and (d > cam.far or not cam.is_position_in_frustum(gi.global_position)) and d > 30.0:
			continue
		if not tri_cache.has(mesh):
			var t := 0
			for si in mesh.get_surface_count():
				var arr := mesh.surface_get_arrays(si)
				t += (arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] != null else arr[Mesh.ARRAY_VERTEX].size()) / 3
			tri_cache[mesh] = t
		var top: Node = gi
		while top.get_parent() != fr and top.get_parent() != null:
			top = top.get_parent()
		var key: String = "%s @%s%s" % [mesh.resource_path.get_file() if mesh.resource_path != "" else mesh.get_class(), _key(top), " [sh]" if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else ""]
		tally[key] = tally.get(key, 0) + tri_cache[mesh] * copies
	var l := tally.keys()
	l.sort_custom(func(a, b): return tally[a] > tally[b])
	for k in l.slice(0, 12):
		print("[g8top] %-15s %8d  %s" % [spot, tally[k], k])


func _cpu(frames := 60) -> float:   # mean process time, ms
	var t := 0.0
	for i in frames:
		await get_tree().process_frame
		t += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	return t / frames


## G4 walker pool at the chowk, day + night: cost of N walkers, cows, Diwali dressing; CPU with traffic on/off.
func _traffic() -> void:
	var tr = fr.traffic
	var c: Vector3 = tr.CHOWK
	var p = fr.player
	if fr.driving:
		fr._exit_car()
	p.set_physics_process(false)
	p.global_position = c + Vector3(0, 0.5, 8)
	p.reset_physics_interpolation()
	cam.global_position = c + Vector3(0, 3.2, 24)
	cam.look_at(c + Vector3(0, 1.0, -20))
	for night in [false, true]:
		if night and fr.has_method("_set_night"):
			fr._set_night(true)
		await get_tree().create_timer(8.0).timeout   # pool spreads round Sheru, Diwali dressing builds
		var tag := "night" if night else "day"
		var cpu: float = await _cpu()
		process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().paused = true    # freeze cars/walkers: every sample sees the same scene
		var base: Vector2i = await _measure()
		var inview: int = tr.walkers.filter(func(w): return is_instance_valid(w["node"]) and w["node"].is_visible_in_tree() and cam.is_position_in_frustum(w["node"].global_position) and cam.global_position.distance_to(w["node"].global_position) < 90.0).size()
		print("[g8t] %s walkers in view: %d" % [tag, inview])
		get_viewport().get_texture().get_image().save_png("user://g8_traffic_%s.png" % tag)
		print("[g8t] %s BASE draws %d tris %d  cpu %.2f ms" % [tag, base.x, base.y, cpu])
		var ws: Array = tr.walkers.map(func(w): return w["node"]).filter(func(n): return is_instance_valid(n) and n.visible)
		ws.sort_custom(func(x, y): return int(cam.is_position_in_frustum(x.global_position)) > int(cam.is_position_in_frustum(y.global_position)))   # in-view first
		for hide_n in [4, 10, ws.size()]:   # = POOL 24 / 18 / 0
			var sub := ws.slice(0, mini(hide_n, ws.size()))
			await _cost("walkers_" + tag, "hide %d of %d" % [sub.size(), ws.size()], sub, base)
		await _cost("cows_" + tag, "cows", tr.cows.map(func(x): return x["body"]), base)
		if night:
			await _cost("diwali", "dressing", tr._dress, base)
		get_tree().paused = false
		for n in ws:   # CPU of walkers (AnimationPlayer + script) = all on vs all paused
			n.process_mode = Node.PROCESS_MODE_DISABLED
		tr.set_process(false)
		var off: float = await _cpu()
		for n in ws:
			n.process_mode = Node.PROCESS_MODE_INHERIT
		tr.set_process(true)
		print("[g8t] %s cpu: all %.2f ms, traffic paused %.2f ms" % [tag, cpu, off])
	print("[g8t] done")
