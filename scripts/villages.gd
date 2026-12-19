extends Node3D
## SHAPUA GAON (farming village, south-east, 1.9 km square) + BHALU GAON (forest village of the bears, far east,
## 2.7 km square = twice Shapua's area). Both are regions of the one continent (coast.ISLANDS / coast.WORLD).
## Built once by freeroam after coast: houses, roofs, fields, trees and animals are chunked MultiMeshes (cheap on the
## phone); every house has a box collider. Landmarks: chaupal + banyan, well, mandir, panchayat, school, haat, talab,
## akhada, water tower (Shapua); Bhalu Baba statue, mela with a turning big wheel, honey farm, Bhalu Taal, watchtower,
## sawmill (Bhalu).
## People: ~90 villagers. Only the ones near Sheru get a real model (MAX_ACTIVE, streamed in/out by distance), the
## rest are just numbers walking their lane. Every villager can be talked to (TALK button); the named ones sell food
## (heals), bless, give jobs (find / deliver / tour) or start an akhada dangal (story brawl). Rewards go to fr.money.

const C_SHAPUA := Vector3(2100, 0, 1500)   # = coast.SHAPUA
const H_SHAPUA := 950.0
const C_BHALU := Vector3(4450, 0, 0)       # = coast.BHALU
const H_BHALU := 1350.0
const CLUTTER_VIS := 110.0   # lane clutter / animals / stall goods (W-grownup)
const DOORS := [Color(0.16, 0.32, 0.52), Color(0.2, 0.42, 0.3), Color(0.45, 0.16, 0.12), Color(0.12, 0.45, 0.48), Color(0.3, 0.2, 0.12)]
const SARIS := [Color(0.75, 0.15, 0.25), Color(0.95, 0.65, 0.1), Color(0.15, 0.4, 0.65), Color(0.3, 0.6, 0.3), Color(0.6, 0.2, 0.55)]
const PRODUCE := [Color(0.75, 0.12, 0.08), Color(0.62, 0.3, 0.32), Color(0.9, 0.78, 0.2), Color(0.55, 0.08, 0.05),
	Color(0.62, 0.48, 0.3), Color(0.25, 0.45, 0.15), Color(0.95, 0.55, 0.1)]   # tomato, onion, banana, chilli, potato, greens, orange
const VENDOR_LINES := ["Taaza sabzi, Sheru bhai!", "Dus ka do, dus ka do!", "Best price for you, bhai.", "Aaj ki fasal, ekdum fresh!"]
const RANGOLI := [Color(0.85, 0.25, 0.2), Color(0.95, 0.6, 0.1), Color(0.7, 0.2, 0.55), Color(0.2, 0.55, 0.35)]
const VIS := 320.0         # houses / props fade out past this (+ cell slack in coast._mm_place)
const MAX_ACTIVE := 12      # villagers with a real model at once (15-30k tris each)
const SPAWN_R := 60.0
const DESPAWN_R := 95.0
const TALK_DIST := 4.5
const VillageVO := preload("res://scripts/village_vo.gd")

const SHAPUA_LINES := ["Ram Ram, Sheru bhai! Welcome to Shapua.", "The mustard is golden this year.",
	"Have you tried Gopal's jalebi? Best in the district!", "Sarpanch ji was asking about you.",
	"The haat is busy today, go and see.", "City people drive too fast on our kachchi roads!",
	"My buffalo gives twelve litres a day. No joke!", "Pandit ji says the monsoon will be good.",
	"Sheru bhai, one selfie please!", "Ballu pehelwan has never lost a dangal. Never!"]
const BHALU_LINES := ["Jai Bhalu Baba!", "Careful, the forest is deep out here.", "Bhalu Gaon honey is the sweetest in the world.",
	"The mela runs every day. Ride the big wheel!", "Bhalu Sardar respects only the strong.",
	"Thieves keep stealing our honey...", "Champa can show you the whole village.", "Bhola chopped a hundred logs today!",
	"You are the lion from the city? Hmm. Not bad.", "Don't swim in Bhalu Taal at night."]
const WALK_SHAPUA := ["jackal", "hyena", "leopard", "karan", "zara", "old_lion", "jackal", "karan"]
const WALK_BHALU := ["rhino", "karan", "hyena", "leopard", "zara", "rhino", "jackal", "old_lion"]

var fr
var coast
var npcs: Array = []        # see _npc()
var quest := {}             # active village job
var _rng := RandomNumberGenerator.new()
var _parts := {}            # "<mesh>|<colour>" -> {mesh, col, xf: []}
var _keep: Array = []       # [centre, radius]: no houses / fields / trees here
var _lanes: Array = []      # [a, b, half width]: village roads
var _houses: Array = []     # house centres (spacing check)
var demo_spots := {}        # first yard / cow / pole / two-storey house in Shapua, for freeroam --demo=shapua
var _places: Array = []     # [name, centre, radius] sub-area names
var _wheel: Node3D
var _gondolas: Array = []
var _scan := 0.0
var _active := 0
var _t := 0.0
var _unit := {}
var zoo: Animals   # real animated herds (scripts/animals.gd), streamed in round the camera


func build(freeroam) -> void:
	fr = freeroam
	coast = fr.coast
	_rng.seed = 2026
	zoo = Animals.new()
	add_child(zoo)
	var bx := BoxMesh.new()
	var pr := PrismMesh.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.5
	cy.bottom_radius = 0.5
	cy.height = 1.0
	cy.radial_segments = 10
	cy.rings = 1
	var cone := CylinderMesh.new()
	cone.top_radius = 0.08
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 8
	cone.rings = 1
	var rock := SphereMesh.new()
	rock.radius = 0.5
	rock.height = 1.0
	rock.radial_segments = 7
	rock.rings = 4
	_unit = {"box": bx, "prism": pr, "cyl": cy, "cone": cone, "cow": _cow_mesh(), "log": cy, "rock": rock}
	var t0 := Time.get_ticks_msec()
	_shapua()
	_bhalu()
	var t1 := Time.get_ticks_msec()
	_stops()
	_countryside()
	var t2 := Time.get_ticks_msec()
	# G8: one batch per (shape, near) with the colour per instance; one batch per colour cost ~400 draws at SHAPUA
	var plaster: StandardMaterial3D = Beast.tex_mat("plaster", 3.0, Color.WHITE, 0.9).duplicate()
	plaster.vertex_color_use_as_albedo = true
	var plain := Beast.mat(Color.WHITE, 0.85)
	plain.vertex_color_use_as_albedo = true
	var groups := {}
	for key in _parts:
		var p: Dictionary = _parts[key]
		var c: Color = p["col"]
		var grain: bool = p["mesh"] == _unit["box"] or p["mesh"] == _unit["prism"]   # walls/roofs/stalls get CC0 plaster grain
		var gk := "%d|%s" % [p["mesh"].get_instance_id(), p["near"]]
		if not groups.has(gk):
			groups[gk] = {"mesh": p["mesh"], "mat": plaster if grain else plain, "near": p["near"], "xf": [], "col": []}
		groups[gk]["xf"].append_array(p["xf"])
		var ic := Color(c.r * 1.4, c.g * 1.4, c.b * 1.4) if grain else c
		for i in (p["xf"] as Array).size():
			groups[gk]["col"].append(ic)
	for g: Dictionary in groups.values():
		coast._mm_mesh(g["mesh"], g["mat"], g["xf"], CLUTTER_VIS if g["near"] else VIS, g["col"])
	_parts.clear()
	print("[perf] villages %d ms (countryside %d ms, batches %d ms)" % [Time.get_ticks_msec() - t0, t2 - t1, Time.get_ticks_msec() - t2])


# ---------------------------------------------------------------- helpers
func _add(mesh_key: String, col: Color, centre: Vector3, yaw: float, size: Vector3, near := false) -> void:
	_addx(mesh_key, col, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), centre), near)


## near = small clutter: its own batch, drawn only within CLUTTER_VIS (phone budget).
func _addx(mesh_key: String, col: Color, xf: Transform3D, near := false) -> void:
	var key := "%s|%s|%s" % [mesh_key, col.to_html(), near]
	if not _parts.has(key):
		_parts[key] = {"mesh": _unit[mesh_key], "col": col, "xf": [], "near": near}
	_parts[key]["xf"].append(xf)


func _collider(pos: Vector3, size: Vector3, yaw := 0.0) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation.y = yaw
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)


func _cyl_solid(pos: Vector3, r: float, h: float, col: Color, segs := 16) -> void:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	Beast.part(coast, m, col, pos + Vector3(0, h / 2.0, 0)).visibility_range_end = VIS + 200.0
	var sb := StaticBody3D.new()
	sb.position = pos + Vector3(0, h / 2.0, 0)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)


func _sphere(pos: Vector3, r: float, col: Color, scl := Vector3.ONE) -> void:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 14
	m.rings = 7
	Beast.part(coast, m, col, pos, scl).visibility_range_end = VIS + 400.0


## Dirt (kachchi) road strip on an x or z line, same layering as coast._road.
func _dirt(a: Vector3, b: Vector3, w := 9.0) -> void:
	var mid := (a + b) / 2.0
	var along_x := absf(a.z - b.z) < 0.1
	var len := a.distance_to(b)
	var dirt := Beast.tex_mat("sand", 5.0, Color(0.72, 0.55, 0.38), 0.95)
	coast._vis(Vector3(mid.x, coast.ROAD_X_Y if along_x else coast.ROAD_Z_Y, mid.z), Vector3(len, 0.04, w) if along_x else Vector3(w, 0.04, len), Color.WHITE).material_override = dirt
	_lanes.append([a, b, w / 2.0])


func _clear(p: Vector3, r: float) -> bool:
	for k in _keep:
		if Vector2(p.x - k[0].x, p.z - k[0].z).length() < k[1] + r:
			return false
	for l in _lanes:
		var a: Vector3 = l[0]
		var e: Vector3 = l[1]
		var q := Vector3(clampf(p.x, minf(a.x, e.x), maxf(a.x, e.x)), 0, clampf(p.z, minf(a.z, e.z), maxf(a.z, e.z)))
		if Vector2(p.x - q.x, p.z - q.z).length() < float(l[2]) + r:
			return false
	return not coast._near_link(p, r + 6.0)


func _place(name: String, at: Vector3, r: float) -> void:
	_places.append([name, at, r])
	_keep.append([at, r])


func _cow_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in [[Vector3(0.7, 0.75, 1.7), Vector3(0, 1.05, 0)], [Vector3(0.4, 0.45, 0.6), Vector3(0, 1.3, -1.05)],
			[Vector3(0.35, 0.25, 0.35), Vector3(0, 1.5, -0.55)], [Vector3(0.06, 0.7, 0.06), Vector3(0, 0.95, 0.88)],
			[Vector3(0.06, 0.3, 0.06), Vector3(0.15, 1.62, -1.2)], [Vector3(0.06, 0.3, 0.06), Vector3(-0.15, 1.62, -1.2)],
			[Vector3(0.18, 0.75, 0.18), Vector3(0.22, 0.38, 0.6)], [Vector3(0.18, 0.75, 0.18), Vector3(-0.22, 0.38, 0.6)],
			[Vector3(0.18, 0.75, 0.18), Vector3(0.22, 0.38, -0.6)], [Vector3(0.18, 0.75, 0.18), Vector3(-0.22, 0.38, -0.6)]]:
		var b := BoxMesh.new()
		b.size = p[0]
		st.append_from(b, 0, Transform3D(Basis(), p[1]))
	return st.commit()


