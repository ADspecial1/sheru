extends Node3D
## Street life: three gangs that ignore you until you hit one of them, police that come when you
## fight in public (WANTED stars), and the thana lockup (wait it out, or watch an ad for jamanat).
## Gangs and cops are plain animated models moved by hand: no physics, so they walk through cars/walls.
## ponytail: no navmesh; fine on the open grid, add NavigationAgent3D if they get stuck visibly.

const BLOCK := 40.0   # = freeroam.BLOCK (block centres sit at BLOCK * index)
const GANGS := [
	{"name": "HYENA GANG", "kind": "hyena", "boss": "rhino", "block": Vector2i(-5, -4), "hp": 1.5, "dmg": 1.0},
	{"name": "JACKAL GANG", "kind": "jackal", "boss": "leopard", "block": Vector2i(5, 4), "hp": 1.6, "dmg": 1.1},
	{"name": "RHINO GANG", "kind": "rhino", "boss": "rhino", "block": Vector2i(-5, 5), "hp": 1.9, "dmg": 1.25},
	# the rivals' own villages (villages.gd HIDEOUT): bigger crews, tougher; loaded when Sheru comes near
	{"name": "SAAP GANG", "kind": "naag", "boss": "naag", "rival": "naag", "n": 7, "hp": 2.2, "dmg": 1.35},
	{"name": "BHALU SENA", "kind": "bhalu", "boss": "bhalu", "rival": "bhalu", "n": 7, "hp": 2.8, "dmg": 1.6},
]
const THANA_BLOCK := Vector2i(-3, 2)
const DEALER_POS := Vector3(358, 0, 0)   # DUBEY CARS mega showroom: east outskirts, front faces the city outer road (x 300)
const REWARD := 250000
const FINE := 100000
const JAIL_SECS := 30.0
const GANG_SPEED := 6.8
const COP_SPEED := 7.8
const BLUE := Color(0.15, 0.35, 0.95)
const MAX_HEAT := 5.0
const MAX_FOOT_COPS := 6        # phone budget: each cop is a 15-30k tri GLB
const BRIBE_PER_STAR := 200000  # RISHWAT to the cops holding you (≤ 3 stars, no Inspector)
const JAIL_BRIBE := 500000
const FRIEND_BRIBE := 1000000
const FRIEND_REWARD := 600000
const FRIEND_AGAIN := 600.0     # Ballu gets himself arrested again after 10 min
const INSP := "INSPECTOR VIKRAAL"
## BAG (non-gun items; guns live in guns.gd). Saved in Game.items: id -> count.
const ITEMS := {
	"dawa":  {"name": "FIRST AID", "desc": "Full health", "cost": 25000, "icon": "\ue548"},
	"dhuan": {"name": "SMOKE BOMB", "desc": "Cops blinded, grip broken", "cost": 100000, "icon": "\ue2bd"},
	"plate": {"name": "FAKE PLATE", "desc": "−2 stars in a car", "cost": 500000, "icon": "\ue870"},
	"chabi": {"name": "LOCKPICK", "desc": "Opens any lockup", "cost": 300000, "icon": "\ue0da"},
}

signal gang_beaten(index: int)
signal knocked_out   # Sheru fainted (hospital)

var fr
var gangs: Array = []
var cops: Array = []
var cop_cars: Array = []   # [{car, lights}] while Sheru drives with stars
var heat := 0.0          # WANTED 0..5 stars (gang fights cap 2; hitting police, wrecking police cars, jailbreaks go higher)
var roadblock := {}      # 5 stars: {cars, t}
var bag_open := false
var friend := {}         # BALLU: {node, ap, state: "locked" | "free" | "gone", cd, said}
var _cells: Array = []   # [{pos, bars}] HAWALAT cells 0 = Sheru, 1 = prisoner, 2 = Ballu
var _jail_insp := false  # jailed by Vikraal: no bribe
var _insp_said := false
var _rb_cd := 0.0
var _demo_on := false
var _demo_t := 0.0
var _demo_step := 0
var bust := 0.0          # 0..1: cops holding you; full = arrested
var jail_t := 0.0
var offer_t := 0.0       # "2× INAAM" ad button after beating a gang
var _calm := 0.0
var _spawn_cd := 0.0
var _blink := 0.0
var _cell := Vector3.ZERO
var _door := Vector3.ZERO


static func block_pos(b: Vector2i) -> Vector3:
	return Vector3(b.x * BLOCK, 0, b.y * BLOCK)


## Blocks this script builds on (freeroam leaves them empty).
static func special_blocks() -> Array:
	var l := [THANA_BLOCK]
	for g in GANGS:
		if g.has("block"):
			l.append(g["block"])
	return l


static func home_of(def: Dictionary) -> Vector3:
	return block_pos(def["block"]) if def.has("block") else load("res://scripts/villages.gd").HIDEOUT[def["rival"]]


## Gang index of a rival ("naag" / "bhalu"), -1 = none.
static func rival_index(who: String) -> int:
	for i in GANGS.size():
		if GANGS[i].get("rival", "-") == who:
			return i
	return -1


func setup(freeroam) -> void:
	fr = freeroam
	fr.player.punched.connect(_on_punch)
	for g in GANGS:
		_build_adda(g)
	_build_thana()
	fr.controls.button_pressed.connect(_on_btn)
	_demo_on = "--demo=police" in Game.args()
	if "--demo=dmg" in Game.args():   # G16 car damage check (scripts/dmg_demo.gd)
		var dd: Node = load("res://scripts/dmg_demo.gd").new()
		dd.set("fr", fr)
		add_child(dd)
	if "--demo=prod" in Game.args():   # release rules: money, guns, police, gangs (scripts/prod_check.gd)
		var pc: Node = load("res://scripts/prod_check.gd").new()
		pc.fr = fr
		add_child(pc)
	if "--demo=bases" in Game.args():   # rival villages: hideouts, garages, villagers, map (scripts/bases_check.gd)
		var bc: Node = load("res://scripts/bases_check.gd").new()
		bc.set("fr", fr)
		add_child(bc)
	_lock_friend(false)


# ---------------------------------------------------------------- build
func _build_adda(def: Dictionary) -> void:
	var c := home_of(def)
	Beast.part(self, Beast.box(Vector3(27, 0.06, 27)), Color(0.32, 0.29, 0.27), c + Vector3(0, 0.03, 0))
	fr._static_box(c + Vector3(0, 2.2, -11), Vector3(22, 4.4, 0.6), Color(0.5, 0.42, 0.36))
	fr._static_box(c + Vector3(-11, 2.2, -4), Vector3(0.6, 4.4, 14), Color(0.5, 0.42, 0.36))
	var tag := Label3D.new()   # graffiti (turf.gd rewrites it when Sheru takes the adda)
	tag.text = def["name"]
	tag.font_size = 200
	tag.outline_size = 24
	tag.modulate = Color(1, 0.3, 0.2)
	tag.position = c + Vector3(0, 2.4, -10.6)
	add_child(tag)
	# fire barrel in the middle
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.45
	barrel.bottom_radius = 0.45
	barrel.height = 1.1
	Beast.part(self, barrel, Color(0.25, 0.2, 0.18), c + Vector3(0, 0.55, 0), Vector3.ONE, Vector3.ZERO, 0.6, 0.4)
	var fire := CPUParticles3D.new()
	fire.amount = 30
	fire.lifetime = 0.7
	fire.position = c + Vector3(0, 1.2, 0)
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 0.3
	fire.direction = Vector3.UP
	fire.initial_velocity_min = 1.0
	fire.initial_velocity_max = 2.2
	fire.gravity = Vector3(0, 1, 0)
	var fm := SphereMesh.new()
	fm.radial_segments = 10   # phone budget
	fm.rings = 5
	fm.radius = 0.18
	fm.height = 0.36
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 0.55, 0.1)
	fm.material = mat
	fire.mesh = fm
	fire.scale_amount_curve = Curve.new()
	fire.scale_amount_curve.add_point(Vector2(0, 1))
	fire.scale_amount_curve.add_point(Vector2(1, 0))
	add_child(fire)
	var glow := OmniLight3D.new()
	glow.position = c + Vector3(0, 2, 0)
	glow.light_color = Color(1, 0.55, 0.2)
	glow.omni_range = 9.0
	add_child(glow)
	var g := {"def": def, "home": c, "members": [], "hostile": false, "respawn": 0.0, "tag": tag}
	if def.has("rival"):
		g["lazy"] = 0   # members made so far (_process)
	else:
		for i in 5:
			_spawn_member(g, i)
	gangs.append(g)


