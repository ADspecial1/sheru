extends Node3D
## Street cow / dog (assets/world/desi/{cow,dog}.glb from tools/make_desi.py): a simple procedural walk loop on the
## Head / Tail / Leg* nodes (origins at the joints, head = -Z). Wanders in a slow circle of `radius` round where it
## was placed, or stands chewing when speed = 0. Usage: `DesiAnimal.spawn(parent, "cow", pos)`.
class_name DesiAnimal

var speed := 0.8          # m/s (cow); dog walks faster
var radius := 6.0
var _t := 0.0
var _centre := Vector3.ZERO
var _legs := {}
var _head: Node3D
var _tail: Node3D
var _head0 := Vector3.ZERO


static func spawn(parent: Node, kind: String, pos: Vector3, walk := true) -> DesiAnimal:
	var a := DesiAnimal.new()
	var m: Node3D = load("res://assets/world/desi/%s.glb" % kind).instantiate()
	a.add_child(m)
	a.speed = (0.8 if kind == "cow" else 1.6) if walk else 0.0
	a.radius = 6.0 if kind == "cow" else 4.0
	a.position = pos
	parent.add_child(a)
	return a


func _ready() -> void:
	_centre = position
	_t = randf() * TAU
	for n in ["LegFL", "LegFR", "LegBL", "LegBR"]:
		_legs[n] = find_child(n, true, false)
	_head = find_child("Head", true, false)
	_tail = find_child("Tail", true, false)
	if _head:
		_head0 = _head.rotation


func _process(delta: float) -> void:
	_t += delta
	var gait := _t * (6.0 if speed > 1.0 else 3.5)
	if speed > 0.0:   # circle round the spot, facing along the path (model faces -Z)
		var w := speed / radius
		var a := _t * w
		position = _centre + Vector3(cos(a), 0, sin(a)) * radius
		rotation.y = -a   # tangent of the circle
	var swing := 0.35 if speed > 0.0 else 0.0
	for n in _legs:   # diagonal pairs move together (trot)
		var leg: Node3D = _legs[n]
		if leg:
			var ph := 0.0 if n in ["LegFL", "LegBR"] else PI
			leg.rotation.x = sin(gait + ph) * swing
	if _head:
		_head.rotation.x = _head0.x + (sin(gait * 2.0) * 0.04 if speed > 0.0 else 0.25 + sin(_t * 1.5) * 0.08)   # bob / graze
	if _tail:
		_tail.rotation.z = sin(_t * (4.0 if speed > 1.0 else 1.8)) * 0.35
