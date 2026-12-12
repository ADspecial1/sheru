extends CharacterBody3D
## Water rides at SHERU PIER: "jetski" (TOOFANI JET SKI) and "boat" (SHAHI SPEEDBOAT).
## Duck-typed like the cars/heli (kind, spec, active, speed, nitro, controls…) so freeroam's enter/exit, HUD and camera
## just work. No physics on water: it slides along the surface and stops at any island/bridge (coast.on_land).
## Exiting hands it back to the pier (home), like a valet.

signal crashed(strength: float, at: Vector3)
signal drift_score(metres: float)   # unused, cars have it

const SPECS := {
	"jetski": {"name": "TOOFANI JET SKI", "speed": 30.0, "len": 3.2, "wid": 1.2, "turn": 2.6, "sound": "engine_rattle"},
	"boat": {"name": "SHAHI SPEEDBOAT", "speed": 26.0, "len": 7.5, "wid": 2.6, "turn": 1.6, "sound": "engine_v8"},
}
const GOLD := Color(1.0, 0.78, 0.28)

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
var _steer := 0.0
var _t := 0.0
var _crash_cd := 0.0


func _ready() -> void:
	spec = SPECS[kind]
	home = global_transform
	_model = Node3D.new()
	add_child(_model)
	if kind == "jetski":
		_jetski()
	else:
		_speedboat()
	_spray = CPUParticles3D.new()   # white wake behind the hull
	_spray.amount = 40
	_spray.lifetime = 0.8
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
	sm.radius = 0.25
	sm.height = 0.5
	sm.radial_segments = 6
	sm.rings = 3
	_spray.mesh = sm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(1, 1, 1, 0.7)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spray.material_override = mm
	add_child(_spray)


func can_paint() -> bool:
	return false


func set_paint(_i: int) -> void:
	pass


func _hull(size: Vector3, col: Color, at: Vector3) -> void:
	var p := PrismMesh.new()   # V hull: prism upside down
	p.size = size
	Beast.part(_model, p, col, at, Vector3.ONE, Vector3(PI, 0, 0), 0.2, 0.3)


func _jetski() -> void:
	_hull(Vector3(1.1, 0.6, 3.0), Color(0.95, 0.95, 0.97), Vector3(0, 0.15, 0))
	Beast.part(_model, Beast.box(Vector3(1.0, 0.3, 2.6)), Color(0.85, 0.1, 0.12), Vector3(0, 0.55, 0.1), Vector3.ONE, Vector3.ZERO, 0.25, 0.3)
	Beast.part(_model, Beast.box(Vector3(0.5, 0.25, 1.2)), Color(0.08, 0.08, 0.1), Vector3(0, 0.8, 0.5))        # seat
	Beast.part(_model, Beast.box(Vector3(0.6, 0.45, 0.4)), Color(0.85, 0.1, 0.12), Vector3(0, 0.85, -0.55), Vector3.ONE, Vector3(-0.4, 0, 0))   # steering column
	Beast.part(_model, Beast.box(Vector3(1.0, 0.07, 0.07)), GOLD, Vector3(0, 1.1, -0.6), Vector3.ONE, Vector3.ZERO, 0.3, 0.8)                  # handlebar
	Beast.part(_model, Beast.box(Vector3(1.02, 0.06, 2.0)), GOLD, Vector3(0, 0.42, 0.1), Vector3.ONE, Vector3.ZERO, 0.3, 0.7)                  # gold stripe


func _speedboat() -> void:
	_hull(Vector3(2.5, 1.2, 7.4), Color(0.96, 0.95, 0.92), Vector3(0, 0.3, 0))
	Beast.part(_model, Beast.box(Vector3(2.4, 0.35, 6.6)), Color(0.06, 0.1, 0.22), Vector3(0, 0.95, 0.3), Vector3.ONE, Vector3.ZERO, 0.2, 0.4)
	Beast.part(_model, Beast.box(Vector3(2.45, 0.08, 6.7)), GOLD, Vector3(0, 1.15, 0.3), Vector3.ONE, Vector3.ZERO, 0.3, 0.7)
	Beast.part(_model, Beast.box(Vector3(2.0, 0.7, 0.08)), Color(0.15, 0.2, 0.3, 0.6), Vector3(0, 1.5, -0.8), Vector3.ONE, Vector3(-0.5, 0, 0), 0.05, 0.6)   # windscreen
	Beast.part(_model, Beast.box(Vector3(1.8, 0.45, 1.2)), Color(0.92, 0.9, 0.85), Vector3(0, 1.35, 1.6))        # seats
	Beast.part(_model, Beast.box(Vector3(0.6, 0.9, 0.6)), Color(0.1, 0.1, 0.12), Vector3(0, 1.0, 3.7))           # outboard
	var l := Label3D.new()
	l.text = "SHAHI"
	l.font_size = 64
	l.modulate = GOLD
	l.position = Vector3(1.27, 0.75, -1.2)
	l.rotation.y = PI / 2
	_model.add_child(l)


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
	speed = move_toward(speed, thr * top, (12.0 if absf(thr) > 0.1 else 5.0) * delta)   # water drag when coasting
	_steer = move_toward(_steer, steer, delta * 3.0)
	rotation.y -= _steer * spec["turn"] * delta * clampf(absf(speed) / 6.0, 0.25, 1.0) * signf(speed if absf(speed) > 0.5 else 1.0)
	var next: Vector3 = global_position - global_transform.basis.z * speed * delta
	if coast and coast.on_land(next):   # shore or bridge: bump and stop
		if absf(speed) > 6.0 and _crash_cd <= 0.0:
			crashed.emit(absf(speed), next)
			_crash_cd = 0.6
		speed = -speed * 0.25
	else:
		global_position = next
	var water: float = coast.WATER_Y if coast else -0.35
	global_position.y = water + 0.05 + sin(_t * 1.8) * 0.06
	# look: bow lifts with speed, leans into turns, rocks on the waves; spray when fast
	var k: float = absf(speed) / spec["speed"]
	_model.rotation.x = lerpf(_model.rotation.x, 0.12 * k + sin(_t * 1.3) * 0.03, minf(1.0, delta * 3.0))
	_model.rotation.z = lerpf(_model.rotation.z, -0.35 * _steer * k, minf(1.0, delta * 4.0))
	_spray.emitting = k > 0.25


## Back to its mooring at the pier (freeroam calls this when Sheru steps off).
func moor() -> void:
	global_transform = home
	speed = 0.0
	_steer = 0.0
	reset_physics_interpolation()