## A village crew: one model a frame once Sheru is near, asleep while he is far.
func _village_crew(g: Dictionary, p: Vector3) -> void:
	var near: bool = p.distance_to(g["home"]) < 220.0
	if g.has("lazy") and near:
		_spawn_member(g, g["lazy"])
		var m: Dictionary = g["members"][-1]
		if g["hostile"]:
			m["state"] = "chase"
		elif fr.turf and fr.turf.owned(gangs.find(g)):
			m["state"] = "down"
			m["node"].visible = false
		g["lazy"] += 1
		if g["lazy"] >= int(g["def"]["n"]):
			g.erase("lazy")
	if g.get("near", true) != near:
		g["near"] = near
		for m in g["members"]:
			m["node"].process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED


func _spawn_member(g: Dictionary, i: int) -> void:
	var boss := i == 0
	var n := Beast.glb(g["def"]["boss"] if boss else g["def"]["kind"])
	var ang: float = TAU * i / float(g["def"].get("n", 5)) + 0.3
	var home: Vector3 = g["home"] + Vector3(cos(ang), 0, sin(ang)) * 3.0
	n.position = home
	n.rotation.y = atan2(cos(ang), sin(ang))   # face the barrel
	if boss:
		n.scale = Vector3.ONE * 1.18
		var l := Label3D.new()
		l.text = "BOSS  •  " + g["def"]["name"]
		l.font_size = 48
		l.outline_size = 12
		l.modulate = Color(1, 0.35, 0.25)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position.y = 3.0
		n.add_child(l)
	add_child(n)
	var ap := Beast.anim(n)
	ap.play("talk" if i % 2 == 0 else "idle_casual")
	ap.seek(randf() * 2.0)
	if g["def"].has("rival"):
		for gi in n.find_children("*", "GeometryInstance3D", true, false):
			(gi as GeometryInstance3D).visibility_range_end = 180.0
	g["members"].append({"node": n, "ap": ap, "hp": (2.0 if boss else 1.0) * g["def"].get("hp", 1.0), "boss": boss, "home": home,
		"yaw": n.rotation.y, "state": "idle", "t": 0.0, "cd": randf()})


## Extra fighter for a turf war wave / counter-attack: spawns hostile (or waiting at the adda).
func spawn_fighter(g: Dictionary, kind: String, pos: Vector3, boss := false, hp := 1.0, waiting := false) -> Dictionary:
	var n := Beast.glb(kind)
	n.position = pos
	if boss:
		n.scale = Vector3.ONE * 1.3
	add_child(n)
	var ap := Beast.anim(n)
	ap.play("roar" if boss else "stand")
	var m := {"node": n, "ap": ap, "hp": hp * g["def"].get("hp", 1.0), "boss": boss, "home": pos, "yaw": 0.0,
		"state": "idle" if waiting else "chase", "t": 1.2 if boss else 0.0, "cd": 0.5 + randf(), "temp": true}
	g["members"].append(m)
	return m


## Remove the fallen extra fighters (keeps the scene light between waves).
func clear_temp(g: Dictionary, all := false) -> void:
	for m in g["members"].duplicate():
		if m.get("temp", false) and (all or m["state"] == "down"):
			m["node"].queue_free()
			g["members"].erase(m)


func _build_thana() -> void:
	var c := block_pos(THANA_BLOCK)
	Beast.part(self, Beast.box(Vector3(27, 0.06, 27)), Color(0.6, 0.6, 0.58), c + Vector3(0, 0.03, 0))
	fr._static_box(c + Vector3(0, 4, -7), Vector3(24, 8, 12), Color(0.92, 0.9, 0.84))
	Beast.part(self, Beast.box(Vector3(24.2, 1.0, 12.2)), BLUE, c + Vector3(0, 6.6, -7))
	Beast.part(self, Beast.box(Vector3(24.2, 0.4, 12.2)), Color(0.85, 0.1, 0.1), c + Vector3(0, 7.3, -7))
	_label(c + Vector3(0, 6.6, -0.85), "POLICE STATION", 230, Color.WHITE, false)
	_label(c + Vector3(0, 5.2, -0.85), "ROYAL HEIGHTS THANA", 90, Color(1, 0.85, 0.3), false)
	# compound wall (blue/white), gate gap at the front, boom barrier up, lamps
	var wc := Color(0.88, 0.88, 0.9)
	fr._static_box(c + Vector3(-13.3, 0.55, 0), Vector3(0.4, 1.1, 26.6), wc)
	fr._static_box(c + Vector3(13.3, 0.55, 0), Vector3(0.4, 1.1, 26.6), wc)
	fr._static_box(c + Vector3(0, 0.55, -13.3), Vector3(26.6, 1.1, 0.4), wc)
	fr._static_box(c + Vector3(-8.75, 0.55, 13.3), Vector3(9.5, 1.1, 0.4), wc)
	fr._static_box(c + Vector3(8.75, 0.55, 13.3), Vector3(9.5, 1.1, 0.4), wc)
	for x in [-13.3, 13.3]:
		Beast.part(self, Beast.box(Vector3(0.44, 0.18, 26.64)), BLUE, c + Vector3(x, 1.15, 0))
	for x in [-4.0, 4.0]:
		fr._static_box(c + Vector3(x, 1.0, 13.3), Vector3(0.7, 2.0, 0.7), BLUE)
		var lamp := OmniLight3D.new()
		lamp.position = c + Vector3(x, 2.6, 13.3)
		lamp.light_color = Color(1, 0.9, 0.7)
		lamp.omni_range = 8.0
		add_child(lamp)
	Beast.part(self, Beast.box(Vector3(0.12, 4.0, 0.12)), Color(0.9, 0.15, 0.1), c + Vector3(-3.7, 2.4, 13.3), Vector3.ONE, Vector3(0, 0, 0.12))
	# flag pole: police flag (blue, gold star)
	Beast.part(self, Beast.box(Vector3(0.12, 8, 0.12)), Color(0.85, 0.85, 0.85), c + Vector3(-11, 4, 10))
	Beast.part(self, Beast.box(Vector3(2.2, 1.3, 0.05)), Color(0.08, 0.12, 0.4), c + Vector3(-9.85, 7.3, 10))
	_label(c + Vector3(-9.85, 7.3, 10.04), "★", 120, Color(1, 0.8, 0.25), false)
	# HAWALAT: 3 cells (Sheru, a prisoner, Ballu), bars face the yard
	var wall := Color(0.75, 0.74, 0.7)
	fr._static_box(c + Vector3(0, 2, 1), Vector3(18, 4, 0.4), wall)
	for x in [-9.0, -3.0, 3.0, 9.0]:
		fr._static_box(c + Vector3(x, 2, 4), Vector3(0.4, 4, 6), wall)
	fr._static_box(c + Vector3(0, 4.1, 4), Vector3(18.4, 0.3, 6.4), wall)
	_label(c + Vector3(0, 4.7, 7.1), "HAWALAT", 110, Color(1, 0.85, 0.3), false)
	for k in 3:
		var cp := c + Vector3(-6 + k * 6, 0, 4)
		var bars := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(5.6, 4, 0.3)
		cs.shape = sh
		bars.add_child(cs)
		bars.position = cp + Vector3(0, 2, 3)
		add_child(bars)
		for j in 12:
			var bar := CylinderMesh.new()
			bar.top_radius = 0.05
			bar.bottom_radius = 0.05
			bar.height = 4.0
			Beast.part(bars, bar, Color(0.2, 0.2, 0.22), Vector3(-2.6 + j * 0.47, 0, 0), Vector3.ONE, Vector3.ZERO, 0.4, 0.8)
		Beast.part(bars, Beast.box(Vector3(0.3, 0.4, 0.2)), Color(0.7, 0.55, 0.2), Vector3(1.5, 0, 0.2), Vector3.ONE, Vector3.ZERO, 0.4, 0.8)   # padlock
		_cells.append({"pos": cp, "bars": bars, "home": bars.position})
	_cell = _cells[0]["pos"]
	_door = c + Vector3(0, 0, 10.5)
	var pr := Beast.glb("hyena")   # a prisoner, for life
	if pr:
		pr.position = _cells[1]["pos"]
		add_child(pr)
		Beast.anim(pr).play("talk")
	# front desk + HAWALDAR (bribes go here)
	fr._static_box(c + Vector3(11, 0.55, 4), Vector3(1.0, 1.1, 2.6), Color(0.4, 0.26, 0.16))
	var h := _cop_model("jackal")
	if h:
		h.position = c + Vector3(12.0, 0, 4)
		h.rotation.y = -PI / 2
		add_child(h)
		Beast.anim(h).play("idle_casual")
		_label(Vector3(0, 2.9, 0), "HAWALDAR", 40, Color(0.5, 0.7, 1), true, h)
	# WANTED board with Sheru's face
	fr._static_box(c + Vector3(-11.5, 1.6, 3.5), Vector3(0.2, 2.4, 2.6), Color(0.35, 0.24, 0.15))
	var tex = load("res://assets/ui/portraits/sheru.png") if ResourceLoader.exists("res://assets/ui/portraits/sheru.png") else null
	if tex:
		var sp := Sprite3D.new()
		sp.texture = tex
		sp.pixel_size = 1.3 / tex.get_width()
		sp.position = c + Vector3(-11.38, 1.9, 3.5)
		sp.rotation.y = PI / 2
		add_child(sp)
	var wl := _label(c + Vector3(-11.38, 2.75, 3.5), "WANTED", 60, Color(0.9, 0.1, 0.1), false)
	wl.rotation.y = PI / 2
	var wl2 := _label(c + Vector3(-11.38, 0.95, 3.5), "₹50 LAKH", 44, Color(0.1, 0.1, 0.1), false)
	wl2.rotation.y = PI / 2
	wl2.outline_size = 0
	for k in 2:   # parked police cars
		var pc: Node3D = load("res://assets/world/cars/traffic_police.glb").instantiate()
		pc.position = c + Vector3(-10.8 + k * 21.6, 0, 9.2)
		add_child(pc)


