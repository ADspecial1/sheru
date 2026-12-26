extends Node
## G23 RACES & STUNTS (made by guns.gd; pills/taps routed as "gun_race_*" / "gun_trial_*").
##   Street races vs 3 AI rivals (hero / Bhalu cars): start lights, checkpoints, live positions, podium + ₹.
##   Courses: CITY RING (outer road ±300) and COAST SPRINT (ring highway ±395). Same courses as TIME TRIALS,
##   best times saved in Game.social["best"].
##   Stunts: any jump with > 0.7 s airtime = slow-mo + "SHER STUNT!" + ₹; 10 hidden ramps add a big bonus (found
##   ones saved in Game.social["stunts"]).
##   Drift zone (a marked lot): drifting inside scores ×3, paid when the drift ends.
## Teen-safe: rivals are kinematic racers (no ramming, no crashes into Sheru).

const COURSES := {
	"city":  {"name": "CITY RING RACE", "start": Vector3(300, 0.6, 140), "yaw": 0.0, "pay": [150000, 60000, 25000, 0],
		"pts": [Vector3(300, 0, -300), Vector3(-300, 0, -300), Vector3(-300, 0, 300), Vector3(300, 0, 300), Vector3(300, 0, 150)]},   # outer road = BLOCK * 7.5
	"coast": {"name": "COAST SPRINT", "start": Vector3(395, 0.6, 220), "yaw": 0.0, "pay": [200000, 80000, 30000, 0],
		"pts": [Vector3(395, 0, -100), Vector3(395, 0, -395), Vector3(100, 0, -395), Vector3(-200, 0, -395), Vector3(-390, 0, -395)]},
	"shapua": {"name": "SHAPUA RACE", "start": Vector3(2950, 0.6, 1790), "yaw": 0.0, "pay": [250000, 100000, 40000, 0],   # village ring roads, clear of their stunt ramps
		"pts": [Vector3(2950, 0, 1200), Vector3(2950, 0, 650), Vector3(2100, 0, 650), Vector3(1250, 0, 650), Vector3(1250, 0, 1790)]},
	"bhalu": {"name": "BHALU RACE", "start": Vector3(5700, 0.6, 700), "yaw": PI, "pay": [300000, 120000, 50000, 0],
		"pts": [Vector3(5700, 0, 1250), Vector3(4450, 0, 1250), Vector3(3200, 0, 1250), Vector3(3200, 0, 720)]},
}
const RIVALS := ["bijli", "rajav12", "aagbaaz"]
const RIVAL_PACE := [0.84, 0.9, 0.78]   # × the player car's top speed: winnable in the limo and in a hypercar
const LANES := [-3.0, 3.0, 0.0]

## Reuse (missions): `fr.guns.races.courses["taaj"] = {name, start, yaw, pts, pay}` then `start("taaj", false)`
## with Sheru in a car. `finished` gives place 1-4, or 0 if he left the car / wrecked / ran out of time.
signal finished(course: String, place: int, time: float)
var courses := COURSES.duplicate()
var podium := []          # finishing order, shown for a few seconds
var _podium_t := 0.0
var _leaving := []        # rivals still driving after the race, freed out of sight
## hidden stunt ramps: [pos, yaw]
const STUNTS := [[Vector3(-20, 0, -240), -PI / 2], [Vector3(-20, 0, 240), PI / 2], [Vector3(240, 0, 20), PI], [Vector3(-240, 0, -20), 0.0], [Vector3(80, 0, 20), PI],
	[Vector3(672, 0, 0), PI], [Vector3(20, 0, -614), PI / 2], [Vector3(-614, 0, 20), PI], [Vector3(-59, 0, 1130), PI], [Vector3(1835, 0, 220), PI]]   # five on the traffic-free city roads, five out in the country
const DRIFT_MULT := 3

var fr
var ui: Control
var race := {}            # running race: course id, trial, t, idx, rivals [{car, path, done_t}], lights
var autopilot := false    # test only: the player car follows the course too
var _air_t := 0.0
var _slowmo := false
var drift_zone := Rect2()
var _drift_score := 0.0
var _drift_idle := 0.0


func setup(freeroam) -> Node:
	fr = freeroam
	return self


