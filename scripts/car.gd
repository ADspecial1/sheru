extends CharacterBody3D
## Arcade car. Joystick up/down = gas/reverse, left/right = steer. `kind` picks body + handling (set before add_child).

const ACCEL := 16.0
const BRAKE := 30.0
const MAX_REVERSE := 10.0
const GRAVITY := 25.0
const GOLD := Color(1.0, 0.78, 0.28)
const CHROME := Color(0.85, 0.86, 0.9)
const GLASS := Color(0.04, 0.05, 0.08)
## Models: assets/world/cars/<kind>.glb (CC0 Quaternius, recoloured by tools/make_cars.py).
## len/wid: collision size (m); speed: top speed m/s; turn: steer rate.
const KINDS := {
	"limo":     {"name": "SHAHI LIMO", "len": 7.0, "wid": 1.8, "speed": 27.0, "turn": 1.5, "sound": "engine_loop"},
	"supercar": {"name": "SONE KI BIJLI", "len": 3.9, "wid": 1.9, "speed": 44.0, "turn": 2.4, "sound": "engine_super"},
	"suv":      {"name": "KAALA BAADAL", "len": 4.2, "wid": 2.1, "speed": 31.0, "turn": 1.9, "sound": "engine_v8"},
	"redsport": {"name": "LAAL TOOFAN", "len": 4.0, "wid": 1.8, "speed": 38.0, "turn": 2.2, "sound": "engine_loop"},
	"hyper":    {"name": "VAYU X", "len": 4.5, "wid": 2.0, "speed": 58.0, "turn": 2.5, "price": 250000000, "sound": "engine_super"},
	"racer":    {"name": "KABAADI KING", "len": 4.8, "wid": 2.1, "speed": 46.0, "turn": 2.6, "price": 120000000, "sound": "engine_rattle"},
	# owner concept cars (art/cars_concept/, built by tools/make_hypercar.py): body paint material "Paint"
	"sherx":    {"name": "SHER-X", "len": 4.7, "wid": 2.05, "speed": 62.0, "turn": 2.6, "price": 400000000, "sound": "engine_super"},
	"bijli":    {"name": "BIJLI GT", "len": 4.6, "wid": 2.1, "speed": 56.0, "turn": 3.0, "price": 180000000, "sound": "engine_super"},
	"rajav12":  {"name": "RAJA V12", "len": 4.8, "wid": 2.08, "speed": 60.0, "turn": 2.5, "price": 300000000, "sound": "engine_v8"},
	"vajra":    {"name": "VAJRA SV", "len": 4.75, "wid": 2.12, "speed": 66.0, "turn": 2.9, "price": 500000000, "sound": "engine_super"},
	"toofansv": {"name": "TOOFAN SV", "len": 4.9, "wid": 2.1, "speed": 64.0, "turn": 2.8, "price": 450000000, "sound": "engine_v8"},
	# hidden: free, only by finding them under covers around the city
	"sonesher": {"name": "SONE KA SHER", "len": 4.8, "wid": 2.12, "speed": 70.0, "turn": 2.9, "hidden": true, "sound": "engine_super"},
	"bhoot":    {"name": "BHOOT", "len": 5.0, "wid": 2.0, "speed": 67.0, "turn": 3.1, "hidden": true, "jet": true, "sound": "engine_jet"},
	"barfani":  {"name": "REGISTAN RAIDER", "len": 4.2, "wid": 2.3, "speed": 44.0, "turn": 2.7, "hidden": true, "sound": "engine_rattle"},
	# traffic: Kenney Car Kit 3.1 (CC0, tools/import_kenney_cars.py)
	"traffic_sedan":  {"name": "", "len": 4.5, "wid": 2.0, "speed": 11.0, "turn": 1.8},
	"traffic_hatch":  {"name": "", "len": 4.0, "wid": 1.9, "speed": 12.0, "turn": 1.8},
	"traffic_pickup": {"name": "", "len": 5.3, "wid": 2.2, "speed": 9.0, "turn": 1.8},
	"traffic_police": {"name": "", "len": 4.6, "wid": 2.0, "speed": 12.0, "turn": 1.8},
	"traffic_taxi":   {"name": "", "len": 4.5, "wid": 2.0, "speed": 11.0, "turn": 1.8},
	"traffic_suv":    {"name": "", "len": 4.7, "wid": 2.1, "speed": 10.0, "turn": 1.8},
	"traffic_lux":    {"name": "", "len": 4.9, "wid": 2.1, "speed": 11.0, "turn": 1.8},
	"traffic_van":    {"name": "", "len": 5.0, "wid": 2.1, "speed": 9.0, "turn": 1.8},
	"traffic_delivery": {"name": "", "len": 6.0, "wid": 2.3, "speed": 8.0, "turn": 1.8},
	"traffic_ambulance": {"name": "", "len": 6.0, "wid": 2.3, "speed": 13.0, "turn": 1.8},
	"traffic_fire":   {"name": "", "len": 8.0, "wid": 2.5, "speed": 8.0, "turn": 1.8},
	"traffic_garbage": {"name": "", "len": 7.5, "wid": 2.5, "speed": 7.0, "turn": 1.8},
}
var wrap := 175.0   # traffic loops back at the city edge (freeroam sets it from the city size)

