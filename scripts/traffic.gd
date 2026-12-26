extends Node3D
## G4 LIVING STREETS (city): pavement crowds, a vendor crowd at SHERU CHOWK, real cows parked in the road (traffic
## queues + honks), extra AI autos, and Diwali nights (diyas, string lights, rangoli, sparklers, fireworks).
## A child of freeroam.gd (setup(fr) after _spawn_traffic); runs on its own _process, so freeroam needs 2 lines.
## Phone budget: walkers are a pool recycled round Sheru (Beast models, culled at Beast.vis_range); Diwali dressing is
## one MultiMesh per road (culled per road); fireworks are tweened dots, freed after 2.6 s. Lights: emission only,
## except one fading flash per firework (env-art keeps the 8 pooled street OmniLights).

const WALKER_KINDS := ["jackal", "hyena", "leopard", "bhalu", "rhino", "panther"]   # never the hero or his family
const TINTS := [Color(1.5, 1.22, 0.95), Color(0.9, 1.05, 1.25), Color(1.05, 1.2, 0.95), Color(1.35, 1.0, 0.95), Color(1.4, 1.38, 1.3), Color(0.8, 0.78, 0.8),
	Color(1.0, 1.0, 1.0)]   # muted albedo multipliers (khaki, slate, olive, rust, cream, charcoal, as is)
## String-light bulbs: round, camera-facing, gone within 4 m of the camera (they filled the screen).
const BULB := """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
varying float d;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	d = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	if (r > 1.0 || d < 4.0) { discard; }
	ALBEDO = mix(vec3(1.0, 0.95, 0.85), COLOR.rgb, smoothstep(0.0, 0.45, r)) * 1.25;
}"""
const POOL := 28           # 22 pavement walkers (groups of 3) + 6 for the chowk crowd
const CHOWK_N := 6
const NEAR := 10.0         # respawn ring round Sheru (m)
const FAR := 60.0
const WALK_SPEED := 1.3
const SIDEWALK := 7.2      # from road centre (ROAD_W 11 → kerb at 5.5)
const COWS := 5
const AUTOS := 8
const HONK_R := 70.0
const DRESS_R := 160.0     # Diwali dressing: only roads this close to the city centre (the busy part)
const CHOWK := Vector3(26, 0, 96)   # = vendors.gd CHOWK
const BAZAAR := Vector3(-330, 0, 200)   # = bazaar.gd C (G22 GHANTA GHAR CHOWK)

var fr: Node3D
var walkers: Array = []    # [{node, ap, a, b, t, len, talk, dodge, kid, lead, off, chowk, spark}]
var cows: Array = []       # [{body, ap, home, axis, t, anim}]
var rng := RandomNumberGenerator.new()
var _horn: Array = []      # AudioStreamPlayer3D pool
var _honk_cd := 0.0
var _car_cd := {}          # car → seconds until it may honk again
var _night := false
var _dress: Array = []     # Diwali MultiMeshInstance3Ds
var _fw_t := 1.0
var _spark_mat: StandardMaterial3D
var _umb_mesh: Array = []  # G20 umbrellas: [canopy, handle] shared by every walker
var _umb_mats: Array = []  # 4 shared colours: mostly black, a few desi maroon / navy / mustard
var _rain := false


func setup(f: Node3D) -> void:
	fr = f
	rng.seed = 4242
	for i in 3:
		var h := AudioStreamPlayer3D.new()
		h.stream = load("res://assets/audio/sfx/horn.ogg")
		h.unit_size = 12.0
		h.max_distance = HONK_R
		h.volume_db = -6.0
		add_child(h)
		_horn.append(h)
	for i in COWS:
		_cow(i)
	for i in AUTOS:
		_auto(i)
	for i in 3:    # city buses: few, slow, on the long avenues
		_auto(i, "bus")
	for i in 10:   # scooters everywhere
		_auto(i, "scooter")
	for i in 4:    # cycle-rickshaws round SHERU CHOWK
		_auto(i, "cycle_rickshaw", preload("res://scripts/vendors.gd").CHOWK)