## One house: walls + roof (+ door, window, water tank / chimney) as MultiMesh parts, one box collider.
func _house(p: Vector3, yaw: float, style: String) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var w := _rng.randf_range(5.0, 7.0)
	var d := _rng.randf_range(4.0, 5.6)
	var hgt := 2.6
	var dark := Color(0.22, 0.14, 0.08)
	match style:
		"kaccha":   # mud walls (lipai) + thatch: low eaves, thick straw overhang, a mud courtyard wall on one side
			hgt = 2.3
			var wall: Color = [Color(0.62, 0.46, 0.32), Color(0.7, 0.55, 0.4), Color(0.55, 0.4, 0.28), Color(0.86, 0.8, 0.68)][_rng.randi() % 4]
			_add("box", wall, p + Vector3(0, hgt / 2, 0), yaw, Vector3(w, hgt, d))
			var thatch: Color = [Color(0.58, 0.47, 0.28), Color(0.5, 0.4, 0.24), Color(0.44, 0.38, 0.3)][_rng.randi() % 3]
			_add("prism", thatch, p + Vector3(0, hgt + 0.75, 0), yaw, Vector3(w + 1.4, 1.5, d + 1.4))
			_add("box", thatch.darkened(0.2), p + Vector3(0, hgt - 0.05, 0), yaw, Vector3(w + 1.45, 0.12, d + 1.45))   # ragged eave line
			if _rng.randf() < 0.5:
				_add("box", wall.darkened(0.08), p + rot * Vector3(w / 2 + 2.2, 0.7, 0), yaw, Vector3(4.0, 1.4, 0.35))
		"pucca":   # limewashed brick: flat roof, parapet, black Sintex tank; some two-storey, some with a stair box
			w += 1.0
			d += 1.0
			hgt = 3.2 if _rng.randf() < 0.7 else 6.2
			var wall2: Color = [Color(0.93, 0.9, 0.84), Color(0.62, 0.72, 0.82), Color(0.88, 0.74, 0.74), Color(0.9, 0.8, 0.52),
				Color(0.7, 0.8, 0.66), Color(0.82, 0.74, 0.62), Color(0.55, 0.72, 0.74)][_rng.randi() % 7]   # limewash, neel, gulabi, haldi, hara, sandstone, firozi
			_add("box", wall2, p + Vector3(0, hgt / 2, 0), yaw, Vector3(w, hgt, d))
			_add("box", Color(0.75, 0.74, 0.72), p + Vector3(0, hgt + 0.4, 0), yaw, Vector3(w + 0.2, 0.8, d + 0.2))   # parapet band
			_add("box", wall2.darkened(0.25), p + Vector3(0, hgt + 0.81, 0), yaw, Vector3(w - 0.4, 0.02, d - 0.4))   # roof slab seen over it
			_add("cyl", Color(0.1, 0.1, 0.1), p + rot * Vector3(w / 4, hgt + 1.5, d / 4), 0.0, Vector3(1.2, 1.4, 1.2))
			_add("box", wall2.darkened(0.12), p + Vector3(0, hgt * 0.5 + 0.9, 0) + rot * Vector3(0, 0, -d / 2 - 0.05), yaw, Vector3(w + 0.1, 0.18, 0.12))   # painted band
			if hgt > 5.0:
				if not demo_spots.has("house2") and p.distance_to(C_SHAPUA) < 220.0:
					demo_spots["house2"] = [p, yaw]
				_add("box", Color(0.45, 0.45, 0.47), p + rot * Vector3(0, 3.3, -d / 2 - 0.5), yaw, Vector3(w * 0.6, 0.12, 1.0))   # balcony slab
				_add("box", dark, p + rot * Vector3(-w / 4, 4.4, -d / 2 - 0.04), yaw, Vector3(0.9, 1.8, 0.08))
		"cabin":
			w += 1.0
			hgt = 3.0
			var logc: Color = [Color(0.45, 0.3, 0.18), Color(0.52, 0.36, 0.22), Color(0.4, 0.27, 0.16)][_rng.randi() % 3]
			_add("box", logc, p + Vector3(0, hgt / 2, 0), yaw, Vector3(w, hgt, d))
			_add("prism", [Color(0.5, 0.15, 0.1), Color(0.3, 0.25, 0.2), Color(0.25, 0.35, 0.2)][_rng.randi() % 3], p + Vector3(0, hgt + 1.2, 0), yaw, Vector3(w + 1.2, 2.4, d + 1.2))
			_add("box", Color(0.45, 0.45, 0.47), p + rot * Vector3(-w / 3, hgt + 1.6, d / 4), yaw, Vector3(0.7, 1.8, 0.7))
	var door: Color = dark if style == "cabin" else DOORS[_rng.randi() % DOORS.size()]
	if style != "cabin":   # damp/mud skirting along the base + a softer grime band above it
		var skirt := Color(0.42, 0.38, 0.33)
		_add("box", skirt, p + Vector3(0, 0.25, 0), yaw, Vector3(w + 0.06, 0.5, d + 0.06))
		_add("box", skirt.lerp(Color(0.6, 0.55, 0.48), 0.5), p + Vector3(0, 0.62, 0), yaw, Vector3(w + 0.04, 0.24, d + 0.04), true)
		var shade: float = [0.94, 0.97, 1.03][_rng.randi() % 3]   # the lane-facing wall weathers differently (3 steps: few batches)
		_add("box", Color(0.85, 0.8, 0.7) * shade if style == "kaccha" else Color(0.88, 0.86, 0.82) * shade, p + rot * Vector3(0, hgt / 2 + 0.45, -d / 2 - 0.015), yaw, Vector3(w - 0.3, hgt - 0.9, 0.02), true)
		if style == "pucca":   # roof slab that overhangs (eave) + chajja over the door
			_add("box", Color(0.66, 0.65, 0.62), p + Vector3(0, hgt + 0.03, 0), yaw, Vector3(w + 0.7, 0.14, d + 0.7))
			_add("box", Color(0.66, 0.65, 0.62), p + rot * Vector3(0, 2.3, -d / 2 - 0.35), yaw, Vector3(1.9, 0.09, 0.7), true)
	_add("box", door, p + rot * Vector3(0, 1.0, -d / 2 - 0.04), yaw, Vector3(1.1, 2.0, 0.08))
	for wx in ([w / 4 + 0.4] if style != "pucca" else [w / 4 + 0.4, -w / 4 - 0.4]):   # windows: frame, dark pane, grille, open shutters
		_add("box", dark, p + rot * Vector3(wx, 1.6, -d / 2 - 0.04), yaw, Vector3(0.8, 0.6, 0.08))
		if style != "cabin":
			_add("box", Color(0.92, 0.9, 0.84), p + rot * Vector3(wx, 1.6, -d / 2 - 0.03), yaw, Vector3(0.98, 0.78, 0.05), true)
			for gx in [-0.2, 0.0, 0.2]:
				_add("box", Color(0.2, 0.2, 0.22), p + rot * Vector3(wx + gx, 1.6, -d / 2 - 0.09), yaw, Vector3(0.03, 0.6, 0.03), true)
			for sx in [-0.62, 0.62]:
				_add("box", door, p + rot * Vector3(wx + sx, 1.6, -d / 2 - 0.07), yaw, Vector3(0.38, 0.66, 0.04), true)
	if style != "cabin":   # painted door frame + a rangoli square on the step
		_add("box", Color(0.92, 0.9, 0.84), p + rot * Vector3(0, 1.05, -d / 2 - 0.03), yaw, Vector3(1.4, 2.2, 0.06), true)
		if _rng.randf() < 0.6:
			_add("box", RANGOLI[_rng.randi() % RANGOLI.size()], p + rot * Vector3(0, 0.06, -d / 2 - 0.9), yaw + PI / 4, Vector3(0.9, 0.02, 0.9), true)
			_add("box", Color(0.95, 0.93, 0.88), p + rot * Vector3(0, 0.055, -d / 2 - 0.9), yaw + PI / 4, Vector3(1.15, 0.02, 1.15), true)
	_collider(p + Vector3(0, hgt / 2, 0), Vector3(w, hgt, d), yaw)
	_houses.append(p)


## Worn village ground: grass / dry earth / sand blended by world noise (assets/world/tex/ground_mix.gdshader).
func _ground_mat() -> ShaderMaterial:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = noise
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/world/tex/ground_mix.gdshader")
	m.set_shader_parameter("grass_tex", load("res://assets/world/tex/grass.jpg"))
	m.set_shader_parameter("sand_tex", load("res://assets/world/tex/sand.jpg"))
	m.set_shader_parameter("noise_tex", nt)
	return m


## Village core laid out in lanes (rows of houses facing each other across an earth lane, every 30 m) instead of
## a spiral scatter: reads as streets from the ground and from the air. Same house styles, up to n houses.
func _lane_tola(c: Vector3, half: float, n: int, styles: Array) -> void:
	var placed := 0
	var lane_z := 30.0
	while lane_z <= half and placed < n:
		for sg in [-1.0, 1.0]:
			var lz: float = c.z + sg * lane_z
			var x := -half
			while x <= half:
				for side in [-1.0, 1.0]:   # +1: house on the far side of the lane, door facing it
					var p := Vector3(c.x + x + _rng.randf_range(-1.0, 1.0), 0, lz + side * 8.5)
					if placed < n and _rng.randf() < 0.85 and _clear(p, 5.0):
						_house(p, 0.0 if side > 0 else PI, styles[_rng.randi() % styles.size()])
						_yard(p, 0.0 if side > 0 else PI)
						placed += 1
				if _clear(Vector3(c.x + x, 0, lz), 3.0):   # earth lane piece (batched; 1 cm over the ground, under roads)
					_add("box", Color(0.55, 0.44, 0.33), Vector3(c.x + x, 0.045, lz), 0.0, Vector3(12.2, 0.01, 6.0))
					_lane_life(Vector3(c.x + x, 0, lz), int(x / 12.0))
				x += 12.0
		lane_z += 30.0
	_keep.append([c, half + 10.0])


## Front-yard clutter for one house (door side = local -Z): all `near` batches, no colliders (walk-through bits).
func _yard(p: Vector3, yaw: float) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var front := func(x: float, z: float) -> Vector3: return p + rot * Vector3(x, 0, -3.4 - z)
	var r := _rng.randf()
	if r < 0.35 and not demo_spots.has("yard"):
		demo_spots["yard"] = [p, yaw]
	if r < 0.35:   # charpai: frame + 4 legs + woven top
		var q: Vector3 = front.call(-2.2, 0.6)
		_add("box", Color(0.75, 0.66, 0.5), q + Vector3(0, 0.45, 0), yaw + 0.2, Vector3(1.0, 0.06, 2.0), true)
		for lx in [-0.45, 0.45]:
			for lz in [-0.9, 0.9]:
				_add("box", Color(0.35, 0.24, 0.15), q + Basis(Vector3.UP, yaw + 0.2) * Vector3(lx, 0.22, lz), yaw, Vector3(0.07, 0.45, 0.07), true)
	elif r < 0.55:   # plastic chairs round a stool
		for k in 2:
			_add("box", [Color(0.85, 0.85, 0.82), Color(0.2, 0.45, 0.6)][k], front.call(-1.5 + k * 1.0, 0.8) + Vector3(0, 0.25, 0), yaw + k, Vector3(0.45, 0.5, 0.45), true)
	if _rng.randf() < 0.4:   # matkas by the door
		for k in 2:
			_add("rock", Color(0.6, 0.32, 0.18), front.call(1.0 + k * 0.45, -0.4) + Vector3(0, 0.25, 0), 0.0, Vector3(0.42, 0.5, 0.42), true)
	if _rng.randf() < 0.3:   # cycle leaning on the wall
		var q2: Vector3 = p + rot * Vector3(2.2, 0, -2.6 - 0.3)
		for s in [-0.55, 0.55]:
			_addx("cyl", Color(0.12, 0.12, 0.12), Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI / 2) * Basis(Vector3.RIGHT, 0.12) * Basis.from_scale(Vector3(0.7, 0.03, 0.7)), q2 + rot * Vector3(s, 0.36, 0)), true)
		_add("box", Color(0.15, 0.25, 0.4), q2 + Vector3(0, 0.6, 0), yaw, Vector3(1.0, 0.05, 0.05), true)
	if _rng.randf() < 0.25:   # clothesline with saris
		var a: Vector3 = front.call(-3.2, 2.0)
		var b: Vector3 = front.call(1.8, 2.0)
		for q3 in [a, b]:
			_add("box", Color(0.35, 0.28, 0.2), q3 + Vector3(0, 0.95, 0), 0.0, Vector3(0.06, 1.9, 0.06), true)
		_add("box", Color(0.2, 0.2, 0.2), (a + b) / 2 + Vector3(0, 1.85, 0), yaw, Vector3(5.0, 0.015, 0.015), true)
		for k in 3:
			_add("box", SARIS[_rng.randi() % SARIS.size()], a.lerp(b, 0.2 + k * 0.28) + Vector3(0, 1.35, 0), yaw, Vector3(1.1, 1.0, 0.02), true)
	if _rng.randf() < 0.15:   # gobar (cow-dung cake) wall: a brown stack patterned with rows of cakes
		var q4: Vector3 = p + rot * Vector3(-3.0, 0, 1.0)
		_add("box", Color(0.36, 0.28, 0.2), q4 + Vector3(0, 0.6, 0), yaw + PI / 2, Vector3(2.4, 1.2, 0.5), true)
		for k in 4:
			_add("cyl", Color(0.42, 0.33, 0.24), q4 + Vector3(0, 0.25 + k * 0.28, 0), yaw, Vector3(0.6, 0.05, 2.2), true)
	if _rng.randf() < 0.12:   # old tyre
		_add("cyl", Color(0.08, 0.08, 0.08), front.call(2.4, 1.0) + Vector3(0, 0.12, 0), 0.0, Vector3(0.7, 0.22, 0.7), true)


## Lane life every 12 m piece (i = index along the lane): electric poles + wire, hand pumps, a flag, animals.
func _lane_life(q: Vector3, i: int) -> void:
	if i % 3 == 0:   # pole at the lane edge + wire to the next pole (sags in the middle)
		var e := q + Vector3(0, 0, 3.6)
		if not demo_spots.has("pole"):
			demo_spots["pole"] = e
		_add("box", Color(0.55, 0.55, 0.53), e + Vector3(0, 3.5, 0), 0.0, Vector3(0.16, 7.0, 0.16), true)
		_add("box", Color(0.4, 0.4, 0.4), e + Vector3(0, 6.6, 0), 0.0, Vector3(0.08, 0.08, 1.0), true)
		for k in 3:   # wire to the next pole (36 m) in 3 pieces: down, level, up = a sag
			var dy: float = [-0.6, 0.0, 0.6][k]
			_addx("box", Color(0.08, 0.08, 0.08), Transform3D(Basis(Vector3.BACK, atan2(dy, 12.0)) * Basis.from_scale(Vector3(12.05, 0.025, 0.025)),
				e + Vector3(6.0 + k * 12.0, 6.55 - 0.6 + (0.3 if k != 1 else 0.0), 0)), true)
	var r := _rng.randf()
	if r < 0.06:   # hand pump on a little platform
		var hp := q + Vector3(_rng.randf_range(-4, 4), 0, -3.3)
		_add("box", Color(0.6, 0.58, 0.55), hp + Vector3(0, 0.08, 0), 0.0, Vector3(1.2, 0.16, 1.2), true)
		_add("cyl", Color(0.15, 0.25, 0.3), hp + Vector3(0, 0.6, 0), 0.0, Vector3(0.16, 1.0, 0.16), true)
		_add("box", Color(0.15, 0.25, 0.3), hp + Vector3(0.35, 1.05, 0), 0.0, Vector3(0.7, 0.05, 0.05), true)
	elif r < 0.1:   # temple flag on a bamboo pole
		var fp := q + Vector3(_rng.randf_range(-5, 5), 0, 3.4)
		_add("box", Color(0.6, 0.52, 0.36), fp + Vector3(0, 3.0, 0), 0.0, Vector3(0.06, 6.0, 0.06), true)
		_add("prism", Color(0.9, 0.45, 0.08), fp + Vector3(0.45, 5.6, 0), PI / 2, Vector3(0.6, 0.9, 0.02), true)
	elif r < 0.2:   # cow / buffalo lying in the lane (flattened cow)
		var buff := _rng.randf() < 0.5
		if not demo_spots.has("cow"):
			demo_spots["cow"] = q
		zoo.add_herd("buffalo" if buff else "cow", q, 1, 3.0, "lie")
	elif r < 0.26:   # goats
		zoo.add_herd("goat", q, 2, 4.0)
	elif r < 0.32:   # chickens
		zoo.add_herd("chicken", q, 4, 3.0)


## Sabzi thela (hand cart): plank bed on two spoked-wheel discs, handles, a heap of produce.
func _thela(at: Vector3, yaw: float, produce: Color) -> void:
	var rot := Basis(Vector3.UP, yaw)
	_add("box", Color(0.45, 0.33, 0.22), at + Vector3(0, 0.85, 0), yaw, Vector3(1.2, 0.1, 2.2))
	_add("rock", produce, at + Vector3(0, 1.0, 0), yaw, Vector3(1.0, 0.3, 1.9))
	for s in [-0.7, 0.7]:
		_addx("cyl", Color(0.25, 0.2, 0.15), Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI / 2) * Basis.from_scale(Vector3(0.9, 0.06, 0.9)), at + rot * Vector3(s, 0.45, 0.2)))
		_add("box", Color(0.4, 0.3, 0.2), at + rot * Vector3(s * 0.45, 0.8, -1.6), yaw, Vector3(0.06, 0.06, 1.2))
	_collider(at + Vector3(0, 0.6, 0), Vector3(1.4, 1.2, 2.4), yaw)


## A hamlet (tola): houses on a sunflower spiral round a little square, doors facing it.
func _tola(q: Vector3, r: float, n: int, styles: Array) -> void:
	for i in n:
		var a := i * 2.39996
		var p := q + Vector3(cos(a), 0, sin(a)) * r * sqrt((i + 3.0) / (n + 3.0))
		if not _clear(p, 5.0):
			continue
		var ok := true
		for hp in _houses:
			if Vector2(p.x - hp.x, p.z - hp.z).length() < 9.5:
				ok = false
				break
		if ok:
			_house(p, atan2(p.x - q.x, p.z - q.z), styles[_rng.randi() % styles.size()])
	_keep.append([q, r + 10.0])


