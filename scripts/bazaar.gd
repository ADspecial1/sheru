extends Node3D
## G22 part 1: GHANTA GHAR CHOWK, the Old City clock-tower square on the west outskirts (between the city outer road at
## x -300 and the villas at x -365). Laal-patthar arcades with arches on all four sides, a gate to the road (east) and
## one to MASALA GALI (the spice lane, south), PATANG WALA (the kite shop) in the north arcade.
## Phone: static parts are merged per material (one mesh each, ~10 draw calls); spice heaps, kites and cloth are one
## coloured MultiMesh each; plus 5 desi-kit props and the Label3D signs. `--demo=bazaar`: street-level + aerial stills.

const C := Vector3(-330, 0, 200)
const H := 18.0      # plaza half size
const BAY := 3.6     # arch bay: 0.6 pillar + 3.0 opening
const DEEP := 4.0    # arcade depth
const SPICE := [Color(0.75, 0.08, 0.05), Color(0.95, 0.7, 0.1), Color(0.9, 0.4, 0.08), Color(0.45, 0.25, 0.12),
	Color(0.35, 0.5, 0.15), Color(0.5, 0.1, 0.12)]   # lal mirch, haldi, kesar, jeera, elaichi, kokum
const CLOTH := [Color(0.85, 0.15, 0.2), Color(0.95, 0.6, 0.1), Color(0.15, 0.45, 0.75), Color(0.2, 0.6, 0.35), Color(0.9, 0.85, 0.75), Color(0.6, 0.2, 0.6)]

var _parts := {}     # material key -> [[Mesh, Transform3D], ...]
var _mm := {"heap": [], "kite": [], "cloth": [], "sack": [], "bulb": []}   # -> [[Transform3D, Color], ...]
var _body := StaticBody3D.new()
var _arch_s: ArrayMesh
var _demo_t := -1.0
var _cam: Camera3D
var _fr: Node3D
var _keepers: Array = []   # [{node, ap, label, name, lines, i, t}]: shopkeepers who call out when Sheru is near
var _bell: Node3D          # HAVELI GALI mandir bell: rings + swings when Sheru walks under it
var _bell_cd := 0.0
var _swing := 0.0


func setup(fr: Node3D) -> void:
	_fr = fr
	position = C
	add_child(_body)
	_arch_s = _arch(3.0, 3.2, 5.2, 0.6)
	_tower()
	for s in 4:   # N, W, S, E: local -z of each side frame points out of the square
		var yaw := PI / 2 * s
		var f := Transform3D(Basis(Vector3.UP, yaw), Basis(Vector3.UP, yaw) * Vector3(0, 0, -H))
		_arcade(f, s)
	_lane()
	_haveli_gali()
	_kites()
	_finish()
	Desi.place(self, "chai", Vector3(-11, 0, 9), PI / 4)
	Desi.place(self, "panipuri", Vector3(11, 0, -9), -PI / 2)
	Desi.place(self, "paan", Vector3(-12, 0, -11), PI)
	Desi.place(self, "fruit", Vector3(10, 0, 11), 0.0)
	Desi.place(self, "dhol", Vector3(3.5, 1.0, 3.5), 0.6)
	_keeper("hyena", Vector3(-1.8, 0, -H - 2.6), 0.0, "PATANG WALA", ["Patang lo, patang! Sankranti special!",
		"Manjha ekdum dhaardaar hai, Sheru bhai!", "Pech ladaoge? Bolo... KAATA HAI!", "Ek charkhi free, sirf aapke liye."])
	_keeper("bhalu", Vector3(-2.4, 0, H + DEEP + 5.6), PI / 2, "MASALA WALA", ["Asli Kashmiri lal mirch, bhai!",
		"Haldi, jeera, garam masala, sab taaza!", "Sungh ke dekho, Sheru bhai!", "Ek chutki chakh lo, paisa baad mein."])
	_sign("GHANTA GHAR CHOWK", "घंटा घर चौक", Vector3(H + DEEP + 0.1, 7.6, 0), PI / 2, Color(1, 0.85, 0.4))
	_sign("MASALA GALI", "मसाला गली", Vector3(0, 7.6, H - 0.1), PI, Color(1, 0.55, 0.15))
	_sign("HAVELI GALI", "हवेली गली", Vector3(0, 7.9, GZ + 2.35), PI, Color(1, 0.8, 0.5))
	_sign("PATANG WALA", "पतंग वाला", Vector3(0, 6.2, -H + 0.45), 0.0, Color(0.4, 0.85, 1))


# ---------------------------------------------------------------- building blocks
func _box(key: String, size: Vector3, t: Transform3D, solid := false) -> void:
	_put(key, Beast.box(size), t)
	if solid:
		_shape(size, t)