func _process(delta: float) -> void:
	var p: Vector3 = fr.car.global_position if fr.driving else fr.player.global_position
	var in_city: bool = maxf(absf(p.x), absf(p.z)) < fr.BLOCK * (fr.HALF_BLOCKS + 1) or p.distance_to(BAZAAR) < 80.0
	if walkers.is_empty() and in_city:
		for i in POOL:
			walkers.append(_walker(i))
		for w in walkers:
			_place(w, p)
	var rain: bool = fr.get("weather") != null and fr.weather.raining
	if rain != _rain:   # G20: umbrellas up / down
		_rain = rain
		for w in walkers:
			w["umb"].visible = rain
	for w in walkers:
		_walk(w, p, delta * (1.8 if rain else 1.0), in_city)   # rain: everyone hurries
	for c in cows:
		_cow_step(c, delta)
	_honks(p, delta)
	var night: bool = fr._sun.light_energy < 0.5
	if night != _night:
		_night = night
		_set_diwali(night)
	if _night and in_city:
		_fw_t -= delta
		if _fw_t <= 0.0:
			_fw_t = rng.randf_range(0.35, 1.1)
			_firework(p)


# ---------------------------------------------------------------- walkers
func _walker(i: int) -> Dictionary:
	var kid := i % 5 == 4 and i < POOL - CHOWK_N
	var m := Beast.glb(["jackal", "leopard"][i % 2] if kid else WALKER_KINDS[i % WALKER_KINDS.size()])
	add_child(m)
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame in _process: no tick stepping
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for si in mi.get_surface_override_material_count():
			var sm := mi.get_active_material(si) as ShaderMaterial   # Toon.apply made one per walker
			if sm:
				var base = sm.get_shader_parameter("albedo")
				sm.set_shader_parameter("albedo", (base if base != null else Color.WHITE) * TINTS[i % TINTS.size()])
	if kid:
		m.scale *= 0.6
	var g := i / 3   # groups of 3 walk together (leaders pick walk / shop-front chat / zebra crossing)
	var w := {"node": m, "ap": Beast.anim(m), "t": 0.0, "talk": false, "dodge": 0.0, "kid": kid,
		"lead": g * 3, "off": float(i % 3) * 0.9, "chowk": i >= POOL - CHOWK_N, "spark": null}
	if kid:
		var s := MeshInstance3D.new()   # Diwali sparkler (night only, emission only: no light)
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		s.mesh = sm
		if _spark_mat == null:
			_spark_mat = StandardMaterial3D.new()
			_spark_mat.albedo_color = Color(1, 0.9, 0.6)
			_spark_mat.emission_enabled = true
			_spark_mat.emission = Color(1, 0.85, 0.5)
			_spark_mat.emission_energy_multiplier = 16.0
			_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		s.material_override = _spark_mat
		s.position = Vector3(0.45, 1.9, -0.5)   # held out in front (model space, before the kid scale)
		s.visible = false
		m.add_child(s)
		w["spark"] = s
	w["umb"] = _umbrella(i)
	m.add_child(w["umb"])
	return w


## G20: held over the head, hidden until it rains. 2 extra draws per walker, only in the rain.
func _umbrella(i: int) -> Node3D:
	if _umb_mesh.is_empty():
		var c := CylinderMesh.new()   # flat cone canopy
		c.top_radius = 0.05
		c.bottom_radius = 0.8
		c.height = 0.32
		c.radial_segments = 8
		c.rings = 1
		var h := CylinderMesh.new()
		h.top_radius = 0.02
		h.bottom_radius = 0.02
		h.height = 1.1
		h.radial_segments = 4
		h.rings = 1
		_umb_mesh = [c, h]
		for col in [Color(0.06, 0.06, 0.07), Color(0.06, 0.06, 0.07), Color(0.45, 0.08, 0.1), Color(0.12, 0.16, 0.35), Color(0.75, 0.55, 0.12)]:
			var mt := StandardMaterial3D.new()
			mt.albedo_color = col
			mt.roughness = 0.35
			_umb_mats.append(mt)
	var u := Node3D.new()
	u.position = Vector3(0.25, 2.2, 0)   # model space (kids scale with the model)
	u.visible = _rain
	for k in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = _umb_mesh[k]
		mi.material_override = _umb_mats[i % _umb_mats.size()] if k == 0 else _umb_mats[0]
		mi.position.y = 0.0 if k == 0 else -0.55
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = Beast.vis_range
		u.add_child(mi)
	return u


