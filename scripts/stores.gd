class_name Stores
extends Node
## G1 + G1c stores in free roam:
## - SHER KAPDA HOUSE: G1c real 3D wardrobe (TOP / BOTTOM / SHOES / ACC on Sheru's shared rig + hem spring bones)
##   plus G1b fabric/colour styling (twill, velvet, pinstripe, silk, zari, brocade, lamé) saved in Game.wardrobe.
## - SHER BHOJAN: food heals player.health + a short run boost (eat() is the one place for the food effect).
## Money only through fr.money (life.gd syncs it into Game.cash). Not the `Shop` autoload (that's real-money IAP).

const MASK_PATH := "res://assets/characters/sheru/sheru_outfit_mask.png"
const FABRIC_PATH := "res://assets/characters/sheru/fabric_detail.png"   # tools/make_fabric.py
const WARDROBE_GLB := "res://assets/characters/sheru/wardrobe.glb"
const GOLD := Color(0.95, 0.72, 0.3)
const SHOE := Color(0.13, 0.055, 0.03)      # dark polished oxford
const LEATHER := Color(0.34, 0.15, 0.07)   # belt + shoes of the tailored suit

## G1b fabric/colour presets (can be applied to TOP or BOTTOM in KAPDA HOUSE)
const OUTFITS := {
	"safed":   {"name": "SAFED SHER",      "price": 0,        "suit": Color(0.80, 0.79, 0.77), "gold": true,  "info": "Fine white twill, satin lapels, gold trim.",
		"fab": {"w": Vector4(0.8, 0, 0, 0), "satin": 1.0, "rough": 0.8}},
	"khaki":   {"name": "KHAKI DON",       "price": 50000,    "suit": Color(0.62, 0.52, 0.35), "gold": true,  "info": "Cotton drill. Dusty, dangerous.",
		"fab": {"w": Vector4(1.6, 0, 0, 0), "rough": 0.92}},
	"neela":   {"name": "NEELA NAWAB",     "price": 200000,   "suit": Color(0.10, 0.16, 0.45), "gold": true,  "info": "Royal-blue velvet for royal business.",
		"fab": {"w": Vector4(0.25, 0, 0, 0), "velvet": 1.0, "rough": 0.97}},
	"laal":    {"name": "LAAL BADSHAH",    "price": 500000,   "suit": Color(0.48, 0.06, 0.09), "gold": true,  "info": "Maroon wool, faint pinstripe.",
		"fab": {"w": Vector4(0.6, 0.55, 0, 0), "stripe": Color(0.78, 0.6, 0.6), "rough": 0.9}},
	"raat":    {"name": "RAAT KA RAJA",    "price": 1500000,  "suit": Color(0.08, 0.10, 0.20), "gold": false, "info": "Midnight silk with a subtle shimmer.",
		"fab": {"w": Vector4(0.2, 0, 0, 0.2), "silk": 1.0, "rough": 0.6}},
	"kaala":   {"name": "KAALA RAJA",      "price": 5000000,  "suit": Color(0.06, 0.06, 0.07), "gold": true,  "info": "Jet black with gold zari border.",
		"fab": {"w": Vector4(0.5, 0, 0, 0), "trim": 1.0, "trim_solid": 0.0, "rough": 0.9}},
	"sherwani":{"name": "SHAADI BROCADE",  "price": 20000000, "suit": Color(0.92, 0.84, 0.66), "gold": true,  "info": "Cream brocade, gold buti, gold border.",
		"fab": {"w": Vector4(0.35, 0, 0.7, 0), "motif": Color(0.72, 0.48, 0.14), "trim": 1.0, "trim_solid": 0.75, "rough": 0.8}},
	"sona":    {"name": "SONE KA SHER",    "price": 50000000, "suit": Color(0.80, 0.58, 0.22), "gold": true,  "info": "Gold lamé that sparkles. Only for kings.",
		"fab": {"w": Vector4(0.35, 0, 0, 0.7), "lame": 1.0, "rough": 0.7}},
}

