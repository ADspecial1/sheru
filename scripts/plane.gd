extends CharacterBody3D
## SHER-1: Sheru's private jet (assets/world/air/jet.glb, tools/make_jet.py, owner concept art/air_concept/jet.png).
## Duck-typed like a car / heli.gd: freeroam's enter/exit, HUD, map and camera need no special path.
##
## Flight model ("real but phone-light", owner ask 2026-12-12): worked in the vertical plane along the heading.
##   u = speed along the heading, w = vertical speed, V = |(u, w)|, path angle gamma = atan2(w, u),
##   angle of attack aoa = pitch - gamma. Per unit mass:
##   thrust  T = THRUST * spool (spool follows the lever with ~2 s lag), along the nose
##   drag    D = KD V^2 (1 + gear + flaps + airbrake) + induced 0.06 CL L, against the path
##   lift    L = KL CL(aoa) V^2 * ground effect, CL rising to a stall angle (~15 deg) then dropping sharply
##   turn    heading rate = L sin(bank) / V (coordinated), gravity g down
## Ground: rolling friction + wheel brakes (+ reverse thrust), nose-wheel steering that fades out by 60 km/h,
## rotation only past ROTATE with the pilot pulling up, tail strike past 12 deg (sparks + scrape).
## Landing graded on sink rate: < 3 m/s BUTTER (+1 lakh), 3-6 BOUNCY, > 6 / nose first / wing first / water = crash
## (fireball, charred, Teen-safe; back at the hangar after WRECK_SECS); gear up = belly slide with sparks.
## ATC radio: atc_taxi / atc_takeoff / atc_land / atc_butter (tools/vo_air.py: Parler cast "atc", then its radio band-pass).
##
## Stick: joystick x = roll (ground: steer), joystick y = throttle lever (pull back on the ground = brakes),
## UP (nitro) = pitch up, DOWN (drift) = pitch down. HUDs can drive it with set_controls() (agreed with G14).
## Nose faces -Z like the cars.

signal crashed(strength: float, at: Vector3)
signal drift_score(metres: float)   # unused, cars have it

const G := 9.8
const ROTATE := 38.0       # m/s (137 km/h): rotation speed
const STALL := 39.0        # m/s clean stall speed (flaps lower it: stall_speed())
const TOP := 100.0         # m/s level at full thrust, clean (360 km/h)
const OVERSPEED := 108.0
const THRUST := 4.5        # m/s^2 at full spool
const KD := 0.00045
const KL := 0.00413
const CL0 := 0.25
const CLA := 5.0           # per radian
const AOA_STALL := 0.262   # 15 deg
const TAIL_STRIKE := 0.21  # 12 deg nose-up on the wheels
const SPAN := 19.0
const CEILING := 900.0
const WRECK_SECS := 4.0

var kind := "jet"
var title := "SHER-1"      # painted on it; LION ONE is the second one (Sone Ka Tapu)
var spec := {"name": "SHER-1", "speed": TOP, "len": 20.0, "wid": 19.0, "hgt": 7.0, "turn": 0.6, "sound": "engine_jet"}
var active := false
var ai := false
var chase = null
var controls
var coast                  # CoastScript (on_land), set by freeroam
var runway := Rect2()      # x/z rect of the runway, set by freeroam
var speed := 0.0           # airspeed V (on the ground: roll speed)
var nitro := 0.0           # HUD gauge = thrust
var boosting := false
var drifting := false
var hp := 1.0
var wrecked := false
var home: Transform3D
# state the HUD (G14 vehicle_hud.gd) reads
var throttle := 0.0        # lever 0..1
var thrust := 0.0          # spooled engine output 0..1
var air := false
var pitch := 0.0
var bank := 0.0
var gear := 1.0            # 1 down, 0 up
var flaps := 1             # 0 / 1 / 2 notches (actual)
var agl := 0.0
var aoa := 0.0
var vs := 0.0
var stall := false
var overspeed := false
var last_landing := ""
var _u := 0.0
var _w := 0.0
var _q := 0.0              # pitch rate (momentum)
var _p := 0.0              # roll rate
var _flap_pos := 1.0
var _belly := false
var _dip := 1.0
var _api := {}
var _api_t := 0.0
var _model: Node3D
var _gear_nose: Node3D
var _gear_main: Node3D
var _crash_cd := 0.0
var _hint_t := 0.0
var _hint_kind := ""
var _hint_val := 0
var _beep_t := 0.0
var _agl_t := 0.0
var _scrape_t := 0.0
var _wreck_t := 0.0
var _fire: CPUParticles3D
var _smoke: CPUParticles3D
var _char_mat: StandardMaterial3D
var _wind: AudioStreamPlayer
var _fov0 := -1.0
var _was_active := false
var _said := {}


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # moves in physics steps (screens default to OFF: game.gd _goto)


