extends Node
## KAAM: repeatable jobs that pay (Zindagi screen → SHURU). One at a time.
##   sawaari  taxi: drive to the passenger, stop, take them to the drop point before the timer runs out
##   delivery parcel: collect at the shop, deliver before the timer runs out
##   race     street race: 6 gold rings in order against the clock (in a car)
##   goonda   wanted goon: find him, he runs, catch and knock him down (fists or car)
##   jetski   JET SKI RACE: 7 buoys on the south-east sea from Sheru Pier (on the jet ski)
##   rally    SHER NAGAR RALLY: 6 checkpoints round the Sher Nagar road grid, with jumps (any car)
##   sky      SKY RACE: fly SHERU ONE through 7 checkpoints over the city
## The last three put Sheru straight on the right ride at the start line.

const JOBS := {
	"sawaari": ["TAXI", "Pick up the passenger and drive them to their stop", "₹20K - 1.2 LAKH"],
	"delivery": ["DELIVERY", "Grab the parcel and deliver it on time", "₹15K - 80K"],
	"race": ["STREET RACE", "6 checkpoints against the clock", "₹40K - 3 LAKH"],
	"goonda": ["WANTED THUG", "Catch the fleeing thug for a police reward", "₹60K - 1.5 LAKH"],
	"jetski": ["JET SKI RACE", "7 buoys on the sea, start at Sheru Pier", "₹60K - 3.6 LAKH"],
	"rally": ["SHER NAGAR RALLY", "Country roads + jumps against the clock", "₹75K - 4.5 LAKH"],
	"sky": ["SKY RACE", "Fly the helicopter through 7 gates", "₹60K - 3.6 LAKH"],
}
## Fixed courses (x, z). Water: a lap of SHERU SAGAR (lake x -560..800, z 560..1110), clear of the pier (x 130).
const SEA_COURSE := [Vector2(250, 700), Vector2(560, 760), Vector2(700, 980), Vector2(300, 1040), Vector2(-250, 1000),
	Vector2(-450, 760), Vector2(40, 700)]
const RALLY_COURSE := [Vector2(1250, -1075), Vector2(1675, -1075), Vector2(1675, -1925), Vector2(2525, -1925),
	Vector2(2525, -650), Vector2(1250, -650)]
const SKY_COURSE := [Vector2(0, -150), Vector2(220, -220), Vector2(260, 180), Vector2(0, 300), Vector2(-260, 200),
	Vector2(-240, -200), Vector2(-26, -20)]
const RIDE := {"race": "", "jetski": "jetski", "rally": "", "sky": "heli"}   # "" = any land car
const GOONS := ["KALIA", "TEDHA TONY", "LANGDA LALLU", "CHUHA CHAMAN", "BAMBAIYA BABLU"]

var fr
var job := ""
var stage := ""
var t := 0.0              # countdown (s)
var pts: Array = []       # targets
var idx := 0
var npc: Node3D
var _ap: AnimationPlayer
var _hp := 0
var _dist := 0.0
var _tick := 0.0


func setup(freeroam) -> void:
	fr = freeroam
	fr.player.punched.connect(_on_punch)


func active() -> bool:
	return job != ""


## Random point on a city road lane (not in the estate / special blocks).
func _road_point(near: Vector3, rmin: float, rmax: float) -> Vector3:
	for k in 40:
		var road: float = fr._road_coord(randi_range(-7, 6))
		var along := randf_range(-280.0, 280.0)
		var p := Vector3(along, 0, road + 3.0) if randf() < 0.5 else Vector3(road + 3.0, 0, along)
		var d := Vector2(p.x - near.x, p.z - near.z).length()
		if d >= rmin and d <= rmax and not fr._in_estate(p):
			return p
	return near + Vector3(rmin, 0, 0)


func _me() -> Vector3:
	return fr.car.global_position if fr.driving else fr.player.global_position


