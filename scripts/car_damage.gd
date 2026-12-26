extends Node3D
## G16 car damage v2: the part that gets hit takes the damage.
## Zones in car space (car faces -Z): FRONT (engine), REAR (boot/fuel), LEFT, RIGHT, ROOF, each with its own hp.
## Every hit leaves a Decal on that spot (scratch streaks along the hit direction, primer/bare metal, dark scuff ring,
## bowl normal map = dent shading) projected onto the car's own meshes only (visual layer DECAL_LAYER).
## ponytail: decals shade a dent, they don't move vertices. A real vertex dent needs every car material rebuilt
## as a custom shader (paint shop, clearcoat, TRELLIS textures); do that only if the shading reads flat on the phone.
## Consequences: FRONT steam → grey → black smoke from the bonnet → engine fire → 6 s countdown → boom;
## REAR hard hit = fuel leak (drip trail), hit again = fuel fire; SIDES = wheel wobble + steering pull;
## ROOF = crushed; hard hits crack the glass on that side; corner hits kill that headlight / taillight.

const MULT := {"front": 1.0, "rear": 0.8, "left": 0.8, "right": 0.8, "roof": 0.5}
const ZONE_K := 1.4     # a zone wears faster than the whole car
const TAP := 4.2        # m/s = 15 km/h: below this a knock only scratches
const WRECK_V := 39.0   # m/s = 140 km/h head-on into a wall: gone in one hit
const FIRE_SECS := 6.0
const MAX_DECALS := 8
const DECAL_LAYER := 1 << 18

var car
var zone := {"front": 1.0, "rear": 1.0, "left": 1.0, "right": 1.0, "roof": 1.0}
var leak := false
var fire_zone := ""   # "front" / "rear" while burning (countdown running)
var fire_t := 0.0
var _beep := 0.0
var _phase := 0.0
var _decals: Array = []
var _lights_out := {}     # "fl"/"fr"/"rl"/"rr" -> true
var _smoke: CPUParticles3D
var _drip: CPUParticles3D
var _wheel_side := {}     # wheel node -> -1 left / +1 right
static var _tex := {}


func setup(c) -> void:
	car = c
	for gi in car._model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).layers |= DECAL_LAYER
	for w in car._wheels:
		_wheel_side[w] = -1 if car.to_local(w.global_position).x < 0.0 else 1
	_measure()


## Real body size from the model's mesh bounds (low roadster … limo … 6-wheeler); spec len/wid as fallback.
var _len := 0.0
var _wid := 0.0
var _h := 1.4