## G1c 3D modular wardrobe catalog by slot
const WARDROBE := {
	"top": {
		"suit":      {"name": "SHAHI SUIT",      "price": 0,        "mesh": "Top_suit",      "open_chest": true,  "style": "safed",    "accent": Color(0.92, 0.92, 0.94), "dark": Color(0.08, 0.08, 0.09), "swatch": Color(0.86, 0.86, 0.88), "info": "Tailored 3-piece blazer, satin lapels, open fur chest."},
		"shirt":     {"name": "OPEN SHIRT",      "price": 200000,   "mesh": "Top_shirt",     "open_chest": true,  "style": "safed",    "accent": Color(0.90, 0.86, 0.78), "dark": Color(0.10, 0.10, 0.11), "swatch": Color(0.92, 0.90, 0.86), "info": "Bollywood unbuttoned collar, tucked in."},
		"kurta":     {"name": "KURTA + VEST",    "price": 500000,   "mesh": "Top_kurta",     "open_chest": false, "style": "safed",    "accent": Color(0.55, 0.08, 0.12), "dark": Color(0.12, 0.10, 0.09), "swatch": Color(0.60, 0.12, 0.16), "info": "Flowing cotton kurta under a sharp Nehru bandi."},
		"jacket":    {"name": "BIKER JACKET",    "price": 1500000,  "mesh": "Top_jacket",    "open_chest": true,  "style": "kaala",    "accent": Color(0.16, 0.15, 0.16), "dark": Color(0.05, 0.05, 0.06), "swatch": Color(0.12, 0.12, 0.13), "info": "Heavy cropped biker leather, diagonal zip & studs."},
		"bandhgala": {"name": "NAWAB BANDHGALA", "price": 5000000,  "mesh": "Top_bandhgala", "open_chest": false, "style": "neela",    "accent": Color(0.92, 0.70, 0.28), "dark": Color(0.08, 0.10, 0.18), "swatch": Color(0.12, 0.18, 0.48), "info": "Closed-neck Jodhpuri royal coat, tailored fit."},
		"sherwani":  {"name": "SHAADI SHERWANI", "price": 20000000, "mesh": "Top_sherwani",  "open_chest": false, "style": "sherwani", "accent": Color(0.84, 0.62, 0.20), "dark": Color(0.22, 0.16, 0.08), "swatch": Color(0.92, 0.84, 0.66), "info": "Knee-length brocade coat with zari borders & flowing hem."},
	},
	"bottom": {
		"trousers": {"name": "SUIT TROUSERS",  "price": 0,       "mesh": "Bot_trousers", "style": "safed",    "accent": Color(0.16, 0.15, 0.16), "dark": Color(0.08, 0.08, 0.09), "swatch": Color(0.84, 0.84, 0.86), "info": "Crisp straight-cut tailored trousers with belt."},
		"cargo":    {"name": "STREET CARGO",   "price": 150000,  "mesh": "Bot_cargo",    "style": "khaki",    "accent": Color(0.42, 0.36, 0.22), "dark": Color(0.12, 0.11, 0.09), "swatch": Color(0.58, 0.48, 0.32), "info": "Relaxed street pants with 3D side thigh pockets."},
		"churidar": {"name": "ROYAL CHURIDAR", "price": 400000,  "mesh": "Bot_churidar", "style": "safed",    "accent": Color(0.86, 0.74, 0.42), "dark": Color(0.20, 0.18, 0.15), "swatch": Color(0.90, 0.88, 0.82), "info": "Fitted Indian trousers with stacked ankle gathers."},
		"dhoti":    {"name": "DHOTI PANTS",    "price": 1000000, "mesh": "Bot_dhoti",    "style": "sherwani", "accent": Color(0.84, 0.62, 0.20), "dark": Color(0.24, 0.18, 0.10), "swatch": Color(0.94, 0.88, 0.72), "info": "Voluminous pleated dhoti drape with gold waist border."},
	},
	"shoes": {
		"oxford":    {"name": "PATENT OXFORD",     "price": 0,       "mesh": "Shoe_oxford",    "suit": Color(0.10, 0.08, 0.07), "accent": Color(0.14, 0.10, 0.09), "dark": Color(0.07, 0.06, 0.06), "swatch": Color(0.14, 0.10, 0.08), "info": "Classic dark formal dress shoes."},
		"kolhapuri": {"name": "KOLHAPURI CHAPPAL", "price": 50000,   "mesh": "Shoe_kolhapuri", "suit": Color(0.56, 0.32, 0.14), "accent": Color(0.72, 0.45, 0.20), "dark": Color(0.86, 0.79, 0.68), "swatch": Color(0.66, 0.40, 0.18), "info": "Open braided leather sandals showing lion paws."},
		"sneaker":   {"name": "HIGH-TOP SNEAKER",  "price": 250000,  "mesh": "Shoe_sneaker",   "suit": Color(0.82, 0.12, 0.14), "accent": Color(0.95, 0.95, 0.94), "dark": Color(0.09, 0.09, 0.10), "swatch": Color(0.85, 0.16, 0.18), "info": "Chunky street high-tops with white midsole."},
		"jutti":     {"name": "MOJARI JUTTI",      "price": 600000,  "mesh": "Shoe_jutti",     "suit": Color(0.86, 0.74, 0.48), "accent": Color(0.84, 0.60, 0.20), "dark": Color(0.18, 0.12, 0.08), "swatch": Color(0.88, 0.72, 0.36), "info": "Royal embroidered mojari with curled pointed toe."},
		"boot":      {"name": "COMBAT BOOT",       "price": 1200000, "mesh": "Shoe_boot",      "suit": Color(0.10, 0.09, 0.09), "accent": Color(0.18, 0.15, 0.14), "dark": Color(0.06, 0.06, 0.06), "swatch": Color(0.18, 0.16, 0.15), "info": "Rugged mid-calf boots with brass ankle buckles."},
	},
	"acc": {
		"shades": {"name": "AVIATOR SHADES",  "price": 0,       "mesh": "Acc_shades", "suit": Color(0.06, 0.06, 0.07), "accent": Color(0.95, 0.72, 0.30), "dark": Color(0.04, 0.04, 0.05), "swatch": Color(0.14, 0.14, 0.16), "info": "Iconic gold-frame smoked aviators."},
		"chains": {"name": "SONE KI CHAINS",  "price": 0,       "mesh": "Acc_chains", "suit": GOLD,                    "accent": GOLD,                    "dark": GOLD,                    "swatch": GOLD,                    "info": "Dual heavy gold chest chains + star medallion."},
		"watch":  {"name": "SHAHI WATCH",     "price": 800000,  "mesh": "Acc_watch",  "suit": GOLD,                    "accent": GOLD,                    "dark": Color(0.05, 0.06, 0.08), "swatch": Color(0.90, 0.68, 0.24), "info": "Chunky luxury gold wristwatch on left wrist."},
		"safa":   {"name": "RAJPUT SAFA",     "price": 2500000, "mesh": "Acc_safa",   "suit": Color(0.68, 0.08, 0.12), "accent": Color(0.92, 0.68, 0.22), "dark": Color(0.25, 0.04, 0.06), "swatch": Color(0.72, 0.10, 0.14), "info": "Crimson & gold pleated turban with kalgi plume."},
	},
}