## A random stretch of pavement 10-60 m from Sheru (never inside the Singh Niwas estate). Group mates follow their
## leader's route, a step to the side. Chowk walkers stand round the vendors when Sheru is near SHERU CHOWK.
func _place(w: Dictionary, p: Vector3) -> void:
	var n: Node3D = w["node"]
	for k in ["flee", "down", "mad", "stun", "hurt"]:
		w[k] = 0
	w.erase("brave")
	if w["chowk"]:
		var k: int = walkers.find(w) - (POOL - CHOWK_N)
		var ang := TAU * k / CHOWK_N + 0.3
		w["a"] = CHOWK + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(4.5, 7.0)
		w["b"] = w["a"]
		w["len"] = 1.0
		w["talk"] = true
		n.position = w["a"]
		n.rotation.y = atan2(n.position.x - CHOWK.x, n.position.z - CHOWK.z)   # face the chowk (Beast models face -Z)
		n.visible = p.distance_to(CHOWK) < FAR + 30.0
		_play(w["ap"], "talk" if k % 2 == 0 else "idle_casual")
		return
	if p.distance_to(BAZAAR) < 70.0:   # G22 GHANTA GHAR CHOWK: solo shoppers on rows round the clock tower or down MASALA GALI
		var a: Vector3
		var b: Vector3
		if rng.randf() < 0.35:   # the lane's walkable middle is |x| < 0.9 (spice tables + sacks either side)
			a = BAZAAR + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(24.0, 50.0))
			b = Vector3(a.x, 0, BAZAAR.z + rng.randf_range(24.0, 50.0))
		else:                    # rows at 6-14 m from the tower, never through it
			var r := rng.randf_range(6.0, 14.0) * (1.0 if rng.randf() < 0.5 else -1.0)
			var along_x := rng.randf() < 0.5
			a = BAZAAR + (Vector3(-14, 0, r) if along_x else Vector3(r, 0, -14))
			b = BAZAAR + (Vector3(14, 0, r) if along_x else Vector3(r, 0, 14))
		w["talk"] = rng.randf() < 0.2
		if w["talk"]:
			b = a
		w["a"] = a
		w["b"] = b
		w["len"] = maxf(a.distance_to(b), 1.0)
		w["t"] = rng.randf() * 20.0
		_start(w)
		return
	var lead: Dictionary = walkers[w["lead"]]
	if lead != w and lead.has("a") and lead["node"].visible:   # follow the group leader
		var side: Vector3 = (lead["b"] - lead["a"]).normalized().cross(Vector3.UP)
		w["a"] = lead["a"]   # both sides blocked by a building: in line behind the leader (the time lag spaces them)
		w["b"] = lead["b"]
		for sgn in [1.0, -1.0]:   # beside the leader, on whichever side has no wall
			var o: Vector3 = side * w["off"] * sgn
			if not _blocked(lead["a"] + o, lead["b"] + o):
				w["a"] = lead["a"] + o
				w["b"] = lead["b"] + o
				break
		w["len"] = lead["len"]
		w["t"] = lead["t"] - w["off"] * 0.4
		w["talk"] = lead["talk"]
		_start(w)
		return
	var kind := rng.randf()   # 0.6 walk the pavement, 0.25 chat at a shop front, 0.15 cross at a zebra
	for tries in 20:
		var along_x := rng.randf() < 0.5
		var k := roundi((((p.z if along_x else p.x) / fr.BLOCK) - 0.5) + rng.randi_range(-1, 1))
		var road: float = fr._road_coord(clampi(k, -fr.HALF_BLOCKS - 1, fr.HALF_BLOCKS))
		var side := SIDEWALK * (1.0 if rng.randf() < 0.5 else -1.0)
		var s := (p.x if along_x else p.z) + rng.randf_range(-FAR, FAR)
		var a := Vector3(s, 0, road + side) if along_x else Vector3(road + side, 0, s)
		var d := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
		var b := a + d * rng.randf_range(14.0, 30.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		var dist := Vector2(a.x - p.x, a.z - p.z).length()
		if dist < NEAR or dist > FAR or fr._in_estate(a) or fr._in_estate(b):
			continue
		if kind > 0.85:   # cross the road at the zebra before the next junction
			var j: float = fr._road_coord(roundi(s / fr.BLOCK - 0.5)) + 8.0 * signf(s - fr._road_coord(roundi(s / fr.BLOCK - 0.5)))
			a = Vector3(j, 0, road + side) if along_x else Vector3(road + side, 0, j)
			b = Vector3(j, 0, road - side) if along_x else Vector3(road - side, 0, j)
		w["talk"] = kind > 0.6 and kind <= 0.85
		if w["talk"]:   # shop front: against the facades
			a += (Vector3(0, 0, signf(side)) if along_x else Vector3(signf(side), 0, 0)) * 2.0
			b = a
		if _blocked(a, b):   # a shop/stall/building on the spot or the path: pick another (they stood/walked inside walls)
			continue
		w["a"] = a
		w["b"] = b
		w["len"] = maxf(a.distance_to(b), 1.0)
		w["t"] = rng.randf() * 10.0
		_start(w)
		return
	n.visible = false


func _start(w: Dictionary) -> void:
	var n: Node3D = w["node"]
	n.position = (w["a"] as Vector3).lerp(w["b"], pingpong(w["t"] * WALK_SPEED / w["len"], 1.0))
	n.visible = true
	if w["talk"]:   # chatting: face the group's middle
		n.rotation.y = float(walkers.find(w) % 3) * TAU / 3.0
	_play(w["ap"], "talk" if w["talk"] else "walk")


## Grown-ups on the street a bullet can touch.
func targets() -> Array:
	return walkers.filter(func(w): return not w["kid"] and w["node"].visible and w.get("down", 0.0) <= 0.0).map(func(w): return w["node"])


## Everybody within r of `at` (or just `one`) runs away from it.
func panic(at: Vector3, r: float, one: Node3D = null) -> void:
	for w in walkers:
		var n: Node3D = w["node"]
		if n.visible and w.get("mad", 0.0) <= 0.0 and (n == one or n.position.distance_to(at) < r):
			w["from"] = at
			if w.get("flee", 0.0) <= 0.0:
				w["turn"] = 0.0
			w["flee"] = rng.randf_range(6.0, 9.0)


## Knocked out (no blood), up again after a few seconds, then off. False = not one of ours.
func knock(n: Node3D, dir: Vector3) -> bool:
	for w in walkers:
		if w["node"] == n:
			if w["kid"] or w.get("down", 0.0) > 0.0:
				return true
			w["down"] = 7.0
			w["from"] = n.position - dir.normalized() * 4.0
			w["flee"] = 7.0
			w["turn"] = 0.0
			_play(w["ap"], "knockdown")
			(w["ap"] as AnimationPlayer).queue("ko")
			Audio.sfx("hit_heavy", -4.0)
			return true
	return false


## True while this one is on the ground or running for it.
func _scared(w: Dictionary, p: Vector3, delta: float) -> bool:
	var n: Node3D = w["node"]
	if fr.react.step(w, self, delta):   # hurt, or swinging back
		return true
	if w.get("down", 0.0) > 0.0:
		var was: float = w["down"]
		w["down"] -= delta
		if was > 1.4 and w["down"] <= 1.4:
			_play(w["ap"], "getup")
		return true
	if w.get("flee", 0.0) <= 0.0:
		return false
	w["flee"] -= delta
	w["turn"] -= delta
	if w["turn"] <= 0.0:   # pick a clear way, roughly straight away from the shots
		w["turn"] = 0.5
		var away: Vector3 = n.position - w["from"]
		away.y = 0.0
		away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
		w["dir"] = Vector3.ZERO
		for a in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8]:
			var d: Vector3 = away.rotated(Vector3.UP, a + rng.randf_range(-0.15, 0.15))
			if not _solid(n.position + d * 1.5) and not _solid(n.position + d * 3.5):
				w["dir"] = d
				break
	var go: Vector3 = w["dir"]
	if go == Vector3.ZERO:   # cornered: hands over the head
		_play(w["ap"], "block")
	else:
		if not fr.stand(n, n.position + go * (4.6 if w["kid"] else 5.6) * delta, delta):
			w["turn"] = 0.0   # the water's edge: another way
		n.rotation.y = lerp_angle(n.rotation.y, atan2(-go.x, -go.z), minf(1.0, delta * 10.0))
		Beast.gait(w["ap"], 5.6)
	if w["flee"] <= 0.0:
		_place(w, p)   # a new face somewhere down the road
	return true


