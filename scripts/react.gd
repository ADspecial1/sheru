extends Node
## REACT: how people take what Sheru does. Punched, shoved, run over, shot at, or just seeing him after he did it.
## Passers-by (traffic.gd) and villagers (villages.gd): stagger, then hit back (the brave) or run; 3 punches = knocked out,
## up again later. People at a post (vendors, bazaar keepers, beach strollers): down, up, duck, back to their post.
## Teen 13+: no blood, everybody gets up. Children, family and the Singh Niwas staff are never touched.
## Test: `-- --screen=freeroam --rich --demo=people` (people_check.gd).

const BRAVE := 0.4
const KO_HITS := 3

var fr
var posted: Array = []     # [{node, ap, clip, home, out, down}]
var terror := 0.0          # seconds people still remember what he did: they run when he comes near
var _scan := 0.0


func setup(f) -> void:
	fr = f
	fr.player.punched.connect(_on_punch)
	_collect.call_deferred()


func _collect() -> void:
	for id in fr.guns.vendors._npc:
		if not fr.guns.vendors.KID_SCALE.has(id):
			posted.append({"node": fr.guns.vendors._npc[id], "ap": Beast.anim(fr.guns.vendors._npc[id])})
	posted.append_array(fr.bazaar._keepers)
	posted.append_array(fr.coast._walkers)


# ---------------------------------------------------------------- who
func _owner_of(n: Node3D) -> Array:   # [traffic / villages, dict] or []
	for w in fr.traffic.walkers:
		if w["node"] == n:
			return [fr.traffic, w]
	for v in fr.villages.npcs:
		if v["node"] == n:
			return [fr.villages, v]
	return []


func targets() -> Array:
	return posted.filter(func(q): return q["node"].is_visible_in_tree() and q.get("down", 0.0) <= 0.0).map(func(q): return q["node"])


func everyone() -> Array:
	return fr.traffic.targets() + fr.villages.targets() + targets()


## The ones swinging at Sheru: his bodyguards step in (sena._target).
func fighters() -> Array:
	return (fr.traffic.walkers + fr.villages.npcs).filter(func(d): return d.get("mad", 0.0) > 0.0 and d["node"] != null and d.get("down", 0.0) <= 0.0)


## Is this spot under the car Sheru drives?
func under_car(p: Vector3) -> bool:
	if not fr.driving or absf(fr.car.speed) < 4.0:
		return false
	var l: Vector3 = fr.car.global_transform.affine_inverse() * p
	return absf(l.x) < fr.car.spec["wid"] / 2.0 + 0.45 and absf(l.z) < fr.car.spec["len"] / 2.0 + 0.7 and absf(l.y) < 2.5


# ---------------------------------------------------------------- what he does
func _on_punch(at: Vector3, dir: Vector3) -> void:
	var best: Node3D = null
	var bd := 1.9
	for n: Node3D in everyone():
		var d := Vector2(n.global_position.x - at.x, n.global_position.z - at.z).length()
		if d < bd and absf(n.global_position.y - fr.player.global_position.y) < 2.0:
			bd = d
			best = n
	if best:
		strike(best, dir)
		fr.street.add_heat(0.3, 2.0)


func strike(n: Node3D, dir: Vector3) -> void:
	terror = 20.0
	var o := _owner_of(n)
	if o.is_empty():
		knock(n, dir)
		return
	var d: Dictionary = o[1]
	d["hurt"] = d.get("hurt", 0) + 1
	if d["hurt"] >= KO_HITS:
		d["hurt"] = 0
		d["mad"] = 0.0
		o[0].knock(n, dir)
		throw(n, dir, 1.2)
	else:
		if not d.has("brave"):
			d["brave"] = randf() < BRAVE
		if d["brave"]:
			d["mad"] = 14.0
			d["hp"] = 1
			d["away"] = true
			d["flee"] = 0.0
		_stagger(d, dir)
		Audio.sfx("hit_light", -2.0)
	fr.rig.shake = maxf(fr.rig.shake, 0.12)
	_scare(n.global_position - dir, 13.0)


