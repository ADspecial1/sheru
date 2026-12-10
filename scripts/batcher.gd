extends RefCounted
## Phone performance: turns many static box meshes (roads, sidewalks, walls, palace parts) into one
## MultiMesh per (material, 80 m map cell), so they cost a few draw calls instead of thousands.
## Takes BoxMesh MeshInstance3Ds that are direct children of `root` or of its direct StaticBody3D children
## (collision stays). Run once after the world is built. Skips nodes in group "nobatch".


static func run(root: Node3D, cell := 80.0, vis_end := 0.0) -> int:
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
	for mi: MeshInstance3D in cand:
		if not (mi.mesh is BoxMesh) or mi.material_override == null or not mi.visible \
				or mi.get_child_count() > 0 or mi.is_in_group("nobatch"):
			continue
		var t: Transform3D = inv * mi.global_transform
		var key := "%d_%d_%d" % [mi.material_override.get_instance_id(), floori(t.origin.x / cell), floori(t.origin.z / cell)]
		if not groups.has(key):
			groups[key] = {"mat": mi.material_override, "xf": []}
		groups[key]["xf"].append(t * Transform3D(Basis.from_scale((mi.mesh as BoxMesh).size), Vector3.ZERO))
		victims.append(mi)
	var unit := BoxMesh.new()
	for key in groups:
		var g: Dictionary = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = unit
		mm.instance_count = g["xf"].size()
		for i in g["xf"].size():
			mm.set_instance_transform(i, g["xf"][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = g["mat"]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # walls/roads: phone shadow budget
		if vis_end > 0.0:
			mmi.visibility_range_end = vis_end
		root.add_child(mmi)
	for mi in victims:
		mi.free()
	return victims.size()
