extends CharacterBody3D
## Sheru — on-foot controller.

const WALK := 4.5
const RUN := 9.0
const JUMP := 7.6
const GRAVITY := 20.0
const WIND := 0.08       # crouch before the feet leave the ground (s)
const ROAR_FROM := 0.75  # the roar clip is 5.4 s: wind-up, arms wide, slam sit at 0.75-1.95 s, then he twists away
const ROAR_LEN := 0.85

signal punched(hit_pos: Vector3, fwd: Vector3)   # street.gd: gangs / cops in reach get hit

var controls
var rig
var model: Node3D
var _phase := 0.0
var _want_jump := false
var _wind := 0.0        # > 0: crouching for a jump
var _air := 0.0         # seconds off the ground
var _jumped := false
var _land_t := 0.0
var _roar_t := 0.0
var stamina := 1.0
var _winded := false
var health := 1.0
var run_mult := 1.0   # stores.gd food boost
var _punch_t := 0.0
var _punch_side := 1
var aim_yaw := NAN     # guns.gd: face this way instead of where he walks
var aiming := false
var fr            # freeroam: water, ground (null in the fights)
var swimming := false
var _swim_cd := 0.0    # just climbed out
var emote := ""   # looping clip that overrides walk/idle (dance with Zara)


var anim: AnimationPlayer   # GLB model clips (null for the box fallback)


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # moves in physics steps (screens default to OFF: game.gd _goto)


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


## DAHAAD: he plants his feet and roars with the whole body.
func roar() -> void:
	if anim and anim.has_animation("roar") and is_on_floor():
		_roar_t = ROAR_LEN
		_wind = 0.0
		anim.play("roar", 0.12)
		anim.seek(ROAR_FROM, true)
		anim.speed_scale = 1.45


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
	_wind = 0.0
	_roar_t = 0.0
	_land_t = 0.0
	_jumped = false
	if swimming:
		_swim_stop()


## In deep water: breaststroke, RUN swims faster, JUMP (or swimming against it) climbs a pier, a boat ramp or a bank.
var _stroke := 0.0


func _swim(delta: float, dir: Vector3, fast: bool) -> void:
	if not swimming:
		swimming = true
		emote = ""
		rig.swim = true
		fr.splash(global_position, clampf(-velocity.y / 9.0, 0.35, 1.4))
	var want := dir * (4.6 if fast else 2.8)
	velocity.x = move_toward(velocity.x, want.x, 9.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 9.0 * delta)
	velocity.y = lerpf(velocity.y, (fr.coast.water_y(global_position.x, global_position.z) - Beast.SWIM_DEPTH - global_position.y) * 4.0, minf(1.0, delta * 5.0))
	var up: bool = _want_jump
	_want_jump = false
	_wind = 0.0
	_air = 0.0
	move_and_slide()
	var sea: Rect2 = fr.coast.SeaScript.SEA   # the open ocean ends here
	global_position.x = clampf(global_position.x, sea.position.x, sea.end.x)
	global_position.z = clampf(global_position.z, sea.position.y, sea.end.y)
	var face := dir if dir != Vector3.ZERO else Vector3(-sin(model.rotation.y), 0, -cos(model.rotation.y))
	if (up or dir != Vector3.ZERO) and _climb(face):
		return
	if fr.footing(global_position, global_position.y) > fr.coast.WATER_Y - Beast.SWIM_DEPTH + 0.2:   # he can stand here
		_swim_stop()
		return
	if dir != Vector3.ZERO:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * 6.0))
	_stroke += delta * (9.0 if fast else 6.0)
	var go := Vector2(velocity.x, velocity.z).length()
	fr.coast.ripples.push(global_position, 0.5, -0.005 - 0.006 * go)
	if go > 0.8:   # arms, one after the other
		var side := Vector3(face.z, 0, -face.x) * (0.55 if sin(_stroke) > 0.0 else -0.55)
		fr.coast.ripples.push(global_position + face * 0.8 + side, 0.42, 0.032 * absf(sin(_stroke)))
	elif sin(_stroke * 0.5) > 0.9:
		fr.coast.ripples.push(global_position, 0.6, 0.012)
	if anim and anim.has_animation("swim"):
		var c := "swim" if Vector2(velocity.x, velocity.z).length() > 0.8 else "tread"
		if anim.current_animation != c:
			anim.play(c, 0.35)
		anim.speed_scale = 1.5 if fast and c == "swim" else 1.0


func _swim_stop() -> void:
	swimming = false
	rig.swim = false


