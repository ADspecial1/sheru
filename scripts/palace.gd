extends RefCounted
## SINGH NIWAS: the family palace estate (3 city blocks). Built in code from boxes + CC0 furniture
## (assets/world/interior, see assets/world/LICENSES.md). Walk-in on every floor; gold LIFT pads move
## between ground (y 0), first floor (y 7.4, wings) and the roof (y 13.4: helipad + infinity pool).
##
## Layout (metres, +Z = street side):
##   estate wall x -54..54, z -54..14, grand gate x -16..16 on the z=14 side (road z=20 outside)
##   front garden z -18..14: driveway, fountain, Rana + Vikrant, Shahi Garage (west), lion statue (east)
##   palace x -40..40, z -52..-18, front door x -4..4
##     grand hall x -12..12 (double height): red carpet, gold pillars, chandeliers, throne, trophies
##     west wing ground: living (front) / dining / kitchen      first floor: master bedroom / bathroom
##     east wing ground: game room + bar / aquarium / cinema    first floor: office / khazana (treasure)

const ESTATE := Rect2(-54, -54, 108, 68)
const PALACE := Rect2(-40, -52, 80, 34)
const F1 := 7.4      # first-floor walking height
const ROOF := 13.4   # roof walking height
const CREAM := Color(0.97, 0.93, 0.84)
const GOLD := Color(1, 0.78, 0.28)
const MARBLE := Color(0.86, 0.82, 0.76)
const LIFTS := [Vector3(-37, 0, -21), Vector3(37, 0, -21)]

var fr   # freeroam node (uses its _static_box / _mm helpers)
var root: Node3D
var lights: Node3D        # interior lamps: only on while Sheru is inside (phone budget)
var lift_pads: Array = []
var party: Node3D         # pool party: lights + dancers, only ticked while Sheru is near
var _dancers: Array = []  # AnimationPlayers
var _disco: Array = []
var _party_t := 0.0
var _cache := {}


func build(freeroam: Node3D) -> void:
	fr = freeroam
	root = Node3D.new()
	root.name = "SinghNiwas"
	fr.add_child(root)
	lights = Node3D.new()
	lights.visible = false
	root.add_child(lights)
	_grounds()
	_shell()
	_grand_hall()
	_west_wing()
	_east_wing()
	_first_floor()
	_roof()
	_lifts()
	_entrance()
	_pool_party()


# ---------------------------------------------------------------- helpers
func box(pos: Vector3, size: Vector3, col: Color, solid := true, rough := 0.8, metal := 0.0) -> void:
	if solid:
		var sb := StaticBody3D.new()
		sb.position = pos
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		root.add_child(sb)
		var mi := Beast.part(sb, Beast.box(size), col, Vector3.ZERO, Vector3.ONE, Vector3.ZERO, rough, metal)
		if col == MARBLE:
			mi.material_override = Beast.tex_mat("marble", 4.0, Color(1, 0.97, 0.92), 0.2)
	else:
		var mi := Beast.part(root, Beast.box(size), col, pos, Vector3.ONE, Vector3.ZERO, rough, metal)
		if col == MARBLE:
			mi.material_override = Beast.tex_mat("marble", 4.0, Color(1, 0.97, 0.92), 0.2)


## Wall from a to b (on the XZ plane) with optional door gaps [[centre_along, width], ...] up to `door_h`.
func wall(a: Vector2, b: Vector2, y0: float, h: float, gaps := [], door_h := 4.0, col := CREAM) -> void:
	var along_x := absf(a.y - b.y) < 0.01
	var lo := minf(a.x, b.x) if along_x else minf(a.y, b.y)
	var hi := maxf(a.x, b.x) if along_x else maxf(a.y, b.y)
	var fixed := a.y if along_x else a.x
	var cuts := [lo]
	for g in gaps:
		cuts.append(g[0] - g[1] / 2.0)
		cuts.append(g[0] + g[1] / 2.0)
	cuts.append(hi)
	for i in range(0, cuts.size(), 2):
		var s: float = cuts[i]
		var e: float = cuts[i + 1]
		if e - s > 0.05:
			var mid := (s + e) / 2.0
			var pos := Vector3(mid, y0 + h / 2, fixed) if along_x else Vector3(fixed, y0 + h / 2, mid)
			box(pos, Vector3(e - s, h, 0.6) if along_x else Vector3(0.6, h, e - s), col)
	for g in gaps:   # lintel above each door + gold frame
		if door_h < h:
			var lh := h - door_h
			var pos2 := Vector3(g[0], y0 + door_h + lh / 2, fixed) if along_x else Vector3(fixed, y0 + door_h + lh / 2, g[0])
			box(pos2, Vector3(g[1], lh, 0.6) if along_x else Vector3(0.6, lh, g[1]), col)
			var fp := Vector3(g[0], y0 + door_h, fixed) if along_x else Vector3(fixed, y0 + door_h, g[0])
			box(fp, Vector3(g[1] + 0.4, 0.3, 0.75) if along_x else Vector3(0.75, 0.3, g[1] + 0.4), GOLD, false, 0.3, 0.45)


