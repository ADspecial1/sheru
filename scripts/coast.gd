extends Node3D
## SHERU BEACH (south coast, z 320..440: sand, animated sea, palms, umbrellas, loungers, cafe, lifeguard tower, pier,
## boats, volleyball, sand ramps) + two public gardens SHERU BAGH / PHOOL BAGH (blocks (0,3), (1,3): lawns, gold paths,
## fountain, flower beds, hedges, lotus pond with bridge, bandstand, benches, lamps, strolling locals).
## Textures: Poly Haven CC0 sand_03 / leafy_grass (assets/world/tex). Built once by freeroam; tick() each frame.

const CITY := 320.0          # city ground (freeroam) ends here
const LAND := 470.0          # outskirts ring: grass, villas, palm groves, hills, coastal ring highway
const RING := 395.0          # ring highway centre line (square)
const SAND := 560.0          # sand to here on all four sides, then a 30 m slope into the sea
const SOUTH := 150.0         # Sheru Beach props were laid out for a coast at z 320: shifted out to the new coast
const ISLE := Vector3(1100, 0, 0)   # SONE KA TAPU: second island, east, joined by SONE KA PUL
const ISLE_H := 260.0
## Every island: [centre, half size, name]. Main + Golden Island + three big regions (world ~5x the first island).
const HILLS := Vector3(0, 0, -1800)
const FORT := Vector3(-1800, 0, 0)
const HARBOUR := Vector3(0, 0, 1800)
const ISLANDS := [[Vector3.ZERO, 560.0, "main"], [ISLE, 260.0, "golden"], [HILLS, 700.0, "hills"], [FORT, 700.0, "fort"], [HARBOUR, 650.0, "harbour"]]
## Bridges between islands: [from, to] (axis aligned decks)
const BRIDGES := [[Vector3(540, 0, 0), Vector3(850, 0, 0)], [Vector3(20, 0, -540), Vector3(20, 0, -1110)],
	[Vector3(-540, 0, 20), Vector3(-1110, 0, 20)], [Vector3(-200, 0, 540), Vector3(-200, 0, 1160)]]
const SAND_Z := CITY
const SHORE_Z := 425.0
const WATER_Y := -0.35
const PARK_BLOCKS := [Vector2i(0, 3), Vector2i(1, 3)]
const WALK_KINDS := ["jackal", "hyena", "leopard", "jackal"]

var fr
var _boats: Array = []
var _walkers: Array = []     # [{node, ap, centre, r, a, speed}]
var _t := 0.0
var _foam: StandardMaterial3D
var _parent: Node3D          # where the helpers put things (south beach container or self)


func build(freeroam) -> void:
	fr = freeroam
	_parent = self
	_island()
	var south := Node3D.new()
	south.position = Vector3(0, 0, SOUTH)
	add_child(south)
	_parent = south
	_beach()
	_parent = self
	for i in PARK_BLOCKS.size():
		_garden(Vector3(PARK_BLOCKS[i].x * 40.0, 0, PARK_BLOCKS[i].y * 40.0), i)


# ---------------------------------------------------------------- helpers
func _solid(pos: Vector3, size: Vector3, col: Color, mat: Material = null, rot := Vector3.ZERO) -> MeshInstance3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation = rot
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	_parent.add_child(sb)
	var mi := Beast.part(sb, Beast.box(size), col, Vector3.ZERO)
	if mat:
		mi.material_override = mat
	return mi


func _vis(pos: Vector3, size: Vector3, col: Color, rough := 0.8, metal := 0.0) -> MeshInstance3D:
	return Beast.part(_parent, Beast.box(size), col, pos, Vector3.ONE, Vector3.ZERO, rough, metal)


## MultiMesh of any mesh with one material (many cheap copies, one draw call).
func _mm_mesh(mesh: Mesh, mat: Material, xforms: Array, vis := 0.0) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis > 0.0:
		mi.visibility_range_end = vis
	_parent.add_child(mi)


## MultiMesh of the first mesh of a GLB (keeps its own materials).
func _mm_glb(path: String, xforms: Array, vis := 0.0) -> void:
	var n: Node3D = load(path).instantiate()
	var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	var base: Transform3D = fr._rel_xform(mi, n)
	var mesh: Mesh = mi.mesh
	n.free()
	var xs := []
	for x in xforms:
		xs.append(x * base)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis > 0.0:
		mmi.visibility_range_end = vis
	_parent.add_child(mmi)