## Something to stand on right in front, up to 2 m over the water: out he goes.
func _climb(face: Vector3) -> bool:
	var y: float = fr.footing(global_position + face * 1.1, fr.coast.WATER_Y + 1.6)
	if y < fr.coast.WATER_Y - 0.4 or fr.footing(global_position, fr.coast.WATER_Y + 1.6) > fr.coast.WATER_Y - 0.4:   # nothing there, or he is under it
		return false
	velocity = face * 2.0 + Vector3.UP * sqrt(2.0 * GRAVITY * (y - global_position.y + 0.5))
	_swim_cd = 1.2
	_jumped = true
	_swim_stop()
	fr.splash(global_position + Vector3.UP * Beast.SWIM_DEPTH, 0.5)
	return true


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

	_roar_t = maxf(0.0, _roar_t - delta)
	if _roar_t > 0.0:
		inp = Vector2.ZERO
		_want_jump = false
	var dir: Vector3 = rig.right_flat() * inp.x + rig.forward_flat() * -inp.y
	var mag := inp.length()
	var want_sprint: bool = (controls and controls.sprint_on) or Input.is_physical_key_pressed(KEY_SHIFT)
	if stamina <= 0.02:   # out of breath: walk until 35 % is back (without this, run/walk flipped every frame = stop-start)
		_winded = true
	elif stamina > 0.35:
		_winded = false
	var sprinting := want_sprint and mag > 0.3 and not _winded and not aiming
	if sprinting:
		stamina = maxf(0.0, stamina - delta * 0.05)
	else:
		stamina = minf(1.0, stamina + delta * 0.2)
	_swim_cd -= delta
	if fr and (swimming or (_swim_cd <= 0.0 and global_position.y < fr.coast.WATER_Y - Beast.SWIM_DEPTH and fr.coast.over_water(global_position))):
		_swim(delta, dir.normalized() * minf(1.0, mag * 1.3) if mag > 0.1 else Vector3.ZERO, sprinting)
		return
	var spd := RUN * run_mult if sprinting else (WALK * 0.7 if aiming else WALK)
	var target_v := dir.normalized() * spd * minf(1.0, mag * 1.3) if mag > 0.1 else Vector3.ZERO

	var accel := 30.0 if is_on_floor() else 8.0
	velocity.x = move_toward(velocity.x, target_v.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_v.z, accel * delta)

	if is_on_floor():
		if _air > 0.25:   # touchdown: knees take it
			_land_t = 0.24
			Audio.sfx("hit_light", -14.0, 0.1)
		_air = 0.0
		_jumped = false
		if _wind > 0.0:
			_wind -= delta
			if _wind <= 0.0:
				velocity.y = JUMP
				_jumped = true
				Audio.sfx("whoosh", -10.0, 0.1)
		elif _want_jump:
			_wind = WIND if Vector2(velocity.x, velocity.z).length() < 3.0 else 0.001   # a running jump takes off at once: the crouch carried him over roof edges
			_land_t = 0.0
	else:
		_air += delta
		_wind = 0.0
		velocity.y -= GRAVITY * (1.0 if velocity.y > 0.0 else 1.35) * delta   # hangs at the top, comes down heavy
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
	var back := false
	if not is_nan(aim_yaw):   # gun up: chest to the target, hips lean into the step, backwards steps play backwards
		var lean := 0.0
		if flat.length() > 0.3:
			lean = wrapf(atan2(-velocity.x, -velocity.z) - aim_yaw, -PI, PI)
			back = absf(lean) > 1.9
			lean = clampf(wrapf(lean + PI, -PI, PI) if back else lean, -0.6, 0.6)
		model.rotation.y = lerp_angle(model.rotation.y, aim_yaw + lean, minf(1.0, delta * 18.0))
	elif flat.length() > 0.3:
		var ang := atan2(-velocity.x, -velocity.z)
		model.rotation.y = lerp_angle(model.rotation.y, ang, delta * 12.0)
	var speed_ratio := flat.length() / RUN
	_phase += delta * (4.0 + flat.length() * 1.2)
	if anim:
		_punch_t = maxf(0.0, _punch_t - delta)
		_land_t = maxf(0.0, _land_t - delta)
		if _roar_t > 0.0:
			return
		# Mixamo street clips (walk / run / casual idle) when the GLB has them, else fight stand-ins.
		var c := "stand"
		var ref := 1.0   # clip's natural ground speed (m/s), for foot-sync
		if anim.has_animation("jump") and (_wind > 0.0 or _jumped or _air > 0.18):
			c = "jump"
		elif _land_t > 0.0 and flat.length() < WALK + 0.5 and anim.has_animation("land"):
			c = "land"
		elif emote != "" and flat.length() < 0.3:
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
			anim.play(c, 0.06 if c in ["jump", "land"] else 0.15)
			if c == "jump" and _wind <= 0.0 and not _jumped:   # stepped off an edge: no push-off
				anim.seek(0.5, true)
		if c == "walk" or c == "walk_fwd" or c == "run":
			anim.speed_scale = clampf(flat.length() / ref, 0.7, 2.6) * (-1.0 if back else 1.0)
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
