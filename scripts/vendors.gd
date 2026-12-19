extends Node
## G13: SHERU CHOWK street life. Walk up to a vendor → pill → buy / tip. Pills + taps go through guns.gd
## (ids "gun_ven_<id>"), so hud.gd / freeroam.gd need no new hooks.
##   chai     → stores.eat("chai") (KHANA store's food + bark)
##   panipuri, fruit → small heal
##   dhol     → tip a street performer: Zara's Dil +1 if they've met, else +RESPECT
##   baba     → give alms: +RESPECT
##   boot     → shoe-shine: Sheru's suit sparkles for 30 s
##   paper    → newspaper: a headline about Sheru's own recent deeds

const CHOWK := Vector3(26, 0, 96)   # beside SHERU GARDEN, on the city side
## id: [model kind, offset from CHOWK, cart label, pill label, price, bark]
const V := {
	"chai":     ["bear",    Vector3(0, 0, 0),    "CHAI",          "CHAI ₹20",          20,  "Ek cutting, ekdum kadak, Sheru bhai!"],
	"panipuri": ["jackal",  Vector3(7, 0, 0),    "PANI PURI",     "PANI PURI ₹30",     30,  "Teekha ya meetha? Ek aur, bhai!"],
	"fruit":    ["leopard", Vector3(14, 0, 0),   "TAAZE PHAL",    "FRUIT ₹40",         40,  "Aam ekdum Ratnagiri ka, bhai!"],
	"dhol":     ["leopard", Vector3(21, 0, 0),    "",              "TIP DHOL ₹500",     500, "Dhol baje, Sher nache!"],
	"baba":     ["rhino",   Vector3(28, 0, 0),    "",              "GIVE ₹100",         100, "Bhagwan bhala kare, beta!"],
	"boot":     ["hyena",   Vector3(35, 0, 0),   "BOOT POLISH",   "SHINE SHOES ₹50",   50,  "Juta chamka diya, sahab!"],
	"paper":    ["jackal",  Vector3(-7, 0, 0),   "AKHBAAR",       "NEWSPAPER ₹10",     10,  "Aaj ki taaza khabar!"],
}
const WHO := {"chai": "CHAIWALA", "panipuri": "PANI PURI WALA", "fruit": "PHALWALA", "dhol": "DHOLWALA", "baba": "BABA", "boot": "BOOT POLISH", "paper": "AKHBAARWALA"}
const KID_SCALE := {"boot": 0.7, "paper": 0.75}

var fr
var _npc := {}        # id -> Node3D
var _sparkle: CPUParticles3D
var _sparkle_t := 0.0
var respect := 0


func setup(freeroam) -> Node:
	fr = freeroam
	return self


func _ready() -> void:
	for id in V:
		var v: Array = V[id]
		var at: Vector3 = CHOWK + v[1]
		if v[2] != "":
			_stall(id, at, v[2])
		elif id == "dhol":
			Desi.place(fr, "dhol", at, 0.0, 300.0, false)   # stool + drum
		var n := Beast.glb(v[0])
		if n == null:
			continue
		fr.add_child(n)
		n.global_position = at + Vector3(0, 0.05, -0.9)
		n.scale *= KID_SCALE.get(id, 1.0)
		var ap := Beast.anim(n)
		if ap:
			var clip := "dance" if id == "dhol" else ("sit" if id == "baba" else "idle_casual")
			ap.play(clip if ap.has_animation(clip) else "idle_casual")
		_npc[id] = n
	DesiAnimal.spawn(fr, "cow", CHOWK + Vector3(18, 0, 6), false)   # a cow grazing by the chowk
	Desi.place(fr, "pole", CHOWK + Vector3(14, 0, -2.5))
	if "--demo=vendors" in Game.args():
		get_tree().create_timer(2.0).timeout.connect(_demo)


## G2 desi kit stall (assets/world/desi/<kind>.glb: origin = ground centre, customer side +Z); label on its front.
func _stall(kind: String, at: Vector3, label: String) -> void:
	Desi.place(fr, kind, at, 0.0, 300.0, false)
	var l := Label3D.new()
	l.text = label
	l.font_size = 64
	l.outline_size = 10
	l.modulate = Color(1, 0.9, 0.5)
	l.position = at + Vector3(0, 1.45, 0.72)
	fr.add_child(l)


## freeroam._area_at asks this: the chowk is its own area (profile card + area banner).
func near_chowk(p: Vector3) -> bool:
	return absf(p.x - (CHOWK.x + 14.0)) < 26.0 and absf(p.z - CHOWK.z) < 9.0


## Pills for whichever vendor Sheru is standing at (merged into guns.gd's pill dict).
func pills() -> Dictionary:
	if fr.driving:
		return {}
	for id in _npc:
		if fr.player.global_position.distance_to((_npc[id] as Node3D).global_position) < 3.0:
			return {"gun_ven_" + id: V[id][3]}
	return {}


