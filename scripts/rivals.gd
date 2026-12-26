extends Node
## G10 rival bosses. BHALU SARDAR (richest in the world, crazy power) > NAAGRAJ (Shapua's snake, one level down).
## While a rival is at war with Sheru (story `rival` step, saved in Game.story_progress["rival_<id>"]), his hit squad
## ambushes Sheru every few minutes anywhere outside Singh Niwas: thugs on foot run him down, rival cars chase and ram
## his car (wreck it and the crew jumps out). Beat them for a reward, or get 160 m away to lose them.
## Story `hunt` steps use the same squad, they follow Sheru until every thug is down (no escaping a mission).
## Thugs are plain animated models moved by hand, like story_runner's brawl (no physics, no navmesh).

const CarScript := preload("res://scripts/car.gd")
const LifeScript := preload("res://scripts/life.gd")
const R := {
	"naag":  {"gang": "SAAP GANG", "kind": "naag", "car": "traffic_suv", "hp": 3, "dmg": 0.05, "speed": 6.6,
		"scale": 1.0, "ram": 0.08, "reward": 100000, "col": Color(0.45, 1, 0.35),
		"yell": "NAAGRAJ'S SNAKES ARE HUNTING YOU!"},
	"bhalu": {"gang": "BHALU SENA", "kind": "bhalu", "car": "traffic_lux", "hp": 5, "dmg": 0.07, "speed": 7.4,
		"scale": 1.15, "ram": 0.12, "reward": 250000, "col": Color(1, 0.75, 0.25),
		"yell": "BHALU SARDAR SENT HIS ARMY!"},
}
const LOSE_DIST := 160.0
const SAFE := 120.0          # no ambush this close to Singh Niwas (0, 0, 0)
const MAX_HITTERS := 3       # only the 3 nearest thugs swing at once: tough, but it can be won

var fr
var who := ""                # squad owner ("" = no squad)
var ambush := false          # true = a free-roam ambush (can be escaped), false = a story hunt
var thugs: Array = []        # [{node, ap, hp, cd, t, boss}]
var cars: Array = []         # [{car, crew, ram_cd, boss: [name, hp] or []}]
var _ambush_t := 120.0
var _rot_t := 0.0


func setup(freeroam) -> void:
	fr = freeroam
	fr.player.punched.connect(_on_punch)


func at_war(id: String) -> bool:
	return int(Game.story_progress.get("rival_" + id, 0)) == 1


func war(id: String, on: bool) -> void:
	Game.story_progress["rival_" + id] = 1 if on else 2   # 2 = beaten for good
	if not "--auto" in Game.args():   # autoplay demos never touch the owner's save
		Game.save_game()
	_ambush_t = 120.0


## Thugs still standing + crews still in their cars.
func left() -> int:
	var n := 0
	for th in thugs:
		if th["hp"] > 0:
			n += 1
	for c in cars:
		n += c["crew"]
	return n


func hunt(id: String, count: int, n_cars := 0, boss_name := "", boss_hp := 0, is_ambush := false) -> void:
	call_off()
	who = id
	ambush = is_ambush
	var me := _me()
	var drv: bool = fr.driving and fr.car.get_script() == CarScript
	for i in n_cars:
		_spawn_car(i)
	if drv and n_cars > 0:   # Sheru is driving: the foot soldiers ride in the cars and jump out when he stops
		cars[0]["crew"] += count
		if boss_name != "":
			cars[0]["boss"] = [boss_name, boss_hp]
	else:
		for i in count:
			var a := TAU * i / maxf(count, 1) + randf() * 0.5
			_spawn_thug(me + Vector3(cos(a), 0, sin(a)) * 30.0, i == 0 and boss_name != "", boss_name, boss_hp)
	var d: Dictionary = R[id]
	fr.controls.banner(d["gang"], d["yell"] + ("  •  FIGHT, OR RUN %d M TO LOSE THEM" % LOSE_DIST if ambush else ""), 3.2, 2)
	if Audio.voice("rv_%s_hunt_%d" % [id, randi_range(1, 3)]) <= 0.0:   # G15 takes; old bark until they exist
		Audio.voice("gang_panga")
	Input.vibrate_handheld(200)


