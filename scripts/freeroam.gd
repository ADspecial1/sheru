extends Node3D
## Free roam = Sheru's life sim (Act 1, before the fall): Royal Heights + Singh Niwas, a garage of cars,
## bodyguards that step out with him, family members who give missions, unlimited money. Built in code.

const TrafficScript := preload("res://scripts/traffic.gd")
const PlayerScript := preload("res://scripts/player.gd")
const PalaceScript := preload("res://scripts/palace.gd")
const StreetScript := preload("res://scripts/street.gd")
const StoryScript := preload("res://scripts/story_runner.gd")
const Batcher := preload("res://scripts/batcher.gd")
const ZaraScript := preload("res://scripts/zara.gd")
const TurfScript := preload("res://scripts/turf.gd")
const CoastScript := preload("res://scripts/coast.gd")
const VillagesScript := preload("res://scripts/villages.gd")
const TerrainScript := preload("res://scripts/terrain.gd")
const FloraScript := preload("res://scripts/flora.gd")
const SeaScript := preload("res://scripts/sea.gd")
var sea            # the southern ocean
const GarageScript := preload("res://scripts/garage_ui.gd")
const LifeScript := preload("res://scripts/life.gd")
const JobsScript := preload("res://scripts/jobs.gd")
const LifeUIScript := preload("res://scripts/life_ui.gd")
const GunsScript := preload("res://scripts/guns.gd")
const GunsUIScript := preload("res://scripts/guns_ui.gd")
const VehicleHudScript := preload("res://scripts/vehicle_hud.gd")
const WeatherScript := preload("res://scripts/weather.gd")
const StoresScript := preload("res://scripts/stores.gd")      # G1 KAPDA + KHANA
const StoresUIScript := preload("res://scripts/stores_ui.gd")
const CarScript := preload("res://scripts/car.gd")
const HeliScript := preload("res://scripts/heli.gd")
const PlaneScript := preload("res://scripts/plane.gd")
const BoatScript := preload("res://scripts/boat.gd")
const RigScript := preload("res://scripts/camera_rig.gd")
const HudScript := preload("res://scripts/hud.gd")
const SenaScript := preload("res://scripts/sena.gd")

const BLOCK := 40.0
## G2 open rides: Sheru stays visible on the seat (local offset from the vehicle origin, -Z = front). Tune here.
const SEAT := {"scooter": Vector3(0, 0.15, 0.15), "cycle_rickshaw": Vector3(0, 0.45, -0.55), "jetski": Vector3(0, -0.12, 0.45), "boat": Vector3(-0.12, 0.32, 0.95)}
const ROAR_COOLDOWN := 3.0
const ROAD_W := 11.0
const HALF_BLOCKS := 7          # city spans -7..7 blocks (~600 m)
const VIKRANT_POS := Vector3(-4, 0, 3.5)
const RANA_POS := Vector3(4, 0, 3.5)
const TALK_DIST := 4.5
const GUARD_SLOTS := [Vector2(-1.8, 0.5), Vector2(1.8, 0.5), Vector2(1.0, 2.2)]   # (side, behind): left, right, back. Never in front (owner 2026-12-23)
const PAISA_UDAO_COST := 100000
const PIER_END := Vector3(130, 0, 686)   # SHERU PIER end platform (coast._pier at (130,0,400) + SOUTH, length 130)
## Family missions (talk to the NPC to start). car: car kind required; pts: checkpoints; time: limit (0 = none).
const FAMILY_MISSIONS := {
	"rana": {"title": "SHEHER KA DAURA", "car": "limo", "time": 0.0, "reward": 500000,
		"pts": [Vector3(60, 0, 20), Vector3(100, 0, -60), Vector3(-20, 0, -100), Vector3(0, 0, 24)],
		"start": "My lion is back! Take the limo, take the guards... today the city sees who the Singh family's lion is.",
		"win": "Well done, son. This city is yours... just take good care of it.",
		"need": "Get in the Royal Limo"},
	"vikrant": {"title": "GARAGE KA RAJA", "car": "supercar", "time": 75.0, "reward": 300000,
		"pts": [Vector3(20, 0, 60), Vector3(100, 0, 60), Vector3(100, 0, -20), Vector3(20, 0, -60), Vector3(-60, 0, -20), Vector3(0, 0, 24)],
		"start": "Want to race, little brother? Grab the Gold Lightning from the garage... let's see who's faster.",
		"win": "Hmm... you won today, Sheru. We'll see next time.",
		"fail": "Haha! You're still a kid. Come back later.",
		"need": "Take the Gold Lightning from the garage"},
}
const CASH_GOAL := 10000
const GOLD_POI := Color(1, 0.8, 0.25)
const PALETTE := [
	Color(0.96, 0.62, 0.25),  # saffron
	Color(0.93, 0.55, 0.62),  # jaipur pink
	Color(0.45, 0.72, 0.86),  # sky blue
	Color(0.72, 0.84, 0.45),  # lime
	Color(0.95, 0.9, 0.76),   # cream
	Color(0.85, 0.82, 0.8),   # concrete
	Color(0.55, 0.45, 0.65),  # lavender
]

var player
var car             # car Sheru is in, or the nearest one
var cars: Array = []
var guards: Array = []   # [{node, anim}]
var _guard_fwd := Vector3(0, 0, -1)
var npcs := {}           # id -> {pos, speech: Label3D, mark: Label3D}
var fam := ""            # active family mission id
var fam_i := 0
var fam_t := 0.0
var vik_node: Node3D
var _env: Environment
var weather: Node3D   # G20 (weather.gd): `weather.raining` for umbrella walkers
var _sun: DirectionalLight3D
var _sky: ProceduralSkyMaterial
var palace: PalaceScript
var street: StreetScript
var story: StoryScript
var zara: ZaraScript
var turf: TurfScript
var coast: CoastScript
var react: Node
var bazaar: Node3D
var villages: VillagesScript
var terrain: TerrainScript   # W2 countryside hills (flat fallback when the baked map is missing)
var flora: FloraScript       # W2 trees/rocks: baked forests + plant() for gardens
var traffic: Node3D            # scripts/traffic.gd (G4)
var trailer: Node3D = null   # story trailer running in this world (Game.trailer_on)
var sena: SenaScript         # SHER PHONE: troops (SHER SENA), MISTRI repairs, car blasts
var garage: GarageScript
var life: LifeScript
var jobs: JobsScript
var life_ui: LifeUIScript
var guns: GunsScript
var guns_ui: GunsUIScript
var stores: StoresScript
var stores_ui: StoresUIScript
var forsale: Array = []     # Dubey Cars display cars not bought yet
var showroom_built := false
const SHOWROOM := [["sherx", -15.0, -36.0], ["vajra", -15.0, -18.0], ["toofansv", -15.0, 0.0], ["rajav12", -15.0, 18.0], ["bijli", -15.0, 36.0],   # front row
		["hyper", 10.0, -40.0], ["racer", 10.0, -22.0], ["sonesher", 10.0, -4.0], ["bhoot", 10.0, 14.0], ["barfani", 10.0, 32.0]]   # back row: staggered
var _drift_m := 0.0
var _dealer_hi := false
var _wp_beam: MeshInstance3D
var _lift_lock := false
var _night_only: Array = []      # shown at night only
var _lamp_spots := PackedVector3Array()   # every streetlight bulb (world space): the LAMP_LIGHTS nearest get a real light at night
const LAMP_LIGHTS := 6   # + up to 2-3 firework flashes (traffic.gd) stays under the mobile 8-lights-per-mesh cap
var _lamp_lights: Array[OmniLight3D] = []
var _lamp_t := 0.0
var _bulb_mat: StandardMaterial3D  # streetlight bulbs: emission up at night
var _lines: Array = []        # dialogue queue: [npc id, text, secs, voice id]
var _line_t := 0.0
var _lines_done := Callable()
var _story_nodes: Array = []  # temporary mission props (docks gang, party decor)
var _contest_t := 0.0
var _contest_me := 0
var _contest_vik := 0
var checkpoint: Node3D
var rig
var controls
var money := 1000000000   # ₹100 Cr: Sheru is rich, money is for fun
var driving := false
var stage := 0
var cash_collected := 0
var gfx   # gfx.gd: reflections, blur, sun shafts, relief
var game_minutes := 9.0 * 60.0
var roar_cd := 0.0
var air_time := 0.0
var _greeted := false
var vikrant_speech: Label3D
var rng := RandomNumberGenerator.new()
var pickups: Array[Area3D] = []


func _ready() -> void:
	Beast.vis_range = 90.0
	var t0 := Time.get_ticks_msec()
	rng.seed = 1947
	_build_environment()
	terrain = TerrainScript.new()   # W2: before anything that plants on the land
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.load_map()
	flora = FloraScript.new()
	flora.name = "Flora"
	add_child(flora)
	_build_ground_and_roads()
	_build_city()
	_build_mansion()
	_build_props()
	coast = CoastScript.new()
	add_child(coast)
	coast.build(self)
	villages = VillagesScript.new()
	add_child(villages)
	villages.build(self)
	var tt := Time.get_ticks_msec()
	terrain.build()
	var tf := Time.get_ticks_msec()
	flora.build()
	if terrain.ok:
		var gr = load("res://scripts/grass.gd").new()
		gr.fr = self
		add_child(gr)
	print("[perf] terrain %d ms, flora %d ms" % [tf - tt, Time.get_ticks_msec() - tf])
	for a in Game.args():
		if a.begins_with("--terrain-dump="):
			_dump_terrain_features(a.substr(15))
	palace.staff(villages)
	_build_streets()

	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.position = Vector3(0, 1, 22)
	add_child(player)
	player.collision_mask |= 2 | 256   # ramps, palace floors (palace.gd plate)

	# Shahi Limo waits on the road outside the gate; the rest live in the Singh Niwas garage
	for c in [["limo", Vector3(7, 0.5, 22), PI / 2], ["supercar", Vector3(-11, 0.5, 5.5), PI],
			["suv", Vector3(-11, 0.5, 11.5), PI], ["redsport", Vector3(11, 0.5, 8), PI],
			["scooter", Vector3(24, 0.5, 84), 0.0], ["cycle_rickshaw", Vector3(24, 0.5, 89), 0.0], ["bus", Vector3(24, 0.5, 74), 0.0]]:   # G2 street rides parked by SHERU CHOWK (kerb of road x 20)
		var cb := CharacterBody3D.new()
		cb.set_script(CarScript)
		cb.kind = c[0]
		cb.position = c[1]
		cb.rotation.y = c[2]
		add_child(cb)
		cb.crashed.connect(_on_crash)
		cb.drift_score.connect(_on_drift)
		cars.append(cb)
	for who: String in VillagesScript.RIVAL_GARAGE:   # the rivals' cars outside their garages: take one and they come after it
		for k in 2:
			var rc := CharacterBody3D.new()
			rc.set_script(CarScript)
			rc.kind = {"naag": "traffic_suv", "bhalu": "traffic_lux"}[who]
			rc.position = VillagesScript.RIVAL_GARAGE[who] + Vector3(-14.0 - k * 3.6, 0.5, -1)   # the shed is on the other side
			rc.rotation.y = PI
			rc.set_meta("rival", who)
			add_child(rc)
			rc.crashed.connect(_on_crash)
			rc.drift_score.connect(_on_drift)
			cars.append(rc)
	car = cars[0]
	_build_dealer()
	for i in Game.garage.size():
		_deliver_home(Game.garage[i], i)
	_build_hidden_cars()
	# SHERU ONE on the roof helipad (appended last: story code uses cars[0]/cars[1])
	var heli := CharacterBody3D.new()
	heli.set_script(HeliScript)
	heli.coast = coast
	heli.position = Vector3(-26, PalaceScript.ROOF + 0.3, (PalaceScript.PALACE.position.y + PalaceScript.PALACE.end.y) / 2)
	heli.rotation.y = PI / 2
	add_child(heli)
	heli.crashed.connect(_on_crash)
	cars.append(heli)
	# SHER-1 private jet at SHERU INTERNATIONAL AIRPORT (coast._airport, Sher Nagar), nose to the runway
	var jet := CharacterBody3D.new()
	jet.set_script(PlaneScript)
	jet.coast = coast
	jet.runway = CoastScript.RUNWAY
	jet.position = CoastScript.JET_PARK + Vector3(0, 0.3, 0)
	add_child(jet)
	jet.crashed.connect(_on_crash)
	cars.append(jet)
	# LION ONE: the same jet on SHERU AIRSTRIP (Sone Ka Tapu), at the south end, nose up the strip
	var lion := CharacterBody3D.new()
	lion.set_script(PlaneScript)
	lion.title = "LION ONE"
	lion.coast = coast
	lion.runway = CoastScript.AIRSTRIP
	lion.position = Vector3(CoastScript.AIRSTRIP.get_center().x, 0.3, CoastScript.AIRSTRIP.end.y - 18.0)
	add_child(lion)
	lion.crashed.connect(_on_crash)
	cars.append(lion)
	# jet ski + speedboat moored at the end of SHERU PIER (south beach)
	sea = SeaScript.new()   # the southern ocean: islands, cruise terminal, SHERU SAMRAT
	add_child(sea)
	sea.build(self)
	for b in [["jetski", PIER_END + Vector3(11, 0, 0), PI], ["boat", PIER_END + Vector3(-13, 0, -2), PI]] + sea.moorings():
		var bt := CharacterBody3D.new()
		bt.set_script(BoatScript)
		bt.kind = b[0]
		bt.coast = coast
		bt.position = b[1]
		bt.rotation.y = b[2]   # nose out to sea
		add_child(bt)
		if bt.kind == "cruise":
			sea.ship = bt
			sea.party(bt, Vector3(0, BoatScript.LIDO, 16), PI, "SHERU SAMRAT DECK PARTY!", 10.0)
		bt.crashed.connect(_on_crash)
		cars.append(bt)
	_spawn_traffic()
	traffic = TrafficScript.new()   # G4 living streets: walkers, cows, horns, Diwali nights (own _process)
	traffic.name = "Traffic"
	add_child(traffic)
	traffic.setup(self)
	bazaar = load("res://scripts/bazaar.gd").new()   # G22 GHANTA GHAR CHOWK, Old City (west outskirts)
	add_child(bazaar)
	bazaar.setup(self)

	controls = Control.new()
	controls.set_script(HudScript)
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(controls)
	controls.button_pressed.connect(_on_button)
	ui.add_child(VehicleHudScript.new().setup(self))
	gfx = load("res://scripts/gfx.gd").new()
	gfx.fr = self
	add_child(gfx)
	weather = WeatherScript.new().setup(self)   # G20 monsoon / dust / village morning fog
	add_child(weather)   # G14: after controls, so it sees touches first
	var gl := CanvasLayer.new()   # MERI GAADIYAN screen above the HUD
	gl.layer = 5
	add_child(gl)
	garage = GarageScript.new()
	gl.add_child(garage)
	garage.action.connect(_on_garage)
	life_ui = LifeUIScript.new()
	gl.add_child(life_ui)
	life_ui.action.connect(_on_life)
	guns_ui = GunsUIScript.new()
	gl.add_child(guns_ui)
	stores_ui = StoresUIScript.new()
	gl.add_child(stores_ui)

	rig = Node3D.new()
	rig.set_script(RigScript)
	add_child(rig)
	rig.target = player
	rig.controls = controls
	rig.yaw = 0.0
	rig.exclude(player)
	for c in cars:
		rig.exclude(c)
	rig.global_position = player.global_position

	player.controls = controls
	player.rig = rig
	for c in cars:
		c.controls = controls

	_build_vikrant()
	_build_rana()
	_build_guards()
	street = StreetScript.new()
	add_child(street)
	street.setup(self)
	turf = TurfScript.new()
	add_child(turf)
	turf.setup(self)
	zara = ZaraScript.new()
	add_child(zara)
	zara.setup(self)
	sena = SenaScript.new()
	add_child(sena)
	sena.setup(self)
	life = LifeScript.new()
	add_child(life)
	life.setup(self)
	jobs = JobsScript.new()
	add_child(jobs)
	jobs.setup(self)
	life_ui.life = life
	life_ui.jobs = jobs
	player.fr = self
	react = load("res://scripts/react.gd").new()   # punches, cars, fear: how people take it
	add_child(react)
	react.setup(self)
	guns = GunsScript.new()
	add_child(guns)
	guns.setup(self)
	guns_ui.guns = guns
	stores = StoresScript.new()
	add_child(stores)
	stores.setup(self)
	stores.ui = stores_ui
	stores_ui.stores = stores
	var radio := preload("res://scripts/radio.gd").new()   # G3 SHER FM car radio
	add_child(radio)
	radio.setup(self)
	var gps := preload("res://scripts/gps_voice.gd").new()   # G7 Hindi GPS voice (turns, U-turn, arrival)
	add_child(gps)
	gps.setup(self)
	if life.offline_earned > 0:
		controls.banner("WELCOME BACK!", "Your businesses earned ₹%s" % LifeScript._fmt(life.offline_earned), 4.0)
	story = StoryScript.new()
	add_child(story)
	story.setup(self)
	_build_hoardings()
	controls.world_tap.connect(_on_world_tap)
	Cloud.updated.connect(_on_cloud)
	_on_cloud()
	var pois := [{"pos": Vector3(0, 0, -20), "color": GOLD_POI, "name": "SINGH NIWAS"},
		{"pos": Vector3(TAAJ_BLOCK.x * BLOCK, 0, TAAJ_BLOCK.y * BLOCK), "color": Color(0.9, 0.9, 1), "name": "TAAJ TOWER"},
		{"pos": StreetScript.DEALER_POS, "color": Color(0.1, 0.9, 0.5), "name": "DUBEY CARS"},
		{"pos": DOCKS_POS, "color": Color(0.4, 0.4, 0.45), "name": "DOCKS"},
		{"pos": preload("res://scripts/bazaar.gd").C, "color": Color(0.95, 0.55, 0.2), "name": "GHANTA GHAR"},
		{"pos": Vector3(0, 0, 370 + CoastScript.SOUTH), "color": Color(1, 0.85, 0.5), "name": "SHERU BEACH"},
		{"pos": Vector3(CoastScript.SAND - 25, 0, -CoastScript.SAND + 25), "color": Color(1, 0.3, 0.25), "name": "SHER DEEP"},
		{"pos": CoastScript.ISLE + Vector3(0, 0, -60), "color": Color(1, 0.8, 0.25), "name": "SONE KA TAPU", "region": 260.0},
		{"pos": CoastScript.ISLE + Vector3(200, 0, 120), "color": Color(0.85, 0.85, 0.9), "name": "AIRSTRIP"},
		{"pos": CoastScript.HILLS, "color": Color(0.4, 0.8, 0.4), "name": "PINE HILLS", "region": 700.0},
		{"pos": CoastScript.FORT, "color": Color(1, 0.7, 0.35), "name": "SAND FORT", "region": 700.0},
		{"pos": CoastScript.HARBOUR, "color": Color(0.6, 0.75, 1), "name": "HARBOUR CITY", "region": 650.0},
		{"pos": Vector3(20, 0, 120), "color": Color(0.3, 0.85, 0.35), "name": "SHERU GARDEN"},
		{"pos": GunsScript.SHOP_POS, "color": Color(1, 0.4, 0.2), "name": "BANDOOK GHAR"},
		{"pos": StoresScript.KAPDA_POS, "color": Color(0.85, 0.5, 1), "name": "SHER KAPDA HOUSE"},
		{"pos": StoresScript.BHOJAN_POS, "color": Color(1, 0.6, 0.2), "name": "SHER BHOJAN"},
		{"pos": CoastScript.NAGAR, "color": Color(0.95, 0.85, 0.3), "name": "SHER NAGAR", "region": 950.0},
		{"pos": PIER_END, "color": Color(0.3, 0.8, 1), "name": "JET SKI + BOAT"},
		{"pos": SeaScript.QUAY + Vector3(0, 0, 60), "color": Color(0.35, 0.75, 1), "name": "CRUISE TERMINAL"},
		{"pos": SeaScript.ISLES[0][0], "color": Color(1, 0.45, 0.7), "name": "MASTI TAPU", "region": 190.0},
		{"pos": SeaScript.ISLES[1][0], "color": Color(1, 0.8, 0.25), "name": "KHAZANA TAPU", "region": 230.0},
		{"pos": SeaScript.ISLES[2][0], "color": Color(0.5, 0.8, 0.9), "name": "MACHHI GAON", "region": 160.0},
		{"pos": SeaScript.ISLES[3][0], "color": Color(1, 0.4, 0.2), "name": "JWALA TAPU", "region": 330.0},
		{"pos": SeaScript.ISLES[4][0], "color": Color(0.8, 0.8, 0.85), "name": "SHER CHATTAAN", "region": 120.0},
		{"pos": CoastScript.SHAPUA, "color": Color(1, 0.6, 0.2), "name": "SHAPUA GAON", "region": 950.0},
		{"pos": CoastScript.BHALU, "color": Color(0.75, 0.5, 0.3), "name": "BHALU GAON", "region": 1350.0},
		{"pos": Vector3(CoastScript.LAKE.get_center().x, 0, CoastScript.LAKE.get_center().y), "color": Color(0.5, 0.8, 1), "name": "SHERU SAGAR", "region": 600.0}]
	pois.append_array([{"pos": Vector3(-25, 0, 9), "color": Color(1, 0.8, 0.25), "name": "SHERU GARAGE"},
		{"pos": VillagesScript.DEALER["bhalu"], "color": Color(0.75, 0.5, 0.25), "name": "BHALU MOTORS"},
		{"pos": VillagesScript.DEALER["naag"], "color": Color(0.3, 0.75, 0.35), "name": "SAANP MOTORS"}])
	_pois = pois + villages.pins()
	controls.map_half = CoastScript.WORLD.size.x / 2.0 + 100.0   # the whole continent
	controls.map_land = CoastScript.WORLD
	controls.map_area = CoastScript.WORLD.merge(Rect2(-1700, 2450, 4600, 2450))
	for i in SeaScript.ISLES.size():
		var line := PackedVector2Array()
		for k in 36:
			var a := wrapf(k * TAU / 36.0, -PI, PI)
			line.append(Vector2(SeaScript.ISLES[i][0].x, SeaScript.ISLES[i][0].z) + Vector2.from_angle(a) * SeaScript.edge(i, a))
		controls.map_tapu.append([line, SeaScript.ISLES[i][3]])
	controls.map_lake = CoastScript.LAKE
	controls.map_isles = [[CoastScript.ISLE, 260.0, Color("c79a45"), ""], [CoastScript.HILLS, 700.0, Color("35604f"), "pine"],
		[CoastScript.FORT, 700.0, Color("c08a52"), "dune"], [CoastScript.HARBOUR, 650.0, Color("5f7084"), "block"],
		[CoastScript.NAGAR, CoastScript.NAGAR_H, Color("7f8f45"), "crop"], [CoastScript.SHAPUA, CoastScript.SHAPUA_H, Color("a08d3f"), "crop"],
		[CoastScript.BHALU, CoastScript.BHALU_H, Color("3c5c3a"), "pine"]]
	controls.map_roads = coast.map_roads
	for i in 18:
		_spawn_pickup()
	var rc := []
	for i in range(-HALF_BLOCKS - 1, HALF_BLOCKS + 1):
		rc.append(_road_coord(i))
	controls.road_coords = rc
	controls.road_w = ROAD_W
	controls.mansion_rect = PalaceScript.ESTATE
	_update_map_npcs()
	if Game.roam_done.has("wapsi"):
		stage = 4
		controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", _next_hint())
	else:
		_set_stage(0)
	Audio.music("music_menu")
	# phone budget: merge thousands of static boxes into a few MultiMeshes per 80 m cell
	for mmi in find_children("*", "MultiMeshInstance3D", true, false):   # static props/boxes: no shadow pass
		(mmi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in find_children("*", "MeshInstance3D", true, false):   # G8: small static props (diagonal < 1.5 m) skip the shadow pass; bodies/cars/physics props keep theirs
		if mi.mesh and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and (mi.global_transform.basis * mi.mesh.get_aabb().size).length() < 1.5:
			var p: Node = mi.get_parent()
			while p != self and not (p is PhysicsBody3D and not p is StaticBody3D):
				p = p.get_parent()
			if p == self:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cv := CITY_VIS + 120.0   # G8: city props end just past the buildings (the range is measured to the 160 m cell's centre)
	var nb: int = Batcher.meshes(self, _bld_meshes, 160.0, CITY_VIS + 80.0)   # ~600 city buildings → a few batches per cell
	_bld_meshes.clear()
	print("[perf] batched %d building meshes" % nb)
	var n: int = Batcher.run(self, 160.0, cv) + Batcher.run(palace.root) + Batcher.run(street, 160.0, cv) + Batcher.run(coast, 640.0) + Batcher.run(villages)
	print("[perf] batched %d boxes, world built in %d ms" % [n, Time.get_ticks_msec() - t0])


# ---------------------------------------------------------------- world

const DAY_FOG := Color(0.74, 0.83, 0.95)
const DAY_FOG_BEGIN := 130.0
const DAY_FOG_END_CITY := 520.0     # buildings end at CITY_VIS: ~45 % fog there
const DAY_FOG_END_OPEN := 1600.0    # out in the regions you can see far
const CITY_VIS := 300.0


func _build_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.35, 0.55, 0.85)
	sky_mat.sky_horizon_color = Color(0.95, 0.78, 0.6)
	sky_mat.ground_horizon_color = Color(0.9, 0.75, 0.6)
	sky_mat.sun_angle_max = 30.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.sky_material = _pano("day")   # W0: real CC0 cloud skies (Poly Haven, assets/world/sky), procedural kept for tint
	sky.radiance_size = Sky.RADIANCE_SIZE_64   # phone: tiny reflection probe
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.glow_enabled = true   # gold + lamps bloom
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true   # film grade: a bit richer, a bit punchier
	env.adjustment_saturation = 1.3
	env.adjustment_contrast = 1.06
	env.fog_enabled = true
	# Day = depth fog: clear up to DAY_FOG_BEGIN, then a light blue fade that hides the city's building cut-off
	# (was exponential 0.0045 beige: every aerial read washed-out). Night/sunset switch back to exponential.
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = DAY_FOG_BEGIN
	env.fog_depth_end = DAY_FOG_END_CITY
	env.fog_light_color = DAY_FOG
	env.fog_density = 1.0
	env.fog_sky_affect = 0.25          # W0: let the real clouds show through
	env.fog_aerial_perspective = 0.6   # fog takes the sky's colour, so far buildings melt into it
	var we := WorldEnvironment.new()
	we.environment = env
	_env = env
	_sky = sky_mat
	_sky_res = sky
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -35, 0)
	sun.light_color = Color(1.0, 0.9, 0.75)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL   # one shadow pass (phone)
	add_child(sun)
	_sun = sun


## W2 bake input: everything in the countryside that must stay on flat ground (see scripts/terrain.gd).
func _dump_terrain_features(path: String) -> void:
	var W: Rect2 = CoastScript.WORLD
	var L: Rect2 = CoastScript.LAKE
	var out := {"world": [W.position.x, W.position.y, W.size.x, W.size.y], "lake": [L.position.x, L.position.y, L.size.x, L.size.y],
		"step": TerrainScript.STEP, "flat": TerrainScript.FLAT, "regions": [], "links": [], "stops": [], "keep": []}
	for isl in CoastScript.ISLANDS:
		out["regions"].append([isl[0].x, isl[0].z, isl[1]])
	for l in CoastScript.LINKS:
		out["links"].append([l[0].x, l[0].z, l[1].x, l[1].z])
	for st in CoastScript.STOPS:
		out["stops"].append([st[1].x, st[1].z])
	for k in villages._keep:
		out["keep"].append([k[0].x, k[0].z, k[1]])
	out["river"] = []
	for rp in TerrainScript.river_points():
		out["river"].append([rp.x, rp.y])
	out["river_half"] = TerrainScript.RIVER_HALF
	out["spring"] = [TerrainScript.RIVER[0].x, TerrainScript.RIVER[0].y, TerrainScript.SPRING_R]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("[terrain] features -> ", path)
	get_tree().quit()


## Poly Haven sky panorama by name (day / sunset / night), cached.
var _sky_res: Sky
var _panos := {}
func _pano(n: String) -> PanoramaSkyMaterial:
	if not _panos.has(n):
		var m := PanoramaSkyMaterial.new()
		m.panorama = load("res://assets/world/sky/%s.hdr" % n)
		m.energy_multiplier = {"day": 1.0, "sunset": 1.1, "night": 0.35}[n]
		_panos[n] = m
	return _panos[n]


func _static_box(pos: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO, rough := 0.85) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation = rot
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	sb.add_child(col)
	Beast.part(sb, Beast.box(size), color, Vector3.ZERO, Vector3.ONE, Vector3.ZERO, rough)
	add_child(sb)
	return sb


func _road_coord(i: int) -> float:
	# Roads run between blocks: at +-20, +-60, ...
	return BLOCK * 0.5 + BLOCK * i


func _build_ground_and_roads() -> void:
	var span := BLOCK * (HALF_BLOCKS * 2 + 2)
	_static_box(Vector3(0, -0.5, 0), Vector3(span, 1, span), Color(0.78, 0.7, 0.55))
	var road_col := Color(0.22, 0.22, 0.24)
	var ends: Array = [-span / 2.0]
	for k in range(-HALF_BLOCKS - 1, HALF_BLOCKS + 1):
		ends.append(_road_coord(k))
	ends.append(span / 2.0)
	var dashes: Array = []
	var zebra: Array = []
	for i in range(-HALF_BLOCKS - 1, HALF_BLOCKS + 1):
		var c := _road_coord(i)
		for n in ends.size() - 1:   # road pieces between junctions; none inside the Singh Niwas estate
			var a: float = ends[n]
			var b: float = ends[n + 1]
			var m := (a + b) / 2.0
			var l := b - a
			for along_x in [false, true]:
				var at := Vector3(m, 0, c) if along_x else Vector3(c, 0, m)
				if _in_estate(at):
					continue
				var rm := Beast.part(self, Beast.box(Vector3(l, 0.04, ROAD_W) if along_x else Vector3(ROAD_W, 0.04, l)), road_col, at + Vector3(0, 0.035 if not along_x else 0.02, 0))   # z roads 1.5 cm above x roads: crossings never coplanar
				rm.material_override = Beast.tex_mat("asphalt", 6.0, Color(0.62, 0.62, 0.66))
				# markings: dashed centre line, zebra crossing + stop line at both junction ends
				var dir := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
				var side := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
				var yaw := PI / 2 if along_x else 0.0
				var clear := ROAD_W / 2.0 + 4.0
				var t := a + clear
				while t + 3.0 < b - clear:
					dashes.append(Transform3D(Basis(Vector3.UP, yaw), (at - dir * at.dot(dir)) + dir * (t + 1.5) + Vector3.UP * 0.07))
					t += 7.0
				for e in [a, b]:
					if absf(e) >= span / 2.0 - 1.0:
						continue
					var inward := 1.0 if e == a else -1.0
					for k in 6:
						var off := -ROAD_W / 2.0 + 1.0 + k * (ROAD_W - 2.0) / 5.0
						zebra.append(Transform3D(Basis(Vector3.UP, yaw), (at - dir * at.dot(dir)) + dir * (e + inward * (ROAD_W / 2.0 + 1.6)) + side * off + Vector3.UP * 0.07))
	_lines_mm(dashes, Vector3(0.25, 0.02, 3.0), Color(0.95, 0.9, 0.7))
	_lines_mm(zebra, Vector3(0.8, 0.02, 2.6), Color(0.96, 0.96, 0.94))


func _lines_mm(xforms: Array, size: Vector3, col: Color) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Beast.box(size)
	mm.mesh.surface_set_material(0, Beast.mat(col, 0.6))
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)


func _in_estate(p: Vector3) -> bool:
	return PalaceScript.ESTATE.has_point(Vector2(p.x, p.z)) and absf(p.x) < 53.0 and p.z > -53.0 and p.z < 13.0