func start(id: String) -> void:
	cancel(false)
	job = id
	idx = 0
	var me := _me()
	match id:
		"sawaari":
			pts = [_road_point(me, 80, 220)]
			pts.append(_road_point(pts[0], 200, 420))
			stage = "pickup"
			t = 90.0
			_spawn_npc(["leopard", "jackal", "hyena"][randi() % 3], pts[0], "TAXI")
		"delivery":
			pts = [_road_point(me, 60, 180)]
			pts.append(_road_point(pts[0], 180, 380))
			stage = "pickup"
			t = 80.0
			_spawn_box(pts[0])
		"race":
			pts = [_road_point(me, 60, 140)]
			for i in 5:
				pts.append(_road_point(pts[-1], 90, 200))
			_dist = 0.0
			for i in pts.size() - 1:
				_dist += pts[i].distance_to(pts[i + 1])
			stage = "race"
			t = _dist / 26.0 + 20.0
			if not fr.driving:
				fr.controls.notify("RACE: get in a car!", 2.0)
		"jetski", "rally", "sky":
			var course: Array = {"jetski": SEA_COURSE, "rally": RALLY_COURSE, "sky": SKY_COURSE}[id]
			pts = course.map(func(v): return Vector3(v.x, 0, v.y))
			match id:
				"jetski": fr._ride_kind("jetski")
				"sky": fr._ride_kind("heli")
				"rally": fr._ride_land(Transform3D(Basis.IDENTITY, Vector3(1250, 0.6, -600)))   # bridge end, facing north
			_dist = pts[0].distance_to(_me())
			for i in pts.size() - 1:
				_dist += pts[i].distance_to(pts[i + 1])
			stage = "race"
			t = _dist / {"jetski": 22.0, "rally": 38.0, "sky": 40.0}[id] + 25.0
		"goonda":
			pts = [_road_point(me, 140, 260)]
			stage = "find"
			t = 150.0
			_hp = 3
			_spawn_npc(["hyena", "jackal"][randi() % 2], pts[0], "WANTED: " + GOONS[randi() % GOONS.size()])
	_target(pts[0])
	fr.controls.banner(JOBS[id][0], JOBS[id][1], 2.5)
	Cloud.track("jobs_started")


func cancel(say := true) -> void:
	if npc:
		npc.queue_free()
		npc = null
	if job != "" and say:
		fr.controls.notify("JOB CANCELLED", 1.5)
	job = ""
	stage = ""
	fr.controls.has_wp = false
	if fr._wp_beam:
		fr._wp_beam.visible = false
	if fr.checkpoint:
		fr.checkpoint.queue_free()
		fr.checkpoint = null
	fr.controls.show_mission("FREE ROAM", fr.controls.area_name, "EMPIRE → JOBS: earn money, climb the RICH LIST")


func _target(p: Vector3) -> void:
	fr.controls.waypoint = p
	fr.controls.has_wp = true
	fr._set_waypoint()
	fr._place_checkpoint_at(p)


func _spawn_npc(kind: String, at: Vector3, tag: String) -> void:
	npc = Beast.glb(kind)
	npc.position = at + Vector3(2.5, 0, 0)
	var l := Label3D.new()
	l.text = tag
	l.font_size = 52
	l.outline_size = 12
	l.modulate = Color(1, 0.4, 0.3) if tag.begins_with("WANTED") else Color(1, 0.85, 0.35)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.9
	npc.add_child(l)
	fr.add_child(npc)
	_ap = Beast.anim(npc)
	_ap.play("wave" if not tag.begins_with("WANTED") else "idle_casual")


func _spawn_box(at: Vector3) -> void:
	npc = Node3D.new()
	npc.position = at + Vector3(2.5, 0, 0)
	Beast.part(npc, Beast.box(Vector3(0.9, 0.7, 0.9)), Color(0.75, 0.55, 0.3), Vector3(0, 0.35, 0))
	Beast.part(npc, Beast.box(Vector3(0.92, 0.08, 0.2)), Color(0.9, 0.2, 0.15), Vector3(0, 0.7, 0))
	var l := Label3D.new()
	l.text = "PARCEL"
	l.font_size = 48
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 1.6
	npc.add_child(l)
	fr.add_child(npc)
	_ap = null


