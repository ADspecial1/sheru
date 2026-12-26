extends Node3D
## The ocean south of HARBOUR CITY (owner, 2026-12-25: "more water between the map"): five islands, SHERU CRUISE TERMINAL
## and the parties on MASTI TAPU and on the cruise ship SHERU SAMRAT (boat.gd kind "cruise"). The continent is untouched.
## Static helpers (shore, at) are the one truth about where an island is: coast.gd, boat.gd, the map and the sea ask them.

const SEA := Rect2(-3400, -3400, 10100, 9000)   # how far boats and swimmers may go; the drawn water reaches further
## [centre, radius, name, map colour]
const ISLES := [[Vector3(650, 0, 3350), 190.0, "MASTI TAPU", Color("d9b36c")], [Vector3(-1300, 0, 3500), 230.0, "KHAZANA TAPU", Color("3f6b45")],
	[Vector3(-300, 0, 4500), 160.0, "MACHHI GAON", Color("a08d3f")], [Vector3(1750, 0, 4400), 330.0, "JWALA TAPU", Color("5d4a44")],
	[Vector3(2700, 0, 3300), 120.0, "SHER CHATTAAN", Color("6f7a70")]]
## Hills: isle -> [dx, dz, radius, height, crater]
const HILLS := {1: [[60, 40, 130, 46, false], [-90, -20, 80, 24, false]], 3: [[20, 30, 270, 135, true]], 4: [[10, 15, 85, 26, false]], 2: [[50, 50, 60, 9, false]]}
const QUAY := Vector3(350, 0, 2445)       # the terminal pier starts here and runs 195 m out to sea
const QUAY_LEN := 195.0
const SHIP := Vector3(370.5, 0, 2560)     # SHERU SAMRAT's berth
const DANCE := ["win", "wave", "roar", "idle_casual", "paisa"]
const WATER_Y := -0.35

var fr
var _noise := FastNoiseLite.new()
var _kits: Array = []        # parties: {node, half, name, dancers, lights, tiles}
var _t := 0.0
var _fire_t := 0.0
var _crater: Array = []
var _chest: Node3D
var ship                     # the cruise ship


static func edge(i: int, a: float) -> float:
	return float(ISLES[i][1]) * (1.0 + 0.07 * sin(3.0 * a + i * 1.7) + 0.045 * sin(5.0 * a + i * 2.9))


## Metres from the nearest island's water line (minus = on the island).
static func shore(p: Vector3) -> float:
	var best := 1.0e6
	if p.z < 2900.0:
		return best
	for i in ISLES.size():
		var c: Vector3 = ISLES[i][0]
		best = minf(best, Vector2(p.x - c.x, p.z - c.z).length() - edge(i, atan2(p.z - c.z, p.x - c.x)))
	return best


## Island under p, -1 = none.
static func at(p: Vector3) -> int:
	if p.z < 2900.0:
		return -1
	for i in ISLES.size():
		var c: Vector3 = ISLES[i][0]
		if Vector2(p.x - c.x, p.z - c.z).length() < edge(i, atan2(p.z - c.z, p.x - c.x)):
			return i
	return -1


## Height of island i's ground at world x/z.
func ground(i: int, x: float, z: float) -> float:
	var c: Vector3 = ISLES[i][0]
	var q := Vector2(x - c.x, z - c.z)
	var s := edge(i, q.angle()) - q.length()
	var y := WATER_Y - minf(-s * 0.12, 4.0) if s < 0.0 else WATER_Y + 1.5 * smoothstep(0.0, 24.0, s) + 0.6 * smoothstep(24.0, 80.0, s)
	for h in HILLS.get(i, []):
		var d := q.distance_to(Vector2(h[0], h[1])) / float(h[2])
		if d < 1.0:
			y += float(h[3]) * pow(0.5 + 0.5 * cos(d * PI), 1.3) * (1.0 + 0.4 * _noise.get_noise_2d(x, z))
			if h[4] and d < 0.13:
				y -= float(h[3]) * 0.3 * (1.0 - d / 0.13)
	return y


