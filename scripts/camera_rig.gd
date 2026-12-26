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
var swim := false      # player.gd: he floats low, the camera stays over the water
var _lift := 0.0
var aim := false       # guns.gd: over his right shoulder
var scope := false     # sniper: through the glass
var _k := 0.0          # 0 = normal, 1 = aiming
var wide := 0.0        # degrees added at speed (freeroam.gd). Only this script writes cam.fov: with three writers the picture pulsed

var arm: SpringArm3D
var cam: Camera3D


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame in _process, not per tick
	arm =SpringArm3D.new()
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
		var fine := cam.fov / 70.0 if _k > 0.0 else 1.0   # zoomed in = finer thumbs
		yaw -= ld.x * 0.006 * fine
		pitch = clampf(pitch - ld.y * 0.004 * fine, -1.2, 0.6 if aim else 0.25)
	if target:
		var tt := target.get_global_transform_interpolated()   # where it's DRAWN this frame, not the last physics tick
		_lift = lerpf(_lift, 1.3 if swim else 0.0, minf(1.0, delta * 4.0))
		var goal := tt.origin + Vector3(0, height + _lift, 0)
		global_position = goal   # no lerp: the interpolated target is already smooth, and lerp(delta*k) wobbles with uneven frame times
		if follow_heading and not dragging:
			yaw = lerp_angle(yaw, tt.basis.get_euler().y, delta * 2.5)
	rotation = Vector3(pitch, yaw, 0)
	_k = move_toward(_k, 1.0 if aim else 0.0, delta * 6.0)
	var open := 70.0 + wide
	if not aim and absf(cam.fov - open) < 0.5:
		cam.fov = open
	else:
		cam.fov = lerpf(cam.fov, 14.0 if scope else (52.0 if aim else open), minf(1.0, delta * 14.0))
	if _k > 0.0:
		var side := right_flat() * 0.95 * _k + Vector3.UP * (0.5 if scope else 0.28) * _k
		var q := PhysicsRayQueryParameters3D.create(global_position, global_position + side * 1.4, 1, [target.get_rid()] if target is CollisionObject3D else [])
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		global_position += side if h.is_empty() else side.limit_length(maxf(0.0, global_position.distance_to(h["position"]) - 0.3))
	arm.spring_length = lerpf(arm.spring_length, dist, delta * 3.0) if not aim else lerpf(arm.spring_length, 0.0 if scope else 2.3, minf(1.0, delta * 10.0))
	if shake > 0.0:
		cam.h_offset = randf_range(-1, 1) * shake
		cam.v_offset = randf_range(-1, 1) * shake
		shake = maxf(0.0, shake - delta * 1.5)
	else:
		cam.h_offset = 0
		cam.v_offset = 0
	_fade_near()


## Characters (Beast.glb models, group "chars") the camera sits inside fade out instead of filling the
## screen with a giant blurred face. transparency, not visible: other code hides/shows models itself.
var _faded := {}   # model -> [GeometryInstance3D]


func _fade_near() -> void:
	if not cam.current:
		return
	var cp := cam.global_position
	for m in get_tree().get_nodes_in_group("chars"):
		var o: Vector3 = (m as Node3D).global_position
		var d := 99.0
		if cp.y > o.y - 0.5 and cp.y < o.y + 2.8:   # level with the body: distance to its vertical axis
			d = Vector2(cp.x - o.x, cp.z - o.z).length()
		var a := clampf((1.2 - d) / 0.6, 0.0, 0.9)   # starts at 1.2 m, nearly gone at 0.6 m
		if a <= 0.0 and not _faded.has(m):
			continue
		if not _faded.has(m):
			_faded[m] = m.find_children("*", "GeometryInstance3D", true, false)
		for gi in _faded[m]:
			if is_instance_valid(gi):
				(gi as GeometryInstance3D).transparency = a
		if a <= 0.0:
			_faded.erase(m)
	for m in _faded.keys():   # freed while faded
		if not is_instance_valid(m):
			_faded.erase(m)


func forward_flat() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func right_flat() -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))
