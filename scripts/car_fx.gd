extends Node
## G18: nitro flames + electric cars. One manager (made by vehicle_hud.gd) puts a CarFx component on the
## player's car and on player-type cars within 40 m (never traffic AI); components on cars further than
## 50 m are removed. car.gd is untouched: components are our own child nodes, read `boosting` / `nitro`.
## Budget per car (phone): 2 CPUParticles3D (flames, pops/sparks) + 1 OmniLight3D; arcs/glow are plain meshes.
## 13+ / photosensitivity: no full-screen flashes; arcs refresh at ~15 Hz, glow pulses slowly.

const NEAR := 40.0
const FAR := 50.0
## flame colours [core, tail], side pipes, sparks; arcs colour (alpha 0 = no electricity)
const STYLES := {
	"blue":  {"core": Color(0.8, 0.9, 1.0), "tail": Color(0.25, 0.45, 1.0)},
	"fire":  {"core": Color(1.0, 0.95, 0.6), "tail": Color(1.0, 0.35, 0.05), "side": true, "big": 1.8},
	"naag":  {"core": Color(0.85, 1.0, 0.7), "tail": Color(0.15, 0.9, 0.25)},
	"gold":  {"core": Color(1.0, 0.95, 0.75), "tail": Color(1.0, 0.7, 0.15), "sparks": true},
}
## electric cars: arc + glow colour
const ELECTRIC := {"bijli": Color(0.6, 0.85, 1.0), "jamun": Color(0.7, 0.3, 1.0), "peetalphan": Color(0.2, 1.0, 1.0), "kaalakarait": Color(1.0, 0.3, 0.85)}
const EXPOSED_ENGINE := ["racer", "barfani", "brute", "aagbaaz", "kabaadi"]

var fr
var _scan := 0.0


func setup(freeroam) -> Node:
	fr = freeroam
	if "--demo=nitro" in Game.args():
		ready.connect(func(): get_tree().create_timer(2.0).timeout.connect(_demo))
	return self


static func style_of(c) -> String:
	var k: String = c.kind
	if k in ["aagbaaz", "redsport"]:
		return "fire"
	if preload("res://scripts/villages.gd").NAAG_CARS.has(k):
		return "naag"
	if k in ["supercar", "sonesher", "sonabhalu"] or int(Game.paint.get(k, -1)) == 5:   # gold cars / GOLD CHROME paint
		return "gold"
	return "blue"


static func electric_of(c) -> Color:
	for key in ELECTRIC:
		if String(c.kind).replace("_", "") == key:
			return ELECTRIC[key]
	return Color(0, 0, 0, 0)


func _process(delta: float) -> void:
	_scan -= delta
	if _scan > 0.0 or fr == null:
		return
	_scan = 0.5
	var me: Vector3 = fr.car.global_position if fr.driving and fr.car else fr.player.global_position
	for c in get_tree().get_nodes_in_group("cars"):
		if not (c is Node3D) or c.get("ai") == true or c.get("chase") != null or not ("boosting" in c):
			continue
		var d: float = (c as Node3D).global_position.distance_to(me)
		var fx: Node = c.get_node_or_null("CarFx")
		var mine: bool = fr.driving and c == fr.car
		if fx == null and (mine or d < NEAR) and not c.get("wrecked"):
			fx = CarFx.new()
			fx.name = "CarFx"
			fx.init(self, c)
			c.add_child(fx)
		elif fx and not mine and (d > FAR or c.get("wrecked")):
			fx.queue_free()