func _walk(w: Dictionary, p: Vector3, delta: float, in_city: bool) -> void:
	var n: Node3D = w["node"]
	if w["spark"]:
		w["spark"].visible = _night and n.visible
		if _night:
			w["spark"].scale = Vector3.ONE * rng.randf_range(0.7, 1.4)   # crackle
	if not in_city:
		n.visible = false
		return
	if n.visible and _scared(w, p, delta):
		return
	if w["chowk"]:
		if n.visible != (p.distance_to(CHOWK) < FAR + 30.0):
			_place(w, p)
		return
	if not n.visible or Vector2(n.position.x - p.x, n.position.z - p.z).length() > FAR + 15.0:
		_place(w, p)
		return
	if w["dodge"] > 0.0:   # jumped clear of a car
		w["dodge"] -= delta
		if w["dodge"] <= 0.0:
			_play(w["ap"], "talk" if w["talk"] else "walk")
		return
	var near: bool = fr.driving and absf(fr.car.speed) > 8.0 and n.position.distance_to(fr.car.global_position) < 6.0
	if not near:
		w["froze"] = 0
	elif w.get("froze", 0) == 0:   # half of them jump clear, the others see it too late (children always jump)
		w["froze"] = 1 if w["kid"] or rng.randf() < 0.5 else 2
	if near and w["froze"] == 1:
		w["dodge"] = 0.9
		_play(w["ap"], "dodge")
		var away: Vector3 = n.position - fr.car.global_position
		away.y = 0.0
		n.position += away.normalized() * 1.2
		return
	if w["talk"]:
		return
	w["t"] += delta
	var at: Vector3 = (w["a"] as Vector3).lerp(w["b"], pingpong(w["t"] * WALK_SPEED / w["len"], 1.0))
	var dir := at - n.position
	if dir.length() > 0.001:
		n.rotation.y = atan2(-dir.x, -dir.z)   # Beast models face -Z (was +Z: everyone walked backwards = "moonwalk")
	n.position = at


