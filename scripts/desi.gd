extends RefCounted
class_name Desi
## G2 desi street kit placement (assets/world/desi/*.glb from tools/make_desi.py).
## `Desi.place(parent, "kapda_house", pos, yaw)` instances the GLB (its *-colonly walls come along as StaticBodies)
## and swaps the desi_<grain> materials for the shared world-triplanar grain (props-session palette), so the kit
## matches the city buildings. Buildings: front = local -X (the road), 18 x 14 m, origin = floor centre.

const GRAIN := {   # material name -> [texture, tile m, tint, roughness]
	"desi_plaster": ["plaster", 4.0, Color(0.98, 0.93, 0.82), 0.8],
	"desi_plaster_haldi": ["plaster", 4.0, Color(0.86, 0.72, 0.46), 0.85],
	"desi_concrete": ["concrete", 4.0, Color(0.72, 0.70, 0.67), 0.85],
	"desi_tin": ["tin", 3.0, Color(0.75, 0.77, 0.8), 0.5],
	"desi_planks": ["planks", 2.0, Color(0.62, 0.45, 0.32), 0.8],
	"desi_brick": ["brick", 3.0, Color(1, 1, 1), 0.9],
}


## Lettering per building, in the building's own space, facing -X (the road). Godot's TextServer shapes the Hindi
## (Blender can't), font Teko (Latin + Devanagari). [text, position, size, colour, outline colour]
const SIGNS := {
	"kapda_house": [["SHER KAPDA HOUSE", Vector3(-9.36, 5.5, 0), 160, Color(1, 0.82, 0.35), Color(0.25, 0.02, 0.04)],
		["शेर कपड़ा हाउस", Vector3(-9.36, 4.92, 0), 115, Color(1, 0.95, 0.85), Color(0.25, 0.02, 0.04)]],
	"dhaba": [["SHER DA DHABA", Vector3(-9.1, 2.92, 0), 130, Color(0.7, 0.06, 0.05), Color(1, 0.9, 0.5)],
		["शेर दा ढाबा", Vector3(-9.1, 2.5, 0), 90, Color(0.15, 0.1, 0.05), Color(1, 0.9, 0.5)],
		["MENU\nCHAI ........ ₹20\nSAMOSA ...... ₹30\nVADA PAV .... ₹40\nTHALI ....... ₹250\nBIRYANI ..... ₹400", Vector3(-8.8, 1.95, 6.6), 30, Color(0.97, 0.96, 0.9), Color(0.1, 0.25, 0.15)]],
}


const SMALL := ["chai", "panipuri", "paan", "fruit", "dhol", "boot", "paper"]   # G8: hand-cart props end at 150 m


static func place(parent: Node, name: String, pos: Vector3, yaw := 0.0, vis := 400.0, signs := true) -> Node3D:
	if name in SMALL:
		vis = minf(vis, 150.0)
	var n: Node3D = load("res://assets/world/desi/%s.glb" % name).instantiate()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m and GRAIN.has(m.resource_name):
				var g: Array = GRAIN[m.resource_name]
				mi.set_surface_override_material(i, Beast.tex_mat(g[0], g[1], g[2], g[3]))
		if vis > 0.0:
			mi.visibility_range_end = vis
	if signs:
		var font: Font = load("res://assets/fonts/Teko.ttf")
		for sg: Array in SIGNS.get(name, []):
			var l := Label3D.new()
			l.text = sg[0]
			l.font = font
			l.font_size = sg[2]
			l.modulate = sg[3]
			l.outline_modulate = sg[4]
			l.outline_size = 10
			l.position = sg[1]
			l.rotation.y = -PI / 2   # faces -X, the road
			l.visibility_range_end = vis
			n.add_child(l)
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)
	return n
