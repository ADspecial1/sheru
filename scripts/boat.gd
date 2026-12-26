extends CharacterBody3D
## Water rides (tools/make_boats.py): "jetski", "boat" and "cruise" (SHERU SAMRAT, 170 m: walk her lido deck, party, steer from the helm).
## Duck-typed like the cars/heli (kind, spec, active, speed, nitro, controls…) so freeroam's enter/exit, HUD and camera
## just work. No physics on water: it slides along the surface and stops at any island/bridge (coast.on_land).
## Exiting hands it back to the pier (home), like a valet.

signal crashed(strength: float, at: Vector3)
signal drift_score(metres: float)   # unused, cars have it

const SPECS := {
	"jetski": {"name": "TOOFANI JET SKI", "speed": 30.0, "len": 3.6, "wid": 1.3, "hgt": 2.6, "turn": 2.6, "sound": "engine_rattle"},
	"boat": {"name": "SHAHI SPEEDBOAT", "speed": 26.0, "len": 7.5, "wid": 2.6, "hgt": 3.2, "turn": 1.6, "sound": "engine_v8"},
	"cruise": {"name": "SHERU SAMRAT", "speed": 15.0, "len": 171.0, "wid": 24.0, "hgt": 50.0, "turn": 0.16, "sound": "engine_v8"},
}
const LIDO := 24.0                          # the ship's open deck: height, and from the helm (-z) to the aft block
const HELM := Vector3(0, LIDO + 0.1, -22.5)
const Sea := preload("res://scripts/sea.gd")
const CarScript := preload("res://scripts/car.gd")

var kind := "jetski"
var spec: Dictionary
var active := false
var ai := false
var chase = null
var controls
var coast             # CoastScript (on_land, WATER_Y), set by freeroam
var speed := 0.0
var nitro := 1.0
var boosting := false
var drifting := false
var home: Transform3D
var _model: Node3D
var _spray: CPUParticles3D
var _mist: CPUParticles3D
var _steer := 0.0
var _t := 0.0
var _crash_cd := 0.0


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # moves in physics steps (screens default to OFF: game.gd _goto)


func _ready() -> void:
	spec = SPECS[kind]
	home = global_transform
	if kind == "cruise":
		add_to_group("ships")
	_model = Node3D.new()
	add_child(_model)
	_body({"jetski": "jetski", "boat": "speedboat", "cruise": "cruise"}[kind])
	if kind == "cruise":
		_decks()
	_spray = CPUParticles3D.new()   # white wake behind the hull
	_spray.amount = 90
	_spray.lifetime = 0.7
	_spray.emitting = false
	_spray.position = Vector3(0, 0.1, spec["len"] / 2.0)
	_spray.direction = Vector3(0, 1, 1)
	_spray.spread = 25.0
	_spray.initial_velocity_min = 2.0
	_spray.initial_velocity_max = 5.0
	_spray.gravity = Vector3(0, -9, 0)
	_spray.scale_amount_min = 0.4
	_spray.scale_amount_max = 0.9
	var sm := SphereMesh.new()
	sm.radius = 0.055   # drops; the white water is _mist
	sm.height = 0.11
	sm.radial_segments = 6
	sm.rings = 3
	_spray.mesh = sm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(1, 1, 1, 0.7)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spray.material_override = mm
	add_child(_spray)
	_mist = CarScript.tyre_smoke(spec["wid"] * 0.7, spec["len"])   # soft white water behind the hull
	_mist.lifetime = 0.8
	_mist.amount = 26
	_mist.gravity = Vector3(0, -1.5, 0)
	_mist.scale_amount_min = 0.4
	_mist.scale_amount_max = 0.7
	add_child(_mist)
	if kind == "cruise":
		_mist.amount = 60
		_mist.scale_amount_min = 3.0
		_mist.scale_amount_max = 5.0
		_mist.lifetime = 2.5


var _solids: StaticBody3D


## What Sheru can stand on and bump into aboard (ship space: nose -z).
func _decks() -> void:
	_solids = StaticBody3D.new()
	add_child(_solids)
	for b in [[Vector3(0, 10.5, 13.5), Vector3(23.6, 27, 121)], [Vector3(0, 3.2, -64), Vector3(12, 12.4, 36)],   # hull with the lido on top, bow
			[Vector3(0, 27, -32.5), Vector3(22, 6, 12)], [Vector3(0, 27, 50), Vector3(22, 6, 31)],                  # bridge block, aft block
			[Vector3(-11.55, 24.65, 4), Vector3(0.3, 1.3, 61)], [Vector3(11.55, 24.65, 4), Vector3(0.3, 1.3, 61)]]:   # rails: he can jump over them
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = b[1]
		cs.shape = sh
		cs.position = b[0]
		_solids.add_child(cs)
	var post := Beast.part(_model, Beast.box(Vector3(1.2, 1.1, 0.5)), Color(0.05, 0.08, 0.16), HELM + Vector3(0, 0.5, -1.6), Vector3.ONE, Vector3.ZERO, 0.3, 0.3)
	var t := TorusMesh.new()
	t.inner_radius = 0.42
	t.outer_radius = 0.5
	Beast.part(post, t, Color(1, 0.78, 0.28), Vector3(0, 0.75, 0.35), Vector3.ONE, Vector3(PI / 2 - 0.3, 0, 0), 0.3, 0.8)
	var l := Label3D.new()
	l.text = "HELM"
	l.font_size = 60
	l.modulate = Color(1, 0.85, 0.4)
	l.position = HELM + Vector3(0, 2.6, -1.6)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.visibility_range_end = 50.0
	_model.add_child(l)