## CC0 furniture piece scaled so its longest side is `size` metres, standing on `pos` (y = floor).
func furn(item: String, pos: Vector3, yaw := 0.0, size := 2.0, solid := false) -> Node3D:
	if not _cache.has(item):
		var ps: PackedScene = load("res://assets/world/interior/%s.glb" % item)
		var tmp: Node3D = ps.instantiate()
		var bb := AABB()
		var first := true
		for mi in tmp.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = fr._rel_xform(mi, tmp) * (mi as MeshInstance3D).get_aabb()
			bb = b if first else bb.merge(b)
			first = false
		tmp.free()
		_cache[item] = [ps, bb]
	var ps2: PackedScene = _cache[item][0]
	var aabb: AABB = _cache[item][1]
	var sc := size / maxf(aabb.size.x, aabb.size.z)
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	root.add_child(holder)
	var m: Node3D = ps2.instantiate()
	m.scale = Vector3.ONE * sc
	m.position = -Vector3(aabb.get_center().x, aabb.position.y, aabb.get_center().z) * sc
	holder.add_child(m)
	for gi in m.find_children("*", "GeometryInstance3D", true, false):   # furniture: only up close
		(gi as GeometryInstance3D).visibility_range_end = 60.0
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if solid:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = aabb.size * sc
		cs.shape = sh
		cs.position.y = sh.size.y / 2
		sb.add_child(cs)
		holder.add_child(sb)
	return holder


func lamp(pos: Vector3, rng := 16.0, energy := 1.0, col := Color(1, 0.85, 0.6)) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.omni_range = rng
	l.light_energy = energy
	l.light_color = col
	lights.add_child(l)


func label(text: String, pos: Vector3, size := 120, yaw := 0.0, col := GOLD) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 18
	l.modulate = col
	l.position = pos
	l.rotation.y = yaw
	root.add_child(l)


func poster(id: String, pos: Vector3, w: float, yaw := 0.0, energy := 0.6) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(w, w * 0.5)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/ui/posters/%s.png" % id)
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = energy
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = yaw
	root.add_child(mi)
	box(pos - Vector3(sin(yaw), 0, cos(yaw)) * 0.06, Vector3(w + 0.5, w * 0.5 + 0.5, 0.1) if absf(sin(yaw)) < 0.5 else Vector3(0.1, w * 0.5 + 0.5, w + 0.5), GOLD, false, 0.3, 0.45)


# ---------------------------------------------------------------- grounds
func _grounds() -> void:
	var lawn := Color(0.35, 0.62, 0.3)
	box(Vector3(0, 0.03, (ESTATE.position.y + ESTATE.end.y) / 2), Vector3(ESTATE.size.x, 0.04, ESTATE.size.y), lawn, false)
	# estate wall + grand gate (gap x -16..16)
	var x0 := ESTATE.position.x
	var x1 := ESTATE.end.x
	var z0 := ESTATE.position.y
	var z1 := ESTATE.end.y
	wall(Vector2(x0, z0), Vector2(x1, z0), 0, 3.0)
	wall(Vector2(x0, z0), Vector2(x0, z1), 0, 3.0)
	wall(Vector2(x1, z0), Vector2(x1, z1), 0, 3.0)
	wall(Vector2(x0, z1), Vector2(x1, z1), 0, 3.0, [[0.0, 32.0]], 9.0)
	for gx in [-16.6, 16.6]:   # gate pillars with gold lion caps
		box(Vector3(gx, 3.0, z1), Vector3(1.6, 6.0, 1.6), CREAM)
		Beast.part(root, Beast.sphere(0.9), GOLD, Vector3(gx, 6.6, z1), Vector3.ONE, Vector3.ZERO, 0.3, 0.45)
	label("SINGH NIWAS", Vector3(0, 6.5, z1 + 0.4), 220)
	box(Vector3(0, 5.6, z1), Vector3(34, 0.5, 0.5), GOLD, false, 0.3, 0.45)
	# driveway gate → palace door
	box(Vector3(0, 0.06, -2), Vector3(8, 0.06, 32), Color(0.75, 0.7, 0.62), false)
	# hedges + flower beds along the drive, palm rows along the garden
	var palms: Array = []
	for z in [-14.0, -6.0, 2.0]:
		for x in [-24.0, -34.0, -44.0]:   # east lawn = pool party
			palms.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * 2.6), Vector3(x, 0, z)))
	fr._mm("palm_a", palms, 120.0, root)
	var hedges: Array = []
	for z in range(-14, 10, 3):
		for x in [-5.2, 5.2]:
			hedges.append(Transform3D(Basis().scaled(Vector3.ONE * 0.9), Vector3(x, 0, z)))
	fr._mm("bush_flowers", hedges, 0.0, root)