func _shape(size: Vector3, t: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.transform = t
	_body.add_child(cs)


func _put(key: String, mesh: Mesh, t: Transform3D) -> void:
	_parts.get_or_add(key, []).append([mesh, t])


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## Arch panel: a wall from `spring` to `top`, depth t (z), with a semicircular opening w wide (local x, centred).
static func _arch(w: float, spring: float, top: float, t: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := w * 0.5
	var n := 12
	var v := func(p: Vector2, z: float) -> Vector3: return Vector3(p.x, p.y, z)
	for i in n:
		var p0 := Vector2(r * cos(PI * i / n), spring + r * sin(PI * i / n))
		var p1 := Vector2(r * cos(PI * (i + 1) / n), spring + r * sin(PI * (i + 1) / n))
		var q0 := Vector2(p0.x, top)
		var q1 := Vector2(p1.x, top)
		_quad(st, v.call(p0, t / 2), v.call(p1, t / 2), v.call(q1, t / 2), v.call(q0, t / 2))        # front
		_quad(st, v.call(q0, -t / 2), v.call(q1, -t / 2), v.call(p1, -t / 2), v.call(p0, -t / 2))    # back
		_quad(st, v.call(p0, -t / 2), v.call(p1, -t / 2), v.call(p1, t / 2), v.call(p0, t / 2))      # soffit
	st.generate_normals()
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for p in [a, c, b, a, d, c]:   # Godot front faces: clockwise seen from outside
		st.add_vertex(p)


# ---------------------------------------------------------------- clock tower
func _tower() -> void:
	_box("pave", Vector3(2 * (H + DEEP), 0.1, 2 * (H + DEEP)), _at(0, 0.05, 0))   # square + arcade floors
	_box("stone", Vector3(8, 0.4, 8), _at(0, 0.2, 0), true)
	_box("stone", Vector3(7, 0.6, 7), _at(0, 0.7, 0), true)
	_box("brick", Vector3(4.6, 6, 4.6), _at(0, 4, 0), true)
	_box("stone", Vector3(5.0, 0.4, 5.0), _at(0, 7.2, 0))
	_box("haldi", Vector3(3.8, 6, 3.8), _at(0, 10.4, 0))
	_box("stone", Vector3(4.4, 0.35, 4.4), _at(0, 13.5, 0))
	_box("cream", Vector3(4.2, 3.6, 4.2), _at(0, 15.5, 0))
	_box("stone", Vector3(4.8, 0.4, 4.8), _at(0, 17.5, 0))
	var disc := CylinderMesh.new()
	disc.top_radius = 1.35
	disc.bottom_radius = 1.35
	disc.height = 0.1
	disc.radial_segments = 24
	var rim := CylinderMesh.new()
	rim.top_radius = 1.6
	rim.bottom_radius = 1.6
	rim.height = 0.08
	rim.radial_segments = 24
	for s in 4:   # a face on every side, showing 10:10
		var f := Transform3D(Basis(Vector3.UP, PI / 2 * s), Vector3(0, 15.5, 0))
		_put("stone", rim, f * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, 2.12)))
		_put("face", disc, f * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, 2.18)))
		for h: Array in [[0.75, -0.9], [1.15, 0.95]]:   # [length, angle]
			var b := Basis(Vector3.BACK, h[1])
			_put("dark", Beast.box(Vector3(0.1, h[0], 0.04)), f * Transform3D(b, b * Vector3(0, h[0] / 2, 0) + Vector3(0, 0, 2.25)))
	for x in [-1.6, 1.6]:   # chhatri on top: 4 pillars, slab, dome, gold finial
		for z in [-1.6, 1.6]:
			_box("stone", Vector3(0.3, 2.4, 0.3), _at(x, 18.9, z))
	_box("stone", Vector3(4.0, 0.3, 4.0), _at(0, 20.25, 0))
	var dome := SphereMesh.new()
	dome.radius = 1.8
	dome.height = 1.8
	dome.is_hemisphere = true
	_put("cream", dome, _at(0, 20.4, 0))
	var fin := SphereMesh.new()
	fin.radius = 0.25
	fin.height = 0.5
	_put("gold", fin, _at(0, 22.4, 0))
	_box("gold", Vector3(0.08, 1.0, 0.08), _at(0, 22.6, 0))