func _ready() -> void:
	home = global_transform
	spec["name"] = title
	floor_max_angle = deg_to_rad(20)
	floor_snap_length = 0.6
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.6, 3.0, 20.0)
	col.shape = shape
	col.position = Vector3(0, 1.5, 1.9)
	add_child(col)
	_model = load("res://assets/world/air/jet.glb").instantiate()
	add_child(_model)
	_gear_nose = _model.find_child("GearNose", true, false)
	_gear_main = _model.find_child("GearMain", true, false)
	polish(_model)
	for sx in [-1.0, 1.0]:   # "SHER-1" on the nose, under the cockpit windows
		var nl := Label3D.new()
		nl.text = title
		nl.font_size = 70
		nl.outline_size = 0
		nl.modulate = Color(1.0, 0.78, 0.28)
		nl.position = Vector3(sx * 1.2, 1.75, -5.6)
		nl.rotation.y = sx * PI / 2
		_model.add_child(nl)
	for sx in [-1.0, 1.0]:   # name on both sides, behind the wing
		var l := Label3D.new()
		l.text = title
		l.font_size = 140
		l.outline_size = 0
		l.modulate = Color(1.0, 0.78, 0.28)
		l.position = Vector3(sx * 1.3, 2.55, 4.6)
		l.rotation.y = sx * PI / 2
		_model.add_child(l)
	_wind = AudioStreamPlayer.new()
	var ws = load("res://assets/audio/sfx/whoosh.ogg")
	if ws:
		ws = ws.duplicate()
		ws.loop = true
		_wind.stream = ws
	_wind.volume_db = -60.0
	add_child(_wind)


## Sheru's livery finish for the air GLBs (jet + heli): pearl-white lacquer with clearcoat, real gold, near-black
## tinted glass, glowing nav lights. Matches materials by the names tools/make_jet.py gives them.
static func polish(model: Node3D) -> void:
	var looks := {}
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.97, 0.96, 0.93)
	paint.roughness = 0.12
	paint.metallic = 0.05
	paint.clearcoat_enabled = true
	paint.clearcoat = 1.0
	paint.clearcoat_roughness = 0.04
	looks["jet_paint"] = paint
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.78, 0.32)
	gold.metallic = 1.0
	gold.roughness = 0.22
	looks["jet_gold"] = gold
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.02, 0.025, 0.035)
	glass.metallic = 0.9
	glass.roughness = 0.04
	looks["jet_glass"] = glass
	for n in [["jet_nav_red", Color(1, 0.1, 0.06)], ["jet_nav_green", Color(0.1, 1, 0.3)], ["jet_strobe", Color(1, 1, 1)]]:
		var g := StandardMaterial3D.new()
		g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		g.albedo_color = n[1]
		g.emission_enabled = true
		g.emission = n[1]
		g.emission_energy_multiplier = 4.0
		looks[n[0]] = g
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m and looks.has(m.resource_name):
				mi.set_surface_override_material(i, looks[m.resource_name])


func can_paint() -> bool:
	return false


func set_paint(_i: int) -> void:
	pass


## freeroam asks before letting Sheru step out.
func can_exit() -> bool:
	return not air and absf(speed) < 3.0


## HUD control API (agreed with the G14 vehicle-HUD session). Every key optional; held 0.25 s after each call.
## pitch -1..1 (+ nose up), roll -1..1 (+ right), throttle 0..1 lever, brake bool,
## gear true down / false up / null auto, flaps 0/1/2 (float 0..1 maps to 0..2) / null auto, airbrake bool.
func set_controls(c: Dictionary) -> void:
	if _demo != null and not _demo_feeding:
		return   # --demo=jet: the autopilot flies; the HUD only shows
	for k in c:
		_api[k] = c[k]
	_api_t = 0.25
	if c.has("throttle") and c["throttle"] != null:
		throttle = clampf(c["throttle"], 0.0, 1.0)


func stall_speed() -> float:
	var clmax := CL0 + CLA * (AOA_STALL - 0.017 * _flap_pos) + 0.35 * _flap_pos
	return sqrt(G / (KL * clmax))


func damage(amount: float) -> void:
	if not wrecked and amount > 0.0 and absf(speed) > 1.0:
		hp = maxf(0.0, hp - amount)
		if hp <= 0.0:
			explode()