func build(freeroam) -> void:
	fr = freeroam
	_noise.seed = 77
	_noise.frequency = 0.02
	_noise.fractal_octaves = 4
	var sand := Beast.tex_mat("sand", 4.5, Color(2.3, 2.15, 1.95), 0.95)
	for i in ISLES.size():
		_isle(i, sand)
	_terminal()
	_masti(ISLES[0][0])
	_khazana(ISLES[1][0])
	_machhi(ISLES[2][0])
	_jwala(ISLES[3][0])
	_chattaan(ISLES[4][0])


func _mesh(i: int, cap: bool) -> ArrayMesh:
	var c: Vector3 = ISLES[i][0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const A := 72
	const R := 36
	for j in R + 1:
		for k in A + 1:
			var a := wrapf(float(k % A) / A * TAU, -PI, PI)
			var r := edge(i, a) * (float(j) / R * 1.18)   # one grid for both layers: with two, sand came through the hills
			var x := cos(a) * r
			var z := sin(a) * r
			var y := ground(i, c.x + x, c.z + z)
			if cap:
				y += lerpf(-0.5, 0.06, smoothstep(20.0, 34.0, edge(i, a) - r + 5.0 * _noise.get_noise_2d(x * 3.0, z * 3.0)))
			st.set_uv(Vector2(x, z) * 0.1)
			st.add_vertex(Vector3(x, y, z))
	for j in R:
		for k in A:
			var v := j * (A + 1) + k
			for q in [v, v + A + 1, v + A + 2, v, v + A + 2, v + 1]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()


func _isle(i: int, sand: Material) -> void:
	var body := StaticBody3D.new()
	body.position = ISLES[i][0]
	var m := _mesh(i, false)
	var cs := CollisionShape3D.new()
	cs.shape = m.create_trimesh_shape()
	body.add_child(cs)
	add_child(body)
	for l in [[m, sand], [_mesh(i, true), fr.coast._hill_mat()]]:
		var mi := MeshInstance3D.new()
		mi.mesh = l[0]
		mi.material_override = l[1]
		mi.visibility_range_end = 1100.0
		body.add_child(mi)
	_jetty(i)


## Wooden landing on the island's north side (towards the continent).
func landing(i: int) -> Vector3:
	return (ISLES[i][0] as Vector3) + Vector3(0, 0, -edge(i, -PI / 2))


func _jetty(i: int) -> void:
	var p := landing(i)
	var wood := Color(0.5, 0.33, 0.18)
	fr.coast._solid(p + Vector3(0, 0.55, -9), Vector3(4, 0.3, 50), wood)
	fr.coast._solid(p + Vector3(0, 0.3, 17), Vector3(4, 0.3, 4), wood, null, Vector3(0.12, 0, 0))
	for k in 6:
		for s in [-1.9, 1.9]:
			fr.coast._vis(p + Vector3(s, -0.6, -32 + k * 8.0), Vector3(0.25, 3.4, 0.25), wood.darkened(0.3))
	fr.coast._vis(p + Vector3(0, 3.4, 13), Vector3(7, 1.2, 0.2), wood.darkened(0.2))
	for s in [-3.0, 3.0]:
		fr.coast._vis(p + Vector3(s, 1.7, 13), Vector3(0.25, 3.8, 0.25), wood.darkened(0.3))
	fr.coast._label(ISLES[i][2], p + Vector3(0, 3.4, 12.85), 90, Color(1, 0.85, 0.4), PI)


## n random places on island i, at least `inside` m from the water, off the landing path and off `keep` [[x, z, r]] (local).
func _spots(i: int, n: int, inside: float, rng: RandomNumberGenerator, keep := [], top := 1.0e6) -> Array:
	var out := []
	var c: Vector3 = ISLES[i][0]
	for k in n * 6:
		if out.size() >= n:
			break
		var a := rng.randf_range(-PI, PI)
		var r := sqrt(rng.randf()) * (edge(i, a) - inside)
		var q := Vector2(cos(a), sin(a)) * r
		if absf(q.x) < 5.0 and q.y < 0.0 or keep.any(func(o): return q.distance_to(Vector2(o[0], o[1])) < o[2]):
			continue
		var y := ground(i, c.x + q.x, c.z + q.y)
		if y < top:
			out.append(Vector3(c.x + q.x, y - 0.05, c.z + q.y))
	return out


func _plants(i: int, seed_: int, palms: int, trees: int, bushes: int, keep := [], top := 1.0e6) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for l in [["palm_a", palms, 9.0, 2.2, 3.1], ["palm_b", palms / 2, 9.0, 2.2, 3.0], ["tree_lo", trees, 45.0, 2.4, 3.6], ["bush", bushes, 28.0, 0.9, 1.7]]:
		var xf := _spots(i, l[1], l[2], rng, keep, top).map(func(p: Vector3) -> Transform3D: return fr.coast._xf(p, rng.randf() * TAU, rng.randf_range(l[3], l[4])))
		if not xf.is_empty():
			fr.coast._mm_glb("res://assets/world/props/%s.glb" % l[0], xf, 260.0 if l[0] != "bush" else 90.0)


func _rocks(i: int, n: int, inside: float, seed_: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var sm := SphereMesh.new()
	sm.radial_segments = 9
	sm.rings = 5
	var xf := _spots(i, n, inside, rng).map(func(p: Vector3) -> Transform3D: return Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())).scaled(Vector3(rng.randf_range(0.7, 1.4), rng.randf_range(0.5, 0.9), rng.randf_range(0.7, 1.3)) * rng.randf_range(0.5, 1.0) * size), p))
	fr.coast._mm_mesh(sm, Beast.tex_mat("rock", 2.7, Color(1.5, 1.55, 2.1), 0.95, false), xf, 260.0)