func _label(text: String, pos: Vector3, size: int, col: Color, yaw := 0.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 18
	l.modulate = col
	l.position = pos
	l.rotation.y = yaw
	_parent.add_child(l)


func _glow_mat(col: Color, e := 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = e
	return m


static func _xf(pos: Vector3, yaw := 0.0, s := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), pos)


# ---------------------------------------------------------------- island: outskirts ring, ring highway, beaches all round
var _beam: Node3D


func _island() -> void:
	var sand := Beast.tex_mat("sand", 4.0, Color(1.0, 0.86, 0.62), 0.95)
	var grass := Beast.tex_mat("grass", 4.0, Color(0.7, 0.9, 0.62), 0.95)
	var asphalt := Beast.tex_mat("asphalt", 6.0, Color(0.62, 0.62, 0.66))
	# ground: one collider for the whole island, visual bands on top (grass ring, then sand)
	# collider flush with the city ground (no lips for cars); its own mesh is hidden: the grass/sand bands above
	# are what you see, and two visible planes at the same height flicker (z-fighting)
	_solid(Vector3(0, -0.5, 0), Vector3(SAND * 2, 1.0, SAND * 2), Color.WHITE, sand).visible = false
	var h := 0.04
	for sgn in [-1.0, 1.0]:
		_vis(Vector3(0, 0.02, sgn * (CITY + LAND) / 2), Vector3(LAND * 2, h, LAND - CITY), Color.WHITE).material_override = grass
		_vis(Vector3(sgn * (CITY + LAND) / 2, 0.02, 0), Vector3(LAND - CITY, h, CITY * 2), Color.WHITE).material_override = grass
		_vis(Vector3(0, 0.015, sgn * (LAND + SAND) / 2), Vector3(SAND * 2, h, SAND - LAND), Color.WHITE).material_override = sand
		_vis(Vector3(sgn * (LAND + SAND) / 2, 0.015, 0), Vector3(SAND - LAND, h, LAND * 2), Color.WHITE).material_override = sand
	# slopes into the sea (−3 m over 30 m) on every side + the sea floor
	var ang := atan2(3.0, 30.0)
	for sgn in [-1.0, 1.0]:
		_solid(Vector3(0, -2.0, sgn * (SAND + 15.0)), Vector3(SAND * 2 + 60, 1.0, 30.2), Color.WHITE, sand, Vector3(sgn * ang, 0, 0))
		_solid(Vector3(sgn * (SAND + 15.0), -2.0, 0), Vector3(30.2, 1.0, SAND * 2), Color.WHITE, sand, Vector3(0, 0, -sgn * ang))
	_solid(Vector3(0, -4.0, 0), Vector3(6400, 1.0, 6400), Color(0.75, 0.66, 0.48))
	_sea()
	# coastal ring highway (square) + link roads from the city's outer road
	var rw := 12.0
	var dashes := []
	for sgn in [-1.0, 1.0]:
		_vis(Vector3(0, 0.05, sgn * RING), Vector3(RING * 2 + rw, 0.04, rw), Color.WHITE).material_override = asphalt
		_vis(Vector3(sgn * RING, 0.05, 0), Vector3(rw, 0.04, RING * 2 + rw), Color.WHITE).material_override = asphalt
		var t := -RING + 4.0
		while t < RING - 4.0:
			dashes.append(_xf(Vector3(t, 0.08, sgn * RING), PI / 2))
			dashes.append(_xf(Vector3(sgn * RING, 0.08, t)))
			t += 8.0
		for k in [-260.0, -140.0, 140.0, 260.0]:   # link roads (city outer road at ±300 → ring)
			var mid := (300.0 + RING) / 2.0
			var len := RING - 300.0
			_vis(Vector3(k, 0.045, sgn * mid), Vector3(11, 0.04, len), Color.WHITE).material_override = asphalt
			_vis(Vector3(sgn * mid, 0.045, k), Vector3(len, 0.04, 11), Color.WHITE).material_override = asphalt
	_vis(Vector3(20, 0.045, (300.0 + RING) / 2.0), Vector3(11, 0.04, RING - 300.0), Color.WHITE).material_override = asphalt   # to Sheru Beach
	_mm_mesh(Beast.box(Vector3(0.25, 0.02, 3.0)), Beast.mat(Color(0.95, 0.9, 0.7), 0.6), dashes, 160.0)
	for p in [Vector3(0, 7, RING - 8), Vector3(0, 7, -RING + 8), Vector3(RING - 8, 7, 0), Vector3(-RING + 8, 7, 0)]:
		_label("SHERU COASTAL HIGHWAY", p, 120, Color(1, 0.85, 0.35), atan2(p.x, p.z))
	# villas along the inside of the highway (city building pool picks houses out here)
	for sgn in [-1.0, 1.0]:
		var t2 := -420.0
		while t2 <= 420.0:
			if absf(absf(t2) - 260.0) > 18.0 and absf(absf(t2) - 140.0) > 18.0 and absf(t2 - 20.0) > 18.0:
				fr._building(Vector3(t2, 0, sgn * (RING - 30.0)), Vector2(18, 18))
				fr._building(Vector3(sgn * (RING - 30.0), 0, t2), Vector2(18, 18))
			t2 += 70.0
	# palm groves on the outer side of the highway + along every beach
	var pa := []
	var pb := []
	for i in 140:
		var side := i % 4
		var u := randf_range(-LAND + 20, LAND - 20)
		var v := randf_range(RING + 14, LAND + 60)
		var pos: Vector3 = [Vector3(u, 0, v), Vector3(u, 0, -v), Vector3(v, 0, u), Vector3(-v, 0, u)][side]
		(pa if i % 2 == 0 else pb).append(_xf(pos, randf() * TAU, randf_range(2.0, 3.0)))
	_mm_glb("res://assets/world/props/palm_a.glb", pa, 170.0)
	_mm_glb("res://assets/world/props/palm_b.glb", pb, 170.0)
	# grassy hills in the four corners (solid)
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var hill := CylinderMesh.new()
			hill.top_radius = 6.0
			hill.bottom_radius = 34.0
			hill.height = 22.0
			hill.radial_segments = 10
			hill.rings = 2
			var mi := MeshInstance3D.new()
			mi.mesh = hill
			mi.material_override = grass
			mi.position = Vector3(cx * 440.0, 11.0, cz * 440.0)
			add_child(mi)
			var sb := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			cs.shape = hill.create_convex_shape()
			sb.add_child(cs)
			sb.position = mi.position
			add_child(sb)
	_lighthouse(Vector3(SAND - 25.0, 0, -SAND + 25.0))
	_isle2()
	_pine_hills()
	_sand_fort()
	_harbour()
	for i in range(1, BRIDGES.size()):   # the Golden Bridge (0) is built by _isle2
		_bridge(BRIDGES[i][0], BRIDGES[i][1])


func _lighthouse(at: Vector3) -> void:
	for i in 8:   # red / white bands
		var band := CylinderMesh.new()
		band.top_radius = 2.6 - (i + 1) * 0.12
		band.bottom_radius = 2.6 - i * 0.12
		band.height = 3.0
		band.radial_segments = 14
		Beast.part(self, band, Color(0.9, 0.15, 0.12) if i % 2 == 0 else Color.WHITE, at + Vector3(0, 1.5 + i * 3.0, 0))
	_solid(at + Vector3(0, 12, 0), Vector3(3.2, 24, 3.2), Color.WHITE).visible = false
	var top := CylinderMesh.new()
	top.top_radius = 1.4
	top.bottom_radius = 1.6
	top.height = 2.2
	top.radial_segments = 12
	Beast.part(self, top, Color(0.15, 0.15, 0.17), at + Vector3(0, 25.1, 0))
	var lamp := SphereMesh.new()
	lamp.radius = 1.0
	lamp.height = 1.6
	lamp.radial_segments = 10
	lamp.rings = 5
	var lm := MeshInstance3D.new()
	lm.mesh = lamp
	lm.material_override = _glow_mat(Color(1, 0.9, 0.6), 4.0)
	lm.position = at + Vector3(0, 25.2, 0)
	add_child(lm)
	_beam = Node3D.new()   # turning light beam (a long faint cone)
	_beam.position = at + Vector3(0, 25.2, 0)
	add_child(_beam)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.4
	cone.bottom_radius = 7.0
	cone.height = 70.0
	cone.radial_segments = 10
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1, 0.95, 0.7, 0.12)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bmi := MeshInstance3D.new()
	bmi.mesh = cone
	bmi.material_override = bm
	bmi.rotation.z = -PI / 2
	bmi.position.x = 35.0
	_beam.add_child(bmi)
	_label("SHER DEEP", at + Vector3(0, 6, 2.7), 80, Color(0.2, 0.1, 0.05), PI / 4)


## On an island or a bridge deck (not in the sea)?
func on_land(p: Vector3) -> bool:
	for isl in ISLANDS:
		var c: Vector3 = isl[0]
		if absf(p.x - c.x) <= isl[1] + 4.0 and absf(p.z - c.z) <= isl[1] + 4.0:
			return true
	for b in BRIDGES:
		var a: Vector3 = b[0]
		var e: Vector3 = b[1]
		if p.x >= minf(a.x, e.x) - 9 and p.x <= maxf(a.x, e.x) + 9 and p.z >= minf(a.z, e.z) - 9 and p.z <= maxf(a.z, e.z) + 9:
			return true
	return false


## Island terrain: collider + grass top + sand ring + slopes into the sea on all four sides.
func _island_base(c: Vector3, h: float, top: Material, sand_w := 70.0) -> void:
	var sand := Beast.tex_mat("sand", 4.0, Color(1.0, 0.86, 0.62), 0.95)
	_solid(c + Vector3(0, -0.5, 0), Vector3(h * 2, 1.0, h * 2), Color.WHITE, sand)
	_vis(c + Vector3(0, 0.02, 0), Vector3((h - sand_w) * 2, 0.04, (h - sand_w) * 2), Color.WHITE).material_override = top
	var ang := atan2(3.0, 30.0)
	for sgn in [-1.0, 1.0]:
		_solid(c + Vector3(0, -2.0, sgn * (h + 15.0)), Vector3(h * 2 + 60, 1.0, 30.2), Color.WHITE, sand, Vector3(sgn * ang, 0, 0))
		_solid(c + Vector3(sgn * (h + 15.0), -2.0, 0), Vector3(30.2, 1.0, h * 2), Color.WHITE, sand, Vector3(0, 0, -sgn * ang))


## Square loop road (half size r) with centre dashes.
func _loop_road(c: Vector3, r: float) -> void:
	var asphalt := Beast.tex_mat("asphalt", 6.0, Color(0.62, 0.62, 0.66))
	var dashes := []
	for sgn in [-1.0, 1.0]:
		_vis(c + Vector3(0, 0.05, sgn * r), Vector3(r * 2 + 12, 0.04, 12), Color.WHITE).material_override = asphalt
		_vis(c + Vector3(sgn * r, 0.05, 0), Vector3(12, 0.04, r * 2 + 12), Color.WHITE).material_override = asphalt
		var t := -r + 4.0
		while t < r - 4.0:
			dashes.append(_xf(c + Vector3(t, 0.08, sgn * r), PI / 2))
			dashes.append(_xf(c + Vector3(sgn * r, 0.08, t)))
			t += 8.0
	_mm_mesh(Beast.box(Vector3(0.25, 0.02, 3.0)), Beast.mat(Color(0.95, 0.9, 0.7), 0.6), dashes, 180.0)


## Straight road strip between two points on the same x or z line.
func _road(a: Vector3, b: Vector3, w := 12.0) -> void:
	var asphalt := Beast.tex_mat("asphalt", 6.0, Color(0.62, 0.62, 0.66))
	var mid := (a + b) / 2.0
	var along_x := absf(a.z - b.z) < 0.1
	var len := a.distance_to(b)
	_vis(Vector3(mid.x, 0.045, mid.z), Vector3(len, 0.04, w) if along_x else Vector3(w, 0.04, len), Color.WHITE).material_override = asphalt