func _build_city() -> void:
	for bx in range(-HALF_BLOCKS, HALF_BLOCKS + 1):
		for bz in range(-HALF_BLOCKS, HALF_BLOCKS + 1):
			if _in_estate(Vector3(bx * BLOCK, 0, bz * BLOCK)):
				continue  # Singh Niwas estate
			if Vector2i(bx, bz) in CoastScript.PARK_BLOCKS:
				continue  # gardens (coast.gd)
			if Vector2i(bx, bz) in StreetScript.special_blocks():
				continue  # gang addas, thana, Dubey Cars (street.gd / _build_dealer)
			if bx == TAAJ_BLOCK.x and bz == TAAJ_BLOCK.y:
				_taaj_tower(Vector3(bx * BLOCK, 0, bz * BLOCK))
				continue
			var center := Vector3(bx * BLOCK, 0, bz * BLOCK)
			var usable := BLOCK - ROAD_W - 3.0
			var n := rng.randi_range(1, 3)
			if n == 1:
				_building(center, Vector2(usable, usable))
			else:
				var w := usable / 2.0 - 1.0
				for q in 4:
					if rng.randf() < 0.75:
						var off := Vector3((q % 2) * 2 - 1, 0, (q / 2) * 2 - 1) * (w / 2.0 + 0.5)
						_building(center + off, Vector2(w, w))
					else:
						_chai_stall(center + Vector3((q % 2) * 2 - 1, 0, (q / 2) * 2 - 1) * (w / 2.0))


const TAAJ_BLOCK := Vector2i(2, -2)


## TAAJ TOWER: the city's supertall (original design): six stacked hexagonal glass tiers that taper,
## gold bands at each setback, a long spire with a red beacon. Seen from anywhere (no fog, no culling).
func _taaj_tower(pos: Vector3) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.68, 0.8)
	glass.metallic = 0.7
	glass.roughness = 0.12
	glass.disable_fog = true
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.78, 0.3)
	gold.metallic = 0.45
	gold.roughness = 0.3
	gold.disable_fog = true
	var sb := StaticBody3D.new()
	sb.position = pos
	add_child(sb)
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 13.0
	cs.height = 60.0
	col.shape = cs
	col.position.y = 30.0
	sb.add_child(col)
	var foot := CylinderMesh.new()   # the drawn base is a hexagon: its corners stood outside the round shape
	foot.radial_segments = 6
	foot.rings = 1
	foot.top_radius = 14.0
	foot.bottom_radius = 14.0
	foot.height = 8.0
	var fc := CollisionShape3D.new()
	fc.shape = foot.create_convex_shape()
	fc.position.y = 4.0
	sb.add_child(fc)
	var y := 0.0
	var r := 14.0
	for tier in 6:
		var h := 52.0 - tier * 6.0
		var cyl := CylinderMesh.new()
		cyl.radial_segments = 6
		cyl.rings = 1
		cyl.top_radius = r * 0.86
		cyl.bottom_radius = r
		cyl.height = h
		_tower_piece(sb, cyl, glass, Vector3(0, y + h / 2, 0), tier * 0.3)
		var band := CylinderMesh.new()
		band.radial_segments = 6
		band.top_radius = r * 0.9
		band.bottom_radius = r * 0.9
		band.height = 1.6
		_tower_piece(sb, band, gold, Vector3(0, y + h, 0), tier * 0.3)
		y += h
		r *= 0.78
	var spire := CylinderMesh.new()
	spire.top_radius = 0.15
	spire.bottom_radius = r * 0.7
	spire.height = 70.0
	_tower_piece(sb, spire, gold, Vector3(0, y + 35.0, 0), 0.0)
	var beacon := OmniLight3D.new()
	beacon.light_color = Color(1, 0.1, 0.1)
	beacon.omni_range = 30.0
	beacon.position.y = y + 71.0
	sb.add_child(beacon)
	var bulb := SphereMesh.new()
	bulb.radial_segments = 10   # phone budget
	bulb.rings = 5
	bulb.radius = 0.8
	bulb.height = 1.6
	var red := StandardMaterial3D.new()
	red.emission_enabled = true
	red.emission = Color(1, 0.1, 0.1)
	red.emission_energy_multiplier = 4.0
	red.disable_fog = true
	_tower_piece(sb, bulb, red, Vector3(0, y + 71.0, 0), 0.0)
	var plate := Label3D.new()   # name over the entrance
	plate.text = "TAAJ TOWER"
	plate.font_size = 160
	plate.outline_size = 24
	plate.modulate = Color(1, 0.85, 0.35)
	plate.position = Vector3(0, 8, 13.5)
	sb.add_child(plate)
	print("[freeroam] Taaj Tower height %.0f m" % (y + 72.0))


func _tower_piece(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3, yaw: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation.y = yaw
	parent.add_child(mi)


const TOWERS := ["skyscraper_XST1j6kYsL", "low_building_9fEKMpTsAi", "low_building_BscTSjaMQ0", "low_building_tuieC1Pj0a", "low_building_zfjlejAxB7"]
const MIDRISE := ["big_building_AVCS8jUd2l", "building_ZSYgIuHfYb", "small_building_gyjF60t7CG", "small_building_yLvnMqC9ZG"]
const HOUSES := ["house_7VSVwAg2T3", "house_gAIES4rNfE", "two_story_house_QsF9E0PqyN", "two_story_house_htvFgnVP4d", "two_story_house_sGgL4Nt7I7"]
var _bld_cache := {}


## A CC0 building (assets/world/buildings, see assets/world/LICENSES.md) fitted to the plot, with a box collider.
## Downtown (near Singh Niwas) = towers, then mid-rise, outskirts = houses.
func _building(center: Vector3, footprint: Vector2) -> void:
	var ring := maxf(absf(center.x), absf(center.z)) / BLOCK
	var pool: Array = TOWERS if ring <= 1.5 and footprint.x > 10 else (MIDRISE if ring <= 2.5 else HOUSES)
	var id: String = pool[rng.randi() % pool.size()]
	if not _bld_cache.has(id):
		_bld_cache[id] = load("res://assets/world/buildings/%s.glb" % id)
	var m: Node3D = _bld_cache[id].instantiate()
	var aabb := AABB()
	var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visibility_range_end = CITY_VIS   # big city: the day fog fades them out (phone budget)
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bb: AABB = (mi as MeshInstance3D).get_aabb()
		var xf := _rel_xform(mi, m)
		bb = xf * bb
		aabb = bb if first else aabb.merge(bb)
		first = false
	var sc := minf(footprint.x / aabb.size.x, footprint.y / aabb.size.z) * rng.randf_range(0.8, 0.95)
	sc = minf(sc, 48.0 / aabb.size.y)   # cap skyline height
	var tall := 1.8 if pool == TOWERS else 1.0   # downtown skyline stretched up
	var sb := StaticBody3D.new()
	sb.position = center
	sb.rotation.y = PI / 2 * rng.randi_range(0, 3)
	add_child(sb)
	m.scale = Vector3(sc, sc * tall, sc)
	m.position = -Vector3(aabb.get_center().x, aabb.position.y * tall, aabb.get_center().z) * sc
	sb.add_child(m)
	_tint_building(m, id, pool)
	var top := aabb.size.y * sc * tall
	var foot := Vector3(aabb.size.x * sc, 0, aabb.size.z * sc)
	if pool != HOUSES:   # pitched roofs: the slab floated over the ridge
		Beast.part(sb, Beast.box(Vector3(foot.x * 1.04, 0.45, foot.z * 1.04)), Color(0.55, 0.54, 0.52), Vector3(0, top, 0))   # concrete parapet (was a toy gold band)
	Beast.part(sb, Beast.box(Vector3(foot.x * 1.03, 0.6, foot.z * 1.03)), Color(0.35, 0.3, 0.27), Vector3(0, 0.3, 0))
	if pool != HOUSES and footprint.x > 9 and rng.randf() < 0.3:
		_billboard(sb, Vector3(0, top + 0.2, 0), minf(foot.x, foot.z) * 0.8)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = aabb.size * sc * Vector3(1, tall, 1)
	col.shape = shape
	col.position.y = shape.size.y / 2
	sb.add_child(col)


const DISTRICT_TINT := {   # grown-up paint per district (owner 2026-12-12: "not for kids"), multiplied over CC0 photo grain
	"mid": [Color(0.96, 0.88, 0.74), Color(0.9, 0.8, 0.66), Color(0.98, 0.96, 0.9), Color(0.86, 0.74, 0.62), Color(0.84, 0.84, 0.8)],
	"house": [Color(0.98, 0.93, 0.82), Color(0.95, 0.84, 0.66), Color(0.82, 0.8, 0.74), Color(0.86, 0.88, 0.8), Color(0.98, 0.97, 0.94)],
	"tower": [Color(0.86, 0.86, 0.84), Color(0.78, 0.76, 0.72), Color(0.94, 0.92, 0.88)],
}
const ROOF_TINT := [Color(0.62, 0.34, 0.25), Color(0.38, 0.4, 0.42), Color(0.5, 0.3, 0.24)]   # terracotta / slate
var _glass: StandardMaterial3D
var _bld_meshes: Array = []   # G8: building GLB meshes, merged by Batcher.meshes() after the world is built


## Real-world finish for a CC0 building: each surface gets a role from its material name (window, roof, door,
## trim, brick, wall) → world-triplanar Poly Haven grain (plaster / concrete / brick / planks) in muted paint,
## dark reflective glass. Materials come from Beast.tex_mat's cache, so the whole city shares ~25 of them.
func _tint_building(m: Node3D, _id: String, pool: Array) -> void:
	var kind := "tower" if pool == TOWERS else ("mid" if pool == MIDRISE else "house")
	var pal: Array = DISTRICT_TINT[kind]
	var wall: Color = pal[rng.randi() % pal.size()]
	rng.randi()   # was the per-building roof pick; still drawn so the rest of the city layout stays the same
	var roof: Color = ROOF_TINT[hash(_id) % ROOF_TINT.size()]   # G8: one roof per model, so painted copies share a batch
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.1, 0.14, 0.18)
		_glass.metallic = 0.7
		_glass.roughness = 0.08
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			var src := mesh.surface_get_material(si)
			var n := (src.resource_name if src else "").to_lower()
			var mat: Material
			if "window" in n:
				mat = _glass
			elif "roof" in n:
				mat = Beast.tex_mat("concrete", 3.0, roof, 0.9)
			elif "door" in n or "brown" in n:
				mat = Beast.tex_mat("planks", 2.0, Color(0.62, 0.48, 0.36), 0.8)
			elif "brick" in n:
				mat = Beast.tex_mat("brick", 2.5, Color(1.0, 0.9, 0.85), 0.9)
			elif "border" in n or "grey" in n:
				mat = Beast.tex_mat("concrete", 3.0, Color(0.72, 0.7, 0.67), 0.9)
			else:
				mat = Beast.tex_mat("concrete" if kind == "tower" else "plaster", 3.0, wall, 0.9)
			(mi as MeshInstance3D).set_surface_override_material(si, mat)
		mi.set_meta("tint", wall)
		_bld_meshes.append(mi)


const POSTERS := ["sheru", "vikrant", "taaj", "chai"]
var _poster_mats := {}


var _ad_seen := {}   # billboard -> seconds until it may count again
var _ad_tick := 0.0

## Sponsor impressions: a sponsor billboard on screen within 120 m counts once per 10 s.
func _count_ad_views(delta: float) -> void:
	_ad_tick += delta
	if _ad_tick < 1.0 or Cloud.ads.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	for bb in _ad_seen.keys():
		_ad_seen[bb] -= _ad_tick
	_ad_tick = 0.0
	for bb in get_tree().get_nodes_in_group("ad_slot"):
		if not bb.has_meta("ad") or _ad_seen.get(bb, 0.0) > 0.0:
			continue
		var p: Vector3 = (bb.get_meta("face") as Node3D).global_position
		if cam.global_position.distance_to(p) < 120.0 and cam.is_position_in_frustum(p):
			Cloud.view(bb.get_meta("ad"))
			_ad_seen[bb] = 10.0


## Cloud content changed: story list for the big map; sponsor creatives on every 2nd billboard (L11).
func _on_cloud() -> void:
	controls.stories = []
	if story:
		for ch in story.chapters():
			var st: String = "DONE  " if ch[1] >= ch[2] else ("NOW  " if not story.next.is_empty() and story.next["story"] == ch[0] else "LOCKED  ")
			controls.stories.append(st + str(ch[0]["pack"].get("title", "")).to_upper())
	var slots := get_tree().get_nodes_in_group("ad_slot")
	for i in slots.size():
		var face: MeshInstance3D = slots[i].get_meta("face")
		if Cloud.ads.size() > 0 and (i % 2 == 0 or slots[i].has_meta("prime")):
			var ad: Dictionary = Cloud.ads[(i / 2 + i) % Cloud.ads.size()]
			var m := StandardMaterial3D.new()
			m.albedo_texture = ad["texture"]
			m.emission_enabled = true
			m.emission_texture = ad["texture"]
			m.emission_energy_multiplier = 0.35
			face.material_override = m
			slots[i].set_meta("ad", ad["id"])
			slots[i].set_meta("sponsor", ad["sponsor"])
		else:
			slots[i].remove_meta("ad")
			face.material_override = _poster_mats[slots[i].get_meta("poster")]


## Big street-level hoardings at busy junctions: sponsor creatives always go here first ("prime").
func _build_hoardings() -> void:
	for j in [Vector2(20, 20), Vector2(-20, 20), Vector2(100, 20), Vector2(60, -60), Vector2(-100, 60), Vector2(20, 60)]:
		for corner in [Vector2(1, 1)]:
			var pos := Vector3(j.x + corner.x * 9.0, 0, j.y + corner.y * 9.0)
			var bb := Node3D.new()
			bb.position = pos
			bb.rotation.y = atan2(j.x - pos.x, j.y - pos.z)   # face the junction
			add_child(bb)
			for x in [-5.0, 5.0]:
				Beast.part(bb, Beast.box(Vector3(0.5, 7.0, 0.5)), Color(0.15, 0.15, 0.17), Vector3(x, 3.5, 0), Vector3.ONE, Vector3.ZERO, 0.5, 0.5)
				var psb := StaticBody3D.new()
				var pcs := CollisionShape3D.new()
				var psh := BoxShape3D.new()
				psh.size = Vector3(0.5, 7.0, 0.5)
				pcs.shape = psh
				psb.position = Vector3(x, 3.5, 0)
				psb.add_child(pcs)
				bb.add_child(psb)
			Beast.part(bb, Beast.box(Vector3(16.6, 8.6, 0.4)), Color(0.08, 0.08, 0.1), Vector3(0, 11, -0.1))
			Beast.part(bb, Beast.box(Vector3(16.8, 0.3, 0.6)), Color(1, 0.78, 0.25), Vector3(0, 6.6, 0), Vector3.ONE, Vector3.ZERO, 0.3, 0.5)
			var q := QuadMesh.new()
			q.size = Vector2(16, 8)
			var face := MeshInstance3D.new()
			face.mesh = q
			face.position = Vector3(0, 11, 0.12)
			bb.add_child(face)
			var id: String = POSTERS[rng.randi() % POSTERS.size()]
			if not _poster_mats.has(id):
				var pm := StandardMaterial3D.new()
				pm.albedo_texture = load("res://assets/ui/posters/%s.png" % id)
				pm.emission_enabled = true
				pm.emission_texture = pm.albedo_texture
				pm.emission_energy_multiplier = 0.35
				_poster_mats[id] = pm
			face.material_override = _poster_mats[id]
			bb.add_to_group("ad_slot")
			bb.set_meta("poster", id)
			bb.set_meta("face", face)
			bb.set_meta("prime", true)


## Tap on a sponsor board: open the sponsor's link (if any) and count a click.
func _on_world_tap(at: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	var from := cam.project_ray_origin(at)
	var dir := cam.project_ray_normal(at)
	for bb in get_tree().get_nodes_in_group("ad_slot"):
		if not bb.has_meta("ad"):
			continue
		var face: MeshInstance3D = bb.get_meta("face")
		var inv := face.global_transform.affine_inverse()
		var o := inv * from
		var d := inv.basis * dir
		if absf(d.z) < 1e-4:
			continue
		var t := -o.z / d.z
		if t <= 0.0 or t > 250.0:
			continue
		var hit := o + d * t
		var sz: Vector2 = (face.mesh as QuadMesh).size
		if absf(hit.x) <= sz.x / 2.0 and absf(hit.y) <= sz.y / 2.0:
			var ad_id: String = bb.get_meta("ad")
			Cloud.click(ad_id)
			for ad in Cloud.ads:
				if ad["id"] == ad_id and ad["link"] != "":
					OS.shell_open(ad["link"])
			controls.notify("SPONSOR: %s" % str(bb.get_meta("sponsor", "")).to_upper(), 1.5)
			return


## Rooftop billboard. Group "ad_slot" = where sponsor creatives go later (L11); for now our own posters.
func _billboard(parent: Node3D, at: Vector3, width: float) -> void:
	var w := clampf(width, 7.0, 14.0)
	var h := w * 0.5
	var bb := Node3D.new()
	bb.position = at
	bb.rotation.y = PI / 2 * rng.randi_range(0, 3)
	parent.add_child(bb)
	for x in [-w * 0.35, w * 0.35]:   # legs
		Beast.part(bb, Beast.box(Vector3(0.3, 2.0, 0.3)), Color(0.15, 0.15, 0.17), Vector3(x, 1.0, 0))
	Beast.part(bb, Beast.box(Vector3(w + 0.4, h + 0.4, 0.3)), Color(0.12, 0.12, 0.14), Vector3(0, 2.0 + h / 2, -0.05))
	var id: String = POSTERS[rng.randi() % POSTERS.size()]
	if not _poster_mats.has(id):
		var pm := StandardMaterial3D.new()
		pm.albedo_texture = load("res://assets/ui/posters/%s.png" % id)
		pm.emission_enabled = true   # lit sign: readable at night too
		pm.emission_texture = pm.albedo_texture
		pm.emission_energy_multiplier = 0.35
		_poster_mats[id] = pm
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	var face := MeshInstance3D.new()
	face.mesh = q
	face.material_override = _poster_mats[id]
	face.position = Vector3(0, 2.0 + h / 2, 0.12)
	bb.add_child(face)
	for g in bb.get_children():   # G8: gone with the building under it (was drawn at any distance, 4 draws each)
		(g as GeometryInstance3D).visibility_range_end = CITY_VIS
	bb.add_to_group("ad_slot")
	bb.set_meta("poster", id)
	bb.set_meta("face", face)


## One MultiMesh for many copies of a single-mesh CC0 prop (vis > 0: hide beyond that distance).
func _mm(prop: String, xforms: Array, vis: float, parent: Node3D = null) -> MultiMeshInstance3D:
	var mesh: Mesh = FloraScript.stand_in(prop)
	var base := Transform3D()
	if mesh:
		base = base.scaled(Vector3.ONE * float(FloraScript.STAND_IN[prop][1]))
	else:
		var src: Node3D = load("res://assets/world/props/%s.glb" % prop).instantiate()
		var mi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
		base = _rel_xform(mi, src)
		mesh = mi.mesh
		src.free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i] * base)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if vis > 0.0:
		mmi.visibility_range_end = vis
	(parent if parent else self).add_child(mmi)
	return mmi


## Sidewalks, streetlights (bulbs glow + light pools at night) on every road, palm boulevards downtown.
## Props are batched per road segment (one block long) so distance culling keeps the phone smooth.
func _build_streets() -> void:
	var span := BLOCK * (HALF_BLOCKS * 2 + 2)
	_bulb_mat = StandardMaterial3D.new()
	_bulb_mat.albedo_color = Color(1, 0.92, 0.7)
	_bulb_mat.emission_enabled = true
	_bulb_mat.emission = Color(1, 0.8, 0.45)
	_bulb_mat.emission_energy_multiplier = 0.0
	var bulb := SphereMesh.new()
	bulb.radial_segments = 10   # phone budget
	bulb.rings = 5
	bulb.radius = 0.28
	bulb.height = 0.4
	bulb.material = _bulb_mat
	var walk := Color(0.72, 0.68, 0.62)
	const SC := 80.0   # G8: street-prop cell (m); its centre → corner = SC * 0.71
	var cells := {}   # "<cx>_<cz>" -> {prop: [world xforms]}: one batch per SC cell, not per 40 m segment
	for i in range(-HALF_BLOCKS - 1, HALF_BLOCKS + 1):
		var c := _road_coord(i)
		for along_x in [true, false]:
			for b in range(-HALF_BLOCKS - 1, HALF_BLOCKS + 1):   # one block-long segment
				var smid := _road_coord(b) - BLOCK / 2.0
				if _in_estate(Vector3(smid, 0, c) if along_x else Vector3(c, 0, smid)):
					continue
				for sd in [-1.0, 1.0]:   # sidewalk strips (visual only)
					var off: float = c + sd * (ROAD_W / 2 + 0.75)
					var sz := Vector3(BLOCK - ROAD_W, 0.12, 1.5) if along_x else Vector3(1.5, 0.12, BLOCK - ROAD_W)
					Beast.part(self, Beast.box(sz), walk, Vector3(smid, 0.06, off) if along_x else Vector3(off, 0.06, smid))
				var lights: Array = []
				var bulbs: Array = []
				var palms: Array = []
				var mid := _road_coord(b) - BLOCK / 2.0
				var seg := Transform3D(Basis(), Vector3(mid, 0, c) if along_x else Vector3(c, 0, mid))
				for k in 2:
					var a := -BLOCK / 2.0 + 10.0 + k * 20.0
					for sd in [-1.0, 1.0]:
						var side: float = sd * (ROAD_W / 2 + 0.6)
						var p := Vector3(a, 0, side) if along_x else Vector3(side, 0, a)
						var to_road := Vector3(0, 0, -sd) if along_x else Vector3(-sd, 0, 0)
						var yaw := atan2(to_road.x, to_road.z)   # model arm points +Z
						var xf := Transform3D(Basis(Vector3.UP, yaw), p)
						if (k + (1 if sd > 0 else 0)) % 2 == 0:   # staggered: one light per side every 20 m
							lights.append(xf)
							bulbs.append(Transform3D(Basis(), p + to_road * 1.8 + Vector3(0, 5.35, 0)))
							_lamp_spots.append(seg.origin + p + to_road * 1.8 + Vector3(0, 5.1, 0))   # seg-local → world
						elif absi(i) <= 1 and absf(mid) < 150.0:   # palm boulevard near Singh Niwas / downtown
							palms.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * 2.4), p))
				var ck := "%d_%d" % [floori(seg.origin.x / SC), floori(seg.origin.z / SC)]
				var cell: Dictionary = cells.get_or_add(ck, {})
				for pr in [["streetlight_a", lights], ["bulb", bulbs], ["palm_a" if b % 2 == 0 else "palm_b", palms]]:
					for xf: Transform3D in pr[1]:
						cell.get_or_add(pr[0], []).append(seg * xf)
	# per cell: the batch sits at the cell centre, range = old per-segment range + centre→corner: nothing pops sooner
	var vis := {"streetlight_a": 110.0, "bulb": 260.0, "palm_a": 120.0, "palm_b": 120.0}
	for ck: String in cells:
		var cc := ck.split("_")
		var centre := Transform3D(Basis(), Vector3((int(cc[0]) + 0.5) * SC, 0, (int(cc[1]) + 0.5) * SC))
		var holder := Node3D.new()
		holder.transform = centre
		add_child(holder)
		for pr: String in cells[ck]:
			var local: Array = cells[ck][pr].map(func(x: Transform3D) -> Transform3D: return centre.affine_inverse() * x)
			if pr != "bulb":
				_mm(pr, local, vis[pr] + SC * 0.71, holder)
				continue
			var bm := MultiMesh.new()
			bm.transform_format = MultiMesh.TRANSFORM_3D
			bm.mesh = bulb
			bm.instance_count = local.size()
			for n in local.size():
				bm.set_instance_transform(n, local[n])
			var bmi := MultiMeshInstance3D.new()
			bmi.multimesh = bm
			bmi.visibility_range_end = vis[pr] + SC * 0.71
			holder.add_child(bmi)


## Palace: interior lamps only while Sheru is inside; gold LIFT pads carry him ground → first floor → roof.
var _party_music := false

func _update_palace() -> void:
	if palace == null:
		return
	CarScript.focus = car.global_position if driving else player.global_position
	var at_party: bool = palace.tick(get_process_delta_time(), CarScript.focus) and not driving   # driving past the gate is not a party
	var sea_party: String = sea.tick(get_process_delta_time(), CarScript.focus) if not driving else ""
	if driving:
		sea.tick(get_process_delta_time(), CarScript.focus)
	else:
		sea.treasure(player.global_position)
	at_party = at_party or sea_party != ""
	if at_party != _party_music and fam == "":
		_party_music = at_party
		Audio.music("music_fight" if at_party else "music_menu")
		if at_party:
			controls.notify(sea_party if sea_party != "" else "SINGH BHAI KI POOL PARTY!", 2.0)
			if sea_party == "":
				Audio.voice("pool_party", false)
	if driving or _demo_cam:
		return
	var p: Vector3 = player.global_position
	palace.lights.visible = palace.inside(p)
	var near := false
	for pad in palace.lift_pads:
		var pp: Vector3 = pad["pos"]
		if Vector2(p.x - pp.x, p.z - pp.z).length() < 1.4 and absf(p.y - pp.y) < 1.6:
			near = true
			if not _lift_lock:
				_lift_lock = true
				var to: float = palace.next_floor(pad["floor"])
				player.global_position = Vector3(pp.x, to + 0.6, pp.z)
				player.reset_physics_interpolation()
				Audio.sfx("whoosh", -4.0)
				controls.notify(["GROUND FLOOR", "FIRST FLOOR", "ROOF  •  SKY POOL"][0 if to < 1.0 else (1 if to < 10.0 else 2)], 1.5)
	if not near:
		_lift_lock = false


func _rel_xform(n: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != root:
		t = n.transform * t
		n = n.get_parent()
	return t


func _cyl(r: float, h: float) -> CylinderMesh:
	var c := Beast.cone(r, h)
	c.top_radius = r
	return c


## Roadside chai tapri: plank counter + tin roof on steel posts, kettle on the stove, a painted board.
var _stall_seen := Vector3.INF   # first chai stall, for --demo=props

func _chai_stall(pos: Vector3) -> void:
	if _stall_seen == Vector3.INF:
		_stall_seen = pos
	var wood := Beast.tex_mat("planks", 2.0, Color(0.85, 0.75, 0.65), 0.85)
	var tin := Beast.tex_mat("tin", 1.5, Color(0.55, 0.55, 0.53), 0.55)
	var counter := _static_box(pos + Vector3(0, 0.55, 0.4), Vector3(3, 1.1, 1.2), Color.WHITE)
	(counter.get_child(1) as MeshInstance3D).material_override = wood
	var back := Beast.part(self, Beast.box(Vector3(3, 2.4, 0.12)), Color.WHITE, pos + Vector3(0, 1.2, -1.0))
	back.material_override = wood
	var bc := CollisionShape3D.new()   # the back board is solid too (a child of the counter: no extra body)
	var bs := BoxShape3D.new()
	bs.size = Vector3(3, 2.4, 0.12)
	bc.shape = bs
	bc.position = Vector3(0, 0.65, -1.4)
	counter.add_child(bc)
	for sx in [-1.45, 1.45]:
		for sz in [-1.0, 1.3]:
			Beast.part(self, _cyl(0.04, 2.7 if sz > 0 else 2.45), Color(0.25, 0.25, 0.27), pos + Vector3(sx, (2.7 if sz > 0 else 2.45) / 2.0, sz), Vector3.ONE, Vector3.ZERO, 0.4, 0.8)
	var roof := Beast.part(self, Beast.box(Vector3(3.6, 0.08, 3.0)), Color.WHITE, pos + Vector3(0, 2.6, 0.2), Vector3.ONE, Vector3(atan2(0.3, 2.6), 0, 0))
	roof.material_override = tin
	Beast.part(self, Beast.box(Vector3(0.6, 0.25, 0.45)), Color(0.18, 0.18, 0.2), pos + Vector3(-0.8, 1.23, 0.35), Vector3.ONE, Vector3.ZERO, 0.5, 0.6)   # stove
	Beast.part(self, _cyl(0.14, 0.26), Color(0.7, 0.55, 0.35), pos + Vector3(-0.8, 1.48, 0.35), Vector3.ONE, Vector3.ZERO, 0.3, 0.9)   # brass kettle
	for k in 5:   # glasses
		Beast.part(self, _cyl(0.035, 0.1), Color(0.85, 0.82, 0.75), pos + Vector3(0.3 + k * 0.14, 1.16, 0.6), Vector3.ONE, Vector3.ZERO, 0.1)
	Beast.part(self, Beast.box(Vector3(2.2, 0.5, 0.06)), Color(0.12, 0.2, 0.16), pos + Vector3(0, 3.0, 1.62))
	var sign_lbl := Label3D.new()
	sign_lbl.text = "CHAI • 10/-"
	sign_lbl.font_size = 56
	sign_lbl.outline_size = 0
	sign_lbl.modulate = Color(0.95, 0.88, 0.7)
	sign_lbl.position = pos + Vector3(0, 3.0, 1.66)
	sign_lbl.visibility_range_end = 60.0   # G8: 146 stall signs, unreadable past this anyway
	add_child(sign_lbl)


func _build_mansion() -> void:
	var cream := Color(0.97, 0.94, 0.86)
	var gold := Color(1, 0.78, 0.25)
	palace = PalaceScript.new()
	palace.build(self)
	# Garage: gold-pillared carport over the left bays
	Beast.part(self, Beast.box(Vector3(6, 0.3, 13)), cream, Vector3(-11, 3.4, 8.5))
	Beast.part(self, Beast.box(Vector3(6.1, 0.12, 13.1)), gold, Vector3(-11, 3.22, 8.5), Vector3.ONE, Vector3.ZERO, 0.2, 1.0)
	for px in [-13.8, -8.2]:
		for pz in [2.4, 14.6]:
			_static_box(Vector3(px, 1.7, pz), Vector3(0.35, 3.4, 0.35), gold, Vector3.ZERO, 0.2)
	var gs := Label3D.new()
	gs.text = "SHAHI GARAGE"
	gs.font_size = 96
	gs.outline_size = 14
	gs.modulate = gold
	gs.position = Vector3(-11, 4.0, 15.1)
	add_child(gs)


func _build_props() -> void:
	# Stunt ramps: mid-block on the three roads the traffic never uses (x -20, z 20, z -20), jumping away from the house.
	# [centre, yaw]: 0 = jump towards -X, PI = +X, PI/2 = +Z, -PI/2 = -Z. Checked by `--demo=world`.
	for r in [[Vector3(160, 0, -20), PI], [Vector3(-160, 0, 20), 0.0], [Vector3(-20, 0, -160), -PI / 2], [Vector3(-20, 0, 160), PI / 2]]:
		_ramp(r[0], r[1])
	# Crate pyramids (smashable chaos)
	for base in [Vector3(-20, 0, 32), Vector3(-100, 0, -20), Vector3(-20, 0, 90)]:
		for row in 4:
			for c in 4 - row:
				_crate(base + Vector3(c * 1.25 - (4 - row) * 0.6, 0.6 + row * 1.2, 0))


## Wedge kicker: flat to the road at the low end (a tilted slab left a lip the car box snagged on).
## Layer 2 = ramps only: the player and his cars collide with them, AI traffic drives through.
func _ramp(pos: Vector3, yaw: float) -> void:
	var pm := PrismMesh.new()
	pm.left_to_right = 0.0   # high side at local -X: approach driving towards -X
	pm.size = Vector3(13.0, 2.6, 6.5)
	var sb := StaticBody3D.new()
	sb.collision_layer = 2
	sb.add_to_group("ramps")
	sb.position = pos + Vector3(0, 1.3, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, 2.5)   # its own (left) lane: the other one stays open, its back is a wall
	sb.rotation.y = yaw
	var col := CollisionShape3D.new()
	col.shape = pm.create_convex_shape()
	sb.add_child(col)
	Beast.part(sb, pm, Color.WHITE, Vector3.ZERO).material_override = Beast.tex_mat("planks", 2.0, Color(0.8, 0.7, 0.6), 0.8)   # plywood deck
	var slope := atan2(2.6, 13.0)
	for sz in [-3.3, 3.3]:   # steel side rails up the slope
		Beast.part(sb, Beast.box(Vector3(13.3, 0.12, 0.12)), Color(0.3, 0.3, 0.32), Vector3(0, 0.06, sz), Vector3.ONE, Vector3(0, 0, -slope), 0.35, 0.85)
	for k in 6:   # hazard band along the lip only
		Beast.part(sb, Beast.box(Vector3(0.1, 0.3, 1.1)), Color(0.85, 0.65, 0.1) if k % 2 == 0 else Color(0.08, 0.08, 0.08), Vector3(-6.52, 1.12, -2.75 + k * 1.1), Vector3.ONE, Vector3.ZERO, 0.6)
	add_child(sb)


## Player car crash: shake by impact, metal hit sound, a burst of sparks at the contact point.
func _on_crash(strength: float, at: Vector3) -> void:
	rig.shake = clampf(strength / 40.0, 0.12, 0.6)
	Audio.sfx("hit_heavy" if strength > 14.0 else "hit_light", -2.0, 0.15)
	var sp := CPUParticles3D.new()
	sp.one_shot = true
	sp.emitting = true
	sp.amount = int(clampf(strength * 2.0, 12, 60))
	sp.lifetime = 0.5
	sp.explosiveness = 0.95
	sp.direction = Vector3.UP
	sp.spread = 80.0
	sp.initial_velocity_min = 4.0
	sp.initial_velocity_max = 9.0
	sp.gravity = Vector3(0, -18, 0)
	var q := SphereMesh.new()
	q.radial_segments = 10   # phone budget
	q.rings = 5
	q.radius = 0.04
	q.height = 0.08
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 0.75, 0.3)
	q.material = m
	sp.mesh = q
	add_child(sp)
	sp.global_position = at + Vector3.UP * 0.4
	get_tree().create_timer(1.0).timeout.connect(sp.queue_free)
	if strength > 25.0:
		Input.vibrate_handheld(120)


