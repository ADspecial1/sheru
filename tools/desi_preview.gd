extends Node3D
## G2 review stills in the real engine (grain swap, lettering, glow): street, KAPDA sign, KAPDA inside, DHABA,
## DHABA inside, vehicle line-up. Run (≤ 400 frames, PLAN §0b):
##   godot --always-on-top --path . --write-movie OUT/f.png --fixed-fps 8 --quit-after 52 res://tools/desi_preview.tscn

## [eye, target, sky]: auto close 3/4, the 6 traffic cars lined up close, KAPDA from its door, the dhaba at dusk.
const SHOTS := [[Vector3(-15.8, 1.4, -4.6), Vector3(-12.5, 0.8, -8.5), "day"], [Vector3(-9.5, 1.9, -14.5), Vector3(-10.5, 0.7, -24), "day"],
	[Vector3(-10.6, 1.7, 0.6), Vector3(2.5, 1.3, -0.2), "day"], [Vector3(-17, 2.0, 12.5), Vector3(0, 1.6, 21), "sunset"]]
## --props: the G2 street props in a row (customer side = +Z, toward the camera) + a walking cow and dog.
const PROP_SHOTS := [[Vector3(-4, 1.8, 6.5), Vector3(-4, 1.0, 0), "day"], [Vector3(5.5, 1.5, 4.5), Vector3(5.5, 0.6, 0), "day"],
	[Vector3(16, 4.0, 15), Vector3(16, 3.5, 0), "day"], [Vector3(-3, 1.6, 12), Vector3(-6, 0.6, 18), "day"]]
## --animals: the real animated animals (Toon + clips) at eye level.
const ANIMAL_SHOTS := [[Vector3(0, 1.6, 7.5), Vector3(0, 0.9, 0), "day"], [Vector3(10, 1.0, 4.0), Vector3(10, 0.4, 0), "day"],
	[Vector3(19.5, 2.0, 8.5), Vector3(19.5, 1.2, 0), "day"], [Vector3(10, 7, 20), Vector3(10, 0.5, 0), "day"]]
## --vehicles: the G2 street vehicles side by side, nose right (+X), + a cow for scale.
const VEH_SHOTS := [[Vector3(4, 2.2, 9), Vector3(4, 1.0, 0), "day"], [Vector3(21, 2.0, 7), Vector3(12.5, 1.5, 0), "day"],
	[Vector3(-6, 1.4, 4.5), Vector3(-3, 0.7, 0), "day"]]
var shots := SHOTS
var env: Environment
var sun: DirectionalLight3D
var sky := ""
var cam: Camera3D
var t := 0.0