## Long road bridge over the sea (deck collider, asphalt, rails, lamps, pillars) + land roads to the nearest highway.
func _bridge(a: Vector3, b: Vector3) -> void:
	var along_x := absf(a.z - b.z) < 0.1
	var mid := (a + b) / 2.0
	var len := a.distance_to(b)
	var size := Vector3(len, 0.4, 16) if along_x else Vector3(16, 0.4, len)
	_solid(Vector3(mid.x, -0.2, mid.z), size, Color(0.6, 0.58, 0.55))
	_road(a, b)
	var rail := Color(0.85, 0.85, 0.88)
	for s2 in [-7.6, 7.6]:
		var off := Vector3(0, 0, s2) if along_x else Vector3(s2, 0, 0)
		_vis(Vector3(mid.x, 0.6, mid.z) + off, Vector3(len, 1.0, 0.3) if along_x else Vector3(0.3, 1.0, len), rail, 0.4, 0.5)
	var post := CylinderMesh.new()
	post.top_radius = 1.1
	post.bottom_radius = 1.3
	post.height = 5.0
	post.radial_segments = 8
	var posts := []
	var bulbs := []
	var k := 10.0
	while k < len:
		var p := a.move_toward(b, k)
		posts.append(_xf(Vector3(p.x, -2.5, p.z)))
		for s3 in [-7.6, 7.6]:
			bulbs.append(_xf(Vector3(p.x, 4.0, p.z) + (Vector3(0, 0, s3) if along_x else Vector3(s3, 0, 0))))
		k += 30.0
	_mm_mesh(post, Beast.mat(Color(0.5, 0.48, 0.45), 0.8), posts, 260.0)
	var bm := SphereMesh.new()
	bm.radius = 0.3
	bm.height = 0.6
	bm.radial_segments = 8
	bm.rings = 4
	_mm_mesh(bm, _glow_mat(Color(1, 0.85, 0.55), 2.5), bulbs, 260.0)
	var poles := []
	k = 10.0
	while k < len:
		var p2 := a.move_toward(b, k)
		for s4 in [-7.6, 7.6]:
			poles.append(_xf(Vector3(p2.x, 2.0, p2.z) + (Vector3(0, 0, s4) if along_x else Vector3(s4, 0, 0))))
		k += 30.0
	_mm_mesh(Beast.box(Vector3(0.15, 4.0, 0.15)), Beast.mat(Color(0.2, 0.2, 0.22), 0.5, 0.5), poles, 260.0)
	# land road on the main island: from the coastal highway out to the bridge
	var dir := (b - a).normalized()
	var land_a := a - dir * (a.length() - RING - 6.0)
	_road(land_a, a)


# ---------------------------------------------------------------- PINE HILLS (north): forest, hills, lake, village
func _pine_hills() -> void:
	var c := HILLS
	var h := 700.0
	var grass := Beast.tex_mat("grass", 4.0, Color(0.55, 0.8, 0.5), 0.95)
	_island_base(c, h, grass)
	_loop_road(c, 420.0)
	_road(Vector3(20, 0, c.z + h), Vector3(20, 0, c.z + 420.0))
	# mountain lake
	var lake := c + Vector3(-160, 0, -80)
	var rim := CylinderMesh.new()
	rim.top_radius = 95.0
	rim.bottom_radius = 98.0
	rim.height = 0.3
	rim.radial_segments = 40
	Beast.part(self, rim, Color(0.85, 0.78, 0.6), lake + Vector3(0, 0.15, 0))
	var water := CylinderMesh.new()
	water.top_radius = 88.0
	water.bottom_radius = 88.0
	water.height = 0.1
	water.radial_segments = 40
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.12, 0.45, 0.6)
	wm.roughness = 0.05
	wm.metallic = 0.3
	water.material = wm
	var wmi := MeshInstance3D.new()
	wmi.mesh = water
	wmi.position = lake + Vector3(0, 0.32, 0)
	add_child(wmi)
	_label("PINE LAKE", lake + Vector3(0, 8, 0), 220, Color(1, 1, 1, 0.9))
	# hills (solid)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 12:
		var hp := c + Vector3(rng.randf_range(-560, 560), 0, rng.randf_range(-560, 560))
		if absf(absf(hp.x - c.x) - 420.0) < 60.0 or absf(absf(hp.z - c.z) - 420.0) < 60.0 or hp.distance_to(lake) < 140.0 or absf(hp.x - 20.0) < 50.0:
			continue
		var hill := CylinderMesh.new()
		hill.top_radius = rng.randf_range(6, 14)
		hill.bottom_radius = rng.randf_range(45, 80)
		hill.height = rng.randf_range(20, 45)
		hill.radial_segments = 10
		hill.rings = 2
		var mi := MeshInstance3D.new()
		mi.mesh = hill
		mi.material_override = grass
		mi.position = hp + Vector3(0, hill.height / 2.0, 0)
		mi.visibility_range_end = 900.0
		add_child(mi)
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = hill.create_convex_shape()
		sb.add_child(cs)
		sb.position = mi.position
		add_child(sb)
	# pine forest: clusters of low-poly pines (two MultiMeshes: trunks + foliage)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.35
	trunk.bottom_radius = 0.5
	trunk.height = 4.0
	trunk.radial_segments = 6
	var crown := CylinderMesh.new()
	crown.top_radius = 0.1
	crown.bottom_radius = 3.4
	crown.height = 9.0
	crown.radial_segments = 7
	var trunks := []
	var crowns := []
	for cl in 34:
		var cc := c + Vector3(rng.randf_range(-600, 600), 0, rng.randf_range(-600, 600))
		if absf(absf(cc.x - c.x) - 420.0) < 25.0 or absf(absf(cc.z - c.z) - 420.0) < 25.0 or cc.distance_to(lake) < 110.0 or absf(cc.x - 20.0) < 20.0:
			continue
		for t in 14:
			var tp := cc + Vector3(rng.randf_range(-28, 28), 0, rng.randf_range(-28, 28))
			var sc := rng.randf_range(0.8, 1.5)
			trunks.append(Transform3D(Basis().scaled(Vector3.ONE * sc), tp + Vector3(0, 2.0 * sc, 0)))
			crowns.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), tp + Vector3(0, 8.0 * sc, 0)))
	_mm_mesh(trunk, Beast.mat(Color(0.35, 0.22, 0.12), 0.9), trunks, 320.0)
	_mm_mesh(crown, Beast.mat(Color(0.12, 0.38, 0.2), 0.8), crowns, 320.0)
	# hill village along the loop road
	for k in 10:
		fr._building(c + Vector3(-300 + k * 60.0, 0, 420.0 - 30.0), Vector2(18, 18))
	_label("PINE HILLS", c + Vector3(20, 14, h - 90), 320, Color(0.85, 1, 0.8), 0.0)