func _ready() -> void:
	for k in ["best", "stunts"]:
		if not Game.social.has(k):
			Game.social[k] = {} if k == "best" else []
	for s in STUNTS:   # hidden ramps (freeroam's own ramp builder)
		fr._ramp(s[0], s[1])
	var jet = fr.cars.filter(func(c): return c.kind == "jet")
	var rw: Rect2 = jet[0].runway if not jet.is_empty() else Rect2(-60, -60, 0, 0)
	drift_zone = Rect2(rw.position.x + 40.0, rw.end.y + 20.0, 90.0, 70.0)   # an open lot beside the airport runway
	_mark_zone()
	for id in COURSES:
		_start_flag(COURSES[id])
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	ui = Overlay.new()
	ui.races = self
	layer.add_child(ui)
	if "--demo=race" in Game.args() or "--demo=race2" in Game.args():
		get_tree().create_timer(2.0).timeout.connect(_demo)


func _start_flag(c: Dictionary) -> void:
	var l := Label3D.new()
	l.text = c["name"] + "  START"
	l.font_size = 120
	l.outline_size = 14
	l.modulate = Color(1, 0.85, 0.3)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = c["start"] + Vector3(0, 5, 0)
	fr.add_child(l)
	for sx in [-7.0, 7.0]:   # chequered posts
		Beast.part(fr, Beast.box(Vector3(0.5, 4.5, 0.5)), Color(0.95, 0.95, 0.95), c["start"] + Vector3(sx, 2.25, 0))


func _mark_zone() -> void:
	var c := Vector3(drift_zone.get_center().x, 0.07, drift_zone.get_center().y)
	var m := Beast.part(fr, Beast.box(Vector3(drift_zone.size.x, 0.02, drift_zone.size.y)), Color(0.15, 0.15, 0.17), c)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := Label3D.new()
	l.text = "DRIFT ZONE  ×%d" % DRIFT_MULT
	l.font_size = 160
	l.outline_size = 14
	l.modulate = Color(0.3, 0.9, 1.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = c + Vector3(0, 6, 0)
	fr.add_child(l)


## Start pills when Sheru sits in a car at a start line.
func pills() -> Dictionary:
	if not race.is_empty() or not fr.driving or fr.car.kind in ["heli", "jet", "boat", "jetski"]:
		return {}
	for id in COURSES:
		if fr.car.global_position.distance_to(COURSES[id]["start"]) < 14.0:
			var best = Game.social["best"].get(id, 0.0)
			return {"gun_race_" + id: "RACE  ₹%s" % preload("res://scripts/life.gd")._fmt(COURSES[id]["pay"][0]),
				"gun_trial_" + id: "TIME TRIAL" + ("  BEST %s" % _clock(best) if best > 0.0 else "")}
	return {}


func tap(id: String) -> void:
	if id.begins_with("race_"):
		start(id.trim_prefix("race_"), false)
	elif id.begins_with("trial_"):
		start(id.trim_prefix("trial_"), true)


# ---------------------------------------------------------------- race

func start(course: String, trial: bool) -> void:
	if not race.is_empty() or not fr.driving or not courses.has(course):
		return
	var c: Dictionary = courses[course]
	var me = fr.car
	me.global_position = c["start"]
	me.rotation = Vector3(0, c["yaw"], 0)
	me.speed = 0.0
	me.reset_physics_interpolation()
	race = {"id": course, "trial": trial, "t": -3.0, "idx": 0, "rivals": [], "done": [], "prog": 0.0}
	if not trial:
		var CarScript = load("res://scripts/car.gd")
		for i in RIVALS.size():
			var r := CharacterBody3D.new()
			r.set_script(CarScript)
			r.kind = RIVALS[i] if CarScript.KINDS.has(RIVALS[i]) else "supercar"
			fr.add_child(r)
			r.collision_layer = 0   # rivals never ram Sheru (and cannot wreck him on the grid)
			r.collision_mask = 0
			r.set_physics_process(false)   # _follow() moves them
			r.global_position = c["start"] + Basis(Vector3.UP, c["yaw"]) * Vector3(LANES[i], 0, -9.0 if i == 2 else -4.0)
			r.rotation.y = c["yaw"]
			r.reset_physics_interpolation()
			fr.rig.exclude(r)
			var lane := Vector3(LANES[i], 0, LANES[i])
			race["rivals"].append({"car": r, "path": c["pts"].map(func(p): return p + lane), "pace": float(me.spec["speed"]) * RIVAL_PACE[i],
				"v": 0.0, "done_t": -1.0, "prog": -1e9})
	Audio.sfx("ring", -4.0)


func _tick(delta: float) -> void:
	var c: Dictionary = courses[race["id"]]
	var me = fr.car
	race["t"] += delta
	if race["t"] < 0.0:   # start lights: everyone held on the line, no HUD banner over them (area name after the snap, etc.)
		fr.controls.centre_clear()
		me.speed = 0.0
		me.global_position = Vector3(c["start"].x, me.global_position.y, c["start"].z)
		if fmod(race["t"], 1.0) > fmod(race["t"] - delta, 1.0):
			Audio.sfx("beep", -2.0)
		return
	if race["t"] - delta < 0.0:
		Audio.sfx("horn", -2.0)
	if not fr.driving or fr.car != me or race["t"] > 300.0:
		fr.controls.notify("RACE OVER", 2.0)
		print("[race] stopped: driving=%s same car=%s t=%.0f wrecked=%s" % [fr.driving, fr.car == me, race["t"], me.get("wrecked")])
		_end(false)
		return
	if autopilot:
		_follow(me, [c["pts"][race["idx"]]], 38.0, delta)
	# player checkpoints
	var pts: Array = c["pts"]
	var next: Vector3 = pts[race["idx"]]
	if Vector2(me.global_position.x - next.x, me.global_position.z - next.z).length() < 16.0:
		race["idx"] += 1
		Audio.sfx("coin", -6.0)
		if race["idx"] >= pts.size():
			_finish()
			return
	race["prog"] = -_left(me.global_position, pts.slice(race["idx"]))
	for r in race["rivals"]:   # rubber band: ±12 % by the gap in metres, so it stays a race
		if r["done_t"] >= 0.0:
			_follow(r["car"], r["path"], r["v"], delta)
			continue
		var band := clampf(1.0 + (race["prog"] - r["prog"]) / 1000.0, 0.88, 1.12)
		r["v"] = move_toward(r["v"], r["pace"] * band, 14.0 * delta)
		if _follow(r["car"], r["path"], r["v"], delta):
			r["done_t"] = race["t"]
			race["done"].append(r["car"].spec["name"])
		r["prog"] = -_left(r["car"].global_position, r["path"])


## Metres still to drive through the remaining points.
static func _left(p: Vector3, path: Array) -> float:
	var n := 0.0
	var at := Vector2(p.x, p.z)
	for q in path:
		n += at.distance_to(Vector2(q.x, q.z))
		at = Vector2(q.x, q.z)
	return n


## Kinematic steer-to-point along a path; returns true once the last point is reached.
func _follow(car, path: Array, speed: float, delta: float) -> bool:
	if path.is_empty():
		return true
	var p: Vector3 = car.global_position
	var to: Vector3 = path[0] - p
	to.y = 0.0
	if to.length() < 6.0:
		path.pop_front()
		return path.is_empty()
	var dir := to.normalized()
	p += dir * minf(speed * delta, to.length())
	p.y = (fr.terrain.lift(p.x, p.z) if fr.terrain else 0.0) + 0.6
	car.global_position = p
	car.rotation.y = lerp_angle(car.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * 5.0))
	car.speed = speed
	return false