var _pq: PhysicsPointQueryParameters3D


## True when any point every 2 m from a to b (ends included) is inside static geometry. Once per placement.
func _blocked(a: Vector3, b: Vector3) -> bool:
	var steps := maxi(1, ceili(a.distance_to(b) / 2.0))
	for i in steps + 1:
		if _solid(a.lerp(b, float(i) / steps)):
			return true
	return false


## True when a point at chest height is inside static world geometry (buildings, stalls, walls).
func _solid(at: Vector3) -> bool:
	if _pq == null:
		_pq = PhysicsPointQueryParameters3D.new()
		_pq.collision_mask = 1
	_pq.position = Vector3(at.x, at.y + 1.0, at.z)
	for h in get_world_3d().direct_space_state.intersect_point(_pq, 4):
		if h["collider"] is StaticBody3D:
			return true
	return false


func _play(ap: AnimationPlayer, nm: String) -> void:
	if nm == "walk":
		Beast.gait(ap, WALK_SPEED)
	elif ap and ap.has_animation(nm):
		ap.play(nm, 0.2)
		ap.speed_scale = 1.0


# ---------------------------------------------------------------- cows + autos
## A real cow (house session's assets/world/animals/cow.glb) parked in a city lane: solid (layer 1), so AI traffic
## brakes, queues and honks; every 40 s it gets up and ambles to the other lane.
func _cow(i: int) -> void:
	var along_x := i % 2 == 0
	var road: float = fr._road_coord(rng.randi_range(-fr.HALF_BLOCKS, fr.HALF_BLOCKS - 1))
	while absf(road) < 30.0:
		road = fr._road_coord(rng.randi_range(-fr.HALF_BLOCKS, fr.HALF_BLOCKS - 1))
	var s := rng.randf_range(-fr.BLOCK * (fr.HALF_BLOCKS - 1), fr.BLOCK * (fr.HALF_BLOCKS - 1))
	var home := Vector3(s, 0, road) if along_x else Vector3(road, 0, s)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.9, 1.6, 2.6)
	cs.shape = sh
	cs.position = Vector3(0, 0.8, 0)
	body.add_child(cs)
	var m: Node3D = load("res://assets/world/animals/cow.glb").instantiate()
	body.add_child(m)
	add_child(body)
	body.position = home
	var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
	cows.append({"body": body, "ap": ap, "home": home, "axis": Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0),
		"t": rng.randf() * 40.0, "anim": ""})


func _cow_step(c: Dictionary, delta: float) -> void:
	c["t"] += delta
	var cyc: float = fmod(c["t"], 40.0)   # 0-14 s lie in the lane, 14-20 amble to the far lane, 20-34 graze, 34-40 back
	var off := 0.0
	if cyc < 14.0:
		off = -2.6
	elif cyc < 20.0:
		off = lerpf(-2.6, 2.6, (cyc - 14.0) / 6.0)
	elif cyc < 34.0:
		off = 2.6
	else:
		off = lerpf(2.6, -2.6, (cyc - 34.0) / 6.0)
	var b: StaticBody3D = c["body"]
	b.position = c["home"] + c["axis"] * off
	var moving := (cyc >= 14.0 and cyc < 20.0) or cyc >= 34.0
	var face: Vector3 = c["axis"] * (1.0 if cyc < 20.0 else -1.0) if moving else Vector3(c["axis"].z, 0, c["axis"].x)
	b.rotation.y = atan2(-face.x, -face.z)
	var want := "Walk" if moving else ("Idle" if cyc < 14.0 else "Graze")
	if c["anim"] != want:
		c["anim"] = want
		c["ap"].play(want, 0.3)