func _label(pos: Vector3, text: String, size: int, col: Color, bill := true, parent: Node = self) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = maxi(8, size / 9)
	l.modulate = col
	if bill:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	parent.add_child(l)
	return l


## Jackal in police blue: cap + siren lights on the shoulders (lights returned in meta "lights").
func _cop_model(kind: String, insp := false) -> Node3D:
	var n := Beast.glb(kind)
	if n == null:
		return null
	var cap := CylinderMesh.new()
	cap.top_radius = 0.3 if insp else 0.26
	cap.bottom_radius = 0.3
	cap.height = 0.16
	Beast.part(n, cap, Color(0.45, 0.05, 0.05) if insp else Color(0.08, 0.12, 0.35), Vector3(0, 2.45 if insp else 2.38, 0))
	return n


# ---------------------------------------------------------------- loop
func _process(delta: float) -> void:
	if fr == null:
		return
	if _demo_on:
		_demo(delta)
	_friend_tick(delta)
	if jail_t > 0.0:
		jail_t -= delta
		fr.player.health = minf(1.0, fr.player.health + delta * 0.03)   # rest in the cell
		if jail_t <= 0.0:
			_release()
		_hud()
		return
	var ws = _wasted()
	if ws and ws.busy:   # WASTED / BUSTED screen playing: world on hold
		_hud()
		return
	offer_t = maxf(0.0, offer_t - delta)
	var p: Vector3 = fr.car.global_position if fr.driving else fr.player.global_position
	var fighting := false
	for g in gangs:
		if g["def"].has("rival"):
			_village_crew(g, p)
		if g["respawn"] > 0.0:
			g["respawn"] -= delta
			if g["respawn"] <= 0.0:
				_reset_gang(g)
		for m in g["members"]:
			_member(g, m, p, delta)
		fighting = fighting or g["hostile"]
	_police(p, delta, fighting)
	if not fighting and cops.is_empty():
		fr.player.health = minf(1.0, fr.player.health + delta * 0.03)
	_hud()


func _hud() -> void:
	fr.controls.wanted = heat
	fr.controls.bust = bust
	fr.controls.evading = heat > 0.0 and hiding()
	fr.controls.jail_left = jail_t
	fr.controls.offer_t = offer_t
	fr.controls.hunter = INSP if not _insp().is_empty() else ""
	fr.controls.police_pills = _pills()
	fr.controls.bag_open = bag_open
	var ws = _wasted()
	fr.controls.hide_context = ws != null and ws.busy
	if bag_open:
		fr.controls.bag_items = _bag_items()


func _play(m: Dictionary, clip: String) -> void:
	var ap: AnimationPlayer = m["ap"]
	if ap and ap.current_animation != clip and ap.has_animation(clip):
		ap.play(clip, 0.15)
		ap.speed_scale = 1.0


func _face(n: Node3D, to: Vector3, delta: float) -> void:
	n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 10.0))


func _member(g: Dictionary, m: Dictionary, p: Vector3, delta: float) -> void:
	var n: Node3D = m["node"]
	m["t"] -= delta
	m["cd"] -= delta
	if m["state"] == "down":
		return
	# run over by Sheru's car: down at once (and that is very public)
	if fr.driving and absf(fr.car.speed) > 8.0 and n.position.distance_to(p) < 2.4:
		_damage(g, m, 9.0, -fr.car.global_transform.basis.z * 3.0)
		return
	if m["state"] == "hit":
		if m["t"] <= 0.0:
			m["state"] = "chase" if g["hostile"] else "idle"
		return
	if m["state"] == "chase":
		if n.position.distance_to(g["home"]) > 70.0:   # too far from the adda: give up
			m["state"] = "back"
			return
		var ally: Node3D = fr.sena.ally_near(n.position, n.position.distance_to(p)) if fr.sena else null   # a guard / sena fighter is closer: go for him
		var to := (ally.global_position if ally else p) - n.position
		to.y = 0.0
		var d := to.length()
		_face(n, to, delta)
		if m["t"] > 0.0:   # mid-punch
			return
		if ally == null and d > 5.0 and fr.guns and fr.guns.threat(n):   # a gun is on him: he runs for cover, or comes on in a zigzag
			m["cv_t"] = m.get("cv_t", 0.0) - delta
			if m["cv_t"] <= 0.0:
				m["cv_t"] = randf_range(1.8, 3.2)
				m["cv"] = _cover(n.position, p) if randf() < 0.65 else Vector3.INF
			if m["cv"] != Vector3.INF:
				var go: Vector3 = m["cv"] - n.position
				go.y = 0.0
				if go.length() > 0.25:
					_face(n, go, delta)
					n.position += go.normalized() * minf(GANG_SPEED * delta, go.length())
					Beast.gait(m["ap"], GANG_SPEED)
				else:
					_play(m, "stand")
				return
			to = to.rotated(Vector3.UP, sin(m["cv_t"] * 4.0) * 0.8)
		if d > 1.5:
			if fr.stand(n, n.position + to / d * minf(GANG_SPEED * delta, d - 1.4), delta):
				Beast.gait(m["ap"], GANG_SPEED)
			else:
				_play(m, "stand")
		elif m["cd"] <= 0.0 and (ally != null or not fr.driving):
			m["cd"] = 1.0 + randf() * 0.7
			m["t"] = 0.55
			_play(m, "punch1" if randf() < 0.5 else ("kick" if m["boss"] else "punch2"))
			get_tree().create_timer(0.25).timeout.connect(func():
				if m["state"] != "chase":
					return
				if ally != null:
					if is_instance_valid(ally) and n.position.distance_to(ally.global_position) < 2.2:
						fr.sena.ally_hit(ally)
				elif n.position.distance_to(fr.player.global_position) < 2.2:
					_hurt((0.09 if m["boss"] else 0.05) * g["def"].get("dmg", 1.0)))
		else:
			_play(m, "stand")
	elif m["state"] == "back":
		var to: Vector3 = m["home"] - n.position
		to.y = 0.0
		if to.length() < 0.3:
			m["state"] = "idle"
			n.rotation.y = m["yaw"]
			_play(m, "idle_casual")
		else:
			_face(n, to, delta)
			n.position += to.normalized() * minf(3.0 * delta, to.length())
			Beast.gait(m["ap"], 3.0)


## Nearest spot (3-7 m) where something solid stands between him and Sheru; INF = none.
func _cover(at: Vector3, from: Vector3) -> Vector3:
	var sp: PhysicsDirectSpaceState3D = fr.get_world_3d().direct_space_state
	for r in [3.0, 5.0, 7.0]:
		for i in 8:
			var c: Vector3 = at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * r
			if c.distance_to(from) < 5.0:
				continue
			var hid := sp.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.5, c + Vector3.UP * 1.0, 1, [fr.player.get_rid()]))
			if hid.is_empty() or hid["position"].distance_to(c) > 6.0:
				continue
			var way := sp.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, c + Vector3.UP * 1.0, 1))
			if way.is_empty():
				return c
	return Vector3.INF