## Village trees from the W2 kit (flora.plant: detailed near, 30-tri shape far) instead of the old cartoon tree / cone pines.
## Keeps the same _rng calls per tree, so the rest of the village layout does not shift.
const VILLAGE_TREES := ["neem", "mango", "peepal", "neem", "mango", "banyan"]

func _trees(c: Vector3, h: float, n: int, pine: bool) -> void:
	for i in n:
		var p := c + Vector3(_rng.randf_range(-h + 30, h - 30), 0, _rng.randf_range(-h + 30, h - 30))
		if not _clear(p, 3.0):
			continue
		var s := _rng.randf_range(0.8, 1.5)
		var yaw := _rng.randf() * TAU
		if pine:
			fr.flora.plant("pine", p, yaw, s * 0.9)
		else:
			var sp: String = VILLAGE_TREES[i % VILLAGE_TREES.size()]
			fr.flora.plant(sp, p, yaw, s * (0.6 if sp == "banyan" else 0.85))


func _pines(pts: Array) -> void:
	for p: Vector3 in pts:
		var sc := _rng.randf_range(0.8, 1.6)
		fr.flora.plant("pine", p, _rng.randf() * TAU, sc * 0.9)


## Fields (raised crop beds: never coplanar with the grass) in a grid over the free land, haystacks and cows.
## Farm fields: low brown soil bed + crop rows with soil gaps between them (not solid coloured slabs).
## Haystacks (rounded: cylinder + cap) only where `hay` (Shapua is the farming village).
func _fields(c: Vector3, h: float, chance: float, hay := true, greens_only := false) -> void:
	var step := 130.0
	var x := -h + 90.0
	while x < h - 90.0:
		var z := -h + 90.0
		while z < h - 90.0:
			var p := c + Vector3(x, 0, z) + Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(-8, 8))
			if _rng.randf() < chance and _clear(p, 62.0):
				_field(p, [2, 3, 4][_rng.randi() % 3] if greens_only else _rng.randi() % 5, hay, _rng.randf_range(90, 112), _rng.randf_range(80, 104))
			z += step
		x += step


func _field(p: Vector3, k: int, hay: bool, sx: float, sz: float) -> void:
	var soil := Color(0.42, 0.3, 0.2)
	# [row colour A, row colour B, row height]: wheat, mustard, young green, sugarcane, ploughed (no rows)
	var crops := [[Color(0.74, 0.62, 0.32), Color(0.68, 0.56, 0.28), 0.8], [Color(0.78, 0.7, 0.24), Color(0.4, 0.5, 0.2), 0.6],
		[Color(0.3, 0.48, 0.2), Color(0.34, 0.54, 0.22), 0.45], [Color(0.36, 0.54, 0.24), Color(0.3, 0.46, 0.2), 1.8], []]
	_add("box", soil, p + Vector3(0, 0.06, 0), 0.0, Vector3(sx, 0.12, sz))
	var cr: Array = crops[k]
	if not cr.is_empty():
		for r in int(sz / 3.0):   # 1.7 m crop row, 1.3 m soil furrow
			_add("box", cr[r % 2], p + Vector3(0, 0.12 + cr[2] / 2.0, -sz / 2.0 + 1.5 + r * 3.0), 0.0, Vector3(sx - 3.0, cr[2], 1.7))
	if hay and k != 4:
		for i in 2:
			_haystack(p + Vector3(sx / 2.0 + 4.0, 0, -6.0 + i * 9.0))


func _haystack(hp: Vector3) -> void:
	_add("cyl", Color(0.72, 0.56, 0.28), hp + Vector3(0, 1.0, 0), 0.0, Vector3(3.2, 2.0, 3.2))
	_add("cone", Color(0.66, 0.5, 0.24), hp + Vector3(0, 2.6, 0), 0.0, Vector3(3.5, 1.4, 3.5))


func _cows(c: Vector3, h: float, n: int) -> void:
	for i in n:
		var p := c + Vector3(_rng.randf_range(-h + 60, h - 60), 0, _rng.randf_range(-h + 60, h - 60))
		if _clear(p, 2.0):
			zoo.add_herd(["cow", "cow", "buffalo"][i % 3], p, 1, 8.0)


func _gate(at: Vector3, yaw: float, text: String, col: Color) -> void:
	var rot := Basis(Vector3.UP, yaw)
	for s in [-8.0, 8.0]:
		var pp: Vector3 = at + rot * Vector3(s, 4.5, 0)
		coast._vis(pp, Vector3(2, 9, 2), col)
		_collider(pp, Vector3(2, 9, 2), yaw)
	coast._vis(at + Vector3(0, 9.6, 0), Vector3(20, 1.6, 2.2) if absf(sin(yaw)) < 0.5 else Vector3(2.2, 1.6, 20), col.darkened(0.25))
	coast._label(text, at + Vector3(0, 9.6, 0) + rot * Vector3(0, 0, -1.2), 110, Color(1, 0.92, 0.6), yaw + PI)
	coast._label(text, at + Vector3(0, 9.6, 0) + rot * Vector3(0, 0, 1.2), 110, Color(1, 0.92, 0.6), yaw)


func _water(at: Vector3, r: float, rim: Color) -> void:
	var rm := CylinderMesh.new()
	rm.top_radius = r + 3.0
	rm.bottom_radius = r + 3.5
	rm.height = 0.3
	rm.radial_segments = 36
	rm.rings = 1
	Beast.part(coast, rm, rim, at + Vector3(0, 0.15, 0))
	var wm := CylinderMesh.new()
	wm.top_radius = r
	wm.bottom_radius = r
	wm.height = 0.1
	wm.radial_segments = 36
	wm.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.4, 0.45)
	mat.roughness = 0.05
	mat.metallic = 0.3
	wm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = wm
	mi.position = at + Vector3(0, 0.36, 0)
	coast.add_child(mi)


## Haat stall: plank counter, bamboo poles, a sun-faded tarp sloping to the front, sacks and produce crates.
func _stall(at: Vector3, yaw: float, col: Color) -> void:
	var rot := Basis(Vector3.UP, yaw)
	col = col.lerp(Color(0.62, 0.56, 0.46), 0.5)   # faded tarp, not a toy colour
	_add("box", Color(0.42, 0.3, 0.2), at + Vector3(0, 0.5, 0), yaw, Vector3(4, 1, 1.8))
	_add("box", Color(0.33, 0.23, 0.15), at + rot * Vector3(0, 1.02, 0), yaw, Vector3(4.1, 0.06, 1.9))   # counter top
	for sx in [-2.2, 2.2]:
		for sz in [-1.4, 1.4]:
			_add("cyl", Color(0.6, 0.52, 0.36), at + rot * Vector3(sx, 1.4 if sz < 0 else 1.2, sz), yaw, Vector3(0.1, 2.8 if sz < 0 else 2.4, 0.1))
	_addx("box", col, Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.14) * Basis.from_scale(Vector3(5, 0.05, 3.4)), at + Vector3(0, 2.62, 0)))
	var pick := _rng.randi() % PRODUCE.size()
	for k in 3:   # crates with produce heaped on top (tomato / onion / banana / chilli / potato / greens)
		var p := at + rot * Vector3(-1.2 + k * 1.2, 0, 0.1)
		_add("box", Color(0.5, 0.38, 0.25), p + Vector3(0, 1.17, 0), yaw, Vector3(0.9, 0.24, 0.7))
		_add("rock", PRODUCE[(pick + k) % PRODUCE.size()], p + Vector3(0, 1.36, 0), yaw, Vector3(0.82, 0.3, 0.6), true)
		for j in 3:   # loose pieces rolling off the heap
			_add("rock", PRODUCE[(pick + k) % PRODUCE.size()], p + rot * Vector3(-0.3 + j * 0.3, 1.5, 0.28), yaw, Vector3(0.16, 0.14, 0.16), true)
	_add("box", Color(0.3, 0.3, 0.3), at + rot * Vector3(1.7, 1.12, 0.55), yaw, Vector3(0.35, 0.14, 0.25), true)   # taraazu scale
	for s in [-0.2, 0.2]:
		_add("cyl", Color(0.7, 0.62, 0.4), at + rot * Vector3(1.7 + s, 1.22, 0.55), yaw, Vector3(0.28, 0.02, 0.28), true)
	for k in 2:   # wicker baskets on the ground in front, full
		var bp := at + rot * Vector3(-1.0 + k * 2.0, 0, 1.35)
		_add("cyl", Color(0.6, 0.48, 0.3), bp + Vector3(0, 0.2, 0), yaw, Vector3(0.75, 0.4, 0.75), true)
		_add("rock", PRODUCE[(pick + 3 + k) % PRODUCE.size()], bp + Vector3(0, 0.42, 0), yaw, Vector3(0.65, 0.2, 0.65), true)
	for k in 2:   # grain sacks by the counter
		_add("cyl", Color(0.78, 0.7, 0.55), at + rot * Vector3(-2.7 + k * 5.4, 0.4, 0.6), yaw, Vector3(0.55, 0.8, 0.55))
	_collider(at + Vector3(0, 0.5, 0), Vector3(4, 1, 1.8), yaw)


func _logs(at: Vector3) -> void:   # pyramid of 6 logs lying along z
	for row in 3:
		for k in 3 - row:
			var pos := at + Vector3(-0.55 * (2 - row) + k * 1.1, 0.5 + row * 0.9, 0)
			_addx("log", Color(0.5, 0.33, 0.18), Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(1, 3.6, 1)), pos))
	_collider(at + Vector3(0, 1.4, 0), Vector3(3.4, 2.8, 3.6))