func call_off() -> void:
	for th in thugs:
		(th["node"] as Node3D).queue_free()
	thugs.clear()
	for c in cars:
		(c["car"] as Node3D).queue_free()
	cars.clear()
	who = ""


func _process(delta: float) -> void:
	if who == "":
		_tick_ambush(delta)
		return
	if fr.story.wasted and fr.story.wasted.busy:
		return
	_update_cars(delta)
	_update_thugs(delta)
	if who == "" or not ambush:
		return   # a hit just WASTED Sheru (squad called off), or a story hunt: story_runner watches left()
	if left() == 0:
		var rw: int = R[who]["reward"]
		fr.money += rw
		fr.controls.banner("%s DOWN!" % R[who]["gang"], "+₹%s" % LifeScript._fmt(rw), 2.6)
		Audio.voice("gang_khatam")
		_finish()
	elif _nearest() > LOSE_DIST:
		fr.controls.notify("YOU LOST THEM!", 2.0)
		_finish()


func _finish() -> void:
	var dead := thugs.duplicate()
	thugs.clear()
	for th in dead:
		get_tree().create_timer(4.0).timeout.connect((th["node"] as Node3D).queue_free)
	for c in cars:
		(c["car"] as Node3D).queue_free()
	cars.clear()
	who = ""
	_ambush_t = randf_range(180.0, 300.0)


func _tick_ambush(delta: float) -> void:
	var id := "bhalu" if at_war("bhalu") else ("naag" if at_war("naag") else "")
	if id == "":
		return
	_ambush_t -= delta
	if _ambush_t > 0.0:
		return
	var me := _me()
	var blocked: bool = fr.story.running() or fr.street.jail_t > 0.0 or (fr.story.wasted and fr.story.wasted.busy) \
		or (fr.turf != null and fr.turf.war != null) or Vector2(me.x, me.z).length() < SAFE \
		or (fr.driving and fr.car.get_script() != CarScript) \
		or fr.get("_ad_wait") >= 0.0   # boat / heli, or an AD BREAK notice is up: wait (shops/phone pause the tree)
	if blocked:
		_ambush_t = 20.0
		return
	if id == "bhalu":
		hunt(id, 5, 2, "BHALU KA SHER KHAN", 6, true)
	else:
		hunt(id, 4, 1, "SAAP SIPAHI", 4, true)


func _me() -> Vector3:
	return fr.car.global_position if fr.driving else fr.player.global_position


func _nearest() -> float:
	var me := _me()
	var best := 1e9
	for th in thugs:
		if th["hp"] > 0:
			best = minf(best, me.distance_to(th["node"].global_position))
	for c in cars:
		best = minf(best, me.distance_to(c["car"].global_position))
	return best


func _ground(p: Vector3) -> float:
	return fr.terrain.lift(p.x, p.z) if fr.terrain else 0.0


# ---------------------------------------------------------------- thugs
func _spawn_thug(at: Vector3, boss: bool, boss_name: String, boss_hp: int) -> void:
	var d: Dictionary = R[who]
	var n := Beast.glb(d["kind"])
	if n == null:
		return
	n.scale = Vector3.ONE * (d["scale"] * (1.25 if boss else 1.0))
	n.position = Vector3(at.x, _ground(at), at.z)
	if boss:   # only the leader is named (the banner already says which gang)
		var l := Label3D.new()
		l.text = boss_name
		l.font_size = 48
		l.outline_size = 10
		l.modulate = d["col"]
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position.y = 2.9
		n.add_child(l)
	fr.add_child(n)
	var ap := Beast.anim(n)
	if ap:
		ap.play("run")
	thugs.append({"node": n, "ap": ap, "hp": boss_hp if boss else d["hp"], "cd": randf(), "t": 0.0, "boss": boss, "slot": thugs.size(), "ring": randf_range(0.0, 1.5)})