func _on_punch(hit_pos: Vector3, fwd: Vector3) -> void:
	_hit_area(hit_pos, 1.9, 0.34, fwd)


## Dahaad shockwave: knocks everyone near Sheru back.
func on_roar(origin: Vector3) -> void:
	for g in gangs:
		for m in g["members"]:
			var d: Vector3 = m["node"].position - origin
			d.y = 0.0
			if m["state"] != "down" and d.length() < 9.0:
				_damage(g, m, 0.5, d.normalized() * 2.5)
	for c in cops:
		var d: Vector3 = c["node"].position - origin
		if d.length() < 9.0:
			_knock_cop(c)


func _hit_area(at: Vector3, r: float, dmg: float, fwd: Vector3) -> void:
	var flat := Vector3(at.x, 0, at.z)
	for g in gangs:
		for m in g["members"]:
			if m["state"] != "down" and m["node"].position.distance_to(flat) < r:
				_damage(g, m, dmg, fwd)
	for c in cops:
		if c["node"].position.distance_to(flat) < r:
			_knock_cop(c)


## public = false: Sheru's crew landed it (sena.gd): nobody calls the police on them.
func _damage(g: Dictionary, m: Dictionary, dmg: float, push: Vector3, public := true) -> void:
	var n: Node3D = m["node"]
	push.y = 0.0
	m["hp"] -= dmg
	n.position += push * 0.6
	fr.rig.shake = maxf(fr.rig.shake, 0.12)
	Audio.sfx("hit_heavy" if dmg > 0.45 else "hit_light", -2.0)
	if public and not g.has("war"):
		add_heat(0.15, 2.0)   # fighting in public: someone calls the police (gang fights cap at 2 stars)
	_calm = 0.0
	if not g["hostile"]:
		g["hostile"] = true
		fr.controls.notify("YOU PICKED A FIGHT WITH THE %s!" % g["def"]["name"], 2.0)
		Audio.voice("gang_panga")
		Cloud.track("gang_fights")
		for o in g["members"]:
			if o["state"] != "down":
				o["state"] = "chase"
	if m["hp"] <= 0.0:
		m["state"] = "down"
		(m["ap"] as AnimationPlayer).play("knockdown", 0.1)
		(m["ap"] as AnimationPlayer).queue("ko")
		for o in g["members"]:
			if o["state"] != "down":
				return
		_gang_beaten(g)
	else:
		m["state"] = "hit"
		m["t"] = 0.45
		_play(m, "hit_heavy" if dmg > 0.45 else "hit_light")


func _gang_beaten(g: Dictionary) -> void:
	if fr.turf and fr.turf.on_gang_down(g):   # turf war wave / defence handled there
		return
	g["hostile"] = false
	g["respawn"] = 180.0
	gang_beaten.emit(gangs.find(g))
	fr.money += REWARD
	fr.controls.notify("%s DEFEATED!  +₹2,50,000" % g["def"]["name"], 3.0)
	Audio.sfx("coin", 0.0)
	Audio.voice("gang_khatam")
	Cloud.track("gangs_beaten")
	offer_t = 10.0


## Rewarded ad on the "2× INAAM" button: pay the gang reward again.
func double_reward() -> void:
	offer_t = 0.0
	Ads.show_rewarded(func():
		fr.money += REWARD
		fr.controls.notify("REWARD DOUBLED!  +₹5,00,000", 2.5)
		Audio.sfx("coin", 0.0))


## A story step needs this gang standing: a beaten one, or one whose hideout Sheru owns, comes back for it
## (before this the step could never end once the hideout was taken).
func story_gang(i: int) -> void:
	if i < 0 or gangs[i].has("war"):
		return
	for m in gangs[i]["members"]:
		if m["state"] != "down":
			return
	_reset_gang(gangs[i], true)


func _reset_gang(g: Dictionary, story := false) -> void:
	clear_temp(g, true)
	g["respawn"] = 0.0
	if not story and fr.turf and fr.turf.owned(gangs.find(g)):   # Sheru's adda now: the gang is gone from here
		for m in g["members"]:
			m["state"] = "down"
			m["node"].visible = false
		return
	g["hostile"] = false
	for m in g["members"]:
		m["hp"] = (2.0 if m["boss"] else 1.0) * g["def"].get("hp", 1.0)
		m["state"] = "idle"
		m["node"].position = m["home"]
		m["node"].rotation.y = m["yaw"]
		m["node"].visible = true
		_play(m, "idle_casual")


func _calm_gangs() -> void:
	for g in gangs:
		if g["hostile"]:
			g["hostile"] = false
			g["respawn"] = 60.0   # the knocked-down ones get back up later
			for m in g["members"]:
				if m["state"] != "down":
					m["state"] = "back"


func _hurt(amount: float) -> void:
	if fr.driving or jail_t > 0.0:
		return
	fr.player.health -= amount
	fr.rig.shake = maxf(fr.rig.shake, 0.18)
	Audio.sfx("hit_light", -3.0)
	if fr.player.health <= 0.0:
		fr.player.health = 0.01
		_clear_roadblock()
		_relock_friend()
		bag_open = false
		var w = _wasted()   # G10 wasted.gd: shared WASTED / BUSTED screen
		if w:
			w.wasted()   # false = already playing: don't stack the fallback on top of it
			return
		fr.player.health = 1.0
		fr.money -= 50000
		heat = 0.0
		bust = 0.0
		_clear_cops()
		_calm_gangs()
		fr.player.global_position = Vector3(0, 1, 10)
		fr.player.reset_physics_interpolation()
		fr.controls.notify("KNOCKED OUT!  Hospital bill ₹50,000", 3.0)
		knocked_out.emit()


# ---------------------------------------------------------------- police
## Raise WANTED by `amount`, never above `cap` (never lowers it). guns.gd calls this too.
func add_heat(amount: float, cap := MAX_HEAT) -> void:
	if heat < cap:
		heat = minf(cap, heat + amount)
	_calm = 0.0
	_unseen = 0.0   # a new crime: they know where he is
	_seen_at = fr.car.global_position if fr.driving else fr.player.global_position
	if cops.is_empty() and cop_cars.is_empty():
		_alert = 5.0   # someone phoned: the first patrol is on its way


## Same as a punch landing at `pos` (gangs + cops in `r`). guns.gd bullets go through player.punched instead.
func hit_at(pos: Vector3, r: float, dmg: float, dir: Vector3) -> void:
	_hit_area(pos, r, dmg, dir)


## The Inspector, on foot (cops) or in his car (cop_cars); {} if he isn't out.
func _insp() -> Dictionary:
	for c in cops:
		if c.get("insp", false):
			return c
	for cc in cop_cars:
		if cc.get("insp", false):
			return cc
	return {}


const SIGHT_FOOT := 38.0
const SIGHT_CAR := 65.0
var _unseen := 0.0            # seconds since any police last saw Sheru
var _seen_at := Vector3.ZERO  # where that was: that's where they go and look
var _look_t := 0.0
var _alert := 0.0
var _search: Node3D = null    # the police cars' target while they are searching


## True when no police have eyes on him (stars blink on the HUD).
func hiding() -> bool:
	return _unseen > 1.5


## Is a wall / building / hill between this policeman and Sheru?
func _sees(eye: Vector3, p: Vector3, sight: float, own: Array) -> bool:
	var d := eye.distance_to(p)
	if d > sight:
		return false
	if d < 5.0:
		return true
	own.append(fr.player.get_rid())
	if fr.driving:
		own.append(fr.car.get_rid())
	return fr.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye + Vector3.UP * 1.7, p + Vector3.UP * 1.2, 1, own)).is_empty()


func _watch(p: Vector3, delta: float) -> void:
	_unseen += delta
	_look_t -= delta
	if _look_t > 0.0:
		return
	_look_t = 0.25
	for c in cops:
		if c["t"] <= 0.0 and _sees(c["node"].global_position, p, SIGHT_FOOT, []):
			_unseen = 0.0
	for cc in cop_cars:
		if not cc["car"].wrecked and _sees(cc["car"].global_position, p, SIGHT_CAR, [cc["car"].get_rid()]):
			_unseen = 0.0
	if _unseen < 1.5:
		_seen_at = p