func tap(id: String) -> void:
	var v: Array = V[id]
	var price: int = v[4]
	if id == "chai":
		if fr.stores and fr.stores.eat("chai"):
			_bark(id)
		return
	if fr.money < price:
		fr.controls.notify("PAISE KAM HAIN!", 1.5)
		return
	fr.money -= price
	Audio.sfx("coin", -6.0)
	_bark(id)
	match id:
		"panipuri", "fruit":
			fr.player.health = minf(1.0, fr.player.health + (0.12 if id == "panipuri" else 0.18))
			_reward("+HEALTH", Color(0.5, 1, 0.6))
		"dhol", "baba":
			if fr.zara and Game.zara.get("met", false) and id == "dhol":
				Game.zara["dil"] = clampi(int(Game.zara["dil"]) + 1, 0, 100)   # not zara.dil(): its HUD floater sits on the money pill
				_reward("+1 LOVE", Color(1, 0.5, 0.7))
			else:
				respect += 1
				_reward("+RESPECT", Color(1, 0.85, 0.4))
		"boot":
			_shine()
		"paper":
			fr.controls.banner("SHER CITY TIMES", headline(), 4.5)


func _bark(id: String) -> void:
	_float((_npc[id] as Node3D).global_position + Vector3(0, 2.6, 0), "%s: %s" % [WHO[id], V[id][5]], Color.WHITE, 2.5, 72)


## Text that floats up from a head in the world and fades (barks + rewards; keeps the HUD pills clear).
func _float(at: Vector3, text: String, col: Color, secs := 1.6, size := 96) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 10
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.width = 900.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fr.add_child(l)
	l.global_position = at
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "global_position", at + Vector3(0, 0.8, 0), secs)
	tw.tween_property(l, "modulate:a", 0.0, secs).set_delay(secs * 0.6)
	tw.chain().tween_callback(l.queue_free)


func _reward(text: String, col: Color) -> void:
	_float(fr.player.global_position + Vector3(0, 2.4, 0), text, col)


## A headline about what Sheru has actually done (money, gangs, police, cars, guns), else city gossip.
func headline() -> String:
	var news := []
	if Game.turfs.size() > 0:
		news.append("%d GANG ADDAS NOW FLY SHERU'S FLAG" % Game.turfs.size())
	if fr.street.heat >= 1.0:
		news.append("POLICE HUNT WHITE LION: %d STARS AND RISING" % int(ceil(fr.street.heat)))
	if Game.garage.size() > 0:
		news.append("SHERU'S GARAGE GROWS: %d DREAM CARS AND COUNTING" % Game.garage.size())
	if Game.business.size() > 0:
		news.append("TYCOON SHERU OWNS %d CITY BUSINESSES" % Game.business.size())
	if Game.arsenal.get("best", 0) > 0:
		news.append("SHOOTING RANGE RECORD: SHERU HITS %d" % int(Game.arsenal["best"]))
	if fr.money >= 10000000:
		news.append("SHERU WORTH ₹%s CRORE, SAYS BAZAAR GOSSIP" % str(int(fr.money / 10000000)))
	if news.is_empty():
		news = ["SINGH NIWAS HEIR BACK IN TOWN", "CHAI PRICES STEADY AT ₹20", "MONSOON EXPECTED THIS WEEK"]
	return news[randi() % news.size()]


## Shoe-shine: golden sparkles round Sheru's feet for 30 s.
func _shine() -> void:
	if _sparkle == null:
		_sparkle = CPUParticles3D.new()
		_sparkle.amount = 16
		_sparkle.lifetime = 0.8
		_sparkle.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_sparkle.emission_sphere_radius = 0.5
		_sparkle.gravity = Vector3(0, 0.4, 0)
		_sparkle.initial_velocity_max = 0.3
		var q := QuadMesh.new()
		q.size = Vector2(0.07, 0.07)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.albedo_color = Color(1, 0.9, 0.5)
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		q.material = m
		_sparkle.mesh = q
		fr.player.add_child(_sparkle)
		_sparkle.position = Vector3(0, 0.3, 0)
	_sparkle.emitting = true
	_sparkle_t = 30.0
	_reward("SHINY SHOES!", Color(1, 0.9, 0.5))


func _process(delta: float) -> void:
	if _sparkle_t > 0.0:
		_sparkle_t -= delta
		if _sparkle_t <= 0.0:
			_sparkle.emitting = false
	for id in _npc:   # vendors turn to face Sheru when he is close
		var n: Node3D = _npc[id]
		var d: Vector3 = fr.player.global_position - n.global_position
		if d.length() < 6.0:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 4.0))


## Test: `-- --screen=freeroam --demo=vendors --rich`: visit every vendor, tap, print the result.
func _demo() -> void:
	for id in V:
		fr.player.global_position = (_npc[id] as Node3D).global_position + Vector3(0, 1, 2)
		await get_tree().create_timer(0.6).timeout
		var before: int = fr.money
		var p := pills()
		tap(id)
		print("[vendors] %s pill=%s paid=%d" % [id, p, before - int(fr.money)])
		await get_tree().create_timer(1.6).timeout
	print("[vendors] respect=%d sparkle=%s headline='%s'" % [respect, _sparkle != null and _sparkle.emitting, headline()])