# ---------------------------------------------------------------- arcades + gates
## One side: 10 arch bays (pillars at z 0, back wall at z -DEEP), an upper haveli storey with jharokha windows.
## Side 0 (north) holds the kite shop (bays 3-6); side 2 (south) and 3 (east) have a gate in bays 4-5.
func _arcade(f: Transform3D, side: int) -> void:
	var gate := side == 2 or side == 3
	for i in 11:   # pillars
		var x := -H + i * BAY
		if gate and absf(x) < 0.1:
			continue
		_box("stone", Vector3(0.6, 3.2, 0.6), f * _at(x, 1.6, 0), true)
	for i in 10:
		var x := -H + BAY * (i + 0.5)
		if gate and (i == 4 or i == 5):
			continue
		_put("arch", _arch_s, f * _at(x, 0, 0))
		_shape(Vector3(3.0, 2.0, 0.6), f * _at(x, 4.2, 0))   # arch panel: solid above the opening
		_box("cream", Vector3(BAY, 3.6, 0.3), f * _at(x, 7.4, -1.0))   # upper storey front, set back over a terrace
		_box("dark", Vector3(1.1, 1.6, 0.05), f * _at(x, 7.3, -0.83))   # window
		_box("stone", Vector3(1.6, 0.15, 0.7), f * _at(x, 6.45, -0.6))  # jharokha sill + hood
		_box("stone", Vector3(1.6, 0.15, 0.7), f * _at(x, 8.2, -0.6))
		if side == 0 and i >= 3 and i <= 6:
			continue   # the kite shop dresses its own bays
		_mm["cloth"].append([f * Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(x, 3.0, -0.6)), CLOTH[(i + side) % CLOTH.size()]])
		_box("wood", Vector3(2.6, 1.8, 0.4), f * _at(x, 0.9, -DEEP + 0.35))   # shop shelf on the back wall
		for k in 3:   # goods on the shelf (bolts of cloth, brass, sacks): coloured boxes
			_mm["sack"].append([f * Transform3D(Basis.IDENTITY.scaled(Vector3(0.7, 0.35, 0.35)), Vector3(x - 0.8 + k * 0.8, 1.95, -DEEP + 0.4)), CLOTH[(i * 3 + k) % CLOTH.size()]])
	for seg: Vector2 in ([Vector2(-H, -3.2), Vector2(3.2, H)] if gate else [Vector2(-H, H)]):   # gates cut the run in two
		var L := seg.y - seg.x
		var cx := (seg.x + seg.y) / 2
		_box("stone", Vector3(L, 0.3, DEEP + 0.4), f * _at(cx, 5.35, -DEEP / 2 + 0.2))   # arcade roof / terrace floor
		_box("stone", Vector3(L, 0.5, 0.25), f * _at(cx, 5.75, 0.05))                     # terrace parapet
		_box("cream", Vector3(L, 9.3, 0.4), f * _at(cx, 4.65, -DEEP - 0.2), true)         # back wall
		_box("stone", Vector3(L, 0.3, 3.4), f * _at(cx, 9.35, -2.5))                       # top roof
	_box("cream", Vector3(DEEP + 0.4, 9.5, DEEP + 0.4), f * _at(-H - DEEP / 2 - 0.2, 4.75, -DEEP / 2 - 0.2), true)   # corner tower
	_box("stone", Vector3(DEEP + 1.0, 0.4, DEEP + 1.0), f * _at(-H - DEEP / 2 - 0.2, 9.7, -DEEP / 2 - 0.2))
	if gate:   # darwaza: two piers, a big arch, a parapet + crown
		for x in [-2.0 - 0.6, 2.0 + 0.6]:
			_box("stone", Vector3(1.2, 9.0, DEEP + 0.6), f * _at(x, 4.5, -DEEP / 2), true)
		var big := _arch(4.0, 5.0, 8.6, DEEP + 0.6)
		_put("arch", big, f * _at(0, 0, -DEEP / 2))
		_shape(Vector3(4.0, 3.6, DEEP + 0.6), f * _at(0, 6.8, -DEEP / 2))
		_box("stone", Vector3(6.6, 0.6, DEEP + 1.0), f * _at(0, 9.3, -DEEP / 2))
		var crown := SphereMesh.new()
		crown.radius = 1.3
		crown.height = 1.3
		crown.is_hemisphere = true
		_put("cream", crown, f * _at(0, 9.6, -DEEP / 2))