func _stagger(d: Dictionary, dir: Vector3) -> void:
	d["stun"] = 0.45
	d["away"] = true   # villages.gd: off his path until he has walked back
	if d["ap"]:
		d["ap"].play("hit_light", 0.08)
		d["ap"].speed_scale = 1.0
	throw(d["node"], dir, 0.4)


## A guard's fist (sena._land).
func ally_strike(d: Dictionary, _n := 1) -> void:
	if d["node"] != null:
		strike(d["node"], (d["node"].global_position - fr.player.global_position).normalized())


## Off his feet along dir, stopped by walls.
func throw(n: Node3D, dir: Vector3, dist: float) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	var to: Vector3 = fr._guard_clear(n.global_position, n.global_position + dir.normalized() * dist)
	to.y = n.global_position.y
	n.create_tween().tween_property(n, "global_position", to, 0.1 + dist * 0.09).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _run_over(n: Node3D) -> void:
	var v: float = absf(fr.car.speed)
	var dir: Vector3 = -fr.car.global_transform.basis.z * signf(fr.car.speed)
	var side: Vector3 = n.global_position - fr.car.global_position
	dir = (dir + side.normalized() * 0.5).normalized()
	terror = 25.0
	var o := _owner_of(n)
	if v < 8.0 and not o.is_empty():   # a nudge: he stumbles off
		if o[1].get("stun", 0.0) <= 0.0:
			_stagger(o[1], dir)
			Audio.sfx("hit_light", -4.0)
			_scare(fr.car.global_position, 8.0)
		return
	if o.is_empty():
		knock(n, dir)
	else:
		o[1]["mad"] = 0.0
		o[0].knock(n, dir)
	throw(n, dir, clampf(v * 0.16, 1.5, 5.0))
	fr.car.speed *= 0.93
	fr.car.damage(0.01, n.global_position + Vector3.UP, -dir)
	fr.rig.shake = maxf(fr.rig.shake, 0.25)
	Audio.sfx("hit_heavy", 0.0)
	fr.street.add_heat(0.6, 3.0)
	_scare(n.global_position, 22.0)


func _scare(at: Vector3, r: float) -> void:
	fr.traffic.panic(at, r)
	fr.villages.panic(at, r)
	panic(at, r)


# ---------------------------------------------------------------- people at a post
func panic(at: Vector3, r: float) -> void:
	for q in posted:
		if q["node"].global_position.distance_to(at) < r and q.get("down", 0.0) <= 0.0:
			_out(q, 5.0)


func _out(q: Dictionary, secs: float) -> void:
	if q.get("out", 0.0) <= 0.0 and q["ap"]:
		q["clip"] = q["ap"].current_animation
		q["home"] = q["node"].global_position
	q["out"] = maxf(q.get("out", 0.0), secs)


func knock(n: Node3D, dir: Vector3) -> bool:
	for q in posted:
		if q["node"] == n:
			if q.get("down", 0.0) > 0.0 or q["ap"] == null:
				return true
			_out(q, 9.0)
			q["down"] = 5.0
			q["ap"].play("knockdown", 0.1)
			q["ap"].queue("ko")
			throw(n, dir, 0.8)
			Audio.sfx("hit_heavy", -4.0)
			return true
	return false


func _post_tick(q: Dictionary, delta: float) -> void:
	q["out"] -= delta
	var ap: AnimationPlayer = q["ap"]
	if q.get("down", 0.0) > 0.0:
		var was: float = q["down"]
		q["down"] = was - delta
		if was > 1.4 and q["down"] <= 1.4:
			ap.play("getup", 0.2)
		return
	if q["out"] <= 0.0:
		q["node"].create_tween().tween_property(q["node"], "global_position", q["home"], 0.4)
		if q["clip"] != "":
			ap.play(q["clip"], 0.3)
	elif ap.current_animation != "block" and ap.current_animation != "getup":
		ap.play("block", 0.2)   # hands over the head
		ap.speed_scale = 1.0