func _measure() -> void:
	var box := AABB()
	var first := true
	var inv: Transform3D = car.global_transform.affine_inverse()
	for vi in car._model.find_children("*", "VisualInstance3D", true, false):
		var b: AABB = (inv * (vi as VisualInstance3D).global_transform) * (vi as VisualInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	var hl := maxf(absf(box.position.z), absf(box.end.z))
	var hw := maxf(absf(box.position.x), absf(box.end.x))
	_len = hl * 2.0 if not first and hl > 0.5 else car.spec["len"]
	_wid = hw * 2.0 if not first and hw > 0.4 else car.spec["wid"]
	_h = box.end.y if not first and box.end.y > 0.6 else 1.4


## Hit energy as hp: relative speed² × mass share. Wall: pass m_other = m_self.
static func energy(v: float, m_self: float, m_other: float) -> float:
	if v < TAP:
		return 0.0
	return pow(v / WRECK_V, 2.0) * 2.0 * m_other / (m_self + m_other)


func _hl() -> float:
	return (_len if _len > 0.0 else car.spec["len"]) / 2.0


func _hw() -> float:
	return (_wid if _wid > 0.0 else car.spec["wid"]) / 2.0


func _zone(lp: Vector3, dir: Vector3) -> String:
	if dir.y < -0.7:
		return "roof"
	if absf(lp.z) / _hl() >= absf(lp.x) / _hw():
		return "front" if lp.z < 0.0 else "rear"
	return "left" if lp.x < 0.0 else "right"


const NORMAL := {"front": Vector3(0, 0, -1), "rear": Vector3(0, 0, 1), "left": Vector3(-1, 0, 0), "right": Vector3(1, 0, 0), "roof": Vector3(0, 1, 0)}


## Point on the body surface (collision box face) for a zone, in car space.
func _face(z: String, lp: Vector3) -> Vector3:
	match z:
		"front": return Vector3(clampf(lp.x, -_hw(), _hw()), clampf(lp.y, _h * 0.2, _h * 0.6), -_hl())
		"rear": return Vector3(clampf(lp.x, -_hw(), _hw()), clampf(lp.y, _h * 0.2, _h * 0.6), _hl())
		"left": return Vector3(-_hw(), clampf(lp.y, _h * 0.2, _h * 0.6), clampf(lp.z, -_hl(), _hl()))
		"right": return Vector3(_hw(), clampf(lp.y, _h * 0.2, _h * 0.6), clampf(lp.z, -_hl(), _hl()))
	return Vector3(clampf(lp.x, -_hw(), _hw()), _h, clampf(lp.z, -_hl(), _hl()))


## Damage at world point `at` (INF = unknown: front). Returns the hp the car loses.
func hit(amount: float, at: Vector3, dir: Vector3) -> float:
	var lp: Vector3 = car.to_local(at) if at != Vector3.INF else Vector3(0, _h * 0.45, -_hl())
	var ld: Vector3 = car.global_transform.basis.inverse() * dir if dir != Vector3.ZERO else Vector3.ZERO
	var z := _zone(lp, ld)
	var loss: float = amount * MULT[z]
	var was: float = zone[z]
	zone[z] = maxf(0.0, was - loss * ZONE_K)
	var fp := _face(z, lp)
	_decal(z, fp, ld, clampf(0.35 + amount * 2.5, 0.35, 1.0), "dent")
	if amount > 0.12 and z != "roof":   # hard hit: that side's glass cracks
		var gp := fp
		gp.y = _h * 0.78   # window line
		if z in ["front", "rear"]:   # windscreen / rear glass sit set back from the bumper
			gp.x = clampf(gp.x * 0.5, -_hw() * 0.5, _hw() * 0.5)
			gp.z *= 0.35
		_decal(z, gp, ld, 0.9, "crack")
	if z in ["front", "rear"] and absf(fp.x) > _hw() * 0.35:   # corner: that lamp is gone
		var key := ("f" if z == "front" else "r") + ("l" if fp.x < 0.0 else "r")
		if not _lights_out.has(key):
			_lights_out[key] = true
			_decal(z, Vector3(signf(fp.x) * _hw() * 0.72, _h * 0.42, fp.z), Vector3.ZERO, 0.35, "lamp")
	match z:
		"front":
			if zone.front <= 0.0 and fire_zone == "":
				_ignite("front")
		"rear":
			if leak and amount > 0.03 and fire_zone == "":
				_ignite("rear")   # hit again while it leaks
			elif (amount >= 0.2 or zone.rear < 0.5) and not leak:   # hard rear hit cracks the tank
				leak = true
				_drip_on()
		"roof":
			if zone.roof < 0.5:
				car._model.scale.y = 0.86   # crushed
	update_smoke()
	return loss


## Low-speed knock: paint only, no hp.
func scratch(at: Vector3, dir: Vector3) -> void:
	var lp: Vector3 = car.to_local(at)
	var ld: Vector3 = car.global_transform.basis.inverse() * dir
	var z := _zone(lp, ld)
	_decal(z, _face(z, lp), ld, 0.3, "scratch")


func _decal(z: String, fp: Vector3, ld: Vector3, depth: float, kind: String) -> void:
	var cap := MAX_DECALS if not car.ai else 4   # traffic: fewer (many cars)
	while _decals.size() >= cap:
		var old = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var n: Vector3 = NORMAL[z]
	var x := ld - n * ld.dot(n)
	if x.length() < 0.1:
		x = Vector3.UP if absf(n.y) < 0.5 else Vector3.RIGHT
		x = x - n * x.dot(n)
	x = x.normalized()
	var d := Decal.new()
	d.cull_mask = DECAL_LAYER
	var r := 0.35 + depth * 0.45
	if kind == "crack":
		r = 0.55
	elif kind == "lamp":
		r = 0.3
	d.size = Vector3(r * 2.0, 1.6, r * 2.0)
	d.basis = Basis(x, n, x.cross(n)).orthonormalized()
	d.position = fp + n * 0.45
	d.texture_albedo = _texture(kind)
	if kind in ["dent", "scratch"]:
		d.texture_normal = _texture("dent_n")
	d.modulate = Color(1, 1, 1, clampf(depth + 0.25, 0.4, 1.0))
	d.normal_fade = 0.3
	d.upper_fade = 0.15
	d.lower_fade = 0.15
	add_child(d)
	_decals.append(d)


# ---------------------------------------------------------------- consequences
func _ignite(z: String) -> void:
	fire_zone = z
	fire_t = FIRE_SECS
	_beep = 0.0
	var f: CPUParticles3D = car._fire
	if f == null:
		f = car._puffs(Vector3.ZERO, 30, 0.6, 0.35, true)
		car._fire = f
	f.position = Vector3(0, _h * 0.6, -_hl() * 0.7) if z == "front" else Vector3(0, _h * 0.35, _hl() * 0.85)
	f.emission_box_extents = Vector3(_hw() * 0.5, 0.1, 0.4)
	f.emitting = true
	if car.active and car.controls:
		car.controls.banner("ENGINE FIRE!" if z == "front" else "FUEL FIRE!", "GET OUT!  %d SECONDS" % int(FIRE_SECS), 2.5, 3)
	update_smoke()


func _physics_process(delta: float) -> void:
	_phase += delta * absf(car.speed) * 1.5
	if fire_zone == "" or car.wrecked:
		return
	fire_t -= delta
	_beep -= delta
	if _beep <= 0.0:
		_beep = clampf(fire_t / 10.0, 0.12, 0.6)   # faster as it gets close
		var cam := get_viewport().get_camera_3d()
		if car.active or (cam and car.global_position.distance_to(cam.global_position) < 40.0):
			Audio.sfx("beep", -4.0, 0.0)
	if fire_t <= 0.0:
		fire_zone = ""
		car.explode()


## Steering pull towards a bent side (-1 .. 1 steer units).
func pull() -> float:
	# only a badly smashed side, and gently: one scrape used to drag the car sideways for good ("it steers right by itself")
	return (maxf(0.0, 0.3 - zone.right) - maxf(0.0, 0.3 - zone.left)) * 0.5


## Camber wobble for one wheel (rotation.z).
func wobble(w: Node3D) -> float:
	var side: int = _wheel_side.get(w, 1)
	var bent: float = maxf(0.0, 0.9 - (zone.left if side < 0 else zone.right))
	return bent * (0.3 * side + 0.4 * sin(_phase))


# ---------------------------------------------------------------- smoke
## Engine smoke from the bonnet, graded by the front zone (and overall hp): steam → grey → black.
func update_smoke() -> void:
	var level: float = minf(zone.front, car.hp + 0.25)
	if fire_zone != "" or car.wrecked:
		level = 0.0
	if level >= 0.75:
		if _smoke:
			_smoke.emitting = false
		return
	if _smoke == null:
		_smoke = _soft_smoke()
	var col := Color(0.95, 0.95, 0.95, 0.55)   # steam
	if level < 0.2:
		col = Color(0.08, 0.075, 0.07, 0.85)
	elif level < 0.45:
		col = Color(0.5, 0.5, 0.5, 0.7)
	_smoke.color = col
	_smoke.amount = 40 if level < 0.2 else (30 if level < 0.45 else 18)
	_smoke.position = Vector3(0, _h * 0.62, -_hl() * 0.65) if fire_zone != "rear" else Vector3(0, _h * 0.5, _hl() * 0.85)   # from the bonnet
	_smoke.emitting = true


func _soft_smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.local_coords = false   # trails behind a moving car
	p.amount = 30
	p.lifetime = 2.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(_hw() * 0.4, 0.05, 0.3)
	p.direction = Vector3.UP
	p.spread = 20.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.8
	p.gravity = Vector3(0.6, 1.0, 0.3)   # rises + light wind
	p.damping_min = 0.4
	p.damping_max = 0.8
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.3
	var sc := Curve.new()   # grows as it rises
	sc.add_point(Vector2(0, 0.35))
	sc.add_point(Vector2(1, 1.8))
	p.scale_amount_curve = sc
	var ramp := Gradient.new()   # fade in, linger, fade out
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.12, Color(1, 1, 1, 1))
	ramp.add_point(0.6, Color(1, 1, 1, 0.6))
	p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 1.1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _texture("puff")
	m.disable_receive_shadows = true
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _drip_on() -> void:
	if _drip:
		_drip.emitting = true
		return
	var p := CPUParticles3D.new()
	p.local_coords = false   # leaves a trail of drops on the road
	p.amount = 10
	p.lifetime = 0.9
	p.position = Vector3(_hw() * 0.4, _h * 0.2, _hl() * 0.8)
	p.direction = Vector3.DOWN
	p.spread = 5.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.5
	p.gravity = Vector3(0, -9.8, 0)
	var s := SphereMesh.new()
	s.radius = 0.035
	s.height = 0.07
	s.radial_segments = 6
	s.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.08, 0.04)
	m.metallic = 0.6
	m.roughness = 0.15
	s.material = m
	p.mesh = s
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.emitting = true
	_drip = p