func _update_thugs(delta: float) -> void:
	var d: Dictionary = R[who]
	var me: Vector3 = fr.player.global_position
	_rot_t += delta
	var live := thugs.filter(func(t): return t["hp"] > 0)
	live.sort_custom(func(a, b): return a["slot"] < b["slot"])
	var n_live := live.size()
	var turn := int(_rot_t / 4.0)   # every 4 s the next pair steps in (the others circle and taunt)
	for i in n_live:
		var th: Dictionary = live[i]
		var n: Node3D = th["node"]
		var ap: AnimationPlayer = th["ap"]
		th["cd"] -= delta
		th["t"] -= delta
		var face := me - n.global_position
		face.y = 0.0
		var dme := face.length()
		if not ambush and dme > 70.0:   # story hunt: they never lose the trail
			n.global_position = me - face / dme * 40.0
			continue
		n.rotation.y = atan2(-face.x, -face.z)
		if th["t"] > 0.0:
			continue
		var attacker := posmod(i - turn, n_live) < MAX_HITTERS
		var goal: Vector3
		if attacker:   # close in from the side it is already on
			goal = me - face / maxf(dme, 0.01) * 1.25
		else:          # its own spot on a slowly turning ring, 2.5-4 m out, with a fixed personal offset
			var a: float = th["slot"] * 2.4 + _rot_t * 0.25
			goal = me + Vector3(cos(a), 0, sin(a)) * (2.5 + th["ring"])
		var to := goal - n.global_position
		to.y = 0.0
		for o in live:   # separation: bodies never overlap
			if o != th:
				var aw: Vector3 = n.global_position - o["node"].global_position
				aw.y = 0.0
				var l := aw.length()
				if l < 1.1 and l > 0.001:
					to += aw / l * (1.1 - l) * 3.0
		var dist := to.length()
		var ally: Node3D = fr.sena.ally_near(n.global_position, 3.0) if fr.sena and th["cd"] <= 0.0 and dme > 1.9 else null
		if ally:   # a bodyguard in reach gets it
			th["cd"] = 1.1 + randf() * 0.6
			th["t"] = 0.5
			var fa := ally.global_position - n.global_position
			n.rotation.y = atan2(-fa.x, -fa.z)
			if ap:
				ap.play("punch1" if randf() < 0.6 else "kick", 0.1)
			for k in (2 if who == "bhalu" else 1):
				fr.sena.ally_hit(ally)
		elif attacker and dme < 1.9 and th["cd"] <= 0.0 and not fr.driving:
			th["cd"] = 1.4 + randf() * 0.7
			th["t"] = 0.5
			if ap:
				ap.play("punch1" if randf() < 0.6 else "kick", 0.1)
			fr.street._hurt(d["dmg"] * (1.6 if th["boss"] else 1.0))
		elif dist > 0.3:
			var p := n.global_position + to / dist * minf(d["speed"] * (1.0 if attacker or dme > 5.0 else 0.45) * delta, dist)
			fr.stand(n, p, delta)
			n.rotation.y = atan2(-to.x, -to.z)   # look where you walk: circling while facing Sheru was a sideways / backwards glide
			Beast.gait(ap, d["speed"] * (1.0 if attacker or dme > 5.0 else 0.45))
		elif ap and not ap.current_animation in ["stand", "roar"]:
			ap.play("roar" if randf() < 0.3 and ap.has_animation("roar") else "stand", 0.2)   # taunt from the ring
			ap.speed_scale = 1.0
		elif ap and ap.current_animation == "roar" and not ap.is_playing():
			ap.play("stand", 0.2)