## An AI auto-rickshaw (or bus / scooter / cycle-rickshaw) on a random city lane (India: keep left), like
## freeroam._spawn_traffic. `near` = start on the road closest to that point (cycle-rickshaws at the chowk).
func _auto(i: int, kind := "auto", near := Vector3.INF) -> void:
	var t := CharacterBody3D.new()
	t.set_script(load("res://scripts/car.gd"))
	t.kind = kind
	t.ai = true
	var road: float = fr._road_coord(rng.randi_range(-fr.HALF_BLOCKS - 1, fr.HALF_BLOCKS))
	while absf(road) < 30.0:
		road = fr._road_coord(rng.randi_range(-fr.HALF_BLOCKS - 1, fr.HALF_BLOCKS))
	var along := rng.randf_range(-fr.BLOCK * fr.HALF_BLOCKS, fr.BLOCK * fr.HALF_BLOCKS)
	if near != Vector3.INF:   # road through the block next to `near`, a few metres either side of it
		road = fr._road_coord(int(floor(((near.z if i % 2 == 0 else near.x) - fr.BLOCK * 0.5) / fr.BLOCK + 0.5)))
		along = (near.x if i % 2 == 0 else near.z) + rng.randf_range(-25.0, 25.0)
	t.wrap = fr.BLOCK * (fr.HALF_BLOCKS + 1)
	var dir := 1.0 if i % 4 < 2 else -1.0
	if i % 2 == 0:
		t.position = Vector3(along, 0.3, road - 2.6 * dir)
		t.rotation.y = -PI / 2 * dir
	else:
		t.position = Vector3(road - 2.6 * dir, 0.3, along)
		t.rotation.y = 0.0 if dir > 0 else PI
	fr.add_child(t)


# ---------------------------------------------------------------- horns
## AI cars stuck behind something (a cow, Sheru, a wreck) lean on the horn.
func _honks(p: Vector3, delta: float) -> void:
	_honk_cd -= delta
	for k in _car_cd.keys():
		_car_cd[k] -= delta
	if _honk_cd > 0.0:
		return
	for c in fr.get_tree().get_nodes_in_group("cars"):
		if not c.ai or c.wrecked or not c.visible or c._ray == null:
			continue
		if c.global_position.distance_to(p) > HONK_R or _car_cd.get(c, 0.0) > 0.0:
			continue
		if c._ray.is_colliding() and absf(c.speed) < 1.0 and c._wait > 0.7:
			var h: AudioStreamPlayer3D = _horn[0] if not _horn[0].playing else (_horn[1] if not _horn[1].playing else _horn[2])
			h.global_position = c.global_position
			h.pitch_scale = rng.randf_range(0.85, 1.2)
			h.play()
			_honk_n += 1
			_car_cd[c] = rng.randf_range(2.5, 4.5)
			_honk_cd = 0.6
			return


# ---------------------------------------------------------------- Diwali nights
## Per road near the centre: diyas on both kerbs, string lights slung across the road every 12 m, rangoli on the
## pavement. ponytail: every free-roam night is Diwali; add a festival calendar when there are other festivals.
func _set_diwali(on: bool) -> void:
	if _dress.is_empty() and on:
		for k in range(-fr.HALF_BLOCKS - 1, fr.HALF_BLOCKS + 1):
			var road: float = fr._road_coord(k)
			if absf(road) > DRESS_R:
				continue
			for along_x in [true, false]:
				_dress_road(road, along_x)
	for d in _dress:
		d.visible = on