# ---------------------------------------------------------------- MASALA GALI (south)
func _lane() -> void:
	var z0 := H + DEEP
	_box("pave", Vector3(7, 0.1, 30), _at(0, 0.05, z0 + 15))
	var tints := ["haldi", "pink", "cream", "blue", "haldi", "pink"]
	for sgn in [-1.0, 1.0]:
		for i in 5:
			var z := z0 + 3.0 + i * 5.6
			var h := 6.0 + float((i * 7 + int(sgn + 1)) % 4)
			var tint: String = tints[(i + int(sgn + 1)) % tints.size()]
			_box(tint, Vector3(6, h, 5.4), _at(sgn * 6.5, h / 2, z), true)
			_box("dark", Vector3(0.05, 2.4, 3.0), _at(sgn * 3.48, 1.3, z))           # open shop front
			_box("stone", Vector3(0.9, 0.15, 5.4), _at(sgn * 3.1, 3.2, z))           # chhajja
			_box("dark", Vector3(0.05, 1.3, 1.0), _at(sgn * 3.48, 4.6, z - 1.2))     # upper windows
			_box("dark", Vector3(0.05, 1.3, 1.0), _at(sgn * 3.48, 4.6, z + 1.2))
			_mm["cloth"].append([Transform3D(Basis(Vector3.FORWARD, -0.4 * sgn).rotated(Vector3.UP, PI / 2), Vector3(sgn * 2.6, 2.7, z)), CLOTH[(i * 2 + int(sgn + 1)) % CLOTH.size()]])
			_box("wood", Vector3(1.0, 0.8, 3.4), _at(sgn * 2.4, 0.4, z))            # spice table
			for k in 6:   # heaps of masala, two rows of three
				var hp := Vector3(sgn * (2.15 + (k / 3) * 0.5), 0.8, z - 1.1 + (k % 3) * 1.1)
				_mm["heap"].append([Transform3D(Basis.IDENTITY, hp + Vector3(0, 0.2, 0)), SPICE[(k + i) % SPICE.size()]])
			for k in 2:   # open sacks on the ground
				_mm["sack"].append([Transform3D(Basis.IDENTITY.scaled(Vector3(0.55, 0.7, 0.55)), Vector3(sgn * 1.5, 0.35, z - 0.8 + k * 1.6)), Color(0.72, 0.6, 0.42)])
				_mm["heap"].append([Transform3D(Basis.IDENTITY.scaled(Vector3(0.8, 0.5, 0.8)), Vector3(sgn * 1.5, 0.8, z - 0.8 + k * 1.6)), SPICE[(k + i * 2 + 1) % SPICE.size()]])
	for i in 4:   # cloth canopies strung across the lane
		_mm["cloth"].append([Transform3D(Basis.IDENTITY.scaled(Vector3(2.3, 1, 1.4)), Vector3(0, 6.0 + (i % 2) * 0.4, z0 + 5 + i * 7)), CLOTH[(i + 2) % CLOTH.size()]])


# ---------------------------------------------------------------- HAVELI GALI (G22 part 2: south of MASALA GALI)
const GZ := 66.5   # lane start: across the z 260 city road from MASALA GALI's end, ends before the z 300 road (world)
const GW := 2.2               # half lane width (4.4 m: a running jump clears it, Sheru carries ~6 m)