## Test: `-- --screen=freeroam --demo=nitro --rich`: 4 styles boosting (blue limo, fire aagbaaz, gold supercar,
## electric bijli), then bijli idle arcs.
func _demo() -> void:
	var CarScript = load("res://scripts/car.gd")
	var lane := 0
	for k in ["limo", "aagbaaz", "supercar", "bijli"]:
		lane += 1
		var pick = fr.cars.filter(func(x): return x.kind == k)
		var c
		if pick.is_empty():
			c = CharacterBody3D.new()
			c.set_script(CarScript)
			c.kind = k
			fr.add_child(c)
			c.controls = fr.controls
			fr.rig.exclude(c)
			fr.cars.append(c)
		else:
			c = pick[0]
		if fr.driving:
			fr._on_button("exit")
		await get_tree().create_timer(0.3).timeout
		var jet = fr.cars.filter(func(x): return x.kind == "jet")
		var rw: Rect2 = jet[0].runway if not jet.is_empty() else Rect2(0, -320, 0, 0)
		c.global_position = Vector3(rw.position.x + 150.0, 0.6, rw.get_center().y - 18.0 + lane * 9.0)   # the airport runway: long, flat, empty
		c.global_position.y = jet[0].global_position.y + 0.3 if not jet.is_empty() else 0.6
		c.rotation = Vector3(0, -PI / 2, 0)   # heading +X down the runway
		c._move_dir = Vector3.RIGHT
		c.reset_physics_interpolation()
		fr.car = c
		fr.player.global_position = c.global_position + Vector3(3, 1, 0)
		fr._enter_car()
		c.nitro = 1.0
		await get_tree().create_timer(1.0).timeout
		get_parent()._touch = {0: "gas", 1: "nitro"}   # vehicle_hud.gd owns car input: press its GAS + NITRO
		fr.rig.dist = 4.6
		fr.rig.height = 1.3
		await get_tree().create_timer(0.9).timeout
		print("[nitro] shot %s chase frame=%d" % [k, Engine.get_frames_drawn()])
		await get_tree().create_timer(0.3).timeout
		var side := Camera3D.new()   # side view, beside the rear of the car
		fr.add_child(side)
		side.make_current()
		for f in 6:   # follow the car: at 190 km/h it covers 13 m in a quarter second
			side.global_position = c.global_transform * Vector3(5.5, 1.1, 1.0)
			side.look_at(c.global_transform * Vector3(0, 0.5, -1.5), Vector3.UP)   # lead the car: it moves before the frame draws
			if f == 3:
				print("[nitro] shot %s side frame=%d" % [k, Engine.get_frames_drawn()])
			await get_tree().process_frame
		fr.rig.cam.make_current()
		side.queue_free()
		var fx = c.get_node_or_null("CarFx")
		print("[nitro] %s style=%s boosting=%s flames=%s arcs=%s" % [k, style_of(c), c.boosting, fx != null and fx.flames.emitting, fx != null and fx.arcs != null])
		get_parent()._touch = {0: "brake"}   # release NITRO: backfire, stop before the road ends
		await get_tree().create_timer(1.5).timeout
		get_parent()._touch = {}
		await get_tree().create_timer(2.5 if k == "bijli" else 1.0).timeout   # bijli: idle arcs + underglow