# ---------------------------------------------------------------- SHERU CRUISE TERMINAL (Harbour's south quay)
func _terminal() -> void:
	var c = fr.coast
	var stone := Color(0.72, 0.72, 0.74)
	c._solid(QUAY + Vector3(0, -0.6, QUAY_LEN / 2), Vector3(14, 2.6, QUAY_LEN), stone)
	c._solid(QUAY + Vector3(0, 0.35, -2.2), Vector3(14, 0.3, 5.2), stone, null, Vector3(-0.12, 0, 0))   # ramp up from the quay
	for s in [-6.8, 6.8]:   # bollards + edge line
		c._vis(QUAY + Vector3(s, 0.72, QUAY_LEN / 2), Vector3(0.3, 0.05, QUAY_LEN), Color(1, 0.8, 0.2))
		for k in 12:
			c._vis(QUAY + Vector3(s * 0.94, 1.0, 10 + k * 16.0), Vector3(0.5, 0.7, 0.5), Color(0.1, 0.1, 0.12))
	for k in 9:   # lamps down the west side
		c._vis(QUAY + Vector3(-6.0, 3.2, 14 + k * 20.0), Vector3(0.18, 5.0, 0.18), Color(0.15, 0.16, 0.2))
		Beast.part(self, Beast.box(Vector3(0.9, 0.2, 0.4)), Color.WHITE, QUAY + Vector3(-5.7, 5.7, 14 + k * 20.0)).material_override = c._glow_mat(Color(1, 0.88, 0.6), 1.6)
	# the hall: white wings, glass front, gold name
	var h := QUAY + Vector3(-34, 0, -34)
	c._solid(h + Vector3(0, 5, 0), Vector3(46, 10, 20), Color(0.93, 0.93, 0.95))
	c._vis(h + Vector3(0, 4.2, 10.1), Vector3(42, 7, 0.3), Color(0.04, 0.1, 0.16), 0.08, 0.3)
	c._vis(h + Vector3(0, 10.4, 2), Vector3(52, 0.8, 28), Color(0.05, 0.1, 0.25), 0.3)
	for x in 8:
		c._vis(h + Vector3(-21 + x * 6.0, 4.2, 10.3), Vector3(0.35, 7, 0.35), Color(0.93, 0.93, 0.95))
	c._vis(h + Vector3(0, 4.2, -10.1), Vector3(42, 7, 0.3), Color(0.04, 0.1, 0.16), 0.08, 0.3)   # the city side
	for x in 8:
		c._vis(h + Vector3(-21 + x * 6.0, 4.2, -10.3), Vector3(0.35, 7, 0.35), Color(0.93, 0.93, 0.95))
	c._vis(h + Vector3(0, 1.9, -10.4), Vector3(5, 3.8, 0.3), Color(1, 0.8, 0.3), 0.3, 0.6)
	c._label("SHERU CRUISE TERMINAL", h + Vector3(0, 8.8, 10.4), 170, Color(1, 0.8, 0.3))
	c._label("SHERU CRUISE TERMINAL", h + Vector3(0, 8.8, -10.4), 170, Color(1, 0.8, 0.3), PI)
	for s in [-7.6, 7.6]:   # gate at the head of the pier
		c._solid(QUAY + Vector3(s, 3.5, -5), Vector3(1.2, 7, 1.2), Color(0.05, 0.1, 0.25))
	c._vis(QUAY + Vector3(0, 7.4, -5), Vector3(17, 1.6, 1.2), Color(0.05, 0.1, 0.25))
	c._label("SHERU SAMRAT  -  PARTY CRUISE", QUAY + Vector3(0, 7.4, -5.65), 110, Color(1, 0.85, 0.4), PI)
	var gw := QUAY + Vector3(5.2, 0, 97)   # red carpet and arch where the ship is boarded
	c._vis(gw + Vector3(-3, 0.73, 0), Vector3(6, 0.04, 3), Color(0.7, 0.05, 0.08))
	c._label("BOARD HERE", gw + Vector3(0, 3.4, 0), 120, Color(1, 0.85, 0.4), -PI / 2)