func _physics_process(delta: float) -> void:
	_crash_cd -= delta
	_api_t -= delta
	if _api_t <= 0.0:
		_api.clear()
	if wrecked:
		_wreck_tick(delta)
		return
	# ---- inputs (stick / keys, overridden by set_controls while a HUD drives it)
	var lever_in := 0.0
	var roll_in := 0.0
	var pitch_in := 0.0
	var brake := false
	if active and controls:
		var m: Vector2 = controls.move
		lever_in = -m.y
		roll_in = m.x
		if Input.is_physical_key_pressed(KEY_W): lever_in = 1.0
		if Input.is_physical_key_pressed(KEY_S): lever_in = -1.0
		if Input.is_physical_key_pressed(KEY_A): roll_in = -1.0
		if Input.is_physical_key_pressed(KEY_D): roll_in = 1.0
		if controls.held.has("nitro") or Input.is_physical_key_pressed(KEY_SPACE): pitch_in += 1.0
		if controls.held.has("drift") or Input.is_physical_key_pressed(KEY_SHIFT): pitch_in -= 1.0
		if not _api.has("throttle"):
			throttle = clampf(throttle + lever_in * 0.6 * delta, 0.0, 1.0)
		brake = not air and lever_in < -0.5 and throttle < 0.05
	elif not _api.has("throttle"):
		throttle = move_toward(throttle, 0.0, delta)
	if _api.get("pitch") != null: pitch_in = _api["pitch"]
	if _api.get("roll") != null: roll_in = _api["roll"]
	if _api.get("brake") != null: brake = _api["brake"]
	var airbrake: bool = _api.get("airbrake", false) == true
	# ---- engines, flaps, gear
	thrust = move_toward(thrust, throttle, delta * 0.5)   # ~2 s spool
	nitro = thrust
	_agl_t -= delta
	if _agl_t <= 0.0:
		_agl_t = 0.15
		agl = _height_above()
	var fl = _api.get("flaps")
	var flap_want: float
	if fl != null:
		flap_want = float(fl) * 2.0 if fl is float and fl <= 1.0 else float(fl)
	elif not air:
		flap_want = 1.0
	elif agl < 150.0 and _w < -0.5 and speed < 70.0:
		flap_want = 2.0
	else:
		flap_want = 1.0 if speed < 75.0 else 0.0
	_flap_pos = move_toward(_flap_pos, clampf(flap_want, 0.0, 2.0), delta * 0.5)
	flaps = int(round(_flap_pos))
	_gear_tick(delta)
	# ---- forces (per unit mass) in the (along-heading, up) plane
	var V := maxf(Vector2(_u, _w).length(), 0.01)
	var gamma := atan2(_w, maxf(_u, 0.5)) if air else 0.0
	aoa = pitch - gamma
	var a_stall := AOA_STALL - 0.017 * _flap_pos
	var cl := CL0 + CLA * aoa + 0.35 * _flap_pos
	stall = air and aoa > a_stall
	if aoa > a_stall:
		cl = maxf(0.2, (CL0 + CLA * a_stall + 0.35 * _flap_pos) * 0.65 - 2.0 * (aoa - a_stall))
	var ge := 1.0 + 0.3 * clampf(1.0 - agl / SPAN, 0.0, 1.0)
	var lift := KL * cl * V * V * ge
	var drag := KD * V * V * (1.0 + 0.25 * gear + 0.25 * _flap_pos + (1.2 if airbrake else 0.0)) + 0.06 * absf(cl) * lift
	var t_acc := THRUST * thrust
	var a_h := t_acc * cos(pitch) - drag * cos(gamma) - lift * cos(bank) * sin(gamma)
	var a_v := t_acc * sin(pitch) - drag * sin(gamma) + lift * cos(bank) * cos(gamma) - G
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var w_before := _w
	if not air:
		# ---- runway: wheels carry the weight until lift beats gravity
		var roll_fric := 0.25 + (4.0 if brake and gear > 0.9 else 0.0) + (5.0 if _belly else 0.0)
		if brake and thrust < 0.1 and _u > 15.0:
			roll_fric += 2.5   # reverse thrust
		if absf(_u) < 0.3 and absf(a_h) <= roll_fric:   # standing: friction holds it
			_u = 0.0
			a_h = 0.0
		else:
			a_h -= roll_fric * signf(_u if absf(_u) >= 0.3 else a_h)
		var steer_fade := clampf(1.0 - (absf(_u) - 8.0) / 8.7, 0.0, 1.0)   # gone by 60 km/h
		rotation.y -= roll_in * (0.6 * steer_fade + 0.05) * clampf(absf(_u) / 3.0, 0.0, 1.0) * delta
		var can_rotate := _u >= ROTATE * 0.95 and pitch_in > 0.0
		_q = move_toward(_q, (pitch_in * 0.25 if can_rotate else (-0.4 if pitch > 0.0 else 0.0)), delta * 1.5)
		pitch = clampf(pitch + _q * delta, 0.0, TAIL_STRIKE + 0.02)
		if pitch > TAIL_STRIKE:
			_tail_strike(delta)
		bank = move_toward(bank, 0.0, delta)
		_u += a_h * delta
		_w = maxf(0.0, _w + a_v * delta) if a_v > 0.0 else 0.0
		if _w > 0.4 and gear > 0.5:
			air = true
			last_landing = ""
			if controls:
				controls.notify(title + " UDD GAYA!", 1.4)
			if active:
				_atc("atc_airborne")
	else:
		# ---- air: pitch + roll with momentum, coordinated turns, real stall
		_q = move_toward(_q, pitch_in * 0.35, delta * 1.2)
		if absf(pitch_in) < 0.05:
			_q += (gamma + 0.04 - pitch) * 0.15 * delta   # nose slowly follows the flight path
		pitch = clampf(pitch + _q * delta, -0.6, 0.6)
		_p = move_toward(_p, roll_in * 1.0, delta * 3.0)
		bank = clampf(bank + _p * delta, -1.05, 1.05)
		if absf(roll_in) < 0.05:
			bank = move_toward(bank, 0.0, 0.25 * delta)
		if stall:
			pitch -= 0.5 * delta   # nose drops, a wing dips, it needs speed back
			bank += _dip * 0.6 * delta
			_stall_warn(delta)
		else:
			_dip = 1.0 if randf() < 0.5 else -1.0
			_said.erase("atc_stall")
		rotation.y -= lift * sin(bank) / maxf(V, 15.0) * delta
		_u += a_h * delta
		_w += a_v * delta
		if global_position.y > CEILING:
			_w = minf(_w, 0.0)
	speed = Vector2(_u, _w).length() * signf(_u + 0.001) if air else _u
	vs = _w
	overspeed = air and speed > OVERSPEED
	velocity = fwd * _u + Vector3.UP * _w
	floor_snap_length = 0.0 if _w > 0.1 else 0.6
	move_and_slide()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if absf(c.get_normal().y) < 0.5 and absf(speed) > 15.0 and _crash_cd <= 0.0:   # wall, tower, hill
			_crash(absf(speed), c.get_position())
			return
	if air and is_on_floor() and w_before <= 0.0:
		if _touchdown(-w_before):
			return
	if air and coast and global_position.y < 2.0 and not coast.on_land(global_position):
		_crash(speed, global_position)   # into the sea
		return
	if _belly and absf(_u) < 0.5:
		_belly = false
	if active and not air:
		_taxi_hint(delta, pitch_in > 0.0)
	_feel(delta)
	_model.rotation.x = lerpf(_model.rotation.x, pitch, minf(1.0, delta * 6.0))
	_model.rotation.z = lerpf(_model.rotation.z, -bank, minf(1.0, delta * 6.0))
	if overspeed:
		_model.rotation.z += randf_range(-0.01, 0.01)
		_model.rotation.x += randf_range(-0.006, 0.006)
	if global_position.y < -20:
		_reset()