# ---------------------------------------------------------------- SHAPUA GAON
func _shapua() -> void:
	var c := C_SHAPUA
	var h := H_SHAPUA
	coast._island_base(c, h, _ground_mat())
	var r := 850.0
	coast._loop_road(c, r)
	_lanes.append([c + Vector3(-r, 0, -r), c + Vector3(r, 0, -r), 8.0])
	_lanes.append([c + Vector3(-r, 0, r), c + Vector3(r, 0, r), 8.0])
	_lanes.append([c + Vector3(-r, 0, -r), c + Vector3(-r, 0, r), 8.0])
	_lanes.append([c + Vector3(r, 0, -r), c + Vector3(r, 0, r), 8.0])
	_dirt(c + Vector3(-r + 6, 0, 0), c + Vector3(r - 6, 0, 0))
	_dirt(c + Vector3(0, 0, -r + 6), c + Vector3(0, 0, -4.5))
	_dirt(c + Vector3(0, 0, 4.5), c + Vector3(0, 0, r - 6))
	for k in [-425.0, 425.0]:   # side lanes to the outer tolas
		_dirt(c + Vector3(k, 0, -r + 6), c + Vector3(k, 0, -4.5), 7.0)
		_dirt(c + Vector3(k, 0, 4.5), c + Vector3(k, 0, r - 6), 7.0)
	# --- the village square
	var chaupal := c + Vector3(34, 0, 40)
	_place("SHAPUA CHAUPAL", chaupal, 18.0)
	_cyl_solid(chaupal, 8.0, 0.6, Color(0.7, 0.66, 0.6), 24)
	_cyl_solid(chaupal + Vector3(0, 0.6, 0), 1.7, 7.0, Color(0.42, 0.32, 0.22), 10)
	for k in 6:   # banyan crown + hanging roots
		var a := k * TAU / 6.0
		_sphere(chaupal + Vector3(cos(a) * 5.0, 9.0 + (k % 2) * 1.5, sin(a) * 5.0), 5.5, Color(0.2, 0.42, 0.18))
		_add("box", Color(0.4, 0.3, 0.2), chaupal + Vector3(cos(a) * 6.5, 4.0, sin(a) * 6.5), 0.0, Vector3(0.12, 6.0, 0.12))
	_sphere(chaupal + Vector3(0, 12.0, 0), 6.5, Color(0.22, 0.45, 0.2))
	var well := c + Vector3(-34, 0, 40)
	_place("SHAPUA KUAN", well, 6.0)
	_cyl_solid(well, 1.8, 0.9, Color(0.75, 0.72, 0.68))
	for s in [-1.5, 1.5]:
		_add("box", Color(0.35, 0.22, 0.12), well + Vector3(s, 1.5, 0), 0.0, Vector3(0.18, 3.0, 0.18))
	_add("box", Color(0.35, 0.22, 0.12), well + Vector3(0, 3.0, 0), 0.0, Vector3(3.4, 0.2, 0.2))
	_add("prism", Color(0.62, 0.5, 0.28), well + Vector3(0, 3.6, 0), PI / 2, Vector3(2.6, 1.0, 4.0))
	# mandir
	var mandir := c + Vector3(-46, 0, -46)
	_place("SHIV MANDIR", mandir, 14.0)
	coast._solid(mandir + Vector3(0, 0.6, 0), Vector3(16, 1.2, 16), Color(0.92, 0.9, 0.85))
	coast._solid(mandir + Vector3(0, 3.7, 0), Vector3(8, 5, 8), Color(0.98, 0.95, 0.88))
	# nagara shikhara: 6 stepped, slightly curving tiers of sandstone (not one orange cone), amalaka ring stone,
	# gold kalash, saffron flag
	var stone := Color(0.86, 0.72, 0.55)
	for k in 6:
		var t := float(k) / 6.0
		var tier := CylinderMesh.new()
		tier.bottom_radius = lerpf(4.4, 1.3, pow(t, 1.3))
		tier.top_radius = lerpf(4.4, 1.3, pow(t + 1.0 / 6.0, 1.3)) * 0.92
		tier.height = 1.45
		tier.radial_segments = 12
		tier.rings = 1
		Beast.part(coast, tier, stone.darkened(0.06 * (k % 2)), mandir + Vector3(0, 6.95 + k * 1.45, 0))
	var amalaka := CylinderMesh.new()
	amalaka.top_radius = 1.1
	amalaka.bottom_radius = 1.1
	amalaka.height = 0.5
	amalaka.radial_segments = 16
	Beast.part(coast, amalaka, stone.darkened(0.12), mandir + Vector3(0, 15.6, 0))
	_sphere(mandir + Vector3(0, 16.3, 0), 0.45, Color(1, 0.8, 0.25))
	coast._vis(mandir + Vector3(0, 18.2, 0), Vector3(0.1, 4.0, 0.1), Color(0.3, 0.2, 0.1))
	coast._vis(mandir + Vector3(0.8, 19.6, 0), Vector3(1.6, 1.0, 0.05), Color(1, 0.5, 0.1))
	coast._label("SHIV MANDIR", mandir + Vector3(0, 7.2, 4.1), 70, Color(1, 0.6, 0.15))
	# panchayat
	var pan := c + Vector3(58, 0, -50)
	_place("GRAM PANCHAYAT", pan, 14.0)
	coast._solid(pan + Vector3(0, 2.5, 0), Vector3(18, 5, 10), Color(0.95, 0.9, 0.78))
	coast._vis(pan + Vector3(0, 4.2, 0), Vector3(18.2, 0.6, 10.2), Color(0.2, 0.55, 0.25))
	coast._label("GRAM PANCHAYAT SHAPUA", pan + Vector3(0, 6.0, 5.2), 70, Color(0.15, 0.4, 0.2))
	for k in 3:   # tiranga
		coast._vis(pan + Vector3(-11, 8.4 - k * 0.6, 0), Vector3(2.4, 0.6, 0.05), [Color(1, 0.55, 0.15), Color.WHITE, Color(0.1, 0.55, 0.2)][k])
	coast._vis(pan + Vector3(-12.3, 4.5, 0), Vector3(0.12, 9.0, 0.12), Color(0.8, 0.8, 0.8))
	# school + playground
	var school := c + Vector3(-160, 0, -110)
	_place("SARKARI SCHOOL", school, 30.0)
	coast._solid(school + Vector3(0, 2.2, 0), Vector3(30, 4.4, 9), Color(0.96, 0.84, 0.45))
	coast._solid(school + Vector3(-11, 2.2, 10), Vector3(8, 4.4, 12), Color(0.96, 0.84, 0.45))
	coast._vis(school + Vector3(0, 4.6, 0), Vector3(30.4, 0.4, 9.4), Color(0.6, 0.25, 0.15))
	coast._label("SARKARI SCHOOL SHAPUA", school + Vector3(0, 5.6, -4.7), 80, Color(0.5, 0.15, 0.1), PI)
	for k in 3:   # swings
		var sp := school + Vector3(4 + k * 4.0, 0, 16)
		for s in [-1.2, 1.2]:
			_add("box", Color(0.3, 0.3, 0.32), sp + Vector3(s, 1.4, 0), 0.0, Vector3(0.1, 2.8, 0.1))
		_add("box", Color(0.3, 0.3, 0.32), sp + Vector3(0, 2.8, 0), 0.0, Vector3(2.6, 0.1, 0.1))
		_add("box", Color(0.9, 0.2, 0.15), sp + Vector3(0, 0.7, 0), 0.0, Vector3(0.8, 0.08, 0.4))
	# haat bazaar along the main road east of the square
	_places.append(["SHAPUA HAAT", c + Vector3(150, 0, 0), 85.0])
	var canopies := [Color(0.9, 0.15, 0.15), Color(0.98, 0.8, 0.1), Color(0.15, 0.35, 0.85), Color(0.2, 0.65, 0.25), Color(1, 0.5, 0.1), Color(0.95, 0.4, 0.7)]
	for i in 8:
		for sd in [-1.0, 1.0]:
			_stall(c + Vector3(80 + i * 20.0, 0, sd * 11.0), 0.0 if sd < 0 else PI, canopies[(i * 2 + int(sd > 0)) % 6])
			if i % 2 == int(sd > 0):   # idle vendor behind every other counter (chai/jalebi/lassi shops stand at their own spots)
				_npc("", WALK_SHAPUA[(i + 2) % WALK_SHAPUA.size()], c + Vector3(80 + i * 20.0 + 0.8, 0, sd * 13.0), "talk", c, {}, VENDOR_LINES)
	for i in 6:   # haat runs on east: more stalls past the first row
		for sd in [-1.0, 1.0]:
			_stall(c + Vector3(250 + i * 20.0, 0, sd * 11.0), 0.0 if sd < 0 else PI, canopies[(i * 2 + 1 + int(sd > 0)) % 6])
			_npc("", WALK_SHAPUA[(i + 5) % WALK_SHAPUA.size()], c + Vector3(250 + i * 20.0 - 0.8, 0, sd * 13.0), "talk", c, {}, VENDOR_LINES)
	var produce := [Color(0.72, 0.36, 0.12), Color(0.36, 0.5, 0.2), Color(0.75, 0.62, 0.22), Color(0.6, 0.12, 0.1)]
	for i in 13:   # thelas parked between the stalls, at the road edge
		var sd := -1.0 if i % 2 == 0 else 1.0
		_thela(c + Vector3(90 + i * 21.0, 0, sd * 6.6), PI / 2 + _rng.randf_range(-0.2, 0.2), produce[i % produce.size()])
	for i in 24:   # neem shade trees lining the haat road behind the stalls
		var sd := -1.0 if i % 2 == 0 else 1.0
		fr.flora.plant("neem" if i % 3 else "mango", c + Vector3(75 + (i / 2) * 26.0, 0, sd * 18.5), i * 1.7, 0.75 + (i % 4) * 0.08)
	_keep.append([c + Vector3(150, 0, 0), 90.0])
	_keep.append([c + Vector3(320, 0, 0), 80.0])
	coast._label("SHAPUA HAAT", c + Vector3(66, 5, 0), 110, Color(1, 0.85, 0.35), -PI / 2)
	# talab with ghat steps
	var talab := c + Vector3(-170, 0, 170)
	_place("SHAPUA TALAB", talab, 48.0)
	_water(talab, 42.0, Color(0.72, 0.68, 0.62))
	for k in 3:
		coast._vis(talab + Vector3(0, 0.25 + k * 0.12, -45.5 + k * 1.2), Vector3(22, 0.12, 1.2), Color(0.8, 0.76, 0.7))
	# akhada
	var akhada := c + Vector3(160, 0, 130)
	_place("AKHADA", akhada, 14.0)
	coast._vis(akhada + Vector3(0, 0.1, 0), Vector3(16, 0.2, 16), Color(0.72, 0.42, 0.22))
	for sx in [-8.0, 8.0]:
		for sz in [-8.0, 8.0]:
			_add("box", Color(0.95, 0.55, 0.15), akhada + Vector3(sx, 0.8, sz), 0.0, Vector3(0.3, 1.6, 0.3))
	coast._label("BALLU KA AKHADA", akhada + Vector3(0, 3.2, -8.2), 80, Color(1, 0.6, 0.2), PI)
	# water tower
	var tank := c + Vector3(120, 0, -170)
	_place("PAANI KI TANKI", tank, 8.0)
	for sx in [-2.5, 2.5]:
		for sz in [-2.5, 2.5]:
			coast._solid(tank + Vector3(sx, 7, sz), Vector3(0.6, 14, 0.6), Color(0.7, 0.7, 0.72))
	var tk := CylinderMesh.new()
	tk.top_radius = 4.2
	tk.bottom_radius = 4.2
	tk.height = 5.0
	tk.radial_segments = 16
	Beast.part(coast, tk, Color(0.6, 0.82, 0.95), tank + Vector3(0, 16.5, 0))
	coast._label("SHAPUA", tank + Vector3(0, 16.5, 4.3), 140, Color(0.1, 0.25, 0.5))
	# bullock carts
	for k in 3:
		var cp := c + Vector3(-60 + k * 14.0, 0, -18)
		_add("box", Color(0.5, 0.33, 0.18), cp + Vector3(0, 1.0, 0), 0.0, Vector3(2.0, 0.25, 3.2))
		for s in [-1.15, 1.15]:
			_addx("cyl", Color(0.35, 0.22, 0.12), Transform3D(Basis(Vector3.FORWARD, PI / 2) * Basis.from_scale(Vector3(1.6, 0.15, 1.6)), cp + Vector3(s, 0.8, 0)))
		_add("box", Color(0.4, 0.27, 0.15), cp + Vector3(0, 0.9, -2.6), 0.0, Vector3(0.15, 0.15, 2.2))
	_keep.append([c, 40.0])
	# entrance gates + jumps
	_gate(c + Vector3(0, 0, -r + 24), 0.0, "SHAPUA GAON MEIN SWAGAT HAI", Color(0.96, 0.6, 0.2))
	_gate(c + Vector3(-r + 24, 0, 0), PI / 2, "SHAPUA GAON", Color(0.96, 0.6, 0.2))
	fr._ramp(c + Vector3(-r, 0, 420), 0.0)
	fr._ramp(c + Vector3(500, 0, r), PI / 2)
	# hamlets: the big old village round the square + four tolas
	_lane_tola(c, 210.0, 420, ["kaccha", "kaccha", "pucca"])
	for q in [Vector3(-425, 0, -425), Vector3(425, 0, -425), Vector3(-425, 0, 425), Vector3(425, 0, 425)]:
		_tola(c + q, 120.0, 90, ["kaccha", "pucca"])
	_fields(c, h, 0.75)
	_cows(c, h, 60)
	_trees(c, h, 420, false)
	coast._label("SHAPUA GAON", c + Vector3(0, 30, -r - 30), 420, Color(1, 0.7, 0.25))
	# people
	var sq := c + Vector3(16, 0, 22)
	_npc("SARPANCH JI", "old_lion", chaupal + Vector3(0, 0, 9.5), "quest", c, [
		{"type": "find", "title": "KAALU KHO GAYI!", "obj": "Find Kaalu the buffalo", "item": "KAALU", "reward": 200000, "time": 150.0},
		{"type": "deliver", "title": "PANCHAYAT KI CHITTHI", "obj": "Take the letter to Masterji", "to": "MASTERJI", "reward": 100000, "time": 90.0}],
		["Sheru beta, Shapua needs a strong hand.", "Come back later, beta. Rest a little."])
	_npc("CHAIWALA RAMU", "jackal", c + Vector3(80, 0, -7.5), "shop", c, {"item": "CHAI", "price": 20, "heal": 0.35},
		["Garam chai! Adrak wali!", "One more cup, Sheru bhai?"])
	_npc("HALWAI GOPAL", "hyena", c + Vector3(140, 0, 7.5), "shop", c, {"item": "JALEBI", "price": 50, "heal": 0.6},
		["Fresh jalebi, hot from the kadhai!", "Sweet for the lion of the city!"])
	_npc("SETH JI", "karan", c + Vector3(200, 0, -7.5), "shop", c, {"item": "LASSI", "price": 30, "heal": 0.45},
		["Thandi lassi, full malai!", "Cash only, Sheru bhai. Hehe."])
	_npc("PEHELWAN BALLU", "rhino", akhada + Vector3(0, 0, -10), "fight", c,
		{"type": "fight", "title": "AKHADA DANGAL", "obj": "Beat Ballu's pehelwans", "count": 3, "kind": "jackal", "reward": 300000},
		["You want a dangal? Ha! Come on then!", "My boys are still sore. Come back tomorrow."])
	_npc("KISAN MOHAN", "karan", c + Vector3(-300, 0, -250), "quest", c, [
		{"type": "tour", "title": "FASAL KATAI", "obj": "Help at three fields", "pts": [c + Vector3(-560, 0, -300), c + Vector3(-600, 0, -620), c + Vector3(-260, 0, -640)], "reward": 250000, "time": 180.0}],
		["Harvest time, Sheru bhai. Too much work!", "Thank you! The fields are done."])
	_npc("PANDIT JI", "old_lion", mandir + Vector3(0, 0, 10), "bless", c, {},
		["Jeete raho, Sheru. Bhole Nath is with you."])
	_npc("MASTERJI", "leopard", school + Vector3(0, 0, -8), "talk", c, {},
		["Education is the real power, Sheru.", "Sheru! You were always good at maths. Ha!", "The school needs a new roof... maybe a rich lion can help?"])
	_npc("MUNNI", "zara", well + Vector3(3, 0, 3), "quest", c, [
		{"type": "deliver", "title": "BAPU KA TIFFIN", "obj": "Take the tiffin to Kisan Mohan", "to": "KISAN MOHAN", "reward": 150000, "time": 120.0}],
		["Namaste, Sheru bhaiya!", "Bapu was so happy with his tiffin!"])
	for i in 36:
		var lane := _walk_lane(c, 300.0, 425.0)
		_npc("", WALK_SHAPUA[i % WALK_SHAPUA.size()], lane[0], "walker", c, lane, SHAPUA_LINES)
	for i in 6:   # people chatting at the square
		_npc("", WALK_SHAPUA[(i + 3) % WALK_SHAPUA.size()], sq + Vector3(cos(i * 1.05) * 6.0, 0, sin(i * 1.05) * 6.0), "talk", c, {}, SHAPUA_LINES)


## A walking lane on a village road near c (ping-pong between a and b): the main x road, or the main / side z roads
## (side roads at +-side_k). Kept off the centre (statue / crossing) and on the footpath edge of the road.
func _walk_lane(c: Vector3, spread: float, side_k: float) -> Array:
	var along_x := _rng.randf() < 0.4
	var edge := 5.5 if _rng.randf() < 0.5 else -5.5
	var k: float = (0.0 if along_x else [0.0, -side_k, side_k][_rng.randi() % 3]) + edge
	var sg := 1.0 if _rng.randf() < 0.5 else -1.0
	var a := _rng.randf_range(20.0, spread)
	var b := clampf(a + _rng.randf_range(-120, 120), 20.0, spread)
	if along_x:
		return [c + Vector3(sg * a, 0, k), c + Vector3(sg * b, 0, k)]
	return [c + Vector3(k, 0, sg * a), c + Vector3(k, 0, sg * b)]