## Boats, jet skis and the ship: [kind, place, yaw].
func moorings() -> Array:
	var m := landing(0)
	return [["cruise", SHIP, PI], ["jetski", QUAY + Vector3(-10, 0, 120), PI], ["jetski", QUAY + Vector3(-10, 0, 128), PI], ["boat", QUAY + Vector3(-11, 0, 150), PI],
		["jetski", m + Vector3(5, 0, -26), 0.0], ["boat", m + Vector3(-5, 0, -26), 0.0], ["boat", landing(1) + Vector3(5, 0, -26), 0.0], ["jetski", landing(3) + Vector3(5, 0, -26), 0.0]]


# ---------------------------------------------------------------- the islands
func _hut(p: Vector3, yaw: float, wall: Color, roof: Color) -> void:
	var b := Basis(Vector3.UP, yaw)
	fr.coast._solid(p + Vector3(0, 1.5, 0), Vector3(5, 3.4, 4.2), wall, null, Vector3(0, yaw, 0))
	var pr := PrismMesh.new()
	pr.size = Vector3(6.4, 2.2, 5.8)
	Beast.part(self, pr, roof, p + Vector3(0, 4.2, 0), Vector3.ONE, Vector3(0, yaw, 0), 0.95)
	Beast.part(self, Beast.box(Vector3(1.1, 2.1, 0.1)), roof.darkened(0.5), p + b * Vector3(0, 0.95, 2.12), Vector3.ONE, Vector3(0, yaw, 0))
	for x in [-1.6, 1.6]:
		Beast.part(self, Beast.box(Vector3(0.8, 0.8, 0.1)), Color(0.95, 0.75, 0.35), p + b * Vector3(x, 1.7, 2.12), Vector3.ONE, Vector3(0, yaw, 0))