# ---------------------------------------------------------------- SAND FORT (west): dunes, fort, oasis
func _sand_fort() -> void:
	var c := FORT
	var h := 700.0
	var dune_mat := Beast.tex_mat("sand", 6.0, Color(1.0, 0.8, 0.52), 0.95)
	_island_base(c, h, dune_mat, 40.0)
	_loop_road(c, 430.0)
	_road(Vector3(c.x + h, 0, 20), Vector3(c.x + 430.0, 0, 20))
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in 22:   # dunes you can drive over
		var dp := c + Vector3(rng.randf_range(-620, 620), 0, rng.randf_range(-620, 620))
		if absf(absf(dp.x - c.x) - 430.0) < 70.0 or absf(absf(dp.z - c.z) - 430.0) < 70.0 or dp.distance_to(c) < 260.0 or absf(dp.z - 20.0) < 60.0:
			continue
		var dune := SphereMesh.new()
		dune.radius = rng.randf_range(35, 70)
		dune.height = dune.radius * 2.0
		dune.is_hemisphere = true
		dune.radial_segments = 16
		dune.rings = 5
		var mi := MeshInstance3D.new()
		mi.mesh = dune
		mi.material_override = dune_mat
		mi.position = dp
		mi.scale = Vector3(1.4, rng.randf_range(0.12, 0.22), 1.0)
		mi.rotation.y = rng.randf() * TAU
		mi.visibility_range_end = 900.0
		add_child(mi)
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = dune.create_convex_shape()
		sb.add_child(cs)
		sb.position = mi.position
		sb.scale = mi.scale
		sb.rotation = mi.rotation
		add_child(sb)
	# the fort: 160 m square walls, round towers with gold domes, gate facing the bridge (east), palace inside
	var stone := Color(0.85, 0.6, 0.38)
	var fw := 80.0
	var wh := 14.0
	for sgn in [-1.0, 1.0]:   # north + south walls
		_solid(c + Vector3(0, wh / 2, sgn * fw), Vector3(fw * 2, wh, 4), stone)
	_solid(c + Vector3(-fw, wh / 2, 0), Vector3(4, wh, fw * 2), stone)   # west wall
	_solid(c + Vector3(fw, wh / 2, -fw / 2 - 10), Vector3(4, wh, fw - 20), stone)   # east wall with a gate gap
	_solid(c + Vector3(fw, wh / 2, fw / 2 + 10), Vector3(4, wh, fw - 20), stone)
	_vis(c + Vector3(fw, wh + 2, 0), Vector3(5, 4, 40), Color(0.75, 0.5, 0.3))
	_label("SAND FORT", c + Vector3(fw + 3, wh + 7, 0), 260, Color(1, 0.85, 0.4), PI / 2)
	for tx in [-fw, fw]:
		for tz in [-fw, fw]:
			var tw := CylinderMesh.new()
			tw.top_radius = 7.0
			tw.bottom_radius = 8.0
			tw.height = wh + 10
			tw.radial_segments = 12
			Beast.part(self, tw, stone, c + Vector3(tx, (wh + 10) / 2, tz))
			var dome := SphereMesh.new()
			dome.radius = 7.0
			dome.height = 7.0
			dome.is_hemisphere = true
			dome.radial_segments = 14
			dome.rings = 5
			Beast.part(self, dome, Color(1, 0.78, 0.25), c + Vector3(tx, wh + 10, tz), Vector3.ONE, Vector3.ZERO, 0.3, 0.6)
	_solid(c + Vector3(-20, 10, 0), Vector3(60, 20, 70), Color(0.92, 0.72, 0.5))   # inner palace
	var pd := SphereMesh.new()
	pd.radius = 16.0
	pd.height = 16.0
	pd.is_hemisphere = true
	pd.radial_segments = 18
	pd.rings = 6
	Beast.part(self, pd, Color(1, 0.78, 0.25), c + Vector3(-20, 20, 0), Vector3.ONE, Vector3.ZERO, 0.3, 0.6)
	# oasis
	var oasis := c + Vector3(260, 0, 220)
	var pool := CylinderMesh.new()
	pool.top_radius = 26.0
	pool.bottom_radius = 26.0
	pool.height = 0.1
	pool.radial_segments = 24
	var om := StandardMaterial3D.new()
	om.albedo_color = Color(0.1, 0.55, 0.6)
	om.roughness = 0.05
	pool.material = om
	var omi := MeshInstance3D.new()
	omi.mesh = pool
	omi.position = oasis + Vector3(0, 0.1, 0)
	add_child(omi)
	var palms := []
	for k in 14:
		var a := TAU * k / 14.0
		palms.append(_xf(oasis + Vector3(cos(a), 0, sin(a)) * rng.randf_range(30, 40), rng.randf() * TAU, rng.randf_range(2.2, 3.0)))
	_mm_glb("res://assets/world/props/palm_a.glb", palms, 260.0)
	_label("OASIS", oasis + Vector3(0, 8, 0), 160, Color(1, 1, 1, 0.9))