## Wrecked: heavy black smoke from the middle.
func on_explode() -> void:
	fire_zone = ""
	if _drip:
		_drip.emitting = false
	if _smoke == null:
		_smoke = _soft_smoke()
	_smoke.color = Color(0.07, 0.065, 0.06, 0.9)
	_smoke.amount = 40
	_smoke.position = Vector3(0, _h * 0.8, 0)
	_smoke.emitting = true


## MISTRI / tow: good as new (sparkle for Sheru's cars).
func reset(sparkle: bool) -> void:
	for k in zone:
		zone[k] = 1.0
	leak = false
	fire_zone = ""
	_lights_out.clear()
	for d in _decals:
		if is_instance_valid(d):
			d.queue_free()
	_decals.clear()
	for p in [_smoke, _drip]:
		if p:
			p.emitting = false
	car._model.scale.y = 1.0
	if sparkle:
		var s := CPUParticles3D.new()
		s.one_shot = true
		s.explosiveness = 0.6
		s.amount = 40
		s.lifetime = 1.2
		s.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		s.emission_box_extents = Vector3(_hw(), 0.6, _hl())
		s.position = Vector3(0, 0.8, 0)
		s.direction = Vector3.UP
		s.initial_velocity_min = 0.5
		s.initial_velocity_max = 1.5
		s.gravity = Vector3.ZERO
		var q := QuadMesh.new()
		q.size = Vector2(0.12, 0.12)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.albedo_color = Color(1, 0.85, 0.4)
		m.albedo_texture = _texture("puff")
		q.material = m
		s.mesh = q
		add_child(s)
		s.emitting = true
		get_tree().create_timer(1.6).timeout.connect(s.queue_free)