func _crate(pos: Vector3) -> void:
	var rb := RigidBody3D.new()
	rb.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	rb.position = pos
	rb.mass = 2.0
	rb.add_to_group("props")
	var col := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(1.1, 1.1, 1.1)
	col.shape = s
	rb.add_child(col)
	Beast.part(rb, Beast.box(s.size), Color(0.6, 0.4, 0.2), Vector3.ZERO)
	add_child(rb)


func _build_vikrant() -> void:
	var v := Beast.glb("tiger")
	if v:
		Beast.anim(v).play("stand")
	else:
		v = Beast.build("tiger", Color(0.95, 0.5, 0.12), Color(0.92, 0.92, 0.95), Color(0.1, 0.1, 0.1))
	v.position = Vector3(-4, 0, 3.5)
	vik_node = v
	v.rotation.y = PI  # face the gate
	add_child(v)
	var tag := Label3D.new()
	tag.text = "VIKRANT"
	tag.font_size = 64
	tag.outline_size = 12
	tag.modulate = Color(1, 0.55, 0.15)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = v.position + Vector3(0, 2.9, 0)
	add_child(tag)
	vikrant_speech = _npc("vikrant", VIKRANT_POS)


# ---------------------------------------------------------------- pickups

func _spawn_pickup() -> void:
	var a := Area3D.new()
	var col := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.4
	col.shape = s
	a.add_child(col)
	var coin := CylinderMesh.new()
	coin.top_radius = 0.55
	coin.bottom_radius = 0.55
	coin.height = 0.12
	Beast.part(a, coin, Color(1, 0.8, 0.2), Vector3.ZERO, Vector3.ONE, Vector3(PI / 2, 0, 0), 0.2, 1.0)
	add_child(a)
	_place_pickup(a)
	a.body_entered.connect(_on_pickup.bind(a))
	pickups.append(a)


func _place_pickup(a: Area3D) -> void:
	for t in 20:
		_place_pickup_once(a)
		if not _in_estate(a.position):
			return


func _place_pickup_once(a: Area3D) -> void:
	var i := rng.randi_range(-HALF_BLOCKS - 1, HALF_BLOCKS)
	var along := rng.randf_range(-BLOCK * HALF_BLOCKS, BLOCK * HALF_BLOCKS)
	if rng.randf() < 0.5:
		a.position = Vector3(_road_coord(i), 1.2, along)
	else:
		a.position = Vector3(along, 1.2, _road_coord(i))


func _on_pickup(body: Node3D, a: Area3D) -> void:
	if body != player and body != car:
		return
	var amt := rng.randi_range(5, 25) * 100
	money += amt
	cash_collected += amt
	controls.add_floater("+₹" + controls._fmt_inr(amt))
	Audio.sfx("coin", -3.0, 0.05)
	_place_pickup.call_deferred(a)


# ---------------------------------------------------------------- input

func _on_button(id: String) -> void:
	if id in ["call_sena", "call_mistri", "life", "garage"]:
		controls.phone_open = false
	match id:
		"phone":
			controls.phone_open = not controls.phone_open
			Audio.sfx("click", -2.0, 0.0)
		"phone_close":
			controls.phone_open = false
		"call_sena":
			sena.call_sena()
		"call_mistri":
			sena.call_mistri()
		"roar":
			if fam == "contest":
				_contest_tap()
			elif roar_cd <= 0.0:
				roar_cd = ROAR_COOLDOWN
				_roar()
		"jump":
			if not driving:
				player.jump()
		"punch":
			if not guns.fire():
				player.punch()
				Audio.sfx("whoosh", -6.0, 0.15)
		_ when id.begins_with("gun_"):   # guns.gd pills: gun_shop, gun_range
			guns.button(id)
		"store":
			stores_ui.open(stores.at())
		"car":
			var nc = _near_car()
			if nc and nc.get("wrecked") == true:
				controls.notify("WRECKED!  PHONE → MISTRI", 1.8)
			elif nc and nc.kind == "cruise" and not nc.aboard(player.global_position):
				_board(nc)
			elif nc:
				_enter_car()
		"talk":
			_talk(_near_npc())
		"paisa":
			_paisa_udao()
		"bail":
			street.bail()
		"ad_double":
			street.double_reward()
		"buy":
			_buy_car()
		"testdrive":
			_test_drive()
		"reveal":
			_reveal_hidden()
		"turf_war":
			turf.start_war()
		"life":
			if controls.paused:
				get_tree().paused = false
				controls.paused = false
			life_ui.open(0)
		"offline_double":
			life.double_offline()
		"garage":
			if controls.paused:
				get_tree().paused = false
				controls.paused = false
			garage.forsale = _forsale_kinds()
			var at_dealer: bool = _at_dealer()
			garage.open(2 if at_dealer else 0)
		"paint":
			_paint_car()
		"waypoint":
			_set_waypoint()
		_ when id.begins_with("zara_"):
			zara.button(id)
		"stories":
			if controls.paused:
				get_tree().paused = false
				controls.paused = false
			controls.big_map = true
			controls.map_zoom = 1.0
		"story_stop":
			story.stop()
			controls.story_on = ""
			controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", _next_hint())
		_ when id.begins_with("story_"):   # the story is played in order: show the way to the next mission
			if not story.next.is_empty():
				controls.waypoint = story.next["pos"]
				controls.has_wp = true
				_set_waypoint()
				controls.notify("NEXT MISSION: " + story.next["title"], 2.0)
			elif not Game.roam_done.has("faisla"):
				controls.notify("Finish ACT 1 first: talk to your family (!)", 2.0)
			_on_cloud()
		"nitro", "drift":
			pass   # hold buttons: car.gd reads controls.held
		"exit":
			_exit_car()
		"menu":
			Game.goto("menu")
		"pause":
			get_tree().paused = not get_tree().paused
			controls.paused = get_tree().paused
			controls.sound_on = Game.settings["sound"]
			controls.gfx = Game.settings["gfx"]
		"sound":
			Game.settings["sound"] = not Game.settings["sound"]
			controls.sound_on = Game.settings["sound"]
			Game.apply_settings()
			Game.save_game()
		"gfx":
			var modes := ["AUTO", "LOW", "HIGH"]
			Game.settings["gfx"] = modes[(modes.find(Game.settings["gfx"]) + 1) % modes.size()]
			controls.gfx = Game.settings["gfx"]
			Game.apply_settings()
			Game.save_game()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_R: _on_button("roar")
			KEY_E: _on_button("exit" if driving else "car")
			KEY_F: _on_button("punch")
			KEY_T: _on_button("talk")
			KEY_G: _on_button("paisa")
			KEY_C: guns.toggle_aim()
			KEY_Q: guns.reload()
			KEY_TAB: guns.button("gun_wheel")
			KEY_ESCAPE: _on_button("pause")


var _ad_wait := -1.0


## Timed ad break (Ads: 1 min, then every 10 min), only when Sheru is idle: 2 s notice, then the ad.
func _ad_break_tick(delta: float) -> void:
	if _ad_wait >= 0.0:
		_ad_wait -= delta
		if _ad_wait < 0.0:
			Ads.ad_break()
		return
	var busy: bool = fam != "" or story.step >= 0 or street.heat > 0.0 or street.jail_t > 0.0 \
			or (story.rivals != null and story.rivals.who != "") \
			or (driving and (absf(car.speed) > 5.0 or (not car is BoatScript and not car.is_on_floor())))
	if Ads.due() and not busy:
		controls.notify("AD BREAK", 2.0)
		_ad_wait = 2.0


func _enter_car() -> void:
	car = _near_car() if _near_car() != null else car
	driving = true
	for gd in guards:
		gd["node"].visible = false   # guards ride along
	player.set_active(false)
	if SEAT.has(car.kind) and player.anim:   # scooter / cycle-rickshaw: visible rider, a frozen seated frame
		player.visible = true
		player.anim.play("stand" if car.kind == "boat" else "tied" if player.anim.has_animation("tied") else "getup", 0.1)
		player.anim.seek(0.2, true)
		player.anim.speed_scale = 0.0
		if car.kind == "jetski":
			_sit_astride()
	car.active = true
	rig.target = car
	rig.dist = {"heli": 13.0, "jet": 30.0, "jetski": 7.0, "cruise": 150.0, "bus": 16.0, "scooter": 3.5, "cycle_rickshaw": 5.0}.get(car.kind, 9.0)
	rig.height = {"heli": 0.8, "jet": 3.0, "jetski": 1.8, "cruise": 34.0, "bus": 4.5, "scooter": 1.8}.get(car.kind, 2.2)
	rig.follow_heading = true
	if car.kind == "heli":
		controls.banner("SHERU ONE", "HOLD UP TO TAKE OFF  •  DOWN TO LAND", 2.6)
		return
	if car.kind == "jet":
		controls.banner(car.title, "LEVER = THROTTLE  •  AT 137 KM/H PULL THE STICK DOWN TO FLY", 3.2)
		return
	if car.has_meta("rival"):
		var who: String = car.get_meta("rival")
		car.remove_meta("rival")
		if car.spec.has("steal") and not Game.garage.has(car.kind):   # already his (bought): nothing to win
			_loot = car
		if not turf.owned(street.rival_index(who)) and story.rivals.who == "" and not story.running() and turf.war == null:
			story.rivals.hunt(who, 3, 1, "", 0, true)
	if car.spec["name"] != "":
		controls.banner(car.spec["name"], "TOP SPEED %d KM/H  •  NITRO READY" % int((car.drive_top() if car.has_method("drive_top") else float(car.spec["speed"])) * 3.6), 2.2)


func _exit_car() -> void:
	if (car.kind == "heli" and not car.is_on_floor()) or (car.has_method("can_exit") and not car.can_exit()):
		controls.notify("LAND FIRST", 1.5)
		return
	if car is BoatScript:   # step off at the pier or onto a beach; the boat goes back to its mooring
		var at := _boat_exit_spot(car)
		if at == Vector3.INF:
			at = car.global_position + car.global_transform.basis.x * (car.spec["wid"] / 2.0 + 1.2)   # overboard: he swims, the boat waits
			at.y = coast.WATER_Y - 0.8
		driving = false
		car.active = false
		if car.kind == "cruise":
			car.speed = 0.0
			car._solids.collision_layer = 1
		elif at.y > 0.0 and CoastScript.LAKE.has_point(Vector2(car.global_position.x, car.global_position.z)):   # at sea she waits where he left her
			car.moor()
		player.global_position = at
		player.reset_physics_interpolation()
		player.set_active(true)
		rig.target = player
		rig.dist = 6.0
		rig.height = 1.7
		rig.follow_heading = false
		_guards_step_out()
		return
	driving = false
	car.active = false
	if _test_car != null and car == _test_car:
		var out: Vector3 = car.global_position - car.global_transform.basis.x * 2.4 + Vector3.UP * 0.5
		_test_t = 0.0
		_end_test_drive()
		player.global_position = out
		player.reset_physics_interpolation()
		player.set_active(true)
		rig.target = player
		rig.dist = 6.0
		rig.height = 1.7
		rig.follow_heading = false
		_guards_step_out()
		return
	var side: Vector3 = -car.global_transform.basis.x * 2.4
	player.global_position = car.global_position + side + Vector3.UP * 0.5
	player.reset_physics_interpolation()
	player.set_active(true)
	rig.target = player
	rig.dist = 6.0
	rig.height = 1.7
	rig.follow_heading = false
	_guard_fwd = -car.global_transform.basis.z
	_guards_step_out()


## He has no seated clip: hips and knees bent by hand over the frozen frame, arms out to the bars (any new clip clears it).
func _sit_astride() -> void:
	player.anim.advance(0.0)
	player.anim.pause()
	var sk: Skeleton3D = player.model.find_children("*", "Skeleton3D", true, false)[0]
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b)
		var side := 1.0 if n.contains("Left") else -1.0
		var turn := Vector3.ZERO   # degrees about the body's x (fore/aft) and z (outward)
		if n.ends_with("UpLeg"):
			turn = Vector3(ASTRIDE[0], 0, ASTRIDE[1] * side)
		elif n.ends_with("LeftLeg") or n.ends_with("RightLeg"):
			turn = Vector3(ASTRIDE[2], 0, 0)
		elif n.ends_with("Spine"):
			turn = Vector3(ASTRIDE[3], 0, 0)
		if turn == Vector3.ZERO:
			continue
		var up := sk.get_bone_global_pose(sk.get_bone_parent(b)).basis.get_rotation_quaternion()
		var now := sk.get_bone_global_pose(b).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(b, up.inverse() * Quaternion.from_euler(turn * PI / 180.0) * now)


const ASTRIDE := [-72.0, 16.0, 88.0, 14.0]   # hip, knees apart, knee, lean


## Up SHERU SAMRAT's side (from the pier, a boat or the water) onto the lido deck.
func _board(s) -> void:
	player.global_position = s.to_global(BoatScript.HELM + Vector3(0, 0.2, 8))
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	rig.yaw = s.global_rotation.y + PI   # the party is aft
	controls.banner("SHERU SAMRAT", "PARTY AFT  •  THE HELM IS FORWARD: TAKE HER OUT TO SEA", 3.2)


## Mini-games: put Sheru straight into a ride (jobs.gd). xf = where the ride waits (null = where it is now).
func _ride(c, xf = null) -> void:
	if driving:
		car.active = false
		if car is BoatScript:
			car.moor()
		driving = false
	if xf != null:
		c.global_transform = xf
		c.speed = 0.0
		c.velocity = Vector3.ZERO
		c.reset_physics_interpolation()
	player.global_position = c.global_position + Vector3(0, 0.5, 0)
	player.reset_physics_interpolation()
	car = c
	_enter_car()


func _ride_kind(kind: String) -> void:
	if driving and car.kind == kind:
		return
	for c in cars:
		if c.kind == kind:
			_ride(c, c.home if c is BoatScript else null)
			return


## Rally: the current land car (or the Shahi Limo) is driven to the start line.
func _ride_land(xf: Transform3D) -> void:
	var c = car if not (car is BoatScript or car.kind in ["heli", "jet"]) and not car in forsale else cars[0]
	_ride(c, xf)


## Where Sheru steps off a boat: the pier platform when close, else the nearest lake bank / land within 25 m (INF = none).
func _boat_exit_spot(b) -> Vector3:
	var p: Vector3 = b.global_position
	if b.kind == "cruise":
		return b.to_global(BoatScript.HELM)
	if sea.ship and sea.ship.hull_dist(p) < 12.0:   # alongside SHERU SAMRAT: up onto her deck
		return sea.ship.to_global(BoatScript.HELM + Vector3(0, 0, 8))
	if absf(p.x - SeaScript.QUAY.x) < 25.0 and p.z > SeaScript.QUAY.z and p.z < SeaScript.QUAY.z + SeaScript.QUAY_LEN + 15.0:
		return Vector3(SeaScript.QUAY.x + clampf(p.x - SeaScript.QUAY.x, -5.0, 5.0), 1.2, minf(p.z, SeaScript.QUAY.z + SeaScript.QUAY_LEN - 3.0))
	if SeaScript.shore(p) < 25.0:   # an island beach
		for i in SeaScript.ISLES.size():
			var ic: Vector3 = SeaScript.ISLES[i][0]
			var a := atan2(p.z - ic.z, p.x - ic.x)
			var r: float = SeaScript.edge(i, a)
			if Vector2(p.x - ic.x, p.z - ic.z).length() < r + 25.0:
				var q := ic + Vector3(cos(a), 0, sin(a)) * (r - 10.0)
				return Vector3(q.x, maxf(footing(q, 12.0), sea.ground(i, q.x, q.z)) + 0.4, q.z)
	if Vector2(p.x - PIER_END.x, p.z - PIER_END.z).length() < 40.0:
		return PIER_END + Vector3(0, 1.2, 0)
	var lk := CoastScript.LAKE   # SHERU SAGAR: step out onto the nearest bank
	if lk.has_point(Vector2(p.x, p.z)):
		var edges := [[p.x - lk.position.x, Vector3(lk.position.x - 6.0, 0.8, p.z)], [lk.end.x - p.x, Vector3(lk.end.x + 6.0, 0.8, p.z)],
			[p.z - lk.position.y, Vector3(p.x, 0.8, lk.position.y - 6.0)], [lk.end.y - p.z, Vector3(p.x, 0.8, lk.end.y + 6.0)]]
		edges.sort_custom(func(e1, e2): return e1[0] < e2[0])
		return edges[0][1] if edges[0][0] < 25.0 else Vector3.INF
	for isl in CoastScript.ISLANDS:
		var c: Vector3 = isl[0]
		var h: float = isl[1] - 6.0
		var q := Vector3(clampf(p.x, c.x - h, c.x + h), 0.8, clampf(p.z, c.z - h, c.z + h))
		if Vector2(q.x - p.x, q.z - p.z).length() < 25.0:
			return q
	return Vector3.INF


func _roar() -> void:
	var origin: Vector3 = car.global_position if driving else player.global_position
	rig.shake = 0.35
	Audio.sfx("roar", 0.0, 0.05)
	# Shockwave ring
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.9
	t.outer_radius = 1.0
	ring.mesh = t
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.8, 0.3, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = m
	ring.position = origin + Vector3.UP
	add_child(ring)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * 14, 0.6)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.6)
	tw.chain().tween_callback(ring.queue_free)
	# the real roar: chest out, arms wide, slam
	if not driving:
		player.roar()
	# Blast props
	for p in get_tree().get_nodes_in_group("props"):
		var rb := p as RigidBody3D
		var d := rb.global_position - origin
		if d.length() < 14.0:
			var push := d.normalized() * (14.0 - d.length()) * 2.2 + Vector3.UP * 6.0
			rb.apply_central_impulse(push * rb.mass)
	# Slow-mo
	Engine.time_scale = 0.35
	get_tree().create_timer(0.45, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
	street.on_roar(origin)
	sena.on_roar(origin)
	# Vikrant reacts if near
	if origin.distance_to(VIKRANT_POS) < 15:
		_vikrant_say("Dahaad se taaj nahi milta, Sheru...")
		Audio.voice("vik_roar", false)


func _vikrant_say(text: String) -> void:
	_say("vikrant", text, 3.0)


# ---------------------------------------------------------------- mission

func _set_stage(n: int) -> void:
	stage = n
	match n:
		0:
			controls.show_mission("MISSION 1", "SHER KI WAPSI", "Collect ₹%s cash around the city" % controls._fmt_inr(CASH_GOAL))
		1:
			controls.notify("SHABASH, SHER!")
			Audio.announce("sheru_shabash")
			controls.show_mission("MISSION 1", "SHER KI WAPSI", "Get in your Royal Limo")
		2:
			controls.show_mission("MISSION 1", "SHER KI WAPSI", "Do a stunt jump off the yellow ramp")
		3:
			controls.notify("KYA STUNT HAI!")
			Audio.announce("sheru_stunt")
			controls.show_mission("MISSION 1", "SHER KI WAPSI", "Go to Singh Mansion — meet Vikrant")
		4:
			money += 25000
			controls.notify("MISSION PASSED  +₹25,000", 4.0)
			Audio.announce("ann_passed")
			controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", "Talk to Rana Singh and Vikrant (!)")
			_vikrant_say("You're back, Sheru? Now everything changes.")
			Audio.voice("vik_back")
			_say("rana", "My lion is home! The house is alive again.", 5.0)
			get_tree().create_timer(3.0).timeout.connect(func(): Audio.voice("rana_welcome"))
			_story_done("wapsi")


func _update_mission(delta: float) -> void:
	match stage:
		0:
			if controls._banner_t > 6.0:
				controls.mission_obj = "Cash: ₹%s / ₹%s" % [controls._fmt_inr(mini(cash_collected, CASH_GOAL)), controls._fmt_inr(CASH_GOAL)]
			if cash_collected >= CASH_GOAL:
				_set_stage(1)
		1:
			if driving:
				_set_stage(2)
		2:
			if driving and not car is BoatScript and not car.is_on_floor():
				air_time += delta
				if air_time > 0.5:
					_set_stage(3)
			else:
				air_time = 0.0
		3:
			if player.global_position.distance_to(VIKRANT_POS) < 7 and not driving:
				_set_stage(4)
			elif driving and car.global_position.distance_to(VIKRANT_POS) < 12:
				controls.notify("Get out of the car", 0.5)


# ---------------------------------------------------------------- frame

func _process(delta: float) -> void:
	if Game.trailer_on:   # the story trailer drives this world: camera, cast, time of day (scripts/trailer.gd)
		if trailer == null:
			trailer = load("res://scripts/trailer.gd").new()
			trailer.fr = self
			add_child(trailer)
		if trailer.cam:
			player.global_position = trailer.cam.global_position   # fog, region detail + palace follow the shot
			coast.tick(delta, player.global_position)
			_update_palace()
		return
	roar_cd = maxf(0.0, roar_cd - delta)
	_update_palace()
	var here: Vector3 = car.global_position if driving else player.global_position
	coast.tick(delta, here)
	if not showroom_built and here.distance_to(StreetScript.DEALER_POS) < 260.0:
		showroom_built = true
		_queue_stock(SHOWROOM, StreetScript.DEALER_POS)
	_stock_tick()
	for who: String in VillagesScript.DEALER:
		var wd: float = here.distance_to(VillagesScript.DEALER[who])
		if wd < 260.0 and not _wing_built.has(who):
			_wing_built[who] = true
			_wing_staff.call_deferred(who)
			_queue_stock(BHALU_ROOM if who == "bhalu" else SAANP_ROOM, VillagesScript.DEALER[who])
		if wd < 140.0:
			_spin_wings(delta)
	# thick fog hides the city's building cut-off; out in the regions you can see far
	var in_city := maxf(absf(here.x), absf(here.z)) < 600.0
	if weather:
		weather.tick(delta, here)
	_lamp_t -= delta
	if _lamp_t <= 0.0:
		_lamp_t = 0.25
		_update_lamps()
	if _env.fog_mode == Environment.FOG_MODE_DEPTH:   # day (G20 weather shortens it: rain, dust, village mist)
		var fm: float = (weather.fog_mul if weather else 1.0) * Game.view_mul
		_env.fog_depth_end = lerpf(_env.fog_depth_end, (DAY_FOG_END_CITY if in_city else DAY_FOG_END_OPEN) * fm, minf(1.0, delta * 0.8))
		_env.fog_depth_begin = minf(DAY_FOG_BEGIN, _env.fog_depth_end * (0.25 if fm > 0.3 else 0.03))   # thick mist / dust starts at the camera
	else:
		_env.fog_density = lerpf(_env.fog_density, 0.0045 if in_city else 0.0012, minf(1.0, delta * 0.8))
	_count_ad_views(delta)
	_update_map_npcs()
	controls.zara_btns = zara.hud_buttons()
	controls.turf_btn = turf.hud_button()
	var show_dil: bool = Game.zara.get("met", false) and (zara.following or not zara.date.is_empty() or player.global_position.distance_to(zara.node.global_position) < 15.0)
	controls.dil = float(Game.zara["dil"]) if show_dil else -1.0
	controls.dil_label = zara.level_name()
	_update_test_drive(get_process_delta_time())
	_update_area(get_process_delta_time())
	_drift_idle += get_process_delta_time()
	if _drift_idle > 0.8 and _drift_live > 0.0:   # drift ended: combo resets
		_drift_live = 0.0
		controls.drift_live = 0.0
	_update_hidden()
	_saap_yard(here)
	var nc_paint = _near_car() if not driving else null
	controls.paint_on = nc_paint != null and nc_paint.can_paint() and Game.garage.has(nc_paint.kind)
	controls.shop_label = ""
	var at_dealer: bool = _at_dealer()
	if at_dealer and not _dealer_hi and player.global_position.distance_to(StreetScript.DEALER_POS) < 90.0:   # Mr. Dubey greets in his own hall only
		Audio.voice("dealer_hi", false)
	_dealer_hi = at_dealer
	if not driving:
		var fs = _near_forsale()
		if fs:
			controls.shop_label = "BUY " + CarScript.price_text(fs.spec["price"]).replace("CRORE", "CR").replace("LAKH", "L")
	if controls.has_wp and Vector2(controls.map_player.x - controls.waypoint.x, controls.map_player.z - controls.waypoint.z).length() < 10.0:
		controls.has_wp = false
		_wp_beam.visible = false
		controls.notify("PAHUNCH GAYE!", 2.0)
	if controls.phone_open:
		controls.phone_apps = sena.apps()
	if driving and car:   # speed + nitro widen the view; HUD shows the tank
		controls.nitro = car.nitro
		controls.car_hp = car.hp if car.get("hp") != null else 1.0
		var k: float = clampf(absf(car.speed) / 40.0, 0.0, 1.0)
		rig.wide = lerpf(rig.wide, k * 10.0 + (8.0 if car.boosting else 0.0), minf(1.0, delta * 4.0))
	else:
		rig.wide = lerpf(rig.wide, 0.0, minf(1.0, delta * 4.0)) if rig.wide > 0.05 else 0.0
	rig.cam.far = 700.0 * Game.view_mul   # weak phone: nothing past the (shorter) fog is drawn at all
	_sun.shadow_enabled = Game.saver == 0
	game_minutes = fmod(game_minutes + delta * 2.0, 24.0 * 60.0)
	var hh := int(game_minutes / 60.0)
	var mm := int(game_minutes) % 60
	var h12 := hh % 12
	if h12 == 0:
		h12 = 12
	var hud = controls
	hud.clock_text = "%02d:%02d %s" % [h12, mm, "AM" if hh < 12 else "PM"]
	hud.money = money
	hud.health = player.health
	hud.stamina = player.stamina
	hud.driving = driving
	if not driving:
		var nc = _near_car()
		hud.near_car = nc != null
		if nc:
			car = nc
	hud.near_npc = _near_npc() != ""
	hud.speed_kmh = absf(car.speed) * 3.6
	hud.roar_cd = roar_cd / ROAR_COOLDOWN
	_ad_break_tick(delta)
	hud.flying = driving and car.kind in ["heli", "jet"]
	hud.altitude = car.global_position.y
	var heli_snd: bool = driving and car.kind == "heli"
	var top: float = 32.0 if heli_snd else (car.drive_top() if car.has_method("drive_top") else car.spec.get("speed", 32.0))
	Audio.engine(driving, clampf(maxf(absf(car.speed) / top, car.get("thrust") if car.get("thrust") != null else 0.0), 0.0, 1.0), "heli_loop" if heli_snd else car.spec.get("sound", "engine_loop"))
	Audio.skid(driving and not hud.flying and car.get("drifting") == true, clampf(absf(car.speed) / 30.0, 0.0, 1.0))
	hud.fps = Engine.get_frames_per_second()
	var focus: Node3D = car if driving else player
	hud.map_player = focus.global_position
	hud.map_facing = car.global_rotation.y if driving else player.model.global_rotation.y
	hud.map_cam_yaw = rig.yaw
	hud.map_car = car.global_position
	if driving and SEAT.has(car.kind):   # rider glued to the seat
		player.global_position = car.to_global(SEAT[car.kind])
		player.model.global_rotation = Vector3(0, car.global_rotation.y, 0)
	var coins := []
	for a in pickups:
		a.rotate_y(delta * 3.0)
		coins.append(a.global_position)
	hud.map_coins = coins
	if Game.debug_auto:
		_demo(delta)
	_update_lines(delta)
	_update_mission(delta)
	_update_guards(delta)
	_update_family(delta)
	if not _greeted and stage < 3 and not driving and player.global_position.distance_to(VIKRANT_POS) < 7:
		_greeted = true
		_vikrant_say("Go see the city first, Sheru. We'll talk later.")
		Audio.voice("vik_greet")


func _exit_tree() -> void:
	Beast.vis_range = 0.0
	Audio.engine(false)


# ---------------------------------------------------------------- family

func _build_rana() -> void:
	var r := Beast.glb("old_lion")
	if r == null:
		return
	Beast.anim(r).play("stand")
	r.position = RANA_POS
	r.rotation.y = PI
	add_child(r)
	var tag := Label3D.new()
	tag.text = "BADE SARKAR"
	tag.font_size = 64
	tag.outline_size = 12
	tag.modulate = Color(1, 0.82, 0.35)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = RANA_POS + Vector3(0, 2.9, 0)
	add_child(tag)
	_npc("rana", RANA_POS)


## Speech line + "!" mission marker over a family member.
func _npc(id: String, pos: Vector3) -> Label3D:
	var sp := Label3D.new()
	sp.font_size = 44
	sp.outline_size = 10
	sp.width = 900.0
	sp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.position = pos + Vector3(0, 3.6, 0)
	add_child(sp)
	var mk := Label3D.new()
	mk.text = "!"
	mk.font_size = 160
	mk.outline_size = 20
	mk.modulate = Color(1, 0.8, 0.2)
	mk.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mk.position = pos + Vector3(0, 4.6, 0)
	mk.visible = false
	add_child(mk)
	npcs[id] = {"pos": pos, "speech": sp, "mark": mk}
	return sp


func _say(id: String, text: String, secs := 4.5) -> void:
	var sp: Label3D = npcs[id]["speech"]
	sp.text = text
	get_tree().create_timer(secs).timeout.connect(func(): if sp.text == text: sp.text = "")


func _near_npc() -> String:
	if driving or fam in ["raat", "raat_talk", "party", "contest"]:
		return ""
	for id in ["rana", "vikrant"]:
		if player.global_position.distance_to(npcs[id]["pos"]) < TALK_DIST:
			return id
	return villages.near_npc(player.global_position)


func _talk(id: String) -> void:
	if id == "":
		return
	if id.begins_with("v:"):
		villages.talk(int(id.substr(2)))
		return
	if stage < 4:
		_say(id, "Meet Vikrant first, son." if id == "rana" else "Go see the city first, Sheru. We'll talk later.")
		return
	if fam != "":
		_say(id, "Finish the job I gave you first.", 2.5)
		return
	if id == "rana" and _party_ready():
		_start_party()
		return
	if not FAMILY_MISSIONS.has(id) or Game.roam_done.has(id):
		_say(id, "He's your brother, Sheru. Remember that." if id == "vikrant" else "Take care of our home, son.", 3.0)
		return
	var m: Dictionary = FAMILY_MISSIONS[id]
	fam = id
	fam_i = 0
	fam_t = m["time"]
	_say(id, m["start"], 6.0)
	Audio.voice("fam_%s_start" % id)
	controls.show_mission("FAMILY", m["title"], m["need"])
	_place_checkpoint()


func _place_checkpoint() -> void:
	if checkpoint:
		checkpoint.queue_free()
	var m: Dictionary = FAMILY_MISSIONS[fam]
	checkpoint = Node3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 3.4
	ring.outer_radius = 3.9
	Beast.part(checkpoint, ring, Color(1, 0.8, 0.25), Vector3(0, 4, 0), Vector3.ONE, Vector3(PI / 2, 0, 0), 0.2, 1.0)
	var beam := CylinderMesh.new()
	beam.top_radius = 0.4
	beam.bottom_radius = 0.4
	beam.height = 40.0
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1, 0.8, 0.25, 0.35)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var b := MeshInstance3D.new()
	b.mesh = beam
	b.material_override = bm
	b.position.y = 20
	checkpoint.add_child(b)
	add_child(checkpoint)
	checkpoint.position = m["pts"][fam_i]
	_update_map_npcs()