# ---------------------------------------------------------------- HARBOUR CITY (south): containers, cranes, cargo ship
func _harbour() -> void:
	var c := HARBOUR
	var h := 650.0
	var concrete := Beast.tex_mat("asphalt", 10.0, Color(0.75, 0.75, 0.75), 0.9)
	_island_base(c, h, concrete, 30.0)
	_loop_road(c, 400.0)
	_road(Vector3(-200, 0, c.z - h), Vector3(-200, 0, c.z - 400.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var cbox := Beast.box(Vector3(12, 2.6, 2.5))
	var cols := [Color(0.8, 0.2, 0.15), Color(0.15, 0.35, 0.75), Color(0.2, 0.6, 0.3), Color(0.95, 0.65, 0.1)]
	var stacks := [[], [], [], []]
	for row in 14:
		for col in 10:
			var base := c + Vector3(-200 + col * 16.0, 0, 120 + row * 4.0)
			var hgt := rng.randi_range(1, 4)
			for lv in hgt:
				stacks[rng.randi() % 4].append(_xf(base + Vector3(0, 1.3 + lv * 2.6, 0)))
	for k in 4:
		_mm_mesh(cbox, Beast.mat(cols[k], 0.7, 0.2), stacks[k], 400.0)
	_solid(c + Vector3(-130, 6, 150), Vector3(170, 12, 70), Color(0.5, 0.5, 0.5)).visible = false   # container yard collider
	for k in 4:   # cranes along the south quay
		var cp := c + Vector3(-240 + k * 110.0, 0, h - 40)
		for lx in [-8.0, 8.0]:
			for lz in [-6.0, 6.0]:
				_solid(cp + Vector3(lx, 20, lz), Vector3(1.5, 40, 1.5), Color(1, 0.78, 0.15))
		_vis(cp + Vector3(0, 41, 10), Vector3(3, 3, 70), Color(1, 0.78, 0.15), 0.5, 0.3)
		_vis(cp + Vector3(0, 38, 30), Vector3(6, 4, 6), Color(0.9, 0.2, 0.15))
	for k in 6:   # warehouses
		_solid(c + Vector3(150 + (k % 3) * 70.0, 9, -120 + (k / 3) * 90.0), Vector3(55, 18, 60), Color(0.55, 0.6, 0.65))
	# cargo ship moored at the quay
	var ship := c + Vector3(-60, 0, h + 45)
	var hull := PrismMesh.new()
	hull.size = Vector3(30, 14, 180)
	Beast.part(self, hull, Color(0.15, 0.2, 0.3), ship + Vector3(0, 2, 0), Vector3.ONE, Vector3(PI, 0, 0))
	_vis(ship + Vector3(0, 9.5, 0), Vector3(30, 1, 180), Color(0.6, 0.15, 0.12))
	_vis(ship + Vector3(0, 18, 70), Vector3(24, 16, 18), Color(0.95, 0.95, 0.95))
	var deck := [[], [], [], []]
	for row in 10:
		for col in 2:
			for lv in 3:
				deck[(row + col + lv) % 4].append(_xf(ship + Vector3(-7 + col * 14.0, 11.3 + lv * 2.6, -60 + row * 13.0), PI / 2))
	for k in 4:
		_mm_mesh(cbox, Beast.mat(cols[k], 0.7, 0.2), deck[k], 400.0)
	_label("HARBOUR CITY", c + Vector3(-200, 16, -h + 80), 320, Color(0.8, 0.9, 1))


# ---------------------------------------------------------------- SONE KA TAPU + SONE KA PUL
func _isle2() -> void:
	var c := ISLE
	var h := ISLE_H
	var sand := Beast.tex_mat("sand", 4.0, Color(1.0, 0.86, 0.62), 0.95)
	var grass := Beast.tex_mat("grass", 4.0, Color(0.7, 0.9, 0.62), 0.95)
	var asphalt := Beast.tex_mat("asphalt", 6.0, Color(0.62, 0.62, 0.66))
	_solid(c + Vector3(0, -0.5, 0), Vector3(h * 2, 1.0, h * 2), Color.WHITE, sand)
	_vis(c + Vector3(0, 0.02, 0), Vector3(h * 2 - 120, 0.04, h * 2 - 120), Color.WHITE).material_override = grass
	var ang := atan2(3.0, 30.0)
	for sgn in [-1.0, 1.0]:
		_solid(c + Vector3(0, -2.0, sgn * (h + 15.0)), Vector3(h * 2 + 60, 1.0, 30.2), Color.WHITE, sand, Vector3(sgn * ang, 0, 0))
		_solid(c + Vector3(sgn * (h + 15.0), -2.0, 0), Vector3(30.2, 1.0, h * 2), Color.WHITE, sand, Vector3(0, 0, -sgn * ang))
	# SONE KA PUL: deck from the main island's east sand (x 540) to the island (x 850), golden towers + cables
	var x0 := 540.0
	var x1 := c.x - h + 10.0
	_solid(Vector3((x0 + x1) / 2, -0.2, 0), Vector3(x1 - x0, 0.4, 16), Color(0.55, 0.52, 0.5))
	_vis(Vector3((x0 + x1) / 2, 0.02, 0), Vector3(x1 - x0, 0.04, 12), Color.WHITE).material_override = asphalt
	_vis(Vector3((CoastScriptRing() + x0) / 2, 0.05, 0), Vector3(x0 - CoastScriptRing(), 0.04, 12), Color.WHITE).material_override = asphalt
	for s2 in [-7.6, 7.6]:
		_vis(Vector3((x0 + x1) / 2, 0.6, s2), Vector3(x1 - x0, 1.2, 0.3), Color(1, 0.78, 0.25), 0.3, 0.5)
	var post := CylinderMesh.new()
	post.top_radius = 1.0
	post.bottom_radius = 1.2
	post.height = 5.0
	post.radial_segments = 8
	var posts := []
	var bulbs := []
	var xx := x0 + 10.0
	while xx < x1:
		posts.append(_xf(Vector3(xx, -2.5, 0)))
		bulbs.append(_xf(Vector3(xx, 4.2, 7.6)))
		bulbs.append(_xf(Vector3(xx, 4.2, -7.6)))
		xx += 30.0
	_mm_mesh(post, Beast.mat(Color(0.5, 0.48, 0.45), 0.8), posts)
	var b := SphereMesh.new()
	b.radius = 0.3
	b.height = 0.6
	b.radial_segments = 8
	b.rings = 4
	_mm_mesh(b, _glow_mat(Color(1, 0.85, 0.55), 2.5), bulbs)
	for tx in [x0 + 80.0, x1 - 80.0]:   # suspension towers
		for s3 in [-8.5, 8.5]:
			_vis(Vector3(tx, 22, s3), Vector3(2.2, 44, 2.2), Color(1, 0.76, 0.22), 0.3, 0.6)
		_vis(Vector3(tx, 43, 0), Vector3(2.2, 2.2, 19), Color(1, 0.76, 0.22), 0.3, 0.6)
	var span := (x1 - x0) - 160.0
	for s4 in [-8.5, 8.5]:
		for seg in 3:   # cables: tower tops down to the deck at both ends and across the middle
			var a: Vector3 = [Vector3(x0, 1.5, s4), Vector3(x0 + 80, 43, s4), Vector3(x1 - 80, 43, s4), Vector3(x1, 1.5, s4)][seg]
			var e: Vector3 = [Vector3(x0, 1.5, s4), Vector3(x0 + 80, 43, s4), Vector3(x1 - 80, 43, s4), Vector3(x1, 1.5, s4)][seg + 1]
			var mid: Vector3 = (a + e) / 2.0 - (Vector3(0, 10, 0) if seg == 1 else Vector3.ZERO)
			var cab := MeshInstance3D.new()
			cab.mesh = Beast.box(Vector3(0.25, 0.25, a.distance_to(e)))
			cab.material_override = Beast.mat(Color(0.9, 0.7, 0.2), 0.3, 0.6)
			add_child(cab)
			cab.look_at_from_position(mid, e if seg != 1 else e - Vector3(0, 10, 0), Vector3.UP)
	_label("SONE KA PUL", Vector3(x0 + 80, 46, 0), 220, Color(1, 0.85, 0.35), PI / 2)
	# TAPU CIRCUIT: a square racing loop with a checkered start
	var lr := 150.0
	for sgn in [-1.0, 1.0]:
		_vis(c + Vector3(0, 0.05, sgn * lr), Vector3(lr * 2 + 14, 0.04, 14), Color.WHITE).material_override = asphalt
		_vis(c + Vector3(sgn * lr, 0.05, 0), Vector3(14, 0.04, lr * 2 + 14), Color.WHITE).material_override = asphalt
	_vis(c + Vector3(-lr - 7 - (c.x - h + 10 - (c.x - lr - 7)) / 2.0 + 0.0, 0.05, 0), Vector3(absf((c.x - lr - 7) - x1), 0.04, 12), Color.WHITE).material_override = asphalt   # bridge → circuit
	for k in 7:
		for j in 2:
			_vis(c + Vector3(-lr + 1.0 + j * 1.0, 0.08, -6.0 + k * 2.0), Vector3(1.0, 0.02, 2.0), Color.WHITE if (k + j) % 2 == 0 else Color(0.05, 0.05, 0.05))
	_label("ISLAND CIRCUIT", c + Vector3(-lr, 6, -16), 120, Color.WHITE, -PI / 2)
	# resort tower (business: SONE KA TAPU RESORT)
	var rp := c + Vector3(0, 0, -60)
	_solid(rp + Vector3(0, 30, 0), Vector3(34, 60, 22), Color(0.96, 0.93, 0.86))
	for k in 12:
		_vis(rp + Vector3(0, 4 + k * 4.8, 11.1), Vector3(32, 1.6, 0.2), Color(0.25, 0.45, 0.7), 0.1, 0.6)
	_vis(rp + Vector3(0, 60.5, 0), Vector3(36, 1.2, 24), Color(1, 0.78, 0.25), 0.3, 0.6)
	_label("SONE KA TAPU RESORT", rp + Vector3(0, 63, 12), 200, Color(1, 0.82, 0.3))
	# mountain (solid)
	var mtn := CylinderMesh.new()
	mtn.top_radius = 8.0
	mtn.bottom_radius = 75.0
	mtn.height = 60.0
	mtn.radial_segments = 12
	mtn.rings = 3
	var mi := MeshInstance3D.new()
	mi.mesh = mtn
	mi.material_override = grass
	mi.position = c + Vector3(60, 30, 120)
	add_child(mi)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mtn.create_convex_shape()
	sb.add_child(cs)
	sb.position = mi.position
	add_child(sb)
	# airstrip + a private jet (Sheru's, of course)
	var ax := c.x + 200.0
	_vis(Vector3(ax, 0.05, 0), Vector3(30, 0.04, 380), Color.WHITE).material_override = asphalt
	var marks := []
	for k in 18:
		marks.append(_xf(Vector3(ax, 0.08, -170 + k * 20.0)))
	_mm_mesh(Beast.box(Vector3(0.8, 0.02, 8.0)), Beast.mat(Color.WHITE, 0.6), marks)
	_jet(Vector3(ax, 0, 120))
	_label("SHERU AIRSTRIP", Vector3(ax, 6, -190), 120, Color(1, 0.85, 0.35), PI)
	# palms + villas + a few umbrellas on its beaches
	var palms := []
	for k in 80:
		var u := randf_range(-h + 20, h - 20)
		var v := randf_range(h - 70, h - 10)
		var pos: Vector3 = c + [Vector3(u, 0, v), Vector3(u, 0, -v), Vector3(-v, 0, u), Vector3(v, 0, u)][k % 4]
		if absf(pos.z) < 14 and pos.x < c.x:
			continue   # keep the bridge road clear
		palms.append(_xf(pos, randf() * TAU, randf_range(2.2, 3.0)))
	_mm_glb("res://assets/world/props/palm_a.glb", palms, 170.0)
	for k in 8:
		fr._building(c + Vector3(-100 + (k % 4) * 60, 0, 190 if k < 4 else -195), Vector2(18, 18))


func CoastScriptRing() -> float:
	return RING + 6.0


## A private jet from simple shapes (fuselage, wings, tail, engines), parked on the airstrip.
func _jet(at: Vector3) -> void:
	var white := Color(0.95, 0.95, 0.97)
	var gold := Color(1, 0.78, 0.25)
	var body := CapsuleMesh.new()
	body.radius = 1.6
	body.height = 24.0
	body.radial_segments = 16
	body.rings = 6
	Beast.part(self, body, white, at + Vector3(0, 3.0, 0), Vector3.ONE, Vector3(PI / 2, 0, 0), 0.3, 0.3)
	_vis(at + Vector3(0, 2.4, 1.5), Vector3(22, 0.35, 4.5), white, 0.3, 0.3)            # wings
	_vis(at + Vector3(0, 6.2, 10.5), Vector3(0.4, 5.0, 3.5), gold, 0.3, 0.6)             # tail fin
	_vis(at + Vector3(0, 8.4, 11.2), Vector3(7.5, 0.3, 2.2), white, 0.3, 0.3)            # tail plane
	for s5 in [-2.6, 2.6]:
		var eng := CylinderMesh.new()
		eng.top_radius = 0.7
		eng.bottom_radius = 0.7
		eng.height = 3.4
		eng.radial_segments = 12
		Beast.part(self, eng, Color(0.75, 0.75, 0.78), at + Vector3(s5, 3.8, 7.5), Vector3.ONE, Vector3(PI / 2, 0, 0), 0.3, 0.7)
	for k in 6:   # windows
		_vis(at + Vector3(1.55, 3.4, -6.0 + k * 2.0), Vector3(0.1, 0.5, 0.9), Color(0.1, 0.15, 0.25), 0.1, 0.5)
	_vis(at + Vector3(0, 3.0, 0), Vector3(1.0, 0.25, 22), gold, 0.3, 0.6)               # gold stripe
	_label("LION ONE", at + Vector3(1.7, 4.4, 2), 70, gold, PI / 2)


# ---------------------------------------------------------------- beach (Sheru Beach props; container is shifted to the south coast)
func _beach() -> void:
	# entrance arch from the coast road
	for x in [-9.0, 9.0]:
		_vis(Vector3(x, 4.0, 316), Vector3(1.0, 8.0, 1.0), Color(0.95, 0.9, 0.8))
	_vis(Vector3(0, 8.3, 316), Vector3(19.5, 1.2, 1.2), Color(1, 0.78, 0.25), 0.3, 0.5)
	_label("SHERU BEACH", Vector3(0, 10.0, 316.7), 260, Color(1, 0.82, 0.3))
	# palms: a promenade row + clusters
	var palms_a := []
	var palms_b := []
	for i in 34:
		var x := -300.0 + i * 18.0 + randf_range(-3, 3)
		(palms_a if i % 2 == 0 else palms_b).append(_xf(Vector3(x, 0, 330 + randf_range(-2, 2)), randf() * TAU, randf_range(2.3, 3.0)))
	for k in 18:
		var c := Vector3(randf_range(-280, 280), 0, randf_range(345, 395))
		for j in 3:
			palms_a.append(_xf(c + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), randf() * TAU, randf_range(2.0, 2.8)))
	_mm_glb("res://assets/world/props/palm_a.glb", palms_a, 160.0)
	_mm_glb("res://assets/world/props/palm_b.glb", palms_b, 160.0)
	# umbrellas (striped canopies in 4 colours) + loungers
	var canopy := CylinderMesh.new()
	canopy.top_radius = 0.05
	canopy.bottom_radius = 1.8
	canopy.height = 0.7
	canopy.radial_segments = 10
	canopy.rings = 1
	var pole := CylinderMesh.new()
	pole.top_radius = 0.05
	pole.bottom_radius = 0.05
	pole.height = 2.6
	pole.radial_segments = 6
	var cols := [Color(0.95, 0.2, 0.25), Color(1, 0.75, 0.1), Color(0.1, 0.55, 0.95), Color(0.15, 0.8, 0.5)]
	var by_col := [[], [], [], []]
	var poles := []
	var loungers := []
	for i in 40:
		var p := Vector3(-250 + i * 12.5 + randf_range(-2, 2), 0, 380 + randf_range(-6, 12))
		by_col[i % 4].append(_xf(p + Vector3(0, 2.6, 0)))
		poles.append(_xf(p + Vector3(0, 1.3, 0)))
		for s in [-1.0, 1.0]:
			loungers.append(_xf(p + Vector3(s * 1.2, 0, 1.0), PI, 1.0))
	for c in 4:
		_mm_mesh(canopy, Beast.mat(cols[c], 0.7), by_col[c], 150.0)
	_mm_mesh(pole, Beast.mat(Color(0.9, 0.9, 0.9), 0.5), poles, 150.0)
	_mm_glb("res://assets/world/interior/lounge_chair.glb", _scaled(loungers, "res://assets/world/interior/lounge_chair.glb", 1.9), 110.0)
	_cafe(Vector3(-60, 0, 352))
	_lifeguard(Vector3(60, 0, 395))
	_pier(Vector3(130, 0, 400))
	_volleyball(Vector3(-130, 0, 375))
	for r in [[Vector3(-30, 0, 360), PI], [Vector3(200, 0, 365), PI], [Vector3(-260, 0, 365), PI]]:   # not on the south bridge road (x -200)
		fr._ramp(r[0] + Vector3(0, 0, SOUTH), r[1])   # sand jumps toward the sea



## Uniform scale so the GLB's longest side is `size` metres.
func _scaled(xforms: Array, path: String, size: float) -> Array:
	var n: Node3D = load(path).instantiate()
	var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	var bb: AABB = fr._rel_xform(mi, n) * mi.get_aabb()
	n.free()
	var s := size / maxf(bb.size.x, bb.size.z)
	var out := []
	for x: Transform3D in xforms:
		out.append(Transform3D(x.basis.scaled(Vector3.ONE * s), x.origin - Vector3(0, bb.position.y * s, 0)))
	return out


func _sea() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(6400, 6400)
	plane.subdivide_width = 90
	plane.subdivide_depth = 90
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back, specular_schlick_ggx, fog_disabled;   // opaque: no overdraw (phone fill rate)
uniform vec4 deep : source_color = vec4(0.0, 0.18, 0.4, 0.98);
uniform vec4 shallow : source_color = vec4(0.0, 0.55, 0.68, 0.9);
uniform vec3 horizon : source_color = vec3(0.5, 0.7, 0.86);
uniform vec4 isles[5];
varying float shore;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = 1e9;   // distance to the nearest island edge (coast.ISLANDS)
	for (int i = 0; i < 5; i++) {
		d = min(d, max(abs(w.x - isles[i].x), abs(w.z - isles[i].y)) - isles[i].z);
	}
	shore = clamp(d / 120.0, 0.0, 1.0);
	float h = sin(w.x * 0.08 + TIME * 1.3) * 0.25 + sin(w.z * 0.11 - TIME * 1.7) * 0.2;
	VERTEX.y += h * (0.3 + shore);
	NORMAL = normalize(vec3(-cos(w.x * 0.08 + TIME * 1.3) * 0.02, 1.0, cos(w.z * 0.11 - TIME * 1.7) * 0.022));
}
void fragment() {
	vec4 c = mix(shallow, deep, shore);
	float far = smoothstep(120.0, 650.0, length(VERTEX));   // own soft haze (city fog is off for water)
	ALBEDO = mix(c.rgb, horizon, far);
	ROUGHNESS = 0.06;
	METALLIC = 0.25;
	SPECULAR = 0.8;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.02, 0.05, 0.08) * fres * (1.0 - far);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	var iv := PackedVector4Array()
	for isl in ISLANDS:
		iv.append(Vector4(isl[0].x, isl[0].z, isl[1], 0.0))
	m.set_shader_parameter("isles", iv)
	var sea := MeshInstance3D.new()
	sea.mesh = plane
	sea.material_override = m
	sea.position = Vector3(0, WATER_Y, 0)   # under the island (land is opaque above it)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	_foam = StandardMaterial3D.new()   # surf line where the water meets the sand, all four sides
	_foam.albedo_color = Color(1, 1, 1, 0.55)
	_foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var e := SAND + 3.5
	for f in [[Vector3(0, 0, e), 0.0], [Vector3(0, 0, -e), 0.0], [Vector3(e, 0, 0), PI / 2], [Vector3(-e, 0, 0), PI / 2]]:
		var foam := MeshInstance3D.new()
		var fq := PlaneMesh.new()
		fq.size = Vector2(SAND * 2 + 10, 3.0)
		foam.mesh = fq
		foam.material_override = _foam
		foam.position = f[0] + Vector3(0, WATER_Y + 0.05, 0)
		foam.rotation.y = f[1]
		add_child(foam)


