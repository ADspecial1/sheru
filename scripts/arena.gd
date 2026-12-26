class_name Arena
## Side-view fight sets. Fighters stand on z=0, camera looks down -Z.

static func glow(c: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


## tex: a CC0 world texture (assets/world/tex) tinted by the colour, else flat (G19: flat primaries read as doodles)
static func mesh(root: Node3D, m: Mesh, color: Color, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO, tex := "", tile := 2.0) -> MeshInstance3D:
	var mi := Beast.part(root, m, color, pos, scl, rot)
	if tex != "":
		mi.material_override = Beast.tex_mat(tex, tile, muted(color))
	return mi


## Real-world paint: pull saturated primaries toward grey a little (same hue, less toy).
static func muted(c: Color, k := 0.3) -> Color:
	var g := c.get_luminance()
	return c.lerp(Color(g, g, g), k)


## Many small parts → ONE mesh (one draw call). parts = [[Mesh, Transform3D], …]
static func merged(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	for p in parts:
		st.append_from(p[0], 0, p[1])
	return st.commit()


static func at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## 6 m shipping container: corrugated skin, corner posts, rails (one shared mesh).
static var _cont_mesh: ArrayMesh
static func container(root: Node3D, c: Color, pos: Vector3) -> void:
	if _cont_mesh == null:
		var parts := [[Beast.box(Vector3(5.9, 2.5, 2.3)), at(0, 0, 0)]]
		for i in 19:
			parts.append([Beast.box(Vector3(0.15, 2.3, 0.1)), at(-2.7 + i * 0.3, 0, 1.18)])
		for x in [-2.95, 2.95]:
			parts.append([Beast.box(Vector3(0.18, 2.6, 0.2)), at(x, 0, 1.2)])
		for y in [-1.22, 1.22]:
			parts.append([Beast.box(Vector3(6.0, 0.16, 0.2)), at(0, y, 1.2)])
		_cont_mesh = merged(parts)
	mesh(root, _cont_mesh, c, pos, Vector3.ONE, Vector3.ZERO, "tin", 1.2)


## Marble garden balustrade (one mesh): plinth, turned balusters, handrail, pedestals.
static func balustrade(root: Node3D, z: float) -> void:
	var b := CylinderMesh.new()
	b.top_radius = 0.06
	b.bottom_radius = 0.13
	b.height = 0.6
	b.radial_segments = 8
	b.rings = 1
	var parts := [[Beast.box(Vector3(36, 0.22, 0.5)), at(0, 0.11, 0)], [Beast.box(Vector3(36, 0.14, 0.46)), at(0, 0.89, 0)]]
	for i in 80:
		parts.append([b, at(-17.8 + i * 0.45, 0.52, 0)])
	for i in 9:
		parts.append([Beast.box(Vector3(0.6, 1.15, 0.6)), at(-18 + i * 4.5, 0.575, 0)])
		parts.append([Beast.box(Vector3(0.72, 0.1, 0.72)), at(-18 + i * 4.5, 1.2, 0)])
	mesh(root, merged(parts), Color(0.95, 0.92, 0.86), Vector3(0, 0, z), Vector3.ONE, Vector3.ZERO, "marble", 2.0)


static func drum(root: Node3D, pos: Vector3, c: Color) -> void:   # oil drum: tin body + dark rims
	var cy := CylinderMesh.new()
	cy.top_radius = 0.32
	cy.bottom_radius = 0.32
	cy.height = 0.95
	cy.radial_segments = 10
	mesh(root, cy, c, pos + Vector3(0, 0.475, 0), Vector3.ONE, Vector3.ZERO, "tin", 1.0)


## Light dust motes drifting through the key light (one draw call).
static func dust(root: Node3D, c := Color(1, 0.9, 0.7, 0.35)) -> void:
	var p := CPUParticles3D.new()
	p.amount = 60
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(14, 3, 3)
	p.position = Vector3(0, 3, -2)
	p.direction = Vector3(0.3, 0.2, 0)
	p.spread = 60.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.2
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	q.material = m
	p.mesh = q
	root.add_child(p)


static func lit_box(root: Node3D, size: Vector3, c: Color, pos: Vector3, energy := 2.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Beast.box(size)
	mi.material_override = glow(c, energy)
	mi.position = pos
	root.add_child(mi)


static func env(root: Node3D, top: Color, horizon: Color, ambient: float, fog_col: Color, fog: float) -> void:
	var e := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_horizon_color = horizon.darkened(0.3)
	sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.03)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = ambient
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_bloom = 0.15
	e.fog_enabled = true
	e.fog_light_color = fog_col
	e.fog_density = fog
	var we := WorldEnvironment.new()
	we.environment = e
	root.add_child(we)


static func key_light(root: Node3D, rot: Vector3, c: Color, energy: float) -> void:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = rot
	l.light_color = c
	l.light_energy = energy
	l.shadow_enabled = true
	l.directional_shadow_max_distance = 30.0
	root.add_child(l)


static func lamp(root: Node3D, pos: Vector3, c: Color, energy := 2.5, rng := 9.0, show_bulb := true) -> void:
	var o := OmniLight3D.new()
	o.position = pos
	o.light_color = c
	o.light_energy = energy
	o.omni_range = rng
	root.add_child(o)
	if not show_bulb:
		return
	var bulb := MeshInstance3D.new()
	bulb.mesh = Beast.sphere(0.18)
	bulb.material_override = glow(c, 4.0)
	bulb.position = pos
	root.add_child(bulb)


static func ground(root: Node3D, c: Color, w := 60.0, d := 30.0, tex := "concrete") -> void:
	var g := mesh(root, Beast.box(Vector3(w, 1, d)), c, Vector3(0, -0.5, -4), Vector3.ONE, Vector3.ZERO, tex, 3.0)
	if tex == "asphalt":   # wet street sheen
		var m: Material = g.material_override.duplicate()
		if m is ShaderMaterial:   # the relief road (pom.gdshader)
			m.set_shader_parameter("roughness", 0.35)
			m.set_shader_parameter("specular", 0.7)
		else:
			m.roughness = 0.35
			m.metallic_specular = 0.7
		g.material_override = m


static func building_row(root: Node3D, z: float, seed_v: int, palette: Array, lit_chance := 0.5) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var x := -26.0
	while x < 26.0:
		var w := r.randf_range(4.0, 8.0)
		var h := r.randf_range(6.0, 16.0)
		var col: Color = palette[r.randi() % palette.size()]
		mesh(root, Beast.box(Vector3(w - 0.3, h, 5)), col, Vector3(x + w / 2, h / 2, z), Vector3.ONE, Vector3.ZERO, "brick" if r.randf() < 0.4 else "plaster", 3.0)
		# windows
		var rows := int(h / 2.6)
		var cols := int(w / 1.8)
		for ry in range(1, rows):
			for cx in cols:
				if r.randf() < lit_chance:
					var wc := Color(1, 0.8, 0.45) if r.randf() < 0.8 else Color(0.5, 0.8, 1.0)
					lit_box(root, Vector3(0.7, 0.9, 0.05), wc, Vector3(x + 0.9 + cx * 1.8, ry * 2.6, z + 2.53), 1.5)
				else:
					mesh(root, Beast.box(Vector3(0.7, 0.9, 0.05)), Color(0.05, 0.06, 0.09), Vector3(x + 0.9 + cx * 1.8, ry * 2.6, z + 2.53))
		# water tank
		if r.randf() < 0.5:
			var tank := CylinderMesh.new()
			tank.top_radius = 0.7
			tank.bottom_radius = 0.7
			tank.height = 1.2
			mesh(root, tank, Color(0.08, 0.08, 0.08), Vector3(x + w / 2, h + 0.6, z))
		x += w


static func build(root: Node3D, kind: String) -> void:
	match kind:
		"street_night":
			env(root, Color(0.03, 0.04, 0.12), Color(0.25, 0.15, 0.3), 0.35, Color(0.15, 0.1, 0.2), 0.012)
			key_light(root, Vector3(-35, 30, 0), Color(0.55, 0.6, 0.9), 0.6)
			ground(root, Color(0.5, 0.5, 0.55), 60.0, 30.0, "asphalt")
			mesh(root, Beast.box(Vector3(60, 0.25, 4)), Color(0.55, 0.53, 0.5), Vector3(0, 0.12, -4.5), Vector3.ONE, Vector3.ZERO, "concrete", 2.0)
			for dx in [-10.5, -9.8, 11.0]:
				drum(root, Vector3(dx, 0.25, -5.2), Color(0.55, 0.2, 0.15))
			dust(root, Color(1, 0.75, 0.5, 0.3))
			for i in range(-6, 7):
				mesh(root, Beast.box(Vector3(1.2, 0.03, 0.15)), Color(0.9, 0.85, 0.6), Vector3(i * 3.0, 0.01, 1.8))
			building_row(root, -9.0, 11, [Color(0.55, 0.3, 0.35), Color(0.3, 0.35, 0.5), Color(0.45, 0.4, 0.3), Color(0.35, 0.3, 0.4)])
			for x in [-7.0, 7.0]:
				mesh(root, Beast.box(Vector3(0.18, 5, 0.18)), Color(0.15, 0.15, 0.15), Vector3(x, 2.5, -3.5))
				lamp(root, Vector3(x, 5.0, -3.0), Color(1, 0.6, 0.25), 3.0, 11.0)
			_graffiti(root, "KARAN RAJ", Vector3(-3, 3.2, -6.45), Color(0.9, 0.2, 0.2))
			_moon(root)
		"market":
			env(root, Color(0.2, 0.15, 0.35), Color(1.0, 0.5, 0.25), 0.6, Color(0.9, 0.5, 0.3), 0.01)
			key_light(root, Vector3(-15, 60, 0), Color(1, 0.6, 0.35), 1.1)
			ground(root, Color(0.75, 0.62, 0.5), 60.0, 30.0, "sand")
			dust(root)
			building_row(root, -11.0, 23, [Color(0.85, 0.5, 0.25), Color(0.8, 0.45, 0.55), Color(0.4, 0.6, 0.7)], 0.3)
			var tarp := [Color(0.9, 0.2, 0.15), Color(0.1, 0.5, 0.8), Color(0.95, 0.75, 0.1), Color(0.2, 0.65, 0.3)]
			for i in 5:
				var x := -12.0 + i * 6.0
				mesh(root, Beast.box(Vector3(3.6, 1.0, 1.6)), Color(0.75, 0.55, 0.38), Vector3(x, 0.5, -5), Vector3.ONE, Vector3.ZERO, "planks", 1.5)
				mesh(root, Beast.box(Vector3(4.2, 0.12, 2.4)), muted(tarp[i % tarp.size()], 0.25), Vector3(x, 2.6, -4.8), Vector3.ONE, Vector3(0.15, 0, 0))
				for j in 4:
					mesh(root, Beast.sphere(0.22), [Color(1, 0.5, 0), Color(0.9, 0.1, 0.1), Color(0.3, 0.8, 0.2), Color(1, 0.9, 0.2)][j], Vector3(x - 1.2 + j * 0.8, 1.15, -4.7))
				mesh(root, Beast.box(Vector3(0.1, 2.6, 0.1)), Color(0.3, 0.2, 0.1), Vector3(x - 2, 1.3, -4))
				mesh(root, Beast.box(Vector3(0.1, 2.6, 0.1)), Color(0.3, 0.2, 0.1), Vector3(x + 2, 1.3, -4))
			for i in 24:
				lit_box(root, Vector3(0.15, 0.15, 0.15), [Color(1, 0.3, 0.3), Color(1, 0.9, 0.3), Color(0.3, 1, 0.5)][i % 3], Vector3(-14 + i * 1.2, 3.6 + sin(i * 0.9) * 0.2, -3.2), 3.0)
			lamp(root, Vector3(0, 4, -2.5), Color(1, 0.7, 0.4), 1.5, 12.0)
		"warehouse":
			env(root, Color(0.02, 0.02, 0.03), Color(0.08, 0.08, 0.1), 0.25, Color(0.1, 0.1, 0.12), 0.02)
			key_light(root, Vector3(-60, 20, 0), Color(0.7, 0.75, 0.8), 0.35)
			ground(root, Color(0.55, 0.55, 0.58))
			mesh(root, Beast.box(Vector3(60, 14, 1)), Color(0.72, 0.55, 0.48), Vector3(0, 7, -9), Vector3.ONE, Vector3.ZERO, "brick", 3.0)
			var steel := []   # columns, roof beam, trusses, window mullions: one mesh
			for i in 9:
				var sx := -24.0 + i * 6.0
				steel.append([Beast.box(Vector3(0.4, 9, 0.4)), at(sx, 4.5, -8.2)])
				steel.append([Beast.box(Vector3(0.16, 0.16, 9)), at(sx, 8.8, -4)])
				for k in 6:
					steel.append([Beast.box(Vector3(0.1, 1.5, 0.1)), Transform3D(Basis(Vector3.RIGHT, 0.8 if k % 2 == 0 else -0.8), Vector3(sx, 8.3, -7.6 + k * 1.3))])
			steel.append([Beast.box(Vector3(60, 0.35, 0.35)), at(0, 7.8, -8.2)])
			for i in 48:
				steel.append([Beast.box(Vector3(0.08, 1.3, 0.1)), at(-23.5 + i * 1.0, 6.7, -8.4)])
			mesh(root, merged(steel), Color(0.3, 0.32, 0.34), Vector3.ZERO, Vector3.ONE, Vector3.ZERO, "tin", 1.5)
			lit_box(root, Vector3(50, 1.2, 0.05), Color(0.55, 0.7, 0.85), Vector3(0, 6.7, -8.47), 0.7)   # dusty clerestory
			for dx in [-12.5, -11.8, 7.6, 13.2]:
				drum(root, Vector3(dx, 0, -2.6), Color(0.2, 0.32, 0.55) if dx > 0 else Color(0.6, 0.22, 0.12))
			dust(root, Color(0.9, 0.92, 1, 0.3))
			var cont := [Color(0.55, 0.25, 0.2), Color(0.25, 0.36, 0.48), Color(0.3, 0.42, 0.32), Color(0.62, 0.5, 0.3)]   # weathered
			for i in 6:
				var x := -15.0 + i * 6.2
				container(root, cont[i % 4], Vector3(x, 1.3, -6.5))
				if i % 2 == 0:
					container(root, cont[(i + 1) % 4], Vector3(x + 1, 3.9, -6.5))
			for x in [-10.0, -4.5, 4.0, 10.5]:
				mesh(root, Beast.box(Vector3(1.2, 1.2, 1.2)), Color(0.85, 0.7, 0.5), Vector3(x, 0.6, -3.5), Vector3.ONE, Vector3.ZERO, "planks", 1.0)
				mesh(root, Beast.box(Vector3(1.2, 1.2, 1.2)), Color(0.8, 0.65, 0.45), Vector3(x + 0.3, 1.8, -3.6), Vector3.ONE, Vector3.ZERO, "planks", 1.0)
			# Karan's money pile: banknote bundles with a paper band (one mesh), not glowing green blocks
			var notes := []
			var bands := []
			for i in 12:
				var t := at(-1.5 + (i % 4) * 1.0, 0.15 + (i / 4) * 0.3, -4.5)
				notes.append([Beast.box(Vector3(0.9, 0.28, 0.5)), t])
				bands.append([Beast.box(Vector3(0.12, 0.29, 0.51)), t])
			mesh(root, merged(notes), Color(0.5, 0.66, 0.5), Vector3.ZERO)
			mesh(root, merged(bands), Color(0.95, 0.85, 0.6), Vector3.ZERO)
			for x in [-6.0, 0.0, 6.0]:
				var shade := CylinderMesh.new()
				shade.top_radius = 0.08
				shade.bottom_radius = 0.5
				shade.height = 0.35
				mesh(root, merged([[Beast.box(Vector3(0.05, 3, 0.05)), at(0, 1.5, 0)], [shade, at(0, 0.1, 0)]]), Color(0.16, 0.2, 0.18), Vector3(x, 7.0, -1))
				lamp(root, Vector3(x, 7.0, -1), Color(1, 0.95, 0.8), 3.5, 12.0)
		"harbour_night":   # Harbour City quay: containers, crane, ship hull, sodium lamps
			env(root, Color(0.02, 0.03, 0.08), Color(0.1, 0.18, 0.3), 0.3, Color(0.08, 0.12, 0.2), 0.015)
			key_light(root, Vector3(-30, 40, 0), Color(0.6, 0.7, 1.0), 0.5)
			ground(root, Color(0.5, 0.5, 0.53), 60.0, 30.0, "asphalt")
			mesh(root, Beast.box(Vector3(60, 0.02, 0.3)), Color(0.95, 0.8, 0.1), Vector3(0, 0.02, -2.5))
			for dx in [-13.0, -12.3, 12.6]:
				drum(root, Vector3(dx, 0, -4.4), Color(0.25, 0.42, 0.3))
			dust(root, Color(0.8, 0.85, 1, 0.25))
			var cc := [Color(0.55, 0.25, 0.2), Color(0.25, 0.36, 0.48), Color(0.3, 0.42, 0.32), Color(0.62, 0.5, 0.3)]   # weathered
			for i in 7:
				var x := -18.0 + i * 6.2
				container(root, cc[i % 4], Vector3(x, 1.3, -7))
				if i % 3 != 1:
					container(root, cc[(i + 2) % 4], Vector3(x + 0.6, 3.9, -7))
			mesh(root, Beast.box(Vector3(60, 9, 5)), Color(0.3, 0.34, 0.42), Vector3(0, 4.5, -13), Vector3.ONE, Vector3.ZERO, "tin", 3.0)   # ship hull
			mesh(root, Beast.box(Vector3(60, 0.6, 5.2)), Color(0.6, 0.12, 0.1), Vector3(0, 9.2, -13))
			for x in [-12.0, 10.0]:   # crane legs + boom
				mesh(root, Beast.box(Vector3(0.6, 16, 0.6)), Color(1, 0.75, 0.15), Vector3(x, 8, -10))
				mesh(root, Beast.box(Vector3(0.6, 0.6, 14)), Color(1, 0.75, 0.15), Vector3(x, 16, -8))
			for x in [-8.0, 0.0, 8.0]:
				mesh(root, Beast.box(Vector3(0.15, 6, 0.15)), Color(0.15, 0.15, 0.15), Vector3(x, 3, -3.6))
				lamp(root, Vector3(x, 6.0, -3.2), Color(1, 0.65, 0.25), 3.0, 12.0)
			_moon(root)
		"fort_desert":   # Sand Fort at sunset: sandstone walls, towers with gold domes, dunes
			env(root, Color(0.35, 0.3, 0.55), Color(1.0, 0.55, 0.3), 0.7, Color(1.0, 0.6, 0.35), 0.008)
			key_light(root, Vector3(-12, 50, 0), Color(1, 0.65, 0.4), 1.2)
			ground(root, Color(1, 0.85, 0.65), 60.0, 30.0, "sand")
			var stone := Color(0.85, 0.6, 0.38)
			mesh(root, Beast.box(Vector3(60, 10, 3)), Color(1, 0.8, 0.6), Vector3(0, 5, -11), Vector3.ONE, Vector3.ZERO, "rock", 4.0)
			dust(root, Color(1, 0.8, 0.55, 0.35))
			for i in 15:
				mesh(root, Beast.box(Vector3(1.6, 1.2, 3)), stone, Vector3(-28 + i * 4.0, 10.6, -11))
			for x in [-14.0, 0.0, 14.0]:
				var tw := CylinderMesh.new()
				tw.top_radius = 2.4
				tw.bottom_radius = 2.8
				tw.height = 14.0
				tw.radial_segments = 12
				mesh(root, tw, Color(1, 0.8, 0.6), Vector3(x, 7, -9.5), Vector3.ONE, Vector3.ZERO, "rock", 4.0)
				var dm := SphereMesh.new()
				dm.radius = 2.5
				dm.height = 2.5
				dm.is_hemisphere = true
				dm.radial_segments = 12
				dm.rings = 4
				mesh(root, dm, Color(1, 0.78, 0.25), Vector3(x, 14, -9.5))
			for i in 4:
				var d := SphereMesh.new()
				d.radius = 6.0
				d.height = 12.0
				d.is_hemisphere = true
				d.radial_segments = 12
				d.rings = 4
				mesh(root, d, Color(0.92, 0.72, 0.45), Vector3(-24 + i * 16.0, 0, -4.5), Vector3(1.6, 0.25, 0.6))
			lamp(root, Vector3(0, 4, -3), Color(1, 0.6, 0.3), 1.8, 12.0)
		"pine_forest":   # Pine Hills clearing at dusk: pines, ridge, lake glint
			env(root, Color(0.12, 0.16, 0.3), Color(0.7, 0.5, 0.45), 0.55, Color(0.4, 0.42, 0.5), 0.014)
			key_light(root, Vector3(-20, 30, 0), Color(0.9, 0.75, 0.65), 0.9)
			ground(root, Color(0.7, 0.85, 0.65), 60.0, 30.0, "grass")
			dust(root, Color(0.9, 1, 0.8, 0.25))
			mesh(root, Beast.box(Vector3(60, 7, 4)), Color(0.25, 0.32, 0.25), Vector3(0, 3.5, -14), Vector3.ONE, Vector3(0.3, 0, 0))
			mesh(root, Beast.box(Vector3(30, 0.05, 6)), Color(0.25, 0.45, 0.6), Vector3(10, 0.03, -9))
			for i in 16:
				var x := -26.0 + i * 3.5 + sin(i * 2.3) * 1.2
				var z := -6.0 - fposmod(i * 1.7, 4.0)
				var sc := 0.8 + fposmod(i * 0.37, 0.6)
				mesh(root, Beast.box(Vector3(0.4, 2.5, 0.4) * sc), Color(0.35, 0.22, 0.12), Vector3(x, 1.25 * sc, z))
				var cn := CylinderMesh.new()
				cn.top_radius = 0.05
				cn.bottom_radius = 1.6 * sc
				cn.height = 5.0 * sc
				cn.radial_segments = 7
				mesh(root, cn, Color(0.1, 0.32, 0.18), Vector3(x, 2.5 * sc + 2.4 * sc, z))
			lamp(root, Vector3(0, 3.5, -2.5), Color(1, 0.7, 0.45), 1.6, 12.0)
			_moon(root)
		"throne_room":   # Meera's throne room inside Singh Mansion: crimson + gold, pillars, throne, candles
			env(root, Color(0.05, 0.01, 0.02), Color(0.2, 0.03, 0.05), 0.35, Color(0.15, 0.02, 0.03), 0.012)
			key_light(root, Vector3(-40, 20, 0), Color(1, 0.6, 0.5), 0.6)
			ground(root, Color(0.85, 0.8, 0.78), 60.0, 30.0, "marble")
			dust(root, Color(1, 0.8, 0.6, 0.25))
			mesh(root, Beast.box(Vector3(6, 0.03, 30)), Color(0.55, 0.05, 0.08), Vector3(0, 0.02, 0), Vector3.ONE, Vector3(0, PI / 2, 0))
			mesh(root, Beast.box(Vector3(60, 16, 1)), Color(0.45, 0.14, 0.16), Vector3(0, 8, -12), Vector3.ONE, Vector3.ZERO, "plaster", 4.0)
			for x in [-16.0, -9.0, 9.0, 16.0]:
				var pl := CylinderMesh.new()
				pl.top_radius = 0.7
				pl.bottom_radius = 0.8
				pl.height = 14.0
				pl.radial_segments = 12
				mesh(root, pl, Color(1, 0.78, 0.25), Vector3(x, 7, -9))
			mesh(root, Beast.box(Vector3(4, 1, 3)), Color(1, 0.78, 0.25), Vector3(0, 0.5, -9.5))   # throne
			mesh(root, Beast.box(Vector3(3.2, 6, 0.6)), Color(0.6, 0.05, 0.08), Vector3(0, 4, -10.8))
			mesh(root, Beast.box(Vector3(3.6, 0.6, 0.7)), Color(1, 0.78, 0.25), Vector3(0, 7.2, -10.8))
			for i in 12:
				var cx := -13.0 + i * 2.4
				mesh(root, Beast.box(Vector3(0.12, 1.2, 0.12)), Color(0.95, 0.9, 0.8), Vector3(cx, 0.6, -6))
				lit_box(root, Vector3(0.08, 0.16, 0.08), Color(1, 0.6, 0.2), Vector3(cx, 1.3, -6), 5.0)
			lamp(root, Vector3(0, 6, -6), Color(1, 0.35, 0.25), 2.5, 14.0)
		"mansion_gate", "mansion_night":
			var night := kind == "mansion_night"
			env(root, Color(0.02, 0.03, 0.1), Color(0.2, 0.12, 0.25) if night else Color(0.3, 0.2, 0.3), 0.35, Color(0.12, 0.08, 0.15), 0.01)
			key_light(root, Vector3(-30, -30, 0), Color(0.6, 0.65, 1.0), 0.7)
			ground(root, Color(0.6, 0.8, 0.55) if not night else Color(0.75, 0.7, 0.65), 60.0, 30.0, "grass" if not night else "concrete")
			dust(root)
			_mansion_facade(root, night)
			_moon(root)
			if night:
				for i in 14:
					var x := -13.0 + i * 2.0
					mesh(root, Beast.sphere(0.12), Color(0.5, 0.3, 0.15), Vector3(x, 0.06, -2.2), Vector3(1, 0.5, 1))
					lit_box(root, Vector3(0.06, 0.14, 0.06), Color(1, 0.6, 0.15), Vector3(x, 0.2, -2.2), 5.0)
				lamp(root, Vector3(0, 3, -2), Color(1, 0.55, 0.2), 2.0, 10.0, false)
			else:
				for x in [-5.0, 5.0]:
					lamp(root, Vector3(x, 4.2, -3.5), Color(1, 0.75, 0.4), 2.5, 10.0)


static func _mansion_facade(root: Node3D, night: bool) -> void:
	var cream := Color(0.92, 0.88, 0.8) if not night else Color(0.75, 0.7, 0.65)
	var gold := Color(1, 0.78, 0.25)
	if ResourceLoader.exists("res://assets/world/mahal/niwas.glb"):   # G21: the real Singh Niwas, not a box set
		for k in [["niwas", Vector3(0, 0, -37)], ["fountain", Vector3(9, 0, -8)]]:
			var n: Node3D = load("res://assets/world/mahal/%s.glb" % k[0]).instantiate()
			n.position = k[1]
			for gi in n.find_children("*", "GeometryInstance3D", true, false):
				(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # phone: fighters keep the shadow budget
			root.add_child(n)
			for mi in n.find_children("*", "MeshInstance3D", true, false):   # windows lit from inside
				for i in (mi as MeshInstance3D).mesh.get_surface_count():
					var gl := (mi as MeshInstance3D).mesh.surface_get_material(i) as StandardMaterial3D
					if gl and gl.resource_name == "mahal_glass":
						gl.emission = Color(1.0, 0.72, 0.35)
						gl.emission_energy_multiplier = 1.6
		# the house is a shell: without this the portico shows its inner back wall
		mesh(root, Beast.box(Vector3(18.6, 13, 0.4)), cream, Vector3(0, 6.5, -20.1))
		mesh(root, Beast.box(Vector3(5.4, 7.3, 0.2)), gold, Vector3(0, 3.65, -19.85))
		for sx in [-1.0, 1.0]:
			mesh(root, Beast.box(Vector3(2.35, 5.4, 0.2)), Color(0.24, 0.12, 0.06), Vector3(sx * 1.22, 2.75, -19.72))
			for y in [1.5, 3.9]:
				mesh(root, Beast.box(Vector3(1.6, 1.9, 0.1)), Color(0.33, 0.17, 0.08), Vector3(sx * 1.22, y, -19.6))
			mesh(root, Beast.sphere(0.14), gold, Vector3(sx * 0.3, 2.7, -19.5))
		lit_box(root, Vector3(4.7, 1.2, 0.2), Color(1, 0.72, 0.35), Vector3(0, 6.35, -19.72), 1.6)
		if night:
			for x in [-24.44, -19.0, -13.58, 13.58, 19.0, 24.44]:   # lanterns under its balconies
				lamp(root, Vector3(x, 8.15, -18.3), Color(1, 0.7, 0.35), 1.2, 9.0)
	else:
		_mansion_boxes(root, night, cream, gold)
	# Front wall + gate
	balustrade(root, -5.2)


static func _moon(root: Node3D) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Beast.sphere(3.0)
	m.material_override = glow(Color(1, 0.95, 0.85), 2.5)
	m.position = Vector3(14, 22, -60)
	root.add_child(m)


static func _graffiti(root: Node3D, txt: String, pos: Vector3, c: Color) -> void:
	var l := Label3D.new()
	l.text = txt
	l.font_size = 120
	l.modulate = c
	l.position = pos
	root.add_child(l)


static func _mansion_boxes(root: Node3D, night: bool, cream: Color, gold: Color) -> void:
	mesh(root, Beast.box(Vector3(34, 12, 6)), cream, Vector3(0, 6, -12), Vector3.ONE, Vector3.ZERO, "plaster", 4.0)