func lose_police() -> void:
	heat = 0.0
	bust = 0.0
	_clear_cops()
	_clear_roadblock()
	fr.controls.notify("YOU LOST THE POLICE", 2.0)
	Cloud.ga("police_lost")


func _police(p: Vector3, delta: float, fighting: bool) -> void:
	if heat > 0.0:
		_watch(p, delta)
	_alert -= delta
	var fresh := _unseen < 0.6 or _alert > 0.0   # no new policemen out of thin air once he has slipped away
	_spawn_cd -= delta
	_blink += delta
	var stars := int(ceil(heat))
	var want := mini(stars * 2, MAX_FOOT_COPS) if not fr.driving else 0   # foot cops; cars below
	# 4+ stars: INSPECTOR VIKRAAL joins the hunt (on foot or in his black SUV)
	var ins := _insp()
	if not ins.is_empty() and ins.has("node") and fr.driving and ins["node"].position.distance_to(p) > 90.0:
		_drop_insp()   # left on foot behind us: he comes back in his car
		ins = {}
	if heat >= 4.0 and ins.is_empty() and _spawn_cd <= 0.0 and fresh:
		if fr.driving:
			_spawn_cop_car(true)
		else:
			_spawn_cop(p, true)
		_spawn_cd = 2.0
	elif heat < 3.5 and not ins.is_empty():
		_drop_insp()
	var foot := cops.filter(func(c): return not c.get("insp", false)).size()
	if foot < want and _spawn_cd <= 0.0 and fresh:   # after the Inspector check, so he isn't starved of spawn slots
		_spawn_cop(p)
		_spawn_cd = 1.2
	var holding := 0
	for c in cops:
		var n: Node3D = c["node"]
		c["lights"][0].visible = fmod(_blink, 0.5) < 0.25
		c["lights"][1].visible = not c["lights"][0].visible
		c["t"] -= delta
		c["cd"] -= delta
		c["atk"] -= delta
		var to := (_seen_at if hiding() else p) - n.position
		to.y = 0.0
		var d := to.length()
		c["tag"].visible = d > 8.0   # up close the name tag fills the camera and reads like HUD text
		if c["t"] > 0.0:   # knocked down / blinded by smoke
			if c["t"] < 1.2 and c["ap"].current_animation == "ko":
				_play(c, "getup")
			continue
		c["angry"] = maxf(0.0, c.get("angry", 0.0) - delta)
		if fr.react.under_car(n.position):   # run over a cop: very bad idea
			_knock_cop(c, true, 6.0)
			fr.react.throw(n, -fr.car.global_transform.basis.z, 3.0)
			fr.car.speed *= 0.93
			continue
		fr.stand(n, n.position, delta)
		_face(n, to, delta)
		if c["atk"] > 0.0:   # mid-swing
			continue
		var al: Node3D = fr.sena.ally_near(n.position, d) if fr.sena and not fr.driving else null
		if al and al.global_position.distance_to(n.position) < 2.4:   # a bodyguard in his way: lathi for him, Sheru is not held
			_face(n, al.global_position - n.position, delta)
			if c["cd"] <= 0.0:
				c["cd"] = 1.0 if c["insp"] else 1.5 + randf() * 0.6
				c["atk"] = 0.5
				_play(c, "punch1" if randf() < 0.6 else "kick")
				fr.sena.ally_hit(al)
			else:
				_play(c, "block")
			continue
		if hiding() and d < 3.0:   # lost him: look around where he was last seen
			_play(c, "idle_casual")
			n.rotation.y += sin(_blink * 1.5) * delta * 2.0
			continue
		if d > 1.4:
			if d > 90.0:   # left far behind (Sheru drove off): this one gives up the chase
				continue
			if fr.stand(n, n.position + to / d * minf((8.6 if c["insp"] else COP_SPEED) * delta, d - 1.3), delta):
				Beast.gait(c["ap"], 8.6 if c["insp"] else COP_SPEED)
			else:   # deep water: he shouts from the bank
				_play(c, "idle_casual")
		elif not fr.driving:
			holding += 2 if c["insp"] else 1
			if (heat >= 3.0 or c["insp"] or c["angry"] > 0.0) and c["cd"] <= 0.0:   # 3+ stars: the lathi comes out
				c["cd"] = 1.1 if c["insp"] else 1.6 + randf() * 0.6
				c["atk"] = 0.5
				_play(c, "punch1" if randf() < 0.6 else "kick")
				_hurt(0.1 if c["insp"] else 0.035)
				if c["insp"] and randf() < 0.3:
					_insp_say()
			else:
				_play(c, "block")
	# police cars: only while Sheru is driving with stars; box him in at low speed = arrest
	var want_cars := mini(stars, 3) if fr.driving else 0
	var n_cars := cop_cars.filter(func(cc): return not cc.get("insp", false)).size()
	if n_cars < want_cars and _spawn_cd <= 0.0 and fresh:
		_spawn_cop_car()
		_spawn_cd = 2.0
	var near_car := 1e9
	for cc in cop_cars.duplicate():
		var c: CharacterBody3D = cc["car"]
		if c.wrecked:   # wrecked: the wreck burns out; Sheru's doing (close by) = one more star
			cop_cars.erase(cc)
			if c.global_position.distance_to(p) < 15.0:
				add_heat(1.0)
				fr.controls.notify("VIKRAAL'S CAR IS SMOKE!  He'll be back" if cc.get("insp", false) else "POLICE CAR WRECKED!  +★", 2.2)
			elif cc.get("insp", false):
				fr.controls.notify("VIKRAAL CRASHED!  He'll be back", 2.0)
			get_tree().create_timer(12.0).timeout.connect(func():
				if is_instance_valid(c):
					c.queue_free())
			continue
		if c.global_position.distance_to(p) > 200.0:   # stuck or lost: a fresh car comes from behind
			c.queue_free()
			cop_cars.erase(cc)
			continue
		cc["lights"][0].visible = fmod(_blink, 0.4) < 0.2
		cc["lights"][1].visible = not cc["lights"][0].visible
		if _search == null:
			_search = Node3D.new()
			add_child(_search)
		_search.global_position = _seen_at
		c.chase = _search if hiding() else (fr.car if fr.driving else fr.player)
		var d := c.global_position.distance_to(p)
		near_car = minf(near_car, d)
		if fr.driving and d < 7.0 and absf(fr.car.speed) < 6.0:
			holding += 1
	_roadblock_tick(p, delta)
	if holding > 0 and jail_t <= 0.0:
		bust += delta * 0.4 * holding
		if bust >= 1.0:
			_arrest()
			return
	elif near_car > 10.0:
		bust = maxf(0.0, bust - delta * 0.6)
	if heat > 0.0:
		if _unseen > 4.0 and not fighting:   # out of sight: 1-3 stars go in ~4 s each, 4-5 in ~7 s each
			heat = maxf(0.0, heat - delta * (0.25 if heat <= 3.0 else 0.14))
			if heat <= 0.0:
				lose_police()
		else:
			_calm = 0.0


func _siren(parent: Node3D, y: float, r: float, dx: float) -> Array:
	var lights := []
	for k in 2:
		var s := SphereMesh.new()
		s.radial_segments = 10   # phone budget
		s.rings = 5
		s.radius = r
		s.height = r * 2.0
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1, 0.1, 0.1) if k == 0 else Color(0.2, 0.4, 1)
		s.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = s
		mi.position = Vector3(-dx + k * dx * 2.0, y, 0)
		parent.add_child(mi)
		lights.append(mi)
	return lights


func _spawn_cop(p: Vector3, insp := false) -> void:
	var n := _cop_model("leopard" if insp else "jackal", insp)
	if n == null:
		return
	if insp:
		n.scale = Vector3.ONE * 1.2
	var a := randf() * TAU
	n.position = Vector3(p.x, p.y, p.z) + Vector3(cos(a), 0, sin(a)) * (24.0 if insp else 30.0)
	var by := Vector3.INF   # Sheru already has a lead: help comes to where the police are, not in front of his nose
	for c in cops:
		if by == Vector3.INF or c["node"].position.distance_to(p) < by.distance_to(p):
			by = c["node"].position
	if by != Vector3.INF and by.distance_to(p) > 24.0:
		n.position = by + Vector3(cos(a), 0, sin(a)) * 3.0
	var lights := _siren(n, 2.55 if insp else 2.5, 0.09, 0.12)
	var tag := _label(Vector3(0, 3.0, 0), INSP if insp else "POLICE", 52 if insp else 44, Color(1, 0.3, 0.25) if insp else Color(0.5, 0.7, 1), true, n)
	add_child(n)
	cops.append({"node": n, "ap": Beast.anim(n), "t": 0.0, "cd": 0.0, "atk": 0.0, "lights": lights, "insp": insp, "hp": 3, "tag": tag})
	if insp:
		_insp_arrive()
	elif cops.size() == 1:
		fr.controls.notify("POLICE!  Run or go to jail", 2.5)
		Audio.voice("cop_ruk")


