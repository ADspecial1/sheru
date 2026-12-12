extends Node3D
## Third-person orbit camera. Follows `target`; drag on right side of screen rotates.

var target: Node3D
var controls
var yaw := 0.0
var pitch := -0.3
var dist := 6.0
var height := 1.7
var follow_heading := false   # auto-swing behind vehicle
var shake := 0.0

var arm: SpringArm3D
var cam: Camera3D


func _ready() -> void:
	top_level = true
	arm = SpringArm3D.new()
	arm.spring_length = dist
	arm.margin = 0.3
	add_child(arm)
	cam = Camera3D.new()
	cam.fov = 70
	cam.far = 700
	cam.near = 0.25   # default 0.05 wasted depth precision: thin ground layers flickered in the distance
	arm.add_child(cam)
	cam.current = true


func exclude(body: CollisionObject3D) -> void:
	arm.add_excluded_object(body.get_rid())


func _process(delta: float) -> void:
	var dragging := false
	if controls:
		var ld: Vector2 = controls.look_delta
		controls.look_delta = Vector2.ZERO
		if ld != Vector2.ZERO:
			dragging = true
		yaw -= ld.x * 0.006
		pitch = clampf(pitch - ld.y * 0.004, -1.2, 0.25)
	if target:
		var goal := target.global_position + Vector3(0, height, 0)
		global_position = global_position.lerp(goal, minf(1.0, delta * 12.0))
		if follow_heading and not dragging:
			yaw = lerp_angle(yaw, target.global_rotation.y, delta * 2.5)
	rotation = Vector3(pitch, yaw, 0)
	arm.spring_length = lerpf(arm.spring_length, dist, delta * 3.0)
	if shake > 0.0:
		cam.h_offset = randf_range(-1, 1) * shake
		cam.v_offset = randf_range(-1, 1) * shake
		shake = maxf(0.0, shake - delta * 1.5)
	else:
		cam.h_offset = 0
		cam.v_offset = 0


func forward_flat() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func right_flat() -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))