func _on(i: int, x: float, z: float) -> Vector3:
	var c: Vector3 = ISLES[i][0]
	return Vector3(c.x + x, ground(i, c.x + x, c.z + z), c.z + z)


## Beach club: stage, dance floor, bar huts, umbrellas and loungers along the south beach, bonfire.
func _masti(c: Vector3) -> void:
	var keep := [[0, -60, 34], [0, 60, 24], [-60, 0, 14], [60, 0, 14]]
	_plants(0, 5, 70, 10, 50, keep)
	var y := ground(0, c.x, c.z - 60)
	party(self, c + Vector3(0, y + 0.06, -60), 0.0, "MASTI TAPU BEACH PARTY!", 9.0)
	_hut(_on(0, -60, 0), 0.6, Color(0.9, 0.5, 0.25), Color(0.62, 0.46, 0.24))
	_hut(_on(0, 60, 0), -0.6, Color(0.15, 0.55, 0.65), Color(0.62, 0.46, 0.24))
	var canopy := CylinderMesh.new()
	canopy.top_radius = 0.05
	canopy.bottom_radius = 1.8
	canopy.height = 0.7
	canopy.radial_segments = 10
	canopy.rings = 1
	var cans := [[], []]
	var poles := []
	var beds := []
	for k in 26:
		var a := PI * 0.12 + k * PI * 0.76 / 25.0
		var r := edge(0, a) - 15.0
		var p := _on(0, cos(a) * r, sin(a) * r)
		cans[k % 2].append(fr.coast._xf(p + Vector3(0, 2.6, 0)))
		poles.append(fr.coast._xf(p + Vector3(0, 1.3, 0)))
		beds.append(fr.coast._xf(p + Vector3(cos(a + PI / 2), 0, sin(a + PI / 2)) * 1.3, PI / 2 - a, 1.0))
	fr.coast._mm_mesh(canopy, Beast.mat(Color(0.95, 0.3, 0.3), 0.7), cans[0], 200.0)
	fr.coast._mm_mesh(canopy, Beast.mat(Color(1, 0.8, 0.2), 0.7), cans[1], 200.0)
	fr.coast._mm_mesh(Beast.box(Vector3(0.08, 2.6, 0.08)), Beast.mat(Color(0.9, 0.9, 0.9), 0.5), poles, 160.0)
	fr.coast._mm_glb("res://assets/world/interior/lounge_chair.glb", fr.coast._scaled(beds, "res://assets/world/interior/lounge_chair.glb", 1.9), 120.0)
	_fire(_on(0, 0, 60), 1.0)


## Jungle hill and the old king's chest (once per save).
func _khazana(_c: Vector3) -> void:
	_plants(1, 11, 60, 110, 90)
	_rocks(1, 60, 6.0, 12, 2.2)
	var p := _on(1, 60, 40)   # on the summit
	_chest = Node3D.new()
	_chest.position = p
	add_child(_chest)
	Beast.part(_chest, Beast.box(Vector3(1.8, 0.9, 1.1)), Color(0.36, 0.2, 0.1), Vector3(0, 0.45, 0))
	Beast.part(_chest, Beast.box(Vector3(1.9, 0.5, 1.2)), Color(0.42, 0.24, 0.12), Vector3(0, 1.1, -0.3), Vector3.ONE, Vector3(-0.7, 0, 0))
	Beast.part(_chest, Beast.box(Vector3(1.6, 0.25, 0.9)), Color(1, 0.78, 0.2), Vector3(0, 0.9, 0), Vector3.ONE, Vector3.ZERO, 0.25, 0.9)
	fr.coast._label("RAJA KA KHAZANA", p + Vector3(0, 3.4, 0), 90, Color(1, 0.85, 0.35), PI)


