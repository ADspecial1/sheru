extends Node3D
## CHHAT PE CHOR (G6 step "chase", over G22 HAVELI GALI): a jackal snatches Sheru's chain in GHANTA GHAR CHOWK and
## runs MASALA GALI → round the back → up the haveli stair → west roof → plank bridge → east roofs → JUMPS the lane →
## drops down by the mandir → cornered at the villa wall. Fixed waypoints, no pathfinding. He keeps ahead but waits
## when Sheru falls > 22 m behind. A punch that lands within 1.8 m catches him. Sheru > 70 m away for 10 s = he got
## away (gta.fail → RETRY). `--demo=chor`: a bot Sheru runs the same route with real physics (sprint + jump()).

const C := Vector3(-330, 0, 200)   # = bazaar.gd C; HAVELI GALI starts at local z 66.5 (bazaar.GZ)
## [x, y, z, how, bot takeoff distance]: local to C. how = "run" (straight line, y lerps: the stair) | "jump" (arc)
const ROUTE := [
	[4, 0, 6, "run"], [0, 0, 20, "run"], [0, 0, 52, "run"], [-12, 0, 60, "run"], [-12, 0, 88, "run"],
	[-9.8, 0, 88, "run"], [-9.8, 0, 85.5, "run"], [-9.8, 7, 70, "run"], [-9.8, 7, 68.5, "run"],   # up the stair to the landing
	[-6, 7, 69.5, "run"], [6, 7, 69.5, "run"],                              # over the plank bridge
	[6, 7, 74.5, "run"], [6, 7.8, 77.5, "jump", 3.6], [6, 7.8, 81, "run"],   # up onto the east 7.8 m roof
	[-6, 7.8, 81, "jump", 9.0],                                             # ACROSS THE LANE (4.4 m gap)
	[-6, 7.8, 84.5, "run"], [-5, 0, 88.5, "jump"],                          # down by the mandir
	[-14, 0, 92, "run"], [-24, 0, 90, "run"]]                               # cornered

var gta
var fr
var caught := false
var _m: Node3D
var _ap: AnimationPlayer
var _tag: Label3D
var _seg := 0          # running from ROUTE[_seg] (or the snatch spot) to ROUTE[_seg + 1]
var _u := 0.0
var _from := Vector3.ZERO
var _far := 0.0
var _bot := 0          # demo: next route point the bot runs to
var _bot_log := 0.0


func start(g, _s: Dictionary) -> void:
	gta = g
	fr = g.fr
	_m = Beast.glb("jackal")
	add_child(_m)
	_ap = Beast.anim(_m)
	_tag = Label3D.new()
	_tag.text = "CHOR!"
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.font_size = 64
	_tag.outline_size = 12
	_tag.modulate = Color(1, 0.3, 0.2)
	_tag.position.y = 3.0
	_tag.no_depth_test = true
	_m.add_child(_tag)
	var me: Vector3 = fr.player.global_position
	_from = me + Vector3(1.2, 0, 0.8)   # the snatch: right beside Sheru
	_m.global_position = _from
	_seg = -1
	fr.player.punched.connect(_on_punch)
	fr.controls.notify("CHOR! HE SNATCHED YOUR GOLD CHAIN!", 2.5, 2)
	fr.controls.subtitle("CHOR", "Hehe! Sone ki chain... ab meri!", 2.5)
	Audio.sfx("whoosh", -2.0)
	_play("run")
	if "--demo=chor" in Game.args():
		fr.player.reset_physics_interpolation()


## `--demo=chor` (from gta_missions.setup): put Sheru in the chowk and start the mission (sher_kaam #3) at 2.5x time.
static func demo_start(g) -> void:
	await g.get_tree().create_timer(2.0).timeout
	Engine.time_scale = 2.5   # fit call + chase in ≤160 movie frames (physics still steps at 60 Hz)
	Engine.max_physics_steps_per_frame = 32
	g.fr.player.global_position = C + Vector3(8, 0.5, 8)
	g.fr.player.reset_physics_interpolation()
	for x in Cloud.stories:
		if x["id"] == "builtin_sher_kaam":
			g.st.start(x, 2)
			print("[chor] mission started: ", x["title"])


func _pt(i: int) -> Vector3:
	var r: Array = ROUTE[i]
	return C + Vector3(float(r[0]), float(r[1]), float(r[2]))


