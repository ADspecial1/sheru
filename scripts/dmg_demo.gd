extends Node
## `--screen=freeroam --demo=dmg` (no --auto): G16 car damage v2 check. Five parked sedans on one road take
## different hits (front ×2 → engine fire, rear → leak → fuel fire, left side, 10 km/h tap, 150 km/h head-on),
## then Sheru's car rams a sixth one for real. Close-up camera per car; logs [dmg] zone hp.

const CarScript := preload("res://scripts/car.gd")
const DamageScript := preload("res://scripts/car_damage.gd")
var fr
var t := 0.0
var step := 0
var cam: Camera3D
var test := {}   # name -> car


func _car(x: float) -> Node:
	var c := CharacterBody3D.new()
	c.set_script(CarScript)
	c.kind = "traffic_sedan"
	c.ai = true      # real traffic rules (tow + repair after 20 s), held in place:
	c.stun = 1e6
	c.position = Vector3(x, 0.6, fr._road_coord(1) - 2.6)
	c.rotation.y = -PI / 2   # faces +X
	fr.add_child(c)
	return c


func _log(tag: String) -> void:
	for k in test:
		var c = test[k]
		if is_instance_valid(c):
			var z: Dictionary = c.dmg.zone
			print("[dmg] t=%.1f %s %s hp=%.2f wrecked=%s F=%.2f R=%.2f L=%.2f Rt=%.2f leak=%s fire=%s(%.1f) decals=%d pull=%.2f" % [t, tag, k, c.hp, c.wrecked,
				z.front, z.rear, z.left, z.right, c.dmg.leak, c.dmg.fire_zone, c.dmg.fire_t, c.dmg._decals.size(), c.dmg.pull()])


## Blow on car c: side "front"/"rear"/"left", speed m/s (wall-like energy).
func _hit(c, side: String, v: float) -> void:
	var f: Vector3 = -c.global_transform.basis.z
	var l: Vector3 = -c.global_transform.basis.x
	var hl: float = c.spec["len"] / 2.0
	var hw: float = c.spec["wid"] / 2.0
	var at: Vector3 = c.global_position + Vector3.UP * 0.7
	var dir := Vector3.ZERO
	match side:
		"front":
			at += f * hl + l * hw * 0.6   # front-left corner: headlight goes too
			dir = -f
		"rear":
			at += -f * hl
			dir = f
		"left":
			at += l * hw + f * 0.4
			dir = -l + f * 0.3
	var e: float = DamageScript.energy(v, c.mass(), c.mass())
	c.damage(e, at, dir.normalized())


func _shot(c, side: String) -> void:
	if not is_instance_valid(c):
		return
	var f: Vector3 = -c.global_transform.basis.z
	var l: Vector3 = -c.global_transform.basis.x
	var off: Vector3 = {"front": f * 4.0 + l * 1.8, "rear": -f * 4.0 + l * 1.5, "left": l * 4.0 + f * 1.0}[side]
	cam.global_position = c.global_position + off + Vector3.UP * 1.4
	cam.look_at(c.global_position + Vector3.UP * 0.6)


func _process(delta: float) -> void:
	t += delta
	var steps := [
		[0.5, func():
			for i in 5:
				test["ABCDE"[i]] = _car(-240.0 + i * 14.0)
			test["G"] = _car(-140.0)
			fr.player.global_position = Vector3(-200, 0.6, fr._road_coord(1) + 8.0)
			fr.player.reset_physics_interpolation()
			cam = Camera3D.new()
			cam.fov = 55
			fr.add_child(cam)
			cam.current = true],
		[2.0, func():
			_hit(test.A, "front", 27.8)    # 100 km/h: front half gone, grey smoke, headlight out
			_hit(test.B, "rear", 22.0)     # 80 km/h from behind: fuel leak
			_hit(test.C, "left", 19.0)     # 68 km/h T-bone: side bent
			_hit(test.D, "front", 2.8)     # 10 km/h tap: scratch only
			_hit(test.E, "front", 41.7)    # 150 km/h head-on: wrecked at once
			_log("hits")],
		[2.1, func(): _shot(test.A, "front")],
		[5.0, func(): _hit(test.A, "front", 20.0); _log("A again")],   # front zone gone → ENGINE FIRE countdown
		[6.0, func(): _shot(test.B, "rear")],
		[8.5, func(): _hit(test.B, "rear", 8.0); _log("B again")],     # tap the leaking boot → FUEL FIRE
		[9.0, func(): _shot(test.C, "left")],
		[12.0, func(): _shot(test.A, "front"); _log("A burning?")],
		[14.0, func(): _shot(test.D, "front"); _log("D tap")],
		[16.0, func(): _shot(test.E, "front")],
		[18.0, func(): _shot(test.B, "rear"); _log("B")],
		[20.0, func():   # real collision: Sheru's car into G at ~75 km/h
			var car = fr.cars[1]
			fr.car = car
			car.global_position = Vector3(-176, 0.6, fr._road_coord(1) - 2.6)
			car.rotation = Vector3(0, -PI / 2, 0)
			car.reset_physics_interpolation()
			fr.player.global_position = car.global_position + Vector3(0, 0.5, 2.5)
			fr._enter_car()
			car.speed = 21.0
			test["SHERU"] = car],
		[20.1, func():
			cam.current = false
			fr.rig.cam.current = true],
		[23.0, func(): _log("after ram"); cam.current = true; _shot(test.G, "rear")],
		[26.0, func(): _shot(test.SHERU, "front"); _log("end")],
		[29.0, func(): print("[dmg] DONE")],
	]
	if step < steps.size() and t >= steps[step][0]:
		steps[step][1].call()
		step += 1
	if t > 20.0 and t < 23.0:
		fr.controls.move = Vector2(0, -1)
	elif t >= 23.0:
		fr.controls.move = Vector2.ZERO
