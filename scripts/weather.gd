extends Node3D
## G20 weather (day only: sunset/night keep their own look). States roll every few minutes: clear / cloudy / MONSOON.
## Regional twists: the Sand Fort region turns storms into a DUST STORM; villages get morning fog (05:00-08:30).
## One GPU particle field follows the camera (rain, or blowing sand) = 1 extra draw on the phone.
## Read by others: `raining` (umbrella walkers, G4), `CarScript.weather_mul` (AI traffic drives slower in the wet).
## Force a state: --weather=monsoon|cloudy|clear|dust.

const CarScript := preload("res://scripts/car.gd")
const STATES := ["clear", "clear", "cloudy", "monsoon"]
const RAIN_COL := Color(0.75, 0.8, 0.88, 0.32)
const DUST_COL := Color(0.95, 0.82, 0.6, 0.3)
const DAY_FOG := Color(0.74, 0.83, 0.95)   # = freeroam.DAY_FOG

var fr: Node
var state := "clear"
var raining := false
var k := 0.0          # storm strength 0..1 (eases toward the state)
var wet := 0.0        # road wetness, lags the rain
var dust := 0.0       # sand-storm strength
var fog_mul := 1.0    # freeroam multiplies its day fog distance by this
var fog_col := Color.WHITE
var _roll := 200.0   # first roll a few minutes in: a session starts clear
var _forced := ""
var _flash := 0.0     # lightning swell 0..1
var _flash_age := 99.0
var _flash_t := 10.0
var _thunder_in := -1.0
var _p: GPUParticles3D
var _pm: ParticleProcessMaterial
var _dm: StandardMaterial3D
var _road: ShaderMaterial
var _q: QuadMesh
var _soft: GradientTexture2D      # round soft sprite (dust, splashes)
var _splash: GPUParticles3D
var _puddles: ShaderMaterial      # next_pass on the asphalt while wet
var _snd: AudioStreamPlayer
var _roof := false
var _roof_t := 0.0


func setup(p_fr: Node) -> Node3D:
	fr = p_fr
	for a in Game.args():
		if a.begins_with("--weather="):
			_forced = a.substr(10)
	state = _forced if _forced != "" else "clear"
	_road = Beast.tex_mat("asphalt", 6.0, Color(0.62, 0.62, 0.66))
	_pm = ParticleProcessMaterial.new()
	_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_pm.emission_box_extents = Vector3(13, 1, 13)
	_pm.direction = Vector3(0, -1, 0)
	_pm.spread = 3.0
	_pm.initial_velocity_min = 22.0
	_pm.initial_velocity_max = 28.0
	_pm.gravity = Vector3(0, -9.8, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.014, 0.38)
	_q = q
	_dm = StandardMaterial3D.new()
	_dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	_dm.albedo_color = RAIN_COL
	q.material = _dm
	_p = GPUParticles3D.new()
	_p.amount = 5000
	_p.lifetime = 0.7
	_p.process_material = _pm
	_p.draw_pass_1 = q
	_p.visibility_aabb = AABB(Vector3(-25, -25, -25), Vector3(50, 40, 50))
	_p.local_coords = false
	_p.amount_ratio = 0.0
	_p.emitting = false
	_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_p)
	_soft = GradientTexture2D.new()
	_soft.width = 32
	_soft.height = 32
	_soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5)
	_soft.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	_soft.gradient = g
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.albedo_texture = _soft
	sm.albedo_color = Color(0.85, 0.9, 0.95, 0.5)
	var sq := QuadMesh.new()
	sq.size = Vector2(0.09, 0.09)
	sq.material = sm
	var sp := ParticleProcessMaterial.new()
	sp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sp.emission_box_extents = Vector3(11, 0.01, 11)
	sp.direction = Vector3.UP
	sp.spread = 35.0
	sp.initial_velocity_min = 0.8
	sp.initial_velocity_max = 1.6
	_splash = GPUParticles3D.new()   # drops bouncing off the ground round Sheru
	_splash.amount = 500
	_splash.lifetime = 0.28
	_splash.process_material = sp
	_splash.draw_pass_1 = sq
	_splash.visibility_aabb = AABB(Vector3(-13, -1, -13), Vector3(26, 3, 26))
	_splash.local_coords = false
	_splash.emitting = false
	_splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_splash)
	_puddles = ShaderMaterial.new()
	_puddles.shader = load("res://assets/world/tex/wet_road.gdshader")
	var rp := "res://assets/audio/sfx/rain_loop.ogg"   # raw fallback: a fresh file without its .import loads as null
	var st: AudioStreamOggVorbis = load(rp) if ResourceLoader.exists(rp) else AudioStreamOggVorbis.load_from_file(rp)
	st.loop = true
	_snd = AudioStreamPlayer.new()
	_snd.stream = st
	add_child(_snd)
	return self


