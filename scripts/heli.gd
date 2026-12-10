extends CharacterBody3D
## SHERU ONE: the family helicopter on the Singh Mansion roof helipad.
## To freeroam it is just another car (same fields: kind, spec, active, speed, nitro, controls…), so enter/exit,
## HUD, map and camera need no special path. Joystick / WASD = fly + turn, UP (nitro button, Space) = climb,
## DOWN (drift button, Shift) = descend. Nose faces -Z like the cars.

signal crashed(strength: float, at: Vector3)
signal drift_score(metres: float)   # unused, cars have it

const WHITE := Color(0.96, 0.95, 0.92)
const GOLD := Color(1.0, 0.78, 0.28)
const GLASS := Color(0.04, 0.05, 0.08)
const DARK := Color(0.12, 0.12, 0.14)
const CLIMB := 10.0      # m/s up/down
const CEILING := 300.0
const SEA_MIN := 3.0     # hover floor over the sea (no landing in the water)

var kind := "heli"
var spec := {"name": "SHERU ONE", "speed": 62.0, "len": 11.0, "wid": 3.0, "turn": 1.3}
var active := false
var ai := false
var chase = null
var controls
var coast              # freeroam's CoastScript (on_land), set by freeroam
var speed := 0.0
var nitro := 0.0       # HUD gauge = rotor power 0..1
var boosting := false
var drifting := false
var home: Transform3D
var rpm := 0.0
var _model: Node3D
var _rotor: Node3D
var _disc: MeshInstance3D
var _tail: Node3D
var _crash_cd := 0.0
var _steer := 0.0


func _ready() -> void:
	home = global_transform
	floor_max_angle = deg_to_rad(30)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.8, 2.4, 9.0)
	col.shape = shape
	col.position = Vector3(0, 1.25, 1.6)
	add_child(col)
	_build_model()


func can_paint() -> bool:
	return false


func set_paint(_i: int) -> void:
	pass


func _build_model() -> void:
	_model = Node3D.new()
	add_child(_model)
	var gloss := StandardMaterial3D.new()   # pearl-white lacquer, like Sheru's suit
	gloss.albedo_color = WHITE
	gloss.roughness = 0.15
	gloss.clearcoat_enabled = true
	gloss.clearcoat = 1.0
	gloss.clearcoat_roughness = 0.05
	var body := Beast.part(_model, _sphere(1.5), WHITE, Vector3(0, 1.6, -0.4), Vector3(1, 0.95, 1.9))
	body.material_override = gloss
	Beast.part(_model, _sphere(1.5), GOLD, Vector3(0, 1.35, -0.4), Vector3(1.02, 0.07, 1.92), Vector3.ZERO, 0.3, 0.5)
	Beast.part(_model, _sphere(1.5), GLASS, Vector3(0, 1.95, -1.75), Vector3(0.86, 0.66, 1.0), Vector3.ZERO, 0.05, 0.6)
	# tail boom (tapers to +Z), fin, stabiliser
	var boom := CylinderMesh.new()
	boom.top_radius = 0.2
	boom.bottom_radius = 0.48
	boom.height = 5.6
	var b := Beast.part(_model, boom, WHITE, Vector3(0, 1.9, 3.6), Vector3.ONE, Vector3(PI / 2, 0, 0))
	b.material_override = gloss
	Beast.part(_model, Beast.box(Vector3(0.12, 1.7, 1.0)), GOLD, Vector3(0, 2.6, 6.25), Vector3.ONE, Vector3(-0.35, 0, 0), 0.3, 0.5)
	Beast.part(_model, Beast.box(Vector3(1.9, 0.08, 0.5)), WHITE, Vector3(0, 1.95, 5.6))
	for sx in [-1.0, 1.0]:   # name on both sides of the boom
		var l := Label3D.new()
		l.text = "SHERU ONE"
		l.font_size = 72
		l.outline_size = 0
		l.modulate = GOLD
		l.position = Vector3(sx * 0.42, 1.95, 3.2)
		l.rotation.y = sx * PI / 2
		_model.add_child(l)
	# skids + struts
	var skid := CylinderMesh.new()
	skid.top_radius = 0.08
	skid.bottom_radius = 0.08
	skid.height = 4.4
	for sx in [-1.1, 1.1]:
		Beast.part(_model, skid, GOLD, Vector3(sx, 0.08, -0.3), Vector3.ONE, Vector3(PI / 2, 0, 0), 0.25, 0.8)
		for sz in [-1.4, 0.9]:
			Beast.part(_model, Beast.box(Vector3(0.1, 0.9, 0.1)), DARK, Vector3(sx * 0.85, 0.5, sz), Vector3.ONE, Vector3(0, 0, sx * 0.35))
	# mast, hub, rotor (+ blur disc when spinning fast)
	var mast := CylinderMesh.new()
	mast.top_radius = 0.14
	mast.bottom_radius = 0.2
	mast.height = 0.7
	Beast.part(_model, mast, DARK, Vector3(0, 3.1, -0.4))
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, 3.45, -0.4)
	_model.add_child(_rotor)
	Beast.part(_rotor, _sphere(0.32), GOLD, Vector3.ZERO, Vector3(1, 0.6, 1), Vector3.ZERO, 0.25, 0.8)
	for k in 4:
		var arm := Node3D.new()
		arm.rotation.y = k * PI / 2
		_rotor.add_child(arm)
		Beast.part(arm, Beast.box(Vector3(0.36, 0.05, 5.3)), DARK, Vector3(0, 0, 2.75))
		Beast.part(arm, Beast.box(Vector3(0.37, 0.06, 0.5)), GOLD, Vector3(0, 0, 5.2), Vector3.ONE, Vector3.ZERO, 0.3, 0.5)
	_disc = MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 5.5
	dm.bottom_radius = 5.5
	dm.height = 0.02
	_disc.mesh = dm
	var discm := StandardMaterial3D.new()
	discm.albedo_color = Color(0.2, 0.2, 0.22, 0.0)
	discm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	discm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_disc.material_override = discm
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rotor.add_child(_disc)
	_tail = Node3D.new()
	_tail.position = Vector3(0.22, 2.75, 6.4)
	_model.add_child(_tail)
	for k in 2:
		Beast.part(_tail, Beast.box(Vector3(0.04, 1.5, 0.16)), DARK, Vector3.ZERO, Vector3.ONE, Vector3(k * PI / 2, 0, 0))


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s