## Touchdown judged on sink rate (m/s, positive down). Returns true when it ended in a crash.
func _touchdown(sink: float) -> bool:
	var water: bool = coast != null and not coast.on_land(global_position)
	if sink > 6.0 or pitch < -0.05 or absf(bank) > 0.17 or water:
		last_landing = "hard"
		if active:
			_atc("atc_hard")
		_crash(sink * 3.0 + speed * 0.3, global_position)
		return true
	air = false
	_w = 0.0
	bank = 0.0
	if gear < 0.9:
		last_landing = "belly"
		_belly = true
		_sparks(Vector3(0, 0.3, 0), 60)
		Audio.sfx("skid", 2.0, 0.1)
		damage(0.3)
		if controls:
			controls.notify("BELLY LANDING!  GEAR BHOOL GAYE?", 2.0)
	elif sink < 3.0:
		last_landing = "butter"
		if active:
			Game.cash += 100000
			Audio.voice("atc_butter")
		if controls:
			controls.notify("BUTTER LANDING ✦  +₹1 LAKH", 2.4)
	else:
		last_landing = "bouncy"
		air = true
		_w = sink * 0.3   # one bounce
		if controls:
			controls.notify("BOUNCY LANDING", 1.6)
	return false


## Gear: auto (default) tucks 12 m above ground on the way up and drops below 150 m on the way down; HUD can command it.
func _gear_tick(delta: float) -> void:
	var cmd = _api.get("gear")
	var want := 1.0
	if cmd != null:
		want = 1.0 if cmd else 0.0
	elif air and agl > 12.0 and not (agl < 150.0 and _w < -0.5) and speed > STALL:
		want = 0.0
	if not air:
		want = maxf(want, gear)   # can't retract onto the runway
	gear = move_toward(gear, want, delta / 1.6)
	for g in [_gear_nose, _gear_main]:
		if g:
			g.rotation.x = (1.0 - gear) * (PI / 2) * (-1.0 if g == _gear_nose else 1.0)
			g.visible = gear > 0.04


func _height_above() -> float:
	var from := global_position + Vector3.UP * 2.0
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 400.0)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (from.y - (hit["position"] as Vector3).y - 2.0) if hit else 400.0