# ---------------------------------------------------------------- palace shell
func _shell() -> void:
	var x0 := PALACE.position.x
	var x1 := PALACE.end.x
	var zb := PALACE.position.y
	var zf := PALACE.end.y
	# floors: marble ground, first-floor slabs over the wings, roof over everything
	box(Vector3(0, 0.08, (zb + zf) / 2), Vector3(80, 0.1, 34), MARBLE, false, 0.25)
	for sx in [-1.0, 1.0]:
		box(Vector3(sx * 26, F1 - 0.25, (zb + zf) / 2), Vector3(28, 0.5, 34), MARBLE, true, 0.25)
	box(Vector3(0, ROOF - 0.25, (zb + zf) / 2), Vector3(80.6, 0.5, 34.6), CREAM)
	# outer walls (front door x -4..4, 6 m high)
	var h := ROOF - 0.5
	wall(Vector2(x0, zf), Vector2(x1, zf), 0, h, [[0.0, 8.0]], 6.0)
	wall(Vector2(x0, zb), Vector2(x1, zb), 0, h)
	wall(Vector2(x0, zb), Vector2(x0, zf), 0, h)
	wall(Vector2(x1, zb), Vector2(x1, zf), 0, h)
	# facade: gold columns, glowing windows, cornice, name, big central dome + 4 corner towers
	for i in 15:
		var x := -38.0 + i * 5.43
		if absf(x) < 5.0:
			continue
		box(Vector3(x, h / 2, zf + 0.55), Vector3(0.9, h, 0.9), Color.WHITE)
		box(Vector3(x, h + 0.1, zf + 0.55), Vector3(1.2, 0.4, 1.2), GOLD, false, 0.3, 0.45)
		for wy in [3.0, F1 + 2.6]:
			if i < 14:
				box(Vector3(x + 2.7, wy, zf + 0.33), Vector3(2.2, 2.6, 0.08), Color(0.35, 0.55, 0.8), false, 0.1, 0.6)
	box(Vector3(0, ROOF + 0.35, zf + 0.3), Vector3(81.5, 0.7, 1.2), GOLD, false, 0.3, 0.45)
	box(Vector3(0, 6.6, zf + 0.7), Vector3(10, 1.2, 0.6), GOLD, false, 0.3, 0.45)   # door arch band
	label("SINGH NIWAS", Vector3(0, 9.6, zf + 0.8), 260)
	var dome := SphereMesh.new()   # hemisphere: must not poke down into the grand hall
	dome.radial_segments = 32   # phone budget
	dome.rings = 12
	dome.radius = 10.0
	dome.height = 10.0
	dome.is_hemisphere = true
	Beast.part(root, dome, GOLD, Vector3(0, ROOF, (zb + zf) / 2), Vector3(1, 0.9, 1), Vector3.ZERO, 0.3, 0.45)
	Beast.part(root, Beast.box(Vector3(0.4, 5, 0.4)), GOLD, Vector3(0, ROOF + 11, (zb + zf) / 2), Vector3.ONE, Vector3.ZERO, 0.3, 0.45)
	for cx in [x0, x1]:
		for cz in [zb, zf]:
			var t := CylinderMesh.new()
			t.top_radius = 3.0
			t.bottom_radius = 3.4
			t.height = ROOF + 5
			Beast.part(root, t, CREAM, Vector3(cx, (ROOF + 5) / 2, cz))
			Beast.part(root, Beast.sphere(3.4), GOLD, Vector3(cx, ROOF + 5, cz), Vector3(1, 1.2, 1), Vector3.ZERO, 0.3, 0.45)
	# steps up to the door
	for s in 3:
		box(Vector3(0, 0.1 + s * 0.12, zf + 2.6 - s * 0.7), Vector3(14 - s * 2, 0.24, 1.4), MARBLE, false)


