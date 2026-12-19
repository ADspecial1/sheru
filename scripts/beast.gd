class_name Beast
## Builds placeholder animal-boss characters from primitive meshes.
## Model faces -Z. Named pivots (LegL, LegR, ArmL, ArmR, Tail) are animated by owners.

static var _mat_cache := {}
static var vis_range := 0.0   # open world sets ~90 m for characters; fight scenes keep 0 (no limit)

## Kinds with a baked fighter GLB (assets/characters/<name>/<name>.glb, built by tools/build_fighter.py).
const GLB_KINDS := {"lion": "sheru", "tiger": "vikrant", "karan": "karan",
	"hyena": "hyena", "jackal": "jackal", "rhino": "rhino", "leopard": "leopard", "old_lion": "rana", "zara": "zara", "panther": "panther", "meera": "meera",
	"bear": "bhalu", "bhalu": "bhalu", "snake": "naag", "naag": "naag"}
const GLB_SCALE := 1.25                 # GLBs are 1.9 m, Beast models ~2.4 m
const KIND_SCALE := {"rhino": 1.12, "bhalu": 1.3}   # bruisers: bigger than the shared base body


## Baked, toon-shaded GLB model for a campaign kind (checked first) or its base kind; null if none.
## Faces -Z like build(). Its AnimationPlayer: Beast.anim(model).
static func glb(kind: String, base := "") -> Node3D:
	var gk: String = GLB_KINDS.get(kind, GLB_KINDS.get(base, ""))
	var path := "res://assets/characters/%s/%s.glb" % [gk, gk]
	if gk == "" or not ResourceLoader.exists(path):
		return null
	var model := Node3D.new()
	model.add_to_group("chars")   # camera_rig fades characters the camera is inside
	var m: Node3D = load(path).instantiate()
	m.scale = Vector3.ONE * GLB_SCALE * KIND_SCALE.get(gk, 1.0)
	m.rotation.y = PI   # GLB faces +Z
	model.add_child(m)
	if gk == "sheru":
		preload("res://scripts/stores.gd").wardrobe_attach(m)   # G1c modular 3D garments + hem spring bones
	Toon.apply(m)
	if gk == "sheru":
		preload("res://scripts/stores.gd").wardrobe_style(m)    # fabric/colour uniforms on garment meshes only
	for gi in m.find_children("*", "GeometryInstance3D", true, false):   # phone budget: 15-30k tris each
		(gi as GeometryInstance3D).visibility_range_end = vis_range
	var ap := anim(model)
	for c in ["idle", "walk_fwd", "walk_back", "dazed", "stand", "talk", "tied", "walk", "run", "idle_casual"]:
		if ap.has_animation(c):
			ap.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	return model


static func anim(model: Node3D) -> AnimationPlayer:
	var a := model.find_children("*", "AnimationPlayer", true, false)
	return a[0] if a.size() > 0 else null