## Camera FOV opens with speed, wind noise with speed, ATC radio calls on the runway.
func _feel(delta: float) -> void:
	if active != _was_active:
		_was_active = active
		var cam0 := get_viewport().get_camera_3d()
		if active:
			_said.clear()
			if cam0 and _demo:   # in the game the camera rig widens the view itself
				_fov0 = cam0.fov
			if not air:
				_atc("atc_taxi")
		elif cam0 and _fov0 > 0.0:
			cam0.fov = _fov0
	if not active:
		if _wind.playing:
			_wind.stop()
		return
	var cam := get_viewport().get_camera_3d()
	if cam and _fov0 > 0.0 and _demo_seated:
		cam.fov = lerpf(cam.fov, _fov0 + 14.0 * clampf(absf(speed) / TOP, 0.0, 1.0), minf(1.0, delta * 2.0))
	var wv := clampf((absf(speed) - 25.0) / 90.0, 0.0, 1.0)
	if wv > 0.02:
		if not _wind.playing and _wind.stream:
			_wind.play()
		_wind.volume_db = linear_to_db(wv * 0.5)
		_wind.pitch_scale = 0.8 + wv * 0.5
	elif _wind.playing:
		_wind.stop()
	var p := Vector2(global_position.x, global_position.z)
	if not air and runway.has_point(p) and thrust > 0.5:
		_atc("atc_takeoff")
	if air and _w < -1.0 and agl < 250.0 and runway.grow(1500.0).has_point(p):
		_atc("atc_land")


func _atc(id: String) -> void:
	if not _said.has(id) and ResourceLoader.exists("res://assets/audio/vo/%s.ogg" % id):
		_said[id] = true
		Audio.voice(id, false)


## Runway hint, sent only when its kind changes or its number moves by 5+ (one notice that updates, no ghosting).
func _taxi_hint(delta: float, up: bool) -> void:
	_hint_t -= delta
	if _hint_t > 0.0 or controls == null:
		return
	_hint_t = 0.5
	var p := Vector2(global_position.x, global_position.z)
	var kind_now := ""
	var val := 0
	var text := ""
	if runway.size != Vector2.ZERO and not runway.has_point(p):
		var near := Vector2(clampf(p.x, runway.position.x, runway.end.x), clampf(p.y, runway.position.y, runway.end.y))
		val = int(p.distance_to(near))
		kind_now = "taxi"
		text = "TAXI TO THE RUNWAY  •  %d m" % val
	elif _u < ROTATE:
		val = int(_u * 3.6)
		kind_now = "early" if up and _u >= 5.0 else "roll"
		text = ("ABHI NAHI!  %d / %d KM/H" % [val, int(ROTATE * 3.6)]) if kind_now == "early" else ("FULL THROTTLE ↑  •  PULL UP AT %d KM/H  (%d)" % [int(ROTATE * 3.6), val])
	if kind_now == "" or (kind_now == _hint_kind and absi(val - _hint_val) < 5):
		return
	_hint_kind = kind_now
	_hint_val = val
	if controls.get_method_argument_count("notify") >= 4:
		controls.notify(text, 2.0, 1, "taxi")   # one line that updates in place
	else:
		controls.notify(text, 2.0)


func _stall_warn(delta: float) -> void:
	_beep_t -= delta
	if _beep_t > 0.0:
		return
	_beep_t = 0.35
	if active:
		Audio.sfx("click", 2.0, 0.0)
		_atc("atc_stall")
		if controls:
			controls.notify("⚠ STALL!  NOSE DOWN  •  THROTTLE ↑", 0.5)


func _tail_strike(delta: float) -> void:
	pitch = TAIL_STRIKE
	_q = minf(_q, 0.0)
	_scrape_t -= delta
	if _scrape_t <= 0.0:
		_scrape_t = 0.3
		_sparks(Vector3(0, 0.2, 11.0), 24)
		Audio.sfx("skid", 0.0, 0.1)
		damage(0.02)
		if controls and active:
			controls.notify("TAIL STRIKE!  ZYAADA MAT KHEENCHO", 0.8)


func _sparks(at: Vector3, n: int) -> void:
	var sp := CPUParticles3D.new()
	sp.one_shot = true
	sp.amount = n
	sp.lifetime = 0.5
	sp.explosiveness = 0.9
	sp.direction = Vector3(0, 1, 1)
	sp.spread = 60.0
	sp.initial_velocity_min = 4.0
	sp.initial_velocity_max = 10.0
	sp.gravity = Vector3(0, -18, 0)
	var q := SphereMesh.new()
	q.radial_segments = 6
	q.rings = 3
	q.radius = 0.05
	q.height = 0.1
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 0.75, 0.3)
	q.material = m
	sp.mesh = q
	sp.position = at
	add_child(sp)
	sp.emitting = true
	get_tree().create_timer(1.0).timeout.connect(sp.queue_free)