# ---------------------------------------------------------------- grand hall
func _grand_hall() -> void:
	var zf := PALACE.end.y
	var zb := PALACE.position.y
	# hall walls to the wings (ground doors into each wing room; first floor solid)
	for sx in [-12.0, 12.0]:
		wall(Vector2(sx, zb), Vector2(sx, zf), 0, F1 - 0.5, [[-23.5, 3.5], [-35.0, 3.5], [-46.5, 3.5]], 4.0)
		wall(Vector2(sx, zb), Vector2(sx, zf), F1, ROOF - F1 - 0.5)
	box(Vector3(0, 0.15, (zb + zf) / 2), Vector3(4.5, 0.06, 33), Color(0.65, 0.05, 0.08), false, 0.9)   # red carpet
	for x in [-2.35, 2.35]:
		box(Vector3(x, 0.17, (zb + zf) / 2), Vector3(0.2, 0.06, 33), GOLD, false, 0.3, 0.45)
	for i in 5:   # gold pillar rows
		var z := zf - 4.0 - i * 6.5
		for x in [-7.5, 7.5]:
			var c := CylinderMesh.new()
			c.top_radius = 0.6
			c.bottom_radius = 0.7
			c.height = ROOF - 0.5
			var sb := StaticBody3D.new()
			sb.position = Vector3(x, (ROOF - 0.5) / 2, z)
			var cs := CollisionShape3D.new()
			var sh := CylinderShape3D.new()
			sh.radius = 0.7
			sh.height = ROOF - 0.5
			cs.shape = sh
			sb.add_child(cs)
			root.add_child(sb)
			Beast.part(sb, c, GOLD, Vector3.ZERO, Vector3.ONE, Vector3.ZERO, 0.3, 0.45)
	for z in [zf - 7.0, zf - 17.0, zf - 27.0]:   # chandeliers
		furn("chandelier", Vector3(0, ROOF - 3.2, z), 0.0, 3.2)
		lamp(Vector3(0, ROOF - 4.0, z), 20.0, 1.2)
	# throne on a dais, crown above, family portraits
	for s in 3:
		box(Vector3(0, 0.2 + s * 0.3, zb + 4.5 - s * 0.6), Vector3(10 - s * 2, 0.4, 4 - s * 0.8), GOLD if s == 2 else MARBLE, true, 0.3, 0.45 if s == 2 else 0.0)
	var seat_y := 1.05
	box(Vector3(0, seat_y + 0.5, zb + 3.6), Vector3(2.4, 1.0, 1.6), Color(0.6, 0.05, 0.08), true)
	box(Vector3(0, seat_y + 2.4, zb + 2.95), Vector3(2.8, 4.0, 0.4), GOLD, false, 0.3, 0.45)
	for x in [-1.4, 1.4]:
		box(Vector3(x, seat_y + 1.3, zb + 3.6), Vector3(0.35, 0.9, 1.6), GOLD, false, 0.3, 0.45)
	furn("crown", Vector3(0, seat_y + 4.9, zb + 2.9), 0.0, 1.6)
	label("SHER KA SINGHASAN", Vector3(0, 9.5, zb + 0.6), 110)
	poster("sheru", Vector3(-7.5, 7.5, zb + 0.45), 7.0)
	poster("chai", Vector3(7.5, 7.5, zb + 0.45), 7.0)
	# trophy shelves along the hall
	for sx in [-11.4, 11.4]:
		for z in [zf - 10.0, zf - 23.0]:
			box(Vector3(sx, 2.2, z), Vector3(0.6, 0.12, 5), GOLD, false, 0.3, 0.45)
			for k in 4:
				furn("trophy", Vector3(sx, 2.28, z - 1.8 + k * 1.2), -signf(sx) * PI / 2, 0.7)
	for z in [zf - 3.0, zb + 7.0]:
		for x in [-10.0, 10.0]:
			furn("plant", Vector3(x, 0.1, z), 0.0, 1.6)
	lamp(Vector3(0, 4, zb + 5), 12.0, 1.4, Color(1, 0.75, 0.4))


# ---------------------------------------------------------------- west wing (ground): living, dining, kitchen
func _west_wing() -> void:
	var zf := PALACE.end.y
	var zb := PALACE.position.y
	wall(Vector2(-40, -29), Vector2(-12, -29), 0, F1 - 0.5, [[-26.0, 3.5]], 4.0)
	wall(Vector2(-40, -41), Vector2(-12, -41), 0, F1 - 0.5, [[-26.0, 3.5]], 4.0)
	# living room (z -29..-18): giant TV wall, couches, fireplace
	var tvx := -39.6
	box(Vector3(tvx, 3.2, -23.5), Vector3(0.3, 4.4, 7.8), Color(0.02, 0.02, 0.03), false, 0.2)
	poster("sheru", Vector3(tvx + 0.2, 3.2, -23.5), 7.4, PI / 2, 1.0)
	furn("couch_large", Vector3(-30, 0.1, -23.5), -PI / 2, 5.0, true)
	furn("sofa", Vector3(-34, 0.1, -19.8), PI, 3.6, true)
	furn("rug", Vector3(-34, 0.12, -23.5), PI / 2, 4.5)
	furn("fireplace", Vector3(-22, 0.1, -28.4), 0.0, 3.0, true)
	furn("lounge_chair", Vector3(-20, 0.1, -21), PI * 0.8, 1.1)
	furn("plant", Vector3(-15, 0.1, -19.5), 0.0, 1.4)
	lamp(Vector3(-26, 5, -23.5))
	label("LIVING ROOM", Vector3(-26, 5.8, -18.9), 90, PI)
	# dining (z -41..-29): long gold table, 12 chairs, 2 chandeliers
	box(Vector3(-26, 1.0, -35), Vector3(14, 0.2, 2.6), Color(0.35, 0.18, 0.08), true, 0.4)
	box(Vector3(-26, 1.12, -35), Vector3(14.2, 0.05, 2.7), GOLD, false, 0.3, 0.45)
	for x in [-31.5, -26.5, -21.5]:
		box(Vector3(x, 0.5, -35), Vector3(0.6, 1.0, 1.6), Color(0.3, 0.15, 0.06), false)
	for i in 6:
		var x := -32.0 + i * 2.4
		furn("chair", Vector3(x, 0.1, -36.9), 0.0, 1.0)
		furn("chair", Vector3(x, 0.1, -33.1), PI, 1.0)
	for x in [-30.0, -22.0]:
		furn("chandelier", Vector3(x, F1 - 2.6, -35), 0.0, 1.8)
	lamp(Vector3(-26, 5, -35))
	# kitchen (z -52..-41)
	for i in 4:
		furn("counter", Vector3(-37 + i * 4.2, 0.1, -50.6), 0.0, 4.0, true)
	furn("fridge", Vector3(-15, 0.1, -50.5), 0.0, 1.3, true)
	furn("fridge", Vector3(-16.6, 0.1, -50.5), 0.0, 1.3, true)
	furn("stove", Vector3(-39, 0.1, -45), PI / 2, 1.2, true)
	furn("kitchen_sink", Vector3(-39, 0.1, -47.5), PI / 2, 1.2, true)
	box(Vector3(-26, 0.6, -45.5), Vector3(8, 1.2, 2.2), MARBLE, true, 0.2)   # island
	lamp(Vector3(-26, 5, -46.5))