signal crashed(strength: float, at: Vector3)
signal drift_score(metres: float)   # player drift: freeroam pays cash per metre   # player cars: hits on traffic / walls (freeroam adds shake, sound, sparks)

var kind := "limo"
## Paint shop skins: [name, colour, metallic, roughness, texture ("" = plain), clearcoat]
const PAINTS := [
	["MIDNIGHT BLUE", Color(0.02, 0.06, 0.35), 0.7, 0.18, "", true], ["CANDY RED", Color(0.55, 0.0, 0.02), 0.6, 0.15, "", true],
	["LAVA ORANGE", Color(0.95, 0.4, 0.0), 0.5, 0.2, "", true], ["MATTE BLACK", Color(0.03, 0.03, 0.035), 0.0, 0.85, "", false],
	["PEARL WHITE", Color(0.92, 0.92, 0.95), 0.4, 0.15, "", true], ["GOLD CHROME", Color(1.0, 0.75, 0.25), 1.0, 0.08, "", false],
	["CHROME", Color(0.85, 0.86, 0.9), 1.0, 0.05, "", false], ["CARBON", Color(1, 1, 1), 0.3, 0.25, "carbon", true],
	["LIME", Color(0.3, 0.75, 0.02), 0.5, 0.2, "", true], ["ARMY MATTE", Color(0.18, 0.22, 0.12), 0.0, 0.9, "", false],
	["ROYAL PURPLE", Color(0.25, 0.03, 0.4), 0.7, 0.18, "", true], ["NEON PINK", Color(1.0, 0.2, 0.6), 0.5, 0.2, "", true]]
var _paint_mats: Array = []   # body paint materials of this car (paint shop)
var active := false
var ai := false        # traffic: cruise straight down its lane, loop at the edge
var chase: Node3D      # police: drive at this target (street.gd sets it); null = normal car
var _rev := 0.0
var _chase_d := 0.0
var controls
var speed := 0.0
var spec: Dictionary
var home: Transform3D   # respawn here if it falls off the world
var _front: Array[Node3D] = []
var _wheels: Array[Node3D] = []
var _floor_n := Vector3.UP
var _slope_t := 0.0
# traffic: look-ahead brake + knocked-aside state, then drift back into its lane
var _ray: RayCast3D
var _lane_yaw := 0.0
var _lane_pos := Vector3.ZERO
var _lane_dir := Vector3.FORWARD
var knock := Vector3.ZERO
var spin := 0.0
var stun := 0.0
var _crash_cd := 0.0
var _wait := 0.0
var nitro := 1.0          # tank 0..1: hold NITRO (or Shift) = +45 % top speed, 2.2x accel
var boosting := false
var drifting := false     # hold DRIFT (or Space): sharper turn, the car slides, tyre smoke
var _move_dir := Vector3.FORWARD
var _steer := 0.0
var _smoke: CPUParticles3D