func _update_family(delta: float) -> void:
	for id in npcs:
		npcs[id]["mark"].visible = stage >= 4 and fam == "" and ((FAMILY_MISSIONS.has(id) and not Game.roam_done.has(id)) or (id == "rana" and _party_ready()))
	_update_story(delta)
	if fam == "" or not FAMILY_MISSIONS.has(fam):
		return
	var m: Dictionary = FAMILY_MISSIONS[fam]
	var right_car: bool = driving and car.kind == m["car"]
	checkpoint.rotate_y(delta * 1.5)
	if m["time"] > 0.0 and fam_i > 0:
		fam_t -= delta
		if fam_t <= 0.0:
			_fam_end(false)
			return
	var prog := "%d/%d" % [fam_i, m["pts"].size()]
	if not right_car:
		controls.mission_obj = m["need"]
	elif m["time"] > 0.0 and fam_i > 0:
		controls.mission_obj = "Checkpoint %s   %d sec" % [prog, ceili(fam_t)]
	else:
		controls.mission_obj = "Drive to the golden ring  %s" % prog
	if right_car and car.global_position.distance_to(checkpoint.position) < 7.0:
		fam_i += 1
		Audio.sfx("coin", 0.0, 0.0)
		if fam_i >= m["pts"].size():
			_fam_end(true)
		else:
			controls.notify("CHECKPOINT %d/%d" % [fam_i, m["pts"].size()], 1.0)
			_place_checkpoint()


func _fam_end(won: bool) -> void:
	var m: Dictionary = FAMILY_MISSIONS[fam]
	if won:
		money += m["reward"]
		_story_done(fam)
		controls.notify("MISSION PASSED  +₹%s" % controls._fmt_inr(m["reward"]), 4.0)
		Audio.announce("ann_passed")
		_say(fam, m["win"], 6.0)
		Audio.voice("fam_%s_win" % fam, false)
	else:
		controls.notify("MISSION FAILED", 3.0)
		_say(fam, m.get("fail", "Try again."), 6.0)
		Audio.voice("fam_%s_fail" % fam, false)
	checkpoint.queue_free()
	checkpoint = null
	fam = ""
	controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", _next_hint())
	_update_map_npcs()


var _pois: Array = []      # fixed places on the map
var _pois_key := ""


func _update_map_npcs() -> void:
	if street and _pois_key != str(Game.turfs) + "|":   # hideouts first (their pins win); again whenever one changes hands
		_pois_key = str(Game.turfs) + "|"
		controls.map_pois = street.markers().filter(func(m): return m.has("name")) + _pois
	var l := [{"pos": VIKRANT_POS, "color": Color(1, 0.5, 0.1)}, {"pos": RANA_POS, "color": Color(1, 0.85, 0.4)}]
	if checkpoint:
		l.append({"pos": checkpoint.position, "color": Color(1, 0.9, 0.2)})
	if street:
		l += street.markers()
	if zara and Game.zara.get("met", false):
		l.append(zara.marker())
	if story and story.marker and story.marker.visible:
		l.append({"pos": story.marker.global_position, "color": Color(1, 0.4, 0.75)})
	if villages:
		l += villages.markers()
	controls.map_npcs = l


# ---------------------------------------------------------------- cars + bodyguards

## Nearest car within reach of a door (limo is long), or null.
func _near_car():
	var best = null
	var bd := 1e9
	for c in cars:
		if c in forsale:
			continue
		if c.kind == "cruise":
			var r: float = c.reach(player.global_position)
			if r < 3.5 and r < bd:
				best = c
				bd = r
			continue
		var d: float = player.global_position.distance_to(c.global_position)
		if d < c.spec["len"] / 2.0 + 2.5 and d < bd:
			best = c
			bd = d
	return best


func _near_forsale():
	for c in forsale:
		if player.global_position.distance_to(c.global_position) < c.spec["len"] / 2.0 + 2.5:
			return c
	return null


## DUBEY CARS: mega showroom in the east outskirts (56 x 100 m hall, open front to the city). All 10 concept cars on
## gold platforms, two staggered rows, noses to the open front. Display cars are real cars, locked until bought
## (saved in Game.garage). The 3 hidden cars are here too: buy them, or find them free under covers in the city.
func _at_dealer() -> bool:
	for at: Vector3 in VillagesScript.DEALER.values():   # BHALU / SAANP MOTORS
		var w: Vector3 = player.global_position - at
		if absf(w.x) < 30.0 and absf(w.z) < 31.0:
			return true
	var p: Vector3 = player.global_position - StreetScript.DEALER_POS
	return absf(p.x) < 30.0 and absf(p.z) < 52.0


func _build_dealer() -> void:
	var c := StreetScript.DEALER_POS
	var dark := Color(0.08, 0.08, 0.1)
	var gold := Color(1, 0.78, 0.25)
	Beast.part(self, Beast.box(Vector3(56, 0.04, 100)), Color(0.95, 0.95, 0.97), c + Vector3(0, 0.06, 0), Vector3.ONE, Vector3.ZERO, 0.1)   # flush floor: cars drive straight off
	_road_strip(Vector3((300.0 + c.x - 28.0) / 2.0, 0.05, c.z), Vector3(c.x - 28.0 - 300.0, 0.04, 14))   # driveway from the city outer road
	_static_box(c + Vector3(28.5, 7, 0), Vector3(1, 14, 101), dark, Vector3.ZERO, 0.3)                    # back wall
	for z in [-50.5, 50.5]:
		_static_box(c + Vector3(0, 7, z), Vector3(58, 14, 1), dark, Vector3.ZERO, 0.3)                    # side walls
	Beast.part(self, Beast.box(Vector3(58, 0.6, 102)), dark, c + Vector3(0, 14.2, 0), Vector3.ONE, Vector3.ZERO, 0.3)   # roof
	Beast.part(self, Beast.box(Vector3(0.4, 0.5, 102)), gold, c + Vector3(-28.6, 13.6, 0), Vector3.ONE, Vector3.ZERO, 0.3, 0.6)
	for z in [-49.0, -27.0, 27.0, 49.0]:   # gold pillars on the open front (wide gaps for driving out)
		_static_box(c + Vector3(-28, 7, z), Vector3(1.2, 14, 1.2), gold, Vector3.ZERO, 0.3)
	var glow := StandardMaterial3D.new()   # ceiling light strips
	glow.albedo_color = Color(1, 0.97, 0.9)
	glow.emission_enabled = true
	glow.emission = Color(1, 0.95, 0.85)
	glow.emission_energy_multiplier = 2.0
	for x in [-14.0, 0.0, 14.0]:
		var strip := Beast.part(self, Beast.box(Vector3(1.2, 0.1, 94)), Color.WHITE, c + Vector3(x, 13.85, 0))
		strip.material_override = glow
	for t in [["DUBEY CARS", 800, 10.0, gold, -28.9], ["SUPERCARS  •  HYPERCARS  •  FIT FOR A LION", 120, 16.5, Color.WHITE, -28.9],
			["DUBEY CARS", 300, 8.0, gold, 27.9]]:
		var l := Label3D.new()
		l.text = t[0]
		l.font_size = t[1]
		l.outline_size = 24
		l.modulate = t[3]
		l.position = c + Vector3(t[4], t[2], 0)
		l.rotation.y = -PI / 2   # both face -X: the city (front) / the showroom floor (back wall)
		add_child(l)
	for s in SHOWROOM:
		var plat := CylinderMesh.new()
		plat.top_radius = 3.6
		plat.bottom_radius = 3.7
		plat.height = 0.05
		Beast.part(self, plat, gold, c + Vector3(s[1], 0.09, s[2]), Vector3.ONE, Vector3.ZERO, 0.25, 0.6)
	_build_gang_wings()


## G17 gang showrooms, each in its own village (villages.gd DEALER): BHALU MOTORS in Bhalu Gaon, SAANP MOTORS in Shapua.
## Compact 36 x 46 m halls, glass front (-X) to the village's main lane, two tight rows of raised turntables (cars spin
## until bought), lit plinths, glossy floor, gang decor. Rows are offsets from the hall's centre; `_ensure_wing` builds
## a hall's cars and staff when Sheru comes near.
const BHALU_ROOM := [["brute", -7.0, -17.0], ["safari", -7.0, -8.5], ["jungleking", -7.0, 0.0], ["sonabhalu", -7.0, 8.5], ["kabaadi", -7.0, 17.0],
		["laalpatti", 8.0, -17.0], ["shahadraja", 8.0, -8.5], ["jamun", 8.0, 0.0], ["aagbaaz", 8.0, 8.5], ["harimirch", 8.0, 17.0]]
## Naagraj sells his five plainer cars (owner OK 2026-12-25); his best stay steal-only. All ten stand in the shed at SAAP GARAGE.
const SAANP_ROOM := [["purananaag", -4.0, -17.0], ["kaantakobra", -4.0, -8.5], ["malaimamba", -4.0, 0.0], ["rajnaag", -4.0, 8.5], ["haradhaman", -4.0, 17.0]]
const WING_THEME := {
	"bhalu": {"title": "BHALU MOTORS", "sub": "JUNGLE KE RAJA KI GAADIYAN", "trim": Color(0.95, 0.66, 0.18), "lamp": Color(1.0, 0.62, 0.2),
		"floor": ["planks", 3.0, Color(0.5, 0.33, 0.2)], "wall": ["planks", 2.5, Color(0.42, 0.3, 0.22)], "npc": "bhalu"},
	"saanp": {"title": "SAANP MOTORS", "sub": "NAAGRAJ KI SAWAARI", "trim": Color(0.8, 0.62, 0.28), "lamp": Color(0.2, 1.0, 0.45),
		"floor": ["marble", 4.0, Color(0.3, 0.62, 0.4)], "wall": ["concrete", 3.0, Color(0.1, 0.2, 0.14)], "npc": "naag"},
}
var _wing_spots := {}    # kind -> turntable centre (cars spin there until bought / driven off)
var _wing_plinths := {}  # kind -> plinth Label3D (copies the car's tag text)
var _wing_spin := []     # turntable top discs


func _build_gang_wings() -> void:
	_build_wing(VillagesScript.DEALER["bhalu"], WING_THEME["bhalu"], BHALU_ROOM, "bear")
	_build_wing(VillagesScript.DEALER["naag"], WING_THEME["saanp"], SAANP_ROOM, "cobra")


func _wing_mm(mesh: Mesh, mat: Material, xf: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.visibility_range_end = 220.0
	add_child(mi)


func _glow(c: Color, e := 2.0) -> StandardMaterial3D:
	var g := StandardMaterial3D.new()
	g.albedo_color = c
	g.emission_enabled = true
	g.emission = c
	g.emission_energy_multiplier = e
	return g


func _build_wing(c: Vector3, th: Dictionary, rows: Array, crest: String) -> void:
	const HX := 18.0   # half depth (x)
	const HZ := 23.0   # half width (z)
	const H := 9.0
	var trim: Color = th["trim"]
	var lamp: Color = th["lamp"]
	var fl: Array = th["floor"]
	var floor_mat: StandardMaterial3D = Beast.tex_mat(fl[0], fl[1], fl[2], 0.12, false).duplicate()   # lacquered: lights reflect
	floor_mat.roughness = 0.12 if crest == "bear" else 0.25
	floor_mat.metallic_specular = 0.8 if crest == "bear" else 0.35   # marble: polished, not a mirror of the sky
	Beast.part(self, Beast.box(Vector3(HX * 2, 0.04, HZ * 2)), Color.WHITE, c + Vector3(0, 0.06, 0)).material_override = floor_mat
	_road_strip(Vector3(c.x - HX - 9.0, 0.05, c.z), Vector3(18, 0.04, 30))   # wide apron to the north-south road
	var wl: Array = th["wall"]
	var wall: Material = Beast.tex_mat(wl[0], wl[1], wl[2], 0.6)
	for w in [[Vector3(HX + 0.5, H / 2, 0), Vector3(1, H, HZ * 2 + 1)], [Vector3(0, H / 2, -HZ - 0.5), Vector3(HX * 2 + 2, H, 1)], [Vector3(0, H / 2, HZ + 0.5), Vector3(HX * 2 + 2, H, 1)]]:
		(_static_box(c + w[0], w[1], Color.WHITE, Vector3.ZERO, 0.6).get_child(1) as MeshInstance3D).material_override = wall
	Beast.part(self, Beast.box(Vector3(HX * 2 + 2, 0.5, HZ * 2 + 2)), Color(0.06, 0.05, 0.05), c + Vector3(0, H + 0.25, 0))   # roof
	# glass front: panels at both ends + a transom; the 34 m middle stays open so cars drive straight out
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.75, 0.85, 0.2)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.6
	glass.roughness = 0.04
	for z in [-HZ + 2.0, HZ - 2.0]:
		_static_box(c + Vector3(-HX, H / 2, z), Vector3(0.15, H, 4.0), Color.WHITE, Vector3.ZERO, 0.1).get_child(1).material_override = glass
	Beast.part(self, Beast.box(Vector3(0.15, H - 5.5, HZ * 2)), Color.WHITE, c + Vector3(-HX, 5.5 + (H - 5.5) / 2, 0)).material_override = glass
	for z in [-HZ, -HZ + 4.0, HZ - 4.0, HZ]:   # mullions
		Beast.part(self, Beast.box(Vector3(0.3, H, 0.3)), trim, c + Vector3(-HX, H / 2, z), Vector3.ONE, Vector3.ZERO, 0.3, 0.8)
	Beast.part(self, Beast.box(Vector3(0.4, 0.4, HZ * 2)), trim, c + Vector3(-HX, 5.5, 0), Vector3.ONE, Vector3.ZERO, 0.3, 0.8)
	for t in [[th["title"], 360, H + 2.4, -HX - 0.4, trim], [th["sub"], 90, H + 0.9, -HX - 0.4, Color.WHITE]]:   # lettering outside, over the glass
		var l := Label3D.new()
		l.text = t[0]
		l.font_size = t[1]
		l.outline_size = 28
		l.modulate = t[4]
		l.position = c + Vector3(t[3], t[2], 0)
		l.rotation.y = -PI / 2
		add_child(l)
	var probe := ReflectionProbe.new()   # glossy floor reflects the hall, not the outdoor sky
	probe.size = Vector3(HX * 2, H, HZ * 2)
	probe.position = c + Vector3(0, H / 2, 0)
	probe.interior = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = lamp.lerp(Color(0.15, 0.12, 0.1), 0.8)
	add_child(probe)
	# lighting: two warm/emerald fills + ceiling strips in the gang colour
	for z in [-11.0, 11.0]:
		var om := OmniLight3D.new()
		om.light_color = lamp.lerp(Color.WHITE, 0.6)
		om.light_energy = 2.5
		om.omni_range = 24.0
		om.position = c + Vector3(0, H - 1.5, z)
		om.distance_fade_enabled = true
		om.distance_fade_begin = 140.0
		add_child(om)
	var strip := _glow(lamp.lerp(Color.WHITE, 0.5), 2.5)
	for x in [-12.0, 0.0, 12.0]:
		Beast.part(self, Beast.box(Vector3(0.8, 0.08, HZ * 2 - 4)), Color.WHITE, c + Vector3(x, H - 0.05, 0)).material_override = strip
	# glowing honeycomb on the side + back walls (dark hex frame, lit cell inside)
	var hex := CylinderMesh.new()
	hex.top_radius = 1.0
	hex.bottom_radius = 1.0
	hex.height = 0.12
	hex.radial_segments = 6 if crest == "bear" else 4   # honeycomb (bhalu) / overlapping diamond snake scales (saanp)
	hex.rings = 1
	var cell := hex.duplicate()
	cell.top_radius = 0.8
	cell.bottom_radius = 0.8
	var frames := []
	var cells := []
	for wall_i in 3:   # 0: wall at -HZ (normal +Z), 1: wall at +HZ (normal -Z), 2: back wall (normal -X)
		var n: Vector3 = [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(-1, 0, 0)][wall_i]
		var b := Basis(Vector3.RIGHT, PI / 2) if wall_i == 0 else (Basis(Vector3.RIGHT, -PI / 2) if wall_i == 1 else Basis(Vector3.BACK, PI / 2))
		var span: float = HX - 2.0 if wall_i < 2 else HZ - 2.0
		var sc := 1.0 if crest == "bear" else 0.5   # saanp: a dense field of small scales
		for row in (3 if crest == "bear" else 7):
			var u := -span + (0.866 if row % 2 else 0.0) * sc
			while u <= span:
				if not (wall_i == 2 and absf(u) < 6.0):   # gap behind the statue
					var y := 4.2 + row * 1.5 * sc
					var p0: Vector3 = c + Vector3(u, y, (-HZ + 0.1) if wall_i == 0 else (HZ - 0.1))
					if wall_i == 2:
						p0 = c + Vector3(HX - 0.1, y, u)
					frames.append(Transform3D(b.scaled_local(Vector3.ONE * sc), p0))
					cells.append(Transform3D(b.scaled_local(Vector3.ONE * sc), p0 + n * 0.08))
				u += 1.732 * sc
	_wing_mm(hex, Beast.mat(Color(0.07, 0.05, 0.04), 0.4, 0.5), frames)
	_wing_mm(cell, _glow(lamp.lerp(Color(0.35, 0.14, 0.02) if crest == "bear" else Color(0.02, 0.25, 0.1), 0.55), 0.55), cells)
	# the big statue at the back, facing the entrance
	var carve: Material = Beast.tex_mat("planks", 1.5, Color(0.62, 0.42, 0.24), 0.5) if crest == "bear" else Beast.mat(trim, 0.25, 0.9)
	var sb := c + Vector3(HX - 3.2, 0, 0)
	if crest == "bear":
		Beast.part(self, Beast.box(Vector3(3.2, 1.2, 4.4)), Color(0.08, 0.07, 0.06), sb + Vector3(0, 0.6, 0), Vector3.ONE, Vector3.ZERO, 0.3, 0.4)
	var dark := Beast.mat(Color(0.03, 0.03, 0.03), 0.15, 0.3)
	if crest == "bear":   # carved wooden bear head
		for e in [[Vector3(0, 3.0, 0), Vector3(1.6, 1.4, 1.9)], [Vector3(0, 5.0, 0), Vector3(1.75, 1.6, 1.8)], [Vector3(0.2, 6.5, -1.3), Vector3(0.6, 0.6, 0.35)],
				[Vector3(0.2, 6.5, 1.3), Vector3(0.6, 0.6, 0.35)], [Vector3(-1.45, 4.6, 0), Vector3(0.75, 0.6, 0.75)]]:
			Beast.part(self, Beast.sphere(1.0), Color.WHITE, sb + e[0], e[1]).material_override = carve
		for e in [[Vector3(-2.15, 4.85, 0), 0.26], [Vector3(-1.45, 5.55, -0.6), 0.16], [Vector3(-1.45, 5.55, 0.6), 0.16]]:
			Beast.part(self, Beast.sphere(e[1]), Color.WHITE, sb + e[0]).material_override = dark
	else:   # Naagraj statue (giant brass naag, made lazily in _wing_staff) on a dark plinth with emerald eyes-light
		Beast.part(self, Beast.box(Vector3(3.6, 1.0, 4.6)), Color(0.05, 0.1, 0.07), sb + Vector3(0, 0.5, 0), Vector3.ONE, Vector3.ZERO, 0.2, 0.5)
		Beast.part(self, Beast.box(Vector3(3.7, 0.12, 4.7)), trim, sb + Vector3(0, 1.0, 0), Vector3.ONE, Vector3.ZERO, 0.25, 0.9)
		var eye := _glow(lamp, 4.0)
		var sign_c := c + Vector3(-HX - 0.6, H + 4.6, 0)   # snake-head sign over the glass front
		Beast.part(self, Beast.sphere(1.0), Color.WHITE, sign_c, Vector3(0.5, 1.3, 2.2)).material_override = carve
		for z in [-0.7, 0.7]:
			Beast.part(self, Beast.sphere(0.22), Color.WHITE, sign_c + Vector3(-0.45, 0.35, z)).material_override = eye
		for z in [-0.12, 0.12]:   # forked tongue
			Beast.part(self, Beast.box(Vector3(0.9, 0.06, 0.06)), Color(0.8, 0.1, 0.1), sign_c + Vector3(-0.8, -0.6, z), Vector3.ONE, Vector3(0, z * 2.0, 0))
		for z in [-HZ + 4.0, HZ - 4.0]:   # brass front pillars, each wrapped by a cobra (helix of scales)
			var pc: Vector3 = c + Vector3(-HX + 1.2, 0, z)
			Beast.part(self, Beast.box(Vector3(0.9, H, 0.9)), trim, pc + Vector3(0, H / 2, 0), Vector3.ONE, Vector3.ZERO, 0.25, 0.9)
			var coil := []
			for k in 40:
				var a := k * 0.45
				coil.append(Transform3D(Basis().scaled(Vector3.ONE * (0.32 - k * 0.004)), pc + Vector3(cos(a) * 0.62, 0.6 + k * 0.17, sin(a) * 0.62)))
			_wing_mm(Beast.sphere(1.0), Beast.mat(Color(0.12, 0.35, 0.18), 0.3, 0.6), coil)
	# hanging pieces from the ceiling: old tyres on chains (bhalu) / green lanterns (saanp)
	var rubber := Beast.mat(Color(0.05, 0.05, 0.05), 0.85)
	var steel := Beast.mat(Color(0.35, 0.35, 0.36), 0.35, 0.9)
	for hp in [Vector3(-14, 0, -18), Vector3(-14, 0, 18), Vector3(-4, 0, -20.5), Vector3(-4, 0, 20.5), Vector3(10, 0, -20.5), Vector3(10, 0, 20.5)]:
		var top: Vector3 = c + hp + Vector3(0, H, 0)
		Beast.part(self, Beast.box(Vector3(0.05, 3.0, 0.05)), Color.WHITE, top - Vector3(0, 1.5, 0)).material_override = steel
		if crest == "bear":
			var ty := TorusMesh.new()
			ty.inner_radius = 0.3
			ty.outer_radius = 0.52
			Beast.part(self, ty, Color.WHITE, top - Vector3(0, 3.5, 0), Vector3.ONE, Vector3(PI / 2, 0, 0)).material_override = rubber
		else:
			Beast.part(self, Beast.box(Vector3(0.5, 0.7, 0.5)), Color.WHITE, top - Vector3(0, 3.35, 0)).material_override = _glow(lamp, 3.0)
			Beast.part(self, Beast.box(Vector3(0.62, 0.1, 0.62)), trim, top - Vector3(0, 2.95, 0), Vector3.ONE, Vector3.ZERO, 0.3, 0.9)
	# reception desk + oil-drum tables (front corner, clear of the turntables and the drive-out lane)
	var dz := HZ - 2.6
	var desk := _static_box(c + Vector3(-HX + 4.0, 0.55, dz), Vector3(1.0, 1.1, 3.6), Color.WHITE, Vector3.ZERO, 0.4)
	(desk.get_child(1) as MeshInstance3D).material_override = wall
	Beast.part(self, Beast.box(Vector3(1.15, 0.08, 3.75)), trim, c + Vector3(-HX + 4.0, 1.14, dz), Vector3.ONE, Vector3.ZERO, 0.25, 0.8)
	var drum := CylinderMesh.new()
	drum.top_radius = 0.42
	drum.bottom_radius = 0.42
	drum.height = 0.9
	drum.radial_segments = 16
	var tin := Beast.tex_mat("tin", 1.0, Color(0.55, 0.2, 0.12) if crest == "bear" else Color(0.15, 0.35, 0.2), 0.6)
	for dp in [Vector3(-HX + 2.0, 0, -HZ + 2.5), Vector3(-HX + 3.6, 0, -HZ + 1.8), Vector3(HX - 2.5, 0, -HZ + 2.2)]:
		Beast.part(self, drum, Color.WHITE, c + dp + Vector3(0, 0.45, 0)).material_override = tin
	# turntables: raised disc + gang-colour rim + light cone + a lit plinth in front
	var cone_mat := StandardMaterial3D.new()
	cone_mat.albedo_color = Color(lamp.lerp(Color.WHITE, 0.7), 0.07)
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beam := CylinderMesh.new()
	beam.top_radius = 0.5
	beam.bottom_radius = 3.2
	beam.height = H - 0.4
	beam.cap_top = false
	beam.cap_bottom = false
	for s in rows:
		var at: Vector3 = c + Vector3(s[1], 0, s[2])
		_wing_spots[s[0]] = at
		var tt := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 3.2
		cyl.height = 0.24
		cs.shape = cyl
		tt.add_child(cs)
		tt.position = at + Vector3(0, 0.12, 0)
		add_child(tt)
		var disc := CylinderMesh.new()
		disc.top_radius = 3.2
		disc.bottom_radius = 3.3
		disc.height = 0.24
		disc.radial_segments = 40
		Beast.part(self, disc, Color(0.07, 0.07, 0.08), at + Vector3(0, 0.12, 0), Vector3.ONE, Vector3.ZERO, 0.1, 0.6)
		var ring := TorusMesh.new()
		ring.inner_radius = 3.18
		ring.outer_radius = 3.34
		ring.rings = 48
		Beast.part(self, ring, Color.WHITE, at + Vector3(0, 0.2, 0)).material_override = _glow(trim, 1.2)
		var mark := Beast.part(self, Beast.box(Vector3(0.25, 0.02, 2.6)), Color.WHITE, at + Vector3(0, 0.25, 0))   # shows the spin
		mark.material_override = _glow(trim, 0.6)
		_wing_spin.append(mark)
		var bm := MeshInstance3D.new()
		bm.mesh = beam
		bm.material_override = cone_mat
		bm.position = at + Vector3(0, beam.height / 2 + 0.2, 0)
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bm.visibility_range_end = 120.0
		add_child(bm)
		var pp := at + Vector3(-4.3, 0, 0)   # plinth on the entrance side
		Beast.part(self, Beast.box(Vector3(0.5, 1.0, 1.6)), Color(0.06, 0.05, 0.05), pp + Vector3(0, 0.5, 0), Vector3.ONE, Vector3.ZERO, 0.2, 0.5)
		Beast.part(self, Beast.box(Vector3(0.04, 0.1, 1.5)), Color.WHITE, pp + Vector3(-0.26, 0.98, 0)).material_override = _glow(trim, 1.0)
		var pl := Label3D.new()
		pl.font_size = 64
		pl.outline_size = 10
		pl.pixel_size = 0.0035
		pl.modulate = trim.lerp(Color.WHITE, 0.25)
		pl.outline_modulate = Color(0, 0, 0, 0.8)
		pl.position = pp + Vector3(-0.29, 0.62, 0)
		pl.rotation.y = -PI / 2
		add_child(pl)
		_wing_plinths[s[0]] = pl


## Wing staff + per-frame spin (cars on turntables until bought / driven away). The staff model is heavy: made
## with the cars (lazy), not with the world.
func _wing_staff(who: String) -> void:
	var hall: Vector3 = VillagesScript.DEALER[who]
	var m := Beast.glb(who)
	if m:
		add_child(m)
		m.position = hall + Vector3(-18.0 + 4.9, 0, 23.0 - 2.6)
		m.rotation.y = PI / 2   # faces the glass front / customers
		var ap := Beast.anim(m)
		if ap:
			ap.play("talk" if ap.has_animation("talk") else "idle")
	if who != "naag":
		return
	var st := Beast.glb("naag")   # SAANP MOTORS: giant brass Naagraj statue at the back wall
	if st:
		add_child(st)
		st.position = hall + Vector3(18.0 - 3.2, 1.06, 0)
		st.rotation.y = PI / 2
		st.scale = Vector3.ONE * 3.2
		var brass := Beast.mat(WING_THEME["saanp"]["trim"], 0.22, 1.0)
		for gi in st.find_children("*", "GeometryInstance3D", true, false):
			(gi as GeometryInstance3D).material_override = brass
		var sap := Beast.anim(st)
		if sap:
			sap.play("idle" if sap.has_animation("idle") else "stand")
			sap.seek(0.4, true)
			sap.pause()
		var up := SpotLight3D.new()   # hero uplight from the plinth edge + green glow at head height
		up.light_color = Color(1, 0.85, 0.55)
		up.light_energy = 6.0
		up.spot_range = 12.0
		up.spot_angle = 28.0
		up.position = st.position + Vector3(-3.0, 0.2, 0)
		add_child(up)
		up.look_at(st.position + Vector3(0, 4.5, 0))
		var eg := OmniLight3D.new()
		eg.light_color = WING_THEME["saanp"]["lamp"]
		eg.light_energy = 2.0
		eg.omni_range = 3.0
		eg.position = st.position + Vector3(-1.2, 5.6, 0)
		add_child(eg)


func _spin_wings(delta: float) -> void:
	for d in _wing_spin:
		if is_instance_valid(d):
			d.rotation.y += delta * 0.35
	for c in forsale:
		if not is_instance_valid(c) or not _wing_spots.has(c.kind) or (driving and c == car):
			continue
		var at: Vector3 = _wing_spots[c.kind]
		if Vector2(c.global_position.x - at.x, c.global_position.z - at.z).length() < 1.5:
			c.rotation.y += delta * 0.35
		var pl: Label3D = _wing_plinths[c.kind]
		var tag: Label3D = c.find_children("*", "Label3D", false, false)[0] if c.get_child_count() else null
		if tag and tag.visible:
			pl.text = tag.text
			tag.visible = false   # the plinth carries it


## Display rows actually on sale: the hero row + every Bhalu car whose GLB is finished (TRELLIS runs on a daily
## free quota, so the wing fills up over days; an empty platform is fine).
func _showroom_rows() -> Array:
	return SHOWROOM + (BHALU_ROOM + SAANP_ROOM).filter(func(s): return CarScript.KINDS.has(s[0]) and ResourceLoader.exists("res://assets/world/cars/%s.glb" % s[0]))


## The 10 display cars are the heaviest part of the world build (~25 % of it), so they are made only when
## Sheru gets near DUBEY CARS or the garage needs one (buy / test drive).
func _ensure_showroom() -> void:
	_flush_stock()
	if showroom_built:
		return
	showroom_built = true
	_show_cars(SHOWROOM, StreetScript.DEALER_POS)


## Driving up to a dealer: his cars are read on a thread and put down one at a time (all in one frame = a freeze).
var _stock_q := []   # [showroom row, hall centre]
var _stock_wait := 0


func _queue_stock(rows: Array, c: Vector3) -> void:
	for s in rows:
		var path: String = CarScript.glb(s[0])
		if ResourceLoader.exists(path):
			_stock_q.append([s, c])


func _stock_tick() -> void:
	_stock_wait -= 1
	if _stock_q.is_empty() or _stock_wait > 0:
		return
	var path: String = CarScript.glb(_stock_q[0][0][0])
	if not _streamed(path):
		return
	var keep = ResourceLoader.load_threaded_get(path)   # held until car.gd loads it from the cache
	var q: Array = _stock_q.pop_front()
	if keep:
		_show_cars([q[0]], q[1])
	_stock_wait = 6


## True once a file is read on a thread. ONE file at a time for the whole world: several at once can lock up while their
## shaders are new (game.gd _preload_world).
var _reading := ""
func _streamed(path: String) -> bool:
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_LOADED, ResourceLoader.THREAD_LOAD_FAILED:
			return true
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:   # not asked for yet: wait for the file being read now
			if _reading == "" or ResourceLoader.load_threaded_get_status(_reading) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				_reading = path
				ResourceLoader.load_threaded_request(path)
	return false


## Somebody needs the cars now (garage screen, tests).
func _flush_stock() -> void:
	while not _stock_q.is_empty():
		var q: Array = _stock_q.pop_front()
		var keep = load(CarScript.glb(q[0][0]))
		if keep:
			_show_cars([q[0]], q[1])


var _wing_built := {}   # who -> true


func _ensure_wing(who: String) -> void:
	_flush_stock()
	if _wing_built.has(who):
		return
	_wing_built[who] = true
	_wing_staff(who)
	_show_cars(BHALU_ROOM if who == "bhalu" else SAANP_ROOM, VillagesScript.DEALER[who])


func _show_cars(rows: Array, c: Vector3) -> void:
	for s in rows:
		if not CarScript.KINDS.has(s[0]) or not ResourceLoader.exists("res://assets/world/cars/%s.glb" % s[0]):
			continue
		var kind: String = s[0]
		var at := c + Vector3(s[1], 0, s[2])
		var cb := CharacterBody3D.new()
		cb.set_script(CarScript)
		cb.kind = kind
		cb.position = at + Vector3(0, 0.5, 0)
		cb.rotation.y = PI / 2   # nose to the open front (-X): drive straight out
		add_child(cb)
		cb.crashed.connect(_on_crash)
		cb.drift_score.connect(_on_drift)
		cb.controls = controls
		rig.exclude(cb)
		cars.append(cb)
		for gi in cb.find_children("*", "GeometryInstance3D", true, false):   # showroom: phone budget
			(gi as GeometryInstance3D).visibility_range_end = 160.0
		var tag := Label3D.new()
		tag.font_size = 64
		tag.outline_size = 14
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position = Vector3(0, 3.2, 0)
		cb.add_child(tag)
		if not Game.garage.has(kind):
			forsale.append(cb)
			var hid: bool = cb.spec.get("hidden", false)
			tag.text = "%s\n%s%s" % [cb.spec["name"], CarScript.price_text(cb.spec["price"]), "\nOR FIND IT FREE IN THE CITY" if hid and not cb.spec.has("steal") else ""]
			tag.modulate = Color(1, 0.85, 0.35)
		else:
			tag.text = cb.spec["name"] + "\nYOURS"
			tag.modulate = Color(0.5, 1, 0.6)