# ---------------------------------------------------------------- east wing (ground): game room + bar, aquarium, cinema
func _east_wing() -> void:
	wall(Vector2(12, -29), Vector2(40, -29), 0, F1 - 0.5, [[26.0, 3.5]], 4.0)
	wall(Vector2(12, -41), Vector2(40, -41), 0, F1 - 0.5, [[26.0, 3.5]], 4.0)
	# game room + bar (z -29..-18)
	var felt := Color(0.05, 0.45, 0.2)
	box(Vector3(22, 0.85, -23.5), Vector3(2.6, 0.2, 4.6), felt, true, 0.9)   # pool table
	box(Vector3(22, 0.95, -23.5), Vector3(2.9, 0.15, 4.9), Color(0.3, 0.15, 0.06), false)
	box(Vector3(22, 0.98, -23.5), Vector3(2.6, 0.02, 4.6), felt, false, 0.9)
	for x in [21.0, 23.0]:
		for z in [-25.5, -21.5]:
			box(Vector3(x, 0.4, z), Vector3(0.3, 0.8, 0.3), GOLD, false, 0.3, 0.45)
	for i in 7:   # balls
		Beast.part(root, Beast.sphere(0.06), Color.from_hsv(i / 7.0, 0.9, 1.0), Vector3(21.6 + (i % 3) * 0.2, 1.07, -24.0 + i * 0.15))
	box(Vector3(31, 0.55, -21.5), Vector3(2.0, 1.1, 2.6), Color(0.03, 0.03, 0.04), true, 0.15)   # grand piano
	box(Vector3(31, 1.45, -22.1), Vector3(1.9, 0.08, 2.0), Color(0.03, 0.03, 0.04), false, 0.15, 0.0)
	box(Vector3(31, 1.13, -20.35), Vector3(1.8, 0.06, 0.25), Color.WHITE, false)
	furn("counter", Vector3(37.5, 0.1, -24), -PI / 2, 4.0, true)
	for z in [-26.0, -24.0, -22.0]:
		furn("office_chair", Vector3(35.4, 0.1, z), PI / 2, 0.8)
	label("SHER BAR", Vector3(39.5, 4.5, -24), 90, -PI / 2)
	lamp(Vector3(26, 5, -23.5), 16.0, 1.6, Color(1, 0.6, 0.9))
	# aquarium lounge (z -41..-29): wall-long fish tank + couches
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.2, 0.6, 0.95, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.emission_enabled = true
	glass.emission = Color(0.05, 0.3, 0.6)
	var tank := MeshInstance3D.new()
	tank.mesh = Beast.box(Vector3(1.6, 4.0, 10.0))
	tank.material_override = glass
	tank.position = Vector3(38.8, 2.6, -35)
	root.add_child(tank)
	var tsb := StaticBody3D.new()
	var tcs := CollisionShape3D.new()
	var tsh := BoxShape3D.new()
	tsh.size = Vector3(1.6, 4.0, 10.0)
	tcs.shape = tsh
	tsb.add_child(tcs)
	tsb.position = tank.position
	root.add_child(tsb)
	var fish := CPUParticles3D.new()   # fish = little gold/orange quads drifting in the tank
	fish.amount = 40
	fish.lifetime = 6.0
	fish.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fish.emission_box_extents = Vector3(0.6, 1.6, 4.6)
	fish.direction = Vector3(0, 0, 1)
	fish.spread = 30.0
	fish.initial_velocity_min = 0.4
	fish.initial_velocity_max = 1.0
	fish.gravity = Vector3.ZERO
	var fm := BoxMesh.new()
	fm.size = Vector3(0.06, 0.12, 0.22)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1, 0.55, 0.1)
	fmat.emission_enabled = true
	fmat.emission = Color(1, 0.45, 0.05)
	fm.material = fmat
	fish.mesh = fm
	fish.position = tank.position
	root.add_child(fish)
	for x in [24.0, 30.0]:
		furn("sofa", Vector3(x, 0.1, -35), PI / 2, 3.6, true)
	furn("rug_round", Vector3(27, 0.12, -35), 0.0, 4.0)
	lamp(Vector3(34, 4, -35), 14.0, 1.2, Color(0.5, 0.8, 1.0))
	# cinema (z -52..-41): big screen + 3 rows of couches
	box(Vector3(39.6, 3.6, -46.5), Vector3(0.3, 5.2, 9.6), Color(0.02, 0.02, 0.03), false)
	poster("vikrant", Vector3(39.4, 3.6, -46.5), 9.0, -PI / 2, 1.2)
	for r in 3:
		furn("couch_large", Vector3(30 - r * 5.0, 0.1 + r * 0.0, -46.5), PI / 2, 5.0, true)
	label("SINGH CINEMA", Vector3(26, 6.2, -41.4), 90, PI)
	lamp(Vector3(24, 5, -46.5), 12.0, 0.6, Color(0.6, 0.6, 1.0))


