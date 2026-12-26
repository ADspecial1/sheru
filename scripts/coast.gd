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
const AIRSTRIP := Rect2(1285, -240, 30, 480)   # world x/z, along z
## Every island: [centre, half size, name]. Main + Golden Island + three big regions (world ~5x the first island).
const HILLS := Vector3(0, 0, -1800)
const FORT := Vector3(-1800, 0, 0)
const HARBOUR := Vector3(0, 0, 1800)
const NAGAR := Vector3(2100, 0, -1500)   # SHER NAGAR: big open countryside, simple road grid (north-east, bridge from Sone Ka Tapu)
const NAGAR_H := 950.0
## SHERU INTERNATIONAL AIRPORT (G11): the band of Sher Nagar between its z+425 cross road and the outer loop.
const AIR_BAND := Rect2(-850, 432, 1700, 411)                      # Nagar-local x/z, kept free of farms
const RUNWAY := Rect2(1300, -962.5, 1500, 45)                      # world x/z (along x, 1.5 km)
const JET_PARK := Vector3(1680, 0, -800)                           # SHER-1 in front of the hangar, nose to the runway
const SHAPUA := Vector3(2100, 0, 1500)   # SHAPUA GAON: farming village (south-east)
const SHAPUA_H := 950.0
const BHALU := Vector3(4450, 0, 0)       # BHALU GAON: forest village of the bears (far east), twice Shapua's area
const BHALU_H := 1350.0
const ISLANDS := [[Vector3.ZERO, 560.0, "main"], [ISLE, 260.0, "golden"], [HILLS, 700.0, "hills"], [FORT, 700.0, "fort"], [HARBOUR, 650.0, "harbour"],
	[NAGAR, NAGAR_H, "nagar"], [SHAPUA, SHAPUA_H, "shapua"], [BHALU, BHALU_H, "bhalu"]]
## ONE continent (no bridges): every region sits inside WORLD; the gaps between them are countryside.
## The only inland water is SHERU SAGAR, the lake in front of Sheru Beach (pier, jet ski, boat). Ocean all round.
const WORLD := Rect2(-2500, -2500, 8300, 4950)   # x -2500..5800, z -2500..2450
const SeaScript := preload("res://scripts/sea.gd")   # the southern ocean and its islands
const SHEET := Vector2(15300, 14200)            # drawn water, centred on SeaScript.SEA
const CELLS := Vector2(151, 131)                # its mesh cells
const LAKE := Rect2(-560, 560, 1360, 550)       # x -560..800, z 560..1110
## Land roads where the old bridges were + links to the villages: [from, to] (axis aligned)
const LINKS := [[Vector3(RING + 6, 0, 0), Vector3(943, 0, 0)], [Vector3(20, 0, -RING - 6), Vector3(20, 0, -1110)],
	[Vector3(-RING - 6, 0, 20), Vector3(-1110, 0, 20)], [Vector3(-620, 0, 20), Vector3(-620, 0, 1400)], [Vector3(-620, 0, 1400), Vector3(-400, 0, 1400)],
	[Vector3(-620, 0, 1130), Vector3(1250, 0, 1130)], [Vector3(-200, 0, 1130), Vector3(-200, 0, 1150)],
	[Vector3(1250, 0, -255), Vector3(1250, 0, -555)], [Vector3(1250, 0, 157), Vector3(1250, 0, 650)],
	[Vector3(1250, 0, 220), Vector3(3200, 0, 220)], [Vector3(2950, 0, -1000), Vector3(3200, 0, -1000)],
	[Vector3(2950, 0, 1000), Vector3(3200, 0, 1000)]]
## Roadside stops in the countryside (built by villages.gd): [name, centre, yaw (local -z faces the road), features]
const STOPS := [["SHER DHABA", Vector3(55, 0, -830), PI / 2, ["dhaba", "pump", "trucks"]],
	["PURANA MANDIR", Vector3(-860, 0, -25), PI, ["shrine", "tapri"]],
	["MUNNA MOTOR WORKS", Vector3(-655, 0, 330), -PI / 2, ["garage", "pump"]],
	["LAKE VIEW DHABA", Vector3(950, 0, 1095), PI, ["dhaba", "shrine"]],
	["SHER-E-PUNJAB DHABA", Vector3(1750, 0, 255), 0.0, ["dhaba", "pump", "trucks", "tapri"]],
	["SINGH FARMHOUSE", Vector3(2650, 0, 175), PI, ["farm"]]]
## Ground layering (camera near 0.25 m): region/countryside tops 0.04, roads along x top 0.07, along z top 0.085,
## markings top 0.1. Two visible surfaces never overlap at the same height (that is what made the floor blink).
const ROAD_X_Y := 0.05
const ROAD_Z_Y := 0.065
const MARK_Y := 0.09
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
## cols (optional, one per xform): per-instance colour, multiplied into a material with vertex_color_use_as_albedo,
## so many colours share one batch per cell (G8: villages had one batch per colour per cell).
func _mm_mesh(mesh: Mesh, mat: Material, xforms: Array, vis := 0.0, cols := []) -> void:
	_mm_place(mesh, mat, xforms, vis, cols)


## One MultiMeshInstance per 250 m cell, placed at the cell centre: visibility range is measured to the node, so one
## instance at the origin for a whole ring/island made far copies vanish (highway dashes, island trees).
func _mm_place(mesh: Mesh, mat: Material, xforms: Array, vis: float, cols := []) -> void:
	var cells := {}
	for n in xforms.size():
		var x: Transform3D = xforms[n]
		var key := Vector2i(floori(x.origin.x / 250.0), floori(x.origin.z / 250.0)) if vis > 0.0 else Vector2i.ZERO
		if not cells.has(key):
			cells[key] = []
		cells[key].append(n)
	for key: Vector2i in cells:
		var list: Array = cells[key]
		var centre := Vector3((key.x + 0.5) * 250.0, 0, (key.y + 0.5) * 250.0) if vis > 0.0 else Vector3.ZERO
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = not cols.is_empty()
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, (xforms[list[i]] as Transform3D).translated(-centre))
			if mm.use_colors:
				mm.set_instance_color(i, cols[list[i]])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = centre
		if mat:
			mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if vis > 0.0:
			mi.visibility_range_end = vis + 180.0   # + half a cell diagonal: copies at the cell edge stay in range
		_parent.add_child(mi)


