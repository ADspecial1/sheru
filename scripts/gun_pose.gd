extends SkeletonModifier3D
## Holds a gun with both paws, after the walk / idle clip has played: the gun goes where he aims, the arms follow (two-bone IK).
## guns.gd sets the fields; the gun itself hangs on the RightHand bone at hold().

## where the right fist sits, from the right shoulder: right, up, back (m)
const OFF := {"one": Vector3(-0.06, 0.08, -0.5), "two": Vector3(-0.02, 0.02, -0.34), "shoulder": Vector3(0.04, -0.02, -0.28), "heavy": Vector3(-0.06, -0.3, -0.28)}
## shooting stance: chest turned to the right so the left arm reaches the front grip (radians)
const TURN := {"one": 0.45, "two": 0.65, "shoulder": 0.65, "heavy": 0.7}
const PAW := Vector3(0.0, 0.1, 0.035)   # wrist -> middle of the fist, in the hand's own frame
const GRIP := Vector3(0.0, -0.045, 0.012)

var style := "one"
var want := 0.0                       # 1 = arms on the gun, 0 = the clip's own arms
var ready_pose := false               # two-handed gun carried low across the chest
var aim := Vector3.FORWARD            # world
var lean := 0.0                       # legs turned away from the aim (strafing), radians: the chest and face turn back
var recoil := 0.0
var reload := -1.0                    # 0..1 while reloading
var fore := Vector3.ZERO              # left hand + magazine, from the fist
var mag := Vector3.ZERO
var under := false                    # left paw under the fore-end (long guns), else round a grip
var weight := 0.0
var miss := Vector2.ZERO             # how far each paw (right, left) ended from its place, m (gun_check.gd)
var _dir := Vector3.FORWARD
var _turn := 0.3                      # share of TURN: a carried gun leaves the chest almost straight over the legs
var _lean := 0.0
var _bones := {}


## Gun in the hand's frame (hang the model here).
static func hold() -> Transform3D:
	return _right().affine_inverse()


## Right hand in the gun's frame: fingers forward, palm to the left, thumb up.
static func _right() -> Transform3D:
	var b := Basis(Vector3.UP, Vector3.FORWARD, Vector3.LEFT)
	return Transform3D(b, GRIP - b * PAW)


func _left(at: Vector3) -> Transform3D:
	var y := Vector3(0.75, 0.0, -0.66).normalized() if under else Vector3.FORWARD
	var z := Vector3.UP if under else Vector3.RIGHT
	var b := Basis(y.cross(z), y, z)
	return Transform3D(b, at - b * PAW)