# ---------------------------------------------------------------- first floor: bedroom + bath (west), office + khazana (east)
func _first_floor() -> void:
	wall(Vector2(-40, -41), Vector2(-12, -41), F1, ROOF - F1 - 0.5, [[-26.0, 3.5]], 3.6)
	wall(Vector2(12, -29), Vector2(40, -29), F1, ROOF - F1 - 0.5, [[26.0, 3.5]], 3.6)
	var y := F1
	# master bedroom
	furn("bed_double", Vector3(-30, y, -36), 0.0, 4.6, true)
	furn("rug", Vector3(-30, y + 0.02, -31), 0.0, 5.0)
	furn("bookcase", Vector3(-39.4, y, -24), PI / 2, 2.2, true)
	furn("bookcase", Vector3(-39.4, y, -26.4), PI / 2, 2.2, true)
	furn("couch_large", Vector3(-20, y, -24), PI, 4.0, true)
	box(Vector3(-26, y + 2.6, -18.7), Vector3(6, 3.4, 0.2), Color(0.02, 0.02, 0.03), false)
	poster("taaj", Vector3(-26, y + 2.6, -18.95), 5.6, PI, 1.0)
	furn("plant", Vector3(-14, y, -20), 0.0, 1.4)
	label("SHERU KA KAMRA", Vector3(-26, y + 4.8, -40.6), 80)
	lamp(Vector3(-26, y + 4, -30))
	# bathroom
	furn("bathtub", Vector3(-34, y, -47), PI / 2, 3.4, true)
	furn("sink", Vector3(-20, y, -51.4), 0.0, 1.5, true)
	furn("sink", Vector3(-17, y, -51.4), 0.0, 1.5, true)
	box(Vector3(-26, y + 0.04, -46.5), Vector3(27, 0.06, 10.4), Color(0.85, 0.85, 0.9), false, 0.1)
	lamp(Vector3(-26, y + 4, -46.5), 12.0, 1.2, Color(0.9, 0.95, 1.0))
	# office
	box(Vector3(26, y + 0.8, -24), Vector3(4.6, 0.12, 2.0), Color(0.25, 0.12, 0.05), true, 0.4)
	box(Vector3(26, y + 0.85, -24), Vector3(4.7, 0.04, 2.1), GOLD, false, 0.3, 0.45)
	furn("office_chair", Vector3(26, y, -25.8), 0.0, 1.0)
	for x in [17.0, 19.4, 33.0, 35.4]:
		furn("bookcase", Vector3(x, y, -28.4), 0.0, 2.2, true)
	poster("sheru", Vector3(26, y + 3.2, -18.95), 5.0, PI, 0.8)
	label("SHERU KA DAFTAR", Vector3(26, y + 4.9, -28.6), 80)
	lamp(Vector3(26, y + 4, -24))
	# khazana: treasure room (gold bar stacks, crowns, cash)
	var bar := BoxMesh.new()
	bar.size = Vector3(0.5, 0.18, 0.25)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = GOLD
	gm.metallic = 0.45
	gm.roughness = 0.25
	gm.emission_enabled = true
	gm.emission = Color(0.4, 0.25, 0.0)
	bar.material = gm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bar
	var xs: Array = []
	for pile in [Vector3(20, y, -40), Vector3(32, y, -40), Vector3(26, y, -47)]:
		for layer in 6:
			for i in 6 - layer:
				for j in 4:
					xs.append(Transform3D(Basis(), pile + Vector3(-1.4 + i * 0.52 + layer * 0.26, 0.09 + layer * 0.18, -0.4 + j * 0.27)))
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	root.add_child(mmi)
	for x in [17.0, 35.0]:
		box(Vector3(x, y + 0.6, -50), Vector3(1.2, 1.2, 1.2), MARBLE, true)
		furn("crown", Vector3(x, y + 1.2, -50), 0.0, 1.0)
	label("SHER KA KHAZANA", Vector3(26, y + 4.8, -29.6), 90, PI)
	lamp(Vector3(26, y + 4, -45), 16.0, 1.8, Color(1, 0.8, 0.4))