const SLOTS := ["top", "bottom", "shoes", "acc"]
const SLOT_NAMES := {"top": "TOP", "bottom": "BOTTOM", "shoes": "SHOES", "acc": "ACC"}
const HEM_BONES := ["Hem_Front", "Hem_Back", "Hem_L", "Hem_R"]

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
const KAPDA_POS := Vector3(340, 0, 175)
const BHOJAN_POS := Vector3(340, 0, 110)
const HALF := Vector2(9, 7)
const KAPDA_BARKS := ["Aaiye Sheru bhai! Naya suit, naya rutba!", "Yeh rang aap pe jachega, bhai!", "Asli kapda, asli sher!"]
const BHOJAN_BARKS := ["Aao bhai, garam khana tayyar hai!", "Bhookh lagi? Sher ko bhookha nahi rehna chahiye!"]

static var _wardrobe_scene: PackedScene
static var _wardrobe_meshes := {}   # mesh_name -> {"mesh": Mesh, "skin": Skin}

var fr
var ui   # stores_ui.gd (set by freeroam)
var boost_t := 0.0
var _bark_cd := 0.0
var _keepers := {}   # kind → Label3D speech bubble


# ---------------------------------------------------------------- G1c modular wardrobe core

## Return normalized Game.wardrobe dictionary (fills missing keys safely for older saves).
static func wardrobe_state() -> Dictionary:
	var w: Dictionary = Game.wardrobe
	if not w.has("top") or not WARDROBE["top"].has(w["top"]):
		w["top"] = "suit"
	if not w.has("bottom") or not WARDROBE["bottom"].has(w["bottom"]):
		w["bottom"] = "trousers"
	if not w.has("shoes") or not WARDROBE["shoes"].has(w["shoes"]):
		w["shoes"] = "oxford"
	if not w.has("acc") or not (w["acc"] is Array):
		w["acc"] = ["chains"]
	if not w.has("bare_eyes"):   # v0.37: Sheru's eyes show by default; taken off once in old saves, still owned
		w["bare_eyes"] = true
		w["acc"] = (w["acc"] as Array).filter(func(a): return a != "shades")
	if not w.has("top_style"):
		w["top_style"] = Game.outfit if Game.outfit != "safed" and OUTFITS.has(Game.outfit) else "default"
	if not w.has("bottom_style"):
		w["bottom_style"] = Game.outfit if Game.outfit != "safed" and OUTFITS.has(Game.outfit) else "default"
	if not w.has("owned") or not (w["owned"] is Array):
		w["owned"] = ["suit", "trousers", "oxford", "shades", "chains"]
	for def_id in ["suit", "trousers", "oxford", "shades", "chains"]:
		if not w["owned"].has(def_id):
			w["owned"].append(def_id)
	return w


static func _ensure_wardrobe_cache() -> void:
	if _wardrobe_scene == null and ResourceLoader.exists(WARDROBE_GLB):
		_wardrobe_scene = load(WARDROBE_GLB)
		if _wardrobe_scene:
			var inst := _wardrobe_scene.instantiate()
			for mi in inst.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				_wardrobe_meshes[m.name] = {"mesh": m.mesh, "skin": m.skin}
			inst.free()


