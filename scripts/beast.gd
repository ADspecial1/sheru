class_name Beast
## Builds placeholder animal-boss characters from primitive meshes.
## Model faces -Z. Named pivots (LegL, LegR, ArmL, ArmR, Tail) are animated by owners.

static var _mat_cache := {}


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