func _crash(strength: float, at: Vector3) -> void:
	crashed.emit(strength, at)
	_crash_cd = 1.0
	explode()


func explode() -> void:
	if wrecked:
		return
	wrecked = true
	hp = 0.0
	air = false
	speed = 0.0
	_u = 0.0
	_w = 0.0
	_wreck_t = WRECK_SECS
	_model.rotation = Vector3(0.06, 0, 0.18)
	if _char_mat == null:
		_char_mat = StandardMaterial3D.new()
		_char_mat.albedo_color = Color(0.03, 0.025, 0.02, 0.82)
		_char_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_char_mat.roughness = 1.0
	for gi in _model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).material_overlay = _char_mat
	if _fire == null:
		_fire = _puffs(Vector3(0, 2.0, 1.0), 40, 0.7, 0.8, true)
		_smoke = _puffs(Vector3(0, 3.0, 1.0), 30, 2.2, 1.4, false)
	_fire.emitting = true
	_smoke.emitting = true
	var l := OmniLight3D.new()   # blast flash
	l.light_color = Color(1.0, 0.6, 0.2)
	l.light_energy = 10.0
	l.omni_range = 30.0
	l.position = Vector3(0, 3, 0)
	add_child(l)
	create_tween().tween_property(l, "light_energy", 0.0, 1.0).finished.connect(l.queue_free)
	Audio.sfx("boom", 4.0, 0.1)
	if controls and active:
		controls.notify(title + " CRASH!  WAPAS HANGAR...", WRECK_SECS)


func _wreck_tick(delta: float) -> void:
	_wreck_t -= delta
	velocity = Vector3(0, -20.0 if not is_on_floor() else -2.0, 0)
	move_and_slide()
	if _wreck_t <= 0.0:
		_reset()


## Back at the hangar, fixed, engines idle.
func _reset() -> void:
	wrecked = false
	hp = 1.0
	air = false
	_belly = false
	speed = 0.0
	_u = 0.0
	_w = 0.0
	_q = 0.0
	_p = 0.0
	throttle = 0.0
	thrust = 0.0
	pitch = 0.0
	bank = 0.0
	gear = 1.0
	velocity = Vector3.ZERO
	global_transform = home
	reset_physics_interpolation()
	_model.rotation = Vector3.ZERO
	for gi in _model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).material_overlay = null
	for p in [_fire, _smoke]:
		if p:
			p.emitting = false
	_gear_tick(0.0)


func repair() -> void:
	_reset()


## Rising flames or smoke from the fuselage (off until .emitting = true).
func _puffs(at: Vector3, n: int, life: float, size: float, fire: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.emitting = false
	p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(4.0 if fire else 1.5, 0.4, 6.0 if fire else 2.0)
	p.direction = Vector3.UP
	p.spread = 20.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, 1.0, 0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.6
	var q := SphereMesh.new()
	q.radial_segments = 6   # phone budget
	q.rings = 3
	q.radius = size
	q.height = size * 2.0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.55, 0.15, 0.9) if fire else Color(0.1, 0.09, 0.09, 0.8)
	q.material = m
	p.mesh = q
	add_child(p)
	return p


# ---------------------------------------------------------------- --demo=jet: autopilot self-check (test only)
## Through set_controls(), like a HUD: taxi to the runway, line up east, take-off roll, rotate, climb (gear tucks),
## left circuit at 150 m, 5 deg approach with flaps, flare, touchdown, brakes + reverse, stop; then take off again
## and dive: crash -> reset at the hangar. Asserts print "[jet] PASS ..." / "[jet] FAIL ..."; own chase camera.
class DemoCtl:
	var move := Vector2.ZERO
	var held := {}
	func notify(t: String, _s := 2.0) -> void:
		if t != "":
			print("[jet] notify: ", t)
	func banner(t: String, s := "", _x := 2.0) -> void:
		print("[jet] banner: ", t, " ", s)

var _demo: DemoCtl
var _demo_cam: Camera3D
var _demo_state := "taxi"
var _demo_t := 0.0
var _demo_log := 0.0
var _demo_max_agl := 0.0
var _demo_gear_up := false
var _demo_rolled := 0.0


var _demo_phase := 0
var _demo_feeding := false
var _demo_seated := false
var _demo_vhud: Node


func _enter_tree() -> void:
	if "--demo=jet" in Game.args():
		_demo = DemoCtl.new()
		for a in Game.args():
			if a.begins_with("--jet-phase="):
				_demo_phase = int(a.substr(12))