func position() -> int:
	var pos: int = 1 + race["done"].size()
	for r in race["rivals"]:
		if r["done_t"] < 0.0 and r["prog"] > race["prog"]:
			pos += 1
	return pos


func _finish() -> void:
	var c: Dictionary = courses[race["id"]]
	var t: float = race["t"]
	if race["trial"]:
		var best: float = Game.social["best"].get(race["id"], 0.0)
		var record := best <= 0.0 or t < best
		if record:
			Game.social["best"][race["id"]] = t
		var pay := 60000 if record else 15000
		fr.money += pay
		fr.controls.banner("NEW BEST  %s!" % _clock(t) if record else "TIME  %s" % _clock(t), "BEST %s  •  +₹%s" % [_clock(Game.social["best"][race["id"]]), preload("res://scripts/life.gd")._fmt(pay)], 4.0)
	else:
		var place: int = 1 + race["done"].size()
		var pay: int = c["pay"][mini(place - 1, 3)]
		fr.money += pay
		podium = race["done"].duplicate()
		podium.append("SHERU")
		var rest: Array = race["rivals"].filter(func(r): return r["done_t"] < 0.0)
		rest.sort_custom(func(a, b): return a["prog"] > b["prog"])
		podium.append_array(rest.map(func(r): return r["car"].spec["name"]))
		_podium_t = 5.0
		fr.controls.banner(["1ST!  SHER JEET GAYA!", "2ND PLACE", "3RD PLACE", "4TH PLACE"][mini(place - 1, 3)], ("+₹%s" % preload("res://scripts/life.gd")._fmt(pay)) if pay > 0 else "Better luck next time", 4.0)
		if place == 1:
			Audio.voice("car_bought", false)
	Game.save_game()
	Audio.sfx("coin", 0.0)
	Cloud.track("race_finish")
	print("[race] finish %s trial=%s t=%.1f podium=%s" % [race["id"], race["trial"], t, podium])
	_end(true)