func _dress_road(road: float, along_x: bool) -> void:
	var xf := func(s: float, side: float, y: float) -> Vector3:
		return Vector3(s, y, road + side) if along_x else Vector3(road + side, y, s)
	var diyas: Array = []
	var bulbs: Array = []   # [pos, colour]
	var rang: Array = []
	for n in int(2.0 * DRESS_R / 3.2):   # integer steps: an accumulated float missed most strings
		var s := -DRESS_R + n * 3.2
		var gap: float = absf(s - fr._road_coord(roundi(s / fr.BLOCK - 0.5)))   # distance to the nearest crossing road
		if gap > 11.0 and not fr._in_estate(xf.call(s, 0.0, 0.0)):   # junctions stay clear (ledge rows would hang in the air)
			for side in [-5.9, 5.9]:
				diyas.append([xf.call(s, side, 0.12), Color(1, 0.55, 0.12)])
			for side in [-9.6, 9.6]:   # a row of diyas on the first-floor ledges along the facades
				diyas.append([xf.call(s, side, 3.0), Color(1, 0.6, 0.15)])
				diyas.append([xf.call(s + 1.6, side, 3.0), Color(1, 0.6, 0.15)])
			if n % 2 == 0:   # a string of bulbs across the road, sagging 1.2 m
				for i in 21:
					var u := i / 20.0
					var col: Color = [Color(1, 0.75, 0.2), Color(1, 0.3, 0.5), Color(0.3, 1, 0.5), Color(0.4, 0.7, 1)][i % 4]
					bulbs.append([xf.call(s, lerpf(-9.4, 9.4, u), 6.5 - sin(u * PI) * 1.2), col])
			if n % 12 == 4:
				rang.append(xf.call(s + 3.0, 8.6, 0.03))
	_dress.append(_mm(diyas, Vector3(0.14, 0.12, 0.14), 6.0))
	var strings := _mm(bulbs, Vector3.ONE, 1.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.3)
	var bm := ShaderMaterial.new()
	bm.shader = Shader.new()
	bm.shader.code = BULB
	quad.material = bm
	strings.multimesh.mesh = quad
	_dress.append(strings)
	var petals: Array = []   # rangoli: two rings of coloured petals round a gold centre
	for c in rang:
		petals.append([c, Color(1, 0.8, 0.2)])
		for i in 8:
			var a := TAU * i / 8.0
			petals.append([c + Vector3(cos(a), 0, sin(a)) * 0.6, Color(1, 0.2, 0.4)])
			petals.append([c + Vector3(cos(a + 0.4), 0, sin(a + 0.4)) * 1.1, Color(0.2, 0.6, 1) if i % 2 else Color(0.3, 0.9, 0.3)])
	if not petals.is_empty():
		_dress.append(_mm(petals, Vector3(0.42, 0.02, 0.42), 2.5))