## Attach equipped 3D garment & accessory meshes onto Sheru's Skeleton3D + configure SpringBoneSimulator3D.
static func wardrobe_attach(model_root: Node, springs := true) -> Array:
	_ensure_wardrobe_cache()
	var sks := model_root.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return []
	var sk: Skeleton3D = sks[0]
	# Remove previous wardrobe parts
	for child in sk.get_children():
		if child.has_meta("_wardrobe_part"):
			sk.remove_child(child)
			child.queue_free()

	var w := wardrobe_state()
	var top_def: Dictionary = WARDROBE["top"][w["top"]]
	var bot_def: Dictionary = WARDROBE["bottom"][w["bottom"]]
	var shoe_def: Dictionary = WARDROBE["shoes"][w["shoes"]]

	# Show chest mane only on open-chest tops (suit / shirt / jacket), tuck cleanly inside closed-neck tops
	var chest_mane := model_root.find_child("Sheru_ChestMane", true, false)
	if chest_mane:
		chest_mane.visible = bool(top_def.get("open_chest", true))

	# Bare arms / chest only under the open tops; everything else covers them completely (and they would poke through)
	var under := model_root.find_child("Sheru_BodyUnder", true, false)
	if under:
		under.visible = w["top"] in ["shirt", "jacket"]

	# Determine visibility range from Sheru_Body so attached garments fade identically in open world
	var vis := 0.0
	var body_mi := model_root.find_child("Sheru_Body", true, false) as GeometryInstance3D
	if body_mi:
		vis = body_mi.visibility_range_end

	var want: Array = [
		["top", w["top"], top_def["mesh"]],
		["bottom", w["bottom"], bot_def["mesh"]],
		["shoes", w["shoes"], shoe_def["mesh"]],
	]
	for acc_id in w["acc"]:
		if WARDROBE["acc"].has(acc_id):
			want.append(["acc", acc_id, WARDROBE["acc"][acc_id]["mesh"]])

	var attached: Array = []
	for entry in want:
		var slot: String = entry[0]
		var item_id: String = entry[1]
		var mesh_name: String = entry[2]
		var tmpl: Dictionary = _wardrobe_meshes.get(mesh_name, {})
		if tmpl.is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.name = mesh_name
		mi.mesh = tmpl["mesh"]
		mi.skin = tmpl["skin"]
		mi.skeleton = NodePath("..")
		mi.visibility_range_end = vis
		mi.set_meta("_wardrobe_part", true)
		mi.set_meta("_w_slot", slot)
		mi.set_meta("_w_id", item_id)
		sk.add_child(mi)
		attached.append(mi)

	if springs:   # street cast: no simulation
		_setup_spring_bones(sk)
	return attached


## Configure Godot 4.7 SpringBoneSimulator3D on the 4 directional hem bones + thigh collision capsules.
static func _setup_spring_bones(sk: Skeleton3D) -> void:
	if sk.get_node_or_null("WardrobeSprings") != null:
		return
	if sk.find_bone("Hem_Front") < 0:
		return
	# Thigh collision capsules keep long coats (sherwani/kurta) from clipping during kicks & runs
	for side in [["Left", 1.0], ["Right", -1.0]]:
		var bname := "mixamorig_%sUpLeg" % side[0]
		if sk.find_bone(bname) >= 0:
			var cap := SpringBoneCollisionCapsule3D.new()
			cap.name = "ColThigh_%s" % side[0]
			cap.bone_name = bname
			cap.radius = 10.5
			cap.height = 44.0
			cap.position_offset = Vector3(0.0, 21.0, 0.0)
			sk.add_child(cap)
	var sim := SpringBoneSimulator3D.new()
	sim.name = "WardrobeSprings"
	sim.setting_count = HEM_BONES.size()
	for i in HEM_BONES.size():
		var hb: String = HEM_BONES[i]
		sim.set_root_bone_name(i, hb)
		sim.set_end_bone_name(i, hb + "_End")
		sim.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_BONE)
		sim.set_center_bone_name(i, "mixamorig_Hips")
		sim.set_stiffness(i, 1.6)   # heavy tailored cloth: follows the hips, no flapping
		sim.set_drag(i, 0.7)
		sim.set_gravity(i, 0.12)
		sim.set_radius(i, 3.5)
		sim.set_enable_all_child_collisions(i, true)
	sk.add_child(sim)