func _cafe(at: Vector3) -> void:
	var wood := Color(0.55, 0.36, 0.2)
	_solid(at + Vector3(0, 1.6, -3), Vector3(12, 3.2, 0.4), wood)
	for x in [-5.8, 5.8]:
		_solid(at + Vector3(x, 1.6, 0), Vector3(0.4, 3.2, 6.4), wood)
	_solid(at + Vector3(0, 0.6, 1.8), Vector3(9, 1.2, 1.0), Color(0.3, 0.2, 0.12))   # counter
	var roof := PrismMesh.new()
	roof.size = Vector3(14, 2.4, 8)
	Beast.part(_parent, roof, Color(0.82, 0.68, 0.38), at + Vector3(0, 4.4, 0), Vector3.ONE, Vector3(0, PI / 2, 0))
	_label("SHERU BEACH CAFE", at + Vector3(0, 3.6, 3.3), 110, Color(1, 0.85, 0.35))
	_label("TEA • COCONUT WATER • ICE CANDY", at + Vector3(0, 2.6, 3.3), 60, Color.WHITE)
	var stool := CylinderMesh.new()
	stool.top_radius = 0.35
	stool.bottom_radius = 0.3
	stool.height = 0.8
	stool.radial_segments = 8
	var xs := []
	for i in 6:
		xs.append(_xf(at + Vector3(-3.75 + i * 1.5, 0.4, 3.2)))
	_mm_mesh(stool, Beast.mat(Color(0.9, 0.3, 0.2), 0.6), xs)
	var bulbs := []   # string lights along the front
	for i in 14:
		bulbs.append(_xf(at + Vector3(-6.5 + i * 1.0, 3.2 - absf(i - 6.5) * 0.04, 3.4)))
	var b := SphereMesh.new()
	b.radius = 0.12
	b.height = 0.24
	b.radial_segments = 6
	b.rings = 3
	_mm_mesh(b, _glow_mat(Color(1, 0.8, 0.45)), bulbs)