func _process_modification_with_delta(delta: float) -> void:
	weight = move_toward(weight, want, delta * 7.0)
	_turn = move_toward(_turn, 0.3 if ready_pose else 1.0, delta * 6.0)
	_lean = move_toward(_lean, clampf(lean, -0.7, 0.7), delta * 8.0)
	recoil = move_toward(recoil, 0.0, delta * 7.0)
	var goal := aim.normalized()
	if ready_pose:
		goal = (Basis(Vector3.UP, 0.7) * Vector3(goal.x, 0, goal.z).normalized() + Vector3.DOWN * (0.2 if style == "heavy" else 0.55)).normalized()
	_dir = _dir.lerp(goal, minf(1.0, delta * 16.0)).normalized() if weight > 0.01 and _dir.dot(goal) > -0.9 else goal
	var sk := get_skeleton()
	if weight <= 0.001 or sk == null:
		return
	if _bones.is_empty():
		for i in sk.get_bone_count():
			_bones[sk.get_bone_name(i).get_slice("_", 1)] = i
	var up := (sk.global_transform.affine_inverse().basis * Vector3.UP).normalized()
	for q in [["Spine", -1.0], ["Spine1", -1.0], ["Spine2", -1.0], ["Neck", 1.5], ["Head", 1.5]]:   # the face stays on the target
		var i: int = _bones[q[0]]
		var par := sk.get_bone_global_pose(sk.get_bone_parent(i)).basis.orthonormalized()
		var now := sk.get_bone_global_pose(i).basis.orthonormalized()
		sk.set_bone_pose_rotation(i, (par.inverse() * Basis(up, (TURN[style] / 3.0 * q[1] * _turn - (_lean / 3.0 if q[1] < 0.0 else 0.0)) * weight) * now).orthonormalized().get_rotation_quaternion())
	var right := _dir.cross(Vector3.UP).normalized()
	var b := Basis(right, right.cross(_dir), -_dir)
	var pos: Vector3 = sk.global_transform * sk.get_bone_global_pose(_bones["RightArm"]).origin
	var off: Vector3 = OFF[style] + (Vector3(-0.1, 0.0 if style == "heavy" else -0.2, 0.06) if ready_pose else Vector3.ZERO)
	var dip := sin(clampf(reload, 0.0, 1.0) * PI)
	pos += b * (off + Vector3(0, -0.08 * dip, 0.07 * recoil))
	b = b.rotated(right, 0.13 * recoil + 0.2 * dip).rotated(_dir, -0.4 * dip)
	var gun := Transform3D(b, pos)
	miss.x = _solve(sk, "Right", gun * _right(), weight, right * 0.55 + Vector3.DOWN)
	var at := fore
	if reload >= 0.0:   # to the magazine, down to the belt, back with a new one, home
		var pts := [fore, mag, mag + Vector3(-0.12, -0.32, 0.1), mag + Vector3(-0.12, -0.32, 0.1), mag, fore]
		var k := clampf(reload, 0.0, 0.999) * 5.0
		at = pts[int(k)].lerp(pts[int(k) + 1], smoothstep(0.0, 1.0, fmod(k, 1.0)))
	miss.y = _solve(sk, "Left", gun * _left(at), weight, -right * 0.6 + Vector3.DOWN)


func _solve(sk: Skeleton3D, side: String, hand: Transform3D, w: float, pole: Vector3) -> float:
	var ia: int = _bones[side + "Arm"]
	var ib: int = _bones[side + "ForeArm"]
	var ih: int = _bones[side + "Hand"]
	var inv := sk.global_transform.affine_inverse()
	var turn := inv.basis.orthonormalized()
	var a := sk.get_bone_global_pose(ia).origin
	var l1 := sk.get_bone_rest(ib).origin.length()
	var l2 := sk.get_bone_rest(ih).origin.length()
	var to := inv * hand.origin - a
	var d := clampf(to.length(), absf(l1 - l2) + 1.0, (l1 + l2) * 0.995)
	var n := to.normalized()
	var p := turn * pole
	p = (p - n * p.dot(n)).normalized()
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var elbow := n * x + p * sqrt(maxf(0.0, l1 * l1 - x * x))
	var r1 := sk.get_bone_global_rest(ia).basis.orthonormalized()
	var r2 := sk.get_bone_global_rest(ib).basis.orthonormalized()
	var b1 := Basis(Quaternion(r1.y.normalized(), elbow.normalized())) * r1
	var mid := b1 * r1.inverse() * r2
	var b2 := Basis(Quaternion(mid.y.normalized(), (n * d - elbow).normalized())) * mid
	var bh := (turn * hand.basis).orthonormalized()
	var tw := (b2.inverse() * bh).get_rotation_quaternion()   # half of the wrist's twist goes into the forearm, or the cuff wrings
	b2 = b2 * Basis(Vector3.UP, 2.0 * atan2(tw.y, tw.w) * 0.5)
	var par := sk.get_bone_global_pose(sk.get_bone_parent(ia)).basis.orthonormalized()
	for q in [[ia, par.inverse() * b1], [ib, b1.inverse() * b2], [ih, b2.inverse() * bh]]:
		sk.set_bone_pose_rotation(q[0], sk.get_bone_pose_rotation(q[0]).slerp((q[1] as Basis).orthonormalized().get_rotation_quaternion(), w))
	return (sk.global_transform * sk.get_bone_global_pose(ih).origin).distance_to(hand.origin)