func _spawn_cop_car(insp := false) -> void:
	var c := CharacterBody3D.new()
	c.set_script(load("res://scripts/car.gd"))
	c.kind = "suv" if insp else "traffic_police"
	if insp:
		c.chase_top = 52.0   # Vikraal drives like a maniac
	var back: Vector3 = fr.car.global_transform.basis.z
	var at: Vector3 = fr.car.global_position + back * 60.0
	at.x = fr.controls._nearest_road(at.x) if absf(back.x) < 0.5 else at.x   # put it on the road behind us
	at.z = fr.controls._nearest_road(at.z) if absf(back.z) < 0.5 else at.z
	c.position = Vector3(at.x, fr.car.global_position.y + 0.6, at.z)
	c.chase = fr.car
	fr.add_child(c)
	c.look_at(fr.car.global_position, Vector3.UP)
	c.rotation.x = 0.0
	c.rotation.z = 0.0
	var lights := _siren(c, 1.75 if not insp else 2.0, 0.2, 0.35)
	if insp:
		_label(Vector3(0, 3.2, 0), INSP, 60, Color(1, 0.3, 0.25), true, c)
	fr.rig.exclude(c)
	cop_cars.append({"car": c, "lights": lights, "insp": insp})
	if insp:
		_insp_arrive()
	elif cop_cars.size() == 1:
		fr.controls.notify("POLICE CAR ON YOUR TAIL!", 2.0)
		Audio.voice("cop_ruk")


const INSP_LINES := [
	"Run, lion, run. This city has one law... mine.",
	"Is that all? My grandmother hits harder.",
	"Keep your money, Sheru. I want your mane on my wall.",
	"Nobody escapes Vikraal. Nobody.",
	"Your father's name won't save you today.",
]


const INSP_VO := ["pol_vik_arrive", "pol_vik_taunt_1", "pol_vik_nobribe", "pol_vik_taunt_2", "pol_vik_taunt_3"]   # G15 Hindi VO ids (skipped until the files exist)


func _insp_say(i := -1) -> void:
	if i < 0:
		i = [1, 3, 4][randi() % 3]   # random taunt
	_say(INSP, INSP_LINES[i], 3.0, INSP_VO[i])


## Subtitle + its voice clip (Audio skips a missing file).
func _say(who: String, text: String, secs: float, vo: String, at := Vector3.INF) -> void:
	fr.controls.subtitle(who, text, secs, at)
	Audio.voice(vo, false)


func _insp_arrive() -> void:
	fr.controls.banner(INSP, "★★★★  NO BRIBES  •  RUN", 3.0, 2)
	if not _insp_said:
		_insp_said = true
		_insp_say(0)
	if not Audio.voice_playing():   # his own line (once the VO exists) wins over the generic bark
		Audio.voice("cop_ruk")
	Audio.sfx("hit_heavy", -2.0)
	fr.rig.shake = maxf(fr.rig.shake, 0.2)


func _drop_insp() -> void:
	for c in cops.duplicate():
		if c.get("insp", false):
			c["node"].queue_free()
			cops.erase(c)
	for cc in cop_cars.duplicate():
		if cc.get("insp", false):
			cc["car"].queue_free()
			cop_cars.erase(cc)


## mine = false: the bodyguards did it, no extra star. secs: how long he stays down.
func _knock_cop(c: Dictionary, mine := true, secs := 2.5) -> void:
	if c["t"] > 0.0:
		return
	c["atk"] = 0.0
	if c["insp"]:
		c["hp"] -= 1
		if c["hp"] <= 0:
			c["hp"] = 3
			c["t"] = 15.0   # down for a while, then he's back
			fr.controls.notify("VIKRAAL IS DOWN!  ...for now", 2.5)
		else:
			c["t"] = 1.6
			_insp_say(1)
	else:
		c["t"] = secs
	(c["ap"] as AnimationPlayer).play("knockdown", 0.1)
	if c["t"] > 4.0:
		(c["ap"] as AnimationPlayer).queue("ko")
	else:
		(c["ap"] as AnimationPlayer).queue("getup")
	if mine:
		c["angry"] = 25.0   # and he hits back when he is up
		add_heat(1.0)   # hitting police: big trouble
	Audio.sfx("hit_heavy", -2.0)


func _clear_cops() -> void:
	for c in cops:
		c["node"].queue_free()
	cops.clear()
	for cc in cop_cars:
		cc["car"].queue_free()
	cop_cars.clear()


# ---- 5 stars: roadblocks across the road ahead (city grid only)
func _roadblock_tick(p: Vector3, delta: float) -> void:
	if not roadblock.is_empty():
		roadblock["t"] -= delta
		if roadblock["t"] <= 0.0 or roadblock["at"].distance_to(p) > 250.0 or heat < 4.5:
			_clear_roadblock()
			return
		for l in roadblock["lights"]:
			l[0].visible = fmod(_blink, 0.4) < 0.2
			l[1].visible = not l[0].visible
		return
	_rb_cd -= delta
	if heat < 4.5 or not fr.driving or _rb_cd > 0.0:
		return
	_rb_cd = 20.0
	var fwd: Vector3 = -fr.car.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.5:
		return
	fwd = fwd.normalized()
	var at: Vector3 = fr.car.global_position + fwd * 110.0
	if absf(at.x) > 300.0 or absf(at.z) > 300.0:   # ponytail: city grid only; off-grid roads have no snap helper
		return
	var along_x := absf(fwd.x) > absf(fwd.z)
	if along_x:
		at.z = fr.controls._nearest_road(at.z)
	else:
		at.x = fr.controls._nearest_road(at.x)
	var side := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
	var rb := {"cars": [], "lights": [], "t": 40.0, "at": at}
	for k in [-1.0, 1.0]:
		var c := CharacterBody3D.new()
		c.set_script(load("res://scripts/car.gd"))
		c.kind = "traffic_police"
		c.position = at + side * 2.6 * k + Vector3(0, 0.6, 0)
		c.rotation.y = 0.0 if along_x else PI / 2   # parked across the road
		fr.add_child(c)
		fr.rig.exclude(c)
		rb["cars"].append(c)
		rb["lights"].append(_siren(c, 1.75, 0.2, 0.35))
	roadblock = rb
	fr.controls.notify("ROADBLOCK AHEAD!", 2.0, 2)


func _clear_roadblock() -> void:
	for c in roadblock.get("cars", []):
		if is_instance_valid(c):
			c.queue_free()
	roadblock = {}


# ---- arrest, lockup, bribes
func _arrest() -> void:
	if fr.driving:
		fr._exit_car()
	if fr.driving:   # in the air / at sea: they can't pull him out
		bust = 0.6
		return
	_jail_insp = not _insp().is_empty() or heat >= 4.0
	bust = 0.0
	var w = _wasted()
	if w:   # shared WASTED / BUSTED screen (wasted.gd): lock up while the screen is black
		if not w.busy:
			w.screen("BUSTED", "Fine %s" % _money_txt(FINE * (5 if _jail_insp else 1)), _lock_up)
		return
	_lock_up()


func _wasted():
	return fr.story.get("wasted") if fr.story else null


func _lock_up() -> void:
	var fine := FINE * (5 if _jail_insp else 1)
	bust = 0.0
	heat = 0.0
	bag_open = false
	_clear_cops()
	_clear_roadblock()
	_calm_gangs()
	_relock_friend()
	fr.player.global_position = _cell + Vector3(0, 0.6, 0)
	fr.player.reset_physics_interpolation()
	fr.money -= fine
	jail_t = JAIL_SECS * (2.0 if _jail_insp else 1.0)
	fr.controls.show_mission("LOCKUP", "POLICE STATION", "%d second sentence  •  BAIL = watch an ad" % int(jail_t))
	fr.controls.centre_clear()
	fr.controls.notify("BUSTED!  Fine %s" % _money_txt(fine), 3.0, 3)
	if _jail_insp:
		_say(INSP, "Lock him up. No food. And no bribes, not in MY thana.", 3.5, "pol_vik_lockup")
	Audio.voice("cop_pakda")
	Cloud.track("arrests")
	Audio.sfx("hit_heavy", 0.0)