# ---------------------------------------------------------------- textures (made once, shared by every car)
static func _texture(kind: String) -> Texture2D:
	if _tex.has(kind):
		return _tex[kind]
	const N := 96
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var streak := PackedFloat32Array()   # scratch lines along x: brightness per row
	streak.resize(N)
	for y in N:
		streak[y] = (0.5 + 0.5 * rng.randf()) if rng.randf() < 0.12 else 0.0   # few, thin (1 px) streaks
	var rays := PackedFloat32Array()     # crack rays: angles
	for i in 9:
		rays.append(rng.randf() * TAU)
	for y in N:
		for x in N:
			var u := (x + 0.5) / N * 2.0 - 1.0
			var v := (y + 0.5) / N * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var c := Color(0, 0, 0, 0)
			match kind:
				"puff":   # soft round smoke
					var a := clampf(1.0 - r, 0.0, 1.0)
					c = Color(1, 1, 1, a * a * (0.8 + 0.2 * rng.randf()))
				"dent", "scratch":
					var ang := atan2(v, u)
					var wob := 0.08 * sin(ang * 5.0 + 1.3) + 0.05 * sin(ang * 11.0)   # torn, but smooth edge
					var edge := 1.0 - smoothstep(0.5, 0.95, r + wob)
					var core := 1.0 - smoothstep(0.1, 0.45, r + wob * 0.5)
					var line: float = streak[y] * (1.0 - smoothstep(0.2, 0.95, absf(u) + absf(v) * 0.3))
					if kind == "scratch":   # thin streaks only
						c = Color(0.82, 0.82, 0.84, line * edge)
					else:
						var primer := Color(0.55, 0.55, 0.53)
						var metal := Color(0.78, 0.79, 0.82)
						var rr := r + wob
						var ring := smoothstep(0.5, 0.7, rr) * (1.0 - smoothstep(0.7, 0.9, rr))   # dark scuff ring
						c = primer.lerp(metal, core * 0.8)
						c = c.lerp(Color(0.95, 0.95, 0.97), clampf(line, 0.0, 1.0) * 0.5)
						c = c.lerp(Color(0.12, 0.11, 0.1), ring * 0.8)
						# paint shows through: solid only at the bare-metal core, streaks + ring on top
						c.a = clampf(edge * (0.25 + 0.7 * core) + line * edge * 0.6 + ring * 0.45, 0.0, 1.0)
				"dent_n":   # bowl: normals tilt towards the centre (lit like a dent)
					var k := (1.0 - smoothstep(0.0, 1.0, r)) * 0.9
					var nn := Vector3(u * k, v * k, 1.0).normalized()
					c = Color(nn.x * 0.5 + 0.5, nn.y * 0.5 + 0.5, nn.z * 0.5 + 0.5, 1.0)
				"crack":   # spider web of cracks
					var ang := atan2(v, u)
					var a2 := 0.0
					for ra in rays:
						var dd := absf(wrapf(ang - ra, -PI, PI)) * r
						a2 = maxf(a2, 1.0 - smoothstep(0.0, 0.025, dd))
					for ring_r in [0.25, 0.5, 0.75]:
						a2 = maxf(a2, (1.0 - smoothstep(0.0, 0.02, absf(r - ring_r))) * 0.7)
					a2 *= 1.0 - smoothstep(0.85, 1.0, r)
					c = Color(0.92, 0.95, 1.0, a2)
				"lamp":   # smashed lamp: dark with bright shard edges
					var a3 := 1.0 - smoothstep(0.7, 1.0, r)
					c = Color(0.04, 0.04, 0.05, a3 * 0.95)
					if fmod(atan2(v, u) * 3.0 + r * 4.0, 1.0) < 0.08:
						c = Color(0.8, 0.8, 0.85, a3)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex[kind] = t
	return t