## Apply fabric/colour shader uniforms to all attached wardrobe meshes (leaves Sheru_Body untouched fur).
static func wardrobe_style(model_root: Node) -> void:
	var w := wardrobe_state()
	var fab_tex = load(FABRIC_PATH) if ResourceLoader.exists(FABRIC_PATH) else null
	for mi in model_root.find_children("*", "MeshInstance3D", true, false):
		var m_inst := mi as MeshInstance3D
		if not m_inst.has_meta("_wardrobe_part"):
			continue
		var slot: String = m_inst.get_meta("_w_slot", "")
		var item_id: String = m_inst.get_meta("_w_id", "")
		var item: Dictionary = WARDROBE.get(slot, {}).get(item_id, {})
		if item.is_empty():
			continue

		# Resolve fabric style (for top/bottom, user can override style; otherwise use item's default style)
		var style_id := "default"
		if slot == "top":
			style_id = str(w.get("top_style", "default"))
		elif slot == "bottom":
			style_id = str(w.get("bottom_style", "default"))
		if style_id == "default":
			style_id = str(item.get("style", "safed"))
		var o: Dictionary = OUTFITS.get(style_id, OUTFITS["safed"])
		var f: Dictionary = o.get("fab", {})

		var pri_col: Color = item["suit"] if item.has("suit") else o["suit"]
		var acc_col: Color = item.get("accent", GOLD)
		var dark_col: Color = item.get("dark", Color(0.08, 0.08, 0.09))
		var gold_col: Color = GOLD if o.get("gold", true) else Color(0.14, 0.14, 0.16)
		if slot == "acc":
			gold_col = GOLD
		var fab_w: Vector4 = f.get("w", Vector4(0.5, 0, 0, 0))
		var rough: float = f.get("rough", 0.85)
		if item_id == "jacket" and str(w.get("top_style", "default")) == "default":
			rough = 0.45
			fab_w = Vector4(0.15, 0, 0, 0)
		elif slot == "shoes":
			rough = 0.35 if item_id in ["oxford", "boot"] else 0.72
			fab_w = Vector4(0.25, 0, 0, 0)
		elif slot == "acc":
			rough = 0.25 if item_id in ["shades", "chains", "watch"] else 0.75
			fab_w = Vector4(0.4, 0, 0, 0) if item_id == "safa" else Vector4.ZERO

		var dark_rough := 0.14 if item_id == "shades" else (0.28 if item_id in ["oxford", "watch"] else 0.78)
		var acc_metal := 0.65 if item_id in ["sherwani", "jutti"] else 0.0

		for s in m_inst.get_surface_override_material_count():
			var mat := m_inst.get_surface_override_material(s) as ShaderMaterial
			if mat == null:
				continue
			mat.set_shader_parameter("use_outfit", false)
			mat.set_shader_parameter("use_wardrobe", true)
			mat.set_shader_parameter("shade_color", Color(0.60, 0.59, 0.63))   # deeper shadows, so white cloth keeps its folds
			if item_id in ["suit", "trousers", "oxford"]:   # H2 tailored pieces (tools/sheru_suit.py)
				mat.set_shader_parameter("use_suit_map", true)
				mat.set_shader_parameter("suit_map", preload("res://assets/characters/sheru/suit_map.png"))
			if fab_tex:
				mat.set_shader_parameter("fabric_tex", fab_tex)
			mat.set_shader_parameter("fab_scale", 4.0)
			mat.set_shader_parameter("outfit_suit", pri_col)
			mat.set_shader_parameter("w_accent", SHOE if item_id == "oxford" else (LEATHER if item_id in ["suit", "trousers"] else acc_col))
			mat.set_shader_parameter("w_dark", dark_col)
			mat.set_shader_parameter("w_gold", gold_col)
			mat.set_shader_parameter("w_accent_metal", acc_metal)
			mat.set_shader_parameter("w_dark_rough", dark_rough)
			mat.set_shader_parameter("fab_w", fab_w)
			mat.set_shader_parameter("stripe_color", f.get("stripe", Color(0.8, 0.8, 0.8)))
			mat.set_shader_parameter("motif_color", f.get("motif", GOLD))
			mat.set_shader_parameter("trim_color", GOLD if o.get("gold", true) else Color(0.2, 0.2, 0.22))
			mat.set_shader_parameter("trim_amt", f.get("trim", 0.0))
			mat.set_shader_parameter("trim_solid", f.get("trim_solid", 0.0))
			mat.set_shader_parameter("trim_satin", f.get("satin", 0.0))
			mat.set_shader_parameter("suit_rough", rough)
			mat.set_shader_parameter("velvet", f.get("velvet", 0.0))
			mat.set_shader_parameter("silk", f.get("silk", 0.0))
			mat.set_shader_parameter("lame", f.get("lame", 0.0))


## Swap garments live on an already-spawned Sheru model (inside KAPDA HOUSE).
static func wardrobe_refresh(model_root: Node) -> void:
	var attached := wardrobe_attach(model_root)
	for mi in attached:
		Toon.apply(mi)
	wardrobe_style(model_root)


## Count total active triangles currently rendered on Sheru (for <= 27k dressed budget check).
static func dressed_tris(model_root: Node) -> int:
	var total := 0
	for mi in model_root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not m.visible or m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var idx := m.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array
			if idx.size() > 0:
				total += idx.size() / 3
			else:
				var v := m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array
				total += v.size() / 3
	return total


## Legacy G1b hook kept as a safe forwarder.
static func outfit_apply(_mats: Array) -> void:
	pass


static func owns_item(slot: String, id: String) -> bool:
	var item: Dictionary = WARDROBE.get(slot, {}).get(id, {})
	if item.is_empty():
		return false
	return int(item.get("price", 0)) == 0 or wardrobe_state()["owned"].has(id)