func _machhi(_c: Vector3) -> void:
	_plants(2, 21, 46, 26, 60, [[0, -40, 26], [-45, -10, 12], [45, -10, 12], [-30, 35, 12], [28, 28, 12], [0, 62, 12]])
	var cols := [Color(0.72, 0.56, 0.4), Color(0.35, 0.55, 0.6), Color(0.75, 0.42, 0.35), Color(0.6, 0.6, 0.45), Color(0.8, 0.7, 0.5), Color(0.45, 0.5, 0.65)]
	var spots := [[-45, -10], [45, -10], [-30, 35], [28, 28], [0, 62], [-14, -46]]
	for k in spots.size():
		_hut(_on(2, spots[k][0], spots[k][1]), atan2(-spots[k][0], -spots[k][1]), cols[k], Color(0.5, 0.38, 0.22))
	for k in 4:   # drying racks with nets
		var p := _on(2, 14 + k * 5.0, -52)
		fr.coast._vis(p + Vector3(0, 1.0, 0), Vector3(0.12, 2.2, 0.12), Color(0.35, 0.22, 0.12))
		fr.coast._vis(p + Vector3(2.5, 1.9, 0), Vector3(5, 0.08, 0.08), Color(0.35, 0.22, 0.12))
		fr.coast._vis(p + Vector3(2.5, 1.3, 0), Vector3(4.4, 1.1, 0.03), Color(0.75, 0.78, 0.7))
	var folk := Node3D.new()
	add_child(folk)
	var ds := []
	for k in [["old_lion", 6, -40, 2.4], ["jackal", -5, -36, 0.6], ["hyena", 22, -46, 3.0]]:
		var g := Beast.glb(k[0])
		g.position = _on(2, k[1], k[2])
		g.rotation.y = k[3]
		folk.add_child(g)
		ds.append(Beast.anim(g))
	_kits.append({"node": folk, "at": _on(2, 6, -40), "half": 0.0, "name": "", "dancers": ds, "lights": [], "tiles": null, "clips": ["idle_casual", "stand", "wave"]})
	_fire(_on(2, 0, 0), 0.7)


## The fire mountain: lava light and smoke from the crater, black rocks, palms only on the shore.
func _jwala(_c: Vector3) -> void:
	_plants(3, 31, 90, 20, 60, [], 9.0)
	_rocks(3, 130, 8.0, 32, 3.4)
	var p := _on(3, 20, 30)
	var lava := CylinderMesh.new()
	lava.top_radius = 17.0
	lava.bottom_radius = 17.0
	lava.height = 0.5
	lava.radial_segments = 24
	var l := Beast.part(self, lava, Color.WHITE, p + Vector3(0, 9, 0))
	l.material_override = fr.coast._glow_mat(Color(1.0, 0.32, 0.05), 3.0)
	var s: CPUParticles3D = load("res://scripts/car.gd").tyre_smoke(10.0, 4.0)
	s.amount = 30
	s.lifetime = 9.0
	s.gravity = Vector3(1.2, 1.6, 0)
	s.direction = Vector3.UP
	s.initial_velocity_min = 5.0
	s.initial_velocity_max = 8.0
	s.scale_amount_min = 9.0
	s.scale_amount_max = 15.0
	s.local_coords = false
	s.position = p + Vector3(0, 12, 0)
	s.emitting = false
	s.visibility_aabb = AABB(Vector3(-60, -10, -60), Vector3(120, 160, 120))
	add_child(s)
	_crater = [s, l]


func _chattaan(_c: Vector3) -> void:
	_plants(4, 41, 14, 0, 26)
	_rocks(4, 90, 3.0, 42, 4.0)
	var old = fr.coast._beam   # coast turns one lamp; this one is turned here
	fr.coast._lighthouse(_on(4, 10, 15) - Vector3(0, 0.6, 0))
	_lamp = fr.coast._beam
	fr.coast._beam = old


var _lamp: Node3D