func _mm(items: Array, size: Vector3, glow: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY   # emission = vertex colour × energy
	mat.emission = Color.WHITE
	mat.emission_energy_multiplier = glow
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = mat
	mm.mesh = box
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, Transform3D(Basis(), items[i][0]))
		mm.set_instance_color(i, items[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.visibility_range_end = 220.0
	mi.visible = false
	add_child(mi)
	return mi


func _firework(p: Vector3) -> void:
	var at := p + Vector3(rng.randf_range(-90, 90), rng.randf_range(35, 60), rng.randf_range(-90, 90))
	if _cam:   # demo: the show goes off over the skyline in front of the demo camera
		at = _cam.global_position + (-_cam.global_transform.basis.z) * rng.randf_range(45, 80) + Vector3(rng.randf_range(-30, 30), rng.randf_range(12, 26), 0)
	var col: Color = [Color(1, 0.3, 0.2), Color(1, 0.85, 0.2), Color(0.3, 0.9, 1), Color(0.9, 0.3, 1), Color(0.4, 1, 0.4)][rng.randi() % 5]
	var dot := SphereMesh.new()   # tweened glowing dots: CPUParticles3D drew nothing on the Mobile renderer here
	dot.radius = 0.9
	dot.height = 1.8
	dot.radial_segments = 6
	dot.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 10.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot.material = m
	var burst := Node3D.new()
	add_child(burst)
	burst.global_position = at
	var tw0 := create_tween().set_parallel(true)
	for k in 48:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var mi := MeshInstance3D.new()
		mi.mesh = dot
		burst.add_child(mi)
		tw0.tween_property(mi, "position", d * rng.randf_range(20.0, 28.0) + Vector3(0, -3, 0), 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw0.tween_property(mi, "scale", Vector3.ONE * 0.05, 1.6).set_ease(Tween.EASE_IN)
	_bursts += 1
	var flash := OmniLight3D.new()
	flash.light_color = col
	flash.light_energy = 6.0
	flash.omni_range = 60.0
	add_child(flash)
	flash.global_position = at
	var tw := create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.7)
	Audio.sfx("boom", -16.0, 0.2)
	get_tree().create_timer(2.6).timeout.connect(func(): burst.queue_free(); flash.queue_free())


# ---------------------------------------------------------------- `--auto --demo=streets`
## Day: a slow dolly down the x=100 pavement past two walking groups, a cow lying in the lane with a taxi + an auto
## queued behind it, honking. Night (t > 13): Diwali, dolly back up the road under the string lights, fireworks.
var _demo_step := 0
var _honk_n := 0
var _bursts := 0
var _cam: Camera3D


func demo(t: float) -> void:
	if _demo_step == 0 and t > 0.6 and not walkers.is_empty():
		_demo_step = 1
		fr.player.global_position = Vector3(106.5, 0.5, -30)
		fr.player.reset_physics_interpolation()
		fr.player.visible = false
		for g in fr.guards:
			g["node"].visible = false
			g["node"].process_mode = Node.PROCESS_MODE_DISABLED
		var c: Dictionary = cows[0]
		c["home"] = Vector3(100, 0, -62)
		c["axis"] = Vector3(1, 0, 0)
		c["t"] = 0.0
		var queue := {"bus": -46.0, "scooter": -37.0, "traffic_taxi": -30.0, "auto": -18.0, "cycle_rickshaw": -9.0}   # all stop for the cow
		for car in fr.get_tree().get_nodes_in_group("cars"):
			if car.ai and queue.has(car.kind):
				car.global_position = Vector3(97.4, 0.3, queue[car.kind])
				car.rotation = Vector3.ZERO
				car.speed = 8.0
				car._lane_pos = car.position   # AI cars steer back to their lane: make this its lane
				car._lane_yaw = 0.0
				car._lane_dir = Vector3(0, 0, -1)
				car.reset_physics_interpolation()
				queue.erase(car.kind)
		var spots := [[107.2, -64.0, -48.0, false], [92.8, -50.0, -68.0, false], [109.6, -58.0, -58.0, true],
			[90.4, -74.0, -74.0, true], [92.8, -66.5, -66.5, false], [107.2, -80.0, -64.0, false]]   # x, z from, z to, chat
		for g in spots.size():   # six groups of 3 in the day shot: walkers both sides, shop-front chats, one zebra crossing
			for m in 3:
				var w: Dictionary = walkers[g * 3 + m]
				var sp: Array = spots[g]
				var off := Vector3(m * 0.9, 0, m * 0.7)
				w["a"] = Vector3(sp[0], 0, sp[1]) + off
				w["b"] = Vector3(sp[0], 0, sp[2]) + off
				w["talk"] = sp[3]
				if g == 4:   # zebra crossing, kerb to kerb
					w["a"] = Vector3(92.8, 0, -66.5 + m * 0.8)
					w["b"] = Vector3(107.2, 0, -66.5 + m * 0.8)
				w["len"] = maxf((w["a"] as Vector3).distance_to(w["b"]), 1.0)
				w["t"] = 0.0
				_start(w)
		_cam = Camera3D.new()
		_cam.fov = 58
		_cam.far = 1500
		add_child(_cam)
		_cam.current = true
		fr.controls.visible = false
	if _demo_step == 0:
		return
	if t < 13.0:   # day dolly: down the pavement towards the jam
		var k := clampf((t - 0.6) / 12.0, 0.0, 1.0)   # from the cow's side: cow in front, taxi + auto queued behind, honking
		_cam.global_position = Vector3(lerpf(106.0, 103.5, k), lerpf(2.8, 1.8, k), lerpf(-84.0, -72.0, k))
		_cam.look_at(Vector3(98.0, 1.0, -56.0))
	else:          # Diwali: night falls, dolly back up the road, tilt up to the show
		if _demo_step == 1:
			_demo_step = 2
			fr._set_night(true)
		var k := clampf((t - 13.0) / 12.0, 0.0, 1.0)
		_cam.global_position = Vector3(lerpf(103.0, 100.5, k), lerpf(2.4, 3.4, k), lerpf(-42.0, -20.0, k))
		_cam.look_at(Vector3(99.0, lerpf(3.0, 16.0, k), -80.0))
	if fmod(t, 4.0) < get_process_delta_time():
		var vis := walkers.filter(func(w): return w["node"].visible and w["node"].position.distance_to(_cam.global_position) < 60.0).size()
		print("[streets] t=%.0f walkers near=%d honks=%d fireworks=%d dress=%d" % [t, vis, _honk_n, _bursts, _dress.size()])
