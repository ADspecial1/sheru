extends Node
## CPU cost per system (`--screen=freeroam --auto --demo=cpu [--cpu-spot=CITY]`, real window). Frame time is useless on a Mac (capped
## at the screen's 144 Hz), so a stopwatch
## runs from the first to the last script of each tick / frame (AnimationPlayers and the engine step are not in it). One group of nodes (same script)
## is frozen at a time and the physics + script saving printed. Hooked from wasted.gd. About 40 s.

var fr
const SPOTS := {"NIWAS": Vector3(0, 0, 22), "CHOWK": Vector3(20, 0, 96), "CITY": Vector3(120, 0, 60)}


func setup(freeroam) -> void:
	fr = freeroam
	_run.call_deferred()
	get_tree().create_timer(75.0).timeout.connect(get_tree().quit)


class Watch extends Node:   # first + last node in the tick order: the time between them is every script + the physics step
	var end := false
	var other
	var t := [0, 0]
	var log := [[], []]
	func _physics_process(_d: float) -> void:
		_hit(0)
	func _process(_d: float) -> void:
		_hit(1)
	func _hit(k: int) -> void:
		var now := Time.get_ticks_usec()
		if end:
			log[k].append((now - other.t[k]) / 1000.0)
		else:
			t[k] = now


var _w: Watch


func _watch() -> void:
	var a := Watch.new()
	_w = Watch.new()
	_w.end = true
	_w.other = a
	for x in [a, _w]:
		x.process_priority = 100000 if x.end else -100000
		x.process_physics_priority = x.process_priority
		get_tree().root.add_child(x)


## Mean [physics scripts ms per tick, _process scripts ms per frame] over n frames.
func _ms(n := 40) -> Array:
	for i in 3:
		await get_tree().process_frame
	_w.log = [[], []]
	for i in n:
		await get_tree().process_frame
	return _w.log.map(func(a): return a.reduce(func(x, y): return x + y, 0.0) / maxi(a.size(), 1))


func _freeze(nodes: Array, on: bool, was: Dictionary) -> void:
	for n in nodes:
		if not is_instance_valid(n):
			continue
		if on:
			was[n] = [n.is_processing(), n.is_physics_processing()]
			n.set_process(false)
			n.set_physics_process(false)
		elif was.has(n):
			n.set_process(was[n][0])
			n.set_physics_process(was[n][1])


func _run() -> void:
	_watch()
	await get_tree().create_timer(5.0).timeout
	Game.debug_auto = false
	var s := "NIWAS"
	for a in Game.args():
		if a.begins_with("--cpu-spot="):
			s = a.substr(11)
	fr.player.global_position = SPOTS[s] + Vector3(0, 1, 0)
	fr.player.reset_physics_interpolation()
	await get_tree().create_timer(4.0).timeout
	var b: Array = await _ms(60)
	var R := RenderingServer
	print("[cpu] %s physics scripts=%.2f/tick  _process scripts=%.2f/frame ms  nodes=%d bodies=%d pairs=%d vram=%dMB tex=%dMB draws=%d" % ([s] + b + [
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)),
		int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)), R.get_rendering_info(R.RENDERING_INFO_VIDEO_MEM_USED) >> 20,
		R.get_rendering_info(R.RENDERING_INFO_TEXTURE_MEM_USED) >> 20, R.get_rendering_info(R.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]))
	var g := {"freeroam.gd": [fr]}
	for n in fr.find_children("*", "", true, false):
		if n.get_script() and n != self and (n.is_processing() or n.is_physics_processing()):
			var k: String = n.get_script().resource_path.get_file()
			g[k] = g.get(k, []) + [n]
	var out := []
	for k in g:
		var was := {}
		_freeze(g[k], true, was)
		var a: Array = await _ms()
		_freeze(g[k], false, was)
		out.append([b[0] - a[0], b[1] - a[1], k, g[k].size()])
	out.sort_custom(func(x, y): return x[0] + x[1] > y[0] + y[1])
	for o in out.slice(0, 12):
		print("[cpu]   physics -%.2f  process -%.2f ms  %s x%d" % o)
	get_tree().quit()