func _ready() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -120, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(200, 200)
	ground.material_override = Beast.tex_mat("grass", 4.0, Color(0.7, 0.85, 0.6))
	add_child(ground)
	var road := MeshInstance3D.new()
	road.mesh = PlaneMesh.new()
	road.mesh.size = Vector2(12, 200)
	road.position = Vector3(-17, 0.02, 0)
	road.material_override = Beast.tex_mat("asphalt", 6.0, Color(0.6, 0.6, 0.64))
	add_child(road)
	if "--animals" in OS.get_cmdline_user_args():
		shots = ANIMAL_SHOTS
		var line := [["cow", Vector3(-2.2, 0, 0), "Walk"], ["buffalo", Vector3(1.6, 0, 0.5), "Graze"], ["dog", Vector3(8.5, 0, 0.5), "Walk"],
			["goat", Vector3(10.0, 0, -0.3), "Eat"], ["chicken", Vector3(11.3, 0, 0.6), "Eat"], ["pigeon", Vector3(12.0, 0, 1.0), "Idle"],
			["camel", Vector3(19, 0, 0), "Walk"], ["cow", Vector3(4.5, 0, -2.5), "Lie"], ["donkey", Vector3(16.0, 0, -1.5), "Idle"], ["horse", Vector3(22.5, 0, -1.0), "Graze"]]
		for a in line:
			Animals.spawn(self, a[0], a[1], PI + 0.6, a[2])   # faces the camera (+Z)
		cam = Camera3D.new()
		cam.fov = 55
		add_child(cam)
		cam.current = true
		return
	if "--vehicles" in OS.get_cmdline_user_args():
		shots = VEH_SHOTS
		for v in [["scooter", -5.5], ["cycle_rickshaw", -2.5], ["auto", 1.0], ["bus", 9.0]]:
			var m: Node3D = load("res://assets/world/cars/%s.glb" % v[0]).instantiate()
			m.position = Vector3(v[1], 0, 0)
			m.rotation.y = -PI / 2   # nose (-Z) to +X
			add_child(m)
		Animals.spawn(self, "cow", Vector3(-8.5, 0, -1.5), PI + 0.6)
		cam = Camera3D.new()
		cam.fov = 55
		add_child(cam)
		cam.current = true
		return
	if "--props" in OS.get_cmdline_user_args():
		shots = PROP_SHOTS
		var row := [["chai", -8.0], ["panipuri", -4.5], ["fruit", -1.0], ["boot", 2.6], ["paper", 4.6], ["paan", 7.0], ["dhol", 9.2],
			["shrine", 12.5], ["hoarding", 18.0], ["pole", 23.5]]
		for r in row:
			Desi.place(self, r[0], Vector3(r[1], 0, 0), 0.0, 400.0, false)
		DesiAnimal.spawn(self, "cow", Vector3(-6, 0, 18))
		DesiAnimal.spawn(self, "dog", Vector3(-4, 0, 16))
		cam = Camera3D.new()
		cam.fov = 60
		add_child(cam)
		cam.current = true
		return
	Desi.place(self, "kapda_house", Vector3(0, 0, 0))
	Desi.place(self, "dhaba", Vector3(0, 0, 20))
	for p in [Vector3(-3.5, 5.0, 0), Vector3(2, 3.4, 20)]:   # the store's warm interior lamps
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.8, 0.55)
		l.light_energy = 1.8
		l.omni_range = 12.0
		l.position = p
		add_child(l)
	var auto: Node3D = load("res://assets/world/cars/auto.glb").instantiate()
	auto.position = Vector3(-12.5, 0.02, -8.5)
	auto.rotation.y = PI - 0.7   # nose toward the camera (front = -Z)
	add_child(auto)
	var kinds := ["traffic_hatch", "traffic_sedan", "traffic_taxi", "traffic_lux", "traffic_pickup", "traffic_delivery"]
	for i in kinds.size():
		var car: Node3D = load("res://assets/world/cars/%s.glb" % kinds[i]).instantiate()
		car.position = Vector3(-17.5 + i * 2.9, 0.02, -24 + (i % 2) * 1.5)
		car.rotation.y = PI + 0.35   # noses toward the camera, slight 3/4
		add_child(car)
	cam = Camera3D.new()
	cam.fov = 60
	add_child(cam)
	cam.current = true


func _process(delta: float) -> void:
	t += delta
	var i := mini(int(t / 1.5), shots.size() - 1)
	if shots[i][2] != sky:   # the game's Poly Haven skies (freeroam W0), sun to match
		sky = shots[i][2]
		var m := PanoramaSkyMaterial.new()
		m.panorama = load("res://assets/world/sky/%s.hdr" % sky)
		env.sky.sky_material = m
		var dusk := sky == "sunset"
		sun.light_energy = 0.35 if dusk else 1.1
		sun.light_color = Color(1, 0.6, 0.35) if dusk else Color(1, 0.97, 0.92)
		sun.rotation_degrees = Vector3(-8 if dusk else -50, -60, 0)
		env.ambient_light_energy = 0.35 if dusk else 1.0
	cam.global_position = shots[i][0]
	cam.look_at(shots[i][1])
