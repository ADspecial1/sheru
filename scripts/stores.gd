class_name Stores
extends Node
## G1 stores in free roam (spec: docs/superpowers/specs/2026-12-12-clean-look-and-stores-design.md).
## - SHER KAPDA HOUSE: outfits = mask recolours of Sheru's suit (toon_character.gdshader use_outfit). Saved in
##   Game.outfit / Game.outfits_owned and shown everywhere Sheru appears (Beast.glb → outfit_apply).
## - SHER BHOJAN: food heals player.health + a short run boost (eat() is the one place for the food effect).
## Money only through fr.money (life.gd syncs it into Game.cash). Not the `Shop` autoload (that's real-money IAP).

const MASK_PATH := "res://assets/characters/sheru/sheru_outfit_mask.png"
const FABRIC_PATH := "res://assets/characters/sheru/fabric_detail.png"   # tools/make_fabric.py
const GOLD := Color(0.95, 0.72, 0.3)

## ordered cheap → dear; "safed" is the art-direction default (white suit + gold)
## fab: weave look (see toon_character.gdshader): w = (twill, pinstripe, all-over motif, sparkle) · trim = zari in the
## lapel/cuff/hem/placket zones (mask G) · satin/silk/velvet/lame = sheen types · rough = suit roughness
const OUTFITS := {
	"safed":   {"name": "SAFED SHER",      "price": 0,        "suit": Color(0.94, 0.94, 0.95), "gold": true,  "info": "Fine white twill, satin lapels, gold chains.",
		"fab": {"w": Vector4(0.8, 0, 0, 0), "satin": 1.0, "rough": 0.8}},
	"khaki":   {"name": "KHAKI DON",       "price": 50000,    "suit": Color(0.62, 0.52, 0.35), "gold": true,  "info": "Cotton drill. Dusty, dangerous.",
		"fab": {"w": Vector4(1.6, 0, 0, 0), "rough": 0.92}},
	"neela":   {"name": "NEELA NAWAB",     "price": 200000,   "suit": Color(0.13, 0.22, 0.6),  "gold": true,  "info": "Royal-blue velvet for royal business.",
		"fab": {"w": Vector4(0.25, 0, 0, 0), "velvet": 1.0, "rough": 0.97}},
	"laal":    {"name": "LAAL BADSHAH",    "price": 500000,   "suit": Color(0.48, 0.06, 0.09), "gold": true,  "info": "Maroon wool, faint pinstripe.",
		"fab": {"w": Vector4(0.6, 0.55, 0, 0), "stripe": Color(0.78, 0.6, 0.6), "rough": 0.9}},
	"raat":    {"name": "RAAT KA RAJA",    "price": 1500000,  "suit": Color(0.08, 0.1, 0.2),   "gold": false, "info": "Midnight silk with a shimmer. Black trim.",
		"fab": {"w": Vector4(0.2, 0, 0, 0.35), "silk": 1.0, "rough": 0.42}},
	"kaala":   {"name": "KAALA RAJA",      "price": 5000000,  "suit": Color(0.06, 0.06, 0.07), "gold": true,  "info": "Black, gold zari on lapels and cuffs.",
		"fab": {"w": Vector4(0.5, 0, 0, 0), "trim": 1.0, "trim_solid": 0.15, "rough": 0.86}},
	"sherwani":{"name": "SHAADI SHERWANI", "price": 20000000, "suit": Color(0.92, 0.84, 0.66), "gold": true,  "info": "Cream brocade, gold buti, gold border.",
		"fab": {"w": Vector4(0.35, 0, 0.55, 0), "trim": 1.0, "trim_solid": 0.75, "rough": 0.8}},
	"sona":    {"name": "SONE KA SHER",    "price": 50000000, "suit": Color(0.8, 0.58, 0.22),  "gold": true,  "info": "Gold lamé that sparkles. Only for kings.",
		"fab": {"w": Vector4(0.35, 0, 0, 1.0), "lame": 1.0, "rough": 0.6}},
}
## heal: 0..1 added to player.health · boost: seconds of +20% run (capped at BOOST_MAX)
const FOOD := {
	"chai":    {"name": "CUTTING CHAI",  "price": 20,     "heal": 0.1,  "boost": 0.0,   "bark": "Ek cutting, ekdum kadak!"},
	"samosa":  {"name": "SAMOSA",        "price": 30,     "heal": 0.15, "boost": 0.0,   "bark": "Garam garam samosa, chutney ke saath!"},
	"vadapav": {"name": "VADA PAV",      "price": 40,     "heal": 0.2,  "boost": 0.0,   "bark": "Bambai ka burger, Sheru bhai!"},
	"thali":   {"name": "SHER THALI",    "price": 250,    "heal": 0.5,  "boost": 60.0,  "bark": "Dal, sabzi, roti, chawal. Pet bhar ke!"},
	"biryani": {"name": "SHAHI BIRYANI", "price": 400,    "heal": 0.7,  "boost": 90.0,  "bark": "Dum ki biryani, sirf aapke liye!"},
	"feast":   {"name": "SHAHI DAAWAT",  "price": 500000, "heal": 1.0,  "boost": 180.0, "bark": "Poora shahi daawat! Raja ki tarah khao!"},
}
const BOOST_MAX := 180.0
const BOOST_MULT := 1.2
const KAPDA_POS := Vector3(340, 0, 175)   # east outer road strip (villas z ±70/±210 at x 356+, link roads ±140/±260; hospital.gd is at z -90)
const BHOJAN_POS := Vector3(340, 0, 110)
const HALF := Vector2(9, 7)
const KAPDA_BARKS := ["Aaiye Sheru bhai! Naya suit, naya rutba!", "Yeh rang aap pe jachega, bhai!", "Asli kapda, asli sher!"]
const BHOJAN_BARKS := ["Aao bhai, garam khana tayyar hai!", "Bhookh lagi? Sher ko bhookha nahi rehna chahiye!"]