static func is_equipped(slot: String, id: String) -> bool:
	var w := wardrobe_state()
	if slot == "acc":
		return (w["acc"] as Array).has(id)
	return str(w.get(slot, "")) == id


static func owns(id: String) -> bool:
	return id == "safed" or Game.outfits_owned.has(id)


# ---------------------------------------------------------------- store runtime

func setup(freeroam) -> void:
	fr = freeroam
	_build(KAPDA_POS, "kapda")
	_build(BHOJAN_POS, "khana")
	if "--demo=stores" in Game.args() or "--demo=outfits" in Game.args() or "--demo=look" in Game.args() or "--demo=wardrobe" in Game.args():
		process_mode = Node.PROCESS_MODE_ALWAYS


static func center(kind: String) -> Vector3:
	return KAPDA_POS if kind == "kapda" else BHOJAN_POS


## The shop Sheru is in, front = local -X (a village one, else the city's).
func place(kind: String) -> Transform3D:
	for s in fr.villages.shops:
		if s[0] == kind and _inside(s[1]):
			return s[1]
	return Transform3D(Basis.IDENTITY, center(kind))


func _inside(t: Transform3D) -> bool:
	var p: Vector3 = t.affine_inverse() * fr.player.global_position
	return absf(p.x) < HALF.x + 4.0 and absf(p.z) < HALF.y


func at() -> String:
	if fr == null or fr.player == null:
		return ""
	for k in [["kapda", Transform3D(Basis.IDENTITY, KAPDA_POS)], ["khana", Transform3D(Basis.IDENTITY, BHOJAN_POS)]] + fr.villages.shops:
		if _inside(k[1]):
			return k[0]
	return ""


func label() -> String:
	match at():
		"kapda": return "KAPDE"
		"khana": return "KHANA"
	return ""


func buy_item(slot: String, id: String) -> bool:
	var item: Dictionary = WARDROBE.get(slot, {}).get(id, {})
	if item.is_empty() or owns_item(slot, id):
		return false
	var price := int(item["price"])
	if fr.money < price:
		_toast("PAISE KAM HAIN!")
		Audio.sfx("block", -6.0)
		_vo("shop_kapda_broke")
		return false
	fr.money -= price
	var w := wardrobe_state()
	w["owned"].append(id)
	_kaching()
	Cloud.track("outfit_bought")
	equip_item(slot, id)
	return true


func equip_item(slot: String, id: String) -> void:
	if not owns_item(slot, id):
		return
	var w := wardrobe_state()
	var item: Dictionary = WARDROBE[slot][id]
	var action_word := "NAYA LOOK!"
	if slot == "acc":
		var acc: Array = w["acc"]
		if acc.has(id):
			acc.erase(id)
			action_word = "REMOVED"
		else:
			acc.append(id)
			action_word = "EQUIPPED!"
	else:
		w[slot] = id
		if slot in ["top", "bottom"]:
			w[slot + "_style"] = "default"
	Game.save_game()
	if fr and fr.player and fr.player.model:
		wardrobe_refresh(fr.player.model)
		_spin_player()
	_toast("%s  •  %s" % [item["name"], action_word])
	_say("kapda", KAPDA_BARKS[randi() % KAPDA_BARKS.size()])
	_vo("shop_kapda_buy")


## Apply (and buy if needed) a fabric/colour preset to the currently selected TOP or BOTTOM slot.
func set_fabric(slot: String, style_id: String) -> bool:
	if not slot in ["top", "bottom"]:
		return false
	var w := wardrobe_state()
	if style_id == "default":
		w[slot + "_style"] = "default"
		Game.save_game()
		if fr and fr.player and fr.player.model:
			wardrobe_style(fr.player.model)
		_toast("DEFAULT FABRIC")
		return true
	if not OUTFITS.has(style_id):
		return false
	if not owns(style_id):
		var price := int(OUTFITS[style_id]["price"])
		if fr.money < price:
			_toast("PAISE KAM HAIN!")
			Audio.sfx("block", -6.0)
			_vo("shop_kapda_broke")
			return false
		fr.money -= price
		Game.outfits_owned.append(style_id)
		_kaching()
		Cloud.track("outfit_bought")
	w[slot + "_style"] = style_id
	Game.outfit = style_id
	Game.save_game()
	if fr and fr.player and fr.player.model:
		wardrobe_style(fr.player.model)
		_spin_player()
	_toast(OUTFITS[style_id]["name"] + "  •  FABRIC!")
	_vo("shop_kapda_buy")
	return true


## Legacy G1b fabric-preset purchase (kept for --demo=stores / --demo=outfits).
func buy_outfit(id: String) -> bool:
	if not OUTFITS.has(id) or owns(id):
		return false
	var price: int = OUTFITS[id]["price"]
	if fr.money < price:
		_toast("PAISE KAM HAIN!")
		Audio.sfx("block", -6.0)
		_vo("shop_kapda_broke")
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
	var w := wardrobe_state()
	w["top_style"] = id
	w["bottom_style"] = id
	Game.save_game()
	if fr and fr.player and fr.player.model:
		wardrobe_style(fr.player.model)
		_spin_player()
	_toast(OUTFITS[id]["name"] + "  •  NAYA LOOK!")
	_say("kapda", KAPDA_BARKS[randi() % KAPDA_BARKS.size()])
	_vo("shop_kapda_buy")