func _physics_process(delta: float) -> void:
	var thr := 0.0
	var steer := 0.0
	var lift := 0.0
	_crash_cd -= delta
	if active and controls:
		var m: Vector2 = controls.move
		thr = -m.y
		steer = m.x
		if Input.is_physical_key_pressed(KEY_W): thr = 1.0
		if Input.is_physical_key_pressed(KEY_S): thr = -1.0
		if Input.is_physical_key_pressed(KEY_A): steer = -1.0
		if Input.is_physical_key_pressed(KEY_D): steer = 1.0
		if controls.held.has("nitro") or Input.is_physical_key_pressed(KEY_SPACE): lift += 1.0
		if controls.held.has("drift") or Input.is_physical_key_pressed(KEY_SHIFT): lift -= 1.0
	rpm = move_toward(rpm, 1.0 if active else 0.0, delta * (0.6 if active else 0.2))   # spool up ~1.5 s
	nitro = rpm
	_steer = move_toward(_steer, steer, delta * 4.0)
	var grounded := is_on_floor()
	if rpm > 0.85:
		var want := lift * CLIMB
		if global_position.y > CEILING:
			want = minf(want, 0.0)
		if coast and want < 0.0 and global_position.y < SEA_MIN + 0.5 and not coast.on_land(global_position):
			want = 0.0   # over water: hover, don't sink
		velocity.y = move_toward(velocity.y, want, 16.0 * delta)
		if grounded and lift <= 0.0:   # on the pad: no taxiing
			speed = move_toward(speed, 0.0, 30.0 * delta)
			velocity.y = minf(velocity.y, 0.0)
		else:
			var top: float = spec["speed"] if thr >= 0.0 else spec["speed"] * 0.3
			speed = move_toward(speed, thr * top, (14.0 if absf(thr) > 0.1 else 8.0) * delta)
			rotation.y -= _steer * spec["turn"] * delta
	else:   # unpowered: settle (slow autorotation if it ever ends up in the air)
		speed = move_toward(speed, 0.0, 10.0 * delta)
		velocity.y = 0.0 if grounded else maxf(velocity.y - 12.0 * delta, -6.0)
	var fwd := -global_transform.basis.z
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	move_and_slide()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if absf(c.get_normal().y) < 0.5 and absf(speed) > 8.0 and _crash_cd <= 0.0:   # wall / tower: bounce off
			crashed.emit(absf(speed), c.get_position())
			_crash_cd = 0.5
			speed = -speed * 0.3
	# look: nose dips with speed, banks into turns, rotors spin
	var k: float = speed / spec["speed"]
	_model.rotation.x = lerpf(_model.rotation.x, -0.2 * k, minf(1.0, delta * 3.0))
	_model.rotation.z = lerpf(_model.rotation.z, -0.3 * _steer * clampf(absf(k) * 2.0, 0.0, 1.0), minf(1.0, delta * 3.0))
	_rotor.rotate_y(rpm * 28.0 * delta)
	_tail.rotate_x(rpm * 40.0 * delta)
	(_disc.material_override as StandardMaterial3D).albedo_color.a = clampf((rpm - 0.4) * 0.35, 0.0, 0.2)
	if global_position.y < -20:
		global_transform = home
		speed = 0.0
		velocity = Vector3.ZERO
		reset_physics_interpolation()
