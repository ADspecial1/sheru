extends RefCounted
## Owner's weapon designs (art/weapons_concept, art/weapons_ref) as 3D: assets/weapons/<id>.glb, built by tools/make_weapons.py.
## In the GLB: metres, barrel / blade along -Z, up +Y, the right fist at the origin; empties Muzzle, Fore, Mag, Eject.

const BIG := 1.25   # Sheru is 2.4 m: real sizes looked like toys in his paws (Beast.GLB_SCALE)
const BIGGER := {"pistol": 1.4, "revolver": 1.3, "toofan": 1.15}   # short guns vanish in lion paws
## surface name -> [texture, tint, metallic, roughness, glow]
const MATS := {"gold": ["gold", Color(1, 1, 1), 0.5, 0.28, 0.0], "engraved": ["engraved", Color(1, 0.95, 0.85), 0.5, 0.33, 0.0], "black": ["black", Color(1, 1, 1), 0.4, 0.42, 0.0],
	"marble": ["marble", Color(0.5, 0.5, 0.52), 0.3, 0.35, 0.0], "carbon": ["carbon", Color(1, 1, 1), 0.25, 0.38, 0.0], "steel": ["steel", Color(1, 1, 1), 0.5, 0.3, 0.0],
	"rust": ["rust", Color(0.85, 0.85, 0.85), 0.2, 0.75, 0.0], "hazard": ["hazard", Color(0.9, 0.9, 0.9), 0.1, 0.7, 0.0], "wood": ["wood", Color(1, 1, 1), 0.0, 0.42, 0.0],
	"wrap": ["wrap", Color(0.9, 0.9, 0.9), 0.0, 0.9, 0.0], "grip": ["black", Color(0.9, 0.9, 0.9), 0.0, 0.8, 0.0], "cash": ["cash", Color(1, 1, 1), 0.0, 0.85, 0.0],
	"copper": ["", Color(0.72, 0.36, 0.2), 0.5, 0.4, 0.0], "ivory": ["", Color(0.9, 0.86, 0.76), 0.0, 0.35, 0.0], "glow": ["", Color(0.05, 0.42, 0.75), 0.0, 0.4, 0.75],
	"ruby": ["", Color(0.6, 0.02, 0.06), 0.2, 0.2, 0.0], "glass": ["", Color(0.05, 0.09, 0.14), 0.4, 0.08, 0.0], "dial": ["", Color(0.85, 0.82, 0.74), 0.0, 0.5, 0.0]}
static var _mats := {}


static func path(id: String) -> String:
	return "res://assets/weapons/%s.glb" % id


static func _mat(k: String) -> StandardMaterial3D:
	if not _mats.has(k):
		var d: Array = MATS[k]
		var m := StandardMaterial3D.new()
		m.resource_name = k
		m.vertex_color_use_as_albedo = true   # baked shade in the corners
		if d[0] != "":
			m.albedo_texture = load("res://assets/weapons/tex/%s.png" % d[0])
		m.albedo_color = d[1]
		m.metallic = d[2]
		m.roughness = d[3]
		if d[4] > 0.0:
			m.emission_enabled = true
			m.emission = Color(0.1, 0.65, 1.0)
			m.emission_energy_multiplier = d[4]
		_mats[k] = m
	return _mats[k]


## The model at game size, null when there is none.
static func make(id: String) -> Node3D:
	if not ResourceLoader.exists(path(id)):
		return null
	var n: Node3D = load(path(id)).instantiate()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():   # the mesh is shared: set once, right for every copy
			var k := mi.mesh.surface_get_material(i).resource_name
			if MATS.has(k) and mi.mesh.surface_get_material(i) != _mat(k):
				mi.mesh.surface_set_material(i, _mat(k))
	n.scale = Vector3.ONE * BIG * BIGGER.get(id, 1.0)
	return n


## A named point of a make() model, in metres from the fist.
static func point(n: Node3D, nm: String) -> Vector3:
	var e := n.find_child(nm, true, false) as Node3D
	return e.position * n.scale.x if e else Vector3.ZERO


## Melee weapon or bomb in the right fist. w: a node on the RightHand bone, in metres. The blade leaves on the thumb side (+X).
static func attach(w: Node3D, id: String) -> bool:
	var m := make(id)
	if m == null:
		return false
	w.add_child(m)
	m.position = Vector3(0, 0.1, 0.035)
	if id == "mukke":   # rings over the knuckles, lion outside
		m.basis = Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)).scaled(Vector3.ONE * BIG * 1.5)
		m.position = Vector3(0, 0.13, 0.0)
	else:   # tipped towards the fingers: in the boxing guard the blade stands up in front of him, not behind his mane
		m.basis = (Basis(Vector3.BACK, 0.95) * Basis(Vector3.UP, -PI / 2)).scaled(m.scale)
	return true