# ---------------------------------------------------------------- walkers + villagers: hurt / angry
## Called first by traffic._scared and villages._scared. True = this handled him for the frame.
func step(d: Dictionary, owner: Node, delta: float) -> bool:
	if d.get("down", 0.0) > 0.0:
		return false
	if d.get("stun", 0.0) > 0.0:
		d["stun"] -= delta
		if d["stun"] <= 0.0 and d.get("mad", 0.0) <= 0.0:
			owner.panic(fr.player.global_position, 0.0, d["node"])
		return true
	if d.get("mad", 0.0) <= 0.0:
		return false
	d["mad"] -= delta
	d["cd"] = d.get("cd", 0.0) - delta
	d["swing"] = d.get("swing", 0.0) - delta
	var n: Node3D = d["node"]
	var to: Vector3 = fr.player.global_position - n.global_position
	to.y = 0.0
	var dist := to.length()
	if fr.driving or fr.player.swimming or dist > 25.0 or fr.guns.aiming or fr.guns.hot > 0.0 or d["mad"] <= 0.0:   # not worth it any more
		d["mad"] = 0.0
		owner.panic(fr.player.global_position, 0.0, n)
		return true
	n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 10.0))
	if d["swing"] > 0.0:
		return true
	if dist > 1.5:
		var go: Vector3 = n.global_position + to / dist * minf(4.8 * delta, dist - 1.4)
		if fr._guard_clear(n.global_position, n.global_position + to / dist * 0.9).distance_to(n.global_position) > 0.6 and fr.stand(n, go, delta):
			Beast.gait(d["ap"], 4.8)
		else:
			_clip(d["ap"], "stand")
	elif d["cd"] <= 0.0:
		d["cd"] = randf_range(1.1, 1.8)
		d["swing"] = 0.5
		d["ap"].play(["punch1", "punch2", "kick"].pick_random(), 0.1)
		d["ap"].speed_scale = 1.0
		get_tree().create_timer(0.25, false).timeout.connect(func():
			if d["node"] != null and d.get("mad", 0.0) > 0.0 and d.get("stun", 0.0) <= 0.0 \
					and d["node"].global_position.distance_to(fr.player.global_position) < 2.2:
				fr.street._hurt(0.035))
	else:
		_clip(d["ap"], "stand")
	return true


func _clip(ap: AnimationPlayer, c: String) -> void:
	if ap and ap.current_animation != c:
		ap.play(c, 0.2)
		ap.speed_scale = 1.0


func _process(delta: float) -> void:
	for q in posted:
		if q.get("out", 0.0) > 0.0:
			_post_tick(q, delta)
	terror = maxf(0.0, terror - delta)
	if fr.driving and absf(fr.car.speed) > 4.0:
		for n: Node3D in everyone():
			if under_car(n.global_position):
				_run_over(n)
		if absf(fr.car.speed) > 8.0:
			_foes_under()
		return
	_scan -= delta
	if _scan > 0.0 or fr.driving:
		return
	_scan = 0.3
	var me: Vector3 = fr.player.global_position
	if fr.guns.aiming:   # a gun in his hands
		_scare(me, 12.0)
	elif terror > 0.0:
		_scare(me, 7.0)
	if Vector2(fr.player.velocity.x, fr.player.velocity.z).length() > 7.0:   # sprinting into somebody
		for n: Node3D in fr.traffic.targets() + fr.villages.targets():
			var o: Vector3 = n.global_position - me
			if o.length() < 1.3:
				var w := _owner_of(n)
				if w[1].get("stun", 0.0) <= 0.0 and w[1].get("mad", 0.0) <= 0.0:
					_stagger(w[1], o)
					Audio.sfx("hit_light", -8.0)


## Story gangs under the wheels (street.gd does its own gangs and police).
func _foes_under() -> void:
	if fr.story == null:
		return
	for t in fr.story.rivals.thugs:
		if t["hp"] > 0 and under_car(t["node"].global_position):
			fr.story.rivals.hit(t, 99)
			throw(t["node"], -fr.car.global_transform.basis.z, 3.0)
			fr.guns._finish(t)
	for t in fr.story._thugs:
		if t["hp"] > 0 and under_car(t["node"].global_position):
			fr.story.hit(t, 99)
			throw(t["node"], -fr.car.global_transform.basis.z, 3.0)