# ---------------------------------------------------------------- roof: helipad + infinity pool
func _roof() -> void:
	var y := ROOF
	var zc := (PALACE.position.y + PALACE.end.y) / 2
	for x in [-40.0, 40.0]:   # parapets
		box(Vector3(x, y + 0.6, zc), Vector3(0.5, 1.2, 34), CREAM)
	for z in [PALACE.position.y, PALACE.end.y]:
		box(Vector3(0, y + 0.6, z), Vector3(80, 1.2, 0.5), CREAM)
	# helipad (west)
	var pad := CylinderMesh.new()
	pad.top_radius = 9.0
	pad.bottom_radius = 9.0
	pad.height = 0.1
	Beast.part(root, pad, Color(0.15, 0.15, 0.17), Vector3(-26, y + 0.05, zc), Vector3.ONE, Vector3.ZERO, 0.6)
	var ring := TorusMesh.new()
	ring.inner_radius = 7.6
	ring.outer_radius = 8.2
	Beast.part(root, ring, GOLD, Vector3(-26, y + 0.1, zc), Vector3(1, 0.1, 1), Vector3.ZERO, 0.3, 0.45)
	var hl := Label3D.new()
	hl.text = "H"
	hl.font_size = 900
	hl.modulate = GOLD
	hl.rotation.x = -PI / 2
	hl.position = Vector3(-26, y + 0.15, zc)
	root.add_child(hl)
	# infinity pool (east) + loungers
	for dz in [-5.2, 5.2]:
		box(Vector3(26, y + 0.35, zc + dz), Vector3(20.4, 0.7, 0.4), MARBLE)
	for dx in [-10.2, 10.2]:
		box(Vector3(26 + dx, y + 0.35, zc), Vector3(0.4, 0.7, 10.4), MARBLE)
	var water := MeshInstance3D.new()
	water.mesh = Beast.box(Vector3(20, 0.05, 10))
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.1, 0.7, 0.95, 0.75)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.05
	wm.metallic = 0.3
	wm.emission_enabled = true
	wm.emission = Color(0.0, 0.25, 0.4)
	water.material_override = wm
	water.position = Vector3(26, y + 0.55, zc)
	root.add_child(water)
	for i in 5:
		furn("lounge_chair", Vector3(18 + i * 4, y, zc - 8.5), 0.0, 1.8)
	label("SKY POOL", Vector3(26, y + 3, zc + 6), 120, PI)


# ---------------------------------------------------------------- lifts (gold pads: step on → next floor)
func _lifts() -> void:
	for p in LIFTS:
		for fy in [0.0, F1, ROOF]:
			var pad := CylinderMesh.new()
			pad.top_radius = 1.3
			pad.bottom_radius = 1.3
			pad.height = 0.08
			var m := StandardMaterial3D.new()
			m.albedo_color = GOLD
			m.emission_enabled = true
			m.emission = Color(1, 0.7, 0.2)
			m.emission_energy_multiplier = 1.5
			pad.material = m
			var mi := MeshInstance3D.new()
			mi.mesh = pad
			mi.position = p + Vector3(0, fy + 0.14, 0)
			root.add_child(mi)
			label("LIFT  ▲" if fy < ROOF else "LIFT  ▼", p + Vector3(0, fy + 2.6, 0), 70, PI)
			lift_pads.append({"pos": p + Vector3(0, fy, 0), "floor": fy})


# ---------------------------------------------------------------- entrance: you can't miss the door
func _entrance() -> void:
	var zf := PALACE.end.y
	box(Vector3(0, 0.1, -2), Vector3(3.2, 0.04, 32), Color(0.65, 0.05, 0.08), false, 0.9)   # carpet gate → door
	for z in range(-14, 12, 5):
		for x in [-3.6, 3.6]:   # lamp posts along the drive
			box(Vector3(x, 1.1, z), Vector3(0.18, 2.2, 0.18), GOLD, false, 0.3, 0.45)
			var bulb := SphereMesh.new()
			bulb.radial_segments = 10   # phone budget
			bulb.rings = 5
			bulb.radius = 0.28
			bulb.height = 0.56
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(1, 0.9, 0.6)
			m.emission_enabled = true
			m.emission = Color(1, 0.8, 0.45)
			m.emission_energy_multiplier = 3.0
			bulb.material = m
			var mi := MeshInstance3D.new()
			mi.mesh = bulb
			mi.position = Vector3(x, 2.4, z)
			root.add_child(mi)
	# glowing arch + sign over the open door
	for x in [-4.4, 4.4]:
		box(Vector3(x, 3.2, zf + 0.9), Vector3(0.7, 6.4, 0.7), GOLD, false, 0.25, 0.6)
	box(Vector3(0, 6.6, zf + 0.9), Vector3(9.5, 0.8, 0.8), GOLD, false, 0.25, 0.6)
	var l := Label3D.new()
	l.text = "▼  COME IN  ▼"
	l.font_size = 110
	l.outline_size = 18
	l.modulate = Color(1, 0.92, 0.6)
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = Vector3(0, 7.6, zf + 1.4)
	root.add_child(l)
	var glow := OmniLight3D.new()   # warm light spilling out of the door (always on)
	glow.position = Vector3(0, 3, zf + 1.5)
	glow.light_color = Color(1, 0.8, 0.5)
	glow.omni_range = 10.0
	glow.light_energy = 1.5
	root.add_child(glow)


# ---------------------------------------------------------------- pool party (east lawn)
const POOL := Vector3(36, 0, -5)

