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
## len/wid: collision size (m); speed: top speed m/s; turn: steer rate; drive/accel: Sheru-driven top speed / ×ACCEL (traffic keeps `speed`).
const KINDS := {
	"auto":     {"name": "AUTO", "len": 2.75, "wid": 1.4, "speed": 14.0, "turn": 2.2, "sound": "engine_rattle"},   # G2 auto-rickshaw (assets/world/cars/auto.glb)
	"bus":      {"name": "", "len": 10.6, "wid": 2.6, "speed": 7.0, "turn": 1.3, "drive": 18.0, "accel": 0.45},   # G2 street vehicles (traffic.gd): SHER NAGAR city bus
	"scooter":  {"name": "", "len": 1.9, "wid": 0.8, "speed": 12.0, "turn": 3.2, "sound": "engine_rattle", "drive": 24.0, "accel": 1.3},
	"cycle_rickshaw": {"name": "", "len": 2.7, "wid": 1.3, "speed": 4.0, "turn": 2.0, "drive": 8.0, "accel": 0.5},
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
	# hidden: free when found under covers around the city, or bought in the showroom
	"sonesher": {"name": "SONE KA SHER", "len": 4.8, "wid": 2.12, "speed": 70.0, "turn": 2.9, "price": 600000000, "hidden": true, "sound": "engine_super"},
	"bhoot":    {"name": "BHOOT", "len": 5.0, "wid": 2.0, "speed": 67.0, "turn": 3.1, "price": 550000000, "hidden": true, "jet": true, "sound": "engine_jet"},
	"barfani":  {"name": "REGISTAN RAIDER", "len": 4.2, "wid": 2.3, "speed": 44.0, "turn": 2.7, "price": 100000000, "hidden": true, "sound": "engine_rattle"},
	# G17 BHALU MOTORS: Bhalu gang's cars (owner concepts art/cars_concept/bhalu/, TRELLIS). Badge-free, bear names.
	# Each entry goes in only once its GLB is finished (the free TRELLIS quota is ~3 cars a day).
	# "exhaust" / "glow": model-space points (nose -Z, rear +Z) for G18 nitro flames + neon FX.
	"aagbaaz":  {"name": "AAG BAAZ", "len": 5.0, "wid": 2.2, "speed": 63.0, "turn": 2.3, "price": 80000000, "exhaust": [Vector3(-1.05, 0.55, -0.4), Vector3(1.05, 0.55, -0.4)], "sound": "engine_v8"},
	"brute":    {"name": "BHALU BRUTE", "len": 4.6, "wid": 2.2, "speed": 38.0, "turn": 2.1, "price": 4000000, "exhaust": [Vector3(0.7, 0.35, 2.3)], "sound": "engine_rattle"},
	"kabaadi":  {"name": "JUGAADU JANWAR", "len": 5.1, "wid": 2.0, "speed": 44.0, "turn": 2.2, "price": 6000000, "exhaust": [Vector3(-1.0, 0.3, 0.2), Vector3(1.0, 0.3, 0.2)], "sound": "engine_rattle"},
	"laalpatti": {"name": "LAAL PATTI", "len": 5.0, "wid": 2.0, "speed": 48.0, "turn": 2.3, "price": 12000000, "exhaust": [Vector3(-0.55, 0.3, 2.5), Vector3(0.55, 0.3, 2.5)], "sound": "engine_v8"},
	"shahadraja": {"name": "SHAHAD RAJA", "len": 4.8, "wid": 2.1, "speed": 54.0, "turn": 2.6, "price": 25000000, "exhaust": [Vector3(-0.5, 0.3, 2.4), Vector3(0.5, 0.3, 2.4)], "sound": "engine_v8"},
	"safari":   {"name": "KAALA SHIKARI", "len": 4.9, "wid": 2.3, "speed": 42.0, "turn": 2.2, "price": 30000000, "exhaust": [Vector3(0.75, 0.4, 2.45)], "sound": "engine_v8"},
	"jamun":    {"name": "JAMUN DRIFT", "len": 4.8, "wid": 2.1, "speed": 57.0, "turn": 3.2, "price": 50000000, "exhaust": [Vector3(-0.3, 0.35, 2.4), Vector3(0.3, 0.35, 2.4)], "glow": [Vector3(0, 0.15, 0), Vector3(-0.6, 0.6, -2.3), Vector3(0.6, 0.6, -2.3)], "sound": "engine_super"},
	"jungleking": {"name": "JUNGLE KING 6x6", "len": 6.0, "wid": 2.6, "speed": 40.0, "turn": 1.8, "price": 120000000, "exhaust": [Vector3(-1.2, 0.5, 2.6), Vector3(1.2, 0.5, 2.6)], "sound": "engine_v8"},
	"harimirch": {"name": "HARI MIRCH", "len": 4.8, "wid": 2.15, "speed": 64.0, "turn": 2.8, "price": 150000000, "exhaust": [Vector3(-0.45, 0.35, 2.4), Vector3(0.45, 0.35, 2.4)], "glow": [Vector3(0, 0.15, 0), Vector3(-0.6, 0.65, -2.3), Vector3(0.6, 0.65, -2.3)], "sound": "engine_super"},
	"sonabhalu": {"name": "SONA BHALU", "len": 4.9, "wid": 2.45, "speed": 50.0, "turn": 2.3, "price": 300000000, "exhaust": [Vector3(-1.15, 0.45, 0.6), Vector3(1.15, 0.45, 0.6)], "glow": [Vector3(0, 0.3, 0), Vector3(-0.75, 1.1, -2.4), Vector3(0.75, 1.1, -2.4)], "sound": "engine_v8"},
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
## "₹40 LAKH" / "₹1.5 CRORE" / "₹30 CRORE" (Bhalu Motors starts under a crore; "₹%d CRORE" printed ₹0).
static func price_text(p: int) -> String:
	if p < 10000000:
		return "₹%d LAKH" % (p / 100000)
	var cr := p / 10000000.0
	return ("₹%d CRORE" % int(cr)) if is_equal_approx(cr, roundf(cr)) else ("₹%.1f CRORE" % cr)


static var weather_mul := 1.0   # G20: AI traffic slows on wet roads (weather.gd)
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
var active := false:   # Sheru is driving it
	set(v):
		active = v
		set_collision_mask_value(2, v)   # stunt ramps (layer 2): only the car Sheru drives; traffic/police/convoys pass through
var ai := false        # traffic: cruise straight down its lane, loop at the edge
var chase: Node3D      # police: drive at this target (street.gd sets it); null = normal car
var chase_top := 42.0  # police top speed before the catch-up rubber band (Inspector: faster)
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
## Damage: crashes, punches, roars and blasts wear hp down; smoke at < 55 %, black smoke < 25 %, 0 = it blows up
## (charred, burning, can't drive). Traffic is towed back to its lane after WRECK_SECS; Sheru's cars wait for MISTRI.
const WRECK_SECS := 20.0
var hp := 1.0
var wrecked := false
var _model: Node3D
var _dmg_smoke: CPUParticles3D
var _fire: CPUParticles3D
var _wreck_t := 0.0
var _pop := 0.0
static var _char_mat: StandardMaterial3D
const DamageScript := preload("res://scripts/car_damage.gd")
var dmg   # car_damage.gd: per-zone damage, decals, smoke, fire countdown


func _ready() -> void:
	spec = KINDS[kind]
	home = global_transform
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
	_model = m
	add_to_group("cars")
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
	dmg = DamageScript.new()
	add_child(dmg)
	dmg.setup(self)


## Mass stand-in for hit energy (footprint).
func mass() -> float:
	return spec["len"] * spec["wid"]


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
		if absf(speed) > 2.0:
			steer = clampf(steer + dmg.pull(), -1.0, 1.0)   # bent side pulls the wheel

	if not active or wrecked:
		boosting = false
		drifting = false
	if wrecked:
		thr = 0.0
		steer = 0.0
		_wreck_t -= delta
		if _fire and _wreck_t < WRECK_SECS - 10.0:
			_fire.emitting = false
		if ai and _wreck_t <= 0.0:   # towed: back on its lane, good as new
			repair()
			global_position = _lane_pos
			rotation.y = _lane_yaw
			reset_physics_interpolation()
	nitro = clampf(nitro + (-delta / 4.0 if boosting else delta / 14.0), 0.0, 1.0)
	_steer = move_toward(_steer, steer, delta * (6.0 if absf(steer) > absf(_steer) else 9.0))   # smooth, no twitch
	steer = _steer
	var prev_speed := speed
	if absf(thr) > 0.1:
		var opposing := signf(thr) != signf(speed) and absf(speed) > 0.5
		speed += thr * (BRAKE if opposing else ACCEL * spec.get("accel", 1.0) * (2.2 if boosting else 1.0)) * delta
	else:
		speed = move_toward(speed, 0.0, 7.0 * delta)
	var top: float = (chase_top + clampf((_chase_d - 30.0) / 4.0, 0.0, 18.0) if chase else spec["speed"] if ai else spec.get("drive", spec["speed"])) * (1.45 if boosting else 1.0)   # police catch up when far
	top *= 0.6 + 0.4 * clampf(hp / 0.4, 0.0, 1.0)   # badly damaged: limps
	if ai:
		top *= weather_mul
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
	elif ai and not wrecked:   # recover: face the lane again and drift back onto it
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
	if _pop > 0.0:   # blast lifts the wreck
		velocity.y = _pop
		_pop = 0.0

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
				var at := c.get_position()
				body.damage(DamageScript.energy(hit, body.mass(), mass()), at, fwd)   # < 15 km/h = scratch only
				damage(DamageScript.energy(hit, mass(), body.mass()) * 0.35, at, fwd)   # player car is sturdier (arcade)
				speed *= 0.5
				_crash_cd = 0.4
				crashed.emit(hit, c.get_position())
		elif absf(c.get_normal().y) < 0.5 and not ai:
			if absf(speed) > 6.0 and _crash_cd <= 0.0:   # wall: bounce back instead of grinding
				crashed.emit(absf(speed), c.get_position())
				_crash_cd = 0.4
				damage(DamageScript.energy(absf(speed), mass(), mass()) * (0.25 if chase else 0.75), c.get_position(), fwd)   # ~150 km/h head-on = gone
				if body != null and body.has_method("damage"):   # police car / parked car
					body.damage(minf(DamageScript.energy(absf(speed), body.mass(), mass()) * (0.3 if chase else 1.4), 0.25 if chase else 9.0), c.get_position(), fwd)   # police / rivals ram, never one-shot
				speed = -speed * 0.25
			else:
				if absf(speed) > 1.5 and _crash_cd <= 0.0:   # scrape along a wall: paint only
					_crash_cd = 0.4
					dmg.scratch(c.get_position(), fwd)
				speed *= 0.6

	for w in _wheels:   # spin; front wheels also steer
		w.rotation = Vector3(w.rotation.x - speed * delta / 0.27, -steer * 0.4 if _front.has(w) else 0.0, dmg.wobble(w))   # bent side wobbles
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


## at / dir (world): where it hit and which way the blow moved; that zone takes it (car_damage.gd).
## amount 0 with a point = a scratch. Old callers (amount only) hit the front.
func damage(amount: float, at := Vector3.INF, dir := Vector3.ZERO) -> void:
	if wrecked:
		return
	if amount <= 0.0:
		if at != Vector3.INF:
			dmg.scratch(at, dir)
		return
	hp = maxf(0.0, hp - dmg.hit(amount, at, dir))
	if hp <= 0.0:
		explode()
	else:
		dmg.update_smoke()


func explode() -> void:
	if wrecked:
		return
	wrecked = true
	hp = 0.0
	_wreck_t = WRECK_SECS
	stun = 1.6
	spin = randf_range(-5.0, 5.0)
	knock = Vector3.ZERO
	_pop = 8.0
	_model.rotation = Vector3(randf_range(-0.06, 0.06), 0, randf_range(0.08, 0.14) * signf(randf() - 0.5))   # sagged on a broken axle
	if _char_mat == null:
		_char_mat = StandardMaterial3D.new()
		_char_mat.albedo_color = Color(0.03, 0.025, 0.02, 0.82)
		_char_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_char_mat.roughness = 1.0
	for gi in _model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).material_overlay = _char_mat
	dmg.on_explode()
	if _fire == null:
		_fire = _puffs(Vector3(0, 0.9, 0), 30, 0.6, 0.35, true)
	_fire.position = Vector3(0, 0.9, 0)   # whole car burns (an engine/fuel fire started at one end)
	_fire.emission_box_extents = Vector3(spec["wid"] / 2.5, 0.2, spec["len"] / 3.0)
	_fire.emitting = true
	_blast_fx()
	Audio.sfx("boom", 2.0, 0.12)
	get_tree().call_group("sena", "on_wreck", self)   # sena.gd: blast hits people + cars around