func _on_punch(hit_pos: Vector3, _fwd: Vector3) -> void:
	var best = null   # one punch = one thug (the nearest in reach), so a crowd is a real fight
	var bd := 2.2
	for t in thugs:
		var tn: Node3D = t["node"]
		var dd := Vector2(hit_pos.x - tn.global_position.x, hit_pos.z - tn.global_position.z).length()
		if t["hp"] > 0 and dd < bd:
			best = t
			bd = dd
	if best != null:
		hit(best)


func hit(best: Dictionary, n := 1) -> void:
	best["hp"] -= n
	best["t"] = 0.4
	fr.rig.shake = 0.15
	Audio.sfx("hit_heavy", -2.0)
	var ap: AnimationPlayer = best["ap"]
	if ap:
		ap.play("knockdown" if best["hp"] <= 0 else "hit_heavy", 0.1)
		if best["hp"] <= 0:
			ap.queue("ko")


# ---------------------------------------------------------------- cars
func _spawn_car(i: int) -> void:
	var c := CharacterBody3D.new()
	c.set_script(CarScript)
	c.kind = R[who]["car"]
	var me := _me()
	var back: Vector3 = fr.car.global_transform.basis.z if fr.driving else Vector3(randf() - 0.5, 0, randf() - 0.5).normalized()
	var at := me + back * (60.0 + i * 12.0) + Vector3(back.z, 0, -back.x) * (i * 4.0)
	c.position = Vector3(at.x, _ground(at) + 0.8, at.z)
	c.chase = fr.car if fr.driving else fr.player
	c.chase_top = 40.0 if who == "naag" else 48.0
	fr.add_child(c)
	c.look_at(Vector3(me.x, c.position.y, me.z), Vector3.UP)
	var l := Label3D.new()
	l.text = R[who]["gang"]
	l.font_size = 40
	l.outline_size = 10
	l.modulate = R[who]["col"]
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.8
	c.add_child(l)
	fr.rig.exclude(c)
	cars.append({"car": c, "crew": 2, "ram_cd": 0.0, "boss": []})


func _update_cars(delta: float) -> void:
	var me := _me()
	for cd in cars.duplicate():
		var c = cd["car"]
		cd["ram_cd"] -= delta
		if c.global_position.distance_to(me) > 300.0:   # phone budget: no rival car beyond 300 m
			if cd["crew"] > 0 and not ambush:   # story hunt: the convoy catches up again behind Sheru
				var back: Vector3 = fr.car.global_transform.basis.z if fr.driving else Vector3.BACK
				var at := me + back * 70.0
				c.global_position = Vector3(at.x, _ground(at) + 0.8, at.z)
				c.reset_physics_interpolation()
			else:
				cars.erase(cd)
				c.queue_free()
			continue
		if c.wrecked:
			cd["crew"] = 0   # blown up with the crew: they're out of the fight
			continue
		c.chase = fr.car if fr.driving else fr.player
		var d: float = c.global_position.distance_to(me)
		if fr.driving and d < 5.0 and cd["ram_cd"] <= 0.0 and not fr.car.wrecked:   # RAM!
			cd["ram_cd"] = 1.2
			fr.car.damage(R[who]["ram"])
			fr.car.bump((me - c.global_position).normalized() * 6.0, randf_range(-2.0, 2.0))
			fr.rig.shake = maxf(fr.rig.shake, 0.35)
			Audio.sfx("hit_heavy", 0.0)
		elif not fr.driving and d < 30.0 and cd["crew"] > 0:   # Sheru on foot: the crew jumps out
			c.chase = null
			for k in cd["crew"]:
				var b: Array = cd["boss"] if k == 0 else []
				_spawn_thug(c.global_position + c.global_transform.basis.x * (2.2 if k % 2 == 0 else -2.2) + c.global_transform.basis.z * (k / 2) * 1.5,
					b.size() > 0, b[0] if b.size() > 0 else "", b[1] if b.size() > 0 else 0)
			cd["crew"] = 0