## The gangs' ten-car sheds beside SAAP GARAGE / BHALU GARAGE: loaded in the background as Sheru comes near, one put down
## per frame. Steal one, shake the gang off: it is Sheru's for good (parked at home from the next start).
var _yard_q: Array = []      # [who, kind]
var _yard_on := {}
var _loot = null
func _saap_yard(here: Vector3) -> void:
	for who: String in VillagesScript.YARD:
		if _yard_on.has(who) or here.distance_to(VillagesScript.RIVAL_GARAGE[who]) > 380.0:
			continue
		_yard_on[who] = true
		for k in VillagesScript.YARD[who]:
			if not Game.garage.has(k) and ResourceLoader.exists(CarScript.glb(k)):
				_yard_q.append([who, k])
	if not _yard_q.is_empty():
		var path := CarScript.glb(_yard_q[0][1])
		if _streamed(path):
			var keep = ResourceLoader.load_threaded_get(path)   # held until car.gd loads it from the cache
			var q: Array = _yard_q.pop_front()
			if keep:
				_park_rival(q[0], q[1])
	if _loot == null:
		return
	if not is_instance_valid(_loot) or _loot.wrecked:
		_loot = null
	elif driving and car == _loot and story.rivals.who == "" and VillagesScript.RIVAL_GARAGE.values().all(func(g): return car.global_position.distance_to(g) > 110.0):
		_loot = null
		Game.garage.append(car.kind)
		var shown = _forsale_of(car.kind)   # the one at SAANP MOTORS is his too now
		if shown:
			_mark_owned(shown)
		Game.save_game()
		controls.banner(car.spec["name"], "STOLEN FROM %s  •  NOW IT IS YOURS" % ("BHALU SARDAR" if car.spec.has("wrap") else "NAAGRAJ"), 3.5)
		Audio.sfx("coin", 0.0)
		Audio.voice("car_bought")


func _park_rival(who: String, kind: String) -> void:
	var cb := CharacterBody3D.new()
	cb.set_script(CarScript)
	cb.kind = kind
	cb.position = VillagesScript.bay(VillagesScript.YARD[who].find(kind), who) + Vector3(0, 0.5, 0)
	cb.rotation.y = PI
	cb.set_meta("rival", who)
	add_child(cb)
	cb.crashed.connect(_on_crash)
	cb.drift_score.connect(_on_drift)
	cb.controls = controls
	rig.exclude(cb)
	cars.append(cb)
	for gi in cb.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).visibility_range_end = 160.0


func _road_strip(at: Vector3, size: Vector3) -> void:
	Beast.part(self, Beast.box(size), Color.WHITE, at).material_override = Beast.tex_mat("asphalt", 6.0, Color(0.62, 0.62, 0.66))


## Owned showroom cars are also delivered home: a parking row on the west lawn of Singh Niwas.
func _deliver_home(kind: String, slot: int) -> void:
	var cb := CharacterBody3D.new()
	cb.set_script(CarScript)
	cb.kind = kind
	cb.position = Vector3(-22 - slot * 6.0, 0.5, 9)
	cb.rotation.y = PI
	add_child(cb)
	cb.crashed.connect(_on_crash)
	cb.drift_score.connect(_on_drift)
	cb.controls = controls
	cars.append(cb)
	if rig:
		rig.exclude(cb)


var _test_car = null   # test drive (ad): unlocked for 120 s
var _test_t := 0.0


func _test_drive(c = null, bring := false) -> void:
	if c == null:
		c = _near_forsale()
	if c == null:
		return
	Ads.show_rewarded(func():
		if bring:
			_bring_and_drive.call_deferred(c)
		forsale.erase(c)
		c.controls = controls
		rig.exclude(c)
		_test_car = c
		_test_t = 120.0
		controls.notify("TEST DRIVE: 2 MINUTES  •  %s" % c.spec["name"], 2.5)
		Cloud.track("test_drives"))


func _update_test_drive(delta: float) -> void:
	if _test_car == null:
		return
	_test_t -= delta
	if _test_t <= 0.0 and not (driving and car == _test_car):
		_end_test_drive()
	elif _test_t <= 0.0 and int(_test_t * 10) % 50 == 0:
		controls.notify("TEST DRIVE OVER: step out of the car", 1.0)


## Area names for the profile card + a banner when Sheru enters a new place.
var _area := ""
var _area_t := 0.0


func _area_at(p: Vector3) -> String:
	if SeaScript.at(p) >= 0:
		return SeaScript.ISLES[SeaScript.at(p)][2]
	if sea and sea.ship and sea.ship.aboard(p):
		return "SHERU SAMRAT"
	if not coast.on_land(p):
		return "SHERU SAGAR" if CoastScript.LAKE.has_point(Vector2(p.x, p.z)) else "SAMUNDAR"
	var v: String = villages.area_at(p)
	if v != "":
		return v
	if guns and guns.vendors and guns.vendors.near_chowk(p):   # G13 street vendors
		return "SHERU CHOWK"
	match coast.region_at(p):
		"": return "DEHAAT"   # open countryside between the regions
		"nagar": return "SHER NAGAR"
		"shapua": return "SHAPUA GAON"
		"bhalu": return "BHALU GAON"
		"hills": return "PINE HILLS" if p.distance_to(CoastScript.HILLS + Vector3(-160, 0, -80)) > 110.0 else "PINE LAKE"
		"fort": return "SAND FORT" if absf(p.x - CoastScript.FORT.x) < 90.0 and absf(p.z) < 90.0 else "THE DESERT"
		"harbour": return "HARBOUR CITY"
		"golden": return "SONE KA TAPU"
	var m := maxf(absf(p.x), absf(p.z))
	if m > CoastScript.LAND:
		return "SHERU BEACH" if p.z > CoastScript.LAND and absf(p.x) < 320.0 else "OUTSKIRTS"
	if absf(m - CoastScript.RING) < 10.0:
		return "COASTAL HIGHWAY"
	if absf(p.x - StreetScript.DEALER_POS.x) < 32.0 and absf(p.z - StreetScript.DEALER_POS.z) < 54.0:
		return "DUBEY CARS"
	if m > 320.0:
		return "OUTSKIRTS"
	if PalaceScript.ESTATE.has_point(Vector2(p.x, p.z)):
		return "SINGH NIWAS"
	var bx := int(roundf(p.x / BLOCK))
	var bz := int(roundf(p.z / BLOCK))
	var b := Vector2i(bx, bz)
	if b == StreetScript.THANA_BLOCK:
		return "POLICE STATION"
	if b == TAAJ_BLOCK:
		return "TAAJ TOWER"
	if b in CoastScript.PARK_BLOCKS:
		return "SHERU GARDEN" if b == CoastScript.PARK_BLOCKS[0] else "FLOWER GARDEN"
	for i in street.gangs.size():
		if StreetScript.GANGS[i].has("block") and b == StreetScript.GANGS[i]["block"]:
			return "SHERU KA ADDA" if turf.owned(i) else StreetScript.GANGS[i]["name"]
	if p.distance_to(DOCKS_POS) < 40.0:
		return "DOCKS"
	return "ROYAL HEIGHTS" if maxf(absf(p.x), absf(p.z)) < 140.0 else "CITY"


func _update_area(delta: float) -> void:
	_area_t -= delta
	if _area_t > 0.0:
		return
	_area_t = 0.5
	var a := _area_at(car.global_position if driving else player.global_position)
	if a != _area:
		var first := _area == ""
		_area = a
		controls.area_name = a
		if not first and a != "CITY" and a != "ROYAL HEIGHTS":
			controls.banner(a, "", 2.2)


## Hidden cars: covered (CC0 Poly Haven "Covered Car") at three far corners; PARDA HATAO = free supercar.
var hidden_spots: Array = []   # [{kind, pos, node, hinted}]


func _hidden_list() -> Array:
	return [["sonesher", DOCKS_POS + Vector3(8, 0, -14), PI / 2], ["bhoot", Vector3(264, 0, -230), 0.0], ["barfani", Vector3(-264, 0, 230), PI]]


func _build_hidden_cars() -> void:
	for h in _hidden_list():
		if Game.garage.has(h[0]):
			continue
		var n := Node3D.new()
		n.position = h[1]
		n.rotation.y = h[2]
		add_child(n)
		var cover: Node3D = load("res://assets/world/props/covered_car.glb").instantiate()
		n.add_child(cover)
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.9, 1.4, 4.4)
		cs.shape = sh
		cs.position.y = 0.7
		sb.add_child(cs)
		n.add_child(sb)
		var sp := CPUParticles3D.new()   # gold sparkle: something valuable here
		sp.amount = 16
		sp.lifetime = 1.5
		sp.position.y = 1.4
		sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		sp.emission_box_extents = Vector3(1.0, 0.5, 2.2)
		sp.gravity = Vector3(0, 0.8, 0)
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		sm.radial_segments = 6
		sm.rings = 3
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1, 0.85, 0.3)
		sm.material = mat
		sp.mesh = sm
		sp.visibility_range_end = 60.0
		n.add_child(sp)
		var l := Label3D.new()
		l.text = "???"
		l.font_size = 90
		l.outline_size = 16
		l.modulate = Color(1, 0.85, 0.3)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position.y = 2.6
		l.visibility_range_end = 40.0
		n.add_child(l)
		hidden_spots.append({"kind": h[0], "pos": h[1], "yaw": h[2], "node": n, "hinted": false})


func _near_hidden() -> Dictionary:
	for h: Dictionary in hidden_spots:
		if not driving and player.global_position.distance_to(h["pos"]) < 5.0:
			return h
	return {}


func _update_hidden() -> void:
	for h in hidden_spots:
		var d: float = (car.global_position if driving else player.global_position).distance_to(h["pos"])
		if d < 60.0 and not h["hinted"]:
			h["hinted"] = true
			controls.notify("KUCH CHHUPA HAI YAHAN...", 2.5)
	controls.reveal_on = not _near_hidden().is_empty()


func _reveal_hidden() -> void:
	var h := _near_hidden()
	if h.is_empty():
		return
	hidden_spots.erase(h)
	var n: Node3D = h["node"]
	var cover: Node3D = n.get_child(0)
	for c in n.get_children():
		if c is StaticBody3D or c is Label3D:
			c.queue_free()
	var tw := create_tween().set_parallel(true)   # the cloth flies off
	tw.tween_property(cover, "position", Vector3(1.5, 7.0, -2.0), 1.2).set_ease(Tween.EASE_OUT)
	tw.tween_property(cover, "rotation", Vector3(1.2, 2.5, 0.6), 1.2)
	tw.tween_property(cover, "scale", Vector3.ONE * 0.05, 1.2).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(n.queue_free)
	var cb := CharacterBody3D.new()
	cb.set_script(CarScript)
	cb.kind = h["kind"]
	cb.position = h["pos"] + Vector3(0, 0.5, 0)
	cb.rotation.y = h["yaw"]
	add_child(cb)
	cb.crashed.connect(_on_crash)
	cb.drift_score.connect(_on_drift)
	cb.controls = controls
	cars.append(cb)
	rig.exclude(cb)
	Game.garage.append(h["kind"])
	Game.save_game()
	if _forsale_of(h["kind"]) != null:   # the showroom copy is now his too
		_mark_owned(_forsale_of(h["kind"]))
	_deliver_home(h["kind"], Game.garage.size() - 1)
	var found := _hidden_list().size() - hidden_spots.size()
	controls.notify("CHHUPI GAADI MILI: %s!  (%d/%d)" % [cb.spec["name"], found, _hidden_list().size()], 3.5)
	rig.shake = 0.3
	Audio.sfx("coin", 0.0)
	Audio.voice("car_bought")
	Cloud.track("hidden_found")
	controls.hearts_t = 0.0


## Test car goes straight back onto its showroom platform (still for sale).
func _end_test_drive() -> void:
	var c = _test_car
	_test_car = null
	c.global_transform = c.home
	c.speed = 0.0
	c.velocity = Vector3.ZERO
	c.reset_physics_interpolation()
	forsale.append(c)
	if car == c:
		car = cars[0]
	controls.notify("TEST DRIVE OVER  •  car back in the showroom  •  liked it? BUY IT!", 2.5)


func _paint_car() -> void:
	var c = _near_car()
	if c == null or not c.can_paint():
		return
	var i := (int(Game.paint.get(c.kind, 0)) + 1) % CarScript.PAINTS.size()
	while not CarScript.paint_unlocked(i):
		i = (i + 1) % CarScript.PAINTS.size()
	Game.paint[c.kind] = i
	for other in cars:   # showroom + home copies match
		if other.kind == c.kind:
			other.set_paint(i)
	Game.save_game()
	Audio.sfx("coin", -6.0)
	controls.notify("PAINT: %s" % CarScript.paint_name(i), 1.2)


## ZINDAGI screen actions.
func _on_life(id: String, arg: String) -> void:
	match id:
		"job":
			jobs.start(arg)
		"cancel":
			jobs.cancel()
		"buy_biz":
			life.buy_business(arg)
		"gps":
			controls.waypoint = LifeScript.BUSINESSES[arg][3]
			controls.has_wp = true
			_set_waypoint()


## MERI GAADIYAN screen actions.
func _on_garage(id: String, kind: String, arg: int) -> void:
	match id:
		"buy", "card":
			_ensure_stock(kind)
			var c = _forsale_of(kind)
			if c:
				_buy_car(c, id == "card")
			garage.forsale = _forsale_kinds()
		"test":
			_ensure_stock(kind)
			var c = _forsale_of(kind)
			if c:
				_test_drive(c, true)
		"drive":
			var best = null
			for c in cars:
				if c.kind == kind and not c in forsale and (best == null or c.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position)):
					best = c
			if best:
				_bring_and_drive(best)
		"paint":
			Game.paint[kind] = arg
			for c in cars:
				if c.kind == kind:
					c.set_paint(arg)
			Game.save_game()


## The garage screen buys / test-drives from anywhere: make sure the hall that has this car is stocked.
func _ensure_stock(kind: String) -> void:
	if BHALU_ROOM.any(func(s): return s[0] == kind):
		_ensure_wing("bhalu")
	elif SAANP_ROOM.any(func(s): return s[0] == kind):
		_ensure_wing("naag")
	else:
		_ensure_showroom()


func _forsale_kinds() -> Array:
	return _showroom_rows().map(func(s): return s[0]).filter(func(k): return not Game.garage.has(k))


func _forsale_of(kind: String):
	for c in forsale:
		if c.kind == kind:
			return c
	return null


## Car arrives beside Sheru (on the road side) and he gets in.
func _bring_and_drive(c) -> void:
	if driving:
		_exit_car()
	var side: Vector3 = rig.right_flat() * 3.5
	c.global_position = player.global_position + side + Vector3(0, 0.6, 0)
	c.rotation = Vector3(0, rig.yaw, 0)
	c.speed = 0.0
	c.velocity = Vector3.ZERO
	c.reset_physics_interpolation()
	player.global_position = c.global_position + Vector3(0, 0.5, 2.5)
	car = c
	_enter_car()
	controls.notify(c.spec["name"], 1.5)


## Showroom car becomes the player's: off sale, tag says YOURS, drivable.
func _mark_owned(c) -> void:
	forsale.erase(c)
	for l in c.get_children():
		if l is Label3D:
			l.text = c.spec["name"] + "\nYOURS"
			l.modulate = Color(0.5, 1, 0.6)
	rig.exclude(c)
	c.controls = controls


func _buy_car(c = null, card := false) -> void:
	if c == null:
		c = _near_forsale()
	if c == null:
		return
	var price: int = 0 if card else c.spec["price"]
	if card and not Shop.use_card():
		return
	if money < price:
		controls.notify("PAISE KAM HAIN!", 2.0)
		return
	money -= price
	Game.garage.append(c.kind)
	Game.save_game()
	_mark_owned(c)
	for h in hidden_spots.duplicate():   # bought a hidden car: its city cover goes away
		if h["kind"] == c.kind:
			h["node"].queue_free()
			hidden_spots.erase(h)
	Audio.sfx("coin", 0.0)
	controls.notify(("%s AB AAPKI!  •  CAR CARD" % c.spec["name"]) if card else ("%s AB AAPKI!  -%s" % [c.spec["name"], CarScript.price_text(price)]), 3.0)
	Audio.voice("car_bought")
	Cloud.track("cars_bought")
	_deliver_home(c.kind, Game.garage.size() - 1)


var _drift_live := 0.0   # current drift length: combo ×1 → ×5 every 100 m
var _drift_idle := 0.0


func _on_drift(metres: float) -> void:
	_drift_m += metres
	_drift_live += metres
	_drift_idle = 0.0
	var mult := mini(1 + int(_drift_live / 100.0), 5)
	controls.drift_live = _drift_live
	controls.drift_mult = mult
	if _drift_m >= 60.0:
		_drift_m -= 60.0
		money += 400 * mult
		controls.add_floater("DRIFT ×%d  +₹%s" % [mult, 400 * mult], Color(1, 0.8, 0.3))


## Gold light beam at the big-map waypoint (visible from far away).
func _set_waypoint() -> void:
	if _wp_beam == null:
		_wp_beam = MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.6
		cyl.bottom_radius = 1.6
		cyl.height = 120.0
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1, 0.8, 0.25, 0.35)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		cyl.material = m
		_wp_beam.mesh = cyl
		add_child(_wp_beam)
	_wp_beam.position = controls.waypoint + Vector3(0, 60, 0)
	_wp_beam.visible = true
	Audio.sfx("coin", -6.0)


func _build_guards() -> void:
	for i in GUARD_SLOTS.size():
		var g := Beast.glb("rhino")
		if g == null:
			return
		add_child(g)
		g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved every frame in _update_guards
		g.position = player.global_position + Vector3(GUARD_SLOTS[i].x, 0, GUARD_SLOTS[i].y)
		g.position.y = 0.0
		var ap := Beast.anim(g)
		ap.play("stand")
		ap.seek(i * 0.4)
		guards.append({"node": g, "anim": ap})


## Guards climb out of the car's doors (alternating sides) and fall in behind Sheru.
func _guards_step_out() -> void:
	var b: Basis = car.global_transform.basis
	var half: float = car.spec["wid"] / 2.0 + 0.7
	for i in guards.size():
		var g: Node3D = guards[i]["node"]
		var side := -1.0 if i % 2 == 0 else 1.0
		g.global_position = car.global_position + b.x * side * half + b.z * (0.6 + i * 0.9)
		stand(g, g.global_position, 1.0, player.global_position.y, true)
		g.reset_physics_interpolation()
		g.visible = true
		g.scale = Vector3.ONE * 0.6
		g.create_tween().tween_property(g, "scale", Vector3.ONE, 0.25).set_delay(0.15 * i)
	Audio.sfx("click", 0.0, 0.1)


var _foot_q: PhysicsRayQueryParameters3D


## What feet at x/z stand on: pier, ramp, roof, hill. `top` = the height he comes from. -INF = nothing (open water).
func footing(p: Vector3, top: float) -> float:
	if _foot_q == null:
		_foot_q = PhysicsRayQueryParameters3D.new()
		_foot_q.collision_mask = 1 | 2 | 256   # world, ramps, palace floors
	_foot_q.from = Vector3(p.x, top + 1.5, p.z)
	_foot_q.to = Vector3(p.x, minf(top, 0.0) - 6.0, p.z)
	var skip: Array[RID] = [player.get_rid()]
	for k in 4:   # cars and crates are not ground
		_foot_q.exclude = skip
		var h := get_world_3d().direct_space_state.intersect_ray(_foot_q)
		if h.is_empty():
			break
		if h["collider"] is StaticBody3D:
			return h["position"].y
		skip.append(h["rid"])
	return -INF if coast.over_water(p) else terrain.lift(p.x, p.z)


## Puts somebody who walks by position (guards, police, gangs, people) at p with his feet on what is there.
## Deep water: swims if `swim` or already in it, else false and he stays where he is.
func stand(n: Node3D, p: Vector3, delta: float, top := -INF, swim := false) -> bool:
	var y := footing(p, maxf(top, n.global_position.y))
	var deep: bool = coast.over_water(p) and y < coast.WATER_Y - Beast.SWIM_DEPTH + 0.2
	if deep and not swim and not n.has_meta("afloat") and n.global_position.distance_to(p) < 6.0:
		return false
	if deep:
		y = coast.water_y(p.x, p.z) - Beast.SWIM_DEPTH
		if not n.has_meta("afloat"):
			n.set_meta("afloat", true)
			splash(p, 0.5)
	elif n.has_meta("afloat"):
		n.remove_meta("afloat")
	p.y = lerpf(n.global_position.y, y, minf(1.0, delta * 12.0)) if absf(n.global_position.y - y) < 3.0 else y
	n.global_position = p
	return true


func splash(at: Vector3, big: float) -> void:
	coast.ripples.push(at, 0.6 + 0.5 * big, -0.35 * big)
	var sp := CPUParticles3D.new()
	sp.one_shot = true
	sp.emitting = true
	sp.amount = int(24.0 + 30.0 * big)
	sp.lifetime = 0.8
	sp.explosiveness = 0.9
	sp.direction = Vector3.UP
	sp.spread = 38.0
	sp.initial_velocity_min = 2.0 * big + 1.0
	sp.initial_velocity_max = 5.5 * big + 1.5
	sp.gravity = Vector3(0, -12, 0)
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sp.emission_sphere_radius = 0.5
	var q := SphereMesh.new()
	q.radial_segments = 6
	q.rings = 3
	q.radius = 0.06
	q.height = 0.12
	q.material = Beast.mat(Color(0.86, 0.95, 1.0), 0.2)
	sp.mesh = q
	add_child(sp)
	sp.global_position = Vector3(at.x, coast.water_y(at.x, at.z), at.z)
	get_tree().create_timer(1.2).timeout.connect(sp.queue_free)
	Audio.sfx("splash", linear_to_db(clampf(big, 0.2, 1.0)))


func _swim_clip(ap: AnimationPlayer, moving: bool) -> void:
	coast.ripples.push((ap.get_parent() as Node3D).global_position if ap.get_parent() is Node3D else player.global_position, 0.5, 0.015 * sin(Time.get_ticks_msec() * (0.009 if moving else 0.004)))
	var c := "swim" if moving else "tread"
	if ap.has_animation(c) and ap.current_animation != c:
		ap.play(c, 0.3)
		ap.speed_scale = 1.0


func _update_guards(delta: float) -> void:
	if driving:
		return
	var v: Vector3 = player.velocity
	v.y = 0.0
	if v.length() > 0.5:
		_guard_fwd = _guard_fwd.lerp(v.normalized(), minf(1.0, delta * 4.0)).normalized()
	var right := _guard_fwd.cross(Vector3.UP)
	for i in guards.size():
		if sena.fight(guards[i], delta):   # a gang is on Sheru: guards wade in
			continue
		var g: Node3D = guards[i]["node"]
		var ap: AnimationPlayer = guards[i]["anim"]
		var slot: Vector2 = GUARD_SLOTS[i]
		var target: Vector3 = player.global_position + right * slot.x - _guard_fwd * slot.y
		target = _guard_clear(player.global_position, target)   # never a slot inside a wall (guards walked through buildings)
		var py: float = player.global_position.y
		if not player.swimming and coast.over_water(target) and footing(target, py) < coast.WATER_Y - 1.0:   # on the pier: single file, not beside it
			target = player.global_position
			for way: Vector3 in [-_guard_fwd, right, -right]:
				var q: Vector3 = player.global_position + way * 1.3 * (i + 1)
				if footing(q, py) > coast.WATER_Y - 1.0:
					target = q
					break
		target.y = 0.0
		var d := target - g.global_position
		d.y = 0.0
		var dist := d.length()
		var face := _guard_fwd
		if dist > 20.0 or (dist > 1.0 and _guard_clear(g.global_position, target) != target):   # far behind, or a wall in the way: step in at the slot
			g.global_position = Vector3(target.x, footing(target, py), target.z) if not coast.over_water(target) or footing(target, py) > -100.0 else player.global_position
			stand(g, target, 1.0, py, player.swimming)
			d = Vector3.ZERO
			dist = 0.0
		if dist > (0.05 if g.has_meta("afloat") and not player.swimming else 0.35):   # still in the water beside his place on the deck: not there yet
			var spd := minf(maxf(dist, 0.35) * 2.8, 9.0)
			if not stand(g, g.global_position + d.normalized() * minf(spd * delta, dist), delta, py, player.swimming):   # water between us: step in at the slot
				g.global_position = Vector3(target.x, footing(target, py), target.z)
			face = d.normalized()
			if g.has_meta("afloat"):
				_swim_clip(ap, true)
			else:
				Beast.gait(ap, spd)
		else:
			stand(g, g.global_position, delta, py, true)
			if g.has_meta("afloat"):
				_swim_clip(ap, false)
			elif ap.current_animation != "stand":
				ap.play("stand", 0.3)
				ap.speed_scale = 1.0
		g.rotation.y = lerp_angle(g.rotation.y, atan2(-face.x, -face.z), minf(1.0, delta * 8.0))


var _guard_ray: PhysicsRayQueryParameters3D


## `target` pulled back to this side of any static wall between `from` and it (chest height); unchanged when clear.
func _guard_clear(from: Vector3, target: Vector3) -> Vector3:
	if _guard_ray == null:
		_guard_ray = PhysicsRayQueryParameters3D.new()
		_guard_ray.collision_mask = 1
	var up := Vector3(0, 1.0, 0)
	_guard_ray.from = from + up
	_guard_ray.to = Vector3(target.x, from.y, target.z) + up
	_guard_ray.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(_guard_ray)
	if hit and hit["collider"] is StaticBody3D:
		return hit["position"] - up + (hit["normal"] as Vector3) * 0.5
	return target


const UDAO_LINES := [["sheru_udao1", "Paisa hi paisa! Loot lo!"], ["sheru_udao2", "Sheru bhai ki taraf se, sabke liye!"],
	["sheru_udao3", "Aaj Diwali hai! Note udao!"], ["sheru_udao4", "Paisa haath ka mail hai... aur mere haath bahut gande hain!"],
	["sheru_udao5", "Barso re, noton ke baadal!"], ["sheru_udao6", "Sheher ka asli seth kaun? Sheru!"]]
## "MAKE IT RAIN": Sheru throws a lakh in the air. Unlimited money, so why not.
func _paisa_udao() -> void:
	if driving or money < PAISA_UDAO_COST:
		return
	money -= PAISA_UDAO_COST
	MoneyStorm.spawn(self, player.global_position + _guard_fwd * 1.5)
	zara.on_paisa(player.global_position)
	controls.notify("PAISA UDAO!  -₹1,00,000", 1.5)
	Audio.sfx("coin", 0.0, 0.1)
	if not Audio.voice_playing():   # Sheru shouts one of six lines (Hindi voice, Hinglish subtitle)
		var ul: Array = UDAO_LINES[randi() % UDAO_LINES.size()]
		Audio.voice(ul[0])
		controls.subtitle("SHERU", ul[1], 2.5)
	rig.shake = 0.15


## `--auto` test: board the limo, drive, step out with guards, take Rana's mission.
var _demo_t := 0.0
var _demo_step := 0
var _demo_cam: Camera3D
var _demo_vh: Node   # newcars demo: the G14 vehicle HUD
var _demo_t2 := 0.0
var _demo_last := ""