## 2 havelis a side, 9 m each (carved door, 2 jharokhas, flat roof at 7.0 / 7.8 m: a 0.8 m step Sheru can jump), a
## plank bridge across the lane, an outside stair up the back of the west havelis, string lights, a mandir at the end.
func _haveli_gali() -> void:
	_box("pave", Vector3(2 * GW, 0.1, 27), _at(0, 0.05, GZ + 13.5))
	for s: Array in [[-1.0, 0, 7.0, "haldi"], [-1.0, 1, 7.8, "pink"], [1.0, 0, 7.0, "blue"], [1.0, 1, 7.8, "cream"]]:
		var sgn: float = s[0]
		var z: float = GZ + 5.0 + s[1] * 9.0   # haveli centre, 9 m long, 7 m deep
		var h: float = s[2]
		var cx := sgn * (GW + 3.5)
		_box(s[3], Vector3(7, h, 9), _at(cx, h / 2, z), true)
		_box("stone", Vector3(7.4, 0.3, 9.2), _at(cx, h - 0.15, z))   # roof cornice (flush with the roof you run on)
		_box("stone", Vector3(7.2, 0.5, 9.2), _at(cx, 0.25, z))       # plinth
		_box("stone", Vector3(0.15, 0.2, 9), _at(sgn * (GW - 0.07), 3.0, z))   # string course between storeys
		var f := sgn * GW   # facade plane (faces the lane)
		_box("wood", Vector3(0.1, 2.6, 1.6), _at(f - sgn * 0.03, 1.3, z))   # carved door, brass studs, stone arch frame
		for k in 6:
			_box("gold", Vector3(0.06, 0.08, 0.08), _at(f - sgn * 0.09, 0.7 + (k / 2) * 0.7, z - 0.4 + (k % 2) * 0.8))
		_put("arch", _arch(1.6, 2.6, 3.4, 0.3), Transform3D(Basis(Vector3.UP, PI / 2), Vector3(f - sgn * 0.12, 0, z)))
		for dz in [-0.95, 0.95]:
			_box("stone", Vector3(0.3, 2.6, 0.3), _at(f - sgn * 0.12, 1.3, z + dz))
		for dz in [-3.0, 3.0]:   # ground-floor windows
			_box("dark", Vector3(0.05, 1.2, 0.9), _at(f - sgn * 0.02, 1.7, z + dz))
		for dz in [-3.0, 3.0]:   # jharokhas: bracketed base, carved lattice front, hood, little dome
			var zz: float = z + dz
			_box("stone", Vector3(0.9, 0.25, 2.0), _at(f - sgn * 0.45, 3.5, zz))
			for b in [-0.8, 0.8]:
				_box("stone", Vector3(0.6, 0.4, 0.15), _at(f - sgn * 0.3, 3.2, zz + b))
			_box("dark", Vector3(0.05, 1.3, 1.4), _at(f - sgn * 0.02, 4.3, zz))
			_box("wood", Vector3(0.08, 1.3, 1.8), _at(f - sgn * 0.88, 4.3, zz))
			_box("stone", Vector3(1.1, 0.15, 2.2), _at(f - sgn * 0.5, 5.05, zz))
			_put("cream", _dome(0.7), _at(f - sgn * 0.45, 5.12, zz))
		if h > 7.5:   # black water tank on the tall roofs (an obstacle to jump round)
			var tank := CylinderMesh.new()
			tank.top_radius = 0.7
			tank.bottom_radius = 0.7
			tank.height = 1.2
			tank.radial_segments = 10
			_put("dark", tank, _at(sgn * (GW + 5.2), h + 0.6, z + 3.0))
			_shape(Vector3(1.3, 1.2, 1.3), _at(sgn * (GW + 5.2), h + 0.6, z + 3.0))
		elif sgn > 0.0:   # back parapet (none on the west roof: the stair comes up there)
			_box("stone", Vector3(0.25, 0.6, 9), _at(sgn * (GW + 6.9), h + 0.3, z), true)
	_box("wood", Vector3(2 * GW + 0.8, 0.15, 1.2), _at(0, 6.925, GZ + 3.0), true)   # plank bridge between the 7.0 m roofs
	# outside stair along the back of both west havelis, up from the mandir end to a landing level with the north
	# (7.0 m) roof (step sideways onto it): 20 visible steps, one sloped collider (25 deg), a flat 3 m landing
	var sx := -(GW + 7.0) - 0.6
	for k in 20:
		var top := 7.0 * (k + 1) / 20.0
		_box("stone", Vector3(1.2, top, 15.0 / 20.0), _at(sx, top / 2, GZ + 18.5 - 15.0 * (k + 0.5) / 20.0))
	_box("stone", Vector3(1.2, 7.0, 3.0), _at(sx, 3.5, GZ + 2.0), true)   # landing (solid to the top)
	var ang := atan2(7.0, 15.0)
	var ramp := Transform3D(Basis(Vector3.RIGHT, ang), Vector3(sx, 3.5 - 0.15 / cos(ang), GZ + 11.0))
	_shape(Vector3(1.2, 0.3, Vector2(15, 7).length()), ramp)
	for c in 2:   # crates at the stair foot
		_box("wood", Vector3(0.9, 0.9, 0.9), _at(sx - 1.2, 0.45 + c * 0.9, GZ + 18.8), true)
	# string lights across the lane (warm bulbs, sagging)
	var bulbs := [Color(1, 0.85, 0.4), Color(1, 0.5, 0.15), Color(1, 0.25, 0.25), Color(0.5, 1, 0.5)]
	for r in 4:
		for b in 9:
			var x := -GW + 2 * GW * b / 8.0
			_mm["bulb"].append([_at(x, 6.0 - 0.5 * (1.0 - pow(x / GW, 2)), GZ + 4.5 + r * 4.5), bulbs[(b + r) % bulbs.size()]])
	_mandir(Vector3(0, 0, GZ + 23.0))