func _lifeguard(at: Vector3) -> void:
	var white := Color(0.95, 0.95, 0.95)
	for p in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_vis(at + Vector3(p.x * 1.2, 2.0, p.y * 1.2), Vector3(0.2, 4.0, 0.2), white)
	_solid(at + Vector3(0, 4.1, 0), Vector3(3.2, 0.2, 3.2), Color(0.55, 0.36, 0.2))
	_vis(at + Vector3(0, 5.3, -0.6), Vector3(3.0, 2.2, 1.8), Color(0.9, 0.15, 0.15))
	_vis(at + Vector3(0, 6.6, -0.3), Vector3(3.6, 0.3, 3.0), white)
	_vis(at + Vector3(2.0, 2.0, 1.8), Vector3(0.5, 4.2, 0.2), Color(0.55, 0.36, 0.2), 0.8)   # ladder
	_label("LIFEGUARD", at + Vector3(0, 5.4, 0.35), 60, Color.WHITE)


func _pier(at: Vector3) -> void:
	var wood := Color(0.5, 0.33, 0.18)
	var length := 130.0
	_solid(at + Vector3(0, 0.55, length / 2), Vector3(6, 0.3, length), wood)
	var post := CylinderMesh.new()
	post.top_radius = 0.22
	post.bottom_radius = 0.22
	post.height = 6.0
	post.radial_segments = 6
	var posts := []
	for i in int(length / 8.0) + 1:
		for s in [-2.8, 2.8]:
			posts.append(_xf(at + Vector3(s, -2.4, i * 8.0)))
	_mm_mesh(post, Beast.mat(Color(0.35, 0.22, 0.12), 0.9), posts, 180.0)
	_solid(at + Vector3(0, 0.55, length + 6), Vector3(16, 0.3, 12), wood)   # end platform
	for i in 9:   # rails
		for s in [-3.0, 3.0]:
			_vis(at + Vector3(s, 1.2, i * 16.0 + 4), Vector3(0.12, 1.0, 0.12), wood)
	for s in [-3.0, 3.0]:
		_vis(at + Vector3(s, 1.65, length / 2), Vector3(0.1, 0.1, length), wood)
	_label("SHERU PIER", at + Vector3(0, 3.5, 2), 120, Color(1, 0.85, 0.35), PI)
	for i in 4:   # boats bobbing beside the pier
		var boat := Node3D.new()
		boat.position = at + Vector3(-12 if i % 2 == 0 else 12, WATER_Y, 40 + i * 22)
		_parent.add_child(boat)
		var hull := PrismMesh.new()
		hull.size = Vector3(2.4, 1.2, 6.0)
		Beast.part(boat, hull, [Color(0.9, 0.9, 0.95), Color(0.85, 0.25, 0.2), Color(0.15, 0.4, 0.8), Color(1, 0.75, 0.2)][i], Vector3(0, 0.2, 0), Vector3.ONE, Vector3(PI, 0, 0))
		Beast.part(boat, Beast.box(Vector3(1.4, 0.8, 1.6)), Color.WHITE, Vector3(0, 0.9, -0.6))
		_boats.append(boat)


func _volleyball(at: Vector3) -> void:
	for x in [-5.0, 5.0]:
		_vis(at + Vector3(x, 1.3, 0), Vector3(0.15, 2.6, 0.15), Color(0.9, 0.9, 0.9))
	_vis(at + Vector3(0, 2.2, 0), Vector3(10, 0.9, 0.04), Color(1, 1, 1))
	var ball := SphereMesh.new()
	ball.radius = 0.22
	ball.height = 0.44
	ball.radial_segments = 10
	ball.rings = 5
	Beast.part(_parent, ball, Color(1, 0.85, 0.2), at + Vector3(2, 0.22, 3))


# ---------------------------------------------------------------- gardens
func _garden(c: Vector3, idx: int) -> void:
	var grass := Beast.tex_mat("grass", 3.0, Color(0.75, 0.95, 0.7), 0.95)
	var lawn := _vis(c + Vector3(0, 0.05, 0), Vector3(29, 0.06, 29), Color.WHITE)
	lawn.material_override = grass
	var path := Color(0.86, 0.82, 0.74)
	_vis(c + Vector3(0, 0.1, 0), Vector3(3.2, 0.06, 29), path)
	_vis(c + Vector3(0, 0.1, 0), Vector3(29, 0.06, 3.2), path)
	for s in [-1.0, 1.0]:   # gold edging
		_vis(c + Vector3(s * 1.7, 0.14, 0), Vector3(0.12, 0.06, 29), Color(1, 0.78, 0.25), 0.3, 0.5)
		_vis(c + Vector3(0, 0.14, s * 1.7), Vector3(29, 0.06, 0.12), Color(1, 0.78, 0.25), 0.3, 0.5)
	# hedges round the edge, flower beds in each quarter, bushes, benches, lamps
	var hedges := []
	for i in 12:
		for side in 4:
			var t := -13.0 + i * 2.4
			if absf(t) < 3.0:
				continue   # gaps for the paths
			var p: Vector3 = Vector3(t, 0, 13.6) if side == 0 else (Vector3(t, 0, -13.6) if side == 1 else (Vector3(13.6, 0, t) if side == 2 else Vector3(-13.6, 0, t)))
			hedges.append(_xf(c + p, 0.0 if side < 2 else PI / 2, 1.1))
	_mm_glb("res://assets/world/props/hedge.glb", hedges, 140.0)
	var flowers := []
	var bushes := []
	for q in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var qc := c + Vector3(q.x * 7.5, 0, q.y * 7.5)
		for k in 14:
			var a := TAU * k / 14.0
			flowers.append(_xf(qc + Vector3(cos(a), 0, sin(a)) * 3.2, randf() * TAU, 1.2))
		bushes.append(_xf(qc, 0.0, 1.6))
	_mm_glb("res://assets/world/props/flowers.glb", flowers, 120.0)
	_mm_glb("res://assets/world/props/bush_flowers.glb", bushes, 140.0)
	var benches := []
	for s in [-1.0, 1.0]:
		benches.append(_xf(c + Vector3(2.8, 0, s * 8.0), -PI / 2))
		benches.append(_xf(c + Vector3(-2.8, 0, s * 8.0), PI / 2))
	_mm_glb("res://assets/world/props/bench.glb", benches, 110.0)
	var lamps := []
	var bulbs := []
	for q in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var lp := c + Vector3(q.x * 2.6, 0, q.y * 12.0)
		lamps.append(_xf(lp + Vector3(0, 1.6, 0)))
		bulbs.append(_xf(lp + Vector3(0, 3.3, 0)))
	var post := CylinderMesh.new()
	post.top_radius = 0.07
	post.bottom_radius = 0.1
	post.height = 3.2
	post.radial_segments = 6
	_mm_mesh(post, Beast.mat(Color(0.15, 0.15, 0.17), 0.4, 0.6), lamps, 140.0)
	var b := SphereMesh.new()
	b.radius = 0.25
	b.height = 0.5
	b.radial_segments = 8
	b.rings = 4
	_mm_mesh(b, _glow_mat(Color(1, 0.85, 0.55), 2.5), bulbs, 140.0)
	if idx == 0:
		_fountain(c)
		_label("SHERU GARDEN", c + Vector3(0, 5.5, 14.3), 160, Color(1, 0.82, 0.3))
	else:
		_pond(c)
		_bandstand(c + Vector3(-7.5, 0, -7.5))
		_label("FLOWER GARDEN", c + Vector3(0, 5.5, 14.3), 160, Color(1, 0.6, 0.8))
	for k in 2:   # locals strolling round the garden
		var n := Beast.glb(WALK_KINDS[(idx * 2 + k) % WALK_KINDS.size()])
		add_child(n)
		var ap := Beast.anim(n)
		ap.play("walk")
		_walkers.append({"node": n, "ap": ap, "centre": c, "r": 10.5, "a": randf() * TAU, "speed": 0.13 * (1 if k == 0 else -1)})


