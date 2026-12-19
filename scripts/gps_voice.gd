extends Node
## G7 Hindi GPS voice: while driving with a waypoint, calls the next turn (left/right), "straight on", a wrong-way
## U-turn and arrival. Reads hud `_route()` (road grid in the city, a straight line outside). One cue per ≥ 4 s.
## Audio.voice plays on the dialogue channel, which ducks the Bed bus (music, engine, SHER FM radio).
## Created by freeroam (2 lines). Test: `-- --screen=freeroam --demo=gps` prints `[gps] <cue>` lines, then quits.

const COOLDOWN := 4.0
const TURN_AT := 45.0     # call a turn when the corner is this close (m)

var fr
var _cd := 0.0
var _wp := Vector3.INF
var _said := {}           # corner key -> true: each corner is called once per waypoint
var _straight := false    # owed a "straight on" (new waypoint, or a turn just called)
var _wrong := 0.0
var _last := Vector3.INF
var _len := -1.0          # route length last frame: growing while moving = wrong way


func setup(f) -> void:
	fr = f
	if "--demo=gps" in Game.args():
		get_tree().create_timer(3.0).timeout.connect(_demo)


func _process(delta: float) -> void:
	_cd -= delta
	var c = fr.controls
	if not fr.driving or not c.has_wp:
		_wp = Vector3.INF
		_last = Vector3.INF
		_len = -1.0
		return
	var p: Vector3 = fr.car.global_position * Vector3(1, 0, 1)
	var mv: Vector3 = (p - _last) / maxf(delta, 0.001) if _last != Vector3.INF else Vector3.ZERO
	_last = p
	if c.waypoint != _wp:
		_wp = c.waypoint
		_said.clear()
		_straight = true
		_wrong = 0.0
		_len = -1.0
	if p.distance_to(_wp * Vector3(1, 0, 1)) < 25.0:
		if not _said.has("arrive") and _say("gps_arrive"):
			_said["arrive"] = true
		return
	var rt: Array = c._route()
	var i := 1   # next route point at least 6 m ahead
	while i < rt.size() - 1 and (rt[i] * Vector3(1, 0, 1)).distance_to(p) < 6.0:
		i += 1
	var nxt: Vector3 = rt[i] * Vector3(1, 0, 1)
	var to := (nxt - p).normalized()
	var L := 0.0
	for k in rt.size() - 1:
		L += rt[k].distance_to(rt[k + 1])
	var away := _len >= 0.0 and mv.length() > 4.0 and L > _len + mv.length() * delta * 0.5
	_len = L
	_wrong = _wrong + delta if away else minf(_wrong + delta, 0.0)
	if _wrong > 2.0:
		if _say("gps_uturn"):
			_wrong = -8.0   # nag at most every ~10 s
		return
	if i < rt.size() - 1 and p.distance_to(nxt) < TURN_AT:
		var after: Vector3 = (rt[i + 1] - rt[i]) * Vector3(1, 0, 1)
		var key := "%d_%d" % [roundi(nxt.x), roundi(nxt.z)]
		var turn := to.cross(after.normalized()).y   # > 0 = left (Y up)
		if after.length() > 5.0 and absf(turn) > 0.5 and not _said.has(key) and _say("gps_left" if turn > 0.0 else "gps_right"):
			_said[key] = true
			_straight = true
		return
	if _straight and mv.length() > 2.0 and mv.normalized().dot(to) > 0.7 and _say("gps_straight"):
		_straight = false


func _say(id: String) -> bool:
	if _cd > 0.0 or Audio.voice_playing():   # never talk over story dialogue: retry next frame
		return false
	_cd = COOLDOWN
	Audio.voice(id, false)
	if OS.is_debug_build():
		print("[gps] %s at %s" % [id, fr.car.global_position.round()])
	return true


## Demo: drive the car along the route to a waypoint (turn + straight + arrival), then away from a new one (U-turn).
func _demo() -> void:
	var c = fr.controls
	fr.player.global_position = fr.car.global_position + Vector3(2, 0, 0)
	fr._enter_car()
	fr.car.active = false
	fr.car.set_physics_process(false)   # scripted drive: no wall push-back
	var start: Vector3 = fr.car.global_position
	c.waypoint = start + Vector3(100, 0, 90)
	c.has_wp = true
	fr._set_waypoint()
	var path: Array = c._route()
	for leg in 2:
		var t := 0.0
		while t < (14.0 if leg == 0 else 6.0):
			await get_tree().physics_frame
			var d := get_physics_process_delta_time()
			t += d
			var p: Vector3 = fr.car.global_position
			var target: Vector3 = path[0] if not path.is_empty() else p
			if leg == 1:
				target = p - (c.waypoint - p).normalized() * 50.0   # drive away from the waypoint
			var dir := (target - p) * Vector3(1, 0, 1)
			if leg == 0 and dir.length() < 1.0:
				path.pop_front()
				if path.is_empty():
					break
				continue
			dir = dir.normalized()
			fr.car.global_position = p + dir * 18.0 * d
			fr.car.rotation.y = atan2(-dir.x, -dir.z)
		await get_tree().create_timer(2.0).timeout
		if leg == 0:
			c.waypoint = fr.car.global_position + Vector3(0, 0, 200)
			c.has_wp = true   # freeroam cleared it on arrival
			fr._set_waypoint()
	print("[gps] demo done")
	get_tree().quit()