# ---------------------------------------------------------------- BHALU GAON
func _bhalu() -> void:
	var c := C_BHALU
	var h := H_BHALU
	coast._island_base(c, h, Beast.tex_mat("grass", 6.0, Color(0.5, 0.68, 0.42), 0.95))
	var r := 1250.0
	coast._loop_road(c, r)
	_lanes.append([c + Vector3(-r, 0, -r), c + Vector3(r, 0, -r), 8.0])
	_lanes.append([c + Vector3(-r, 0, r), c + Vector3(r, 0, r), 8.0])
	_lanes.append([c + Vector3(-r, 0, -r), c + Vector3(-r, 0, r), 8.0])
	_lanes.append([c + Vector3(r, 0, -r), c + Vector3(r, 0, r), 8.0])
	_dirt(c + Vector3(-r + 6, 0, 0), c + Vector3(-12, 0, 0))
	_dirt(c + Vector3(12, 0, 0), c + Vector3(r - 6, 0, 0))
	_dirt(c + Vector3(0, 0, -r + 6), c + Vector3(0, 0, -16.5))
	_dirt(c + Vector3(0, 0, 16.5), c + Vector3(0, 0, r - 6))
	for k in [-620.0, 620.0]:
		_dirt(c + Vector3(k, 0, -r + 6), c + Vector3(k, 0, -4.5), 7.0)
		_dirt(c + Vector3(k, 0, 4.5), c + Vector3(k, 0, r - 6), 7.0)
	# BHALU BABA: giant sitting bear on a plinth, looking at the west gate
	_place("BHALU BABA", c, 26.0)
	_cyl_solid(c, 9.0, 2.0, Color(0.6, 0.58, 0.55), 24)
	var fur := Color(0.36, 0.23, 0.13)
	var light := Color(0.62, 0.46, 0.3)
	_sphere(c + Vector3(0, 8.0, 0), 5.5, fur, Vector3(1, 1.15, 1))
	_sphere(c + Vector3(-2.6, 7.4, 0), 3.4, light, Vector3(0.7, 1.0, 1))
	_sphere(c + Vector3(0, 15.4, 0), 3.4, fur)
	_sphere(c + Vector3(-3.0, 14.9, 0), 1.5, light)
	_sphere(c + Vector3(-4.4, 15.2, 0), 0.5, Color(0.08, 0.06, 0.05))
	for s in [-1.0, 1.0]:
		_sphere(c + Vector3(0.6, 18.2, s * 2.2), 1.1, fur)
		_sphere(c + Vector3(-2.8, 16.2, s * 1.2), 0.35, Color(0.05, 0.04, 0.03))
		_sphere(c + Vector3(-2.0, 4.0, s * 3.6), 2.0, fur, Vector3(1.6, 1, 1))   # feet
		_sphere(c + Vector3(-1.6, 8.6, s * 5.0), 1.6, fur, Vector3(1, 2.2, 1))   # arms
	_collider(c + Vector3(0, 9, 0), Vector3(10, 14, 10))
	coast._label("JAI BHALU BABA", c + Vector3(-9.2, 2.6, 0), 120, Color(1, 0.85, 0.4), -PI / 2)
	# mela: big wheel, stalls, lights
	var mela := c + Vector3(230, 0, -230)
	_place("BHALU MELA", mela, 60.0)
	for s in [-2.5, 2.5]:
		coast._solid(mela + Vector3(0, 8.5, s), Vector3(1.0, 17, 1.0), Color(0.8, 0.8, 0.85))
	_wheel = Node3D.new()
	_wheel.position = mela + Vector3(0, 17, 0)
	coast.add_child(_wheel)
	for k in 4:
		Beast.part(_wheel, Beast.box(Vector3(0.3, 26, 0.3)), Color(0.9, 0.9, 0.95), Vector3.ZERO, Vector3.ONE, Vector3(0, 0, k * PI / 4))
	for k in 16:
		var a := k * TAU / 16.0
		Beast.part(_wheel, Beast.box(Vector3(5.2, 0.35, 0.35)), Color(1, 0.3, 0.3), Vector3(cos(a), sin(a), 0) * 13.0, Vector3.ONE, Vector3(0, 0, a + PI / 2))
	for k in 8:
		var a2 := k * TAU / 8.0
		var g := Node3D.new()
		g.position = Vector3(cos(a2), sin(a2), 0) * 13.0
		_wheel.add_child(g)
		Beast.part(g, Beast.box(Vector3(2.0, 1.8, 2.0)), [Color(1, 0.8, 0.1), Color(0.2, 0.6, 1), Color(0.3, 0.85, 0.3), Color(1, 0.4, 0.75)][k % 4], Vector3(0, -1.4, 0))
		_gondolas.append(g)
	var bulbs := []
	for k in 12:
		var a3 := k * TAU / 12.0
		var sp: Vector3 = mela + Vector3(cos(a3), 0, sin(a3)) * 34.0
		_stall(sp, -a3 - PI / 2, [Color(0.9, 0.15, 0.15), Color(0.98, 0.8, 0.1), Color(0.15, 0.35, 0.85), Color(1, 0.5, 0.1)][k % 4])
		for j in 6:
			var a4 := a3 + j * TAU / 72.0
			bulbs.append(coast._xf(mela + Vector3(cos(a4), 0, sin(a4)) * 30.0 + Vector3(0, 4.0, 0)))
	var bm := SphereMesh.new()
	bm.radius = 0.22
	bm.height = 0.44
	bm.radial_segments = 6
	bm.rings = 3
	coast._mm_mesh(bm, coast._glow_mat(Color(1, 0.85, 0.4), 3.0), bulbs, 300.0)
	coast._label("BHALU MELA", mela + Vector3(0, 33, 0), 220, Color(1, 0.5, 0.8))
	# honey farm
	var honey := c + Vector3(-260, 0, -200)
	_place("SHAHAD GHAR", honey, 40.0)
	for i in 8:
		for j in 5:
			var hp := honey + Vector3(-16 + i * 4.5, 0, 8 + j * 4.0)
			_add("box", Color(0.98, 0.95, 0.85) if (i + j) % 2 == 0 else Color(1, 0.8, 0.2), hp + Vector3(0, 0.55, 0), 0.0, Vector3(0.9, 1.1, 0.8))
			_add("box", Color(0.5, 0.33, 0.18), hp + Vector3(0, 1.15, 0), 0.0, Vector3(1.1, 0.12, 1.0))
	_house(honey + Vector3(0, 0, -14), 0.0, "cabin")
	var pot := CylinderMesh.new()
	pot.top_radius = 2.4
	pot.bottom_radius = 3.4
	pot.height = 5.0
	pot.radial_segments = 16
	Beast.part(coast, pot, Color(0.95, 0.62, 0.12), honey + Vector3(14, 2.5, -14), Vector3.ONE, Vector3.ZERO, 0.25, 0.3)
	coast._label("SHAHAD GHAR", honey + Vector3(14, 6.5, -14), 120, Color(1, 0.75, 0.2))
	# Bhalu Taal
	var taal := c + Vector3(-480, 0, 380)
	_place("BHALU TAAL", taal, 120.0)
	_water(taal, 110.0, Color(0.55, 0.5, 0.42))
	coast._label("BHALU TAAL", taal + Vector3(0, 8, 0), 220, Color(0.85, 0.95, 1))
	# watchtower
	var tower := c + Vector3(320, 0, 320)
	_place("MACHAAN", tower, 8.0)
	for sx in [-2.0, 2.0]:
		for sz in [-2.0, 2.0]:
			coast._solid(tower + Vector3(sx, 6, sz), Vector3(0.4, 12, 0.4), Color(0.4, 0.27, 0.15))
	coast._solid(tower + Vector3(0, 12.2, 0), Vector3(5.4, 0.4, 5.4), Color(0.5, 0.33, 0.18))
	_add("prism", Color(0.3, 0.25, 0.2), tower + Vector3(0, 14.6, 0), 0.0, Vector3(6, 2.4, 6))
	# akhada + sawmill + gate
	var akhada := c + Vector3(160, 0, 160)
	_place("JUMBO KA AKHADA", akhada, 14.0)
	coast._vis(akhada + Vector3(0, 0.1, 0), Vector3(16, 0.2, 16), Color(0.65, 0.4, 0.22))
	var saw := c + Vector3(-160, 0, 250)
	_place("LAKDI TAAL", saw, 24.0)
	_house(saw, PI / 2, "cabin")
	for k in 3:
		_logs(saw + Vector3(12, 0, -10 + k * 8.0))
	_gate(c + Vector3(-r + 24, 0, 0), PI / 2, "BHALU GAON", Color(0.45, 0.3, 0.18))
	_sphere(c + Vector3(-r + 24, 11.5, -8), 1.6, fur)
	_sphere(c + Vector3(-r + 24, 11.5, 8), 1.6, fur)
	fr._ramp(c + Vector3(-r, 0, 600), 0.0)
	fr._ramp(c + Vector3(700, 0, -r), PI / 2)
	fr._ramp(c + Vector3(r, 0, -300), 0.0)
	_keep.append([c, 60.0])
	# hills round the edge (solid), then hamlets of log cabins, forest, a few fields
	var grass := Beast.tex_mat("grass", 6.0, Color(0.45, 0.62, 0.38), 0.95)
	for k in 10:
		var a5 := (k + 0.5) * TAU / 10.0
		var hp2 := c + Vector3(cos(a5), 0, sin(a5)) * _rng.randf_range(950, 1080)
		if not _clear(hp2, 60.0):
			continue
		var hill := CylinderMesh.new()
		hill.top_radius = _rng.randf_range(6, 14)
		hill.bottom_radius = _rng.randf_range(50, 80)
		hill.height = _rng.randf_range(25, 55)
		hill.radial_segments = 10
		hill.rings = 2
		var mi := MeshInstance3D.new()
		mi.mesh = hill
		mi.material_override = grass
		mi.position = hp2 + Vector3(0, hill.height / 2.0, 0)
		mi.visibility_range_end = 1200.0
		coast.add_child(mi)
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = hill.create_convex_shape()
		sb.add_child(cs)
		sb.position = mi.position
		add_child(sb)
		_keep.append([hp2, hill.bottom_radius])
	_tola(c, 320.0, 340, ["cabin"])
	for q in [Vector3(-620, 0, -620), Vector3(620, 0, -620), Vector3(-620, 0, 620), Vector3(620, 0, 620), Vector3(900, 0, 0)]:
		_tola(c + q, 150.0, 90, ["cabin"])
	_fields(c, h, 0.18, false, true)   # forest village: green crops, no haystacks
	_cows(c, h, 30)
	var log_pts := [c + Vector3(-820, 0, -260), c + Vector3(-380, 0, -820), c + Vector3(260, 0, -900), c + Vector3(820, 0, 380)]
	for lp in log_pts:
		_logs(lp)
		_keep.append([lp, 6.0])
	_trees(c, h, 1700, true)
	var grove := []   # dense pine groves: a forest village should feel like a forest (one batch, not one per grove)
	for g in 34:
		var gc := c + Vector3(_rng.randf_range(-h + 120, h - 120), 0, _rng.randf_range(-h + 120, h - 120))
		if not _clear(gc, 30.0):
			continue
		for k in 55:
			var a := _rng.randf() * TAU
			var gp := gc + Vector3(cos(a), 0, sin(a)) * 75.0 * sqrt(_rng.randf())
			if _clear(gp, 3.0):
				grove.append(gp)
	_pines(grove)
	coast._label("BHALU GAON", c + Vector3(-r - 30, 34, 0), 460, Color(0.95, 0.75, 0.5), -PI / 2)
	# people
	_npc("BHALU SARDAR", "rhino", c + Vector3(-14, 0, 6), "quest", c, [
		{"type": "fight", "title": "SHAHAD CHOR!", "obj": "Beat the honey thieves", "count": 4, "kind": "hyena", "reward": 800000},
		{"type": "find", "title": "BACHCHA KHO GAYA!", "obj": "Find the lost cub", "item": "BACHCHA", "reward": 400000, "time": 180.0}],
		["Lion... you are strong. Bhalu Gaon needs you.", "Rest now, lion. The forest is quiet."])
	_npc("DAADI MAA", "old_lion", honey + Vector3(4, 0, -9), "shop", c, {"item": "SHAHAD", "price": 100, "heal": 1.0},
		["Pure forest honey, beta. One spoon, full power!", "Eat, eat! You look thin."])
	_npc("LAKADHARA BHOLA", "karan", saw + Vector3(8, 0, 6), "quest", c, [
		{"type": "tour", "title": "LAKDI JAMA KARO", "obj": "Check the four log piles", "pts": log_pts, "reward": 400000, "time": 300.0}],
		["Chop, chop, chop! All day long.", "The piles are counted. Shukriya, lion!"])
	_npc("MELA WALA", "hyena", mela + Vector3(-14, 0, 22), "shop", c, {"item": "BUDHIYA KE BAAL", "price": 40, "heal": 0.4},
		["Candy floss! Pink and fluffy!", "Ride the big wheel, Sheru bhai!"])
	_npc("GUIDE CHAMPA", "zara", c + Vector3(-r + 50, 0, 14), "quest", c, [
		{"type": "tour", "title": "BHALU GAON DARSHAN", "obj": "See Bhalu Baba, the taal, the machaan and the mela", "pts": [c + Vector3(-22, 0, 0), taal + Vector3(0, 0, -120), tower + Vector3(0, 0, -8), mela + Vector3(-40, 0, 0)], "reward": 300000, "time": 360.0}],
		["Welcome to Bhalu Gaon! Want a tour?", "Hope you liked our village!"])
	_npc("SHIKARI SHAMBHU", "leopard", tower + Vector3(4, 0, -6), "talk", c, {},
		["From the machaan you can see the whole forest.", "Wild boars came last night. Big ones.", "Bhalu Baba watches over us."])
	_npc("PEHELWAN JUMBO", "rhino", akhada + Vector3(0, 0, -10), "fight", c,
		{"type": "fight", "title": "JUMBO KA DANGAL", "obj": "Beat Jumbo's heavyweights", "count": 3, "kind": "rhino", "reward": 500000},
		["Nobody beats Jumbo's boys. Nobody!", "Ufff... come back tomorrow."])
	_npc("CHAIWALA KALLU", "jackal", mela + Vector3(14, 0, 22), "shop", c, {"item": "CHAI", "price": 20, "heal": 0.35},
		["Chai pe charcha, Sheru bhai?"])
	_npc("DAKIYA", "jackal", c + Vector3(60, 0, -40), "quest", c, [
		{"type": "deliver", "title": "DAK SEVA", "obj": "Take the letter to Shikari Shambhu", "to": "SHIKARI SHAMBHU", "reward": 150000, "time": 150.0}],
		["Letters, letters! Nobody writes any more.", "Delivered? You're a real dakiya now!"])
	for i in 44:
		var lane := _walk_lane(c, 380.0, 620.0)
		_npc("", WALK_BHALU[i % WALK_BHALU.size()], lane[0], "walker", c, lane, BHALU_LINES)
	for i in 6:
		_npc("", WALK_BHALU[(i + 2) % WALK_BHALU.size()], mela + Vector3(cos(i * 1.05) * 22.0, 0, sin(i * 1.05) * 22.0), "talk", c, {}, BHALU_LINES)


# ---------------------------------------------------------------- people
## name "" = an ordinary villager. role: walker | talk | shop | quest | fight | bless. data: lane [a, b] for walkers,
## a quest list for quest, a fight dict, a shop dict.
func _npc(name: String, kind: String, pos: Vector3, role: String, village: Vector3, data, lines: Array) -> void:
	npcs.append({"name": name, "kind": kind, "pos": pos, "role": role, "village": village, "data": data, "lines": lines,
		"t": _rng.randf() * 10.0, "yaw": _rng.randf() * TAU, "node": null, "ap": null, "label": null, "say_t": 0.0,
		"line": _rng.randi() % maxi(1, lines.size()), "q": 0, "cd": 0.0})


func _npc_pos(n: Dictionary) -> Vector3:
	if n["role"] != "walker":
		return n["pos"]
	var a: Vector3 = n["data"][0]
	var b: Vector3 = n["data"][1]
	var len := maxf(a.distance_to(b), 1.0)
	return a.lerp(b, pingpong(float(n["t"]) * 1.3 / len, 1.0))


func _play(ap: AnimationPlayer, names: Array) -> void:
	if ap == null:
		return
	for nm in names:
		if ap.has_animation(nm):
			if ap.current_animation != nm:
				ap.play(nm, 0.2)
			return