func _end(done: bool) -> void:
	var id: String = race["id"]
	var t: float = race["t"]
	var place: int = 1 + race["done"].size() if done else 0
	for r in race["rivals"]:   # they drive on and are freed later, never pop out in view
		var ahead: Vector3 = r["car"].global_position - r["car"].global_transform.basis.z * 400.0
		_leaving.append({"car": r["car"], "path": r["path"] + [ahead], "v": maxf(r["v"], 15.0), "t": 8.0})
	race = {}
	finished.emit(id, place, t)


# ---------------------------------------------------------------- stunts + drift zone

func _stunts(delta: float) -> void:
	if not fr.driving or fr.car.kind in ["heli", "jet", "boat", "jetski"]:
		_air_t = 0.0
		if _slowmo:   # left the car mid-jump
			_slowmo = false
			Engine.time_scale = 1.0
		return
	var car = fr.car
	if not car.is_on_floor() and absf(float(car.speed)) > 8.0:
		_air_t += delta   # game seconds: slow-mo does not inflate the bonus
		if _air_t > 0.4 and not _slowmo:
			_slowmo = true
			Engine.time_scale = 0.45
	elif _air_t > 0.0:
		if _slowmo:
			Engine.time_scale = 1.0
			_slowmo = false
		if _air_t > 0.7:
			_landed(_air_t)
		_air_t = 0.0


func _landed(air: float) -> void:
	var bonus := int(air * 8000)
	var sub := "%.1f s AIR  •  +₹%s" % [air, preload("res://scripts/life.gd")._fmt(bonus)]
	var p: Vector3 = fr.car.global_position
	for i in STUNTS.size():   # a hidden ramp found for the first time
		if Vector2(p.x - STUNTS[i][0].x, p.z - STUNTS[i][0].z).length() < 45.0 and not Game.social["stunts"].has(i):
			Game.social["stunts"].append(i)
			bonus += 200000
			sub = "HIDDEN JUMP %d / %d  •  +₹%s" % [Game.social["stunts"].size(), STUNTS.size(), preload("res://scripts/life.gd")._fmt(bonus)]
			Game.save_game()
			break
	fr.money += bonus
	fr.controls.banner("SHER STUNT!", sub, 2.5)
	Audio.sfx("whoosh_big", -2.0)
	print("[race] stunt air=%.2f bonus=%d" % [air, bonus])


func _drift(delta: float) -> void:
	if not fr.driving:
		return
	var p: Vector3 = fr.car.global_position
	var inside := drift_zone.has_point(Vector2(p.x, p.z))
	if inside and fr.car.get("drifting") == true:
		_drift_score += absf(float(fr.car.speed)) * delta * DRIFT_MULT
		_drift_idle = 0.0
	elif _drift_score > 0.0:
		_drift_idle += delta
		if _drift_idle > 1.5 or not inside:
			var pay := int(_drift_score) * 300
			fr.money += pay
			fr.controls.banner("DRIFT ZONE  %d PTS" % int(_drift_score), "×%d  •  +₹%s" % [DRIFT_MULT, preload("res://scripts/life.gd")._fmt(pay)], 2.5)
			print("[race] drift score=%d pay=%d" % [int(_drift_score), pay])
			_drift_score = 0.0


func _process(delta: float) -> void:
	if fr == null:
		return
	if not race.is_empty():
		_tick(delta)
	for r in _leaving.duplicate():
		r["t"] -= delta
		_follow(r["car"], r["path"], r["v"], delta)
		if r["t"] <= 0.0:
			r["car"].queue_free()
			_leaving.erase(r)
	_podium_t = maxf(0.0, _podium_t - delta)
	_stunts(delta)
	_drift(delta)
	ui.queue_redraw()


static func _clock(t: float) -> String:
	return "%d:%04.1f" % [int(t) / 60, fmod(t, 60.0)]