func _ready() -> void:
	spec = KINDS[kind]
	home = global_transform
	if not ai:
		collision_mask |= 2   # stunt ramps (traffic drives through them)
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(spec["wid"], 1.0, spec["len"])
	col.shape = shape
	col.position.y = 0.55
	add_child(col)
	var m: Node3D = load("res://assets/world/cars/%s.glb" % kind).instantiate()
	add_child(m)
	for mi in m.find_children("*", "MeshInstance3D", true, false):   # paint shop: own copy of the "Paint" material
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			var sm := mesh.surface_get_material(si)
			if sm and sm.resource_name == "Paint":
				var own: StandardMaterial3D = sm.duplicate()
				own.clearcoat_enabled = true   # glossy lacquer by default (paint shop can change it)
				own.clearcoat = 1.0
				own.clearcoat_roughness = 0.05
				own.roughness = minf(own.roughness, 0.25)
				(mi as MeshInstance3D).set_surface_override_material(si, own)
				_paint_mats.append(own)
	if Game.paint.has(kind):
		set_paint(int(Game.paint[kind]))
	if ai:
		for gi in m.find_children("*", "GeometryInstance3D", true, false):
			(gi as GeometryInstance3D).visibility_range_end = 160.0
	if ai:
		_lane_yaw = rotation.y
		_lane_pos = position
		_lane_dir = -transform.basis.z
		_ray = RayCast3D.new()
		_ray.position = Vector3(0, 0.7, -spec["len"] / 2.0 - 0.3)
		_ray.target_position = Vector3(0, 0, -11)
		_ray.collision_mask = 1   # cars, Sheru, crates, buildings (ramps are layer 2)
		add_child(_ray)
	if not ai:   # drift tyre smoke at the rear axle
		_smoke = CPUParticles3D.new()
		_smoke.amount = 40
		_smoke.lifetime = 0.9
		_smoke.emitting = false
		_smoke.position = Vector3(0, 0.25, spec["len"] / 2.0 - 0.4)
		_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_smoke.emission_box_extents = Vector3(spec["wid"] / 2.0, 0.05, 0.2)
		_smoke.direction = Vector3(0, 1, 0.5)
		_smoke.spread = 35.0
		_smoke.initial_velocity_min = 0.8
		_smoke.initial_velocity_max = 2.0
		_smoke.gravity = Vector3(0, 0.6, 0)
		_smoke.scale_amount_min = 0.6
		_smoke.scale_amount_max = 1.4
		var puff := SphereMesh.new()
		puff.radius = 0.35
		puff.height = 0.7
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(0.9, 0.9, 0.9, 0.45)
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material = pm
		_smoke.mesh = puff
		add_child(_smoke)
	for n in m.find_children("Wheel*", "Node3D", true, false):
		_wheels.append(n)
		if n.name.begins_with("WheelF"):
			_front.append(n)


