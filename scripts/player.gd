extends CharacterBody3D
## Sheru — on-foot controller.

const WALK := 4.5
const RUN := 9.0
const JUMP := 7.0
const GRAVITY := 20.0

signal punched(hit_pos: Vector3, fwd: Vector3)   # street.gd: gangs / cops in reach get hit

var controls
var rig
var model: Node3D
var _phase := 0.0
var _want_jump := false
var stamina := 1.0
var _winded := false
var health := 1.0
var run_mult := 1.0   # stores.gd food boost
var _punch_t := 0.0
var _punch_side := 1
var emote := ""   # looping clip that overrides walk/idle (dance with Zara)


var anim: AnimationPlayer   # GLB model clips (null for the box fallback)


func _ready() -> void:
	var col := CollisionShape3D.new()
	col.name = "Collision"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 2.3
	col.shape = cap
	col.position.y = 1.15
	add_child(col)
	model = Beast.glb("lion")
	if model:
		anim = Beast.anim(model)
	else:
		model = Beast.build("lion", Color(0.82, 0.58, 0.28), Color(0.08, 0.08, 0.1), Color(0.85, 0.1, 0.1))
	add_child(model)


## Swap the character (story: play as Vikrant). kind = Beast.GLB_KINDS key.
func set_model(kind: String) -> void:
	var yaw := model.rotation.y
	model.queue_free()
	model = Beast.glb(kind)
	anim = Beast.anim(model)
	add_child(model)
	model.rotation.y = yaw


func jump() -> void:
	_want_jump = true


func punch() -> void:
	if _punch_t > 0.0:
		return
	_punch_t = 0.35
	_punch_side = -_punch_side
	# Hit props in front after the swing lands
	get_tree().create_timer(0.1).timeout.connect(func():
		var fwd := Vector3(-sin(model.rotation.y), 0, -cos(model.rotation.y))
		var hit_pos := global_position + fwd * 1.3 + Vector3.UP * 1.2
		punched.emit(hit_pos, fwd)
		for p in get_tree().get_nodes_in_group("props"):
			var rb := p as RigidBody3D
			if rb.global_position.distance_to(hit_pos) < 1.8:
				rb.apply_central_impulse((fwd * 9.0 + Vector3.UP * 3.0) * rb.mass)
		if rig:
			rig.shake = maxf(rig.shake, 0.08)
	)


func set_active(on: bool) -> void:
	visible = on
	set_physics_process(on)
	($Collision as CollisionShape3D).disabled = not on
	velocity = Vector3.ZERO


func _key_vector() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W): v.y -= 1
	if Input.is_physical_key_pressed(KEY_S): v.y += 1
	if Input.is_physical_key_pressed(KEY_A): v.x -= 1
	if Input.is_physical_key_pressed(KEY_D): v.x += 1
	return v.limit_length(1.0)


func _physics_process(delta: float) -> void:
	var inp: Vector2 = controls.move if controls else Vector2.ZERO
	var k := _key_vector()
	if k != Vector2.ZERO:
		inp = k * (1.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 0.6)
	if Input.is_physical_key_pressed(KEY_SPACE):
		_want_jump = true

	var dir: Vector3 = rig.right_flat() * inp.x + rig.forward_flat() * -inp.y
	var mag := inp.length()
	var want_sprint: bool = (controls and controls.sprint_on) or Input.is_physical_key_pressed(KEY_SHIFT)
	if stamina <= 0.02:   # out of breath: walk until 35 % is back (without this, run/walk flipped every frame = stop-start)
		_winded = true
	elif stamina > 0.35:
		_winded = false
	var sprinting := want_sprint and mag > 0.3 and not _winded
	if sprinting:
		stamina = maxf(0.0, stamina - delta * 0.18)
	else:
		stamina = minf(1.0, stamina + delta * 0.12)
	var spd := RUN * run_mult if sprinting else WALK
	var target_v := dir.normalized() * spd * minf(1.0, mag * 1.3) if mag > 0.1 else Vector3.ZERO

	var accel := 30.0 if is_on_floor() else 8.0
	velocity.x = move_toward(velocity.x, target_v.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_v.z, accel * delta)

	if is_on_floor():
		if _want_jump:
			velocity.y = JUMP
	else:
		velocity.y -= GRAVITY * delta
	_want_jump = false

	move_and_slide()

	# Push props
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var body := c.get_collider()
		if body is RigidBody3D:
			(body as RigidBody3D).apply_central_impulse(-c.get_normal() * 2.0)

	# Face movement direction + walk anim
	var flat := Vector2(velocity.x, velocity.z)
	if flat.length() > 0.3:
		var ang := atan2(-velocity.x, -velocity.z)
		model.rotation.y = lerp_angle(model.rotation.y, ang, delta * 12.0)
	var speed_ratio := flat.length() / RUN
	_phase += delta * (4.0 + flat.length() * 1.2)
	if anim:
		_punch_t = maxf(0.0, _punch_t - delta)
		# Mixamo street clips (walk / run / casual idle) when the GLB has them, else fight stand-ins.
		var c := "stand"
		var ref := 1.0   # clip's natural ground speed (m/s), for foot-sync
		if emote != "" and flat.length() < 0.3:
			c = emote
		elif _punch_t > 0.0:
			c = "punch1" if _punch_side > 0 else "punch2"
		elif flat.length() > WALK + 0.5 and anim.has_animation("run"):
			c = "run"
			ref = 6.5
		elif flat.length() > 0.3:
			c = "walk" if anim.has_animation("walk") else "walk_fwd"
			ref = 1.6 if c == "walk" else 2.2
		elif anim.has_animation("idle_casual"):
			c = "idle_casual"
		if anim.current_animation != c:
			anim.play(c, 0.15)
		if c == "walk" or c == "walk_fwd" or c == "run":
			anim.speed_scale = clampf(flat.length() / ref, 0.7, 2.6)
		else:
			anim.speed_scale = 2.0 if _punch_t > 0.0 else 1.0
	else:
		Beast.animate_walk(model, _phase, clampf(speed_ratio * 1.6, 0.0, 1.0) if is_on_floor() else 0.3)
	if _punch_t > 0.0 and not anim:
		_punch_t -= delta
		var arm: Node3D = model.get_node("ArmR" if _punch_side > 0 else "ArmL")
		var swing := sin(clampf(1.0 - _punch_t / 0.35, 0.0, 1.0) * PI)
		arm.rotation.x = 1.7 * swing

	# Respawn if fell off world
	if global_position.y < -20:
		global_position = Vector3(0, 2, 22)
		reset_physics_interpolation()
		velocity = Vector3.ZERO