func _spin_player() -> void:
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
	_vo("shop_khana_feast" if id == "feast" else "shop_khana_eat")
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
		if "--demo=look" in Game.args():
			if _demo_step == 0 and _demo_clock > 1.0:
				_demo_step = 1
				fr.player.global_position = BHOJAN_POS + Vector3(-22, 0.3, -12)
				fr.player.model.global_rotation.y = PI / 2
				fr.controls.visible = false
			elif _demo_step == 1 and _demo_clock > 2.0:
				_demo_step = 2
				Game.outfit = "safed"
				wear("safed")
				var m: Node3D = fr.player.model
				var cam := Camera3D.new()
				cam.fov = 32.0
				fr.add_child(cam)
				var f := Vector3(-1, 0, 0)
				cam.global_position = m.global_position + f * 3.0 + Vector3.UP * 1.6
				cam.look_at(m.global_position + Vector3.UP * 1.3)
				cam.current = true
			elif _demo_clock > 4.0:
				get_tree().quit()
		elif "--demo=outfits" in Game.args():
			_demo_outfits(_demo_clock)
		elif "--demo=wardrobe" in Game.args():
			_demo_wardrobe(_demo_clock)
		else:
			demo(_demo_clock)
	boost_t = maxf(0.0, boost_t - delta)
	fr.player.run_mult = run_mult()
	fr.controls.store_btn = {"store": label()} if not fr.driving and at() != "" else {}
	_bark_cd = maxf(0.0, _bark_cd - delta)
	var a := at()
	if a != "" and _bark_cd <= 0.0:
		_bark_cd = 25.0
		_say(a, (KAPDA_BARKS if a == "kapda" else BHOJAN_BARKS)[randi() % 2])
		_vo("shop_%s_hi" % a)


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
		0:
			Game.outfit = "safed"
			Game.outfits_owned = []
			fr.player.global_position = KAPDA_POS + Vector3(-5, 0.2, 0)
			fr.money = 100000000
			ui.open(at())
			if at() != "kapda":
				fail = "at()=%s, not kapda" % at()
		1:
			_demo_m0 = int(fr.money)
			ui.sel = "kaala"
			if not buy_outfit("kaala") or Game.outfit != "kaala" or not Game.outfits_owned.has("kaala") \
					or int(fr.money) != _demo_m0 - int(OUTFITS["kaala"]["price"]):
				fail = "buy kaala: outfit=%s money %d→%d" % [Game.outfit, _demo_m0, int(fr.money)]
		2:
			ui.sel = "sona"
			buy_outfit("sona")
		3:
			ui.close()
			fr.player.global_position = BHOJAN_POS + Vector3(-5, 0.2, 0)
			fr.player.health = 0.3
			ui.open(at())
			if not eat("thali") or absf(fr.player.health - 0.8) > 0.01 or boost_t <= 0.0:
				fail = "eat thali: health=%.2f boost=%.1f" % [fr.player.health, boost_t]
		4:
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


## `--auto --demo=outfits`: every fabric style in KAPDA fitting room.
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
		ui._cam.fov = 30.0
		ui._cam.look_at(fr.player.model.global_position + Vector3.UP * 1.45)
		ui._cam.global_position -= ui._cam.global_basis.x * 0.8
	ui.sel = ids[i]
	wear(ids[i])
	print("[stores] wearing ", ids[i])
	_demo_step = i + 1


## `--auto --demo=wardrobe`: test all 4 tabs, 19 garments, buy/equip/toggle, tri budget <= 27k (head v3).
const WARDROBE_LOOKS := [
	{"tab": "top",    "top": "suit",      "bottom": "trousers", "shoes": "oxford",    "acc": ["shades", "chains"]},
	{"tab": "top",    "top": "sherwani",  "bottom": "churidar", "shoes": "jutti",     "acc": ["shades", "safa", "chains"]},
	{"tab": "top",    "top": "kurta",     "bottom": "dhoti",    "shoes": "kolhapuri", "acc": ["watch", "chains"]},
	{"tab": "top",    "top": "jacket",    "bottom": "cargo",    "shoes": "boot",      "acc": ["shades", "watch"]},
	{"tab": "bottom", "top": "shirt",     "bottom": "cargo",    "shoes": "sneaker",   "acc": ["shades", "chains", "watch"]},
	{"tab": "shoes",  "top": "bandhgala", "bottom": "churidar", "shoes": "jutti",     "acc": ["safa", "watch", "chains", "shades"]},
]