## Rewarded ad on the "JAMANAT" button: out of the lockup now.
func bail() -> void:
	Ads.show_rewarded(func(): jail_t = 0.01)


func _release() -> void:
	jail_t = 0.0
	_jail_insp = false
	fr.player.global_position = _door + Vector3(0, 0.6, 0)
	fr.player.reset_physics_interpolation()
	fr.controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", fr._next_hint())
	fr.controls.notify("FREE!  Try to behave... a little", 2.5)
	Audio.voice("cop_azaad")


func _bribe_cost() -> int:
	return BRIBE_PER_STAR * maxi(1, int(ceil(heat)))


static func _money_txt(n: int) -> String:
	if n >= 10000000:
		return "₹%s Cr" % str(snappedf(n / 10000000.0, 0.1)).trim_suffix(".0")
	if n >= 100000:
		return "₹%d L" % (n / 100000)
	return "₹%d K" % (n / 1000)


func _pay(cost: int) -> bool:
	if fr.money < cost:
		fr.controls.notify("NOT ENOUGH CASH  (%s)" % _money_txt(cost), 2.0)
		return false
	fr.money -= cost
	Audio.sfx("coin", 0.0)
	return true


func _cop_near(r: float) -> bool:
	var p: Vector3 = fr.car.global_position if fr.driving else fr.player.global_position
	for c in cops:
		if c["node"].position.distance_to(p) < r:
			return true
	for cc in cop_cars:
		if cc["car"].global_position.distance_to(p) < r:
			return true
	return false


## RISHWAT: the cops on you take chai-paani and forget your face (≤ 3 stars, never Vikraal).
func _bribe() -> void:
	if not _insp().is_empty() or heat > 3.0:
		_insp_say(2)
		fr.controls.notify("VIKRAAL TAKES NO BRIBES.  RUN!", 2.0)
		return
	if heat <= 0.0 or not _pay(_bribe_cost()):
		return
	heat = 0.0
	bust = 0.0
	_clear_cops()
	_say("HAWALDAR", "Chai-paani ho gaya... we never saw you, Sheru.", 3.0, "pol_haw_bribe_%d" % (1 + randi() % 2), fr.player.global_position)
	fr.controls.notify("BRIBE PAID  •  STARS GONE", 2.5)


## Situation buttons for the HUD pill bar: [id, icon, label, hot].
func _pills() -> Array:
	var l := []
	if jail_t > 0.0:
		if not _jail_insp:
			l.append(["jail_bribe", "", "BRIBE %s" % _money_txt(JAIL_BRIBE), true])
		if _count("chabi") > 0:
			l.append(["jail_pick", "", "LOCKPICK", true])
		return l
	if heat > 0.0 and heat <= 3.0 and _insp().is_empty() and (bust > 0.0 or _cop_near(14.0)):
		l.append(["bribe", "", "BRIBE %s" % _money_txt(_bribe_cost()), true])
	if _at_friend_cell():
		l.append(["friend_break", "", "BREAK THE LOCK", true])
		if _count("chabi") > 0:
			l.append(["friend_pick", "", "LOCKPICK", true])
		if heat <= 0.0:
			l.append(["friend_bribe", "", "BAIL %s" % _money_txt(FRIEND_BRIBE), false])
	return l


func _on_btn(id: String) -> void:
	match id:
		"bag":
			bag_open = not bag_open
			fr.controls.phone_open = false
			Audio.sfx("click", -2.0, 0.0)
		"bag_close", "phone":
			bag_open = false
		"bribe":
			_bribe()
		"jail_bribe":
			if jail_t > 0.0 and not _jail_insp and _pay(JAIL_BRIBE):
				_say("HAWALDAR", "Paanch lakh... the door was never locked, sahab.", 3.0, "pol_haw_jail", fr.player.global_position)
				jail_t = 0.01
		"jail_pick":
			if jail_t > 0.0 and _use("chabi"):
				_release()
				_shut(0)
				heat = 3.0
				_calm = 0.0
				fr.controls.notify("JAIL BREAK!  ★★★", 2.5, 2)
		"friend_break":
			if _at_friend_cell():
				_free_friend(4.0)
				fr.controls.notify("JAIL BREAK!  VIKRAAL IS COMING", 2.5, 2)
		"friend_pick":
			if _at_friend_cell() and _use("chabi"):
				_free_friend(2.0)
				fr.controls.notify("LOCK PICKED!  ★★", 2.0)
		"friend_bribe":
			if _at_friend_cell() and heat <= 0.0 and _pay(FRIEND_BRIBE):
				friend["paid"] = true
				_say("HAWALDAR", "Das lakh... your friend's bail is approved.", 3.0, "pol_haw_bail", fr.player.global_position)
				_free_friend(0.0)
	if id.begins_with("bag_") and id != "bag_close":
		_bag_tap(id.substr(4))


# ---- BALLU: Sheru's friend in the HAWALAT (cell 2)
func _lock_friend(say: bool) -> void:
	if friend.has("node") and is_instance_valid(friend["node"]):
		friend["node"].queue_free()
	friend = {}
	var n := Beast.glb("bhalu")
	if n == null:
		return
	n.position = _cells[2]["pos"]
	add_child(n)
	_label(Vector3(0, 3.3, 0), "BALLU  •  YOUR FRIEND", 40, Color(1, 0.85, 0.3), true, n)
	var ap := Beast.anim(n)
	ap.play("talk")
	friend = {"node": n, "ap": ap, "state": "locked", "cd": 0.0, "said": false, "t": 0.0}
	_shut(2)
	if say:
		fr.controls.notify("BALLU GOT ARRESTED AGAIN!  Get him out of the THANA", 3.5)


## Escape failed (Sheru arrested / knocked out): Ballu goes back inside.
func _relock_friend() -> void:
	if friend.get("state", "") == "free":
		_lock_friend(false)
		fr.controls.notify("BALLU IS BACK IN THE LOCKUP", 2.5)


func _at_friend_cell() -> bool:
	return friend.get("state", "") == "locked" and jail_t <= 0.0 and not fr.driving \
		and fr.player.global_position.distance_to(_cells[2]["pos"] + Vector3(0, 0, 4.2)) < 3.5


func _open(k: int) -> void:
	var bars: StaticBody3D = _cells[k]["bars"]
	(bars.get_child(0) as CollisionShape3D).disabled = true
	create_tween().tween_property(bars, "position:y", _cells[k]["home"].y + 4.3, 0.6)
	Audio.sfx("hit_heavy", 0.0)
	fr.rig.shake = maxf(fr.rig.shake, 0.15)


func _shut(k: int) -> void:
	var bars: StaticBody3D = _cells[k]["bars"]
	bars.position = _cells[k]["home"]
	(bars.get_child(0) as CollisionShape3D).disabled = false


func _free_friend(stars: float) -> void:
	_open(2)
	friend["state"] = "free"
	friend["t"] = 0.0
	if stars > 0.0:
		heat = maxf(heat, stars)
		_calm = 0.0
		_say("BALLU", "Bhai! I knew you'd come! Now RUN!", 3.0, "pol_ballu_run")


func _friend_tick(delta: float) -> void:
	if friend.is_empty():
		return
	match friend["state"]:
		"gone":
			friend["cd"] -= delta
			if friend["cd"] <= 0.0:
				_lock_friend(true)
		"locked":
			if not friend["said"] and not fr.driving and fr.player.global_position.distance_to(_cells[2]["pos"]) < 9.0:
				friend["said"] = true
				_say("BALLU", "Sheru bhai! Get me out of here! Break it, pick it, or pay the hawaldar!", 4.0, "pol_ballu_help", _cells[2]["pos"])
		"free":
			friend["t"] += delta
			var n: Node3D = friend["node"]
			if fr.driving:   # rides along
				n.visible = false
				n.position = fr.car.global_position
			else:
				var pp: Vector3 = fr.player.global_position
				if not n.visible or n.position.distance_to(pp) > 60.0:   # out of the car / left behind
					n.visible = true
					n.position = pp + Vector3(1.6, 0, 1.6)
				var to := pp - n.position
				to.y = 0.0
				var d := to.length()
				n.position.y = lerpf(n.position.y, pp.y, minf(1.0, delta * 6.0))
				if d > 2.6:
					_face(n, to, delta)
					n.position += to / d * minf((9.0 if d > 6.0 else 4.5) * delta, d - 2.4)
					Beast.gait(friend["ap"], 9.0 if d > 6.0 else 4.5)
				else:
					_play(friend, "stand")
			if heat <= 0.0 and jail_t <= 0.0 and friend["t"] > 2.0:
				_friend_done()