func _pool_party() -> void:
	party = Node3D.new()
	root.add_child(party)
	# raised marble pool 22 x 12, water to waist height
	for dz in [-6.3, 6.3]:
		box(POOL + Vector3(0, 0.4, dz), Vector3(23.2, 0.8, 0.6), MARBLE)
	for dx in [-11.3, 11.3]:
		box(POOL + Vector3(dx, 0.4, 0), Vector3(0.6, 0.8, 12), MARBLE)
	box(POOL + Vector3(0, 0.06, 0), Vector3(22, 0.04, 12), Color(0.2, 0.55, 0.85), false, 0.2)
	var water := MeshInstance3D.new()
	water.mesh = Beast.box(Vector3(22, 0.05, 12))
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.15, 0.75, 1.0, 0.6)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.05
	wm.metallic = 0.3
	wm.emission_enabled = true
	wm.emission = Color(0.0, 0.35, 0.5)
	water.material_override = wm
	water.position = POOL + Vector3(0, 0.65, 0)
	root.add_child(water)
	for i in 6:   # floating rings
		var ring := TorusMesh.new()
		ring.inner_radius = 0.35
		ring.outer_radius = 0.7
		Beast.part(root, ring, Color.from_hsv(i / 6.0, 0.8, 1.0), POOL + Vector3(-8 + i * 3.2, 0.7, -3 + (i % 3) * 3), Vector3(1, 0.6, 1))
	# DJ stage behind the pool, facing the street
	box(POOL + Vector3(0, 0.5, -10), Vector3(9, 1.0, 4), Color(0.05, 0.05, 0.07))
	box(POOL + Vector3(0, 1.6, -10.6), Vector3(3.6, 1.2, 1.0), Color(0.1, 0.1, 0.12), true, 0.3, 0.5)
	for x in [-3.6, 3.6]:
		box(POOL + Vector3(x, 2.2, -10.8), Vector3(1.4, 2.4, 1.2), Color(0.02, 0.02, 0.03))
	label("DJ SHERU", POOL + Vector3(0, 4.2, -10.4), 150, 0.0, Color(1, 0.4, 0.9))
	label("SINGH BHAI KI POOL PARTY", POOL + Vector3(0, 5.6, -10.4), 90, 0.0, GOLD)
	# string lights over the pool
	var bulbs: Array = []
	for row in 3:
		for k in 16:
			var x := -11.0 + k * 22.0 / 15.0
			bulbs.append(Transform3D(Basis(), POOL + Vector3(x, 4.2 - absf(x) * 0.06, -4 + row * 4)))
	var bm := SphereMesh.new()
	bm.radial_segments = 10   # phone budget
	bm.rings = 5
	bm.radius = 0.14
	bm.height = 0.28
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = Color(1, 0.85, 0.5)
	bm.material = bmat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = bulbs.size()
	for i in bulbs.size():
		mm.set_instance_transform(i, bulbs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	root.add_child(mmi)
	for x in [-11.5, 11.5]:
		for z in [-4.0, 0.0, 4.0]:
			box(POOL + Vector3(x, 2.1, z), Vector3(0.15, 4.2, 0.15), GOLD, false, 0.3, 0.45)
	# disco lights + palms + loungers
	for i in 3:
		var l := OmniLight3D.new()
		l.position = POOL + Vector3(-7 + i * 7, 5, 0)
		l.omni_range = 14.0
		l.light_energy = 1.4
		party.add_child(l)
		_disco.append(l)
	var palms: Array = []
	for p in [Vector3(-13, 0, -8), Vector3(13, 0, -8), Vector3(-13, 0, 8), Vector3(13, 0, 8)]:
		palms.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * 2.6), POOL + p))
	fr._mm("palm_a", palms, 120.0, root)
	for i in 4:
		furn("lounge_chair", POOL + Vector3(-9 + i * 6, 0, 8.6), PI, 1.8)
	# guests dancing around the pool (friendly versions of the street kinds)
	var kinds := ["leopard", "jackal", "hyena", "leopard", "rhino", "jackal", "hyena", "leopard"]
	for i in kinds.size():
		var g := Beast.glb(kinds[i])
		var ang := TAU * i / kinds.size()
		g.position = POOL + Vector3(cos(ang) * 13.5, 0, sin(ang) * 8.0)
		g.rotation.y = atan2(cos(ang), sin(ang) * 1.6)
		party.add_child(g)
		_dancers.append(Beast.anim(g))


const DANCE := ["win", "wave", "roar", "idle_casual", "paisa"]

## Called every frame by freeroam: party lights + dancing only when Sheru is within 60 m.
func tick(delta: float, p: Vector3) -> bool:
	var near := p.distance_to(root.global_position + POOL) < 60.0
	party.visible = near
	if not near:
		return false
	_party_t += delta
	for i in _disco.size():
		(_disco[i] as OmniLight3D).light_color = Color.from_hsv(fmod(_party_t * 0.4 + i / 3.0, 1.0), 0.9, 1.0)
	for ap in _dancers:
		if not (ap as AnimationPlayer).is_playing():
			ap.play(DANCE[randi() % DANCE.size()], 0.2)
			ap.speed_scale = randf_range(0.9, 1.3)
	return p.distance_to(root.global_position + POOL) < 30.0


## Next floor for a pad at height `fy` (ground → first → roof → ground).
func next_floor(fy: float) -> float:
	if fy < 1.0:
		return F1
	if fy < ROOF - 1.0:
		return ROOF
	return 0.0


func inside(p: Vector3) -> bool:
	return PALACE.grow(1.0).has_point(Vector2(p.x, p.z))