var fr
var ui   # stores_ui.gd (set by freeroam)
var boost_t := 0.0
var _bark_cd := 0.0
var _keepers := {}   # kind → Label3D speech bubble


## Push Game.outfit into the toon materials of a Sheru model (Toon.apply result).
static func outfit_apply(mats: Array) -> void:
	var o: Dictionary = OUTFITS.get(Game.outfit, OUTFITS["safed"])
	var on := ResourceLoader.exists(MASK_PATH) and ResourceLoader.exists(FABRIC_PATH)
	var f: Dictionary = o["fab"]
	var params := {"outfit_suit": o["suit"], "gold_on": o["gold"], "fab_w": f["w"],
		"stripe_color": f.get("stripe", Color(0.8, 0.8, 0.8)), "motif_color": GOLD, "trim_color": GOLD,
		"trim_amt": f.get("trim", 0.0), "trim_solid": f.get("trim_solid", 0.0), "trim_satin": f.get("satin", 0.0),
		"suit_rough": f.get("rough", 0.85), "velvet": f.get("velvet", 0.0), "silk": f.get("silk", 0.0), "lame": f.get("lame", 0.0)}
	for m in mats:
		m.set_shader_parameter("use_outfit", on)
		if on:
			m.set_shader_parameter("outfit_mask", load(MASK_PATH))
			m.set_shader_parameter("fabric_tex", load(FABRIC_PATH))
			for k in params:
				m.set_shader_parameter(k, params[k])


static func owns(id: String) -> bool:
	return id == "safed" or Game.outfits_owned.has(id)


func setup(freeroam) -> void:
	fr = freeroam
	_build(KAPDA_POS, "kapda")
	_build(BHOJAN_POS, "khana")
	if "--demo=stores" in Game.args() or "--demo=outfits" in Game.args():
		process_mode = Node.PROCESS_MODE_ALWAYS


## Store centre for a kind ("kapda" / "khana").
static func center(kind: String) -> Vector3:
	return KAPDA_POS if kind == "kapda" else BHOJAN_POS


## Which store Sheru is standing in: "kapda", "khana" or "".
func at() -> String:
	if fr == null or fr.player == null:
		return ""
	for k in [["kapda", KAPDA_POS], ["khana", BHOJAN_POS]]:
		var p: Vector3 = fr.player.global_position - k[1]
		if absf(p.x) < HALF.x + 4.0 and absf(p.z) < HALF.y:
			return k[0]
	return ""


## HUD pill text ("" = not in a store).
func label() -> String:
	match at():
		"kapda": return "KAPDE"
		"khana": return "KHANA"
	return ""