func _fire(p: Vector3, k: float) -> void:
	for a in 5:
		Beast.part(self, Beast.box(Vector3(0.22, 0.22, 2.0) * k), Color(0.25, 0.14, 0.07), p + Vector3(0, 0.3, 0), Vector3.ONE, Vector3(0.5, a * TAU / 5.0, 0))
	var f := CPUParticles3D.new()
	f.amount = 26
	f.lifetime = 0.8
	f.direction = Vector3.UP
	f.spread = 14.0
	f.gravity = Vector3(0, 2.0, 0)
	f.initial_velocity_min = 1.2 * k
	f.initial_velocity_max = 2.4 * k
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 0.5 * k
	f.scale_amount_min = 0.5 * k
	f.scale_amount_max = 1.0 * k
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load("res://scripts/car_fx.gd").CarFx._soft_dot()
	q.material = m
	f.mesh = q
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 0.8, 0.3, 0.9), Color(1, 0.25, 0.05, 0.0)])
	f.color_ramp = g
	f.position = p + Vector3(0, 0.4, 0)
	f.visibility_range_end = 220.0
	add_child(f)


# ---------------------------------------------------------------- parties
## DJ stage, lit dance floor and a crowd at `p` in `parent` (the crowd looks at the stage, which stands towards -z).
func party(parent: Node3D, p: Vector3, yaw: float, title: String, half: float) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = yaw
	parent.add_child(n)
	var tiles := MultiMesh.new()
	tiles.transform_format = MultiMesh.TRANSFORM_3D
	tiles.use_colors = true
	tiles.mesh = Beast.box(Vector3(1.9, 0.06, 1.9))
	tiles.instance_count = 36
	for k in 36:
		tiles.set_instance_transform(k, Transform3D(Basis(), Vector3(-5.0 + (k % 6) * 2.0, 0.03, -5.0 + (k / 6) * 2.0)))
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.vertex_color_use_as_albedo = true
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = tiles
	mmi.material_override = tm
	n.add_child(mmi)
	Beast.part(n, Beast.box(Vector3(9, 0.8, 3.4)), Color(0.05, 0.05, 0.08), Vector3(0, 0.4, -8.2))
	Beast.part(n, Beast.box(Vector3(3.4, 1.1, 0.9)), Color(0.1, 0.1, 0.14), Vector3(0, 1.35, -7.6), Vector3.ONE, Vector3.ZERO, 0.3, 0.5)
	for x in [-3.6, 3.6]:
		Beast.part(n, Beast.box(Vector3(1.3, 2.6, 1.2)), Color(0.02, 0.02, 0.03), Vector3(x, 2.1, -8.2))
	for x in [-4.8, 4.8]:
		Beast.part(n, Beast.box(Vector3(0.2, 5.4, 0.2)), Color(0.75, 0.76, 0.8), Vector3(x, 2.7, -9.4), Vector3.ONE, Vector3.ZERO, 0.3, 0.8)
	Beast.part(n, Beast.box(Vector3(9.8, 0.25, 0.25)), Color(0.75, 0.76, 0.8), Vector3(0, 5.3, -9.4), Vector3.ONE, Vector3.ZERO, 0.3, 0.8)
	var lb := Label3D.new()
	lb.text = "DJ SHERU"
	lb.font_size = 170
	lb.modulate = Color(1, 0.4, 0.9)
	lb.outline_size = 16
	lb.position = Vector3(0, 4.4, -9.2)
	lb.visibility_range_end = 120.0
	n.add_child(lb)
	var crowd := Node3D.new()
	n.add_child(crowd)
	var ds := []
	var kinds := ["leopard", "jackal", "hyena", "rhino", "leopard", "jackal", "hyena", "leopard", "jackal", "hyena"]
	for k in kinds.size():
		var g := Beast.glb(kinds[k])
		g.position = Vector3(-4.6 + (k % 4) * 3.0 + (k / 4) * 0.8, 0.06, -3.6 + (k / 4) * 3.6)
		g.rotation.y = randf_range(-0.6, 0.6)
		crowd.add_child(g)
		ds.append(Beast.anim(g))
	var dj := Beast.glb("jackal")
	dj.position = Vector3(0, 0.8, -8.6)
	dj.rotation.y = PI
	crowd.add_child(dj)
	ds.append(Beast.anim(dj))
	var lights := []
	for k in 2:
		var o := OmniLight3D.new()
		o.position = Vector3(-4 + k * 8, 4.6, -2)
		o.omni_range = 13.0
		o.light_energy = 1.5
		crowd.add_child(o)
		lights.append(o)
	_kits.append({"node": n, "crowd": crowd, "half": half, "name": title, "dancers": ds, "lights": lights, "tiles": tiles, "clips": DANCE})