## Test: `--demo=race` = the city race start to podium; `--demo=race2` = time trial, hidden jump, drift zone.
func _demo() -> void:
	var wait := func(x: float) -> void: await get_tree().create_timer(x, true, false, true).timeout
	var car = fr.cars.filter(func(c): return c.kind == "supercar")[0]
	fr.car = car
	fr.player.global_position = car.global_position + Vector3(3, 1, 0)
	fr._enter_car()
	car.set_physics_process(false)   # the autopilot moves it; it does not dodge traffic
	autopilot = true
	var part2: bool = "--demo=race2" in Game.args()
	var cash: int = fr.money
	var cid := OS.get_environment("RACE") if OS.has_environment("RACE") else ("coast" if part2 else "city")
	start(cid, part2)
	while not race.is_empty():
		if race["t"] > 2.0:
			Engine.time_scale = 6.0
		if Engine.get_frames_drawn() % 12 == 0:
			print("[race] t=%.1f cp=%d pos=%d" % [race["t"], race["idx"], position()])
		await get_tree().process_frame
	Engine.time_scale = 1.0
	autopilot = false
	print("[race] paid %d, best %s" % [fr.money - cash, Game.social["best"]])
	if not part2:
		return
	car.set_physics_process(true)
	car.global_position = STUNTS[0][0] + Vector3(0, 7.0, 25.0)   # dropped from a height near hidden ramp 1
	car.rotation = Vector3.ZERO
	car._move_dir = Vector3.FORWARD
	car.speed = 25.0
	await wait.call(2.5)
	print("[race] time_scale after the jump %.1f, jumps %s" % [Engine.time_scale, Game.social["stunts"]])
	var z := drift_zone.get_center()
	car.global_position = Vector3(z.x, 0.6, z.y + 20.0)
	car.rotation = Vector3.ZERO
	car._move_dir = Vector3.FORWARD
	car.speed = 18.0
	var vh = fr.find_children("*", "", true, false).filter(func(n): return n.get_script() == preload("res://scripts/vehicle_hud.gd"))[0]
	vh._touch = {0: "gas", 1: "drift", 2: "right"}
	await wait.call(2.5)
	vh._touch = {}
	await wait.call(2.5)


class Overlay extends Control:
	var races

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := get_viewport_rect().size
		var r: Dictionary = races.race
		if not r.is_empty():
			if r["t"] < 0.0:   # start lights: 3 reds, then all green; course name under them, where GO! goes (not a HUD banner: those sit on the lights)
				UIKit.text(self, UIKit.bold(), Vector2(0, s.y * 0.38 + 80), ("TIME TRIAL: " if r["trial"] else "") + races.courses[r["id"]]["name"], 44, UIKit.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, s.x)
				var lit := 3 - int(ceil(-r["t"]))
				for i in 3:
					var c := Vector2(s.x / 2 + (i - 1) * 90, s.y * 0.38)
					draw_circle(c, 38, Color(UIKit.NIGHT, 0.9))
					draw_circle(c, 30, Color(0.9, 0.1, 0.1) if i <= lit else Color(0.25, 0.05, 0.05))
			elif r["t"] < 1.0:
				for i in 3:
					draw_circle(Vector2(s.x / 2 + (i - 1) * 90, s.y * 0.38), 30, Color(0.2, 1, 0.3))
				UIKit.text(self, UIKit.bold(), Vector2(0, s.y * 0.38 + 100), "GO!", 72, Color(0.3, 1, 0.4), HORIZONTAL_ALIGNMENT_CENTER, s.x)
			var c2: Dictionary = races.courses[r["id"]]
			var line := "CP %d / %d   •   %s" % [mini(r["idx"] + 1, c2["pts"].size()), c2["pts"].size(), races._clock(maxf(r["t"], 0.0))]
			if not r["trial"]:
				line = "POS %d / %d   •   " % [races.position(), r["rivals"].size() + 1] + line
			var box := Rect2(s.x / 2 - 260, s.y * 0.17 + 56, 520, 56)   # under the SHER FM chip (radio.gd: anchor_top 0.17, 44 px)
			UIKit.panel(self, box, 14, UIKit.GOLD, Color(UIKit.NIGHT, 0.85), 2)
			UIKit.text(self, UIKit.bold(), box.position + Vector2(0, 40), line, 30, UIKit.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
		if races._podium_t > 0.0:
			var pb := Rect2(s.x / 2 - 210, 290, 420, 60 + 44 * races.podium.size())
			UIKit.panel(self, pb, 16, UIKit.GOLD, Color(UIKit.NIGHT, 0.92), 3)
			UIKit.text(self, UIKit.bold(), pb.position + Vector2(0, 42), "PODIUM", 32, UIKit.GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, pb.size.x)
			for i in races.podium.size():
				UIKit.text(self, UIKit.bold(), pb.position + Vector2(40, 88 + i * 44), "%d   %s" % [i + 1, races.podium[i]], 30, UIKit.GOLD if races.podium[i] == "SHERU" else Color.WHITE)
		if races._drift_score > 0.0:
			UIKit.text(self, UIKit.bold(), Vector2(0, s.y * 0.38 + 80), "DRIFT ×%d   %d" % [races.DRIFT_MULT, int(races._drift_score)], 44, Color(0.3, 0.9, 1.0), HORIZONTAL_ALIGNMENT_CENTER, s.x)