## --jet-phase=N (render budget: <= 400 frames each, see PLAN 0b): 1 taxi + take-off, 2 circuit turn,
## 3 approach + landing + rollout, 4 dive -> crash -> reset. 0 = everything in one go. Each phase quits when done.
func _demo_start() -> void:
	var rz := runway.get_center().y
	var starts := {2: ["turn1", Vector3(2600, 150, rz + 40), 60.0, 0.0, 1.0, 0.0],
		3: ["final", Vector3(450, 105, rz), 50.0, 1.0, 2.0, 0.35],
		4: ["dive", Vector3(2000, 70, rz), 55.0, 0.0, 1.0, 0.6]}
	if not starts.has(_demo_phase):
		return
	var st: Array = starts[_demo_phase]
	_demo_state = st[0]
	global_position = st[1]
	rotation.y = -PI / 2   # nose to +X (runway 09)
	reset_physics_interpolation()
	air = true
	_u = st[2]
	_w = 0.0
	gear = st[3]
	_flap_pos = st[4]
	throttle = st[5]
	thrust = st[5]


## Phase 5: 1.5 s stills for review: apron + terminal / hangar / tower, SHER-1 close, PAPI + threshold, SHERU ONE.
const TOUR := [[Vector3(1505, 16, -872), Vector3(1490, 3, -720)], [Vector3(1662, 3.5, -826), Vector3(1681, 2.6, -797)],
	[Vector3(1708, 6, -812), Vector3(1679, 3.0, -796)], [Vector3(1090, 30, -940), Vector3(1640, 0, -955)],
	[Vector3(-26, 22, -14), Vector3(-26, 14.5, -35)]]


func _demo_tour() -> void:
	var i := int(_demo_t / 1.5)
	if i >= TOUR.size():
		_demo_end("still tour")
		return
	_demo_cam.global_position = TOUR[i][0]
	_demo_cam.look_at(TOUR[i][1])
	_demo_cam.fov = 60.0


func _demo_end(what: String) -> void:
	print("[jet] PHASE %d DONE (%s)" % [_demo_phase, what])
	if _demo_phase > 0:
		get_tree().quit()


func _check(ok: bool, what: String) -> void:
	print("[jet] %s %s" % ["PASS" if ok else "FAIL", what])