func _process(delta: float) -> void:
	if job == "" or fr == null or fr.street.jail_t > 0.0:
		return
	t -= delta
	var me := _me()
	var p: Vector3 = pts[mini(idx, pts.size() - 1)]
	var d := Vector2(me.x - p.x, me.z - p.z).length()
	var slow: bool = not fr.driving or absf(fr.car.speed) < 7.0
	match stage:
		"pickup":
			if job == "sawaari" and d < 9.0 and fr.driving and slow:
				npc.visible = false   # boards the car
				_next_leg("PASSENGER ON BOARD!  drive to the stop")
			elif job == "delivery" and d < 6.0 and slow:
				npc.visible = false
				_next_leg("PARCEL COLLECTED!  now deliver it")
			elif job == "sawaari" and d < 9.0 and not fr.driving:
				_hint("Bring a car: the passenger rides with you")
		"drop":
			if d < 10.0 and slow:
				var pay := int(40000 + _dist * (450 if job == "sawaari" else 320) + maxf(t, 0.0) * 2500)
				_pay(pay, "PASSENGER DROPPED OFF" if job == "sawaari" else "DELIVERED")
				return
		"race":
			var need: String = RIDE[job]
			var right_ride: bool = fr.driving and (fr.car.kind == need if need != "" else not fr.car.kind in ["jetski", "boat", "heli", "jet"])
			if d < (16.0 if job != "race" else 11.0) and right_ride:
				idx += 1
				Audio.sfx("coin", -4.0)
				if idx >= pts.size():
					var top: int = {"race": 1000000, "jetski": 1200000, "rally": 1500000, "sky": 1200000}[job]
					_pay(int(clampf(100000 + t * 25000, top / 6, top)), "RACE JEET LI!")
					return
				_target(pts[idx])
				fr.controls.add_floater("CHECKPOINT %d / %d" % [idx, pts.size()], Color(1, 0.85, 0.3))
		"find":
			_goonda(me, delta)
	if t <= 0.0:
		fr.controls.notify("TIME'S UP!  %s failed" % JOBS[job][0], 2.5)
		cancel(false)
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		var what := {"pickup": "Go to the pickup", "drop": "Reach the drop-off", "race": "Checkpoint %d / %d" % [idx + 1, pts.size()], "find": "Catch the thug"}
		fr.controls.show_mission("JOB  •  %s" % JOBS[job][0], "%d SEC" % int(maxf(t, 0.0)), what.get(stage, ""))


func _next_leg(msg: String) -> void:
	stage = "drop"
	idx = 1
	_dist = pts[0].distance_to(pts[1])
	t = _dist / (17.0 if job == "sawaari" else 14.0) + 25.0
	_target(pts[1])
	fr.controls.notify(msg, 2.0)
	Audio.sfx("coin", -6.0)


func _pay(amount: int, title: String) -> void:
	amount = int(amount * 0.3 / 1000.0) * 1000   # release economy: a job is a wage, not a jackpot
	fr.money += amount
	fr.controls.banner(title, "+₹%s" % fr.life._fmt(amount), 3.0)
	Audio.sfx("coin", 0.0)
	Cloud.track("jobs_done")
	cancel(false)


func _hint(msg: String) -> void:
	if fr.controls._notice_t <= 0.0:
		fr.controls.notify(msg, 1.5)


## Wanted goon: waits, then runs from Sheru when he gets close; 3 punches (or a car hit) take him down.
func _goonda(me: Vector3, delta: float) -> void:
	if npc == null:
		return
	var to: Vector3 = npc.global_position - me
	to.y = 0.0
	var d := to.length()
	if fr.driving and absf(fr.car.speed) > 8.0 and d < 2.6:
		_caught()
		return
	if d < 28.0:   # run away (a bit slower than Sheru's sprint)
		var dir := to.normalized()
		npc.global_position += dir * 7.2 * delta
		npc.rotation.y = atan2(-dir.x, -dir.z)
		if _ap.current_animation != "run":
			_ap.play("run", 0.15)
		pts[0] = npc.global_position
		fr.controls.waypoint = npc.global_position
		if fr._wp_beam:
			fr._wp_beam.position = npc.global_position + Vector3(0, 60, 0)
		if fr.checkpoint:
			fr.checkpoint.position = npc.global_position
		if maxf(absf(npc.global_position.x), absf(npc.global_position.z)) > 300.0:   # keep him in the city
			npc.global_position -= dir * 7.2 * delta * 2.0


func _on_punch(hit_pos: Vector3, _fwd: Vector3) -> void:
	if job != "goonda" or npc == null:
		return
	if Vector2(hit_pos.x - npc.global_position.x, hit_pos.z - npc.global_position.z).length() < 2.2:
		_hp -= 1
		fr.rig.shake = 0.15
		Audio.sfx("hit_heavy", -2.0)
		_ap.play("hit_heavy", 0.1)
		if _hp <= 0:
			_caught()


func _caught() -> void:
	_ap.play("knockdown", 0.1)
	_ap.queue("ko")
	var n := npc
	npc = null
	get_tree().create_timer(4.0).timeout.connect(n.queue_free)
	_pay(randi_range(200000, 500000), "GOONDA PAKDA GAYA!")