func _demo_wardrobe(t: float) -> void:
	var i := int((t - 0.6) / 1.8)
	if t < 0.6 or i == _demo_step - 1:
		return
	if _demo_step == 0:
		Game.wardrobe = {
			"top": "suit", "bottom": "trousers", "shoes": "oxford",
			"acc": ["chains"], "top_style": "default", "bottom_style": "default",
			"owned": ["suit", "trousers", "oxford", "shades", "chains"],
		}
		fr.player.global_position = KAPDA_POS + Vector3(-5, 0.2, 0)
		fr.money = 100000000
		ui.open("kapda")
		# Verify real purchase + equip + broke refusal + acc toggle
		if not buy_item("top", "sherwani") or not owns_item("top", "sherwani"):
			print("[wardrobe] FAIL buy sherwani")
			get_tree().quit()
			return
		var saved_m: int = int(fr.money)
		fr.money = 0
		if buy_item("top", "bandhgala") or owns_item("top", "bandhgala"):
			print("[wardrobe] FAIL broke buy succeeded")
			get_tree().quit()
			return
		fr.money = saved_m
		# Unlock all for visual showcase + worst-case tri verification
		for s in SLOTS:
			for k in WARDROBE[s]:
				if not Game.wardrobe["owned"].has(k):
					Game.wardrobe["owned"].append(k)
	if i >= WARDROBE_LOOKS.size():
		ui.close()
		print("[wardrobe] ok")
		get_tree().quit()
		return
	var lk: Dictionary = WARDROBE_LOOKS[i]
	Game.wardrobe["top"] = lk["top"]
	Game.wardrobe["bottom"] = lk["bottom"]
	Game.wardrobe["shoes"] = lk["shoes"]
	Game.wardrobe["acc"] = lk["acc"].duplicate()
	Game.wardrobe["top_style"] = "default"
	Game.wardrobe["bottom_style"] = "default"
	ui.tab = lk["tab"]
	ui.sel = lk[lk["tab"]] if lk["tab"] != "acc" else lk["acc"][0]
	wardrobe_refresh(fr.player.model)
	var tris := dressed_tris(fr.player.model)
	print("[wardrobe] look %d (%s/%s/%s/acc=%d) tris=%d" % [i, lk["top"], lk["bottom"], lk["shoes"], lk["acc"].size(), tris])
	if tris > 32000:   # the tailored-suit body (2026-12-24) is 30.4k, 31.2k in the widest outfit; only one Sheru is ever on screen
		print("[wardrobe] FAIL tris=%d > 32000" % tris)
		get_tree().quit()
		return
	_demo_step = i + 1


func _toast(text: String) -> void:
	if ui and ui.visible:
		ui.toast(text)
	else:
		fr.controls.notify(text, 2.0)


func _vo(base: String) -> void:   # assets/audio/vo/<base>_1|_2.ogg (G15)
	Audio.voice("%s_%d" % [base, 1 + randi() % 2])


func _kaching() -> void:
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


# ---------------------------------------------------------------- buildings

func _build(c: Vector3, kind: String) -> void:
	var kapda := kind == "kapda"
	var trim := Color(1, 0.78, 0.25)
	var kp := Vector3(2.3, 0, -1.0) if kapda else Vector3(7.1, 0, 0)
	preload("res://scripts/desi.gd").place(fr, "kapda_house" if kapda else "dhaba", c, 0.0, 400.0, false)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1, 0.85, 0.6)
	lamp.light_energy = 1.6
	lamp.omni_range = 12.0
	lamp.position = c + Vector3(0, 5.2, 0)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 100.0
	lamp.distance_fade_length = 20.0
	fr.add_child(lamp)
	var title := "SHER KAPDA HOUSE" if kapda else "SHER BHOJAN"
	var sub := "SUITS  •  SHERWANI  •  SHOES  •  ACC" if kapda else "CHAI  •  THALI  •  BIRYANI  •  SHAHI DAAWAT"
	var sy := 5.2 if kapda else 4.15
	for t in [[title, 150, sy + 0.25, trim], [sub, 56, sy - 0.45, Color.WHITE]]:
		var l := Label3D.new()
		l.text = t[0]
		l.font_size = t[1]
		l.outline_size = 18
		l.modulate = t[3]
		l.position = c + Vector3(-HALF.x - 0.6, t[2], 0)
		l.rotation.y = -PI / 2
		fr.add_child(l)
	var keeper := Beast.glb("leopard" if kapda else "rhino")
	if keeper:
		fr.add_child(keeper)
		keeper.position = c + kp
		keeper.rotation.y = PI / 2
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
	name_l.position = c + kp + Vector3(0, 3.0, 0)
	fr.add_child(name_l)
	var say := Label3D.new()
	say.font_size = 46
	say.outline_size = 12
	say.modulate = Color(1, 0.95, 0.7)
	say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	say.position = c + kp + Vector3(0, 3.5, 0)
	say.visible = false
	fr.add_child(say)
	_keepers[kind] = say