func _spawn(n: Dictionary) -> void:
	var m := Beast.glb(n["kind"])
	if m == null:
		return
	add_child(m)
	m.position = _npc_pos(n)
	m.rotation.y = n["yaw"]
	if n["kind"] == "rhino" and n["name"] != "":
		m.scale = Vector3.ONE * 1.15
	n["node"] = m
	n["ap"] = Beast.anim(m)
	_play(n["ap"], ["walk"] if n["role"] == "walker" else ["stand", "idle"])
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 40
	l.outline_size = 10
	l.width = 700.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position.y = 3.0
	l.modulate = Color(1, 0.9, 0.6)
	m.add_child(l)
	n["label"] = l
	_tag(n)
	_active += 1


func _tag(n: Dictionary) -> void:
	var l: Label3D = n["label"]
	if l == null or float(n["say_t"]) > 0.0:
		return
	var nm: String = n["name"]
	if nm == "":
		l.text = ""
		return
	var what: String = {"shop": n["data"].get("item", "") if n["data"] is Dictionary else "", "quest": "KAAM", "fight": "DANGAL", "bless": "AASHIRWAD", "feed": "KHANA", "pay": "KHARCHA", "talk": ""}.get(n["role"], "")
	l.text = nm + ("\n[%s]" % what if what != "" else "")


func _despawn(n: Dictionary) -> void:
	(n["node"] as Node3D).queue_free()
	n["node"] = null
	n["ap"] = null
	n["label"] = null
	_active -= 1


func _process(delta: float) -> void:
	if fr == null or fr.player == null:
		return
	_t += delta
	var me: Vector3 = fr.car.global_position if fr.driving else fr.player.global_position
	if _wheel and me.distance_to(_wheel.global_position) < 500.0:
		_wheel.rotation.z = _t * 0.18
		for g: Node3D in _gondolas:
			g.rotation.z = -_wheel.rotation.z
	_scan -= delta
	var in_village := absf(me.x - C_SHAPUA.x) < H_SHAPUA + 120.0 and absf(me.z - C_SHAPUA.z) < H_SHAPUA + 120.0 \
		or absf(me.x - C_BHALU.x) < H_BHALU + 120.0 and absf(me.z - C_BHALU.z) < H_BHALU + 120.0 \
		or absf(me.x) < 100.0 and me.z > -100.0 and me.z < 60.0 \
		or CoastScript.STOPS.any(func(st): return Vector2(me.x - st[1].x, me.z - st[1].z).length() < 150.0) \
		or _hamlets.any(func(h): return Vector2(me.x - h.x, me.z - h.z).length() < 220.0)   # Singh Niwas staff + roadside stops
	var spawned := false
	for n in npcs:
		if n["role"] == "walker" and float(n["say_t"]) <= 0.0:
			n["t"] = float(n["t"]) + delta
		if float(n["say_t"]) > 0.0:
			n["say_t"] = float(n["say_t"]) - delta
			if float(n["say_t"]) <= 0.0:
				_tag(n)
		n["cd"] = maxf(0.0, float(n["cd"]) - delta)
		var node = n["node"]
		if node == null:
			if in_village and not spawned and _scan <= 0.0 and _active < MAX_ACTIVE and _npc_pos(n).distance_to(me) < SPAWN_R:
				_spawn(n)
				spawned = true   # at most one model per frame (no hitch)
			continue
		var p := _npc_pos(n)
		var d: float = Vector2(p.x - me.x, p.z - me.z).length()
		if d > DESPAWN_R:
			_despawn(n)
			continue
		if n["role"] == "walker" and float(n["say_t"]) <= 0.0 and d > 3.5:
			var to: Vector3 = p - (node as Node3D).position
			if to.length() > 0.01:
				(node as Node3D).rotation.y = atan2(-to.x, -to.z)
			(node as Node3D).position = p
			_play(n["ap"], ["walk"])
		else:
			if d < 8.0:   # look at Sheru
				var tm: Vector3 = me - (node as Node3D).position
				(node as Node3D).rotation.y = lerp_angle((node as Node3D).rotation.y, atan2(-tm.x, -tm.z), minf(1.0, delta * 5.0))
			_play(n["ap"], ["talk", "stand", "idle"] if float(n["say_t"]) > 0.0 else ["stand", "idle"])
	if _scan <= 0.0:
		_scan = 0.25
	_quest_tick(delta, me)
	_pump_tick(delta)


func near_npc(p: Vector3) -> String:
	var best := -1
	var bd := TALK_DIST
	for i in npcs.size():
		var n: Dictionary = npcs[i]
		if n["node"] == null:
			continue
		var d := Vector2(p.x - (n["node"] as Node3D).position.x, p.z - (n["node"] as Node3D).position.z).length()
		if d < bd and absf(p.y - (n["node"] as Node3D).position.y) < 3.0:   # not through a floor
			bd = d
			best = i
	return "v:%d" % best if best >= 0 else ""


func _say(n: Dictionary, text: String, secs := 4.5) -> void:
	if n["label"]:
		(n["label"] as Label3D).text = ((n["name"] + ": ") if n["name"] != "" else "") + text
	n["say_t"] = secs
	var key: String = VillageVO.KEYS.get(text, "")   # recorded Hindi line (subtitle stays English)
	if key != "":
		Audio.voice(key)


func _next_line(n: Dictionary) -> String:
	var ls: Array = n["lines"]
	if ls.is_empty():
		return "Namaste!"
	n["line"] = (int(n["line"]) + 1) % ls.size()
	return ls[n["line"]]


func talk(i: int) -> void:
	if i < 0 or i >= npcs.size():
		return
	var n: Dictionary = npcs[i]
	var lines: Array = n["lines"]
	match n["role"]:
		"shop":
			var s: Dictionary = n["data"]
			if fr.money < int(s["price"]):
				_say(n, "No money? Arre, Sheru bhai, you're joking!")
				return
			fr.money -= int(s["price"])
			fr.player.health = minf(1.0, fr.player.health + float(s["heal"]))
			_say(n, lines[0] if lines.size() > 0 else "Enjoy!")
			fr.controls.notify("%s  -₹%d   + HEALTH" % [s["item"], int(s["price"])], 2.0)
			Audio.sfx("coin", -6.0)
		"bless", "feed":
			if float(n["cd"]) > 0.0:
				_say(n, lines[-1] if n["role"] == "feed" else "Bhagwan bhala kare, beta.")
				return
			n["cd"] = 60.0
			fr.player.health = 1.0
			_say(n, lines[0])
			fr.controls.notify("KHANA KHAYA!  full health" if n["role"] == "feed" else "AASHIRWAD!  full health", 2.0)
			Audio.sfx("coin", -6.0)
		"pay":
			if float(n["cd"]) > 0.0:
				_say(n, lines[-1])
				return
			n["cd"] = 300.0
			fr.money += int(n["data"]["amount"])
			_say(n, lines[0])
			fr.controls.notify("KHARCHA  +%s" % n["data"]["label"], 2.0)
			Audio.sfx("coin", -6.0)
		"quest", "fight":
			if not quest.is_empty():
				_say(n, "Finish your work first, Sheru!" if quest.get("giver", -1) != i else "Go on, the job is waiting!")
				return
			if fr.fam != "" or fr.story.running() or fr.jobs.job != "":
				_say(n, "You look busy. Come back later, Sheru.")
				return
			if float(n["cd"]) > 0.0:
				_say(n, lines[lines.size() - 1] if lines.size() > 1 else "Later, Sheru.")
				return
			var q: Dictionary
			if n["role"] == "fight":
				q = n["data"]
			else:
				var list: Array = n["data"]
				q = list[int(n["q"]) % list.size()]
			_say(n, lines[0])
			_start_quest(i, q)
		_:
			_say(n, _next_line(n))


# ---------------------------------------------------------------- village jobs
func _start_quest(giver: int, q: Dictionary) -> void:
	var n: Dictionary = npcs[giver]
	var c: Vector3 = n["village"]
	quest = {"giver": giver, "type": q["type"], "title": q["title"], "obj": q["obj"], "reward": int(q["reward"]),
		"t": float(q.get("time", 0.0)), "pts": [], "idx": 0, "item": null}
	match q["type"]:
		"find":   # the lost animal stands somewhere in the village; reach it, then go back to the giver
			var spot := c
			for tries in 40:
				var a := _rng.randf() * TAU
				var rr: Array = q.get("r", [220.0, 620.0])
				spot = c + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(rr[0], rr[1])
				if _clear(spot, 3.0) and coast.on_land(spot) and (rr[1] > 300.0 or coast.region_at(spot) == ""):
					break
			var it := MeshInstance3D.new()
			it.mesh = _unit["cow"]
			it.material_override = Beast.mat(Color(0.12, 0.12, 0.13) if q["item"] == "KAALU" else (Color(0.95, 0.93, 0.88) if q["item"] == "BASANTI" else Color(0.36, 0.23, 0.13)))
			it.position = spot
			if q["item"] != "KAALU":
				it.scale = Vector3(0.6, 0.6, 0.6)
			add_child(it)
			var tag := Label3D.new()
			tag.text = q["item"]
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.font_size = 60
			tag.outline_size = 12
			tag.position.y = 3.2
			it.add_child(tag)
			quest["item"] = it
			quest["pts"] = [spot, n["pos"]]
		"deliver":
			for m in npcs:
				if m["name"] == q["to"]:
					quest["pts"] = [m["pos"]]
		"tour":
			quest["pts"] = q["pts"].duplicate()
		"fight":
			var at: Vector3 = n["pos"] + Vector3(0, 0, 10)
			fr.story._brawl_start(at, int(q["count"]), q["kind"])
			quest["pts"] = [at]
	fr.controls.banner(q["title"], q["obj"], 3.0)
	Audio.sfx("coin", -8.0)
	if q["type"] != "fight":
		_aim(quest["pts"][0])
	_hud()


func _aim(p: Vector3) -> void:
	fr._place_checkpoint_at(p)
	fr.controls.waypoint = p
	fr.controls.has_wp = true
	fr._set_waypoint()


func _hud() -> void:
	var o: String = quest["obj"]
	if quest["pts"].size() > 1 and quest["type"] != "fight":
		o += "  (%d/%d)" % [int(quest["idx"]) + 1, quest["pts"].size()]
	if float(quest["t"]) > 0.0:
		o += "   %d s" % int(ceil(float(quest["t"])))
	fr.controls.show_mission("GAON KA KAAM", quest["title"], o)


func _quest_tick(delta: float, me: Vector3) -> void:
	if quest.is_empty():
		return
	if quest["type"] == "fight":
		if fr.story._brawl_update(delta):
			_end_quest(true)
		elif me.distance_to(quest["pts"][0]) > 220.0 or fr.story.running():
			for th in fr.story._thugs:
				(th["node"] as Node3D).queue_free()
			fr.story._thugs.clear()
			_end_quest(false)
		return
	if float(quest["t"]) > 0.0:
		quest["t"] = float(quest["t"]) - delta
		if float(quest["t"]) <= 0.0:
			_end_quest(false)
			return
	var tgt: Vector3 = quest["pts"][quest["idx"]]
	if Vector2(me.x - tgt.x, me.z - tgt.z).length() < 6.0:
		if quest["type"] == "find" and quest["idx"] == 0 and quest["item"]:
			(quest["item"] as Node3D).queue_free()
			quest["item"] = null
			fr.controls.notify("FOUND!  Now tell %s" % npcs[quest["giver"]]["name"], 2.5)
		quest["idx"] = int(quest["idx"]) + 1
		Audio.sfx("coin", -6.0)
		if quest["idx"] >= quest["pts"].size():
			_end_quest(true)
			return
		_aim(quest["pts"][quest["idx"]])
	_hud()


func _end_quest(won: bool) -> void:
	var n: Dictionary = npcs[quest["giver"]]
	if won:
		fr.money += int(quest["reward"])
		fr.controls.banner("KAAM POORA!", "+₹%s" % fr.controls._fmt_inr(int(quest["reward"])), 3.0)
		Audio.announce("ann_passed")
		n["q"] = int(n["q"]) + 1
		n["cd"] = 45.0
		var lines: Array = n["lines"]
		_say(n, lines[lines.size() - 1] if lines.size() > 1 else "Shabaash!")
	else:
		fr.controls.notify("KAAM ADHOORA  (try again)", 3.0)
	if quest["item"]:
		(quest["item"] as Node3D).queue_free()
	quest = {}
	if fr.checkpoint:
		fr.checkpoint.queue_free()
		fr.checkpoint = null
	fr.controls.has_wp = false
	if fr._wp_beam:
		fr._wp_beam.visible = false
	fr.controls.show_mission("FREE ROAM", "ROYAL HEIGHTS", fr._next_hint())


# ---------------------------------------------------------------- map + area names
func markers() -> Array:
	var out := []
	for n in npcs:
		if n["name"] != "" and n["role"] in ["quest", "fight", "shop", "bless", "feed"]:
			out.append({"pos": n["pos"], "color": Color(1, 0.55, 0.15) if n["role"] in ["quest", "fight"] else Color(0.3, 0.85, 1)})
	for pp in _pumps:
		out.append({"pos": pp, "color": Color(1, 0.85, 0.2)})
	return out


func area_at(p: Vector3) -> String:
	for pl in _places:
		if Vector2(p.x - pl[1].x, p.z - pl[1].z).length() < float(pl[2]):
			return pl[0]
	return ""


# ---------------------------------------------------------------- roadside stops (DEHAAT countryside)
## coast.STOPS: dhabas, petrol pumps, a mandir, a mechanic and a farmhouse along the link roads. Each has people
## with something to do (eat = full health, chai, blessing, dangal with truckers, delivery, find the goat) and the
## pumps refill nitro when you drive in.
const CoastScript := preload("res://scripts/coast.gd")
const PUMP_LINE := "Full tank, full nitro! Jao, Sheru bhai!"
var _pumps: Array = []      # canopy centres
var _pump_cd := 0.0