var _in := ""       # the party Sheru is at


## Every frame. Returns the name of the party Sheru stands in ("" = none).
func tick(delta: float, p: Vector3) -> String:
	_t += delta
	if _lamp:
		_lamp.rotation.y = _t * 0.5
	if not _crater.is_empty():
		_crater[0].emitting = p.distance_to(_crater[0].global_position) < 900.0 and Game.saver < 2
	var now := ""
	for kit in _kits:
		var n: Node3D = kit["node"]
		var at_: Vector3 = kit.get("at", n.global_position)
		var near := p.distance_to(at_) < 95.0
		(kit.get("crowd", n) as Node3D).visible = near
		if not near:
			continue
		for ap: AnimationPlayer in kit["dancers"]:
			if ap and not ap.is_playing():
				ap.play(kit["clips"][randi() % kit["clips"].size()], 0.2)
				ap.speed_scale = randf_range(0.9, 1.3)
		for k in kit["lights"].size():
			(kit["lights"][k] as OmniLight3D).light_color = Color.from_hsv(fmod(_t * 0.3 + k * 0.5, 1.0), 0.85, 1.0)
		if kit["tiles"] and Engine.get_process_frames() % 6 == 0:   # slow colour waves, never a flash
			for k in 36:
				kit["tiles"].set_instance_color(k, Color.from_hsv(fmod((k % 6 + k / 6) * 0.09 + _t * 0.12, 1.0), 0.75, 0.85))
		var q := n.to_local(p)
		var pad := 1.5 if _in == kit["name"] else 0.0
		if kit["half"] > 0.0 and absf(q.x) < kit["half"] + pad and absf(q.z) < kit["half"] + pad and absf(q.y) < 4.0:
			now = kit["name"]
	_in = now
	if now != "":
		_fire_t -= delta
		if _fire_t <= 0.0:
			_fire_t = 2.2
			_rocket(p + Vector3(randf_range(-35, 35), randf_range(30, 48), randf_range(-60, -25)))
	return now


func _rocket(at_: Vector3) -> void:
	var f := CPUParticles3D.new()
	f.one_shot = true
	f.explosiveness = 1.0
	f.amount = 70
	f.lifetime = 1.6
	f.spread = 180.0
	f.initial_velocity_min = 9.0
	f.initial_velocity_max = 13.0
	f.damping_min = 4.0
	f.damping_max = 6.0
	f.gravity = Vector3(0, -3.0, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load("res://scripts/car_fx.gd").CarFx._soft_dot()
	q.material = m
	f.mesh = q
	var col := Color.from_hsv(randf(), 0.7, 1.0)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(col.lightened(0.5), 1.0), Color(col, 0.0)])
	f.color_ramp = g
	add_child(f)
	f.global_position = at_
	f.emitting = true
	get_tree().create_timer(2.0).timeout.connect(f.queue_free)


## On foot near the chest: the treasure, once per save.
func treasure(p: Vector3) -> void:
	if _chest and _chest.global_position.distance_to(p) < 3.5 and not Game.roam_done.has("khazana"):
		Game.roam_done.append("khazana")
		fr.money += 500000
		fr.controls.banner("RAJA KA KHAZANA!", "₹5,00,000 of the old king's gold", 4.0)
		Audio.sfx("coin", 0.0)
		Game.save_game()