func _demo(delta: float) -> void:
	_demo_t += delta
	if "--demo=rides" in Game.args():   # G2: parked rides by SHERU CHOWK (2.5 s), then scooter / rickshaw: chase cam 2.5 s, side 1.5 s
		var ph := int((_demo_t - 2.5) / 4.0)
		if _demo_t < 2.5:
			player.global_position = Vector3(22, 1, 102)
			player.model.rotation.y = 0.0
		elif ph < 2:
			var ride = cars.filter(func(c): return c.kind == ["scooter", "cycle_rickshaw"][ph])[0]
			if car != ride or not driving:
				if driving:
					_exit_car()
				car = ride
				player.global_position = ride.global_position + Vector3(1.5, 0, 0)
				_enter_car()
			rig.follow_heading = fmod(_demo_t - 2.5, 4.0) < 2.5
			if not rig.follow_heading:
				rig.yaw = ride.global_rotation.y + PI / 2
	if "--demo=shapua" in Game.args():   # W-grownup close-ups with Sheru in Shapua: stall+vendor, yard, cow, 2-storey house, poles, mandir
		var C := Vector3(2100, 0, 1500)
		var ds: Dictionary = villages.demo_spots
		var shots := [[C + Vector3(83, 1.8, -3), C + Vector3(80, 1.2, -12), C + Vector3(81.5, 0.3, -6.5)]]
		for k in ["yard", "house2"]:
			if ds.has(k):
				var p: Vector3 = ds[k][0]
				var b := Basis(Vector3.UP, ds[k][1])
				var far := 10.0 if k == "yard" else 15.0
				shots.append([p + b * Vector3(3.0, 1.8 if k == "yard" else 3.0, -far), p + b * Vector3(-1.0, 1.0 if k == "yard" else 2.8, -3.0), p + b * Vector3(1.5, 0.3, -far + 3.0)])
		if ds.has("cow"):
			shots.append([ds["cow"] + Vector3(6, 1.7, 6), ds["cow"], ds["cow"] + Vector3(3, 0.3, 4)])
		if ds.has("pole"):
			shots.append([ds["pole"] + Vector3(-5, 1.7, -7), ds["pole"] + Vector3(20, 5.5, 0), ds["pole"] + Vector3(-1, 0.3, -5)])
		shots.append([C + Vector3(-46, 4, -18), C + Vector3(-46, 11, -46), C + Vector3(-44, 0.3, -30)])   # Shiv mandir shikhara
		var i := int(maxf(0.0, _demo_t - 4.0) / 3.0)   # 4 s for vendors to spawn, then 3 s per shot
		if i >= shots.size():
			get_tree().quit()
			return
		controls.visible = i == 0   # first shot keeps the HUD: checks the menu column vs ROAR (F8)
		if _demo_cam == null:
			_demo_cam = Camera3D.new()
			_demo_cam.fov = 70
			_demo_cam.far = 900
			add_child(_demo_cam)
			_demo_cam.current = true
		player.global_position = shots[i][2]
		_demo_cam.global_position = shots[i][0]
		_demo_cam.look_at(shots[i][1])
		return
	if "--demo=props" in Game.args():   # W-grownup look check: ramp, chai stall, city aerial, street level (1 s each)
		var st := _stall_seen if _stall_seen != Vector3.INF else Vector3.ZERO
		var views := [[Vector3(178, 3, -12), Vector3(160, 1, -20)], [st + Vector3(4, 2.5, 7), st + Vector3(0, 1.5, 0)],
			[Vector3(10, 30, 110), Vector3(60, 5, -40)], [Vector3(20, 2, 30), Vector3(20, 8, -60)],
			[Vector3(2160, 4, 1490), Vector3(2200, 1, 1500)], [Vector3(2060, 25, 1420), Vector3(2100, 0, 1500)],   # Shapua haat, houses
			[Vector3(3.5, 1.8, 7.5), Vector3(0, 0.2, 3.0)],   # palace flower beds round the fountain
			[Vector3(1985, 2.2, 1560), Vector3(2060, 2.0, 1560)], [Vector3(2250, 6, 1480), Vector3(2160, 1, 1500)]]   # Shapua lane street, haat road
		var vi := int(_demo_t / 1.5)
		if vi >= views.size():
			get_tree().quit()
			return
		if _demo_cam == null:
			_demo_cam = Camera3D.new()
			_demo_cam.fov = 65
			_demo_cam.far = 900
			add_child(_demo_cam)
			_demo_cam.current = true
		_demo_cam.global_position = views[vi][0]
		_demo_cam.look_at(views[vi][1])
		return
	if "--demo=story" in Game.args():
		_demo_story()
		return
	if "--demo=stores" in Game.args() or "--demo=outfits" in Game.args() or "--demo=look" in Game.args():   # G1 self-check: driven by stores.gd (keeps running while its panel pauses)
		return
	if "--demo=perftop" in Game.args():   # biggest triangle sources in view (mesh resource → tris × copies)
		if _demo_step == 0 and _demo_t > 0.3:
			player.global_position = Vector3(120, 1, 60)
			player.reset_physics_interpolation()
		if _demo_step == 0 and _demo_t > 1.5:
			_demo_step = 1
			var cam := get_viewport().get_camera_3d()
			var objs := {}
			for gi in find_children("*", "GeometryInstance3D", true, false):
				if not gi.is_visible_in_tree():
					continue
				var vr: float = gi.visibility_range_end
				var d: float = cam.global_position.distance_to(gi.global_position)
				if (vr > 0.0 and d > vr) or not cam.is_position_in_frustum(gi.global_position):
					continue
				var top: Node = gi
				while top.get_parent() != self and top.get_parent() != null:
					top = top.get_parent()
				var k: String = gi.get_class() + " under " + (top.name.rstrip("0123456789@") if top != gi else "(root)")
				objs[k] = objs.get(k, 0) + 1
			var ks := objs.keys()
			ks.sort_custom(func(a, b): return objs[a] > objs[b])
			for k in ks.slice(0, 12):
				print("[objs] %4d  %s" % [objs[k], k])
			var tally := {}
			var tri_cache := {}
			for gi in find_children("*", "GeometryInstance3D", true, false):
				if not gi.is_visible_in_tree():
					continue
				var mesh: Mesh = null
				var copies := 1
				if gi is MeshInstance3D:
					mesh = gi.mesh
				elif gi is MultiMeshInstance3D and gi.multimesh:
					mesh = gi.multimesh.mesh
					copies = gi.multimesh.instance_count
				if mesh == null:
					continue
				var vr: float = gi.visibility_range_end
				if vr > 0.0 and cam.global_position.distance_to(gi.global_position) > vr + 80.0:
					continue
				if not tri_cache.has(mesh):
					var t := 0
					for si in mesh.get_surface_count():
						var arr := mesh.surface_get_arrays(si)
						t += (arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] != null else arr[Mesh.ARRAY_VERTEX].size()) / 3
					tri_cache[mesh] = t
				var key: String = mesh.resource_path.get_file() if mesh.resource_path != "" else (mesh.get_class() + ":" + str(gi.get_parent().name).left(20))
				tally[key] = tally.get(key, 0) + tri_cache[mesh] * copies
			var l := tally.keys()
			l.sort_custom(func(a, b): return tally[a] > tally[b])
			for k in l.slice(0, 15):
				print("[top] %8d  %s" % [tally[k], k])
		return
	if "--demo=perfcls" in Game.args():   # hide one class of direct children at a time
		var cls := ["-", "shadows", "MeshInstance3D", "StaticBody3D", "MultiMeshInstance3D", "Node3D", "Label3D"]
		var i := int(_demo_t / 1.5)
		if i < cls.size() and fmod(_demo_t, 1.5) > 1.3 and fmod(_demo_t, 1.5) - delta <= 1.3:
			var n := 0
			if i > 0:
				for c in get_children():
					if c.get_class() == cls[i] and c != palace.root and c != street and c is Node3D:
						c.visible = false
						n += 1
			if cls[i] == "shadows":
				_sun.shadow_enabled = false
			await get_tree().process_frame
			await get_tree().process_frame
			print("[cls] hid=%s (%d) draws=%d prims=%d" % [cls[i], n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		return
	if "--demo=perfsplit" in Game.args():   # which part costs what (spawn spot)
		var parts := {"palace": palace.root, "street": street}
		var steps := ["all"] + parts.keys() + ["traffic", "shadows"]
		var i := int(_demo_t / 1.5)
		if i < steps.size() and fmod(_demo_t, 1.5) > 1.3 and fmod(_demo_t, 1.5) - delta <= 1.3:
			print("[split] hidden=%s draws=%d prims=%d" % [steps[i] if i > 0 else "-", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
			if i + 1 < steps.size():
				var nx: String = steps[i + 1]
				if parts.has(nx):
					parts[nx].visible = false
				elif nx == "traffic":
					for c in get_children():
						if c is CharacterBody3D and c.get("ai"):
							c.visible = false
				elif nx == "shadows":
					_sun.shadow_enabled = false
		return
	if "--demo=heli" in Game.args():   # roof → take off → climb → fly → turn → descend → land
		var h = cars.filter(func(c): return c.kind == "heli")[0]   # (boats were added after it)
		if not driving:
			player.global_position = h.global_position + Vector3(0, 0.5, 4)
			car = h
			_enter_car()
		controls.held.erase("nitro")
		controls.held.erase("drift")
		controls.move = Vector2.ZERO
		if _demo_t > 2.0 and _demo_t < 7.0:
			controls.held["nitro"] = 0
		elif _demo_t >= 7.0 and _demo_t < 16.0:
			controls.move = Vector2(0.5 if _demo_t > 12.0 else 0.0, -1)
		elif _demo_t >= 16.0 and h.global_position.y > 0.5:
			controls.held["drift"] = 0
		if fmod(_demo_t, 1.0) < delta:
			print("[heli] t=%.0f pos=(%.0f, %.1f, %.0f) speed=%.0f rpm=%.2f floor=%s" % [_demo_t, h.global_position.x, h.global_position.y, h.global_position.z, h.speed, h.rpm, h.is_on_floor()])
		if _demo_t > 30.0 and h.is_on_floor():
			_exit_car()
			print("[heli] landed, exit ok driving=%s" % driving)
		return
	if "--demo=bridge" in Game.args():   # drive over the north / west / south bridges, log progress
		var runs := [[Vector3(20, 0.6, -400), 0.0], [Vector3(-400, 0.6, 20), PI / 2], [Vector3(-200, 0.6, 400), PI]]
		var i := int(_demo_t / 20.0)
		if i < runs.size():
			if int(_demo_t * 10) % 200 == 5:
				car = cars[1]
				car.global_position = runs[i][0]
				car.rotation = Vector3(0, runs[i][1], 0)
				car.speed = 0.0
				car.reset_physics_interpolation()
				player.global_position = car.global_position + Vector3(0, 0.5, 2.5)
				if not driving:
					_enter_car()
			controls.move = Vector2(0, -1)
			if fmod(_demo_t, 1.0) < delta:
				print("[bridge] run=%d t=%.0f pos=(%.0f, %.1f, %.0f) speed=%.0f floor=%s" % [i, _demo_t, car.global_position.x, car.global_position.y, car.global_position.z, car.speed, car.is_on_floor()])
		return
	if "--demo=sena" in Game.args():   # SHER PHONE test: call the crew into a gang fight, blow a car up, MISTRI fixes it
		var g: Dictionary = street.gangs[0]
		if _demo_step == 0 and _demo_t > 0.5:
			_demo_step = 1
			player.global_position = g["home"] + Vector3(9, 1, 4)
			player.reset_physics_interpolation()
			controls.phone_open = true
		elif _demo_step == 1 and _demo_t > 2.0:
			_demo_step = 2
			_on_button("call_sena")
		elif _demo_step == 2 and sena.sena_t > 0.0:
			_demo_step = 3
			print("[sena] arrived t=%.1f troops=%d" % [_demo_t, sena.troops.size()])
			street._damage(g, g["members"][1], 0.1, Vector3.ZERO, false)   # pick the fight (no police: watch the crew)
		elif _demo_step == 3:
			if fmod(_demo_t, 2.0) < delta:
				var down := 0
				for m in g["members"]:
					down += int(m["state"] == "down")
				print("[sena] t=%.1f down=%d/%d hostile=%s sheru_hp=%.2f" % [_demo_t, down, g["members"].size(), g["hostile"], player.health])
			if not g["hostile"] or _demo_t > 30.0:
				_demo_step = 4
				_demo_t2 = _demo_t
				var c = cars[0]
				var cf: Vector3 = sena._fwd()
				c.global_position = player.global_position + cf * 10.0 + Vector3.UP * 0.5
				c.rotation.y = atan2(cf.z, -cf.x)   # side-on to the camera
				c.reset_physics_interpolation()
				c.damage(0.6)
				print("[car] %s hp=%.2f" % [c.kind, c.hp])
		elif _demo_step == 4 and _demo_t > _demo_t2 + 2.5:
			_demo_step = 5
			cars[0].damage(1.0)
			print("[car] boom: wrecked=%s hp=%.2f" % [cars[0].wrecked, cars[0].hp])
		elif _demo_step == 5 and _demo_t > _demo_t2 + 6.0:
			_demo_step = 6
			controls.phone_open = true
		elif _demo_step == 6 and _demo_t > _demo_t2 + 7.0:
			_demo_step = 7
			var before := money
			_on_button("call_mistri")
			print("[mistri] called, target=%s" % sena._mistri_target())
			_demo_last = str(before)
		elif _demo_step == 7 and sena.mistri.is_empty() and _demo_t > _demo_t2 + 9.0:
			_demo_step = 8
			print("[mistri] done: wrecked=%s hp=%.2f paid=%d" % [cars[0].wrecked, cars[0].hp, int(_demo_last) - money])
		return
	if "--demo=landwalk" in Game.args():   # W2 collision check: Sheru + a car dropped on hillsides must rest on the terrain
		var hp := Vector3(1080, 0, -1300)
		var cp := Vector3(1060, 0, -1340)
		if _demo_step == 0:
			_demo_step = 1
			player.global_position = Vector3(hp.x, terrain.h(hp.x, hp.z) + 4.0, hp.z)
			player.reset_physics_interpolation()
			car = cars[1]
			car.global_position = Vector3(cp.x, terrain.h(cp.x, cp.z) + 4.0, cp.z)
			car.reset_physics_interpolation()
		elif _demo_step == 1 and _demo_t > 3.0:
			_demo_step = 2
			print("[landwalk] sheru y=%.2f ground=%.2f | car y=%.2f ground=%.2f" % [player.global_position.y, terrain.h(player.global_position.x, player.global_position.z),
				car.global_position.y, terrain.h(car.global_position.x, car.global_position.z)])
		return
	if "--demo=land" in Game.args():   # W2 terrain tour: NW hills, Sher Nadi spring, river valley, the north link road, NE hills, SW
		var shots := [[Vector3(-1250, 25, -1250), Vector3(-2000, 0, -2000)], [Vector3(990, 30, -870), Vector3(930, 0, -1070)],
			[Vector3(1000, 22, -1250), Vector3(900, 0, -1700)], [Vector3(60, 10, -700), Vector3(20, 0, -1100)],
			[Vector3(3400, 25, -1700), Vector3(4500, 0, -2200)], [Vector3(-1250, 25, 1250), Vector3(-2000, 0, 2000)]]
		var i := mini(int(_demo_t), shots.size() - 1)
		controls.visible = false
		player.global_position = Vector3(shots[i][0].x, terrain.h(shots[i][0].x, shots[i][0].z) + 1.0, shots[i][0].z)   # fog follows Sheru
		if _demo_cam == null:
			_demo_cam = Camera3D.new()
			_demo_cam.far = 4000.0
			_demo_cam.fov = 70
			add_child(_demo_cam)
			_demo_cam.current = true
		var cp: Vector3 = shots[i][0]
		var tp: Vector3 = shots[i][1]
		_demo_cam.global_position = cp + Vector3(0, terrain.h(cp.x, cp.z), 0)   # heights in the list are above the ground
		_demo_cam.look_at(tp + Vector3(0, terrain.h(tp.x, tp.z), 0))
		if fmod(_demo_t, 1.0) > 0.8 and fmod(_demo_t, 1.0) - delta <= 0.8:
			print("[land] shot %d draws=%d tris=%d" % [i, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		return
	if "--demo=regions" in Game.args():   # camera tour: Pine Hills, Sand Fort, Harbour City, a bridge, the world map
		var shots := [[Vector3(60, 45, -1500), Vector3(-160, 0, -1880)], [Vector3(-60, 14, -1750), Vector3(-160, 3, -1880)],
			[Vector3(-1620, 35, 90), Vector3(-1800, 10, 0)], [Vector3(-1690, 9, 30), Vector3(-1820, 12, 0)],
			[Vector3(120, 45, 2150), Vector3(-80, 10, 2400)], [Vector3(60, 12, -700), Vector3(20, 0, -1100)]]
		var i := int(_demo_t / 1.5)
		if i < shots.size():
			player.global_position = shots[i][0] + Vector3(0, -shots[i][0].y + 1.0, 0)   # fog follows Sheru
			if _demo_cam == null:
				_demo_cam = Camera3D.new()
				_demo_cam.far = 4000.0
				add_child(_demo_cam)
			_demo_cam.current = true
			_demo_cam.global_position = shots[i][0]
			_demo_cam.look_at(shots[i][1])
		elif not controls.big_map:
			_demo_cam.current = false
			rig.cam.current = true
			controls.big_map = true
		return
	if "--demo=mahal" in Game.args():   # W1 stills, 1 s each, HUD hidden: street wide, gate, aerial, side, sunset, night
		var wide := [Vector3(0, 9, 27), Vector3(0, 13, -35)]
		var shots := [wide, [Vector3(-10, 3, 24), Vector3(0, 10, -30)],
			[Vector3(45, 55, 30), Vector3(0, 5, -20)], [Vector3(16, 4, 9), Vector3(-2, 6, -16)], wide, wide]
		var i := mini(int(_demo_t), shots.size() - 1)
		controls.visible = false
		if _demo_cam == null:
			_demo_cam = Camera3D.new()
			_demo_cam.fov = 72
			_demo_cam.far = 2000
			add_child(_demo_cam)
			_demo_cam.current = true
		if i == 4 and _demo_step < 4:
			_set_sunset()
			_demo_step = 4
		elif i == 5 and _demo_step < 5:
			_set_night(true)
			_demo_step = 5
		_demo_cam.global_position = shots[i][0]
		_demo_cam.look_at(shots[i][1])
		if fmod(_demo_t, 1.0) > 0.8 and fmod(_demo_t, 1.0) - delta <= 0.8:   # perf log: compare with --nokit-free baseline in docs/WORLD_REVAMP.md §3 D8
			print("[mahal] shot %d draws=%d tris=%d" % [i, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		return
	if "--demo=hero" in Game.args():   # clean HUD-free shot of Singh Mansion for store art
		controls.visible = false
		if _demo_cam == null:
			_demo_cam = Camera3D.new()
			_demo_cam.fov = 55
			add_child(_demo_cam)
			_demo_cam.current = true
			player.global_position = Vector3(-3, 0.6, 2)
			player.model.rotation.y = PI
			player.reset_physics_interpolation()
		_demo_cam.global_position = Vector3(-7, 4.0, 11)
		_demo_cam.look_at(Vector3(1, 6.0, -18))
		return
	if "--demo=campaign" in Game.args():   # storyline: marker → mission → … through Zara's beach date
		if _demo_step == 0 and _demo_t > 0.5:
			Game.roam_done = ["wapsi", "vikrant", "rana", "raat", "faisla"]
			Game.story_progress = {} if not "--late" in Game.args() else {"builtin_sample": 2, "builtin_zara": 2, "builtin_ameeri": 3, "builtin_raat_ka_raja": 2}
			Game.zara = {"met": "--late" in Game.args(), "dil": 0, "dates": 0, "last": Time.get_unix_time_from_system()}
			_demo_step = 1
		elif _demo_step == 1:
			if not story.running() and not story.next.is_empty() and story.marker and story.marker.visible:
				print("[camp] t=%.0f marker: %s / %s at %s  progress=%s" % [_demo_t, story.next["chapter"], story.next["title"], story.next["pos"], Game.story_progress])
				var who: Node3D = car if driving else player
				if not story._armed:   # step away first, like a player would
					who.global_position = story.marker.global_position + Vector3(20, 0.6, 0)
				else:
					who.global_position = story.marker.global_position + Vector3(0, 0.6, 0)
				who.reset_physics_interpolation()
			elif story.running():
				var st: Dictionary = story.pack["missions"][story.mission]["steps"][story.step]
				match st.get("do"):
					"goto":
						var p: Vector3 = story.place(st)
						var who2: Node3D = car if driving else player
						who2.global_position = p + Vector3(0, 0.6, 0)
						who2.reset_physics_interpolation()
					"drive":
						car = cars[1]
						car.global_position = player.global_position + Vector3(3, 0.5, 0)
						car.reset_physics_interpolation()
						_enter_car()
					"brawl":
						if driving:
							_exit_car()
						for th in story._thugs:
							th["hp"] = 0
					"fight":
						if driving:
							_exit_car()
						var g: Dictionary = street.gangs[story.gang_index(st["gang"])]
						for m in g["members"]:
							if m["state"] != "down":
								street._damage(g, m, 9.0, Vector3.ZERO)
				if fmod(_demo_t, 2.0) < delta:
					print("[camp] t=%.0f %s m%d s%d %s  zara: met=%s follow=%s dil=%d" % [_demo_t, story.pack_id, story.mission, story.step, st.get("do"), Game.zara["met"], zara.following, Game.zara["dil"]])
				if story.pack_id == "builtin_zara" and story.mission == 1 and st.get("do") == "say" and str(st.get("voice", "")) == "zb_sunset" and _demo_t2 == 0.0:
					_demo_t2 = _demo_t
			if story.pack_id == "builtin_ameeri" and not "--late" in Game.args():
				print("[camp] reached chapter 3: %s" % Game.story_progress)
				_demo_step = 2
			if Game.story_progress.get("builtin_harbour", 0) >= 2:
				print("[camp] ALL CHAPTERS DONE: %s money=%d" % [Game.story_progress, money])
				_demo_step = 2
		return
	if "--demo=isle2" in Game.args():   # camera shots: bridge, resort + circuit, jet, map
		var shots := [[Vector3(560, 25, 70), Vector3(700, 15, 0)], [Vector3(980, 45, 120), Vector3(1100, 20, -60)], [Vector3(1260, 9, 150), Vector3(1300, 3, 120)], [Vector3(1100, 500, 500), Vector3(1000, 0, 0)]]
		var i := int(_demo_t / 1.5)
		if i < shots.size():
			if _demo_cam == null:
				_demo_cam = Camera3D.new()
				_demo_cam.far = 3000.0
				add_child(_demo_cam)
			_demo_cam.current = true
			_demo_cam.global_position = shots[i][0]
			_demo_cam.look_at(shots[i][1])
		elif not controls.big_map:
			_demo_cam.current = false
			rig.cam.current = true
			controls.big_map = true
		return
	if "--demo=life" in Game.args():   # ZINDAGI tabs → taxi job → goonda → buy business → Sone Ka Tapu shots
		if _demo_step == 0 and _demo_t > 0.5:
			money = 60000000
			Game.business = []
			_on_button("life")
			get_tree().paused = false
			_demo_step = 1
		elif _demo_step == 1 and _demo_t > 2.0:
			life_ui.tab = 1
			_demo_step = 2
		elif _demo_step == 2 and _demo_t > 3.5:
			life_ui.tab = 2
			_demo_step = 3
		elif _demo_step == 3 and _demo_t > 5.0:
			life_ui.close()
			car = cars[1]
			player.global_position = car.global_position + Vector3(0, 0.5, 2.5)
			_enter_car()
			jobs.start("sawaari")
			_demo_step = 4
		elif _demo_step == 4:   # teleport to each leg target, stop there
			var tgt: Vector3 = jobs.pts[mini(jobs.idx, jobs.pts.size() - 1)]
			car.global_position = tgt + Vector3(0, 0.6, 0)
			car.speed = 0.0
			car.reset_physics_interpolation()
			if not jobs.active():
				print("[life] sawaari paid, money=%d" % money)
				_exit_car()
				jobs.start("goonda")
				_demo_step = 5
		elif _demo_step == 5:
			if jobs.npc:
				player.global_position = jobs.npc.global_position + Vector3(0, 0.5, 1.5)
				player.reset_physics_interpolation()
				if fmod(_demo_t, 0.4) < delta:
					jobs._on_punch(jobs.npc.global_position + Vector3.UP, Vector3.ZERO)
			if not jobs.active():
				print("[life] goonda paid, money=%d" % money)
				print("[life] buy chai: %s, wash: %s, income/min=%d networth=%d rank=%d" % [life.buy_business("chai"), life.buy_business("wash"), life.income_per_min(), life.net_worth(), life.rank()])
				_demo_step = 6
				_demo_t2 = _demo_t
		elif _demo_step == 6:
			var shots := [[Vector3(600, 30, 60), Vector3(700, 10, 0)], [Vector3(1060, 20, 40), Vector3(1100, 30, -60)], [Vector3(1280, 8, 140), Vector3(1300, 3, 120)]]
			var i := int((_demo_t - _demo_t2) / 1.5)
			if i < shots.size():
				if _demo_cam == null:
					_demo_cam = Camera3D.new()
					_demo_cam.far = 3000.0
					add_child(_demo_cam)
					_demo_cam.current = true
				_demo_cam.global_position = shots[i][0]
				_demo_cam.look_at(shots[i][1])
		return
	if "--demo=ui" in Game.args():   # HUD overhaul snapshots: foot pills, showroom pills, drift speedo, pause
		if _demo_step == 0 and _demo_t > 0.5:
			player.global_position = VIKRANT_POS + Vector3(2.5, 0.5, 2.0)
			player.reset_physics_interpolation()
			_demo_step = 1
		elif _demo_step == 1 and _demo_t > 3.0:
			_ensure_showroom()   # built lazily near the dealer; the demo needs its cars now
			var sx = cars.filter(func(x): return x.kind == "vajra")[0]
			player.global_position = sx.global_position + Vector3(2.8, 0.5, 1.5)
			player.reset_physics_interpolation()
			_demo_step = 2
		elif _demo_step == 2 and _demo_t > 5.5:
			car = cars[1]
			car.global_position = Vector3(-280, 0.6, _road_coord(3) - 2.6)
			car.rotation = Vector3(0, -PI / 2, 0)
			car.reset_physics_interpolation()
			player.global_position = car.global_position + Vector3(0, 0.5, 2.5)
			_enter_car()
			_demo_step = 3
		elif _demo_step == 3:
			controls.held.clear()
			controls.move = Vector2(0, -1)
			if _demo_t > 7.0:
				controls.held["drift"] = 0
				controls.move = Vector2(0.9, -1)
			if _demo_t > 9.5:
				_demo_step = 4
				_on_button("pause")
		return
	if "--demo=garage" in Game.args():   # open MERI GAADIYAN: showroom tab → owned car + paint → hidden silhouette
		if _demo_step == 0 and _demo_t > 0.5:
			Game.garage = ["sherx"]
			Game.paint["sherx"] = 5
			_on_button("garage")
			garage.tab = 2
			garage._refresh()
			garage._select("vajra")
			get_tree().paused = false   # demo only: keep this script running
			_demo_step = 1
		elif _demo_step == 1 and _demo_t > 2.5:
			garage.tab = 1
			garage._refresh()
			garage._select("sherx")
			_demo_step = 2
		elif _demo_step == 2 and _demo_t > 4.5:
			garage.tab = 3
			garage._refresh()
			garage._select("bhoot")
			_demo_step = 3
		return
	if "--demo=exitshow" in Game.args():   # buy the back-row car and drive straight out of Dubey Cars
		_ensure_showroom()
		var sx = cars.filter(func(x): return x.kind == "sherx")[0]
		if _demo_step == 0 and _demo_t > 1.0:
			Game.garage = []
			player.global_position = sx.global_position + Vector3(2.8, 0.5, 1.5)
			player.reset_physics_interpolation()
			_demo_step = 1
		elif _demo_step == 1 and _demo_t > 3.0:
			_on_button("buy")
			_enter_car()
			_demo_step = 2
		elif _demo_step == 2:
			controls.move = Vector2(0, -1)
			if fmod(_demo_t, 0.5) < delta:
				var c0 := StreetScript.DEALER_POS
				print("[exit] t=%.1f car=%s pos_rel=(%.1f, %.1f, %.1f) speed=%.1f" % [_demo_t, car.kind, car.global_position.x - c0.x, car.global_position.y, car.global_position.z - c0.z, car.speed])
		return
	if "--demo=coast" in Game.args():   # beach + gardens tour, then drive into the sea
		if "--seacheck" in Game.args():
			if _demo_cam == null:
				_demo_cam = Camera3D.new()
				add_child(_demo_cam)
				_demo_cam.current = true
			_demo_cam.global_position = Vector3(0, 30, 360)
			_demo_cam.look_at(Vector3(0, 0, 470))
			return
		if "--island" in Game.args():
			var ish := [[Vector3(0, 520, 900), Vector3(0, 0, 60)], [Vector3(-200, 6, 380), Vector3(-120, 2, 395)],
				[Vector3(470, 20, -430), Vector3(535, 15, -535)], [Vector3(0, 9, 455), Vector3(0, 2, 530)],
				[Vector3(-100, 5, -470), Vector3(-60, 0, -560)]]
			var ii := int(_demo_t / 1.2)
			if ii < ish.size():
				if _demo_cam == null:
					_demo_cam = Camera3D.new()
					_demo_cam.far = 3000.0
					add_child(_demo_cam)
					_demo_cam.current = true
				_demo_cam.global_position = ish[ii][0]
				_demo_cam.look_at(ish[ii][1])
				coast.tick(delta, ish[ii][0])
			elif _demo_cam:
				_demo_cam.queue_free()
				_demo_cam = null
				rig.cam.current = true
				controls.big_map = true
			return
		var shots := [[Vector3(0, 4, 296), Vector3(0, 4, 360)], [Vector3(-40, 6, 330), Vector3(-60, 2, 352)],
			[Vector3(100, 8, 385), Vector3(130, 0, 470)], [Vector3(-10, 3, 405), Vector3(40, -1, 520)],
			[Vector3(0, 9, 100), Vector3(0, 0, 122)], [Vector3(55, 8, 100), Vector3(40, 0, 118)]]
		var i := int(_demo_t / 1.2)
		if i < shots.size():
			if _demo_cam == null:
				_demo_cam = Camera3D.new()
				add_child(_demo_cam)
				_demo_cam.current = true
			_demo_cam.global_position = shots[i][0]
			_demo_cam.look_at(shots[i][1])
			coast.tick(delta, shots[i][0])
		elif _demo_step == 0:
			_demo_cam.queue_free()
			_demo_cam = null
			rig.cam.current = true
			controls.big_map = true
			_demo_step = 1
		elif _demo_step == 1 and _demo_t > i * 0 + 8.5:
			controls.big_map = false
			car = cars[1]
			car.global_position = Vector3(40, 0.6, 400)
			car.rotation = Vector3(0, PI, 0)
			car.reset_physics_interpolation()
			player.global_position = car.global_position + Vector3(0, 0.5, 2.5)
			_enter_car()
			_demo_step = 2
		elif _demo_step == 2:
			controls.move = Vector2(0, -1)
			if fmod(_demo_t, 0.5) < delta:
				print("[coast] t=%.1f car z=%.0f y=%.1f" % [_demo_t, car.global_position.z, car.global_position.y])
			if _demo_t > 13.0:
				_demo_step = 3
				controls.move = Vector2.ZERO
		return
	if "--demo=turf" in Game.args():   # turf war → win → counter-attack defended → hidden car → test-drive exit
		var g: Dictionary = street.gangs[1]
		if _demo_step == 0 and _demo_t > 0.5:
			Game.turfs = {}
			Game.garage = []
			player.global_position = g["home"] + Vector3(0, 0.6, 6)
			player.reset_physics_interpolation()
			_demo_step = 1
		elif _demo_step == 1 and _demo_t > 1.5:
			print("[turf] button=%s" % turf.hud_button())
			_on_button("turf_war")
			_demo_step = 2
		elif _demo_step == 2:
			if fmod(_demo_t, 0.6) < delta:   # Sheru fights: knock out whoever is close
				for m in g["members"]:
					if m["state"] != "down" and m["node"].position.distance_to(player.global_position) < 6.0:
						street._damage(g, m, 1.0, Vector3.ZERO)
			if turf.war == null and turf.owned(1):
				print("[turf] WON t=%.1f money=%d owned=%d heat=%.1f" % [_demo_t, money, turf.owned_count(), street.heat])
				_demo_step = 3
				turf._attack_t = 0.05
		elif _demo_step == 3 and not turf.defend.is_empty():
			print("[turf] attack on %s, %ds" % [turf.defend["g"]["def"]["name"], int(turf.defend["t"])])
			player.global_position = turf.defend["g"]["home"] + Vector3(0, 0.6, 6)
			player.reset_physics_interpolation()
			_demo_step = 4
		elif _demo_step == 4:
			var dg: Dictionary = turf.defend.get("g", {})
			if dg.is_empty():
				print("[turf] DEFENDED owned=%d" % turf.owned_count())
				_demo_step = 5
			elif fmod(_demo_t, 0.6) < delta:
				for m in dg["members"]:
					if m["state"] != "down" and m["node"].position.distance_to(player.global_position) < 8.0:
						street._damage(dg, m, 1.0, Vector3.ZERO)
		elif _demo_step == 5:
			var h: Dictionary = hidden_spots[0]
			player.global_position = h["pos"] + Vector3(3, 0.6, 0)
			player.reset_physics_interpolation()
			_demo_step = 6
		elif _demo_step == 6 and controls.reveal_on:
			_on_button("reveal")
			print("[turf] hidden revealed garage=%s" % [Game.garage])
			_demo_step = 7
		elif _demo_step == 7:
			_ensure_showroom()
			var td = cars.filter(func(x): return x.kind == "vajra")[0]
			player.global_position = td.global_position + Vector3(3, 0.6, 2)
			player.reset_physics_interpolation()
			_on_button("testdrive")
			_enter_car()
			car.global_position += Vector3(0, 0, 30)
			car.reset_physics_interpolation()
			_demo_step = 8
			_demo_t2 = _demo_t
		elif _demo_step == 8 and _demo_t - _demo_t2 > 1.0:
			var tc = car
			_exit_car()
			print("[turf] test exit: car home=%s forsale_has=%s player_far_from_showroom=%s" % [tc.global_position.distance_to(tc.home.origin) < 0.5, tc in forsale, player.global_position.distance_to(tc.home.origin) > 10.0])
			_demo_step = 9
		return
	if "--demo=staff" in Game.args():   # Singh Niwas: talk to every staff member, then interior stills
		var staff := villages.npcs.filter(func(n): return absf(n["pos"].x) < 100.0 and n["pos"].z > -100.0 and n["pos"].z < 60.0)
		var stills := [[Vector3(0, 3, -20), Vector3(0, 2, -48)], [Vector3(-3, 4, -35), Vector3(-12, 4.5, -35)],
			[Vector3(-14, 3, -20), Vector3(-36, 1.5, -27)], [Vector3(-14, 3, -38), Vector3(-36, 1, -33)],
			[Vector3(-14, PalaceScript.F1 + 3, -30), Vector3(-36, PalaceScript.F1 + 1, -36)], [Vector3(14, PalaceScript.F1 + 3, -20), Vector3(36, PalaceScript.F1 + 1, -26)],
			[Vector3(14, 3, -20), Vector3(36, 1, -26)]]
		if _demo_cam == null:
			_demo_cam = Camera3D.new()
			_demo_cam.fov = 70
			add_child(_demo_cam)
		_demo_cam.current = true
		palace.lights.visible = true
		var si := int(_demo_t / 3.0)
		if si < staff.size():
			var n: Dictionary = staff[si]
			var yaw: float = n["yaw"]
			var front := Vector3(-sin(yaw), 0, -cos(yaw))
			var at: Vector3 = villages._npc_pos(n)
			var side := Vector3(front.z, 0, -front.x)
			player.global_position = at + front * 2.0 + side * 1.6 + Vector3(0, 1, 0)
			player.reset_physics_interpolation()
			_demo_cam.global_position = at + front * 4.2 - side * 1.6 + Vector3(0, 1.8, 0)
			_demo_cam.look_at(at + Vector3(0, 1.5, 0))
			if _demo_last != n["name"] and fmod(_demo_t, 3.0) > 1.2:
				_demo_last = n["name"]
				var m0 := int(money)
				var hp0: float = player.health
				player.health = 0.3
				_talk(_near_npc())
				print("[staff] %s near=%s spawned=%s money %+d health %.1f→%.1f" % [n["name"], _near_npc(), n["node"] != null, int(money) - m0, 0.3, player.health])
				player.health = hp0
			return
		var k := si - staff.size()
		if k < stills.size():
			player.global_position = Vector3(0, 1, 6)
			_demo_cam.global_position = stills[k][0]
			_demo_cam.look_at(stills[k][1])
			return
		get_tree().quit()
		return
	if "--demo=villages" in Game.args():   # continent + SHAPUA / BHALU GAON stills, then talk + a village job + a dangal
		var sc := CoastScript.SHAPUA
		var bc := CoastScript.BHALU
		var mela := bc + Vector3(230, 0, -230)
		var vs := [[Vector3(1650, 2600, 3600), Vector3(1650, 0, -200)], [Vector3(0, 5, 290), Vector3(0, 0, -200)],
			[Vector3(500, 6, 395), Vector3(-300, 0, 395)], [sc + Vector3(0, 9, -880), sc + Vector3(0, 4, -826)],
			[sc + Vector3(-30, 16, 95), sc + Vector3(0, 2, 20)], [sc + Vector3(60, 7, 32), sc + Vector3(150, 1, 0)],
			[sc + Vector3(-520, 260, 520), sc], [bc + Vector3(-48, 12, 22), bc + Vector3(0, 10, 0)],
			[mela + Vector3(-60, 22, 55), mela + Vector3(0, 15, 0)], [bc + Vector3(-950, 320, 950), bc],
			[Vector3(130, 22, 480), Vector3(130, 0, 900)], [Vector3(2100, 10, 230), Vector3(2600, 0, 220)],
			[Vector3(-100, 2.2, 140), Vector3(-100, 0, -300)], [CoastScript.NAGAR + Vector3(-860, 3, 300), CoastScript.NAGAR + Vector3(0, 0, 300)],
			[sc + Vector3(-860, 2.5, 6), sc + Vector3(0, 0, 0)], [Vector3(-560, 3, 26), Vector3(-1500, 0, 26)]]
		var vi := int(_demo_t / 1.5)
		if vi < vs.size():
			if _demo_cam == null:
				_demo_cam = Camera3D.new()
				_demo_cam.far = 9000
				_demo_cam.near = 0.25
				add_child(_demo_cam)
			_demo_cam.current = true
			controls.visible = false
			_demo_cam.global_position = vs[vi][0]
			_demo_cam.look_at(vs[vi][1])
			_env.fog_density = 0.0012   # the fog follows Sheru (still in the city): use the regions' value for these shots
			return
		if _demo_step == 0:
			_demo_cam.current = false
			rig.cam.current = true
			controls.visible = true
			player.global_position = sc + Vector3(34, 1, 52.5)
			player.reset_physics_interpolation()
			_demo_step = 1
			_demo_t2 = _demo_t
		elif _demo_step == 1 and _demo_t - _demo_t2 > 4.0:
			print("[village] active=%d near=%s area=%s" % [villages._active, villages.near_npc(player.global_position), _area_at(player.global_position)])
			var cash0: int = int(money)
			_talk(_near_npc())
			print("[village] quest=%s title=%s cash=%d" % [not villages.quest.is_empty(), villages.quest.get("title", "-"), cash0])
			_demo_step = 2
			_demo_t2 = _demo_t
		elif _demo_step == 2 and _demo_t - _demo_t2 > 1.0:
			var q: Dictionary = villages.quest
			if q.is_empty():
				_demo_step = 4
			else:
				player.global_position = q["pts"][q["idx"]] + Vector3(0, 1, 0)
				player.reset_physics_interpolation()
				print("[village] step %d/%d at %s" % [int(q["idx"]) + 1, q["pts"].size(), q["pts"][q["idx"]]])
				_demo_t2 = _demo_t
		elif _demo_step == 4:
			print("[village] job done, cash=%d" % int(money))
			player.global_position = sc + Vector3(160, 1, 118)   # Ballu's akhada
			player.reset_physics_interpolation()
			_demo_step = 5
			_demo_t2 = _demo_t
		elif _demo_step == 5 and _demo_t - _demo_t2 > 4.0:
			print("[village] at akhada near=%s area=%s" % [villages.near_npc(player.global_position), _area_at(player.global_position)])
			_talk(_near_npc())
			print("[village] dangal=%s thugs=%d" % [villages.quest.get("title", "-"), story._thugs.size()])
			_demo_step = 6
			_demo_t2 = _demo_t
		elif _demo_step == 6 and _demo_t - _demo_t2 > 6.0:
			for th in story._thugs:
				th["hp"] = 0
			_demo_step = 7
			_demo_t2 = _demo_t
		elif _demo_step == 7 and _demo_t - _demo_t2 > 1.0:
			print("[village] dangal over quest_active=%s cash=%d" % [not villages.quest.is_empty(), int(money)])
			player.global_position = CoastScript.BHALU + Vector3(-30, 1, 20)
			player.reset_physics_interpolation()
			_demo_step = 8
			_demo_t2 = _demo_t
		elif _demo_step == 8 and _demo_t - _demo_t2 > 5.0:
			print("[village] bhalu active=%d near=%s area=%s" % [villages._active, villages.near_npc(player.global_position), _area_at(player.global_position)])
			for p in [Vector3(800, 0, 400), Vector3(-900, 0, 600), Vector3(1000, 0, 0), Vector3(3100, 0, 0), Vector3(600, 0, 900)]:
				print("[village] area %s = %s land=%s" % [p, _area_at(p), coast.on_land(p)])
			_demo_step = 9
		return
	if "--demo=world2shots" in Game.args():   # stills: showroom outside / inside, Sher Nagar road + crossing, pier rides
		var dc2 := StreetScript.DEALER_POS
		var n := CoastScript.NAGAR
		var sh := [[dc2 + Vector3(-80, 9, -45), dc2 + Vector3(0, 5, 0)], [dc2 + Vector3(-24, 5, -46), dc2 + Vector3(4, 1, 8)],
			[Vector3(1262, 18, -690), Vector3(1250, 0, -1000)], [n + Vector3(-500, 22, -380), n + Vector3(-425, 0, -425)],
			[n + Vector3(-760, 40, 760), n + Vector3(-200, 0, 0)], [PIER_END + Vector3(30, 8, 25), PIER_END]]
		var si := int(_demo_t / 1.5)
		if si < sh.size():
			if _demo_cam == null:
				_demo_cam = Camera3D.new()
				_demo_cam.far = 1500
				add_child(_demo_cam)
				_demo_cam.current = true
				controls.visible = false
			_demo_cam.global_position = sh[si][0]
			_demo_cam.look_at(sh[si][1])
		return
	if "--demo=world2" in Game.args():   # mega showroom shots → JET SKI RACE → step off at pier → SHER NAGAR RALLY → SKY RACE → aerial
		var dc := StreetScript.DEALER_POS
		var cam_at := func(pos: Vector3, look: Vector3):
			if _demo_cam == null:
				_demo_cam = Camera3D.new()
				_demo_cam.far = 1500
				add_child(_demo_cam)
			_demo_cam.current = true
			_demo_cam.global_position = pos
			_demo_cam.look_at(look)
		var autodrive := func():   # steer at the current checkpoint, full throttle
			var tgt: Vector3 = jobs.pts[mini(jobs.idx, jobs.pts.size() - 1)]
			var fwd: Vector3 = -car.global_transform.basis.z
			var to: Vector3 = tgt - car.global_position
			var a := Vector2(fwd.x, fwd.z).angle_to(Vector2(to.x, to.z))
			controls.move = Vector2(clampf(a * 2.0, -1.0, 1.0), -1.0)
		var phase := ""
		if _demo_t < 2.0:
			cam_at.call(dc + Vector3(-75, 14, -30), dc + Vector3(0, 4, 0))
		elif _demo_t < 4.0:
			cam_at.call(dc + Vector3(-24, 5, -46), dc + Vector3(4, 1, 8))
		elif _demo_t < 30.0:
			phase = "jetski"
			if _demo_step == 0:
				_demo_cam.current = false
				rig.cam.current = true
				jobs.start("jetski")
				_demo_step = 1
			if jobs.job == "jetski":
				autodrive.call()
		elif _demo_t < 32.0:
			phase = "pier"
			if _demo_step == 1:
				jobs.cancel(false)
				controls.move = Vector2.ZERO
				car.global_position = PIER_END + Vector3(14, car.global_position.y, 6)
				car.reset_physics_interpolation()
				_exit_car()
				print("[world2] exit at pier: driving=%s player=%s" % [driving, player.global_position.snapped(Vector3.ONE * 0.1)])
				_demo_step = 2
		elif _demo_t < 62.0:
			phase = "rally"
			if _demo_step == 2:
				jobs.start("rally")
				_demo_step = 3
			if jobs.job == "rally":
				autodrive.call()
		elif _demo_t < 88.0:
			phase = "sky"
			if _demo_step == 3:
				jobs.start("sky")
				_demo_step = 4
			if jobs.job == "sky":
				autodrive.call()
				controls.move.y = -1.0
				if car.global_position.y < 45.0:
					controls.held["nitro"] = true
				else:
					controls.held.erase("nitro")
		elif _demo_t < 92.0:
			controls.held.erase("nitro")
			cam_at.call(CoastScript.NAGAR + Vector3(-700, 260, 900), CoastScript.NAGAR + Vector3(0, 0, 100))
		else:
			cam_at.call(Vector3(80, 25, 640), PIER_END + Vector3(0, 0, 0))
		if phase != "" and fmod(_demo_t, 1.0) < delta:
			print("[world2] %s t=%.0f ride=%s pos=(%.0f, %.1f, %.0f) speed=%.0f cp=%d/%d time=%.0f area=%s fps=%d" % [phase, _demo_t, car.kind if driving else "-",
				car.global_position.x, car.global_position.y, car.global_position.z, car.speed * 3.6, jobs.idx, jobs.pts.size(), jobs.t, controls.area_name, Engine.get_frames_per_second()])
		return
	if "--demo=doors" in Game.args():   # push a player-sized capsule through every mansion doorway, log blocked ones
		if _demo_step == 0 and _demo_t > 1.0:
			_demo_step = 1
			var cap := CapsuleShape3D.new()
			cap.radius = 0.45
			cap.height = 1.8
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = cap
			q.exclude = [player.get_rid()]
			var f1 := PalaceScript.F1 + 1.0
			var tests := [["front door", Vector3(0, 1, -12), Vector3(0, 1, -24)]]
			for sx in [-1.0, 1.0]:
				for z in [-23.5, -35.0, -46.5]:
					tests.append(["hall→wing %+d z%d" % [sx, z], Vector3(sx * 8, 1, z), Vector3(sx * 16, 1, z)])
				for z in [-29.0, -41.0]:
					tests.append(["wing %+d room door z%d" % [sx, z], Vector3(sx * 26, 1, z + 4), Vector3(sx * 26, 1, z - 4)])
			tests.append(["F1 bed→bath", Vector3(-26, f1, -37), Vector3(-26, f1, -45)])
			tests.append(["F1 office→khazana", Vector3(26, f1, -25), Vector3(26, f1, -33)])
			var space := get_world_3d().direct_space_state
			for t in tests:
				q.transform = Transform3D(Basis.IDENTITY, t[1] + Vector3(0, 0.95, 0))
				q.motion = t[2] - t[1]
				var r: PackedFloat32Array = space.cast_motion(q)
				var hit := ""
				if r[0] < 0.999:
					q.transform.origin += q.motion * r[1]
					q.motion = Vector3.ZERO
					var info := space.get_rest_info(q)
					hit = " HIT at %s by %s" % [q.transform.origin.snapped(Vector3.ONE * 0.1), instance_from_id(info.get("collider_id", 0)) if info.has("collider_id") else "?"]
				print("[doors] %-26s free=%.2f%s" % [t[0], r[0], hit])
		var shots := [[Vector3(4, 3, -30), Vector3(-12, 1.8, -35)], [Vector3(-19, 2.5, -27), Vector3(-12, 1.8, -23.5)],
			[Vector3(-26, 3, -31.5), Vector3(-26, 1.8, -41)], [Vector3(-4, 3, -40), Vector3(12, 1.8, -35)]]
		var si := int((_demo_t - 1.5) / 1.0)
		if si >= 0 and si < shots.size():
			if _demo_cam == null:
				_demo_cam = Camera3D.new()
				_demo_cam.fov = 70
				add_child(_demo_cam)
				_demo_cam.current = true
				palace.lights.visible = true
			_demo_cam.global_position = shots[si][0]
			_demo_cam.look_at(shots[si][1])
		return
	if "--demo=showroomcars" in Game.args():   # 3/4 front still of each showroom car, 1 s each, HUD hidden
		_ensure_showroom()   # lazy showroom: without this no car exists and the camera stares at the void
		_ensure_wing("bhalu")
		var ks: Array = ["sherx", "vajra", "toofansv", "rajav12", "bijli", "hyper", "racer", "sonesher", "bhoot", "barfani"] + BHALU_ROOM.map(func(r): return r[0])
		var si := int(_demo_t)
		if si < ks.size():
			if _demo_cam == null:
				_demo_cam = Camera3D.new()
				add_child(_demo_cam)
				_demo_cam.current = true
				_demo_cam.fov = 45
				for c in get_tree().get_nodes_in_group("hud"): c.visible = false
				if has_node("HUD"): get_node("HUD").visible = false
			var pick = cars.filter(func(x): return x.kind == ks[si] and (x.global_position.distance_to(StreetScript.DEALER_POS) < 140 or x.global_position.distance_to(VillagesScript.DEALER["bhalu"]) < 60))
			if not pick.is_empty():
				var p: Vector3 = pick[0].global_position
				_demo_cam.global_position = p + Vector3(-7.5, 2.6, 5.0)
				_demo_cam.look_at(p + Vector3(0, 0.7, 0))
		return
	if "--demo=newcars" in Game.args():   # drive each TRELLIS car 8 s on the north bridge road (BHOOT: nitro hover-jump)
		_ensure_showroom()
		var order := ["hyper", "racer", "rajav12", "sonesher", "toofansv", "vajra"]
		for a in Game.args():   # --cars=aagbaaz,brute: drive these instead
			if a.begins_with("--cars="):
				order.assign(a.substr(7).split(","))
		var i := int(_demo_t / 8.0)
		if i < order.size():
			var pick = cars.filter(func(x): return x.kind == order[i])
			if pick.is_empty():   # hidden cars are only covers until found: spawn one for the test
				var cb := CharacterBody3D.new()
				cb.set_script(CarScript)
				cb.kind = order[i]
				cb.position = Vector3(20, 0.6, -360)
				add_child(cb)
				cb.controls = controls
				rig.exclude(cb)
				cars.append(cb)
				pick = [cb]
			if car != pick[0] or not driving:
				if driving:
					_exit_car()
				car = pick[0]
				car.global_position = Vector3(20, 0.6, -360)
				car.rotation = Vector3.ZERO
				if order[0] in BHALU_ROOM.map(func(x): return x[0]):   # G17 cars: the open east link road (z 0), heading east
					car.global_position = Vector3(420, 0.6, 0)
					car.rotation.y = -PI / 2
				car.speed = 0.0
				car.reset_physics_interpolation()
				player.global_position = car.global_position + Vector3(2.5, 0.5, 0)
				_enter_car()
			controls.move = Vector2(0, -1)
			if _demo_vh == null:   # G14 vehicle HUD rewrites controls.move from its buttons: hold GAS there
				_demo_vh = find_children("*", "", true, false).filter(func(n): return n.get_script() == VehicleHudScript)[0]
			_demo_vh._touch[99] = "gas"
			if order[i] == "bhoot" and fmod(_demo_t, 8.0) > 3.0:
				controls.held["nitro"] = 0
			else:
				controls.held.erase("nitro")
			if fmod(_demo_t, 1.0) < delta:
				print("[newcars] %s t=%.0f speed=%.0f y=%.1f floor=%s fps=%d cam=%.1f dist=%.1f tgt=%s" % [car.kind, _demo_t, car.speed * 3.6, car.global_position.y, car.is_on_floor(), Engine.get_frames_per_second(), get_viewport().get_camera_3d().global_position.distance_to(car.global_position), rig.dist, rig.target.name if rig.target else "-"])
		return
	if "--demo=rain" in Game.args():   # G20: city monsoon (0-8 s) → Shapua morning mist (8-15) → Sand Fort dust storm (15-23) → city street at night (23-30), quits
		if "--from-mist" in Game.args():   # skip the monsoon shot
			_demo_t = maxf(_demo_t, 8.0)
		var shot := 0 if _demo_t < 8.0 else (1 if _demo_t < 15.0 else (2 if _demo_t < 23.0 else 3))
		if shot != _demo_step - 1:
			_demo_step = shot + 1
			weather._forced = ["monsoon", "clear", "dust", "clear"][shot]
			weather.state = weather._forced
			weather.k = [1.0, 0.0, 0.6, 0.0][shot]
			weather.wet = [1.0, 0.0, 0.0, 0.0][shot]
			weather.dust = [0.0, 0.0, 1.0, 0.0][shot]
			weather._flash_t = 2.0
			game_minutes = [11.0, 6.5, 13.0, 22.0][shot] * 60.0
			if shot == 3:
				_set_night(true)
			var street_at: Vector3 = (_stall_seen if _stall_seen != Vector3.INF else Vector3(40, 0, -20)) + Vector3(3, 1, 5)
			if shot == 3 and not _lamp_spots.is_empty():   # under the streetlight nearest the stall
				var lamp := _lamp_spots[0]
				for sp in _lamp_spots:
					if sp.distance_squared_to(street_at) < lamp.distance_squared_to(street_at):
						lamp = sp
				street_at = Vector3(lamp.x, 1.0, lamp.z)
			var at: Vector3 = [street_at, VillagesScript.C_SHAPUA + Vector3(-10, 2, 30), CoastScript.FORT + Vector3(-60, 40, 0), street_at][shot]
			player.global_position = at
			player.reset_physics_interpolation()
			rig.yaw = [0.6, -1.2, 1.4, 0.6][shot]
		if fmod(_demo_t, 1.0) < delta:
			print("[rain] t=%.0f state=%s k=%.2f wet=%.2f dust=%.2f fog_mul=%.2f fog_end=%.0f sun=%.2f lamps=%d" % [_demo_t, weather.state, weather.k, weather.wet, weather.dust, weather.fog_mul, _env.fog_depth_end, _sun.light_energy, _lamp_lights.filter(func(l): return l.visible).size()])
		if _demo_t > 30.0:
			get_tree().quit()
		return
	if "--demo=probe" in Game.args():   # prints what occupies the ground around DUBEY CARS (free-spot hunt), quits
		if _demo_cam != null:
			if _demo_t > 4.0:
				get_tree().quit()
			return
		var hits := {}
		for gi in find_children("*", "GeometryInstance3D", true, false):
			var ab: AABB = (gi as GeometryInstance3D).global_transform * (gi as GeometryInstance3D).get_aabb()
			if ab.size.length() > 3000.0 or ab.end.y < 0.3:
				continue
			for gx in range(300, 600, 20):
				for gz in range(-260, 261, 20):
					if ab.intersects(AABB(Vector3(gx, 0, gz), Vector3(20, 6, 20))):
						hits[Vector2i(gx, gz)] = true
			if ab.intersects(AABB(Vector3(440, 0, 100), Vector3(20, 6, 20))) or ab.intersects(AABB(Vector3(520, 0, 100), Vector3(20, 6, 20))):
				print("[probe] at 440/520,100: %s %s %s" % [gi.get_parent().name, gi.name, ab])
		var rows := PackedStringArray()
		for gz in range(-260, 261, 20):
			var line := "%5d " % gz
			for gx in range(300, 600, 20):
				line += "#" if hits.has(Vector2i(gx, gz)) else "."
			rows.append(line)
		if _demo_cam == null:
			print("[probe] x 300..600 step 20 →\n" + "\n".join(rows))
			_demo_cam = Camera3D.new()
			_demo_cam.fov = 75
			add_child(_demo_cam)
			_demo_cam.current = true
			controls.visible = false
			_demo_cam.global_position = Vector3(450, 300, 40)
			_demo_cam.look_at(Vector3(450, 0, 39.9))
		if _demo_t > 4.0:
			get_tree().quit()
		return
	if "--demo=bhalu" in Game.args():   # G17: BHALU MOTORS wing shots (wide, then along each row), quits after
		var who := "naag" if "--wing=saanp" in Game.args() else "bhalu"
		_ensure_wing(who)
		var w: Vector3 = VillagesScript.DEALER[who]
		var shots := [[w + Vector3(-40, 6, 0), w + Vector3(0, 4, 0)], [w + Vector3(-16, 3.0, -18), w + Vector3(0, 1.0, 0)],
				[w + Vector3(-16, 3.0, 18), w + Vector3(4, 1.0, 0)], [w + Vector3(-11, 1.8, -8.5), w + Vector3(-7, 0.9, -12)],
				[w + Vector3(-15, 3.2, 0), w + Vector3(16, 4.5, 0)], [w + Vector3(-8, 2.2, 16), w + Vector3(-14, 1.2, 20.4)]]
		var si := int(_demo_t / 2.0)
		if si >= shots.size():
			get_tree().quit()
			return
		if _demo_cam == null:
			_demo_cam = Camera3D.new()
			_demo_cam.fov = 60
			add_child(_demo_cam)
			_demo_cam.current = true
			controls.visible = false
			player.global_position = w + Vector3(-40, 1, 0)   # keeps the lazy showroom + LOD near
		_demo_cam.global_position = shots[si][0]
		_demo_cam.look_at(shots[si][1])
		return
	if "--demo=cars" in Game.args():   # showroom shot → buy SHER-X → repaint ×2 → test-drive BIJLI → home row shot
		_ensure_showroom()
		var c0 := StreetScript.DEALER_POS
		var byk := func(k): return cars.filter(func(x): return x.kind == k)[0]
		if _demo_step == 0 and _demo_t > 0.3:
			Game.garage = []
			_demo_cam = Camera3D.new()
			add_child(_demo_cam)
			_demo_cam.current = true
			_demo_cam.global_position = c0 + Vector3(0, 5, 18)
			_demo_cam.look_at(c0 + Vector3(0, 1, -2))
			_demo_step = 1
		elif _demo_step == 1 and _demo_t > 2.0:
			_demo_cam.global_position = c0 + Vector3(-12, 3, 4)
			_demo_cam.look_at(c0 + Vector3(-8, 0.8, -4))
			player.global_position = byk.call("sherx").global_position + Vector3(2.8, 0.5, 2.0)
			player.reset_physics_interpolation()
			_demo_step = 2
		elif _demo_step == 2 and _demo_t > 3.0:
			_on_button("buy")
			_demo_step = 3
		elif _demo_step == 3 and _demo_t > 4.5:
			_on_button("paint")
			_demo_step = 4
		elif _demo_step == 4 and _demo_t > 6.0:
			_on_button("paint")
			_on_button("paint")
			_demo_step = 5
		elif _demo_step == 5 and _demo_t > 7.5:
			player.global_position = byk.call("bijli").global_position + Vector3(2.8, 0.5, 2.0)
			player.reset_physics_interpolation()
			_demo_step = 6
		elif _demo_step == 6 and _demo_t > 8.0:
			_on_button("testdrive")
			print("[cars] test car=%s forsale=%d" % [_test_car.spec["name"] if _test_car else "-", forsale.size()])
			_enter_car()
			_demo_step = 7
		elif _demo_step == 7 and _demo_t > 9.0:
			controls.move = Vector2(0, -1)
			if _demo_t > 11.0:
				_demo_step = 8
				controls.move = Vector2.ZERO
				_demo_cam.current = true
				_demo_cam.global_position = Vector3(-28, 4, 20)
				_demo_cam.look_at(Vector3(-28, 0.5, 9))
				print("[cars] garage=%s paint=%s home_cars=%d" % [Game.garage, Game.paint, cars.filter(func(x): return x.position.z == 9 and x.position.x < -20).size()])
		return
	if "--demo=zara" in Game.args():   # meet → tareef → gift → dates (drive, dinner, dance, taaj night)
		var Z = zara
		if _demo_step == 0 and _demo_t > 0.5:
			Game.zara = {"met": false, "dil": 0, "dates": 0, "last": Time.get_unix_time_from_system()}
			player.global_position = Z.HOME + Vector3(0, 0.6, 3)
			player.reset_physics_interpolation()
			_demo_step = 1
		elif _demo_step == 1 and _demo_t > 3.0:
			Z.button("zara_tareef")
			_demo_step = 2
		elif _demo_step == 2 and _demo_t > 5.5:
			Z.button("zara_gift")
			_demo_step = 3
		elif _demo_step >= 3 and _demo_step < 7 and Z.date.is_empty() and _demo_t > 8.0:
			Z._start_date()
			_demo_step += 1
		elif not Z.date.is_empty():
			if Z.date["need_car"] and not driving:
				car = cars[1]
				car.global_position = player.global_position + Vector3(3, 0, 0)
				car.reset_physics_interpolation()
				_enter_car()
			var who: Node3D = car if driving else player
			if who.global_position.distance_to(Z.date["at"]) > 6.0:
				who.global_position = Z.date["at"] + Vector3(0, 0.6, 0)
				who.reset_physics_interpolation()
		if fmod(_demo_t, 2.0) < delta:
			print("[zara] t=%.0f met=%s dil=%d (%s) dates=%d date=%s follow=%s near=%s" % [_demo_t, Game.zara["met"], Game.zara["dil"], Z.level_name(), Game.zara["dates"], Z.date.get("name", "-"), Z.following, Z.near()])
		return
	if "--demo=stopsact" in Game.args():   # pump refuel, goat job, parts delivery (logs [stopsact])
		var sts: Array = CoastScript.STOPS
		var pump: Vector3 = villages._pumps[0]
		var gi := villages.npcs.map(func(n): return n["name"]).find("KISAN BALWANT")
		var mi := villages.npcs.map(func(n): return n["name"]).find("MUNNA MECHANIC")
		if _demo_step == 0 and _demo_t > 1.0:
			car = cars[0]
			player.global_position = pump + Vector3(3, 1, 0)
			car.global_position = pump + Vector3(0, 0.6, 0)
			car.reset_physics_interpolation()
			car.nitro = 0.2
			_enter_car()
			_demo_step = 1
		elif _demo_step == 1 and _demo_t > 3.0:
			print("[stopsact] pump nitro=%.2f money=%d" % [car.nitro, money])
			_exit_car()
			_demo_step = 2
		elif _demo_step == 2 and _demo_t > 4.5:
			player.global_position = villages.npcs[gi]["pos"] + Vector3(1, 1, 1)
			player.reset_physics_interpolation()
			villages.talk(gi)
			var spot: Vector3 = villages.quest["pts"][0]
			print("[stopsact] goat job=%s spot=%s land=%s region='%s' dist=%.0f" % [villages.quest.get("title"), spot, coast.on_land(spot), coast.region_at(spot), spot.distance_to(sts[5][1])])
			player.global_position = spot + Vector3(0, 1, 0)
			player.reset_physics_interpolation()
			_demo_step = 3
		elif _demo_step == 3 and _demo_t > 6.0:
			player.global_position = villages.npcs[gi]["pos"] + Vector3(1, 1, 1)
			player.reset_physics_interpolation()
			_demo_step = 4
		elif _demo_step == 4 and _demo_t > 7.5:
			print("[stopsact] goat done=%s money=%d" % [villages.quest.is_empty(), money])
			player.global_position = villages.npcs[mi]["pos"] + Vector3(1, 1, 1)
			player.reset_physics_interpolation()
			villages.talk(mi)
			print("[stopsact] parts job=%s target=%s" % [villages.quest.get("title"), villages.quest["pts"][0]])
			player.global_position = villages.quest["pts"][0] + Vector3(0, 1, 0)
			player.reset_physics_interpolation()
			_demo_step = 5
		elif _demo_step == 5 and _demo_t > 9.0:
			print("[stopsact] parts done=%s money=%d" % [villages.quest.is_empty(), money])
			_demo_step = 6
		return
	if "--demo=wp" in Game.args():   # destination pointer: waypoint out of town, camera turns, arrow must follow the beam
		if _demo_t < delta:
			player.global_position = Vector3(300, 1, 200)
			player.reset_physics_interpolation()
		if not controls.has_wp:
			print("[wp] set (was cleared)")
			controls.waypoint = Vector3(950, 0, 1095)
			controls.has_wp = true
			_set_waypoint()
		rig.yaw = [0.0, PI / 2.0, PI, -0.9][mini(int(_demo_t / 2.0), 3)]
		return
	if "--demo=hamlets" in Game.args():   # countryside hamlets + roadside: one shot each, positions + area logged
		var hs: Array = villages._hamlets
		var shots: Array = []
		for h in hs.slice(0, 4):
			shots.append([h + Vector3(-70, 28, -70), h])
		if hs.size() > 0:   # close-up: shade trees + houses (tree_lo bark check)
			shots.append([hs[0] + Vector3(0, 4, 95), hs[0] + Vector3(0, 3, 0)])
		shots.append([Vector3(1500, 6, 232), Vector3(1700, 4, 200)])   # z 220 road: poles, km stones, billboard
		shots.append([Vector3(-640, 5, 600), Vector3(-610, 3, 800)])     # x -620 road
		var i := int(_demo_t / 3.0)
		if _demo_t < delta:
			print("[hamlets] n=%d %s" % [hs.size(), hs])
		if i < shots.size():
			player.global_position = shots[i][1] + Vector3(0, 1, 0)
			if _demo_cam == null:
				_demo_cam = Camera3D.new()
				add_child(_demo_cam)
				_demo_cam.current = true
			_demo_cam.global_position = shots[i][0]
			_demo_cam.look_at(shots[i][1])
			if fmod(_demo_t, 3.0) < delta and i < 4:
				print("[hamlets] %d area=%s" % [i, _area_at(shots[i][1])])
		return
	if "--demo=stops" in Game.args():   # roadside stops: one shot each from the road side (+ log the area name)
		var sts: Array = CoastScript.STOPS
		var i := int(_demo_t / 3.0)
		if i < sts.size():
			var st: Array = sts[i]
			var rot := Basis(Vector3.UP, st[2])
			player.global_position = st[1] + rot * Vector3(0, 1, -22)
			if _demo_cam == null:
				_demo_cam = Camera3D.new()
				add_child(_demo_cam)
				_demo_cam.current = true
			_demo_cam.global_position = st[1] + rot * Vector3(-30, 16, -48)
			_demo_cam.look_at(st[1] + Vector3(0, 2, 0))
			if fmod(_demo_t, 3.0) < delta:
				print("[stops] %s area=%s npcs_active=%d" % [st[0], _area_at(st[1]), villages._active])
		return
	if "--demo=perfspot" in Game.args():   # the slow junction by Dubey Cars, at render scales 0.8 / 0.6 / 0.45
		var scales := [0.8, 0.6, 0.45]
		var i := int(_demo_t / 4.0)
		if _demo_t < 0.5:
			var at := Vector3(120, 1, 60)
			for arg in Game.args():
				if arg.begins_with("--at="):
					var xz := arg.substr(5).split(",")
					at = Vector3(float(xz[0]), 1, float(xz[1]))
			player.global_position = at
			player.reset_physics_interpolation()
		if i < scales.size():
			get_viewport().scaling_3d_scale = scales[i]
			if fmod(_demo_t, 4.0) > 3.8 and fmod(_demo_t, 4.0) - delta <= 3.8:
				print("[perf] scale=%.2f fps=%d draws=%d" % [scales[i], Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		return
	if "--demo=perf" in Game.args():   # G8 gate: draws / prims / vram / fps / mem per named spot (budget ≤400 draws, ≤400k prims) + top draw sources
		var spots := [["SINGH NIWAS", Vector3(0, 0, 22)], ["CITY (Dubey jn)", Vector3(120, 0, 60)], ["SHERU CHOWK", Vector3(20, 0, 96)],
			["KAPDA/BHOJAN", Vector3(328, 0, 142)], ["GHANTA GHAR", Vector3(-330, 0, 200)], ["SHAPUA", VillagesScript.C_SHAPUA + Vector3(30, 0, 30)],
			["BHALU GAON", VillagesScript.C_BHALU + Vector3(30, 0, 30)], ["NIWAS HALL", Vector3(0, 0, -30)]]
		var i := int(_demo_t / 9.0)
		var once := false
		for arg in Game.args():   # --perf-only=N: stay on spot N for 60 s, probe once at 2 s
			if arg.begins_with("--perf-only="):
				i = int(arg.substr(12)) if _demo_t < 60.0 else spots.size()
				once = _demo_t > 9.0
		if i < spots.size():
			var at: Vector3 = spots[i][1]
			player.global_position = Vector3(at.x, (terrain.lift(at.x, at.z) if terrain else 0.0) + 1.0, at.z)
			player.reset_physics_interpolation()
			if not once and fmod(_demo_t, 9.0) > 2.0 and fmod(_demo_t, 9.0) - delta <= 2.0:
				var R := RenderingServer
				print("[perf] %-16s draws=%d prims=%dk objs=%d vram=%dMB fps=%d static=%dMB" % [spots[i][0], R.get_rendering_info(R.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
					R.get_rendering_info(R.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, R.get_rendering_info(R.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
					R.get_rendering_info(R.RENDERING_INFO_VIDEO_MEM_USED) >> 20, Engine.get_frames_per_second(), int(Performance.get_monitor(Performance.MEMORY_STATIC)) >> 20])
				# real cost per group of top-level children: hide the group 2 frames, read the draw/prim drop (incl. shadow passes)
				var group_of := func(parent: Node) -> Dictionary:   # key = name + script, + mesh for loose geometry
					var g := {}
					for c in parent.get_children():
						if c is Node3D and c != player and c.visible:
							var m = c.get("mesh") if c is MeshInstance3D else (c.multimesh.mesh if c is MultiMeshInstance3D and c.multimesh else null)
							var k: String = str(c.name).rstrip("0123456789@") + (" [%s]" % c.get_script().resource_path.get_file() if c.get_script() else "") \
								+ (" <%s>" % (m.resource_path.get_file().left(24) if m.resource_path != "" else m.get_class()) if m else "")
							g[k] = g.get(k, []) + [c]
					return g
				var probe := func(groups: Dictionary) -> void:
					var cost := {}
					for k in groups:
						await get_tree().process_frame
						await get_tree().process_frame
						var base: int = R.get_rendering_info(R.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
						for c in groups[k]:
							c.visible = false
						await get_tree().process_frame
						await get_tree().process_frame
						cost[k] = base - R.get_rendering_info(R.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
						for c in groups[k]:
							c.visible = true
					var ks := cost.keys()
					ks.sort_custom(func(a, b): return cost[a] > cost[b])
					print("[perf]    top draws: %s" % ", ".join(ks.slice(0, 6).map(func(k): return "%s(%d)=%d" % [k, groups[k].size(), cost[k]])))
					for k in ks.slice(0, 3):   # cheap-win hint: geometry in the group with no visibility_range_end, by mesh/text
						var no_vr := {}
						for c in groups[k]:
							for gi in [c] + c.find_children("*", "GeometryInstance3D", true, false):
								if gi is GeometryInstance3D and gi.visibility_range_end <= 0.0:
									var m = gi.get("mesh") if gi is MeshInstance3D else (gi.multimesh.mesh if gi is MultiMeshInstance3D and gi.multimesh else null)
									var tag: String = gi.get_class() + ":" + (gi.text.left(14) if gi is Label3D else (m.resource_path.get_file() if m and m.resource_path != "" else (m.get_class() if m else "-")))
									no_vr[tag] = no_vr.get(tag, 0) + 1
						var tk := no_vr.keys()
						tk.sort_custom(func(a, b): return no_vr[a] > no_vr[b])
						print("[perf]      %s no-range: %s" % [k, ", ".join(tk.slice(0, 5).map(func(t): return "%s×%d" % [t, no_vr[t]]))])
					var sh := {}   # shadow-pass cost per group: its casters OFF for 2 frames
					for k in groups:
						var on: Array = []
						for c in groups[k]:
							for gi in [c] + c.find_children("*", "GeometryInstance3D", true, false):
								if gi is GeometryInstance3D and gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
									on.append([gi, gi.cast_shadow])
						if on.is_empty():
							continue
						await get_tree().process_frame
						await get_tree().process_frame
						var b0: int = R.get_rendering_info(R.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
						for e in on:
							e[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						await get_tree().process_frame
						await get_tree().process_frame
						sh[k] = b0 - R.get_rendering_info(R.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
						for e in on:
							e[0].cast_shadow = e[1]
					var sk := sh.keys()
					sk.sort_custom(func(a, b): return sh[a] > sh[b])
					print("[perf]    shadow draws: %s" % ", ".join(sk.slice(0, 6).map(func(k): return "%s=%d" % [k, sh[k]])))
				if not "--perf-shots" in Game.args():   # --perf-shots: totals only, nothing hidden (for stills)
					var chain := func() -> void:
						await probe.call(group_of.call(self))
						if i == 0:   # SINGH NIWAS: also inside the palace
							print("[perf]    -- inside SinghNiwas --")
							await probe.call(group_of.call(palace.root))
					chain.call()
		return
	if "--demo=chase" in Game.args():   # 2 stars in a car: flee 8 s, then stop and get boxed in
		if _demo_step == 0 and _demo_t > 0.5:
			car = cars[1]
			car.global_position = Vector3(-280, 0.6, _road_coord(3) - 2.6)
			car.rotation = Vector3(0, -PI / 2, 0)
			car.reset_physics_interpolation()
			player.global_position = car.global_position + Vector3(0, 0.5, 2.5)
			_enter_car()
			street.heat = 2.0
			_demo_step = 1
		if _demo_step == 1:
			controls.move = Vector2(0, -1) if _demo_t < 8.0 else Vector2.ZERO
			if fmod(_demo_t, 1.0) < delta:
				var ds := street.cop_cars.map(func(cc): return int(cc["car"].global_position.distance_to(car.global_position)))
				print("[chase] t=%.0f speed=%.0f copcars=%s bust=%.2f jail=%.0f heat=%.1f" % [_demo_t, car.speed, ds, street.bust, street.jail_t, street.heat])
		return
	if "--demo=act2" in Game.args():   # a whole chapter in a row, STORY=fort (default SAAP AUR BHALU); travel = teleport, fights won after 4 s
		var pid := "builtin_" + (OS.get_environment("STORY") if OS.has_environment("STORY") else "saap_bhalu")
		if _demo_step == 0 and _demo_t > 1.0:
			for st0 in Cloud.stories:
				if st0["id"] == pid:
					story.start(st0, 0)
			_demo_step = 1
		elif _demo_step == 1 and story.running():
			var st: Dictionary = story.pack["missions"][story.mission]["steps"][story.step]
			if st.get("do") != _demo_last:
				_demo_last = str(st.get("do"))
				_demo_t2 = _demo_t
				print("[act2] t=%.0f m%d s%d %s %s money=%d" % [_demo_t, story.mission, story.step, st.get("do"), st.get("place", st.get("who", "")), money])
			match st.get("do"):
				"goto":
					var who: Node3D = car if driving else player
					who.global_position = story.place(st) + Vector3(0, 0.6, 0)
					who.reset_physics_interpolation()
				"drive":
					if not driving:
						car = cars[1]
						car.global_position = player.global_position + Vector3(3, 0.6, 0)
						_enter_car()
				"fight":
					if driving:
						_exit_car()
					if _demo_t - _demo_t2 > 4.0:
						var fg: Dictionary = street.gangs[story.gang_index(st["gang"])]
						for m in fg["members"]:
							if m["state"] != "down":
								street._damage(fg, m, 9.0, Vector3.ZERO)
				"hunt":
					if driving:
						_exit_car()
					if _demo_t - _demo_t2 > 4.0:
						for c in story.rivals.cars:   # step up to each car, so the crew jumps out
							if c["crew"] > 0 and is_instance_valid(c["car"]):
								player.global_position = c["car"].global_position + Vector3(6, 0.6, 0)
						for th in story.rivals.thugs:
							th["hp"] = 0
				"brawl":
					if driving:
						_exit_car()
					if _demo_t - _demo_t2 > 4.0:
						for th in story._thugs:
							th["hp"] = 0
		elif _demo_step == 1 and not story.running():
			var done := int(Game.story_progress.get(pid, 0))
			print("[act2] mission done t=%.0f money=%d progress=%d" % [_demo_t, money, done])
			var total := 0
			for st0 in Cloud.stories:
				if st0["id"] == pid:
					total = st0["pack"]["missions"].size()
			if done < total:
				for st0 in Cloud.stories:
					if st0["id"] == pid:
						story.start(st0)
				_demo_last = ""
			else:
				print("[act2] CHAPTER DONE %s %d/%d" % [pid, done, total])
				_demo_step = 2
		return
	if "--demo=pack" in Game.args():   # play the built-in story pack start to finish
		if _demo_step == 0 and _demo_t > 0.5:
			_demo_step = 1
			controls.big_map = true
		if _demo_step == 1 and _demo_t > 1.5:
			controls.big_map = false
			_on_button("story_0")
			_demo_step = 2
		if _demo_step == 2 and story.running():
			var st: Dictionary = story.pack["missions"][story.mission]["steps"][story.step]
			if fmod(_demo_t, 1.0) < delta:
				print("[pack] t=%.0f mission=%d step=%d do=%s money=%d" % [_demo_t, story.mission, story.step, st.get("do"), money])
			match st.get("do"):
				"goto":
					var p: Vector3 = story.place(st)
					var who: Node3D = car if driving else player
					who.global_position = p + Vector3(0, 0.6, 0)
					who.reset_physics_interpolation()
				"drive":
					car = cars[1]
					player.global_position = car.global_position + Vector3(0, 0.5, 2.5)
					_enter_car()
				"fight":
					if driving:
						_exit_car()
					var g: Dictionary = street.gangs[story.gang_index(st["gang"])]
					for m in g["members"]:
						if m["state"] != "down":
							street._damage(g, m, 9.0, Vector3.ZERO)
		elif _demo_step == 2 and not story.running() and _demo_t > 3.0:
			print("[pack] done money=%d progress=%s" % [money, Game.story_progress])
			_demo_step = 3
		return
	if "--demo=street" in Game.args():   # showroom, adda, thana, party, big map, then a gang fight → police → lockup
		var views := [[Vector3(120, 7, 66), Vector3(120, 2, 36)], [Vector3(-188, 6, -146), Vector3(-200, 1, -162)],
			[Vector3(-108, 7, 104), Vector3(-118, 3, 80)], [Vector3(36, 8, 16), Vector3(36, 1, -7)]]
		var vi := int(_demo_t)
		if vi < views.size():
			if _demo_cam == null:
				_demo_cam = Camera3D.new()
				_demo_cam.fov = 70
				add_child(_demo_cam)
				_demo_cam.current = true
			_demo_cam.global_position = views[vi][0]
			_demo_cam.look_at(views[vi][1])
			if vi == 3:
				palace.tick(delta, Vector3(36, 0, -5))
			return
		if _demo_cam:
			_demo_cam.queue_free()
			_demo_cam = null
			rig.cam.current = true
			controls.big_map = true
			controls.waypoint = StreetScript.DEALER_POS
			controls.has_wp = true
			_set_waypoint()
		if _demo_t > 5.0 and _demo_step == 0:
			controls.big_map = false
			_demo_step = 1
			var boss: Vector3 = street.gangs[0]["members"][0]["home"]
			player.global_position = boss + Vector3(0, 0.6, 1.3)
			player.model.rotation.y = 0.0
			player.reset_physics_interpolation()
		if _demo_step == 1:
			if _demo_t < 9.0 and fmod(_demo_t, 0.4) < delta:
				var tgt: Vector3 = street.gangs[0]["members"][0]["node"].position - player.global_position
				player.model.rotation.y = atan2(-tgt.x, -tgt.z)
				_on_button("punch")
			if fmod(_demo_t, 1.0) < delta:
				print("[street] t=%.0f heat=%.2f hp=%.2f cops=%d bust=%.2f jail=%.1f hostile=%s down=%d" % [_demo_t, street.heat, player.health, street.cops.size(), street.bust, street.jail_t, street.gangs[0]["hostile"], street.gangs[0]["members"].filter(func(m): return m["state"] == "down").size()])
		return
	if "--demo=palace" in Game.args():   # camera tour of Singh Niwas, one shot per second
		var shots := [
			[Vector3(0, 2.5, 18), Vector3(0, 3, -18)],           # player eye: inside the gate, looking at the door
			[Vector3(6, 2.5, -8), Vector3(0, 3, -18)],           # walking up to the door
			[Vector3(0, 6, 40), Vector3(0, 8, -30)],            # from the street, through the gate
			[Vector3(0, 4, -20), Vector3(0, 3, -50)],           # grand hall to the throne
			[Vector3(-14, 3, -20), Vector3(-38, 1.5, -26)],     # living room
			[Vector3(-14, 3, -33), Vector3(-30, 1, -37)],       # dining
			[Vector3(14, 3, -20), Vector3(36, 1, -27)],         # game room + bar
			[Vector3(16, 3, -32), Vector3(39, 2.5, -36)],       # aquarium
			[Vector3(-16, 10.5, -20), Vector3(-32, 7.5, -37)],  # master bedroom
			[Vector3(16, 10.5, -32), Vector3(26, 8, -45)],      # khazana
			[Vector3(-5, 22, -5), Vector3(20, 13, -35)],        # roof: pool + helipad
		]
		var idx := int(_demo_t)
		if idx < shots.size():
			if _demo_cam == null:
				_demo_cam = Camera3D.new()
				_demo_cam.fov = 75
				add_child(_demo_cam)
				_demo_cam.current = true
				palace.lights.visible = true
			_demo_cam.global_position = shots[idx][0]
			_demo_cam.look_at(shots[idx][1])
		return
	if "--demo=tower" in Game.args() and _demo_step == 0 and _demo_t > 0.3:   # skyline shot
		car.global_position = Vector3(_road_coord(1), 0.6, 60)
		car.rotation = Vector3.ZERO
		car.reset_physics_interpolation()
		player.global_position = car.global_position + Vector3(0, 0.5, 2.5)
		_enter_car()
		var cam := Camera3D.new()
		cam.far = 900
		add_child(cam)
		cam.global_position = Vector3(-20, 6, 140) if not "--night" in Game.args() else Vector3(26, 4, 70)
		cam.look_at(Vector3(80, 110, -80) if not "--night" in Game.args() else Vector3(20, 2, 0))
		if "--street" in Game.args():
			cam.global_position = Vector3(15, 3, 75)
			cam.look_at(Vector3(20, 4, 20))
		if "--night" in Game.args():
			_set_night(true)
		if "--bb" in Game.args():   # face-on view of the nearest rooftop billboard
			var bb: Node3D = get_tree().get_nodes_in_group("ad_slot")[3]
			var f := bb.global_transform.basis.z
			cam.global_position = bb.global_position + f * 22.0 + Vector3(0, 6, 0)
			cam.look_at(bb.global_position + Vector3(0, 4, 0))
		cam.current = true
		_demo_step = 1
	if "--demo=tower" in Game.args():
		return
	if "--demo=drive" in Game.args():   # nitro burst, then a long drift
		if _demo_step == 0 and _demo_t > 0.5:
			car = cars[1]
			car.global_position = Vector3(-280, 0.6, _road_coord(3) - 2.6)
			car.rotation = Vector3(0, -PI / 2, 0)
			car.reset_physics_interpolation()
			player.global_position = car.global_position + Vector3(0, 0.5, 2.5)
			_enter_car()
			_demo_step = 1
		if _demo_step == 1:
			controls.held.clear()
			controls.move = Vector2(0, -1)
			if _demo_t < 3.5:
				controls.held["nitro"] = 0
			elif _demo_t < 6.0:
				controls.held["drift"] = 0
				controls.move = Vector2(0.9, -1)
			if int(_demo_t * 4) % 4 == 0:
				print("[drive] t=%.1f speed=%.1f nitro=%.2f drift=%s" % [_demo_t, car.speed, car.nitro, car.drifting])
		return
	if "--demo=crash" in Game.args():   # ram a traffic car; traffic queues behind it
		if _demo_step == 0 and _demo_t > 0.5:
			car = cars[1]
			car.global_position = Vector3(-150, 0.6, _road_coord(-3) - 2.6)
			car.rotation = Vector3(0, -PI / 2, 0)
			car.reset_physics_interpolation()
			player.global_position = car.global_position + Vector3(0, 0.5, 2.5)
			_enter_car()
			car.speed = 30.0
			_demo_step = 1
		if _demo_step == 1 and _demo_t > 0.8:   # target parked dead ahead (after Sheru's teleport has nudged the car)
			var t := CharacterBody3D.new()
			t.set_script(CarScript)
			t.kind = "traffic_sedan"
			t.ai = true
			t.position = car.global_position - car.global_transform.basis.z * 22.0 + Vector3(0, -0.3, 0)
			t.rotation.y = car.rotation.y
			add_child(t)
			t.stun = 3.0
			_demo_step = 2
		if _demo_step == 2:
			controls.move = Vector2(0, -1) if _demo_t < 2.4 else Vector2.ZERO
			if _demo_t > 4.0:
				_demo_step = 3
				var worst := 1.0
				for t in get_tree().get_nodes_in_group("cars"):
					if t.ai:
						worst = minf(worst, t.hp)
				print("[crash] my car hp=%.2f, worst traffic hp=%.2f" % [car.hp, worst])
		return
	if "--demo=streets" in Game.args():   # G4: walkers, a cow stops traffic (honk), Diwali night (scripts/traffic.gd)
		traffic.demo(_demo_t)
		return
	if "--demo=ramp" in Game.args():   # supercar at full speed over ramp 1 (160, -20)
		if _demo_step == 0 and _demo_t > 0.5:
			car = cars[1] if cars.size() > 1 else car
			car.global_position = Vector3(105, 0.6, -22.5)
			car.rotation = Vector3(0, -PI / 2, 0)
			car.reset_physics_interpolation()
			player.global_position = car.global_position + Vector3(0, 0.5, 2.5)
			_enter_car()
			car.speed = 40.0
			_demo_step = 1
		if _demo_step == 1:
			controls.move = Vector2(0, -1)
			if not car.is_on_floor() and car.global_position.y > 1.0:
				print("[ramp] air y=%.2f x=%.1f" % [car.global_position.y, car.global_position.x])
		return
	var steps := [
		[1.0, func(): player.global_position = car.global_position + Vector3(0, 0.5, 2.5); _enter_car()],
		[1.5, func(): car.speed = 14.0],
		[3.5, func(): car.speed = 0.0; _exit_car()],
		[6.0, func(): stage = 4; player.global_position = RANA_POS + Vector3(0, 0.5, 3.0); player.reset_physics_interpolation()],
		[7.0, func(): _talk("rana")],
	]
	if _demo_step < steps.size() and _demo_t >= steps[_demo_step][0]:
		print("[freeroam] demo step %d at frame %d" % [_demo_step, Engine.get_frames_drawn()])
		steps[_demo_step][1].call()
		_demo_step += 1


## City traffic: CC0 cars cruising the left-hand lane (India) of each road, looping at the edge.
func _spawn_traffic() -> void:
	var kinds := ["traffic_sedan", "traffic_taxi", "traffic_hatch", "traffic_suv", "traffic_sedan", "traffic_taxi",
		"traffic_lux", "traffic_van", "traffic_pickup", "traffic_delivery", "traffic_police", "traffic_ambulance",
		"traffic_sedan", "traffic_garbage", "traffic_taxi", "traffic_fire"]
	for i in 32:
		var t := CharacterBody3D.new()
		t.set_script(CarScript)
		t.kind = kinds[i % kinds.size()]
		t.ai = true
		var road := _road_coord(rng.randi_range(-HALF_BLOCKS - 1, HALF_BLOCKS))
		while absf(road) < 30.0:   # roads ±20 are cut by the Singh Niwas estate
			road = _road_coord(rng.randi_range(-HALF_BLOCKS - 1, HALF_BLOCKS))
		var along := rng.randf_range(-BLOCK * HALF_BLOCKS, BLOCK * HALF_BLOCKS)
		t.wrap = BLOCK * (HALF_BLOCKS + 1)
		var dir := 1.0 if rng.randf() < 0.5 else -1.0
		if i % 2 == 0:   # along X
			t.position = Vector3(along, 0.3, road - 2.6 * dir)   # India: keep left
			t.rotation.y = -PI / 2 * dir
		else:            # along Z
			t.position = Vector3(road - 2.6 * dir, 0.3, along)
			t.rotation.y = 0.0 if dir > 0 else PI
		add_child(t)


# ---------------------------------------------------------------- Act 1 story (docs/STORY_MODE.md, Rana alive)
# wapsi (M1) → vikrant "Garage Ka Raja" + rana "Sheher Ka Daura" (any order) → raat "Raat Ki Meeting" (play as
# Vikrant, night, docks) → faisla "Baap Ka Faisla" (Rana's birthday, DAHAAD contest) → fight chapter.

const DOCKS_POS := Vector3(-BLOCK * (HALF_BLOCKS + 0.5), 0, -100)   # outer road, west edge


func _story_done(id: String) -> void:
	if not Game.roam_done.has(id):
		Game.roam_done.append(id)
		Game.save_game()


func _party_ready() -> bool:
	return Game.roam_done.has("raat") and not Game.roam_done.has("faisla")


func _next_hint() -> String:
	var d: Array = Game.roam_done
	if not (d.has("vikrant") and d.has("rana")):
		return "Talk to Rana Singh and Vikrant (!)"
	if not d.has("raat"):
		return "Wait for nightfall..."
	if not d.has("faisla"):
		return "Rana Singh's birthday: talk to him (!)"
	return "Explore, splash cash, rule the city"


## Queue spoken lines over NPC heads ("player" = over the player). Calls `done` when the last one ends.
func _queue_lines(lines: Array, done := Callable()) -> void:
	_lines = lines.duplicate()
	_line_t = 0.0
	_lines_done = done


func _update_lines(delta: float) -> void:
	if _lines.is_empty():
		return
	_line_t -= delta
	if _line_t > 0.0:
		return
	var l: Array = _lines.pop_front()
	if l[0] == "end":
		var cb := _lines_done
		_lines_done = Callable()
		if cb.is_valid():
			cb.call()
		return
	if npcs.has(l[0]):
		_say(l[0], l[1], l[2])
	controls.subtitle(l[3], l[1], l[2])
	_line_t = l[2]
	if l.size() > 4:   # voice: hold the line at least as long as the clip
		_line_t = maxf(l[2], Audio.voice(l[4]) - 0.5)   # clips end in ~1 s of echo tail
	if _lines.is_empty():
		_lines.append(["end"])


func _update_story(delta: float) -> void:
	if fam == "" and stage >= 4 and not driving and Game.roam_done.has("vikrant") and Game.roam_done.has("rana") and not Game.roam_done.has("raat"):
		_start_raat()
	match fam:
		"raat":
			checkpoint.rotate_y(delta * 1.5)
			var me: Node3D = car if driving else player
			if me.global_position.distance_to(DOCKS_POS) < 10.0 and _lines.is_empty():
				fam = "raat_talk"
				controls.mission_obj = "..."
				_queue_lines([
					["karan", "Come, Vikrant. The goods are ready... just give the word.", 4.0, "KARAN", "raat_k1"],
					["vik_me", "Not yet. Let Papa decide first. Then we'll see whose crown it is.", 4.5, "VIKRANT", "raat_v1"],
					["karan", "And Sheru? What if he gets in the way?", 3.5, "KARAN", "raat_k2"],
					["vik_me", "Sheru is my brother. Stay away from him, Karan. Understood?", 4.0, "VIKRANT", "raat_v2"],
					["karan", "(smiling) Brother... haha. Let's see how long that lasts.", 4.0, "KARAN", "raat_k3"],
				], _end_raat)
		"contest":
			_contest_t -= delta
			controls.mission_obj = "Press ROAR!   You %d  —  Vikrant %d   (%d)" % [_contest_me, _contest_vik, ceili(_contest_t)]
			if randf() < delta * 2.6:
				_contest_vik += 1
			if _contest_t <= 0.0:
				_end_contest()


# ---- M4: Raat Ki Meeting (play as Vikrant)

func _start_raat() -> void:
	fam = "raat"
	_set_night(true)
	game_minutes = 23.0 * 60.0
	player.set_model("tiger")
	controls.hero_kind = "tiger"
	controls.hero_name = "VIKRANT SINGH"
	vik_node.visible = false
	for gd in guards:
		gd["node"].visible = false
	player.global_position = VIKRANT_POS + Vector3(0, 0.5, 6)
	player.reset_physics_interpolation()
	npcs["vik_me"] = {"pos": Vector3.ZERO, "speech": _speech_on(player), "mark": Label3D.new()}
	# Karan + two hyenas wait at the docks
	for i in 3:
		var g := Beast.glb("karan" if i == 0 else "hyena")
		g.position = DOCKS_POS + Vector3(-3 + i * 3, 0, -2 if i == 0 else -4)
		g.rotation.y = 0.0
		add_child(g)
		Beast.anim(g).play("stand" if i == 0 else "idle")
		_story_nodes.append(g)
	var sp := _npc("karan", DOCKS_POS + Vector3(-3, 0, -2))
	_story_nodes.append(sp)
	controls.show_mission("MISSION 4  •  VIKRANT", "RAAT KI MEETING", "Reach the docks in the dark of night")
	controls.notify("YOU ARE NOW VIKRANT", 3.0)
	_place_checkpoint_at(DOCKS_POS)


func _speech_on(n: Node3D) -> Label3D:
	var sp := Label3D.new()
	sp.font_size = 44
	sp.outline_size = 10
	sp.width = 900.0
	sp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.position = Vector3(0, 3.6, 0)
	n.add_child(sp)
	return sp


func _place_checkpoint_at(pos: Vector3) -> void:
	if checkpoint:
		checkpoint.queue_free()
	checkpoint = Node3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 3.4
	ring.outer_radius = 3.9
	Beast.part(checkpoint, ring, Color(1, 0.8, 0.25), Vector3(0, 4, 0), Vector3.ONE, Vector3(PI / 2, 0, 0), 0.2, 1.0)
	add_child(checkpoint)
	checkpoint.position = pos
	_update_map_npcs()


func _end_raat() -> void:
	(npcs["vik_me"]["speech"] as Label3D).queue_free()
	npcs.erase("vik_me")
	npcs["karan"]["mark"].queue_free()
	npcs.erase("karan")
	for n in _story_nodes:
		n.queue_free()
	_story_nodes.clear()
	if checkpoint:
		checkpoint.queue_free()
		checkpoint = null
	_set_night(false)
	game_minutes = 8.0 * 60.0
	player.set_model("lion")
	controls.hero_kind = "lion"
	controls.hero_name = "SHERU SINGH"
	vik_node.visible = true
	player.global_position = Vector3(0, 0.5, 9)
	player.reset_physics_interpolation()
	car = cars[0]
	_guards_step_out()
	fam = ""
	_story_done("raat")
	controls.notify("Next morning... Singh Mansion", 3.0)
	controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", _next_hint())
	_update_map_npcs()


## Real streetlight pools: LAMP_LIGHTS pooled OmniLights jump to the bulbs nearest the camera (night only). No fake glows.
func _update_lamps() -> void:
	var night: bool = _sun.light_energy < 0.5 and _bulb_mat != null and _bulb_mat.emission_energy_multiplier > 0.0
	var cam := get_viewport().get_camera_3d()
	if not night or cam == null or _lamp_spots.is_empty():
		for l in _lamp_lights:
			l.visible = false
		return
	if _lamp_lights.is_empty():
		for i in LAMP_LIGHTS:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.78, 0.5)
			l.light_energy = 2.2
			l.omni_range = 13.0
			l.omni_attenuation = 1.2
			l.shadow_enabled = false
			add_child(l)
			_lamp_lights.append(l)
	var c := cam.global_position
	var best: Array = []   # [d2, pos], kept sorted, max LAMP_LIGHTS
	for sp in _lamp_spots:
		var d2 := c.distance_squared_to(sp)
		if d2 < 6400.0 and (best.size() < LAMP_LIGHTS or d2 < best[-1][0]):
			best.append([d2, sp])
			best.sort_custom(func(x, y): return x[0] < y[0])
			if best.size() > LAMP_LIGHTS:
				best.pop_back()
	for i in _lamp_lights.size():
		_lamp_lights[i].visible = i < best.size()
		if i < best.size():
			_lamp_lights[i].global_position = best[i][1]


func _set_night(on: bool) -> void:
	_sky_res.sky_material = _pano("night" if on else "day")
	_sun.light_energy = 0.35 if on else 1.3   # night: the sun is a soft cool moon (keep < 0.5: traffic.gd reads that as night)
	_sun.light_color = Color(0.62, 0.72, 1.0) if on else Color(1.0, 0.9, 0.75)
	_sun.shadow_enabled = not on
	_env.tonemap_exposure = 1.3 if on else 1.0
	_sky.sky_top_color = Color(0.02, 0.03, 0.08) if on else Color(0.35, 0.55, 0.85)
	_sky.sky_horizon_color = Color(0.1, 0.08, 0.15) if on else Color(0.95, 0.78, 0.6)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_env.ambient_light_energy = 0.6 if on else 0.9
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if on else Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_color = Color(0.34, 0.4, 0.62)   # moonlight blue (night only)
	if palace:
		palace.set_night(on)
	_env.fog_light_color = Color(0.12, 0.13, 0.2) if on else DAY_FOG
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL if on else Environment.FOG_MODE_DEPTH
	_env.fog_density = 0.0045 if on else 1.0
	if _bulb_mat:
		_bulb_mat.emission_energy_multiplier = 2.5 if on else 0.0
	for l in _lamp_lights:
		l.visible = false   # _update_lamps puts them back near the camera
	for n in _night_only:
		n.visible = on


## Golden-hour look for story moments (Zara's pier sunset): warm low sun, pink-gold sky.
func _set_sunset() -> void:
	_set_night(false)
	_sky_res.sky_material = _pano("sunset")
	_sun.light_energy = 0.95
	_sun.light_color = Color(1.0, 0.62, 0.35)
	_sky.sky_top_color = Color(0.32, 0.3, 0.6)
	_sky.sky_horizon_color = Color(1.0, 0.55, 0.4)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_env.fog_light_color = Color(1.0, 0.6, 0.45)
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL   # sunset keeps its old warm haze
	_env.fog_density = 0.0045
	_env.ambient_light_energy = 0.75


# ---- M5: Baap Ka Faisla (Rana's birthday, DAHAAD contest)

func _start_party() -> void:
	fam = "party"
	game_minutes = 19.0 * 60.0
	controls.show_mission("MISSION 5", "BAAP KA FAISLA", "Rana Singh's birthday")
	var banner := Label3D.new()
	banner.text = "JANAMDIN MUBARAK, BADE SARKAR"
	banner.font_size = 150
	banner.outline_size = 22
	banner.modulate = Color(1, 0.8, 0.25)
	banner.position = Vector3(0, 17.0, -17.0)
	add_child(banner)
	_story_nodes.append(banner)
	MoneyStorm.spawn(self, Vector3(0, 0, 6))   # confetti of notes, Singh style
	_queue_lines([
		["rana", "Today is my birthday... and today a decision will be made.", 4.0, "BADE SARKAR", "party_r1"],
		["rana", "The next head of Singh Mansion will be the one with the mightiest roar.", 4.5, "BADE SARKAR", "party_r2"],
		["vikrant", "Shall we, little brother? Let's see whose roar is stronger.", 4.0, "VIKRANT", "party_v1"],
	], _start_contest)


func _start_contest() -> void:
	fam = "contest"
	_contest_t = 6.0
	_contest_me = 0
	_contest_vik = 0
	controls.notify("ROAR CONTEST!  Tap the ROAR button fast!", 2.0)


func _contest_tap() -> void:
	_contest_me += 1
	Audio.sfx("roar_small", -4.0, 0.15)
	rig.shake = 0.12


func _end_contest() -> void:
	fam = "party"
	var won := _contest_me > _contest_vik
	var lines := [
		["rana", ("The crown goes to the worthy... today my lion won." if won else "Vikrant's roar was mighty... but a crown takes more than a roar."), 5.0, "BADE SARKAR", "party_rwin" if won else "party_rlose"],
		["vikrant", ("...Congratulations, brother." if won else "See, little brother? Keep learning."), 3.5, "VIKRANT", "party_vwin" if won else "party_vlose"],
		["vikrant", "(softly, from behind) \"Now take what is yours, Vikrant.\"", 5.0, "MEERA DEVI", "party_meera"],
	]
	_queue_lines(lines, _end_act1)


func _end_act1() -> void:
	for n in _story_nodes:
		n.queue_free()
	_story_nodes.clear()
	_story_done("faisla")
	fam = ""
	money += 10000000
	controls.notify("ACT 1 KHATAM  +₹1 Cr", 4.0)
	Audio.announce("ann_passed")
	# Open world never ends: the fight chapter lives in the menu (FIGHT MODE), the city keeps going.
	controls.show_mission("ACT 1 KHATAM", "OPEN WORLD", "The city is yours  •  FIGHT MODE in the menu")


## `--auto --demo=story`: jump to Act 1 missions 4-5 (night docks as Vikrant, then the birthday contest).
func _demo_story() -> void:
	var steps := [
		[0.5, func(): Game.roam_done = ["wapsi", "vikrant", "rana"]; stage = 4],
		[3.0, func(): player.global_position = DOCKS_POS + Vector3(0, 0.5, 14); player.reset_physics_interpolation()],
		[4.0, func(): player.global_position = DOCKS_POS + Vector3(0, 0.5, 6); player.reset_physics_interpolation()],
		[27.0, func(): player.global_position = RANA_POS + Vector3(0, 0.5, 3); player.reset_physics_interpolation()],
		[28.0, func(): _talk("rana")],
	]
	if _demo_step < steps.size() and _demo_t >= steps[_demo_step][0]:
		print("[freeroam] story step %d frame %d fam=%s" % [_demo_step, Engine.get_frames_drawn(), fam])
		steps[_demo_step][1].call()
		_demo_step += 1
	if fam == "contest" and randf() < 0.5:
		_contest_tap()