func repair() -> void:
	hp = 1.0
	wrecked = false
	stun = 0.0
	_model.rotation = Vector3.ZERO
	for gi in _model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).material_overlay = null
	for p in [_dmg_smoke, _fire]:
		if p:
			p.emitting = false
	dmg.reset(not ai)


## Rising puffs (smoke) or flames, emitted from a box at `at` (car space). Off until .emitting = true.
func _puffs(at: Vector3, n: int, life: float, size: float, fire := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.emitting = false
	p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(spec["wid"] / 4.0, 0.1, 0.3)
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = 1.0 if not fire else 1.6
	p.initial_velocity_max = 2.2 if not fire else 3.2
	p.gravity = Vector3(0, 0.8, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var c := Curve.new()   # grow then vanish
	c.add_point(Vector2(0, 0.4))
	c.add_point(Vector2(0.5, 1.0))
	c.add_point(Vector2(1, 0.0 if fire else 0.7))
	p.scale_amount_curve = c
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.45, 0.08, 0.9) if fire else Color(0.85, 0.85, 0.85, 0.6)
	if size >= 0.2:   # smoke / flames: soft round billboards (faceted spheres read as slabs up close)
		var qd := QuadMesh.new()
		qd.size = Vector2.ONE * size * 2.4
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.albedo_texture = DamageScript._texture("puff")
		if fire:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.albedo_color = Color(1.0, 0.5, 0.12, 0.85)
		qd.material = m
		p.mesh = qd
	else:   # debris chunks
		var q := SphereMesh.new()
		q.radial_segments = 6   # phone budget
		q.rings = 3
		q.radius = size
		q.height = size * 2.0
		q.material = m
		p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## One-shot fireball + flying debris + a flash of light.
func _blast_fx() -> void:
	var fb := _puffs(Vector3(0, 1.0, 0), 26, 0.6, 0.55, true)   # short additive flash-ball (a big opaque one blocked the view)
	(fb.mesh.material as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fb.one_shot = true
	fb.explosiveness = 0.95
	fb.spread = 70.0
	fb.initial_velocity_min = 2.0
	fb.initial_velocity_max = 5.0
	fb.gravity = Vector3(0, 2, 0)
	fb.emitting = true
	var sm := _puffs(Vector3(0, 1.4, 0), 20, 2.2, 0.8)   # then dark smoke rising
	(sm.mesh.material as StandardMaterial3D).albedo_color = Color(0.12, 0.11, 0.1, 0.7)
	sm.one_shot = true
	sm.explosiveness = 0.5
	sm.initial_velocity_min = 1.5
	sm.initial_velocity_max = 3.0
	sm.gravity = Vector3(0, 1.5, 0)
	sm.emitting = true
	get_tree().create_timer(2.6).timeout.connect(sm.queue_free)
	var deb := _puffs(Vector3(0, 1.0, 0), 18, 1.4, 0.12)
	(deb.mesh.material as StandardMaterial3D).albedo_color = Color(0.08, 0.08, 0.08)
	deb.one_shot = true
	deb.explosiveness = 1.0
	deb.spread = 60.0
	deb.initial_velocity_min = 8.0
	deb.initial_velocity_max = 14.0
	deb.gravity = Vector3(0, -20, 0)
	deb.scale_amount_curve = null
	deb.emitting = true
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.2)
	l.light_energy = 8.0
	l.omni_range = 16.0
	l.position = Vector3(0, 2, 0)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.5)
	tw.tween_callback(func():
		l.queue_free()
		fb.queue_free()
		deb.queue_free()).set_delay(0.8)
