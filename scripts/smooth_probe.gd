extends Node
## Freezes and flicker: `godot --audio-driver Dummy --path . -- --screen=freeroam --rich --demo=smooth` (real window).
## 1. HITCH: carries Sheru through the city and up to both village dealers; prints every frame over 34 ms with its place.
## 2. FLICKER (SMOOTH_SHOTS=<dir>): world paused, camera nudged 4 mm between two stills per spot; tools/flicker_diff.py finds
##    surfaces that flip (two layers at the same height). SMOOTH_PART=hitch|flicker runs one half.

var fr
const RUNS := [   # name, metres a second, way points
	["city", 35.0, [Vector3(0, 0, 60), Vector3(300, 0, 60), Vector3(300, 0, -120), Vector3(0, 0, -120), Vector3(-240, 0, -120), Vector3(-240, 0, 60)]],
	["dubey + highway", 40.0, [Vector3(60, 0, 60), Vector3(300, 0, 5), Vector3(400, 0, 5), Vector3(700, 0, 5)]],
	["bhalu", 50.0, [Vector3(4456, 0, -640), Vector3(4456, 0, -40)]],
	["shapua", 50.0, [Vector3(2106, 0, 860), Vector3(2106, 0, 1460)]],
	["sea", 60.0, [Vector3(330, 0, 2440), Vector3(395, 0, 2660), Vector3(650, 0, 3130), Vector3(700, 0, 3420), Vector3(1500, 0, 4000)]]]
const SPOTS := {   # name: [camera, look at]
	"home": [Vector3(0, 3, 40), Vector3(0, 1, 0)], "city": [Vector3(-60, 3, 62), Vector3(0, 0, 60)], "junction": [Vector3(110, 5, 110), Vector3(125, 0, 125)],
	"dubey": [Vector3(305, 3, 0), Vector3(358, 1, 0)], "dubey_in": [Vector3(335, 3, 10), Vector3(370, 0, -10)], "east_road": [Vector3(520, 3, 63), Vector3(560, 0, 63)],
	"highway": [Vector3(460, 4, 0), Vector3(520, 0, 0)], "old_plot": [Vector3(395, 4, -45), Vector3(430, 0, -45)], "beach": [Vector3(0, 4, 330), Vector3(0, 0, 380)],
	"bhalu_m": [Vector3(4446, 3, -130), Vector3(4491, 1, -130)], "bhalu_in": [Vector3(4476, 3, -112), Vector3(4500, 0, -140)], "bhalu_lane": [Vector3(4450, 3, -90), Vector3(4450, 0, -150)],
	"saanp_m": [Vector3(2096, 3, 1370), Vector3(2141, 1, 1370)], "saanp_in": [Vector3(2126, 3, 1388), Vector3(2150, 0, 1360)], "saanp_lane": [Vector3(2100, 3, 1410), Vector3(2100, 0, 1350)],
	"shapua": [Vector3(2100, 4, 1530), Vector3(2130, 0, 1545)]}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	await get_tree().create_timer(4.0).timeout
	var part := OS.get_environment("SMOOTH_PART")
	fr.player.set_physics_process(false)
	if part != "flicker":
		for r in RUNS:
			if OS.get_environment("SMOOTH_RUN") != "" and not r[0] in OS.get_environment("SMOOTH_RUN").split(","):   # some of the runs only
				continue
			await _hitch(r[0], r[1], r[2])
	if part != "hitch" and OS.get_environment("SMOOTH_SHOTS") != "":
		await _flicker(OS.get_environment("SMOOTH_SHOTS"))
	print("[smooth] done")
	get_tree().quit()


func _hitch(nm: String, speed: float, pts: Array) -> void:
	_put(pts[0])
	await get_tree().create_timer(2.5).timeout   # the jump itself does not count
	var ms := []
	var last := Time.get_ticks_usec()
	for k in pts.size() - 1:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		var u := 0.0
		while u < 1.0:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			var d := (now - last) / 1000.0
			last = now
			ms.append(d)
			if d > 34.0:
				print("[smooth] HITCH %s %.0f ms at %s (stock left %d, yard %d)" % [nm, d, fr.player.global_position.round(), fr._stock_q.size(), fr._yard_q.size()])
			u += speed * minf(d / 1000.0, 0.05) / a.distance_to(b)
			fr.rig.yaw = atan2(a.x - b.x, a.z - b.z)
			fr.player.global_position = a.lerp(b, minf(u, 1.0)) + Vector3(0, 0.5, 0)
			fr.player.reset_physics_interpolation()
	var tot: float = ms.reduce(func(x, y): return x + y, 0.0)
	ms.sort()
	print("[smooth] %s: %d frames, mean %.1f ms, 99%% under %.1f, worst %.1f, over 34 ms: %d" % [nm, ms.size(), tot / ms.size(), ms[int(ms.size() * 0.99)], ms[-1], ms.filter(func(x): return x > 34.0).size()])


func _put(p: Vector3) -> void:
	fr.player.global_position = p + Vector3(0, 0.5, 0)
	fr.player.reset_physics_interpolation()
	fr.rig.global_position = p


func _flicker(dir: String) -> void:
	var cam := Camera3D.new()
	cam.near = fr.rig.cam.near
	cam.far = fr.rig.cam.far
	cam.fov = fr.rig.cam.fov
	add_child(cam)
	for id: String in SPOTS:
		var at: Vector3 = SPOTS[id][0]
		_put(at)
		await get_tree().create_timer(1.6).timeout
		fr.controls.visible = false
		get_tree().paused = true
		cam.current = true
		for k in 2:
			cam.look_at_from_position(at + Vector3(0.004, 0.002, 0.003) * k, SPOTS[id][1] + Vector3(0.004, 0.002, 0.003) * k)
			for f in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [dir, id, k])
		get_tree().paused = false
		fr.rig.cam.current = true