## Small mandir closing the lane: plinth + steps, sanctum, 4-sided shikhara + kalash, pillared porch with the bell.
func _mandir(o: Vector3) -> void:
	var at := func(x: float, y: float, z: float) -> Transform3D: return _at(o.x + x, y, o.z + z)
	_box("stone", Vector3(7, 0.6, 7), at.call(0, 0.3, 0), true)
	_box("stone", Vector3(3, 0.3, 0.8), at.call(0, 0.15, -3.9), true)
	_box("cream", Vector3(3.6, 3.2, 3.6), at.call(0, 2.2, 1.2), true)
	_box("dark", Vector3(1.2, 2.0, 0.05), at.call(0, 1.6, -0.62))
	var shikhara := CylinderMesh.new()   # 4 segments = a pyramid
	shikhara.top_radius = 0.25
	shikhara.bottom_radius = 2.3
	shikhara.height = 4.5
	shikhara.radial_segments = 4
	shikhara.rings = 1
	_put("haldi", shikhara, Transform3D(Basis(Vector3.UP, PI / 4), (at.call(0, 6.05, 1.2) as Transform3D).origin))
	var amalaka := CylinderMesh.new()
	amalaka.top_radius = 0.45
	amalaka.bottom_radius = 0.45
	amalaka.height = 0.3
	_put("stone", amalaka, at.call(0, 8.45, 1.2))
	var kalash := SphereMesh.new()
	kalash.radius = 0.25
	kalash.height = 0.5
	_put("gold", kalash, at.call(0, 8.85, 1.2))
	_box("wood", Vector3(0.05, 1.6, 0.05), at.call(0, 9.6, 1.2))
	_box("haldi", Vector3(0.02, 0.5, 0.8), at.call(0, 10.1, 1.6))   # flag
	for x in [-1.4, 1.4]:   # porch
		for z in [-2.6, -0.8]:
			_box("stone", Vector3(0.3, 2.8, 0.3), at.call(x, 2.0, z), true)
	_box("stone", Vector3(3.6, 0.25, 2.8), at.call(0, 3.52, -1.7))
	_put("cream", _dome(0.9), at.call(0, 3.64, -1.7))
	_bell = Node3D.new()   # pivot at the chain top; swings on x
	_bell.position = Vector3(o.x, 3.38, o.z - 1.7)
	add_child(_bell)
	var chain := MeshInstance3D.new()
	chain.mesh = Beast.box(Vector3(0.03, 0.42, 0.03))
	chain.position.y = -0.21
	chain.material_override = Beast.mat(Color(0.2, 0.18, 0.15), 0.6)
	var bell := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.08
	bm.bottom_radius = 0.22
	bm.height = 0.32
	bm.radial_segments = 12
	bell.mesh = bm
	bell.position.y = -0.58
	bell.material_override = Beast.mat(Color(0.95, 0.75, 0.3), 0.35, 0.8)
	for mi: MeshInstance3D in [chain, bell]:
		mi.visibility_range_end = 120.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bell.add_child(mi)


static func _dome(r: float) -> SphereMesh:
	var d := SphereMesh.new()
	d.radius = r
	d.height = r
	d.is_hemisphere = true
	d.radial_segments = 12
	d.rings = 4
	return d


# ---------------------------------------------------------------- PATANG WALA (north arcade, bays 3-6)
func _kites() -> void:
	var cols := [Color(1, 0.2, 0.3), Color(1, 0.85, 0.1), Color(0.2, 0.6, 1), Color(0.2, 0.85, 0.4), Color(1, 0.5, 0.1), Color(0.8, 0.3, 1), Color(1, 1, 1)]
	var n := 0
	for i in range(3, 7):   # a wall of kites on the back wall + a row hanging in each arch
		var x := -H + BAY * (i + 0.5)
		for r in 3:
			for c in 3:
				_mm["kite"].append([Transform3D(Basis(Vector3.BACK, PI / 4), Vector3(x - 1.0 + c * 1.0, 1.2 + r * 0.95, -H - DEEP + 0.25)), cols[n % cols.size()]])
				n += 1
		for c in 2:
			_mm["kite"].append([Transform3D(Basis(Vector3.BACK, PI / 4).rotated(Vector3.UP, 0.3 * (c - 0.5)), Vector3(x - 0.6 + c * 1.2, 3.6, -H - 0.3)), cols[(n + c) % cols.size()]])
		_box("wood", Vector3(2.6, 0.9, 0.9), _at(x, 0.45, -H - 1.6))   # counter with reels
		for k in 3:   # charkhi reels
			_mm["sack"].append([Transform3D(Basis.from_scale(Vector3(0.36, 0.3, 0.36)).rotated(Vector3.RIGHT, PI / 2), Vector3(x - 0.8 + k * 0.8, 1.05, -H - 1.6)), cols[(i + k) % cols.size()]])
	for k in 5:   # kites flying over the chowk (strings run down to the terraces)
		var at := Vector3(-12 + k * 6, 26 + (k % 3) * 4, -10 + (k % 2) * 14)
		_mm["kite"].append([Transform3D(Basis(Vector3.BACK, PI / 4).scaled(Vector3(2.2, 2.2, 1)).rotated(Vector3.UP, k * 0.7), at), cols[k % cols.size()]])
		var to := Vector3(at.x * 0.6, 5.6, -H + 0.5 if k % 2 == 0 else H - 0.5)
		var mid := (at + to) / 2
		var str_t := Transform3D(Basis.looking_at(at - to, Vector3.UP), mid)
		_put("dark", Beast.box(Vector3(0.02, 0.02, at.distance_to(to))), str_t)


