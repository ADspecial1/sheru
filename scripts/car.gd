extends CharacterBody3D
## Arcade car. Joystick up/down = gas/reverse, left/right = steer.

const MAX_SPEED := 32.0
const MAX_REVERSE := 10.0
const ACCEL := 16.0
const BRAKE := 30.0
const TURN := 2.1
const GRAVITY := 25.0

var active := false
var controls
var speed := 0.0
var wheels: Array[Node3D] = []


func _ready() -> void:
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.1, 1.1, 4.4)
	col.shape = shape
	col.position.y = 0.85
	add_child(col)
	_build_mesh()


func _build_mesh() -> void:
	var body_col := Color(0.75, 0.05, 0.05)
	Beast.part(self, Beast.box(Vector3(2.1, 0.7, 4.4)), body_col, Vector3(0, 0.75, 0), Vector3.ONE, Vector3.ZERO, 0.25, 0.6)
	Beast.part(self, Beast.box(Vector3(1.8, 0.6, 2.2)), Color(0.05, 0.05, 0.08), Vector3(0, 1.4, 0.25), Vector3.ONE, Vector3.ZERO, 0.05, 0.3)
	# Gold stripe
	Beast.part(self, Beast.box(Vector3(2.12, 0.08, 4.42)), Color(1, 0.78, 0.25), Vector3(0, 0.9, 0), Vector3.ONE, Vector3.ZERO, 0.2, 1.0)
	# Headlights / tail lights
	for side in [-1, 1]:
		Beast.part(self, Beast.box(Vector3(0.4, 0.15, 0.05)), Color(1, 1, 0.85), Vector3(0.7 * side, 0.85, -2.21))
		Beast.part(self, Beast.box(Vector3(0.4, 0.15, 0.05)), Color(1, 0.1, 0.1), Vector3(0.7 * side, 0.85, 2.21))
	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.42
	wheel_mesh.bottom_radius = 0.42
	wheel_mesh.height = 0.3
	wheel_mesh.radial_segments = 14
	for x in [-1.05, 1.05]:
		for z in [-1.4, 1.4]:
			var w := Node3D.new()
			w.position = Vector3(x, 0.42, z)
			add_child(w)
			Beast.part(w, wheel_mesh, Color(0.08, 0.08, 0.08), Vector3.ZERO, Vector3.ONE, Vector3(0, 0, PI / 2))
			wheels.append(w)


func _physics_process(delta: float) -> void:
	var thr := 0.0
	var steer := 0.0
	if active and controls:
		var m: Vector2 = controls.move
		thr = -m.y
		steer = m.x
		if Input.is_physical_key_pressed(KEY_W): thr = 1.0
		if Input.is_physical_key_pressed(KEY_S): thr = -1.0
		if Input.is_physical_key_pressed(KEY_A): steer = -1.0
		if Input.is_physical_key_pressed(KEY_D): steer = 1.0

	if absf(thr) > 0.1:
		var opposing := signf(thr) != signf(speed) and absf(speed) > 0.5
		speed += thr * (BRAKE if opposing else ACCEL) * delta
	else:
		speed = move_toward(speed, 0.0, 7.0 * delta)
	speed = clampf(speed, -MAX_REVERSE, MAX_SPEED)

	if absf(speed) > 0.5:
		rotation.y -= steer * TURN * delta * clampf(speed / 8.0, -1.0, 1.0)

	var fwd := -global_transform.basis.z
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	move_and_slide()

	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var body := c.get_collider()
		if body is RigidBody3D:
			var rb := body as RigidBody3D
			rb.apply_central_impulse(fwd * absf(speed) * rb.mass * 0.35 + Vector3.UP * absf(speed) * rb.mass * 0.15)
		elif absf(c.get_normal().y) < 0.5:
			speed *= 0.6  # hit wall

	# Wheel spin + front wheel steer visual
	for i in wheels.size():
		var w := wheels[i]
		w.rotation.x -= speed * delta / 0.42
		if i == 0 or i == 2:
			w.rotation.y = -steer * 0.4

	if global_position.y < -20:
		global_position = Vector3(8, 2, 22)
		speed = 0