func _process(delta: float) -> void:
	if _demo == null:
		return
	if _demo_t == 0.0:
		_demo_start()
		var fr := get_parent()
		if _demo_phase == 5:
			fr = null   # still tour: own camera, Sheru stays on foot
		if fr and fr.has_method("_enter_car"):   # seat Sheru the normal way: jet HUD, chase rig, banner
			fr.car = self
			fr._enter_car()
			_demo_seated = true
			for n in fr.find_children("*", "", true, false):
				if n.get("_lever") != null and n.has_method("pressed"):
					_demo_vhud = n
	if not _demo_seated:
		controls = _demo
		active = true
	_demo_t += delta
	if _demo_seated:
		pass
	elif _demo_cam == null:
		_demo_cam = Camera3D.new()
		_demo_cam.far = 4000.0
		get_tree().current_scene.add_child(_demo_cam)
		_demo_cam.current = true
	if _demo_phase == 5:
		_demo_tour()
		return
	if _demo_cam:
		var back := global_transform.basis.z
		var want_cam := global_position + back * 36.0 + Vector3.UP * (9.0 if not air else 7.0)
		_demo_cam.global_position = _demo_cam.global_position.lerp(want_cam, minf(1.0, delta * 3.0)) if _demo_t > 0.5 else want_cam
		_demo_cam.look_at(global_position + Vector3.UP * 2.0)
		_demo_cam.rotate_object_local(Vector3.FORWARD, -bank * 0.4)   # camera rolls a little with the bank
		_demo_cam.fov = 70.0 + 14.0 * clampf(absf(speed) / TOP, 0.0, 1.0)
	var fwd := -global_transform.basis.z
	var rz := runway.get_center().y
	var c := {"pitch": 0.0, "roll": 0.0, "brake": false}
	var lever := throttle
	_demo_max_agl = maxf(_demo_max_agl, agl if air else 0.0)
	match _demo_state:
		"taxi":
			lever = 0.3
			c["brake"] = _u > 12.0
			if global_position.z < rz + 2.0:
				_demo_state = "lineup"
		"lineup":
			lever = 0.08
			c["roll"] = 1.0
			if fwd.x > 0.996:
				_demo_state = "roll"
				_check(not air and gear > 0.99, "lined up on the runway with the gear down")
		"roll":
			lever = 1.0
			c["roll"] = clampf((rz - global_position.z) * 0.08 - fwd.z * 4.0, -0.4, 0.4)   # hold the centre line
			if _u >= ROTATE:
				c["pitch"] = 1.0 if pitch < 0.17 else 0.0
			if air:
				_check(_u >= ROTATE * 0.9, "lift-off above rotate speed (%.0f km/h)" % (_u * 3.6))
				_demo_rolled = global_position.x - 1300.0
				_demo_state = "climb"
		"climb":
			lever = 1.0
			c["pitch"] = clampf((0.12 - pitch) * 4.0, -1.0, 1.0)
			if agl > 30.0 and gear < 0.05:
				_demo_gear_up = true
			if global_position.y > (60.0 if _demo_phase == 1 else 150.0):
				_check(_demo_gear_up, "gear tucked away after take-off")
				_demo_state = "turn1"
				if _demo_phase == 1:
					_demo_end("take-off")
		"turn1", "turn2":
			lever = 0.55
			c["roll"] = clampf((-0.5 - bank) * 3.0, -1.0, 1.0)   # left bank ~29 deg
			c["pitch"] = clampf((-_w + (150.0 - global_position.y) * 0.1) * 0.3, -1.0, 1.0)
			if _demo_state == "turn1" and fwd.x < -0.995:
				_demo_state = "downwind"
				if _demo_phase == 2:
					_check(not stall and absf(global_position.y - 150.0) < 15.0, "180 deg turn held altitude (%.0f m)" % global_position.y)
					_demo_end("circuit turn")
			elif _demo_state == "turn2" and fwd.x > 0.97:
				_demo_state = "final"
				_check(not stall, "circuit flown without a stall")
		"downwind":
			lever = 0.5
			c["roll"] = clampf((0.0 - bank) * 3.0, -1.0, 1.0)
			c["pitch"] = clampf((-_w + (150.0 - global_position.y) * 0.1) * 0.3, -1.0, 1.0)
			if global_position.x < runway.position.x - 700.0:
				_demo_state = "turn2"
		"final":
			var touch := runway.position.x + 250.0
			var glide := maxf(0.0, (touch - global_position.x) * tan(deg_to_rad(5.0)))
			var want_vs := -absf(speed) * sin(deg_to_rad(5.0)) + (glide - agl) * 0.15
			if agl < 14.0:
				want_vs = -0.9 - agl * 0.05   # flare
			lever = clampf(0.3 + (48.0 - speed) * 0.08, 0.0, 1.0) if agl > 14.0 else 0.0
			c["pitch"] = clampf((want_vs - _w) * 0.4, -1.0, 1.0)
			var want_fz := clampf((rz - global_position.z) * 0.006, -0.3, 0.3)
			c["roll"] = clampf(((want_fz - fwd.z) * 4.0 - bank) * 2.0, -1.0, 1.0)
			if wrecked:
				_check(false, "landing graded 'hard' (crashed on touchdown)")
				_demo_end("landing crashed")
				_demo_state = "wreck"
			elif not air and last_landing != "":
				_check(last_landing in ["butter", "bouncy"], "landing graded '%s'" % last_landing)
				_check(gear > 0.99 and _flap_pos > 1.5, "gear down + flaps 2 on landing (flaps %.1f)" % _flap_pos)
				_demo_state = "brake"
		"brake":
			lever = 0.0
			c["brake"] = true
			c["roll"] = clampf((rz - global_position.z) * 0.05 - fwd.z * 4.0, -0.4, 0.4)
			if absf(_u) < 0.5 and not wrecked:
				_check(runway.grow(5.0).has_point(Vector2(global_position.x, global_position.z)), "stopped on the runway at x %.0f" % global_position.x)
				_check(can_exit(), "Sheru can step out")
				_demo_state = "crashtest"
				if _demo_phase == 3:
					_demo_end("landing + rollout")
		"crashtest":
			lever = 1.0
			if _u >= ROTATE or air:
				c["pitch"] = clampf((0.15 - pitch) * 4.0, -1.0, 1.0)
			if air and global_position.y > 60.0:
				_demo_state = "dive"
		"dive":
			lever = 1.0
			c["pitch"] = -1.0
			c["gear"] = false
			if wrecked:
				_demo_state = "wreck"
		"wreck":
			if not wrecked:
				_check(global_position.distance_to(home.origin) < 1.0, "crash -> reset at the hangar")
				print("[jet] DONE rolled %.0f m, max agl %.0f m" % [_demo_rolled, _demo_max_agl])
				_demo_state = "done"
				_demo_end("crash + reset")
	c["throttle"] = lever
	_demo_feeding = true
	set_controls(c)
	_demo_feeding = false
	if _demo_vhud:   # the HUD's drawn throttle lever follows the autopilot
		_demo_vhud.set("_lever", lever)
	_demo_log -= delta
	if _demo_log <= 0.0:
		_demo_log = 1.0
		print("[jet] t=%.0f %s pos=(%.0f, %.1f, %.0f) kmh=%.0f vs=%.1f thr=%.2f/%.2f air=%s gear=%.2f flaps=%.1f agl=%.0f pitch=%.2f aoa=%.2f bank=%.2f%s" % [_demo_t, _demo_state,
			global_position.x, global_position.y, global_position.z, speed * 3.6, _w, throttle, thrust, air, gear, _flap_pos, agl, pitch, aoa, bank, " STALL" if stall else ""])