func _fountain(c: Vector3) -> void:
	var f: Node3D = load("res://assets/world/props/fountain.glb").instantiate()
	f.scale = Vector3.ONE * 1.6
	f.position = c
	add_child(f)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 3.0
	sh.height = 2.0
	cs.shape = sh
	cs.position.y = 1.0
	sb.add_child(cs)
	sb.position = c
	add_child(sb)
	var jet := CPUParticles3D.new()
	jet.amount = 50
	jet.lifetime = 1.3
	jet.position = c + Vector3(0, 2.4, 0)
	jet.direction = Vector3.UP
	jet.spread = 14.0
	jet.initial_velocity_min = 4.0
	jet.initial_velocity_max = 5.5
	jet.gravity = Vector3(0, -9.8, 0)
	var d := SphereMesh.new()
	d.radius = 0.07
	d.height = 0.14
	d.radial_segments = 6
	d.rings = 3
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.75, 0.9, 1.0, 0.8)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	d.material = dm
	jet.mesh = d
	jet.visibility_range_end = 90.0
	add_child(jet)


func _pond(c: Vector3) -> void:
	var rim := CylinderMesh.new()
	rim.top_radius = 6.2
	rim.bottom_radius = 6.2
	rim.height = 0.4
	rim.radial_segments = 32
	Beast.part(self, rim, Color(0.8, 0.78, 0.72), c + Vector3(0, 0.2, 0))
	var water := CylinderMesh.new()
	water.top_radius = 5.8
	water.bottom_radius = 5.8
	water.height = 0.1
	water.radial_segments = 32
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.15, 0.5, 0.6)
	wm.roughness = 0.05
	wm.metallic = 0.2
	water.material = wm
	var w := MeshInstance3D.new()
	w.mesh = water
	w.position = c + Vector3(0, 0.38, 0)
	add_child(w)
	var pad := CylinderMesh.new()
	pad.top_radius = 0.55
	pad.bottom_radius = 0.55
	pad.height = 0.03
	pad.radial_segments = 10
	var lotus := SphereMesh.new()
	lotus.radius = 0.25
	lotus.height = 0.3
	lotus.radial_segments = 8
	lotus.rings = 4
	var pads := []
	var flowers := []
	for i in 12:
		var a := TAU * i / 12.0 + randf() * 0.3
		var p := c + Vector3(cos(a), 0, sin(a)) * randf_range(1.5, 4.8) + Vector3(0, 0.45, 0)
		pads.append(_xf(p))
		if i % 2 == 0:
			flowers.append(_xf(p + Vector3(0, 0.12, 0)))
	_mm_mesh(pad, Beast.mat(Color(0.2, 0.55, 0.2), 0.6), pads)
	_mm_mesh(lotus, Beast.mat(Color(1, 0.55, 0.75), 0.5), flowers)
	# little wooden bridge over the pond (walkable)
	_solid(c + Vector3(0, 0.75, 0), Vector3(1.8, 0.2, 13.0), Color(0.55, 0.36, 0.2))
	for s in [-0.85, 0.85]:
		_vis(c + Vector3(s, 1.25, 0), Vector3(0.08, 0.8, 13.0), Color(0.45, 0.28, 0.15))


func _bandstand(c: Vector3) -> void:
	var base := CylinderMesh.new()
	base.top_radius = 3.2
	base.bottom_radius = 3.4
	base.height = 0.6
	base.radial_segments = 8
	Beast.part(self, base, Color(0.92, 0.9, 0.86), c + Vector3(0, 0.3, 0))
	var pil := CylinderMesh.new()
	pil.top_radius = 0.12
	pil.bottom_radius = 0.12
	pil.height = 3.0
	pil.radial_segments = 6
	var xs := []
	for i in 6:
		var a := TAU * i / 6.0
		xs.append(_xf(c + Vector3(cos(a) * 2.8, 2.1, sin(a) * 2.8)))
	_mm_mesh(pil, Beast.mat(Color(1, 0.78, 0.25), 0.3, 0.5), xs)
	var dome := SphereMesh.new()
	dome.radius = 3.4
	dome.height = 3.4
	dome.is_hemisphere = true
	dome.radial_segments = 16
	dome.rings = 6
	Beast.part(self, dome, Color(1, 0.78, 0.25), c + Vector3(0, 3.6, 0), Vector3(1, 0.6, 1), Vector3.ZERO, 0.3, 0.5)


# ---------------------------------------------------------------- per frame (cheap)
func tick(delta: float, me: Vector3) -> void:
	_t += delta
	if _beam:
		_beam.rotation.y = _t * 0.6
	if maxf(absf(me.x), absf(me.z)) > LAND - 40.0:   # beach life only near the coast
		for i in _boats.size():
			var b: Node3D = _boats[i]
			b.position.y = WATER_Y + sin(_t * 1.4 + i) * 0.18
			b.rotation.z = sin(_t * 1.1 + i * 2.0) * 0.06
		if _foam:
			_foam.albedo_color.a = 0.35 + 0.25 * sin(_t * 1.6)
	for wk in _walkers:
		var n: Node3D = wk["node"]
		if n.global_position.distance_to(me) > 90.0:
			continue
		wk["a"] += wk["speed"] * delta
		var c: Vector3 = wk["centre"]
		var a: float = wk["a"]
		var p: Vector3 = c + Vector3(cos(a), 0, sin(a)) * float(wk["r"])
		var fwd: Vector3 = Vector3(-sin(a), 0, cos(a)) * signf(float(wk["speed"]))
		n.position = p
		n.rotation.y = atan2(-fwd.x, -fwd.z)
	# fell into the sea: splash and back onto the sand
	var who: Node3D = fr.car if fr.driving else fr.player
	var wp: Vector3 = who.global_position
	if wp.y < WATER_Y - 0.6 and not on_land(wp):
		var best := Vector3.ZERO
		var bd := 1e9
		for isl in ISLANDS:   # back onto the nearest island
			var c: Vector3 = isl[0]
			var h: float = isl[1] - 30.0
			var q := Vector3(clampf(wp.x, c.x - h, c.x + h), 0.8, clampf(wp.z, c.z - h, c.z + h))
			if q.distance_to(wp) < bd:
				bd = q.distance_to(wp)
				best = q
		who.global_position = best
		if fr.driving:
			fr.car.speed = 0.0
			fr.car.velocity = Vector3.ZERO
			fr.car.rotation = Vector3(0, PI, 0)
		who.reset_physics_interpolation()
		fr.controls.notify("STAY OUT OF THE SEA!  (back to the beach)", 2.0)
		Audio.sfx("hit_heavy", -6.0)