## Under a roof the camera's rain field would fall indoors.
func _under_roof(cam: Camera3D) -> bool:
	if fr._at_dealer():
		return true
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 40, 0))
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func tick(delta: float, here: Vector3) -> void:
	var day: bool = fr._env.fog_mode == Environment.FOG_MODE_DEPTH   # sunset / night switch to exponential fog
	_roll -= delta
	if _roll <= 0.0 and _forced == "":
		_roll = randf_range(150.0, 300.0)
		state = STATES[randi() % STATES.size()]
	var desert: bool = fr.coast.region_at(here) == "fort"
	var storm: bool = state == "monsoon" or state == "dust"
	var want_k: float = {"clear": 0.0, "cloudy": 0.45, "monsoon": 1.0, "dust": 0.6}.get(state, 0.0) if day else 0.0
	var want_dust: float = 1.0 if day and storm and (desert or state == "dust") else 0.0
	k = move_toward(k, want_k, delta * 0.08)
	dust = move_toward(dust, want_dust, delta * 0.25)
	raining = day and state == "monsoon" and not desert and k > 0.5
	wet = move_toward(wet, 1.0 if raining else 0.0, delta * (0.05 if raining else 0.01))
	CarScript.weather_mul = 1.0 - 0.3 * wet
	# rain / dust field over the camera
	var cam := get_viewport().get_camera_3d()
	var rain_k := clampf((k - 0.5) * 2.0, 0.0, 1.0) * (0.0 if desert else 1.0)
	_roof_t -= delta
	if cam and _roof_t <= 0.0:
		_roof_t = 0.3
		_roof = rain_k > 0.0 and _under_roof(cam)
	var vis := 0.0 if _roof else maxf(rain_k, dust)
	_splash.emitting = rain_k > 0.1 and not _roof
	_splash.amount_ratio = rain_k
	_splash.global_position = here + Vector3(0, 0.08, 0)
	if rain_k > 0.05:
		_snd.volume_db = linear_to_db(rain_k) - (20.0 if _roof else 10.0)
		if not _snd.playing:
			_snd.play()
	elif _snd.playing:
		_snd.stop()
	_p.emitting = vis > 0.02
	_p.amount_ratio = vis
	if cam and _p.emitting:
		_p.global_position = cam.global_position + Vector3(0, 9, 0) - cam.global_transform.basis.z * 8.0
		if dust > rain_k:   # sand blows sideways, low and slow
			_dm.albedo_color = DUST_COL
			_dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED   # grains, not streaks
			_dm.albedo_texture = _soft
			_q.size = Vector2(0.22, 0.22)
			_pm.direction = Vector3(1, -0.1, 0.3)
			_pm.gravity = Vector3(6, -1, 1)
			_pm.initial_velocity_min = 10.0
			_pm.initial_velocity_max = 16.0
			_p.global_position = cam.global_position + Vector3(-14, 2, 0)
		else:
			_dm.albedo_color = RAIN_COL
			_dm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
			_dm.albedo_texture = null
			_q.size = Vector2(0.014, 0.38)
			_pm.direction = Vector3(0.05, -1, 0)
			_pm.gravity = Vector3(0, -9.8, 0)
			_pm.initial_velocity_min = 22.0
			_pm.initial_velocity_max = 28.0
	# morning fog in the villages (05:00-08:30): whiter, much closer
	var hour: float = fr.game_minutes / 60.0
	var village: bool = fr.villages.area_at(here) != "" or fr.coast.region_at(here) in ["shapua", "bhalu"]
	var mist := 1.0 if day and village and hour >= 5.0 and hour < 8.5 else 0.0
	fog_mul = lerpf(1.0, 0.35, k) * lerpf(1.0, 0.07, mist) * lerpf(1.0, 0.12, dust)
	fog_col = DAY_FOG.lerp(Color(0.5, 0.53, 0.57), k).lerp(Color(0.88, 0.9, 0.92), mist).lerp(Color(0.93, 0.79, 0.56), dust)
	# wet asphalt: dark + glossy, puddles with rain rings on top (also after dark, until it dries)
	_road.set_shader_parameter("roughness", lerpf(0.85, 0.12, wet))
	_road.set_shader_parameter("albedo", Color(0.62, 0.62, 0.66).lerp(Color(0.27, 0.28, 0.31), wet))
	_road.set_shader_parameter("specular", lerpf(0.5, 0.9, wet))
	_road.next_pass = _puddles if wet > 0.02 else null
	_puddles.set_shader_parameter("wet", wet)
	_puddles.set_shader_parameter("rain", rain_k)
	if not day:   # sunset / night own the grade
		fr._env.adjustment_brightness = 1.0
		fr._env.adjustment_saturation = 1.0
		fr._env.background_energy_multiplier = 1.0
		return
	# thunder: a slow swell (no strobe), sound 1-2 s later
	if raining:
		_flash_t -= delta
		if _flash_t <= 0.0:
			_flash_t = randf_range(12.0, 25.0)
			_flash_age = 0.0
			_thunder_in = randf_range(1.0, 2.2)
	_flash_age += delta
	_flash = _flash_age / 0.25 if _flash_age < 0.25 else maxf(0.0, 1.0 - (_flash_age - 0.25) / 0.9)   # 0.25 s rise, 0.9 s fade
	if _thunder_in > 0.0:
		_thunder_in -= delta
		if _thunder_in <= 0.0:
			Audio.sfx("boom", -16.0, 0.25)
	# grade: darker, greyer sky + sun under clouds. Dust is a bright ochre haze, not a dark storm.
	var gk := k * (1.0 - dust)
	fr._sun.light_energy = maxf(0.52, 1.3 * (1.0 - 0.6 * gk) * (1.0 - 0.1 * dust))   # never < 0.5 by day: traffic.gd reads that as night
	fr._env.background_energy_multiplier = 1.0 - 0.55 * gk
	fr._env.adjustment_enabled = true
	fr._env.adjustment_saturation = 1.0 - 0.3 * gk
	fr._env.adjustment_brightness = 1.0 - 0.1 * gk + 0.12 * dust + 0.35 * _flash
	fr._env.fog_light_color = fog_col