func _stops() -> void:
	var slots := [0.0, 30.0, -30.0, 56.0]
	for st in CoastScript.STOPS:
		var c: Vector3 = st[1]
		var yaw: float = st[2]
		var rot := Basis(Vector3.UP, yaw)
		_place(st[0], c, 70.0)
		_keep.append([c, 60.0])
		var feats: Array = st[3]
		for i in feats.size():
			var at: Vector3 = c + rot * Vector3(slots[i], 0, 0)
			match feats[i]:
				"dhaba": _dhaba(at, yaw, st[0])
				"pump": _pump(at, yaw)
				"trucks":
					for k in 3:
						_truck(c + rot * Vector3(-37.0 - k * 5.5, 0, 2.0), yaw, [Color(0.95, 0.5, 0.1), Color(0.2, 0.55, 0.85), Color(0.85, 0.15, 0.2)][k])   # parked side by side, cabs to the road
				"shrine": _shrine(at, yaw)
				"tapri": _stall(at + rot * Vector3(0, 0, -6), yaw, Color(0.95, 0.55, 0.1))
				"garage": _garage(at, yaw)
				"farm": _farm(at, yaw)
	# people (positions relative to each stop, in front of their building: local -z = road side)
	var S := func(i: int, x: float, z: float) -> Vector3:
		var st: Array = CoastScript.STOPS[i]
		return st[1] + Basis(Vector3.UP, st[2]) * Vector3(x, 0, z)
	var feed := {}
	_npc("BITTU DHABE WALA", "karan", S.call(0, 0, -7), "feed", CoastScript.STOPS[0][1], feed,
		["Garam paratha, makhan maar ke!", "Pet bhar gaya? Phir aana, Sheru bhai!"])
	_npc("TRUCK DRIVER", "rhino", S.call(0, -30, -10), "talk", CoastScript.STOPS[0][1], {},
		["Delhi to Mumbai, non-stop! Only chai keeps me awake.", "My truck has more lights than your city!"])
	_npc("PUMP WALA", "jackal", S.call(0, 30, -6), "talk", CoastScript.STOPS[0][1], {}, ["Drive in, Sheru bhai! Full tank, full nitro!"])
	_npc("PUJARI JI", "old_lion", S.call(1, 0, -5), "bless", CoastScript.STOPS[1][1], {}, ["Mata rani sab theek karegi, beta."])
	_npc("CHAIWALA CHOTU", "karan", S.call(1, 30, -9), "shop", CoastScript.STOPS[1][1], {"item": "CUTTING CHAI", "price": 15, "heal": 0.3},
		["Cutting chai, ek dum kadak!", "Biscuit bhi loge?"])
	_npc("MUNNA MECHANIC", "hyena", S.call(2, 0, -7), "quest", CoastScript.STOPS[2][1], [
		{"type": "deliver", "title": "GENERATOR KA PURZA", "obj": "Take the part to Paaji at Sher-e-Punjab Dhaba", "to": "PAAJI", "reward": 400000, "time": 240.0}],
		["Paaji's generator is dead. Take him this part, fast!", "Engine is singing again. Shukriya!"])
	_npc("PUMP WALA", "jackal", S.call(2, 30, -6), "talk", CoastScript.STOPS[2][1], {}, ["Drive in, Sheru bhai! Full tank, full nitro!"])
	_npc("LAKE WALE CHACHA", "old_lion", S.call(3, 0, -7), "feed", CoastScript.STOPS[3][1], feed,
		["Fresh fish curry from Sheru Sagar!", "Kitchen is closed, come back soon."])
	_npc("MACHHUARA", "leopard", S.call(3, 14, -12), "talk", CoastScript.STOPS[3][1], {},
		["The big fish only bite at sunrise.", "Someone stole my net again!"])
	_npc("PAAJI", "rhino", S.call(4, 0, -7), "feed", CoastScript.STOPS[4][1], feed,
		["Oye Sheru! Sit, sit! Dal makhani is ready!", "Rab rakha, puttar!"])
	_npc("TRUCK WALE PEHELWAN", "rhino", S.call(4, -30, -11), "fight", CoastScript.STOPS[4][1],
		{"type": "fight", "title": "HIGHWAY DANGAL", "obj": "Beat the truckers", "count": 3, "kind": "hyena", "reward": 350000},
		["Truckers don't lose, lion. Come, try us!", "Arre bas! Our backs still hurt."])
	_npc("CHAIWALA PAPPU", "jackal", S.call(4, 56, -9), "shop", CoastScript.STOPS[4][1], {"item": "HIGHWAY CHAI", "price": 25, "heal": 0.35},
		["Highway special chai! Double sugar!"])
	_npc("PUMP WALA", "karan", S.call(4, 30, -6), "talk", CoastScript.STOPS[4][1], {}, ["Drive in, Sheru bhai! Full tank, full nitro!"])
	_npc("KISAN BALWANT", "karan", S.call(5, 0, -16), "quest", CoastScript.STOPS[5][1], [
		{"type": "find", "title": "BASANTI KHO GAYI!", "obj": "Find Basanti the goat", "item": "BASANTI", "reward": 250000, "time": 150.0, "r": [50.0, 170.0]}],
		["My goat Basanti ran away! Please find her!", "Basanti is home! God bless you, Sheru!"])
	_npc("GUDDU", "zara", S.call(5, 8, -14), "talk", CoastScript.STOPS[5][1], {},
		["Sheru bhaiya, will you give me a ride in your car?", "When I grow up I'll be rich like you!"])


func _dhaba(p: Vector3, yaw: float, title: String) -> void:
	var rot := Basis(Vector3.UP, yaw)
	_add("box", Color(0.62, 0.6, 0.56), p + Vector3(0, 0.06, 0), yaw, Vector3(16, 0.12, 12))   # floor
	for sx in [-7.5, 0.0, 7.5]:
		for sz in [-5.5, 5.5]:
			_add("box", Color(0.45, 0.3, 0.16), p + rot * Vector3(sx, 1.7, sz), yaw, Vector3(0.3, 3.4, 0.3))
	_add("box", Color(0.6, 0.64, 0.66), p + Vector3(0, 3.5, 0), yaw, Vector3(17, 0.2, 12.6))   # tin roof
	_add("box", Color(0.85, 0.15, 0.12), p + rot * Vector3(0, 3.3, -6.35), yaw, Vector3(17, 0.5, 0.15))   # red fascia
	_add("box", Color(0.96, 0.8, 0.42), p + rot * Vector3(0, 1.6, 5.8), yaw, Vector3(16, 3.2, 0.3))   # back wall
	_collider(p + rot * Vector3(0, 1.6, 5.8), Vector3(16, 3.2, 0.3), yaw)
	_add("box", Color(0.5, 0.33, 0.18), p + rot * Vector3(-4.5, 0.55, 3.6), yaw, Vector3(5, 1.1, 1))   # counter
	_collider(p + rot * Vector3(-4.5, 0.55, 3.6), Vector3(5, 1.1, 1), yaw)
	_add("cyl", Color(0.55, 0.3, 0.18), p + rot * Vector3(4.5, 0.7, 4.0), 0.0, Vector3(1.4, 1.4, 1.4))   # tandoor
	for i in 4:   # charpais
		var cp: Vector3 = p + rot * Vector3(-5.0 + i * 3.4, 0, -1.5)
		_add("box", Color(0.45, 0.3, 0.16), cp + Vector3(0, 0.3, 0), yaw, Vector3(1.2, 0.5, 2.1))
		_add("box", Color(0.92, 0.86, 0.68), cp + Vector3(0, 0.58, 0), yaw, Vector3(1.0, 0.06, 1.9))
	_add("box", Color(0.12, 0.1, 0.1), p + rot * Vector3(0, 4.5, -6.2), yaw, Vector3(12, 1.8, 0.2))   # sign board
	coast._label(title, p + Vector3(0, 4.5, 0) + rot * Vector3(0, 0, -6.35), 150, Color(1, 0.85, 0.3), yaw + PI)
	coast._label("24 GHANTE KHULA  •  SHUDH SHAKAHARI", p + Vector3(0, 2.6, 0) + rot * Vector3(0, 0, 5.6), 60, Color(0.5, 0.15, 0.1), yaw + PI)


func _pump(p: Vector3, yaw: float) -> void:
	var rot := Basis(Vector3.UP, yaw)
	_add("box", Color(0.7, 0.7, 0.72), p + Vector3(0, 0.06, 0), yaw, Vector3(14, 0.12, 11))   # forecourt
	for sx in [-5.0, 5.0]:
		for sz in [-3.5, 3.5]:
			_add("box", Color(0.95, 0.95, 0.95), p + rot * Vector3(sx, 2.6, sz), yaw, Vector3(0.45, 5.2, 0.45))
			_collider(p + rot * Vector3(sx, 2.6, sz), Vector3(0.45, 5.2, 0.45), yaw)
	_add("box", Color(0.98, 0.98, 0.98), p + Vector3(0, 5.5, 0), yaw, Vector3(13, 0.6, 9.4))   # canopy
	_add("box", Color(0.9, 0.15, 0.12), p + Vector3(0, 5.1, 0), yaw, Vector3(13.2, 0.3, 9.6))   # red band
	for sx in [-2.2, 2.2]:   # dispensers
		_add("box", Color(0.9, 0.2, 0.15), p + rot * Vector3(sx, 0.95, 0), yaw, Vector3(0.9, 1.7, 0.6))
		_add("box", Color(1, 1, 1), p + rot * Vector3(sx, 1.95, 0), yaw, Vector3(0.95, 0.3, 0.65))
		_collider(p + rot * Vector3(sx, 0.95, 0), Vector3(0.9, 1.7, 0.6), yaw)
	_add("box", Color(0.15, 0.15, 0.17), p + rot * Vector3(8.5, 3.0, -4.5), yaw, Vector3(0.25, 6, 0.25))   # price board
	_add("box", Color(0.9, 0.15, 0.12), p + rot * Vector3(8.5, 5.6, -4.5), yaw, Vector3(3.2, 2.2, 0.2))
	coast._label("SHER PETROL\nNITRO ₹500", p + Vector3(0, 5.6, 0) + rot * Vector3(8.5, 0, -4.65), 70, Color(1, 1, 1), yaw + PI)
	_pumps.append(p)


func _truck(p: Vector3, yaw: float, col: Color) -> void:
	var rot := Basis(Vector3.UP, yaw)
	_add("box", col, p + rot * Vector3(0, 2.3, 1.2), yaw, Vector3(2.5, 2.8, 6.2))   # cargo body
	_add("box", Color(0.95, 0.85, 0.3), p + rot * Vector3(0, 3.8, 1.2), yaw, Vector3(2.6, 0.3, 6.3))   # painted top band
	_add("box", col.darkened(0.3), p + rot * Vector3(0, 1.9, -3.2), yaw, Vector3(2.4, 2.4, 2.3))   # cab
	_add("box", Color(0.2, 0.3, 0.35), p + rot * Vector3(0, 2.4, -4.36), yaw, Vector3(2.0, 0.9, 0.05))   # windscreen
	for z in [-3.2, 1.0, 3.2]:
		for sx in [-1.15, 1.15]:
			_addx("cyl", Color(0.08, 0.08, 0.08), Transform3D(rot * Basis(Vector3.FORWARD, PI / 2) * Basis.from_scale(Vector3(1.1, 0.4, 1.1)), p + rot * Vector3(sx, 0.55, z)))
	_collider(p + rot * Vector3(0, 2.0, 0), Vector3(2.5, 4.0, 9.0), yaw)
	coast._label("HORN OK PLEASE", p + Vector3(0, 2.2, 0) + rot * Vector3(0, 0, 4.35), 48, Color(1, 0.9, 0.2), yaw)


func _shrine(p: Vector3, yaw: float) -> void:
	var rot := Basis(Vector3.UP, yaw)
	_add("box", Color(0.75, 0.72, 0.66), p + Vector3(0, 0.3, 0), yaw, Vector3(7, 0.6, 7))   # platform
	_add("box", Color(0.98, 0.95, 0.88), p + Vector3(0, 2.1, 0), yaw, Vector3(3.4, 3.0, 3.4))
	_add("box", Color(0.95, 0.5, 0.1), p + rot * Vector3(0, 1.7, -1.72), yaw, Vector3(1.4, 2.2, 0.06))   # doorway
	_add("cone", Color(0.96, 0.55, 0.15), p + Vector3(0, 5.6, 0), 0.0, Vector3(3.6, 4.0, 3.6))   # shikhara
	_add("box", Color(0.4, 0.3, 0.2), p + rot * Vector3(2.8, 4.0, 2.8), yaw, Vector3(0.12, 8, 0.12))   # flag pole
	_add("prism", Color(1, 0.45, 0.05), p + rot * Vector3(2.8, 7.4, 3.5), yaw + PI / 2, Vector3(1.4, 1.0, 0.05))
	_collider(p + Vector3(0, 1.8, 0), Vector3(3.4, 3.6, 3.4), yaw)


func _garage(p: Vector3, yaw: float) -> void:
	var rot := Basis(Vector3.UP, yaw)
	_add("box", Color(0.62, 0.6, 0.56), p + Vector3(0, 0.06, 0), yaw, Vector3(14, 0.12, 12))
	_add("box", Color(0.3, 0.5, 0.8), p + rot * Vector3(0, 2.2, 2.5), yaw, Vector3(12, 4.4, 7))
	_add("box", Color(0.12, 0.12, 0.13), p + rot * Vector3(-2.5, 1.7, -1.02), yaw, Vector3(5, 3.4, 0.08))   # open shutter
	_add("box", Color(0.75, 0.75, 0.78), p + rot * Vector3(3.2, 1.7, -1.02), yaw, Vector3(3.4, 3.4, 0.08))   # closed shutter
	_collider(p + rot * Vector3(0, 2.2, 2.5), Vector3(12, 4.4, 7), yaw)
	for i in 3:   # tyre stacks
		for k in 4:
			_add("cyl", Color(0.08, 0.08, 0.09), p + rot * Vector3(-6.5 + i * 1.5, 0.22 + k * 0.42, -3.0), 0.0, Vector3(1.2, 0.4, 1.2))
	coast._label("MUNNA MOTOR WORKS\nPUNCTURE  •  SERVICE  •  NITRO", p + Vector3(0, 5.2, 0) + rot * Vector3(0, 0, -1.1), 90, Color(1, 0.9, 0.3), yaw + PI)