static func mat(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [c.to_html(), rough, metal]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	_mat_cache[key] = m
	return m


static func part(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3,
		scl := Vector3.ONE, rot := Vector3.ZERO, rough := 0.8, metal := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, rough, metal)
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	parent.add_child(mi)
	return mi


## World-space tiled photo texture (assets/world/tex/<name>.jpg, CC0 Poly Haven): `tile` metres per repeat.
static func tex_mat(name: String, tile: float, tint := Color.WHITE, rough := 0.85) -> StandardMaterial3D:
	var key := "tex_%s_%s_%s" % [name, tile, tint.to_html()]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/world/tex/%s.jpg" % name)
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / tile
	_mat_cache[key] = m
	return m


static func sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return s


static func capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 12
	c.rings = 4
	return c


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func pivot(parent: Node3D, name: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = name
	p.position = pos
	parent.add_child(p)
	return p


## kind: "lion" or "tiger"
static func build(kind: String, fur: Color, suit: Color, accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var fur_light := fur.lightened(0.35)
	var black := Color(0.06, 0.06, 0.07)
	var gold := Color(1.0, 0.78, 0.25)

	# Legs (trousers + shoes)
	for side in [-1, 1]:
		var leg := pivot(root, "LegL" if side < 0 else "LegR", Vector3(0.17 * side, 0.95, 0))
		part(leg, capsule(0.13, 0.9), suit.darkened(0.15), Vector3(0, -0.45, 0))
		part(leg, box(Vector3(0.22, 0.12, 0.34)), Color(0.25, 0.13, 0.06), Vector3(0, -0.9, -0.06), Vector3.ONE, Vector3.ZERO, 0.3)

	# Torso (suit), shirt, pocket square
	part(root, capsule(0.33, 0.95), suit, Vector3(0, 1.38, 0), Vector3(1, 1, 0.75), Vector3.ZERO, 0.5)
	part(root, box(Vector3(0.16, 0.34, 0.05)), Color(0.95, 0.95, 0.92), Vector3(0, 1.62, -0.235))
	part(root, box(Vector3(0.1, 0.07, 0.03)), accent, Vector3(0.16, 1.58, -0.25))

	# Arms with paws, gold kada on right wrist
	for side in [-1, 1]:
		var arm := pivot(root, "ArmL" if side < 0 else "ArmR", Vector3(0.43 * side, 1.72, 0))
		part(arm, capsule(0.1, 0.75), suit, Vector3(0, -0.35, 0), Vector3.ONE, Vector3.ZERO, 0.5)
		part(arm, sphere(0.12), fur, Vector3(0, -0.76, 0))
		if side > 0:
			var t := TorusMesh.new()
			t.inner_radius = 0.09
			t.outer_radius = 0.13
			part(arm, t, gold, Vector3(0, -0.64, 0), Vector3.ONE, Vector3.ZERO, 0.2, 1.0)

	# Head
	var head := pivot(root, "Head", Vector3(0, 2.1, 0))
	part(head, sphere(0.3), fur, Vector3.ZERO)
	part(head, sphere(0.16), fur_light, Vector3(0, -0.08, -0.25), Vector3(1.1, 0.8, 1))
	part(head, box(Vector3(0.11, 0.06, 0.06)), black, Vector3(0, -0.02, -0.4))
	# Aviators
	part(head, box(Vector3(0.44, 0.09, 0.05)), black, Vector3(0, 0.08, -0.27), Vector3.ONE, Vector3.ZERO, 0.1, 0.6)
	# Ears
	for side in [-1, 1]:
		part(head, sphere(0.085), fur.darkened(0.1), Vector3(0.21 * side, 0.27, 0.03))

	var spot := Color(0.18, 0.11, 0.05)
	match kind:
		"lion", "old_lion":
			var mane := fur.darkened(0.55) if kind == "lion" else Color(0.72, 0.7, 0.66)
			part(head, sphere(0.46), mane, Vector3(0, -0.02, 0.2), Vector3(1.05, 1.1, 0.8), Vector3.ZERO, 1.0)
			part(root, sphere(0.38), mane, Vector3(0, 1.82, 0.14), Vector3(1.1, 1, 0.8), Vector3.ZERO, 1.0)
		"tiger":
			for i in 3:
				part(head, box(Vector3(0.05, 0.03, 0.22)), black, Vector3(-0.08 + 0.08 * i, 0.28, -0.05))
			for side in [-1, 1]:
				part(head, box(Vector3(0.03, 0.18, 0.04)), black, Vector3(0.29 * side, 0.02, -0.05))
			part(head, sphere(0.14), Color(0.95, 0.93, 0.88), Vector3(0, -0.12, -0.2), Vector3(1.4, 0.7, 1))
		"hyena":
			for p in [Vector3(-0.15, 0.15, -0.18), Vector3(0.16, 0.1, -0.2), Vector3(0.0, 0.25, -0.12), Vector3(-0.22, -0.05, -0.1)]:
				part(head, sphere(0.045), spot, p)
			for side in [-1, 1]:
				part(head, sphere(0.12), fur.darkened(0.25), Vector3(0.22 * side, 0.27, 0.03))
			part(head, sphere(0.15), fur.darkened(0.35), Vector3(0, -0.06, -0.3), Vector3(0.9, 0.7, 1.2))
			# mohawk ridge
			part(head, box(Vector3(0.06, 0.12, 0.45)), fur.darkened(0.5), Vector3(0, 0.3, 0.1))
		"jackal":
			for side in [-1, 1]:
				part(head, cone(0.08, 0.28), fur.darkened(0.2), Vector3(0.17 * side, 0.36, 0.02))
			part(head, sphere(0.13), fur.lightened(0.3), Vector3(0, -0.06, -0.33), Vector3(0.8, 0.7, 1.5))
		"rhino":
			part(head, sphere(0.2), fur.lightened(0.1), Vector3(0, -0.08, -0.28), Vector3(1.2, 0.9, 1.1))
			part(head, cone(0.08, 0.32), Color(0.9, 0.88, 0.8), Vector3(0, 0.12, -0.42), Vector3.ONE, Vector3(-0.5, 0, 0))
			part(head, cone(0.05, 0.16), Color(0.9, 0.88, 0.8), Vector3(0, 0.22, -0.3), Vector3.ONE, Vector3(-0.3, 0, 0))
		"leopard":
			for p in [Vector3(-0.15, 0.15, -0.18), Vector3(0.16, 0.12, -0.2), Vector3(0.0, 0.26, -0.1), Vector3(-0.24, 0.0, -0.08), Vector3(0.24, -0.02, -0.08), Vector3(0.08, 0.2, -0.22)]:
				part(head, sphere(0.035), spot, p)

	# Tail
	var tail := pivot(root, "Tail", Vector3(0, 1.0, 0.24))
	tail.rotation.x = -0.9  # tip toward +Z (back); model faces -Z
	part(tail, capsule(0.045, 0.85), fur, Vector3(0, -0.4, 0))
	if kind == "lion" or kind == "old_lion":
		part(tail, sphere(0.09), fur.darkened(0.55), Vector3(0, -0.85, 0))
	if kind == "rhino":
		root.scale = Vector3(1.25, 1.12, 1.25)
	elif kind == "jackal":
		root.scale = Vector3(0.92, 0.95, 0.92)
	return root


static func cone(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 10
	return c


static func animate_walk(model: Node3D, phase: float, amount: float) -> void:
	var s := sin(phase) * 0.75 * amount
	model.get_node("LegL").rotation.x = s
	model.get_node("LegR").rotation.x = -s
	model.get_node("ArmL").rotation.x = -s * 0.8
	model.get_node("ArmR").rotation.x = s * 0.8
	model.get_node("Tail").rotation.z = sin(phase * 0.5) * 0.4


## Put weapon `id` (Game.WEAPONS) in the model's right hand. Model must be in the tree.
static func arm(model: Node3D, id: String) -> void:
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var sk: Skeleton3D = sks[0]
	var bone := -1
	for i in sk.get_bone_count():
		if sk.get_bone_name(i).ends_with("RightHand"):
			bone = i
	if bone < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_idx = bone
	sk.add_child(att)
	var w := Node3D.new()   # weapon in metres, cancels the armature/GLB scale
	att.add_child(w)
	w.scale = Vector3.ONE / att.global_transform.basis.get_scale()
	if preload("res://scripts/weapon_models.gd").attach(w, id):   # owner's 3D weapon design; boxes below are the fallback
		return
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.76, 0.3)
	gold.metallic = 0.45   # full metal reads black without an env map
	gold.roughness = 0.3
	var part := func(mesh: Mesh, pos: Vector3, rot := Vector3.ZERO, mat: Material = gold) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = pos
		mi.rotation = rot
		w.add_child(mi)
	match id:
		"mukke":   # four gold rings across the knuckles
			for k in 4:
				var t := TorusMesh.new()
				t.inner_radius = 0.022
				t.outer_radius = 0.034
				part.call(t, Vector3(-0.045 + k * 0.03, 0.09, 0.0), Vector3(0, 0, PI / 2))
		"chhadi":  # ivory cane with gold knob, held across the fist
			var ivory := StandardMaterial3D.new()
			ivory.albedo_color = Color(0.95, 0.92, 0.85)
			ivory.roughness = 0.35
			var c := CylinderMesh.new()
			c.top_radius = 0.02
			c.bottom_radius = 0.016
			c.height = 1.1
			part.call(c, Vector3(0.25, 0.06, 0), Vector3(0, 0, PI / 2), ivory)
			var knob := SphereMesh.new()
			knob.radius = 0.045
			knob.height = 0.09
			part.call(knob, Vector3(-0.32, 0.06, 0))
		"hathoda":  # gold hammer: grip through the fist, head on top
			var g := CylinderMesh.new()
			g.top_radius = 0.022
			g.bottom_radius = 0.022
			g.height = 0.55
			part.call(g, Vector3(-0.14, 0.06, 0), Vector3(0, 0, PI / 2))
			var head := BoxMesh.new()
			head.size = Vector3(0.16, 0.16, 0.32)
			part.call(head, Vector3(-0.44, 0.06, 0))