func _friend_done() -> void:
	var paid: bool = friend.get("paid", false)
	friend["state"] = "gone"
	friend["cd"] = FRIEND_AGAIN
	if not paid:
		fr.money += FRIEND_REWARD
		Audio.sfx("coin", 0.0)
	fr.controls.notify("BALLU IS OUT  •  He owes you one" if paid else "BALLU IS FREE!  +%s" % _money_txt(FRIEND_REWARD), 3.0)
	_say("BALLU", "Shukriya bhai! I owe you my life.", 3.0, "pol_ballu_thanks")
	_shut(2)
	var n: Node3D = friend["node"]
	n.visible = not fr.driving
	get_tree().create_timer(3.0).timeout.connect(func():
		if is_instance_valid(n) and friend.get("node") == n and friend["state"] == "gone":
			n.visible = false)


# ---- BAG: buy anywhere (not while wanted), use from the overlay
func _count(id: String) -> int:
	return int(Game.items.get(id, 0))


func _use(id: String) -> bool:
	if _count(id) <= 0:
		return false
	Game.items[id] = _count(id) - 1
	Game.save_game()
	return true


func _bag_items() -> Array:
	var l := []
	for id in ITEMS:
		var it: Dictionary = ITEMS[id]
		var n := _count(id)
		var sub: String = "x%d  •  USE" % n if n > 0 else "BUY %s" % _money_txt(it["cost"])
		l.append(["bag_" + id, it["icon"], it["name"], sub, n > 0 or (fr.money >= it["cost"] and heat <= 0.0)])
	return l


func _bag_tap(id: String) -> void:
	if not ITEMS.has(id):
		return
	var it: Dictionary = ITEMS[id]
	if _count(id) <= 0:
		if heat > 0.0 or jail_t > 0.0:
			fr.controls.notify("NO SHOPPING WITH COPS ON YOU", 2.0)
		elif _pay(it["cost"]):
			Game.items[id] = 1
			Game.save_game()
			fr.controls.notify("BOUGHT %s" % it["name"], 1.8)
		return
	match id:
		"dawa":
			if fr.player.health >= 0.99:
				fr.controls.notify("ALREADY FULL HEALTH", 1.5)
				return
			_use(id)
			fr.player.health = 1.0
			fr.controls.notify("FIRST AID  •  FULL HEALTH", 1.8)
		"dhuan":
			if fr.driving or jail_t > 0.0:
				fr.controls.notify("ON FOOT ONLY", 1.5)
				return
			_use(id)
			_smoke(fr.player.global_position)
			bust = 0.0
			for c in cops:
				if c["node"].position.distance_to(fr.player.global_position) < 15.0:
					c["t"] = maxf(c["t"], 4.0)
					c["atk"] = 0.0
					_play(c, "dazed")
			fr.controls.notify("SMOKE!  RUN!", 1.8)
		"plate":
			if not fr.driving or heat <= 0.0:
				fr.controls.notify("USE IT IN A CAR WITH STARS", 1.8)
				return
			_use(id)
			heat = maxf(0.0, heat - 2.0)
			if heat <= 0.0:
				_clear_cops()
				_clear_roadblock()
			fr.controls.notify("NEW PLATE!  −2 STARS", 2.0)
		"chabi":
			fr.controls.notify("USE IT AT A LOCKUP (HAWALAT)", 1.8)
			return
	bag_open = false


func _smoke(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 2.5
	p.one_shot = true
	p.explosiveness = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.0
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, 0.4, 0)
	p.damping_min = 2.0
	p.damping_max = 3.0
	var m := SphereMesh.new()
	m.radial_segments = 8
	m.rings = 4
	m.radius = 0.9
	m.height = 1.8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.8, 0.8, 0.8, 0.55)
	m.material = mat
	p.mesh = m
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.2
	p.position = at + Vector3(0, 1, 0)
	add_child(p)
	p.emitting = true
	Audio.sfx("whoosh", 0.0)
	get_tree().create_timer(3.0).timeout.connect(p.queue_free)


# ---- `--screen=freeroam --demo=police` (no --auto): jailbreak → Vikraal → smoke → bribe → 5-star chase → bust → lockpick
func _demo(delta: float) -> void:
	_demo_t += delta
	var t := _demo_t
	var pl = fr.player
	var log := func(tag: String):
		var ins := _insp()
		var cd := cop_cars.map(func(cc): return int(cc["car"].global_position.distance_to(fr.car.global_position if fr.driving else pl.global_position)))
		print("[police] t=%.1f %s near=%s spd=%.0f heat=%.2f cops=%d cars=%d insp=%s rb=%s bust=%.2f hp=%.2f jail=%.1f friend=%s money=%d pills=%s" % [t, tag, cd, fr.car.speed if fr.driving else 0.0, heat, cops.size(), cop_cars.size(),
			"car" if ins.has("car") else ("foot" if ins.has("node") else "-"), not roadblock.is_empty(), bust, pl.health, jail_t, friend.get("state", "?"), fr.money,
			_pills().map(func(x): return x[0])])
	var steps := [
		[1.0, func():
			Game.items = {"dawa": 1, "dhuan": 1, "plate": 1, "chabi": 1}
			fr.money = 1000000000
			pl.global_position = _cells[2]["pos"] + Vector3(0, 0.6, 4.6)
			pl.model.rotation.y = 0.0
			pl.reset_physics_interpolation()],
		[2.5, func(): log.call("at cell"); _on_btn("friend_break")],
		[3.5, func(): bag_open = true],
		[5.0, func(): bag_open = false],
		[9.0, func(): log.call("before smoke"); _bag_tap("dhuan")],
		[10.0, func(): _bribe(); log.call("bribe refused?")],
		[11.0, func():
			var ins := _insp()
			if ins.has("node"):
				for k in 3:
					ins["t"] = 0.0
					_knock_cop(ins)
			log.call("vikraal x3")],
		[12.0, func(): _bag_tap("dawa"); log.call("first aid")],
		[13.0, func(): heat = 2.0; log.call("heat->2")],
		[13.5, func(): log.call("bribe pill?"); _bribe(); log.call("after bribe")],
		[15.0, func():
			var car = fr.cars[1]
			fr.car = car
			car.global_position = Vector3(-250, 0.6, fr._road_coord(1) - 2.6)
			car.rotation = Vector3(0, -PI / 2, 0)
			car.reset_physics_interpolation()
			pl.global_position = car.global_position + Vector3(0, 0.5, 2.5)
			fr._enter_car()
			heat = 5.0],
		[31.0, func(): log.call("stop")],
		[33.0, func(): _bag_tap("plate"); log.call("plate")],
		[34.0, func(): heat = 5.0],
	]
	if _demo_step < steps.size() and t >= steps[_demo_step][0]:
		steps[_demo_step][1].call()
		_demo_step += 1
	if t > 15.2 and t < 31.0:
		fr.controls.move = Vector2(0, -1)
	elif t >= 31.0:
		fr.controls.move = Vector2.ZERO
	if fmod(t, 1.0) < delta:
		log.call("tick")
	if jail_t > 0.0 and _count("chabi") > 0 and jail_t < JAIL_SECS * 2.0 - 2.0:
		log.call("in lockup")
		_on_btn("jail_pick")
		log.call("lockpick escape")
	if t > 52.0 and _demo_step < 99:
		_demo_step = 99
		log.call("DONE")


## Map markers: gang addas (red), cops (blue), thana.
func markers() -> Array:
	var l := []
	for g in gangs:
		var mine: bool = fr.turf != null and fr.turf.owned(gangs.find(g))
		l.append({"pos": g["home"], "color": Color(1, 0.8, 0.25) if mine else Color(0.9, 0.15, 0.1), "name": "SHERU KA ADDA" if mine else g["def"]["name"]})
	l.append({"pos": block_pos(THANA_BLOCK), "color": BLUE, "name": "POLICE STATION"})
	for c in cops:
		l.append({"pos": c["node"].position, "color": Color(0.3, 0.55, 1)})
	for cc in cop_cars:
		l.append({"pos": cc["car"].global_position, "color": Color(0.3, 0.55, 1)})
	return l
