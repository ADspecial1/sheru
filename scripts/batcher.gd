extends RefCounted
## Phone performance: turns many static box meshes (roads, sidewalks, walls, palace parts) into one
## MultiMesh per (material, 80 m map cell), so they cost a few draw calls instead of thousands.
## Takes BoxMesh MeshInstance3Ds that are direct children of `root` or of its direct StaticBody3D children
## (collision stays). Run once after the world is built. Skips nodes in group "nobatch".


static func run(root: Node3D, cell := 160.0, vis_end := 0.0) -> int:
	_lean_all(root)
	var groups := {}
	var victims: Array[MeshInstance3D] = []
	var cand: Array = []
	for c in root.get_children():
		if c is MeshInstance3D:
			cand.append(c)
		elif c is StaticBody3D:
			for g in c.get_children():
				if g is MeshInstance3D:
					cand.append(g)
	var inv := root.global_transform.affine_inverse()
	var unit := BoxMesh.new()
	var shapes := {}   # primitive signature → one shared mesh (cylinders, spheres, tori, prisms: same shape = same mesh)
	for mi: MeshInstance3D in cand:
		if not (mi.mesh is PrimitiveMesh) or mi.material_override == null or not mi.visible \
				or mi.get_child_count() > 0 or mi.is_in_group("nobatch"):
			continue
		var t: Transform3D = inv * mi.global_transform
		var mat := mi.material_override
		var tint := _plain(mat) if mi.mesh is BoxMesh else ""   # plain-colour boxes: one MultiMesh per finish, colour per instance
		var cellkey := "%s_%d_%d" % [tint if tint else str(mat.get_instance_id()), floori(t.origin.x / cell), floori(t.origin.z / cell)]
		var key: String
		var mesh: Mesh
		var xf: Transform3D
		if mi.mesh is BoxMesh:   # boxes: one unit box scaled per instance, no shadows (walls/roads)
			key = "box_" + cellkey
			mesh = unit
			xf = t * Transform3D(Basis.from_scale((mi.mesh as BoxMesh).size), Vector3.ZERO)
		else:                    # other primitives: grouped by exact shape, keep the source's shadow setting
			var sig := _sig(mi.mesh)
			if not shapes.has(sig):
				shapes[sig] = mi.mesh
			key = "%s_%d_%s" % [sig, mi.cast_shadow, cellkey]
			mesh = shapes[sig]
			xf = t
		if not groups.has(key):
			groups[key] = {"mat": _tinted(mat) if tint else mat, "xf": [], "col": [], "tint": tint != "", "mesh": mesh, "shadow": mi.cast_shadow if mesh != unit else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF}
		groups[key]["xf"].append(xf)
		groups[key]["col"].append((mat as StandardMaterial3D).albedo_color if tint else Color.WHITE)
		victims.append(mi)
	for key in groups:
		var g: Dictionary = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = g["tint"]
		mm.mesh = g["mesh"]
		mm.instance_count = g["xf"].size()
		for i in g["xf"].size():
			mm.set_instance_transform(i, g["xf"][i])
			if g["tint"]:
				mm.set_instance_color(i, g["col"][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = g["mat"]
		mmi.cast_shadow = g["shadow"]   # boxes (walls/roads): off for the phone shadow budget; other shapes as they were
		if vis_end > 0.0:
			mmi.visibility_range_end = vis_end
		root.add_child(mmi)
	for mi in victims:
		mi.free()
	return victims.size()


## G8: a plain StandardMaterial3D (colour [+ albedo texture] + roughness/metal) → key of its finish; "" = keep the material as is.
static func _plain(m: Material) -> String:
	var s := m as StandardMaterial3D
	if s == null or s.normal_texture or s.emission_enabled or s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
			or s.albedo_color.a < 1.0 or s.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or s.vertex_color_use_as_albedo or s.next_pass:
		return ""
	var tex := ""   # textured (e.g. Beast.tex_mat triplanar grain): same texture + tiling merge, tint goes per instance
	if s.albedo_texture:
		tex = "%s_%s_%s_%s" % [s.albedo_texture.resource_path, s.uv1_scale, s.uv1_triplanar, s.uv1_world_triplanar]
	return "plain_%.2f_%.2f_%.2f_%s" % [s.roughness, s.metallic, s.metallic_specular, tex]


static var _tints := {}
## The shared white copy of a plain material whose albedo comes from the MultiMesh instance colour.
static func _tinted(m: StandardMaterial3D) -> StandardMaterial3D:
	var key := _plain(m)
	if not _tints.has(key):
		var t: StandardMaterial3D = m.duplicate()
		t.albedo_color = Color.WHITE
		t.vertex_color_use_as_albedo = true
		t.vertex_color_is_srgb = true   # instance colours are the same sRGB Colors the source materials used
		_tints[key] = t
	return _tints[key]


## Shape signature of a primitive mesh: class + every stored property (radii, height, segments...).
static func _sig(m: PrimitiveMesh) -> String:
	var parts := [m.get_class()]
	for p in m.get_property_list():
		if p["usage"] & PROPERTY_USAGE_STORAGE and p["name"] not in ["resource_name", "resource_path", "resource_local_to_scene", "material"]:
			parts.append(str(m.get(p["name"])))
	return "|".join(parts)


## Godot's primitive defaults are heavy (cylinder 64 sides, sphere 64x32, torus 64x32 = ~4k tris each). Cap the segments
## by on-screen size (world radius incl. node scale) so thin poles/globes/rings cost tens of tris; big domes keep up to 48.
## Only ever lowers counts; one shared lean mesh per (shape, segments).
static var _lean := {}


static func _lean_all(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if not (m is CylinderMesh or m is SphereMesh or m is TorusMesh or m is CapsuleMesh):
			continue
		var sc: Vector3 = (mi as Node3D).global_transform.basis.get_scale()
		var s := maxf(sc.x, maxf(sc.y, sc.z))
		var r := 0.0
		if m is CylinderMesh:
			r = maxf(m.top_radius, m.bottom_radius)
		elif m is SphereMesh or m is CapsuleMesh:
			r = m.radius
		else:
			r = m.outer_radius
		var seg := clampi(int(12.0 + r * s * 10.0), 10, 48)   # 0.05 m pole → 10, 0.5 m column → 17, 3.6 m dome → 48
		var key := "%d_%d" % [m.get_instance_id(), seg]
		if not _lean.has(key):
			var n: PrimitiveMesh = m.duplicate()
			if n is CylinderMesh:
				n.radial_segments = mini(n.radial_segments, seg)
				n.rings = mini(n.rings, 1)
			elif n is SphereMesh:
				n.radial_segments = mini(n.radial_segments, seg)
				n.rings = mini(n.rings, maxi(seg / 2, 6))
			elif n is CapsuleMesh:
				n.radial_segments = mini(n.radial_segments, seg)
				n.rings = mini(n.rings, 4)
			else:
				n.rings = mini(n.rings, seg)
				n.ring_segments = mini(n.ring_segments, 10)
			_lean[key] = n
		(mi as MeshInstance3D).mesh = _lean[key]


## G8: repeated GLB meshes (city buildings) → one MultiMesh per (mesh + its materials, cell). Each MeshInstance3D in `mis`
## may carry meta "tint" (its wall colour): surfaces whose plain material has exactly that colour take the shared white
## copy and get the colour per instance, so differently painted copies of one model still share a batch. Collision stays.
static var _mesh_copies := {}


static func meshes(root: Node3D, mis: Array, cell := 160.0, vis_end := 0.0) -> int:
	var inv := root.global_transform.affine_inverse()
	var groups := {}
	for mi: MeshInstance3D in mis:
		var mesh := mi.mesh
		var tint: Color = mi.get_meta("tint", Color(0, 0, 0, 0))
		var mats := []
		var sig := str(mesh.get_instance_id())
		var tinted := false
		for si in mesh.get_surface_count():
			var m := mi.get_active_material(si)
			if m is StandardMaterial3D and tint.a > 0.0 and (m as StandardMaterial3D).albedo_color == tint and _plain(m) != "":
				m = _tinted(m)
				tinted = true
			mats.append(m)
			sig += "_%d" % (m.get_instance_id() if m else 0)
		if not _mesh_copies.has(sig):   # one mesh copy per material set, shared by every cell
			var copy: Mesh = mesh.duplicate()
			for si in mats.size():
				copy.surface_set_material(si, mats[si])
			_mesh_copies[sig] = copy
		var t: Transform3D = inv * mi.global_transform
		var key := "%s_%d_%d" % [sig, floori(t.origin.x / cell), floori(t.origin.z / cell)]
		if not groups.has(key):
			groups[key] = {"mesh": _mesh_copies[sig], "xf": [], "col": [], "tint": tinted, "shadow": mi.cast_shadow}
		groups[key]["xf"].append(t)
		groups[key]["col"].append(tint if tinted else Color.WHITE)
	for key in groups:
		var g: Dictionary = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = g["tint"]
		mm.mesh = g["mesh"]
		mm.instance_count = g["xf"].size()
		for i in g["xf"].size():
			mm.set_instance_transform(i, g["xf"][i])
			if g["tint"]:
				mm.set_instance_color(i, g["col"][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = g["shadow"]
		if vis_end > 0.0:
			mmi.visibility_range_end = vis_end   # measured to the batch's AABB centre
		root.add_child(mmi)
	for mi in mis:
		mi.free()
	return mis.size()