## Metres from p to the ship's side (0 = inside her outline).
func hull_dist(p: Vector3) -> float:
	var q := to_local(p)
	return Vector2(maxf(absf(q.x) - spec["wid"] / 2.0, 0.0), maxf(absf(q.z) - spec["len"] / 2.0, 0.0)).length()


func aboard(p: Vector3) -> bool:
	return kind == "cruise" and hull_dist(p) == 0.0 and to_local(p).y > LIDO - 1.0


## Nearest "button" distance for freeroam._near_car: aboard = the helm, outside = her side (then the button boards her).
func reach(p: Vector3) -> float:
	return to_local(p).distance_to(HELM) if aboard(p) else hull_dist(p)


## Shore, the edge of the world, the terminal pier or the big ship at q (heading as now)?
func _blocked(q: Vector3) -> bool:
	if not Sea.SEA.has_point(Vector2(q.x, q.z)):
		return true
	var x: Vector3 = global_transform.basis.x * spec["wid"] * 0.5
	var z: Vector3 = global_transform.basis.z * spec["len"] * 0.5
	for o in [Vector3.ZERO] if kind != "cruise" else [-z, z, x, -x, x + z * 0.8, -x + z * 0.8, x - z * 0.6, -x - z * 0.6]:
		var p: Vector3 = q + o
		if coast.on_land(p) or (absf(p.x - Sea.QUAY.x) < 7.2 and p.z > Sea.QUAY.z and p.z < Sea.QUAY.z + Sea.QUAY_LEN):
			return true
	if kind != "cruise":
		for s in get_tree().get_nodes_in_group("ships"):
			if s.hull_dist(q) < 0.5 and s.hull_dist(global_position) >= s.hull_dist(q):
				return true
	return false


func can_paint() -> bool:
	return false


func set_paint(_i: int) -> void:
	pass


## Lofted hulls from tools/make_boats.py, finished like the cars (clear coat, live reflections).
func _body(file: String) -> void:
	var m: Node3D = load("res://assets/world/cars/%s.glb" % file).instantiate()
	_model.add_child(m)
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for si in mi.mesh.get_surface_count():
			mi.set_surface_override_material(si, CarScript.showroom(mi.mesh.surface_get_material(si)))
		mi.layers |= 1 << 11   # gfx.gd: takes the live reflections


func _physics_process(delta: float) -> void:
	_t += delta
	_crash_cd -= delta
	var thr := 0.0
	var steer := 0.0
	boosting = false
	if active and controls:
		var m: Vector2 = controls.move
		thr = -m.y
		steer = m.x
		if Input.is_physical_key_pressed(KEY_W): thr = 1.0
		if Input.is_physical_key_pressed(KEY_S): thr = -1.0
		if Input.is_physical_key_pressed(KEY_A): steer = -1.0
		if Input.is_physical_key_pressed(KEY_D): steer = 1.0
		boosting = (controls.held.has("nitro") or Input.is_physical_key_pressed(KEY_SHIFT)) and nitro > 0.05 and thr > 0.0
	nitro = clampf(nitro + delta * (-0.25 if boosting else 0.08), 0.0, 1.0)
	var top: float = spec["speed"] * (1.4 if boosting else 1.0)
	if thr < 0.0:
		top = spec["speed"] * 0.35
	speed = move_toward(speed, thr * top, (1.8 if kind == "cruise" else 12.0 if absf(thr) > 0.1 else 5.0) * delta)   # water drag when coasting
	_steer = move_toward(_steer, steer, delta * 3.0)
	rotation.y -= _steer * spec["turn"] * delta * clampf(absf(speed) / 6.0, 0.25, 1.0) * signf(speed if absf(speed) > 0.5 else 1.0)
	var next: Vector3 = global_position - global_transform.basis.z * speed * delta
	if coast and speed != 0.0 and _blocked(next):   # shore, pier or ship: bump and stop
		if absf(speed) > 6.0 and _crash_cd <= 0.0:
			crashed.emit(absf(speed), next)
			_crash_cd = 0.6
		speed = -speed * 0.25
	else:
		global_position = next
	if kind == "cruise":   # too big for the waves: people walk on her
		global_position.y = coast.WATER_Y
		_solids.collision_layer = 0 if active else 1   # the chase camera would hang on her decks
		_mist.emitting = absf(speed) > 3.0
		return
	var water: float = coast.water_y(global_position.x, global_position.z) if coast else -0.35
	global_position.y = water + 0.05 + sin(_t * 1.8) * 0.06
	# look: bow lifts with speed, leans into turns, rocks on the waves; spray when fast
	var k: float = absf(speed) / spec["speed"]
	_model.rotation.x = lerpf(_model.rotation.x, 0.12 * k + sin(_t * 1.3) * 0.03, minf(1.0, delta * 3.0))
	_model.rotation.z = lerpf(_model.rotation.z, -0.35 * _steer * k, minf(1.0, delta * 4.0))
	_spray.emitting = k > 0.25
	_mist.emitting = k > 0.35
	if coast and (k > 0.03 or active):   # hull pressed into the water, bow wave and churned wake
		var z: Vector3 = global_transform.basis.z
		var hw: float = spec["wid"] * 0.5
		coast.ripples.push(global_position, hw * 1.1, -0.006 - 0.03 * k)
		if k > 0.08:
			coast.ripples.push(global_position - z * spec["len"] * 0.42, hw * 0.9, 0.05 * k)
			coast.ripples.push(global_position + z * spec["len"] * 0.5, hw * 0.7, (0.12 if fmod(_t, 0.16) < 0.08 else -0.09) * k)


## Back to its mooring at the pier (freeroam calls this when Sheru steps off).
func moor() -> void:
	global_transform = home
	speed = 0.0
	_steer = 0.0
	reset_physics_interpolation()