# ---------------------------------------------------------------- commit
func _finish() -> void:
	var mats := {
		"pave": Beast.tex_mat("brick", 2.5, Color(0.95, 0.78, 0.62)),
		"stone": Beast.tex_mat("plaster", 3.0, Color(0.78, 0.48, 0.34), 0.9),     # laal patthar
		"brick": Beast.tex_mat("brick", 3.0),
		"arch": Beast.tex_mat("plaster", 3.0, Color(0.78, 0.48, 0.34), 0.9),   # arch panels: own mesh (no UVs, unlike the boxes)
		"cream": Beast.tex_mat("plaster", 4.0, Color(0.98, 0.93, 0.82), 0.8),
		"haldi": Beast.tex_mat("plaster", 4.0, Color(0.88, 0.7, 0.36), 0.85),
		"pink": Beast.tex_mat("plaster", 4.0, Color(0.92, 0.62, 0.62), 0.85),
		"blue": Beast.tex_mat("plaster", 4.0, Color(0.55, 0.72, 0.85), 0.85),
		"wood": Beast.tex_mat("planks", 2.0, Color(0.62, 0.45, 0.32), 0.8),
		"gold": Beast.mat(Color(0.95, 0.75, 0.3), 0.35, 0.8),
		"face": Beast.mat(Color(0.97, 0.95, 0.88), 0.5),
		"dark": Beast.mat(Color(0.08, 0.07, 0.06), 0.9),
	}
	for key: String in _parts:
		var mi := MeshInstance3D.new()
		mi.mesh = Arena.merged(_parts[key])
		mi.material_override = mats[key]
		mi.visibility_range_end = 450.0
		add_child(mi)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.28
	cone.height = 0.4
	cone.radial_segments = 8
	cone.rings = 1
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 1
	var kite := Beast.box(Vector3(0.7, 0.7, 0.02))
	var bulb := SphereMesh.new()
	bulb.radius = 0.07
	bulb.height = 0.14
	bulb.radial_segments = 6
	bulb.rings = 3
	var cloth := Beast.box(Vector3(3.0, 0.05, 1.4))
	for k: String in _mm:
		_multimesh({"heap": cone, "kite": kite, "cloth": cloth, "sack": cyl, "bulb": bulb}[k], _mm[k], k == "bulb")