class CarFx extends Node3D:
	var mgr
	var car
	var st: Dictionary
	var elec := Color(0, 0, 0, 0)
	var flames: CPUParticles3D
	var pops: CPUParticles3D
	var light: OmniLight3D
	var arcs: MeshInstance3D
	var _im: ImmediateMesh
	var _glow: Array = []   # [StandardMaterial3D]
	var _was := false
	var _arc_t := 0.0
	var _zap_t := 0.0
	var _t := 0.0
	var _pop_t := 0.0
	var _base_y := 0.0

	func init(m, c) -> void:
		mgr = m
		car = c
		st = STYLES[m.style_of(c)]
		elec = m.electric_of(c)

	func _ready() -> void:
		var spec: Dictionary = car.spec
		var L: float = spec.get("len", 4.5)
		var W: float = spec.get("wid", 2.0)
		var big: float = st.get("big", 1.0)
		# exhausts: spec["exhaust"] (env-art session) else two pipes at the back; fire style = side pipes by the
		# rear wheels. Every flame points straight BACK (+Z = the car's -forward), never up or sideways.
		var pts := PackedVector3Array()
		if spec.has("exhaust"):
			for p in spec["exhaust"]:
				pts.append(p)
		elif st.get("side", false):
			for s in [-1.0, 1.0]:
				pts.append(Vector3(s * (W / 2.0 + 0.05), 0.42, L * 0.3))
		else:
			for s in [-1.0, 1.0]:
				pts.append(Vector3(s * W * 0.24, 0.42, L / 2.0 + 0.05))
		# flame: narrow cone, bright blue-white core at the pipe fading into a longer translucent tail
		flames = _emitter(64, 0.12, 0.3)   # "big" makes the flame longer, never fatter
		flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
		flames.emission_points = pts
		flames.direction = Vector3.BACK
		flames.spread = 3.0
		flames.initial_velocity_min = 9.0 * big
		flames.initial_velocity_max = 12.0 * big
		var cone := Curve.new()   # wide at the pipe, thin at the tip
		cone.add_point(Vector2(0, 1.0))
		cone.add_point(Vector2(1, 0.2))
		flames.scale_amount_curve = cone
		flames.color_ramp = _ramp([Color(Color.WHITE.lerp(st["core"], 0.6), 0.95), Color(st["core"], 0.9), Color(st["tail"], 0.55), Color(st["tail"], 0.0)])
		add_child(flames)
		pts_cache = pts
		for p in pts:   # hot air behind the pipes (gfx: only with full graphics)
			var h := MeshInstance3D.new()
			var hq := QuadMesh.new()
			hq.size = Vector2(1.5, 1.5) * big
			h.mesh = hq
			var hm := ShaderMaterial.new()
			hm.shader = load("res://assets/world/fx/haze.gdshader")
			hm.render_priority = -1   # under the flames
			h.material_override = hm
			h.position = p + Vector3(0, 0.25, 0.75 * big)
			h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			h.visible = false
			add_child(h)
			haze.append(h)
		pops = _emitter(48, 0.6, 0.08)
		pops.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
		pops.emission_points = pts
		add_child(pops)
		_pops_mode("sparks" if st.get("sparks", false) else "pop")
		light = OmniLight3D.new()
		light.omni_range = 3.5   # soft warm pool just behind the pipes, not a streak down the road
		light.light_energy = 0.0
		light.position = Vector3(0, 0.6, L / 2.0 + 0.4)
		add_child(light)
		if elec.a > 0.0:
			_build_electric(L, W)
		var mdl = car.get("_model")
		if mdl:
			_base_y = mdl.position.y

	var pts_cache := PackedVector3Array()
	var haze: Array[MeshInstance3D] = []
	var _heat := 0.0

	## pops emitter roles: "pop" (small flash at the pipes on start), "smoke" (light grey trail after release),
	## "sparks" (gold cars: a spray of gold sparks from the pipes that bounce on the road while boosting).
	func _pops_mode(mode: String) -> void:
		var q: QuadMesh = pops.mesh
		match mode:
			"sparks":
				pops.local_coords = false
				pops.direction = Vector3(0, 0.35, 1)
				pops.spread = 22.0
				pops.initial_velocity_min = 6.0
				pops.initial_velocity_max = 12.0
				pops.gravity = Vector3(0, -14, 0)
				pops.lifetime = 0.55
				q.size = Vector2(0.16, 0.16)
				pops.color_ramp = _ramp([Color(1, 0.95, 0.6, 1), Color(1, 0.75, 0.15, 1), Color(1, 0.5, 0.05, 0.0)])
			"smoke":
				pops.local_coords = false
				pops.direction = Vector3(0, 0.4, 1)
				pops.spread = 15.0
				pops.initial_velocity_min = 1.0
				pops.initial_velocity_max = 2.5
				pops.gravity = Vector3(0, 0.6, 0)
				pops.lifetime = 1.0
				q.size = Vector2(0.45, 0.45)
				pops.color_ramp = _ramp([Color(0.75, 0.75, 0.78, 0.35), Color(0.6, 0.6, 0.62, 0.18), Color(0.5, 0.5, 0.5, 0.0)])
			_:
				pops.local_coords = true
				pops.direction = Vector3.BACK
				pops.spread = 30.0
				pops.initial_velocity_min = 3.0
				pops.initial_velocity_max = 6.0
				pops.gravity = Vector3.ZERO
				pops.lifetime = 0.15
				q.size = Vector2(0.35, 0.35)
				pops.color_ramp = _ramp([Color(1, 1, 1, 0.9), Color(st["core"], 0.6), Color(st["tail"], 0.0)])
		(q.material as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_MIX if mode == "smoke" else BaseMaterial3D.BLEND_MODE_ADD

	func _emitter(n: int, life: float, size: float) -> CPUParticles3D:
		var p := CPUParticles3D.new()
		p.amount = n
		p.lifetime = life
		p.emitting = false
		p.local_coords = true
		p.gravity = Vector3.ZERO
		p.spread = 6.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.0
		var curve := Curve.new()
		curve.add_point(Vector2(0, 0.6))
		curve.add_point(Vector2(0.25, 1.0))
		curve.add_point(Vector2(1, 0.15))
		p.scale_amount_curve = curve
		var q := QuadMesh.new()
		q.size = Vector2(size, size)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.vertex_color_use_as_albedo = true
		mat.albedo_texture = _soft_dot()   # round, soft-edged puff instead of a hard square
		q.material = mat
		p.mesh = q
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return p

	static func _soft_dot() -> Texture2D:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		return t

	func _ramp(cols: Array) -> Gradient:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array(range(cols.size()).map(func(i): return float(i) / (cols.size() - 1)))
		g.colors = PackedColorArray(cols)
		return g

	## Electric look: glow strips along the sills + underglow plane (meshes) + an arc mesh rebuilt at ~15 Hz.
	func _build_electric(L: float, W: float) -> void:
		for s in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			mi.mesh = BoxMesh.new()
			(mi.mesh as BoxMesh).size = Vector3(0.04, 0.04, L * 0.8)
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = elec
			mi.material_override = m
			mi.position = Vector3(s * (W / 2.0 + 0.01), 0.32, 0)
			add_child(mi)
			_glow.append(m)
		var under := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(W * 1.3, L * 1.05)
		under.mesh = pm
		var um := StandardMaterial3D.new()
		um.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		um.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		um.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		um.albedo_color = Color(elec, 0.35)
		under.material_override = um
		under.position = Vector3(0, 0.06, 0)
		under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(under)
		_glow.append(um)
		arcs = MeshInstance3D.new()
		_im = ImmediateMesh.new()
		arcs.mesh = _im
		var am := StandardMaterial3D.new()
		am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		am.albedo_color = elec.lightened(0.5)
		am.cull_mode = BaseMaterial3D.CULL_DISABLED
		arcs.material_override = am
		arcs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(arcs)

	func _process(delta: float) -> void:
		if not is_instance_valid(car) or car.get("wrecked"):
			queue_free()
			return
		_t += delta
		var boost: bool = car.boosting
		var tank: float = clampf(float(car.nitro), 0.0, 1.0)
		var player: bool = mgr.fr.driving and car == mgr.fr.car
		# start / release: pop, whoosh, backfire, camera kick (player car only for sound + kick)
		if boost != _was:
			if st.get("sparks", false) and boost:
				_pops_mode("sparks")
				_pop_t = 0.0
			else:
				_pops_mode("pop" if boost else "smoke")   # start = flash, release = light backfire smoke
				_pop_t = 0.15 if boost else 0.6
			pops.restart()
			pops.emitting = true
			if player:
				if boost:
					Audio.sfx("whoosh_big", -4.0, 0.1)
					mgr.fr.rig.shake = maxf(mgr.fr.rig.shake, 0.12)
				else:
					Audio.sfx("boom", -18.0, 0.25)   # backfire
			_was = boost
		_pop_t -= delta
		pops.emitting = _pop_t > 0.0 or (boost and st.get("sparks", false))
		flames.emitting = boost and tank > 0.02
		_heat = move_toward(_heat, 1.0 if flames.emitting else 0.0, delta * (4.0 if boost else 1.2))   # the air stays hot a moment
		for h in haze:
			h.visible = _heat > 0.01 and Game.saver == 0
			(h.material_override as ShaderMaterial).set_shader_parameter("power", _heat)
		flames.lifetime = lerpf(0.06, 0.14, tank) * (0.85 + 0.3 * randf()) * float(st.get("big", 1.0))   # length follows the tank, flickers
		var flick := 0.75 + 0.25 * sin(_t * 47.0) * sin(_t * 31.0)
		light.light_color = st["tail"] if boost else elec
		light.light_energy = (1.1 * flick * tank) if boost else (0.5 if elec.a > 0.0 else 0.0)
		light.position = Vector3(0, 0.6, float(car.spec.get("len", 4.5)) / 2.0 + 0.4) if boost else Vector3(0, 0.3, 0)
		if arcs:
			_electric(delta, boost, player)
		if car.kind in EXPOSED_ENGINE and absf(float(car.speed)) < 1.0 and car.active:   # idle engine shake
			var mdl = car.get("_model")
			if mdl:
				mdl.position.y = _base_y + sin(_t * 70.0) * 0.008

	func _electric(delta: float, boost: bool, player: bool) -> void:
		var pulse := 0.55 + 0.45 * sin(_t * (4.0 if boost else 1.6))   # slow pulse, never a flash
		for i in _glow.size():
			var m: StandardMaterial3D = _glow[i]
			var a := (0.35 if i == _glow.size() - 1 else 1.0) * (0.6 + 0.4 * pulse) * (1.4 if boost else 1.0)
			m.albedo_color = Color(elec * (1.0 + (0.6 if boost else 0.0)), clampf(a, 0.0, 1.0))
		_arc_t -= delta
		if _arc_t > 0.0:
			return
		_arc_t = 1.0 / 15.0
		_im.clear_surfaces()
		var n := 6 if boost else (2 if randf() < 0.5 else 0)   # idle: small random arcs
		if n == 0:
			return
		var spec: Dictionary = car.spec
		var L: float = spec.get("len", 4.5)
		var W: float = spec.get("wid", 2.0)
		var cam := get_viewport().get_camera_3d()
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for b in n:
			var a := Vector3(randf_range(-W, W) * 0.5, randf_range(0.5, 1.2), randf_range(-L, L) * 0.45)
			var e := a + Vector3(randf_range(-0.6, 0.6), randf_range(-0.3, 0.3), randf_range(-0.9, 0.9)) * (2.0 if boost else 1.0)
			var prev := a
			var segs := 7
			for i in range(1, segs + 1):
				var p := a.lerp(e, float(i) / segs)
				if i < segs:
					p += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.18
				var view: Vector3 = (to_local(cam.global_position) - p).normalized() if cam else Vector3.UP
				var side := (p - prev).cross(view).normalized() * (0.05 if boost else 0.03)
				_im.surface_add_vertex(prev - side)
				_im.surface_add_vertex(prev + side)
				_im.surface_add_vertex(p + side)
				_im.surface_add_vertex(prev - side)
				_im.surface_add_vertex(p + side)
				_im.surface_add_vertex(p - side)
				prev = p
		_im.surface_end()
		_zap_t -= 1.0 / 15.0
		if player and _zap_t <= 0.0:
			_zap_t = 0.3 if boost else 2.0
			Audio.sfx("zap", -8.0 if boost else -20.0, 0.15)
