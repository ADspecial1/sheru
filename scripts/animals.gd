extends Node3D
class_name Animals
## Real animated animals (assets/world/animals/<kind>.glb, tools/make_animals.py; Quaternius CC0, credits in
## assets/world/LICENSES.md). Kinds: cow, buffalo, dog, goat, chicken, pigeon, camel. Clips: Idle, Walk, Run, Eat
## (+ Graze, Idle2, Lie, Sit, Fly where they exist). Also donkey, horse. Toon shader + outline like the characters.
##
## Drop-in API:
##   var zoo := Animals.new(); add_child(zoo); zoo.player = <Sheru node>        # one manager per world
##   zoo.add_herd("cow", centre, 6, 25.0)            # wander + graze inside a 25 m circle
##   zoo.add_herd("buffalo", centre, 4, 15.0, "lie") # mostly lying (Lie = the source's lie-down clip, held)
##   zoo.add_herd("pigeon", centre, 12, 6.0, "flock")# pecking flock that flies off when Sheru comes within 6 m
##   Animals.spawn(parent, "dog", pos)               # a single animal, no AI (plays Idle)
## Only herds within NEAR m of the player are built (freed past FAR): no MultiMesh, no cost far away.

const NEAR := 140.0
const FAR := 190.0
const SPEED := {"cow": 0.9, "buffalo": 0.8, "dog": 1.6, "goat": 1.1, "chicken": 0.9, "pigeon": 0.6, "camel": 1.2, "donkey": 1.0, "horse": 1.4}

var player: Node3D
var herds: Array = []   # {kind, centre, count, radius, mode, nodes}
var _t := 0.0


static func spawn(parent: Node, kind: String, pos: Vector3, yaw := 0.0, clip := "Idle") -> Node3D:
	var m: Node3D = load("res://assets/world/animals/%s.glb" % kind).instantiate()
	Toon.apply(m, 1.0)
	m.position = pos
	m.rotation.y = yaw
	parent.add_child(m)
	play(m, clip)
	return m


## Play a clip on an animal model (loops everything except Lie, which holds its last frame).
static func play(m: Node3D, clip: String, speed := 1.0) -> void:
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	if aps.is_empty():   # pigeon: no rig, animals.gd moves it
		return
	var ap: AnimationPlayer = aps[0]
	if not ap.has_animation(clip):
		clip = "Idle"
	var a := ap.get_animation(clip)
	a.loop_mode = Animation.LOOP_NONE if clip in ["Lie"] else Animation.LOOP_LINEAR
	if ap.current_animation != clip:
		ap.play(clip, 0.25, speed)


func add_herd(kind: String, centre: Vector3, count: int, radius: float, mode := "wander") -> void:
	herds.append({"kind": kind, "centre": centre, "count": count, "radius": radius, "mode": mode, "nodes": []})


func _process(delta: float) -> void:
	_t -= delta
	if not is_instance_valid(player):   # no hero given: stream round whatever is watching (freeroam, demos, trailer)
		player = get_viewport().get_camera_3d()
	if _t <= 0.0 and player:
		_t = 0.5
		for h in herds:   # stream herds in/out round the player
			var d: float = player.global_position.distance_to(h["centre"])
			if d < NEAR and h["nodes"].is_empty():
				for i in h["count"]:
					var p: Vector3 = h["centre"] + _rand_in(h["radius"])
					var n := spawn(self, h["kind"], p, randf() * TAU, "Lie" if h["mode"] == "lie" and randf() < 0.7 else "Idle")
					h["nodes"].append({"node": n, "target": p, "state": "idle", "timer": randf_range(1.0, 6.0), "away": 0.0})
			elif d > FAR and not h["nodes"].is_empty():
				for a in h["nodes"]:
					(a["node"] as Node3D).queue_free()
				h["nodes"].clear()
	for h in herds:
		for a in h["nodes"]:
			_think(h, a, delta)


func _think(h: Dictionary, a: Dictionary, delta: float) -> void:
	var n: Node3D = a["node"]
	var kind: String = h["kind"]
	if h["mode"] == "flock":   # pigeons: peck about; burst away when Sheru gets close, come back later
		if a["state"] == "fly":
			n.global_position += (n.global_position - a["from"]).normalized() * 6.0 * delta + Vector3.UP * 4.0 * delta
			a["away"] -= delta
			if a["away"] <= 0.0:
				n.global_position = h["centre"] + _rand_in(h["radius"])
				a["state"] = "idle"
				n.visible = true
				play(n, "Eat")
			elif a["away"] < 7.0:
				n.visible = false
			return
		if player and player.global_position.distance_to(n.global_position) < 6.0:
			a["state"] = "fly"
			a["from"] = player.global_position
			a["away"] = 10.0
			play(n, "Fly")
			return
	if a["state"] == "lie":
		return
	a["timer"] -= delta
	if a["state"] == "walk":
		var to: Vector3 = a["target"] - n.global_position
		to.y = 0.0
		if to.length() < 0.4:
			a["state"] = "idle"
			a["timer"] = randf_range(3.0, 9.0)
			play(n, ["Idle", "Eat", "Graze", "Idle2"].pick_random())
		else:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 3.0))   # models face -Z
			n.global_position += to.normalized() * SPEED[kind] * delta
	elif a["timer"] <= 0.0:
		if h["mode"] == "lie" and randf() < 0.5:
			a["state"] = "lie"
			play(n, "Lie")
			return
		a["state"] = "walk"
		a["target"] = h["centre"] + _rand_in(h["radius"])
		play(n, "Walk")


static func _rand_in(r: float) -> Vector3:
	var a := randf() * TAU
	var d := sqrt(randf()) * r
	return Vector3(cos(a) * d, 0, sin(a) * d)