func _play(clip: String) -> void:
	if _ap and _ap.has_animation(clip) and _ap.current_animation != clip:
		_ap.play(clip, 0.15)


func _physics_process(delta: float) -> void:
	if "--demo=chor" in Game.args():
		_demo_bot(delta)   # every physics step: at 2.5x a rendered frame is ~3 m of running, too coarse to time a jump


func _process(delta: float) -> void:
	if caught or _m == null:
		return
	var me: Vector3 = fr.player.global_position
	var d := me.distance_to(_m.global_position)
	_far = _far + delta if d > 70.0 else 0.0
	if _far > 10.0:
		gta.fail("THE CHOR GOT AWAY")
		return
	if _seg >= ROUTE.size() - 1:   # cornered: catch his breath, face Sheru
		_play("idle")
		_m.rotation.y = atan2(-(me.x - _m.global_position.x), -(me.z - _m.global_position.z))
		return
	var a := _from if _seg < 0 else _pt(_seg)
	var b := _pt(_seg + 1)
	var jump: bool = ROUTE[_seg + 1][3] == "jump"
	var speed := 0.0 if d > 22.0 else (8.5 if d < 8.0 else 7.0)   # waits for Sheru, bolts when he's close
	if jump:
		_u += delta / 0.7   # a jump never stops mid-air
	elif speed > 0.0:
		_u += speed * delta / maxf(a.distance_to(b), 0.01)
	_play("run" if speed > 0.0 or jump else "idle")
	var u := minf(_u, 1.0)
	_m.global_position = a.lerp(b, u) + Vector3.UP * (4.0 * 1.3 * u * (1.0 - u) if jump else 0.0)
	var dir := (b - a) * Vector3(1, 0, 1)
	if dir.length() > 0.1:
		_m.rotation.y = atan2(-dir.x, -dir.z)   # Beast models face -Z
	if _u >= 1.0:
		_u = 0.0
		_seg += 1


func _on_punch(hit_pos: Vector3, _fwd: Vector3) -> void:
	if caught or _m == null or hit_pos.distance_to(_m.global_position + Vector3.UP * 1.0) > 1.8:
		return
	caught = true
	Audio.sfx("hit_heavy", 0.0)
	_play("hit" if _ap and _ap.has_animation("hit") else "idle")
	_tag.text = "CHAIN WAPAS!"
	_tag.modulate = Color(1, 0.85, 0.3)
	fr.controls.notify("CAUGHT HIM! CHAIN WAPAS!", 2.5, 2)
	fr.controls.subtitle("CHOR", "Maaf karo Sheru bhai! Galti ho gayi!", 2.5)
	print("[chor] caught at %s" % _m.global_position.round())
	get_tree().create_timer(4.0).timeout.connect(_m.queue_free)


# ---------------------------------------------------------------- `--demo=chor`: bot Sheru (real physics)
## Steers through controls.move + sprint, jumps at each jump point's takeoff distance, punches when close.
func _demo_bot(delta: float) -> void:
	var p: Node3D = fr.player
	p.stamina = 1.0
	_bot_log -= delta
	if _bot_log <= 0.0:
		_bot_log = 0.5
		print("[chor] t seg=%d bot=%d sheru=%s chor=%s caught=%s" % [_seg, _bot, (p.global_position - C).snapped(Vector3.ONE * 0.1),
			(_m.global_position - C).round() if is_instance_valid(_m) else "-", caught])
	if caught:
		fr.controls.move = Vector2.ZERO
		return
	var tgt := _m.global_position if _bot >= ROUTE.size() else _pt(_bot)
	var flat := (tgt - p.global_position) * Vector3(1, 0, 1)
	if _bot < ROUTE.size():
		if flat.length() < 1.2:
			_bot += 1
			return
		var r: Array = ROUTE[_bot]
		if r[3] == "jump" and r.size() > 4 and flat.length() <= float(r[4]) and p.is_on_floor():
			p.jump()
			print("[chor] bot jumps for route point %d from %s" % [_bot, (p.global_position - C).snapped(Vector3.ONE * 0.1)])
	elif flat.length() < 1.4:
		p.model.rotation.y = atan2(-flat.x, -flat.z)
		p.punch()
	var dir := flat.normalized()
	fr.controls.sprint_on = true
	fr.controls.move = Vector2(dir.dot(fr.rig.right_flat()), -dir.dot(fr.rig.forward_flat()))