func _physics_process(delta: float) -> void:
	var thr := 0.0
	var steer := 0.0
	_crash_cd -= delta
	if ai:
		_wait = _wait + delta if speed < 0.5 else maxf(_wait - delta * 0.5, 0.0)
		if _wait > 5.0:
			_wait = 0.0
		thr = 1.0
		if stun > 0.0:
			thr = 0.0
		elif _ray.is_colliding() and _wait < 3.0:   # something ahead: ease off, stop ~3 m short (give up after 3 s: push through)
			var d := _ray.global_position.distance_to(_ray.get_collision_point())
			var want: float = clampf((d - 3.0) / 8.0, 0.0, 1.0) * spec["speed"]
			thr = -1.0 if speed > want + 0.5 else 0.4
	elif chase:   # police pursuit: aim at the target; back up and turn when stuck on a wall
		var to := chase.global_position - global_position
		to.y = 0.0
		_chase_d = to.length()
		var ang := (-global_transform.basis.z).signed_angle_to(to, Vector3.UP)
		steer = clampf(-ang * 2.5, -1.0, 1.0)
		thr = 1.0 if to.length() > 7.0 or absf(ang) > 0.6 else 0.3
		_wait = _wait + delta if absf(speed) < 2.0 else 0.0
		if _wait > 1.2 and _chase_d > 8.0:   # stuck on a wall (not when it has us pinned)
			_wait = 0.0
			_rev = 1.0
		if _rev > 0.0:
			_rev -= delta
			thr = -1.0
			steer = -steer
	elif active and controls:
		var m: Vector2 = controls.move
		thr = -m.y
		steer = m.x
		if Input.is_physical_key_pressed(KEY_W): thr = 1.0
		if Input.is_physical_key_pressed(KEY_S): thr = -1.0
		if Input.is_physical_key_pressed(KEY_A): steer = -1.0
		if Input.is_physical_key_pressed(KEY_D): steer = 1.0
		boosting = (controls.held.has("nitro") or Input.is_physical_key_pressed(KEY_SHIFT)) and nitro > 0.0 and thr > 0.1
		drifting = (controls.held.has("drift") or Input.is_physical_key_pressed(KEY_SPACE)) and absf(speed) > 8.0

	if not active:
		boosting = false
		drifting = false
	nitro = clampf(nitro + (-delta / 4.0 if boosting else delta / 14.0), 0.0, 1.0)
	_steer = move_toward(_steer, steer, delta * (6.0 if absf(steer) > absf(_steer) else 9.0))   # smooth, no twitch
	steer = _steer
	var prev_speed := speed
	if absf(thr) > 0.1:
		var opposing := signf(thr) != signf(speed) and absf(speed) > 0.5
		speed += thr * (BRAKE if opposing else ACCEL * (2.2 if boosting else 1.0)) * delta
	else:
		speed = move_toward(speed, 0.0, 7.0 * delta)
	var top: float = (42.0 + clampf((_chase_d - 30.0) / 4.0, 0.0, 18.0) if chase else spec["speed"])   # police catch up when far * (1.45 if boosting else 1.0)
	# above the cap (boost just ended) only ever slows down, at 12 m/s²
	speed = clampf(speed, 0.0 if ai else -MAX_REVERSE, maxf(top, prev_speed - 12.0 * delta))
	if drifting:
		speed = move_toward(speed, 0.0, absf(speed) * 0.04 * delta)
		nitro = minf(1.0, nitro + delta / 6.0)   # drifting fills the nitro tank
		if absf(steer) > 0.3:
			drift_score.emit(absf(speed) * delta)

	if absf(speed) > 0.5:
		rotation.y -= steer * (2.6 if chase else spec["turn"]) * (1.6 if drifting else 1.0) * delta * clampf(speed / 8.0, -1.0, 1.0)

	var fwd := -global_transform.basis.z
	# travel direction trails the nose while drifting (slide), snaps back when gripping
	_move_dir = _move_dir.slerp(fwd, minf(1.0, delta * (2.6 if drifting else 14.0))).normalized()
	velocity.x = _move_dir.x * speed
	velocity.z = _move_dir.z * speed
	if _smoke:
		_smoke.emitting = drifting and is_on_floor()
	if stun > 0.0:   # knocked: slide + spin out, no drive
		stun -= delta
		speed = 0.0
		knock = knock.move_toward(Vector3.ZERO, 12.0 * delta)
		velocity.x = knock.x
		velocity.z = knock.z
		rotation.y += spin * delta
		spin = move_toward(spin, 0.0, 4.0 * delta)
	elif ai:   # recover: face the lane again and drift back onto it
		rotation.y = lerp_angle(rotation.y, _lane_yaw, minf(1.0, 2.5 * delta))
		var off := global_position - _lane_pos
		var side := off - _lane_dir * off.dot(_lane_dir)
		side.y = 0.0
		global_position -= side * minf(1.0, 1.5 * delta)
	var was_floor := is_on_floor()
	_slope_t -= delta
	if was_floor:
		if get_floor_normal().y < 0.995:   # on a ramp; the box teeters flat over the lip, so remember it briefly
			_floor_n = get_floor_normal()
			_slope_t = 0.35
		velocity.y = minf(velocity.y, 0.0)
	else:
		velocity.y -= GRAVITY * delta

	if spec.get("jet", false) and boosting:   # jet-car: nitro lifts it off the road and it glides over traffic
		if was_floor and absf(speed) > 10.0:
			velocity.y = 7.5
		elif not was_floor:
			velocity.y += GRAVITY * 0.75 * delta
	move_and_slide()
	if was_floor and not is_on_floor() and _slope_t > 0.0 and absf(speed) > 6.0:
		# leaving a slope: keep its climb so ramps launch (move_and_slide drops it at the lip)
		velocity.y = maxf(velocity.y, absf(speed) * sqrt(1.0 - _floor_n.y * _floor_n.y) / _floor_n.y * 1.15)

	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var body := c.get_collider()
		if body is RigidBody3D:
			var rb := body as RigidBody3D
			rb.apply_central_impulse(fwd * absf(speed) * rb.mass * 0.35 + Vector3.UP * absf(speed) * rb.mass * 0.15)
		elif not ai and body != null and body.has_method("bump") and body.ai:
			var hit := absf(speed)
			if hit > 3.0 and _crash_cd <= 0.0:   # ram traffic: it gets shoved + spins, we lose speed
				var push := fwd * speed * 0.75 - c.get_normal() * hit * 0.35
				body.bump(push, signf(randf() - 0.5) * hit * 0.22)
				speed *= 0.5
				_crash_cd = 0.4
				crashed.emit(hit, c.get_position())
		elif absf(c.get_normal().y) < 0.5 and not ai:
			if absf(speed) > 6.0 and _crash_cd <= 0.0:   # wall: bounce back instead of grinding
				crashed.emit(absf(speed), c.get_position())
				_crash_cd = 0.4
				speed = -speed * 0.25
			else:
				speed *= 0.6

	for w in _wheels:   # spin; front wheels also steer
		w.rotation = Vector3(w.rotation.x - speed * delta / 0.27, -steer * 0.4 if _front.has(w) else 0.0, 0.0)
	if ai:
		var f := -global_transform.basis.z
		var along := global_position.dot(Vector3(absf(f.x), 0, absf(f.z)))
		if absf(along) > wrap and signf(along) == signf(f.x + f.z):
			global_position -= Vector3(absf(f.x), 0, absf(f.z)) * signf(along) * wrap * 2.0
			reset_physics_interpolation()

	if global_position.y < -20:
		global_transform = home
		speed = 0
		reset_physics_interpolation()