func buy_outfit(id: String) -> bool:
	if not OUTFITS.has(id) or owns(id):
		return false
	var price: int = OUTFITS[id]["price"]
	if fr.money < price:
		_toast("PAISE KAM HAIN!")
		Audio.sfx("block", -6.0)
		return false
	fr.money -= price
	Game.outfits_owned.append(id)
	_kaching()
	Cloud.track("outfit_bought")
	wear(id)
	return true


func wear(id: String) -> void:
	if not owns(id):
		return
	Game.outfit = id
	Game.save_game()
	var mats: Array = []
	for mi in fr.player.model.find_children("*", "MeshInstance3D", true, false):
		for s in (mi as MeshInstance3D).get_surface_override_material_count():
			var m = mi.get_surface_override_material(s)
			if m is ShaderMaterial:
				mats.append(m)
	outfit_apply(mats)
	_toast(OUTFITS[id]["name"] + "  •  NAYA LOOK!")
	_say("kapda", KAPDA_BARKS[randi() % KAPDA_BARKS.size()])
	# show-off spin (runs while the store panel pauses the tree)
	var model: Node3D = fr.player.model
	var tw := model.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(model, "rotation:y", model.rotation.y + TAU, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	Audio.sfx("whoosh", -8.0)


## The single place for the food effect (owner 2026-12-12: food heals + run boost).
func eat(id: String) -> bool:
	if not FOOD.has(id):
		return false
	var f: Dictionary = FOOD[id]
	if fr.player.health >= 0.999 and boost_t >= BOOST_MAX - 1.0:
		_toast("PET BHARA HAI!")
		return false
	if fr.money < int(f["price"]):
		_toast("PAISE KAM HAIN!")
		Audio.sfx("block", -6.0)
		return false
	fr.money -= int(f["price"])
	fr.player.health = minf(1.0, fr.player.health + float(f["heal"]))
	boost_t = minf(BOOST_MAX, boost_t + float(f["boost"]))
	_kaching()
	_say("khana", f["bark"])
	var sub := "+ HEALTH" + ("   •   +20%% SPEED %ds" % int(f["boost"]) if f["boost"] > 0.0 else "")
	_toast("%s  %s" % [f["name"], sub])
	Cloud.track("food_eaten")
	return true


func run_mult() -> float:
	return BOOST_MULT if boost_t > 0.0 else 1.0


func _process(delta: float) -> void:
	if fr == null or fr.player == null:
		return
	if process_mode == Node.PROCESS_MODE_ALWAYS:
		_demo_clock += delta
		if "--demo=outfits" in Game.args():
			_demo_outfits(_demo_clock)
		else:
			demo(_demo_clock)
	boost_t = maxf(0.0, boost_t - delta)
	fr.player.run_mult = run_mult()
	fr.controls.store_btn = {"store": label()} if not fr.driving and at() != "" else {}
	_bark_cd = maxf(0.0, _bark_cd - delta)
	var a := at()
	if a != "" and _bark_cd <= 0.0:   # shopkeeper greets you at the door
		_bark_cd = 25.0
		_say(a, (KAPDA_BARKS if a == "kapda" else BHOJAN_BARKS)[randi() % 2])


## `--auto --demo=stores` self-check: buy + wear, eat, broke buy. Prints "[stores] ok" or "[stores] FAIL …".
var _demo_step := 0
var _demo_clock := 0.0
var _demo_m0 := 0


func demo(t: float) -> void:
	var steps := [0.5, 2.5, 4.5, 6.5, 8.5, 10.5]
	if _demo_step >= steps.size() or t < steps[_demo_step]:
		return
	var fail := ""
	match _demo_step:
		0:   # walk-in: white suit, store panel open
			Game.outfit = "safed"
			Game.outfits_owned = []
			fr.player.global_position = KAPDA_POS + Vector3(-5, 0.2, 0)
			fr.money = 100000000
			ui.open(at())
			if at() != "kapda":
				fail = "at()=%s, not kapda" % at()
		1:   # buy KAALA RAJA
			_demo_m0 = int(fr.money)
			ui.sel = "kaala"
			if not buy_outfit("kaala") or Game.outfit != "kaala" or not Game.outfits_owned.has("kaala") \
					or int(fr.money) != _demo_m0 - int(OUTFITS["kaala"]["price"]):
				fail = "buy kaala: outfit=%s money %d→%d" % [Game.outfit, _demo_m0, int(fr.money)]
		2:   # SONE KA SHER
			ui.sel = "sona"
			buy_outfit("sona")
		3:   # food
			ui.close()
			fr.player.global_position = BHOJAN_POS + Vector3(-5, 0.2, 0)
			fr.player.health = 0.3
			ui.open(at())
			if not eat("thali") or absf(fr.player.health - 0.8) > 0.01 or boost_t <= 0.0:
				fail = "eat thali: health=%.2f boost=%.1f" % [fr.player.health, boost_t]
		4:   # broke: nothing changes
			fr.money = 0
			var owned := Game.outfits_owned.size()
			if buy_outfit("sherwani") or int(fr.money) != 0 or Game.outfits_owned.size() != owned:
				fail = "broke buy went through"
		5:
			ui.close()
			print("[stores] ok")
			get_tree().quit()
	if fail != "":
		print("[stores] FAIL ", fail)
		get_tree().quit()
	_demo_step += 1


## `--auto --demo=outfits`: every outfit in the KAPDA fitting room, close camera (chest + lapels + cuff), 2 s each.
func _demo_outfits(t: float) -> void:
	var ids := OUTFITS.keys()
	var i := int((t - 1.0) / 2.0)
	if t < 1.0 or i == _demo_step - 1:
		return
	if i >= ids.size():
		print("[stores] outfits shown: ", ids.size())
		get_tree().quit()
		return
	if _demo_step == 0:
		Game.outfits_owned = ids.duplicate()
		fr.player.global_position = KAPDA_POS + Vector3(-5, 0.2, 0)
		ui.open("kapda")
		ui._cam.fov = 24.0   # close-up
	ui.sel = ids[i]
	wear(ids[i])
	print("[stores] wearing ", ids[i])
	_demo_step = i + 1


func _toast(text: String) -> void:
	if ui and ui.visible:
		ui.toast(text)
	else:
		fr.controls.notify(text, 2.0)


func _kaching() -> void:   # cash register: coin + bell
	Audio.sfx("coin", 0.0)
	Audio.sfx("ring", -14.0)


func _say(kind: String, text: String) -> void:
	var l: Label3D = _keepers.get(kind)
	if l == null:
		return
	l.text = text
	l.visible = true
	var tw := l.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(3.5)
	tw.tween_callback(func(): l.visible = false)


# ---------------------------------------------------------------- buildings (placeholder until G2 store GLBs)

func _build(c: Vector3, kind: String) -> void:
	var kapda := kind == "kapda"
	var wall := Color(0.93, 0.9, 0.84) if kapda else Color(0.86, 0.42, 0.16)
	var trim := Color(1, 0.78, 0.25)
	var w := HALF.x * 2.0
	var d := HALF.y * 2.0
	fr._static_box(c + Vector3(HALF.x, 3, 0), Vector3(0.6, 6, d), wall)                     # back wall
	for s in [-1.0, 1.0]:
		fr._static_box(c + Vector3(0, 3, s * HALF.y), Vector3(w, 6, 0.6), wall)               # side walls
	Beast.part(fr, Beast.box(Vector3(w + 0.6, 0.4, d + 0.6)), Color(0.12, 0.1, 0.09), c + Vector3(0, 6.2, 0), Vector3.ONE, Vector3.ZERO, 0.6)
	Beast.part(fr, Beast.box(Vector3(w, 0.04, d)), Color(0.82, 0.78, 0.72) if kapda else Color(0.55, 0.35, 0.22), c + Vector3(0, 0.05, 0), Vector3.ONE, Vector3.ZERO, 0.35)
	Beast.part(fr, Beast.box(Vector3(0.3, 0.45, d + 0.6)), trim, c + Vector3(-HALF.x - 0.2, 5.8, 0), Vector3.ONE, Vector3.ZERO, 0.3, 0.6)
	# awning over the open front (faces -X, the road)
	for k in 6:
		var stripe := Color(0.55, 0.06, 0.1) if k % 2 == 0 else Color(0.97, 0.93, 0.85)
		Beast.part(fr, Beast.box(Vector3(2.2, 0.08, d / 6.0)), stripe, c + Vector3(-HALF.x - 1.0, 4.6, -HALF.y + d / 12.0 + k * d / 6.0), Vector3.ONE, Vector3(0, 0, -0.35), 0.8)
	fr._static_box(c + Vector3(HALF.x - 3.0, 0.55, 0), Vector3(1.0, 1.1, d * 0.55), trim, Vector3.ZERO, 0.3)   # counter
	if kapda:   # suit racks in every outfit colour + a mirror
		var i := 0
		for id in OUTFITS:
			var z := -HALF.y + 1.2 + i * (d - 2.4) / (OUTFITS.size() - 1)
			Beast.part(fr, Beast.box(Vector3(0.5, 1.3, 0.55)), OUTFITS[id]["suit"], c + Vector3(HALF.x - 0.7, 1.6, z), Vector3.ONE, Vector3.ZERO, 0.8)
			i += 1
		Beast.part(fr, Beast.box(Vector3(0.05, 2.4, 1.4)), Color(0.75, 0.85, 0.9), c + Vector3(-2.0, 1.4, HALF.y - 0.5), Vector3.ONE, Vector3.ZERO, 0.05, 0.9)
	else:       # kitchen: big degchi pots + a tandoor glow
		for z in [-3.0, 0.0, 3.0]:
			var pot := CylinderMesh.new()
			pot.top_radius = 0.45
			pot.bottom_radius = 0.4
			pot.height = 0.6
			Beast.part(fr, pot, Color(0.75, 0.72, 0.68), c + Vector3(HALF.x - 3.0, 1.4, z), Vector3.ONE, Vector3.ZERO, 0.3, 0.8)
		var tandoor := Beast.part(fr, Beast.box(Vector3(1.0, 1.0, 1.0)), Color(1, 0.45, 0.1), c + Vector3(HALF.x - 1.2, 0.5, HALF.y - 1.5))
		var tm := StandardMaterial3D.new()
		tm.albedo_color = Color(0.3, 0.1, 0.05)
		tm.emission_enabled = true
		tm.emission = Color(1, 0.4, 0.1)
		tm.emission_energy_multiplier = 1.5
		tandoor.material_override = tm
	# warm interior light (no shadows: phone budget)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1, 0.85, 0.6)
	lamp.light_energy = 1.6
	lamp.omni_range = 12.0
	lamp.position = c + Vector3(0, 5.2, 0)
	lamp.distance_fade_enabled = true   # phone: off past ~120 m
	lamp.distance_fade_begin = 100.0
	lamp.distance_fade_length = 20.0
	fr.add_child(lamp)
	# signboard
	var title := "SHER KAPDA HOUSE" if kapda else "SHER BHOJAN"
	var sub := "SUITS  •  SHERWANI  •  SONA" if kapda else "CHAI  •  THALI  •  BIRYANI  •  SHAHI DAAWAT"
	for t in [[title, 240, 7.2, trim], [sub, 80, 5.2, Color.WHITE]]:
		var l := Label3D.new()
		l.text = t[0]
		l.font_size = t[1]
		l.outline_size = 18
		l.modulate = t[3]
		l.position = c + Vector3(-HALF.x - 0.5, t[2], 0)
		l.rotation.y = -PI / 2   # faces -X: the road
		fr.add_child(l)
	# shopkeeper behind the counter + speech bubble
	var keeper := Beast.glb("leopard" if kapda else "rhino")
	if keeper:
		fr.add_child(keeper)
		keeper.position = c + Vector3(HALF.x - 1.9, 0, 0)
		keeper.rotation.y = PI / 2   # faces -X (model faces -Z)
		var ap := Beast.anim(keeper)
		if ap:
			for nm in ["idle_casual", "idle", "stand"]:
				if ap.has_animation(nm):
					ap.play(nm)
					break
	var name_l := Label3D.new()
	name_l.text = "TAILOR MASTER" if kapda else "BHOJAN WALE BHAIYA"
	name_l.font_size = 40
	name_l.outline_size = 10
	name_l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_l.position = c + Vector3(HALF.x - 1.9, 3.0, 0)
	fr.add_child(name_l)
	var say := Label3D.new()
	say.font_size = 46
	say.outline_size = 12
	say.modulate = Color(1, 0.95, 0.7)
	say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	say.position = c + Vector3(HALF.x - 1.9, 3.5, 0)
	say.visible = false
	fr.add_child(say)
	_keepers[kind] = say