func _multimesh(mesh: Mesh, items: Array, glow := false) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	if glow:   # string-light bulbs: unshaded = lit-looking day and night, no lights
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.roughness = 0.85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i][0])
		mm.set_instance_color(i, items[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.visibility_range_end = 300.0
	add_child(mi)


func _sign(en: String, hi: String, pos: Vector3, yaw: float, col: Color) -> void:
	var font: Font = load("res://assets/fonts/Teko.ttf")
	for k in 2:
		var l := Label3D.new()
		l.text = [en, hi][k]
		l.font = font
		l.font_size = [110, 85][k]
		l.modulate = col
		l.outline_modulate = Color(0.2, 0.05, 0.02)
		l.outline_size = 12
		l.position = pos + Vector3(0, -0.75 * k, 0)
		l.rotation.y = yaw
		l.visibility_range_end = 300.0
		add_child(l)


# ---------------------------------------------------------------- shopkeepers (villages.gd _npc pattern, text barks)
func _keeper(kind: String, pos: Vector3, yaw: float, nm: String, lines: Array) -> void:
	var m := Beast.glb(kind)
	if m == null:
		return
	add_child(m)
	m.position = pos
	m.rotation.y = yaw
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 40
	l.outline_size = 10
	l.width = 700.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position.y = 3.0
	l.modulate = Color(1, 0.9, 0.6)
	l.text = nm
	l.visibility_range_end = 60.0
	m.add_child(l)
	var ap := Beast.anim(m)
	if ap and ap.has_animation("idle"):
		ap.play("idle")
	_keepers.append({"node": m, "ap": ap, "label": l, "name": nm, "lines": lines, "i": -1, "t": randf() * 3.0, "yaw": yaw})


func _process(delta: float) -> void:
	var me: Vector3 = _fr.car.global_position if _fr.driving else _fr.player.global_position
	for k: Dictionary in _keepers:
		var m: Node3D = k["node"]
		var d := m.global_position.distance_to(me)
		if d > 30.0 or k.get("out", 0.0) > 0.0:   # react.gd has him
			continue
		k["t"] = float(k["t"]) - delta
		if k["t"] <= 0.0:   # next call-out every 5 s
			k["t"] = 5.0
			k["i"] = (int(k["i"]) + 1) % (k["lines"] as Array).size()
			(k["label"] as Label3D).text = "%s:\n%s" % [k["name"], k["lines"][k["i"]]]
			if k["ap"] and k["ap"].has_animation("talk"):
				k["ap"].play("talk", 0.2)
		var to: Vector3 = me - m.global_position
		var want: float = atan2(-to.x, -to.z) if d < 10.0 else float(k["yaw"])   # turn to Sheru when he is close
		m.rotation.y = lerp_angle(m.rotation.y, want, minf(1.0, delta * 4.0))
	# mandir bell: rings when Sheru walks under it (on foot), swings and settles
	_bell_cd -= delta
	_swing = move_toward(_swing, 0.0, delta * 0.4)
	_bell.rotation.x = sin(Time.get_ticks_msec() * 0.009) * 0.4 * _swing
	var under := Vector2(me.x - _bell.global_position.x, me.z - _bell.global_position.z).length() < 1.3
	if under and not _fr.driving and _bell_cd <= 0.0:
		_bell_cd = 2.5
		_swing = 1.0
		Audio.sfx("temple_bell", -4.0, 0.03)
		print("[bazaar] bell rings")
	if "--demo=bazaar" in Game.args():
		_demo(delta)


# ---------------------------------------------------------------- `--demo=bazaar` (no --auto needed)
## Sheru stands in the square (walkers spawn round him), 5 shots, then the big map with the GHANTA GHAR pin.
func _demo(delta: float) -> void:
	_demo_t += delta
	if _demo_t < 0.5:
		return
	if _cam == null:
		_fr.player.global_position = C + Vector3(8, 0.5, -13)
		_fr.player.reset_physics_interpolation()
		_cam = Camera3D.new()
		_cam.fov = 62
		_cam.far = 1500
		add_child(_cam)
		_cam.current = true
		_fr.controls.visible = false
	var shots := [[Vector3(34, 1.7, 2), Vector3(0, 7, 0)], [Vector3(9, 1.7, 10), Vector3(-6, 3, -10)],
		[Vector3(1.0, 1.7, 49), Vector3(0, 2.5, 20)], [Vector3(3, 1.8, -8), Vector3(-1.8, 2.0, -H - 2)],
		[Vector3(55, 60, 70), Vector3(0, 0, 8)],
		[Vector3(0.6, 1.7, GZ - 4), Vector3(0, 3.5, GZ + 16)],            # HAVELI GALI from across the road
		[Vector3(-14, 11, GZ - 4), Vector3(-5, 7, GZ + 10)],              # rooftops (Sheru on the west roof)
		[Vector3(1.5, 1.8, GZ + 14), Vector3(0, 2.6, GZ + 22)]]           # mandir porch + bell (Sheru walks under it)
	var spots := {6: Vector3(-5.5, 7.6, GZ + 5), 7: Vector3(0, 1.0, GZ + 19.5)}   # where Sheru stands for a shot
	var i := int(maxf(0.0, _demo_t - 4.0) / 2.0)   # 3.5 s for the walkers to spawn
	if i > shots.size():
		get_tree().quit()
		return
	if _demo_t < 4.0:
		return
	if i == shots.size():   # the big map
		_fr.controls.visible = true
		_fr.controls.big_map = true
		_fr.controls.map_zoom = 4.0   # close round Sheru, who stands in the chowk
		return
	if spots.has(i) and fmod(_demo_t - 4.0, 2.0) < delta:
		_fr.player.global_position = C + spots[i]
		_fr.player.reset_physics_interpolation()
	if i == 7:   # walk him under the bell
		_fr.player.global_position = C + Vector3(0, _fr.player.global_position.y - C.y, lerpf(GZ + 19.5, GZ + 21.6, fmod(_demo_t - 4.0, 2.0) / 2.0))
	if i == 6 and fmod(_demo_t, 0.5) < delta:
		print("[bazaar] rooftop: Sheru y=%.2f on floor=%s" % [_fr.player.global_position.y, _fr.player.is_on_floor()])
	_cam.position = shots[i][0]
	_cam.look_at(C + shots[i][1])
	if fmod(_demo_t, 2.0) < delta:
		var own := 0   # chowk draw calls: one per surface of its meshes, one per MultiMesh / label
		for n in find_children("*", "GeometryInstance3D", true, false):
			own += n.mesh.get_surface_count() if n is MeshInstance3D else 1
		print("[bazaar] shot %d scene draw calls %d, chowk %d" % [i, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), own])