func _farm(p: Vector3, yaw: float) -> void:
	var rot := Basis(Vector3.UP, yaw)
	for side in [[Vector3(-22, 0, 0), Vector3(0.5, 1.6, 40)], [Vector3(22, 0, 0), Vector3(0.5, 1.6, 40)], [Vector3(0, 0, 20), Vector3(44, 1.6, 0.5)],
			[Vector3(-14, 0, -20), Vector3(16, 1.6, 0.5)], [Vector3(14, 0, -20), Vector3(16, 1.6, 0.5)]]:   # boundary wall, gate gap in front
		var wp: Vector3 = p + rot * side[0] + Vector3(0, 0.8, 0)
		var sz: Vector3 = side[1]
		_add("box", Color(0.9, 0.86, 0.78), wp, yaw, sz)
		_collider(wp, sz, yaw)
	coast._label("SINGH FARMHOUSE", p + Vector3(0, 3.0, 0) + rot * Vector3(0, 0, -20.4), 90, Color(0.4, 0.2, 0.1), yaw + PI)
	_house(p + rot * Vector3(-8, 0, 8), yaw, "pucca")
	_house(p + rot * Vector3(8, 0, 10), yaw, "pucca")
	var tp: Vector3 = p + rot * Vector3(10, 0, -8)   # tractor
	_add("box", Color(0.8, 0.12, 0.1), tp + Vector3(0, 1.4, 0), yaw, Vector3(1.4, 1.1, 3.0))
	_add("box", Color(0.15, 0.15, 0.15), tp + rot * Vector3(0, 2.2, 0.6), yaw, Vector3(1.2, 0.8, 1.0))
	for w in [[Vector3(-1.0, 0.9, 0.9), 1.8], [Vector3(1.0, 0.9, 0.9), 1.8], [Vector3(-0.8, 0.5, -1.2), 1.0], [Vector3(0.8, 0.5, -1.2), 1.0]]:
		var d: float = w[1]
		_addx("cyl", Color(0.08, 0.08, 0.08), Transform3D(rot * Basis(Vector3.FORWARD, PI / 2) * Basis.from_scale(Vector3(d, 0.45, d)), tp + rot * w[0]))
	_collider(tp + Vector3(0, 1.1, 0), Vector3(2.4, 2.2, 3.4), yaw)
	_haystack(p + rot * Vector3(-14, 0, -6))
	_haystack(p + rot * Vector3(-17, 0, 2))
	for i in 2:   # fields beside the farmhouse
		_field(p + rot * Vector3(-58.0 + i * 116.0, 0, 5), [0, 1][i], false, 64.0, 46.0)
	for i in 6:
		_add("cow", [Color(0.92, 0.9, 0.85), Color(0.55, 0.38, 0.25), Color(0.12, 0.12, 0.13)][i % 3], p + rot * Vector3(-12 + i * 3.5, 0, 14), yaw + i, Vector3.ONE)


## Petrol pumps: drive under the canopy = nitro full (₹500).
func _pump_tick(delta: float) -> void:
	_pump_cd = maxf(0.0, _pump_cd - delta)
	if _pump_cd > 0.0 or not fr.driving or fr.car == null or not ("nitro" in fr.car) or fr.car.nitro > 0.97:
		return
	var cp: Vector3 = fr.car.global_position
	for pp: Vector3 in _pumps:
		if Vector2(cp.x - pp.x, cp.z - pp.z).length() < 7.0:
			fr.car.nitro = 1.0
			fr.money -= 500
			_pump_cd = 10.0
			fr.controls.notify("SHER PETROL: TANKI FULL!  NITRO 100%   -₹500", 2.5)
			Audio.sfx("coin", -6.0)
			var key: String = VillageVO.KEYS.get(PUMP_LINE, "")
			if key != "":
				Audio.voice(key)
			return


# ---------------------------------------------------------------- countryside (DEHAAT) fill
## Small hamlets (houses round a well, fields, cows, people, a dirt path to the nearest road and a name board),
## road life (electric poles + wires, km stones, billboards), bushes and rocks. Everything goes through the
## shared MultiMesh batches (one draw per colour per 250 m cell) with visibility ranges: phone budget.
const HAMLETS := ["RAMPUR", "SITAPUR", "CHANDPUR", "BELAPUR", "KISHANGARH", "MOTIPUR", "HARIPUR", "SONPUR",
	"LAKHANPUR", "GULABPUR", "NAYAGAON", "BHAGWANPUR", "KESARGANJ", "AMBAPUR"]
const HAMLET_LINES := ["The mustard is golden this year.", "City people drive too fast on our kachchi roads!",
	"My buffalo gives twelve litres a day. No joke!", "Pandit ji says the monsoon will be good.",
	"Sheru bhai, one selfie please!", "You are the lion from the city? Hmm. Not bad."]
const HAMLET_WALK := ["jackal", "karan", "old_lion", "zara", "hyena", "leopard"]
var _hamlets: Array = []    # hamlet centres (villager streaming + scatter keep-out)


func _free_land(p: Vector3, r: float) -> bool:   # countryside (no region, no lake, no sea) under a square of half r
	for o in [Vector3.ZERO, Vector3(r, 0, r), Vector3(-r, 0, r), Vector3(r, 0, -r), Vector3(-r, 0, -r)]:
		if not coast.on_land(p + o) or coast.region_at(p + o) != "":
			return false
	return true


func _countryside() -> void:
	var W: Rect2 = CoastScript.WORLD
	var tries := 0
	while _hamlets.size() < HAMLETS.size() and tries < 8000:
		tries += 1
		var p := Vector3(_rng.randf_range(W.position.x + 200, W.end.x - 200), 0, _rng.randf_range(W.position.y + 200, W.end.y - 200))
		if not _free_land(p, 170.0) or coast._near_link(p, 120.0):
			continue
		if CoastScript.STOPS.any(func(st): return st[1].distance_to(p) < 300.0) or _hamlets.any(func(h): return h.distance_to(p) < 650.0):
			continue
		_hamlets.append(p)
	var trees := []
	for i in _hamlets.size():
		_hamlet(_hamlets[i], HAMLETS[i], trees)
	coast._mm_glb("res://assets/world/props/tree_lo.glb", trees, 220.0)
	_roadside()
	_scatter()


func _hamlet(c: Vector3, title: String, trees: Array) -> void:
	# dirt path to the nearest link road (axis aligned, stops at the road edge)
	var best := []
	for l in CoastScript.LINKS:
		var a: Vector3 = l[0]
		var e: Vector3 = l[1]
		if absf(a.z - e.z) < 0.1 and c.x > minf(a.x, e.x) + 20 and c.x < maxf(a.x, e.x) - 20:   # road along x
			var d := absf(c.z - a.z)
			if best.is_empty() or d < best[0]:
				best = [d, Vector3(c.x, 0, a.z + signf(c.z - a.z) * 7.0)]
		elif absf(a.x - e.x) < 0.1 and c.z > minf(a.z, e.z) + 20 and c.z < maxf(a.z, e.z) - 20:   # road along z
			var d := absf(c.x - a.x)
			if best.is_empty() or d < best[0]:
				best = [d, Vector3(a.x + signf(c.x - a.x) * 7.0, 0, c.z)]
	var path_end := Vector3.INF
	if not best.is_empty() and best[0] < 1100.0:
		var to: Vector3 = best[1]
		var ok := true
		for k in range(1, int(c.distance_to(to) / 40.0)):
			if not _free_land(c.lerp(to, k * 40.0 / c.distance_to(to)), 6.0):
				ok = false
				break
		if ok:
			_dirt(c, to, 7.0)
			path_end = to
	_tola(c, 50.0, 14 + _rng.randi() % 12, ["kaccha", "kaccha", "pucca"])
	_cyl_solid(c, 1.6, 0.9, Color(0.62, 0.6, 0.56))   # village well
	_add("box", Color(0.4, 0.28, 0.16), c + Vector3(0, 2.0, 0), 0.0, Vector3(3.4, 0.2, 0.2))
	_places.append([title, c, 130.0])
	if path_end != Vector3.INF:   # name board where the path meets the road
		var side := (c - path_end).normalized()
		var bp := path_end + side * 3.0 + Vector3(side.z, 0, -side.x) * 6.0
		var yaw := atan2(-side.x, -side.z)
		for s in [-1.2, 1.2]:
			_add("box", Color(0.35, 0.25, 0.15), bp + Basis(Vector3.UP, yaw) * Vector3(s, 1.3, 0), yaw, Vector3(0.15, 2.6, 0.15))
		_add("box", Color(0.95, 0.92, 0.85), bp + Vector3(0, 2.3, 0), yaw, Vector3(3.2, 0.9, 0.1))
		coast._label(title, bp + Vector3(0, 2.3, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.07), 64, Color(0.6, 0.1, 0.05), yaw + PI)
	for k in 6:   # fields round the hamlet
		var a := k * TAU / 6.0 + _rng.randf_range(-0.3, 0.3)
		var fp := c + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(105.0, 150.0)
		var sx := _rng.randf_range(55, 75)
		var sz := _rng.randf_range(45, 62)
		if _free_land(fp, maxf(sx, sz) / 2.0) and _clear(fp, maxf(sx, sz) / 2.0):
			_field(fp, _rng.randi() % 5, true, sx, sz)
			_keep.append([fp, maxf(sx, sz) / 2.0])
	for k in 8:   # cows
		var cp := c + Vector3(_rng.randf_range(-75, 75), 0, _rng.randf_range(-75, 75))
		if _clear(cp, 2.0):
			_add("cow", [Color(0.92, 0.9, 0.85), Color(0.55, 0.38, 0.25), Color(0.12, 0.12, 0.13)][k % 3], cp, _rng.randf() * TAU, Vector3.ONE)
	for k in 26:   # shade trees
		var a := _rng.randf() * TAU
		var tp := c + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(62.0, 175.0)
		if _free_land(tp, 3.0) and _clear(tp, 4.0):
			trees.append(coast._xf(tp, _rng.randf() * TAU, _rng.randf_range(2.2, 3.2)))
	# people: two chatting at the well, two walking the path
	for k in 2:
		_npc("", HAMLET_WALK[(k + _hamlets.find(c)) % HAMLET_WALK.size()], c + Vector3(3.0 - k * 6.0, 0, 3.5), "talk", c, {}, HAMLET_LINES)
	if path_end != Vector3.INF:
		var dir := (path_end - c).normalized()
		var off := Vector3(dir.z, 0, -dir.x) * 2.2
		for k in 2:
			_npc("", HAMLET_WALK[(k + 3) % HAMLET_WALK.size()], c + dir * 12.0 + off * (1 - 2 * k), "walker", c,
				[c + dir * 12.0 + off * (1 - 2 * k), c + dir * minf(c.distance_to(path_end) - 8.0, 140.0) + off * (1 - 2 * k)], HAMLET_LINES)
	_keep.append([c, 175.0])


func _roadside() -> void:
	var poster_xf := {"chai": [], "sheru": [], "taaj": [], "vikrant": []}
	var pk := poster_xf.keys()
	var bb := 0
	for l in CoastScript.LINKS:
		var a: Vector3 = l[0]
		var e: Vector3 = l[1]
		var L := a.distance_to(e)
		if L < 120.0:
			continue
		var dir := (e - a) / L
		var nrm := Vector3(dir.z, 0, -dir.x)
		var along_x := absf(dir.x) > 0.5
		var near_stop := func(p: Vector3) -> bool: return CoastScript.STOPS.any(func(st): return st[1].distance_to(p) < 70.0)
		var d := 30.0
		while d < L - 30.0:   # electric poles + two wires to the next pole
			var pp := a + dir * d + nrm * 9.0
			if not near_stop.call(pp) and coast.on_land(pp):
				_add("box", Color(0.58, 0.58, 0.6), pp + Vector3(0, 4.0, 0), 0.0, Vector3(0.28, 8.0, 0.28))
				_add("box", Color(0.3, 0.3, 0.32), pp + Vector3(0, 7.7, 0), 0.0, Vector3(0.14, 0.14, 1.8) if along_x else Vector3(1.8, 0.14, 0.14))
				if d + 45.0 < L - 30.0 and not near_stop.call(pp + dir * 45.0):
					for s in [-0.75, 0.75]:
						var wm: Vector3 = pp + dir * 22.5 + nrm * s + Vector3(0, 7.45, 0)
						_add("box", Color(0.08, 0.08, 0.08), wm, 0.0, Vector3(45.0, 0.04, 0.04) if along_x else Vector3(0.04, 0.04, 45.0))
			d += 45.0
		d = 200.0
		while d < L - 50.0:   # km stones (white, yellow top) on the other side
			var sp := a + dir * d - nrm * 8.5
			if not near_stop.call(sp):
				_add("box", Color(0.95, 0.95, 0.93), sp + Vector3(0, 0.35, 0), 0.0, Vector3(0.45, 0.7, 0.24) if along_x else Vector3(0.24, 0.7, 0.45))
				_add("box", Color(0.98, 0.8, 0.1), sp + Vector3(0, 0.85, 0), 0.0, Vector3(0.45, 0.3, 0.25) if along_x else Vector3(0.25, 0.3, 0.45))
			d += 400.0
		d = 330.0
		while d < L - 120.0:   # billboards facing the road (our own posters)
			var bp := a + dir * d - nrm * 16.0
			if not near_stop.call(bp) and _free_land(bp, 6.0):
				var yaw := atan2(nrm.x, nrm.z)   # quad (+z) faces the road
				for s in [-2.8, 2.8]:
					_add("box", Color(0.2, 0.2, 0.22), bp + dir * s + Vector3(0, 3.0, 0), 0.0, Vector3(0.3, 6.0, 0.3))
					_collider(bp + dir * s + Vector3(0, 3.0, 0), Vector3(0.3, 6.0, 0.3))
				_add("box", Color(0.12, 0.12, 0.13), bp + Vector3(0, 6.6, 0) - nrm * 0.12, yaw, Vector3(8.2, 4.2, 0.2))
				poster_xf[pk[bb % pk.size()]].append(Transform3D(Basis(Vector3.UP, yaw), bp + Vector3(0, 6.6, 0) + nrm * 0.02))
				bb += 1
			d += 560.0
	var quad := QuadMesh.new()
	quad.size = Vector2(7.8, 3.9)
	for k in poster_xf:
		if poster_xf[k].is_empty():
			continue
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/ui/posters/%s.png" % k)
		m.roughness = 0.8
		coast._mm_mesh(quad, m, poster_xf[k], 260.0)


func _scatter() -> void:
	var W: Rect2 = CoastScript.WORLD
	var bushes := []
	var placed := 0
	for i in 9000:
		if placed >= 2600:
			break
		var p := Vector3(_rng.randf_range(W.position.x, W.end.x), 0, _rng.randf_range(W.position.y, W.end.y))
		if coast.region_at(p) != "" or not coast.on_land(p) or coast._near_link(p, 10.0):
			continue
		var busy := false   # only hamlets (with their fields) and stops are out here: cheap check, not _clear()
		for h: Vector3 in _hamlets:
			if absf(p.x - h.x) < 195.0 and absf(p.z - h.z) < 195.0:
				busy = true
				break
		if busy or CoastScript.STOPS.any(func(st): return absf(p.x - st[1].x) < 70.0 and absf(p.z - st[1].z) < 70.0):
			continue
		placed += 1
		p.y = fr.terrain.lift(p.x, p.z)   # W2 hills
		if _rng.randf() < 0.75:
			bushes.append(coast._xf(p, _rng.randf() * TAU, _rng.randf_range(1.2, 2.4)))
		else:   # rock: squashed low-poly sphere, half buried
			var s := Vector3(_rng.randf_range(1.2, 3.6), _rng.randf_range(0.8, 2.0), _rng.randf_range(1.2, 3.4))
			_addx("rock", [Color(0.52, 0.5, 0.47), Color(0.42, 0.4, 0.38)][_rng.randi() % 2], Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(s), p + Vector3(0, s.y * 0.25, 0)))
			if s.y > 1.4:
				_collider(p + Vector3(0, s.y * 0.35, 0), s * 0.7)
	coast._mm_glb("res://assets/world/props/bush.glb", bushes, 160.0)