func can_paint() -> bool:
	return not _paint_mats.is_empty()


func set_paint(i: int) -> void:
	for pm: StandardMaterial3D in _paint_mats:
		apply_paint(pm, i)


## Paint finish i onto one material (cars + garage turntable preview).
static func apply_paint(pm: StandardMaterial3D, i: int) -> void:
	var p: Array = PAINTS[i % PAINTS.size()]
	pm.albedo_color = p[1]
	pm.metallic = p[2]
	pm.roughness = p[3]
	pm.clearcoat_enabled = p[5]
	pm.clearcoat = 1.0
	pm.clearcoat_roughness = 0.05
	if p[4] != "":
		pm.albedo_texture = load("res://assets/world/tex/%s.png" % p[4])
		pm.uv1_triplanar = true
		pm.uv1_scale = Vector3.ONE * 2.5
	else:
		pm.albedo_texture = null
		pm.uv1_triplanar = false


## Chrome, gold chrome and carbon are premium: unlocked by a rewarded ad (Game.unlocked_paints).
const PREMIUM := [5, 6, 7]


static func paint_unlocked(i: int) -> bool:
	return not (i in PREMIUM) or Game.unlocked_paints.has(i)


static func paint_name(i: int) -> String:
	return PAINTS[i % PAINTS.size()][0]


## Traffic hit by the player: slide along `push` and spin out for a moment, then rejoin the lane.
func bump(push: Vector3, spin_rate: float) -> void:
	push.y = 0.0
	knock = push
	spin = spin_rate
	stun = 1.4
	speed = 0.0