## MultiMesh of the first mesh of a GLB (keeps its own materials).
func _mm_glb(path: String, xforms: Array, vis := 0.0) -> void:
	var prop := path.get_file().get_basename()
	var real: Mesh = fr.flora.stand_in(prop)
	if real:
		var k: float = fr.flora.STAND_IN[prop][1]
		_mm_place(real, null, xforms.map(func(x: Transform3D) -> Transform3D: return x * Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO)), vis)
		return
	var n: Node3D = load(path).instantiate()
	var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	var base: Transform3D = fr._rel_xform(mi, n)
	var mesh: Mesh = mi.mesh
	n.free()
	var xs := []
	for x in xforms:
		xs.append(x * base)
	_mm_place(mesh, null, xs, vis)


func _label(text: String, pos: Vector3, size: int, col: Color, yaw := 0.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 18
	l.modulate = col
	l.position = pos
	l.rotation.y = yaw
	l.visibility_range_begin = 30.0   # up close the HUD area banner names the place; the giant sign only cluttered the screen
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
		# outer band: sand on the south (Sheru Beach, faces the lake), grass on the other three sides (continent)
		_vis(Vector3(0, 0.02, sgn * (LAND + SAND) / 2), Vector3(SAND * 2, h, SAND - LAND), Color.WHITE).material_override = sand if sgn > 0.0 else grass
		_vis(Vector3(sgn * (LAND + SAND) / 2, 0.02, 0), Vector3(SAND - LAND, h, LAND * 2), Color.WHITE).material_override = grass
	var wc := WORLD.get_center()
	_solid(Vector3(wc.x, -4.0, wc.y), Vector3(WORLD.size.x + 6000, 1.0, WORLD.size.y + 6000), Color(0.75, 0.66, 0.48))   # sea + lake floor
	_continent()
	_sea()
	# coastal ring highway (square) + link roads from the city's outer road
	var rw := 12.0
	var dashes := []
	for sgn in [-1.0, 1.0]:
		_vis(Vector3(0, ROAD_X_Y, sgn * RING), Vector3(RING * 2 + rw, 0.04, rw), Color.WHITE).material_override = asphalt
		_vis(Vector3(sgn * RING, ROAD_Z_Y, 0), Vector3(rw, 0.04, RING * 2 - rw), Color.WHITE).material_override = asphalt
		var t := -RING + 4.0
		while t < RING - 4.0:
			dashes.append(_xf(Vector3(t, MARK_Y, sgn * RING), PI / 2))
			dashes.append(_xf(Vector3(sgn * RING, MARK_Y, t)))
			t += 8.0
		for k in [-260.0, -140.0, 140.0, 260.0]:   # link roads (city outer road at ±300 → ring)
			var mid := (300.0 + RING) / 2.0
			var len := RING - 300.0
			_vis(Vector3(k, ROAD_Z_Y, sgn * mid), Vector3(11, 0.04, len), Color.WHITE).material_override = asphalt
			_vis(Vector3(sgn * mid, ROAD_X_Y, k), Vector3(len, 0.04, 11), Color.WHITE).material_override = asphalt
	_vis(Vector3(20, ROAD_Z_Y, (300.0 + RING) / 2.0), Vector3(11, 0.04, RING - 300.0), Color.WHITE).material_override = asphalt   # to Sheru Beach
	_mm_mesh(Beast.box(Vector3(0.25, 0.02, 3.0)), Beast.mat(Color(0.95, 0.9, 0.7), 0.6), dashes, 160.0)
	for p in [Vector3(0, 7, RING - 8), Vector3(0, 7, -RING + 8), Vector3(RING - 8, 7, 0), Vector3(-RING + 8, 7, 0)]:
		_label("SHERU COASTAL HIGHWAY", p, 120, Color(1, 0.85, 0.35), atan2(p.x, p.z))
	# villas along the inside of the highway (city building pool picks houses out here)
	for sgn in [-1.0, 1.0]:
		var t2 := -420.0
		while t2 <= 420.0:
			if absf(absf(t2) - 260.0) > 18.0 and absf(absf(t2) - 140.0) > 18.0 and absf(t2 - 20.0) > 18.0:
				fr._building(Vector3(t2, 0, sgn * (RING - 30.0)), Vector2(18, 18))
				if not (sgn > 0.0 and t2 > -60.0 and t2 < 100.0):   # east middle: DUBEY CARS showroom (street.DEALER_POS) + shooting range lane (z 80)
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
		if pos.x > 405.0 and pos.x < 455.0 and absf(pos.z) < 75.0:   # G17 BHALU / SAANP MOTORS halls + apron
			continue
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
			cs.shape = hill.create_trimesh_shape()
			sb.add_child(cs)
			sb.position = mi.position
			add_child(sb)
	_lighthouse(Vector3(SAND - 25.0, 0, -SAND + 25.0))
	_isle2()
	_pine_hills()
	_sand_fort()
	_harbour()
	for l in LINKS:
		_road(l[0], l[1])
	_nagar()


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


## On land (not in the ocean round the continent or in SHERU SAGAR)?
var ripples   # ripples.gd: waves pushed by swimmers and boats
var _sea_mat: ShaderMaterial


## Open water at p (whatever stands on it: pier, boat)?
static func over_water(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	return not WORLD.has_point(q) and SeaScript.shore(p) >= 0.0 or LAKE.has_point(q)


## Height of the drawn sea at x/z: the shader's waves at the corners of the mesh cell, flat across its triangle.
func water_y(x: float, z: float) -> float:
	var o := SeaScript.SEA.get_center() - SHEET / 2.0
	var c := SHEET / CELLS
	var i := floorf((x - o.x) / c.x)
	var j := floorf((z - o.y) / c.y)
	var u := (x - o.x) / c.x - i
	var v := (z - o.y) / c.y - j
	var h := func(a: float, b: float) -> float:
		var wx := o.x + a * c.x
		var wz := o.y + b * c.y
		var dx := absf(wx - LAKE.get_center().x) - LAKE.size.x / 2.0
		var dz := absf(wz - LAKE.get_center().y) - LAKE.size.y / 2.0
		var d := -maxf(dx, dz) if maxf(dx, dz) < 0.0 else maxf(absf(wx - WORLD.get_center().x) - WORLD.size.x / 2.0, absf(wz - WORLD.get_center().y) - WORLD.size.y / 2.0)
		if wz > 2700.0:
			for isl in SeaScript.ISLES:
				d = minf(d, Vector2(wx - isl[0].x, wz - isl[0].z).length() - isl[1])
		return (sin(wx * 0.08 + _t * 1.3) * 0.25 + sin(wz * 0.11 - _t * 1.7) * 0.2) * (0.3 + clampf(d / 120.0, 0.0, 1.0))
	var p10: float = h.call(i + 1, j)
	var p01: float = h.call(i, j + 1)
	if u + v < 1.0:
		var p00: float = h.call(i, j)
		return WATER_Y + p00 + (p10 - p00) * u + (p01 - p00) * v
	var p11: float = h.call(i + 1, j + 1)
	return WATER_Y + p11 + (p01 - p11) * (1.0 - u) + (p10 - p11) * (1.0 - v)


func on_land(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	return WORLD.grow(4.0).has_point(q) and not LAKE.grow(-4.0).has_point(q) or SeaScript.shore(p) < 4.0


## Name of the region (ISLANDS entry) that holds p, "" in the countryside between them.
func region_at(p: Vector3) -> String:
	for isl in ISLANDS:
		var c: Vector3 = isl[0]
		if absf(p.x - c.x) <= isl[1] and absf(p.z - c.z) <= isl[1]:
			return isl[2]
	return ""


## Countryside between the regions: WORLD minus every region and the lake, as non-overlapping rectangles
## (each its own collider + grass top at the same height as the region tops: nothing coplanar overlaps = no flicker).
func _continent() -> void:
	var rects: Array = [WORLD]
	var holes: Array = [LAKE]
	for isl in ISLANDS:
		var c: Vector3 = isl[0]
		holes.append(Rect2(c.x - isl[1], c.z - isl[1], isl[1] * 2, isl[1] * 2))
	for hole: Rect2 in holes:
		var out: Array = []
		for r: Rect2 in rects:
			out.append_array(_cut(r, hole))
		rects = out
	var grass := Beast.tex_mat("grass", 6.0, Color(0.68, 0.86, 0.55), 0.95)
	var trees := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for r: Rect2 in rects:
		var mid := r.get_center()
		if not fr.terrain.ok:   # W2: the terrain is the countryside ground (look + collision)
			_solid(Vector3(mid.x, -0.5, mid.y), Vector3(r.size.x, 1.0, r.size.y), Color.WHITE).visible = false
			_vis(Vector3(mid.x, 0.02, mid.y), Vector3(r.size.x, 0.04, r.size.y), Color.WHITE).material_override = grass
		for i in int(r.get_area() / 9000.0):   # scattered trees, kept off the link roads
			var tp := Vector3(rng.randf_range(r.position.x + 8, r.end.x - 8), 0, rng.randf_range(r.position.y + 8, r.end.y - 8))
			if _near_link(tp, 14.0) or STOPS.any(func(st): return Vector2(tp.x - st[1].x, tp.z - st[1].z).length() < 75.0):
				continue
			tp.y = fr.terrain.lift(tp.x, tp.z)
			trees.append(_xf(tp, rng.randf() * TAU, rng.randf_range(2.4, 3.6)))
	if not fr.terrain.ok:   # W2: baked forests (flora.bin) replace the old scatter
		_mm_glb("res://assets/world/props/tree_lo.glb", trees, 240.0)
	# lake banks: 30 m slopes from the shore down to the lake floor on all four sides
	var sand := Beast.tex_mat("sand", 4.0, Color(1.0, 0.86, 0.62), 0.95)
	var ang := atan2(3.0, 30.0)
	var lc := LAKE.get_center()
	_solid(Vector3(lc.x, -2.0, LAKE.position.y + 15.0), Vector3(LAKE.size.x, 1.0, 30.2), Color.WHITE, sand, Vector3(ang, 0, 0))
	_solid(Vector3(lc.x, -2.0, LAKE.end.y - 15.0), Vector3(LAKE.size.x, 1.0, 30.2), Color.WHITE, sand, Vector3(-ang, 0, 0))
	_solid(Vector3(LAKE.position.x + 15.0, -2.0, lc.y), Vector3(30.2, 1.0, LAKE.size.y), Color.WHITE, sand, Vector3(0, 0, -ang))
	_solid(Vector3(LAKE.end.x - 15.0, -2.0, lc.y), Vector3(30.2, 1.0, LAKE.size.y), Color.WHITE, sand, Vector3(0, 0, ang))
	_label("SHERU SAGAR", Vector3(lc.x + 200, 10, lc.y), 360, Color(0.85, 0.95, 1), 0.0)
	# continent coast: slopes into the ocean on all four sides
	var wc := WORLD.get_center()
	_solid(Vector3(wc.x, -2.0, WORLD.position.y - 15.0), Vector3(WORLD.size.x + 60, 1.0, 30.2), Color.WHITE, sand, Vector3(-ang, 0, 0))
	_solid(Vector3(wc.x, -2.0, WORLD.end.y + 15.0), Vector3(WORLD.size.x + 60, 1.0, 30.2), Color.WHITE, sand, Vector3(ang, 0, 0))
	_solid(Vector3(WORLD.position.x - 15.0, -2.0, wc.y), Vector3(30.2, 1.0, WORLD.size.y), Color.WHITE, sand, Vector3(0, 0, ang))
	_solid(Vector3(WORLD.end.x + 15.0, -2.0, wc.y), Vector3(30.2, 1.0, WORLD.size.y), Color.WHITE, sand, Vector3(0, 0, -ang))


## r minus hole: up to 4 rectangles (top, bottom, left, right strips).
static func _cut(r: Rect2, hole: Rect2) -> Array:
	var i := r.intersection(hole)
	if not i.has_area():
		return [r]
	var out := []
	for piece in [Rect2(r.position.x, r.position.y, r.size.x, i.position.y - r.position.y),
			Rect2(r.position.x, i.end.y, r.size.x, r.end.y - i.end.y),
			Rect2(r.position.x, i.position.y, i.position.x - r.position.x, i.size.y),
			Rect2(i.end.x, i.position.y, r.end.x - i.end.x, i.size.y)]:
		if piece.size.x > 0.5 and piece.size.y > 0.5:
			out.append(piece)
	return out


func _near_link(p: Vector3, d: float) -> bool:
	for l in LINKS:
		var a: Vector3 = l[0]
		var e: Vector3 = l[1]
		if p.x >= minf(a.x, e.x) - d and p.x <= maxf(a.x, e.x) + d and p.z >= minf(a.z, e.z) - d and p.z <= maxf(a.z, e.z) + d:
			return true
	return false


## Island terrain: collider + grass top + sand ring + slopes into the sea on all four sides.
func _island_base(c: Vector3, h: float, top: Material, _sand_w := 70.0) -> void:
	_solid(c + Vector3(0, -0.5, 0), Vector3(h * 2, 1.0, h * 2), Color.WHITE).visible = false
	_vis(c + Vector3(0, 0.02, 0), Vector3(h * 2, 0.04, h * 2), Color.WHITE).material_override = top


var map_roads := []   # [from, to, width] of every region road, for the map (hud.gd)


## Square loop road (half size r) with centre dashes.
func _loop_road(c: Vector3, r: float) -> void:
	for s in [-1.0, 1.0]:
		map_roads.append([c + Vector3(-r, 0, s * r), c + Vector3(r, 0, s * r), 12.0])
		map_roads.append([c + Vector3(s * r, 0, -r), c + Vector3(s * r, 0, r), 12.0])
	var asphalt := Beast.tex_mat("asphalt", 6.0, Color(0.62, 0.62, 0.66))
	var dashes := []
	for sgn in [-1.0, 1.0]:
		_vis(c + Vector3(0, ROAD_X_Y, sgn * r), Vector3(r * 2 + 12, 0.04, 12), Color.WHITE).material_override = asphalt
		_vis(c + Vector3(sgn * r, ROAD_Z_Y, 0), Vector3(12, 0.04, r * 2 - 12), Color.WHITE).material_override = asphalt
		var t := -r + 4.0
		while t < r - 4.0:
			dashes.append(_xf(c + Vector3(t, MARK_Y, sgn * r), PI / 2))
			dashes.append(_xf(c + Vector3(sgn * r, MARK_Y, t)))
			t += 8.0
	_mm_mesh(Beast.box(Vector3(0.25, 0.02, 3.0)), Beast.mat(Color(0.95, 0.9, 0.7), 0.6), dashes, 180.0)


## Straight road strip between two points on the same x or z line.
func _road(a: Vector3, b: Vector3, w := 12.0) -> void:
	map_roads.append([a, b, w])
	var asphalt := Beast.tex_mat("asphalt", 6.0, Color(0.62, 0.62, 0.66))
	var mid := (a + b) / 2.0
	var along_x := absf(a.z - b.z) < 0.1
	var len := a.distance_to(b)
	_vis(Vector3(mid.x, ROAD_X_Y if along_x else ROAD_Z_Y, mid.z), Vector3(len, 0.04, w) if along_x else Vector3(w, 0.04, len), Color.WHITE).material_override = asphalt


## A hill with shoulders, gullies and a craggy top.
func _hill(r: float, h: float, n: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = n * 7 + 3
	noise.frequency = 0.022
	noise.fractal_octaves = 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const A := 48
	const R := 14
	for j in R + 1:
		for i in A + 1:
			var t := float(j) / R
			var a := float(i % A) / A * TAU
			var p := Vector2(cos(a), sin(a)) * r * t
			var g := noise.get_noise_2dv(p)
			var y := h * pow(0.5 + 0.5 * cos(t * PI), 1.25) * (1.0 + 0.45 * g) + h * 0.10 * absf(noise.get_noise_2dv(p * 3.1)) * (1.0 - t)
			st.add_vertex(Vector3(p.x, y - 0.25 * smoothstep(0.93, 1.0, t), p.y))
	for j in R:
		for i in A:
			var k := j * (A + 1) + i
			for q in [k, k + A + 1, k + A + 2, k, k + A + 2, k + 1]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()


var _hillm: ShaderMaterial


func _hill_mat() -> ShaderMaterial:   # the countryside's grass and rock, on a mesh that has its own heights
	if _hillm == null:
		_hillm = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = (load("res://assets/world/terrain/terrain.gdshader") as Shader).code.replace("shader_type spatial;", "shader_type spatial;\n#define OWN_MESH")
		_hillm.shader = sh
		_hillm.set_shader_parameter("grass_tex", load("res://assets/world/tex/grass.jpg"))
		_hillm.set_shader_parameter("rock_tex", load("res://assets/world/tex/rock.jpg"))
		_hillm.set_shader_parameter("rock_relief", load("res://assets/world/tex/rock_n.png"))
	return _hillm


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
		rng.randf_range(6, 14)   # keeps the later random places as they were
		var hill := _hill(rng.randf_range(45, 80), rng.randf_range(20, 45), i)
		var mi := MeshInstance3D.new()
		mi.mesh = hill
		mi.material_override = _hill_mat()
		mi.position = hp
		mi.visibility_range_end = 900.0
		add_child(mi)
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = hill.create_trimesh_shape()
		sb.add_child(cs)
		sb.position = mi.position
		add_child(sb)
	# pine forest: clusters of real pines (flora.gd)
	for cl in 34:
		var cc := c + Vector3(rng.randf_range(-600, 600), 0, rng.randf_range(-600, 600))
		if absf(absf(cc.x - c.x) - 420.0) < 25.0 or absf(absf(cc.z - c.z) - 420.0) < 25.0 or cc.distance_to(lake) < 110.0 or absf(cc.x - 20.0) < 20.0:
			continue
		for t in 14:
			var tp := cc + Vector3(rng.randf_range(-28, 28), 0, rng.randf_range(-28, 28))
			var sc := rng.randf_range(0.8, 1.5)
			fr.flora.plant("pine", tp, rng.randf() * TAU, sc)
	# hill village along the loop road
	for k in 10:
		fr._building(c + Vector3(-300 + k * 60.0, 0, 420.0 - 30.0), Vector2(18, 18))
	_label("PINE HILLS", c + Vector3(20, 14, h - 90), 320, Color(0.85, 1, 0.8), 0.0)


# ---------------------------------------------------------------- SHER NAGAR (north-east): open countryside, simple roads
## 1.9 x 1.9 km of grass + farm fields with a plain road grid (outer loop + 3 x 3 cross roads), village houses at
## the crossings, trees, a few jumps. Cheap on the phone: flat boxes + MultiMeshes, houses fade at 200 m.
func _nagar() -> void:
	var c := NAGAR
	var h := NAGAR_H
	var grass := Beast.tex_mat("grass", 6.0, Color(0.72, 0.9, 0.6), 0.95)
	_island_base(c, h, grass, 40.0)
	var r := 850.0
	_loop_road(c, r)
	_road(Vector3(c.x - r, 0, c.z + r + 6), Vector3(c.x - r, 0, c.z + h))   # up from the bridge to the loop
	_road(Vector3(1250, 0, -157), Vector3(1250, 0, -255))                   # Tapu circuit → bridge
	var dashes := []
	for k in [-425.0, 0.0, 425.0]:
		_road(c + Vector3(-r, 0, k), c + Vector3(r, 0, k))
		_road(c + Vector3(k, 0, -r), c + Vector3(k, 0, 425.0 + 6.0))   # stop at the airport band
		var t := -r + 10.0
		while t < r - 10.0:
			if absf(absf(t) - 425.0) > 10.0 and absf(t) > 10.0:   # no dashes inside the crossings
				dashes.append(_xf(c + Vector3(t, MARK_Y, k), PI / 2))
				if t < 415.0:
					dashes.append(_xf(c + Vector3(k, MARK_Y, t)))
			t += 8.0
	_mm_mesh(Beast.box(Vector3(0.25, 0.02, 3.0)), Beast.mat(Color(0.95, 0.9, 0.7), 0.6), dashes, 180.0)
	# farm fields in the grid cells (wheat, mustard, sugarcane, ploughed soil)
	var crops := [Color(0.86, 0.74, 0.35), Color(0.95, 0.82, 0.15), Color(0.35, 0.6, 0.25), Color(0.5, 0.36, 0.22)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var cells := [-637.5, -212.5, 212.5, 637.5]
	for cx in cells:
		for cz in cells:
			if cz > 425.0:   # airport band
				continue
			for f in [-1.0, 1.0]:   # two fields per cell side by side (never overlapping), crops stand 0.3-0.9 m tall
				var fh := rng.randf_range(0.3, 0.9)
				_vis(c + Vector3(cx + f * 100.0, fh / 2.0, cz + rng.randf_range(-20, 20)), Vector3(rng.randf_range(120, 180), fh, rng.randf_range(80, 150)), crops[rng.randi() % 4], 0.95)
	# village houses at the crossings + along the loop
	for kx in [-425.0, 0.0, 425.0]:
		for kz in [-425.0, 0.0, 425.0]:
			for q in [Vector3(22, 0, 22), Vector3(-22, 0, -22)]:
				if kz + q.z < 425.0:
					fr._building(c + Vector3(kx, 0, kz) + q, Vector2(16, 16))
	var side := 1.0
	for k in [-425.0, 0.0, 425.0]:   # farmhouses along the cross roads, alternating sides
		var t := -780.0
		while t <= 780.0:
			if absf(absf(t) - 425.0) > 50.0 and absf(t) > 50.0:
				if k + side * 22.0 < 425.0:
					fr._building(c + Vector3(t, 0, k + side * 22.0), Vector2(14, 14))
				if t + 80.0 < 410.0:
					fr._building(c + Vector3(k - side * 22.0, 0, t + 80.0), Vector2(14, 14))
			side = -side
			t += 170.0
	# trees: rows along the roads + groves
	var trees := []
	for i in 260:
		var u := rng.randf_range(-r + 20, r - 20)
		if absf(absf(u) - 425.0) < 36.0 or absf(u) < 36.0:   # keep crossings + their houses clear
			continue
		var k2: float = [-r, -425.0, 0.0, 425.0, r][rng.randi() % 5] + (14.0 if rng.randf() < 0.5 else -14.0)
		var tp := Vector3(u, 0, k2) if i % 2 == 0 else Vector3(k2, 0, u)
		if AIR_BAND.grow(6.0).has_point(Vector2(tp.x, tp.z)):
			continue
		trees.append(_xf(c + tp, rng.randf() * TAU, rng.randf_range(2.5, 3.5)))
	_mm_glb("res://assets/world/props/tree_lo.glb", trees, 220.0)
	for rp in [[Vector3(-200, 0, -425), 0.0], [Vector3(300, 0, 0), 0.0], [Vector3(0, 0, -600), PI / 2]]:   # jumps on the straights
		fr._ramp(c + rp[0], rp[1])
	_label("SHER NAGAR", Vector3(1250, 9, -640), 320, Color(1, 0.85, 0.35), 0.0)
	_label("SHER NAGAR EXPRESSWAY", c + Vector3(0, 7, r - 8), 160, Color.WHITE, 0.0)
	_airport()


# ---------------------------------------------------------------- SHERU INTERNATIONAL AIRPORT (G11, in Sher Nagar)
## Runway (RUNWAY) + parallel taxiway + 3 connectors, apron, terminal / hangar / tower GLBs (tools/make_jet.py,
## materials swapped to the shared world grain), edge + threshold lights, numbers, windsock. SHER-1 parks at
## JET_PARK (spawned by freeroam). Layers: runway / taxiway / apron at ROAD_X_Y, connectors at ROAD_Z_Y,
## markings at MARK_Y, never overlapping on one plane.
func _airport() -> void:
	var c := NAGAR
	var asphalt := Beast.tex_mat("asphalt", 6.0, Color(0.45, 0.45, 0.48))
	var concrete := Beast.tex_mat("concrete", 6.0, Color(0.86, 0.85, 0.82), 0.9)
	var rw := RUNWAY
	var rz := rw.get_center().y
	var rx0 := rw.position.x
	var rx1 := rw.end.x
	_vis(Vector3(rw.get_center().x, ROAD_X_Y, rz), Vector3(rw.size.x, 0.04, rw.size.y), Color.WHITE).material_override = asphalt
	var tz := c.z + 640.0
	_vis(Vector3(rw.get_center().x, ROAD_X_Y, tz), Vector3(rw.size.x, 0.04, 22), Color.WHITE).material_override = asphalt
	for x in [rx0 + 20.0, c.x - 50.0, rx1 - 20.0]:   # connectors runway edge -> taxiway edge
		var z0 := rw.end.y
		var z1 := tz - 11.0
		_vis(Vector3(x, ROAD_Z_Y, (z0 + z1) / 2.0), Vector3(22, 0.04, z1 - z0), Color.WHITE).material_override = asphalt
	_vis(Vector3(c.x - 565.0, ROAD_X_Y, c.z + 720.5), Vector3(470, 0.04, 137), Color.WHITE).material_override = concrete   # apron
	_road(Vector3(c.x - 650.0, 0, c.z + 843.0), Vector3(c.x - 650.0, 0, c.z + 836.0), 20.0)   # terminal drop-off from the loop
	# markings: centre dashes, edge lines, piano keys, touchdown blocks, taxiway centre line
	var white := Beast.mat(Color(0.95, 0.95, 0.92), 0.6)
	var dash := []
	var x := rx0 + 80.0
	while x < rx1 - 80.0:
		dash.append(_xf(Vector3(x, MARK_Y, rz), PI / 2))
		x += 50.0
	_mm_mesh(Beast.box(Vector3(0.9, 0.02, 30.0)), white, dash, 400.0)
	for sz in [-1.0, 1.0]:
		_vis(Vector3(rw.get_center().x, MARK_Y, rz + sz * 21.0), Vector3(rw.size.x - 4.0, 0.02, 0.8), Color(0.95, 0.95, 0.92))
	var keys := []
	var tdz := []
	for end in [rx0 + 12.0, rx1 - 12.0]:
		for k in 8:
			var dz := -18.0 + k * 5.14
			if absf(dz) > 2.0:
				keys.append(_xf(Vector3(end, MARK_Y, rz + dz), PI / 2))
		for td in [1.0, -1.0]:
			tdz.append(_xf(Vector3(end + (300.0 if end < rw.get_center().x else -300.0), MARK_Y, rz + td * 9.0)))
	_mm_mesh(Beast.box(Vector3(1.8, 0.02, 20.0)), white, keys, 400.0)
	_mm_mesh(Beast.box(Vector3(40.0, 0.02, 6.0)), white, tdz, 400.0)   # touchdown zone blocks
	var yellow := Beast.mat(Color(1.0, 0.8, 0.15), 0.6)
	var tl := []
	x = rx0
	while x < rx1:
		tl.append(_xf(Vector3(x, MARK_Y, tz), PI / 2))
		x += 12.0
	_mm_mesh(Beast.box(Vector3(0.4, 0.02, 8.0)), yellow, tl, 300.0)
	for n in [["09", rx0 + 60.0, -PI / 2], ["27", rx1 - 60.0, PI / 2]]:   # flat runway numbers
		var l := Label3D.new()
		l.text = n[0]
		l.font_size = 2400
		l.outline_size = 0
		l.modulate = Color(0.95, 0.95, 0.92)
		l.rotation = Vector3(-PI / 2, n[2], 0)
		l.position = Vector3(n[1], MARK_Y + 0.03, rz)
		_parent.add_child(l)
	# lights: white edges every 60 m, green / red at the ends, blue along the taxiway (glow, no real lights)
	var edge := []
	x = rx0
	while x <= rx1:
		for sz in [-1.0, 1.0]:
			edge.append(_xf(Vector3(x, 0.25, rz + sz * 23.5)))
		x += 60.0
	_mm_mesh(Beast.box(Vector3(0.45, 0.3, 0.45)), _glow_mat(Color(1.0, 0.95, 0.8), 4.0), edge, 900.0)
	var ends := []
	var ends2 := []
	for k in 10:
		var dz := -20.0 + k * 4.44
		ends.append(_xf(Vector3(rx0 - 2.0, 0.25, rz + dz)))
		ends2.append(_xf(Vector3(rx1 + 2.0, 0.25, rz + dz)))
	_mm_mesh(Beast.box(Vector3(0.5, 0.3, 0.5)), _glow_mat(Color(0.2, 1.0, 0.35), 4.0), ends, 900.0)
	_mm_mesh(Beast.box(Vector3(0.5, 0.3, 0.5)), _glow_mat(Color(1.0, 0.2, 0.15), 4.0), ends2, 900.0)
	var blue := []
	x = rx0
	while x <= rx1:
		for sz in [-1.0, 1.0]:
			blue.append(_xf(Vector3(x, 0.2, tz + sz * 12.5)))
		x += 40.0
	_mm_mesh(Beast.box(Vector3(0.3, 0.25, 0.3)), _glow_mat(Color(0.25, 0.45, 1.0), 3.0), blue, 400.0)
	# PAPI glide-slope lights beside each touchdown zone, on the pilot's left (scripts/papi.gd)
	for pp in [[Vector3(rx0 + 300.0, 0, rz - 30.0), PI / 2], [Vector3(rx1 - 300.0, 0, rz + 30.0), -PI / 2]]:
		var papi := Node3D.new()
		papi.set_script(load("res://scripts/papi.gd"))
		papi.position = pp[0]
		papi.rotation.y = pp[1]   # lamps run outward from the runway edge
		_parent.add_child(papi)
	# buildings: terminal (faces the apron), hangar (open to the taxiway), control tower
	var tp := c + Vector3(-650, 0, 818)
	_air_glb("terminal", tp, PI)
	_air_block(tp + Vector3(0, 7.5, 0), Vector3(144, 15, 32))
	_label("SHERU INTERNATIONAL AIRPORT", tp + Vector3(0, 18.5, -22.5), 420, Color(1, 0.82, 0.3), PI)
	_label("SHERU INTERNATIONAL AIRPORT", tp + Vector3(0, 18.5, 22.5), 420, Color(1, 0.82, 0.3), 0.0)
	var hp := c + Vector3(-420, 0, 745)
	_air_glb("hangar", hp, PI)
	_air_block(hp + Vector3(0, 8, 19.6), Vector3(48, 16, 0.8))       # back wall
	for sx in [-1.0, 1.0]:
		_air_block(hp + Vector3(sx * 23.7, 8, 0), Vector3(0.8, 16, 40))
	_label("SHER-1 HANGAR", hp + Vector3(0, 18.0, -20.5), 260, Color(0.15, 0.12, 0.08), PI)
	var twp := c + Vector3(-300, 0, 770)
	_air_glb("tower", twp, PI)
	_air_block(twp + Vector3(0, 16, 0), Vector3(6.4, 32, 6.4))
	# apron life: baggage tug + 3 carts, fuel truck, airstair truck, follow-me car (all with colliders)
	var ap := c + Vector3(-560, 0, 700)
	_solid(ap + Vector3(0, 0.75, 0), Vector3(1.8, 1.1, 2.6), Color(0.95, 0.75, 0.1))             # tug body
	_vis(ap + Vector3(0, 1.75, 0.5), Vector3(1.6, 0.9, 1.0), Color(0.1, 0.12, 0.15), 0.1, 0.5)  # tug cab glass
	var bags := [Color(0.85, 0.2, 0.15), Color(0.2, 0.35, 0.8), Color(0.25, 0.6, 0.3), Color(0.9, 0.85, 0.75)]
	for k in 3:
		var cp := ap + Vector3(0, 0, 3.6 + k * 3.4)
		_solid(cp + Vector3(0, 0.5, 0), Vector3(1.7, 0.3, 2.8), Color(0.35, 0.36, 0.38))
		for b in 4:
			_vis(cp + Vector3(-0.45 + (b % 2) * 0.9, 0.95 + (b / 2) * 0.55, -0.6 + (b / 2) * 0.9), Vector3(0.75, 0.5, 0.65), bags[(k + b) % 4], 0.9)
	var ft := c + Vector3(-500, 0, 690)   # fuel truck "SHER FUEL"
	_solid(ft + Vector3(0, 1.4, -4.2), Vector3(2.5, 2.4, 2.2), Color(0.95, 0.95, 0.93))
	_vis(ft + Vector3(0, 1.9, -5.32), Vector3(2.2, 0.9, 0.05), Color(0.1, 0.12, 0.15), 0.1, 0.5)
	var tank := CylinderMesh.new()
	tank.top_radius = 1.2
	tank.bottom_radius = 1.2
	tank.height = 6.0
	tank.radial_segments = 14
	Beast.part(_parent, tank, Color(0.85, 0.86, 0.88), ft + Vector3(0, 1.9, 0.6), Vector3.ONE, Vector3(PI / 2, 0, 0), 0.35, 0.6)
	_air_block(ft + Vector3(0, 1.9, 0.6), Vector3(2.4, 2.4, 6.0))
	_vis(ft + Vector3(0, 1.9, 0.6), Vector3(2.45, 0.25, 6.0), Color(1, 0.75, 0.25), 0.3, 0.6)
	_label("SHER FUEL", ft + Vector3(1.3, 2.4, 0.6), 60, Color(1, 0.78, 0.28), PI / 2)
	var st := c + Vector3(-455, 0, 705)   # airstair truck
	_solid(st + Vector3(0, 1.1, -3.0), Vector3(2.2, 1.8, 2.2), Color(0.95, 0.95, 0.93))
	for k in 8:
		_vis(st + Vector3(0, 0.6 + k * 0.42, -1.2 + k * 0.5), Vector3(1.4, 0.12, 0.5), Color(0.7, 0.7, 0.72), 0.5, 0.6)
	for sx in [-0.75, 0.75]:
		_vis(st + Vector3(sx, 2.6, 0.6), Vector3(0.06, 1.0, 4.4), Color(1, 0.78, 0.28), 0.3, 0.6)
	_solid(c + Vector3(-610, 0.7, 760), Vector3(1.9, 1.1, 4.2), Color(1.0, 0.85, 0.1))   # FOLLOW ME car
	_vis(c + Vector3(-610, 1.5, 760), Vector3(1.6, 0.5, 2.0), Color(0.1, 0.1, 0.1))
	_label("FOLLOW ME", c + Vector3(-610, 2.3, 760), 50, Color(0.1, 0.1, 0.1), PI)
	# perimeter fence on the farm side (south edge of the airport band): posts + two wires
	var posts := []
	x = rx0 - 40.0
	while x <= rx1 + 40.0:
		posts.append(_xf(Vector3(x, 1.1, c.z + 440.0)))
		x += 6.0
	_mm_mesh(Beast.box(Vector3(0.12, 2.2, 0.12)), Beast.mat(Color(0.55, 0.56, 0.58), 0.5), posts, 500.0)
	for wy in [1.3, 2.0]:
		_vis(Vector3(rw.get_center().x, wy, c.z + 440.0), Vector3(rw.size.x + 80.0, 0.04, 0.04), Color(0.6, 0.62, 0.64))
	# windsock by the far threshold
	var wp := Vector3(rx1 - 40.0, 0, rw.position.y - 30.0)
	_vis(wp + Vector3(0, 3.5, 0), Vector3(0.15, 7.0, 0.15), Color(0.9, 0.9, 0.9))
	var sock := CylinderMesh.new()
	sock.top_radius = 0.25
	sock.bottom_radius = 0.6
	sock.height = 3.0
	sock.radial_segments = 8
	Beast.part(_parent, sock, Color(1.0, 0.45, 0.1), wp + Vector3(1.5, 6.6, 0), Vector3.ONE, Vector3(0, 0, -PI / 2 + 0.25), 0.8)


## Airport kit GLB with its air_* materials swapped for the shared world grain (props-session palette).
func _air_glb(name: String, pos: Vector3, yaw: float) -> void:
	var n: Node3D = load("res://assets/world/air/%s.glb" % name).instantiate()
	var grain := {"air_concrete": Beast.tex_mat("concrete", 4.0, Color(0.72, 0.70, 0.67), 0.85),
		"air_cream": Beast.tex_mat("plaster", 4.0, Color(0.98, 0.93, 0.82), 0.8),
		"air_tin": Beast.tex_mat("tin", 3.0, Color(0.75, 0.77, 0.8), 0.5)}
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m and grain.has(m.resource_name):
				mi.set_surface_override_material(i, grain[m.resource_name])
		mi.visibility_range_end = 1400.0
	n.position = pos
	n.rotation.y = yaw
	_parent.add_child(n)


## Collision-only box (the kit GLBs carry no colliders).
func _air_block(pos: Vector3, size: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	_parent.add_child(sb)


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
	var grass := Beast.tex_mat("grass", 4.0, Color(0.7, 0.9, 0.62), 0.95)
	var asphalt := Beast.tex_mat("asphalt", 6.0, Color(0.62, 0.62, 0.66))
	_island_base(c, h, grass)
	# TAPU CIRCUIT: a square racing loop with a checkered start
	var lr := 150.0
	for sgn in [-1.0, 1.0]:
		_vis(c + Vector3(0, ROAD_X_Y, sgn * lr), Vector3(lr * 2 + 14, 0.04, 14), Color.WHITE).material_override = asphalt
		_vis(c + Vector3(sgn * lr, ROAD_Z_Y, 0), Vector3(14, 0.04, lr * 2 - 14), Color.WHITE).material_override = asphalt
	for k in 7:
		for j in 2:
			_vis(c + Vector3(-lr + 1.0 + j * 1.0, MARK_Y, -6.0 + k * 2.0), Vector3(1.0, 0.02, 2.0), Color.WHITE if (k + j) % 2 == 0 else Color(0.05, 0.05, 0.05))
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
	# airstrip: LION ONE takes off from here (freeroam.gd puts the jet down)
	var ax := c.x + 200.0
	_vis(Vector3(ax, ROAD_Z_Y, 0), Vector3(AIRSTRIP.size.x, 0.04, AIRSTRIP.size.y), Color.WHITE).material_override = asphalt
	var marks := []
	for k in 23:
		marks.append(_xf(Vector3(ax, MARK_Y, -220 + k * 20.0)))
	_mm_mesh(Beast.box(Vector3(0.8, 0.02, 8.0)), Beast.mat(Color.WHITE, 0.6), marks)
	_label("SHERU AIRSTRIP", Vector3(ax - 24, 6, -190), 120, Color(1, 0.85, 0.35), PI)
	# palms + villas + a few umbrellas on its beaches
	var palms := []
	for k in 80:
		var u := randf_range(-h + 20, h - 20)
		var v := randf_range(h - 70, h - 10)
		var pos: Vector3 = c + [Vector3(u, 0, v), Vector3(u, 0, -v), Vector3(-v, 0, u), Vector3(v, 0, u)][k % 4]
		if absf(pos.z) < 14 and pos.x < c.x:
			continue   # keep the bridge road clear
		if absf(pos.x - ax) < 26.0:
			continue   # and both ends of the airstrip
		palms.append(_xf(pos, randf() * TAU, randf_range(2.2, 3.0)))
	_mm_glb("res://assets/world/props/palm_a.glb", palms, 170.0)
	for k in 8:
		fr._building(c + Vector3(-100 + (k % 4) * 60, 0, 190 if k < 4 else -195), Vector2(18, 18))


func CoastScriptRing() -> float:
	return RING + 6.0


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
	plane.size = SHEET
	plane.subdivide_width = int(CELLS.x) - 1
	plane.subdivide_depth = int(CELLS.y) - 1
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back, specular_schlick_ggx, fog_disabled;   // opaque: no overdraw (phone fill rate)
uniform vec4 deep : source_color = vec4(0.0, 0.18, 0.4, 0.98);
uniform vec4 shallow : source_color = vec4(0.0, 0.55, 0.68, 0.9);
uniform vec3 horizon : source_color = vec3(0.5, 0.7, 0.86);
uniform vec4 land;   // continent: centre xz, half size xz (coast.WORLD)
uniform vec4 lake;   // SHERU SAGAR (coast.LAKE)
uniform vec3 isles[5];   // sea.gd ISLES: x, z, radius
uniform sampler2D ripple : filter_linear, repeat_disable;   // ripples.gd: slope + foam round the player
uniform vec4 field = vec4(0.0);   // its corner x z, 1 / size, strength
varying vec3 wp;
uniform float t;     // coast._t: swimmers and boats ride the same waves (water_y)
varying float shore;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 dl = abs(w.xz - lake.xy) - lake.zw;
	float d = max(dl.x, dl.y) < 0.0 ? -max(dl.x, dl.y) : max(abs(w.x - land.x) - land.z, abs(w.z - land.y) - land.w);
	if (w.z > 2700.0) { for (int i = 0; i < 5; i++) { d = min(d, distance(w.xz, isles[i].xy) - isles[i].z); } }
	shore = clamp(d / 120.0, 0.0, 1.0);
	wp = w;
	float h = sin(w.x * 0.08 + t * 1.3) * 0.25 + sin(w.z * 0.11 - t * 1.7) * 0.2;
	VERTEX.y += h * (0.3 + shore);
	NORMAL = normalize(vec3(-cos(w.x * 0.08 + t * 1.3) * 0.02, 1.0, cos(w.z * 0.11 - t * 1.7) * 0.022));
}
void fragment() {
	vec4 c = mix(shallow, deep, shore);
	float near = 1.0 - smoothstep(25.0, 90.0, length(VERTEX));   // small waves close by
	vec2 s = vec2(0.0);
	float foam = 0.0;
	if (near > 0.0) {
		vec2 p = wp.xz;
		s += vec2(cos(p.x * 1.9 + p.y * 0.7 + t * 2.1), cos(p.y * 2.3 - p.x * 0.6 - t * 1.8)) * 0.035;
		s += vec2(cos(p.x * 4.7 - p.y * 3.1 - t * 3.3), cos(p.y * 5.3 + p.x * 2.6 + t * 2.9)) * 0.022;
		vec2 q = (p - field.xy) * field.z;
		if (field.w > 0.0 && q.x > 0.0 && q.y > 0.0 && q.x < 1.0 && q.y < 1.0) {
			vec3 r = texture(ripple, q).rgb;
			s += (r.rg - 0.50196) * 3.2 * field.w;
			foam = r.b * field.w;
			foam *= 0.65 + 0.35 * sin(p.x * 9.0 + sin(p.y * 7.0 + t) * 2.0) * sin(p.y * 8.0 - t);
		}
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(s.x, 0.0, s.y, 0.0)).xyz * near);
	}
	float far = smoothstep(120.0, 650.0, length(VERTEX));   // own soft haze (city fog is off for water)
	ALBEDO = mix(c.rgb, horizon, far);
	ALBEDO = mix(ALBEDO, vec3(0.92, 0.97, 1.0), clamp(foam, 0.0, 0.85));
	ROUGHNESS = mix(0.06, 0.6, foam);
	METALLIC = 0.25 * (1.0 - foam);
	SPECULAR = 0.8;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.02, 0.05, 0.08) * fres * (1.0 - far);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("land", Vector4(WORLD.get_center().x, WORLD.get_center().y, WORLD.size.x / 2, WORLD.size.y / 2))
	m.set_shader_parameter("lake", Vector4(LAKE.get_center().x, LAKE.get_center().y, LAKE.size.x / 2, LAKE.size.y / 2))
	m.set_shader_parameter("isles", PackedVector3Array(SeaScript.ISLES.map(func(i): return Vector3(i[0].x, i[0].z, i[1]))))
	_sea_mat = m
	ripples = load("res://scripts/ripples.gd").new()
	ripples.sea = m
	add_child(ripples)
	var sea := MeshInstance3D.new()
	sea.mesh = plane
	sea.material_override = m
	sea.position = Vector3(SeaScript.SEA.get_center().x, WATER_Y, SeaScript.SEA.get_center().y)   # under the land (opaque above it)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	_foam = StandardMaterial3D.new()   # surf line along Sheru Beach (lake's north shore)
	_foam.albedo_color = Color(1, 1, 1, 0.55)
	_foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var e := SAND + 3.5
	for f in [[Vector3(0, 0, e), 0.0]]:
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
	_vis(c + Vector3(0, 0.11, 0), Vector3(29, 0.06, 3.2), path)
	for s in [-1.0, 1.0]:   # gold edging
		_vis(c + Vector3(s * 1.7, 0.14, 0), Vector3(0.12, 0.06, 29), Color(1, 0.78, 0.25), 0.3, 0.5)
		_vis(c + Vector3(0, 0.15, s * 1.7), Vector3(29, 0.06, 0.12), Color(1, 0.78, 0.25), 0.3, 0.5)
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
		Beast.gait(ap, 0.13 * 10.5)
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
	if _sea_mat:
		_sea_mat.set_shader_parameter("t", _t)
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
		if n.global_position.distance_to(me) > 90.0 or wk.get("out", 0.0) > 0.0:   # react.gd has him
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
	if wp.y < WATER_Y - (0.6 if fr.driving else 9.0) and not on_land(wp):   # on foot he swims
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
