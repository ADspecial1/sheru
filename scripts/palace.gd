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
const WOOD := Color(0.3, 0.14, 0.06)
const SILK := Color(0.5, 0.04, 0.08)   # curtains
const FOUNTAIN := Vector3(0, 0, -2)   # W1: three-tier fountain, the drive loops round it
const LIFTS := [Vector3(-37, 0, -21), Vector3(37, 0, -21)]

var fr   # freeroam node (uses its _static_box / _mm helpers)
var root: Node3D
var lights: Node3D        # interior lamps: only on while Sheru is inside (phone budget)
var lift_pads: Array = []
var party: Node3D         # pool party: lights + dancers, only ticked while Sheru is near
var _dancers: Array = []  # AnimationPlayers
var _disco: Array = []
var _party_t := 0.0
var _at_party := false
var _cache := {}
var _glass: Array = []    # W1 kit window glass: glows warm gold at night
var _night_lights: Node3D # facade uplights, night only
var interior: Node3D      # G8: rooms/furniture/lifts, drawn only while Sheru is at the palace (≈ 60 draws saved outside)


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
	interior = Node3D.new()
	interior.name = "Interior"
	root.add_child(interior)
	var outer := root
	root = interior   # the room builders add to `root`; interior sits at identity under it, so positions are unchanged
	_grand_hall()
	_west_wing()
	_east_wing()
	_first_floor()
	_lifts()
	root = outer
	preload("res://scripts/batcher.gd").run(interior)   # its own batches, so hiding it hides them too
	_roof()
	_entrance()
	_fountain()
	_statues()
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


## What Sheru and his guards stand on (layer 9): the drawn floors lie 5-18 cm above the ground plane, so feet sank in.
## Cars don't collide with it.
func plate(x: float, z: float, sx: float, sz: float, top: float) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 256
	sb.collision_mask = 0
	sb.position = Vector3(x, top - 0.25, z)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(sx, 0.5, sz)
	cs.shape = sh
	sb.add_child(cs)
	root.add_child(sb)


## Wall from a to b (on the XZ plane) with optional door gaps [[centre_along, width], ...] up to `door_h`.
## W1 kit piece (assets/world/mahal/<name>.glb) placed once.
func kit(name: String, pos: Vector3, yaw := 0.0) -> Node3D:
	var n: Node3D = load("res://assets/world/mahal/%s.glb" % name).instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		_grab_glass((mi as MeshInstance3D).mesh)
		if name in ["statue", "fountain"]:   # G8: small props, no sun-shadow pass
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = pos
	n.rotation.y = yaw
	root.add_child(n)
	return n


func _grab_glass(m: Mesh) -> void:
	for i in m.get_surface_count():
		var mat := m.surface_get_material(i) as StandardMaterial3D
		if mat and mat.resource_name == "mahal_glass" and not mat in _glass:
			_glass.append(mat)


## Night: windows burn warm gold, uplights wash the facade + dome (lights only exist at night).
func set_night(on: bool) -> void:
	for m: StandardMaterial3D in _glass:
		m.emission = Color(1.0, 0.72, 0.35) if on else Color(0.2, 0.4, 0.8)
		m.emission_energy_multiplier = 2.2 if on else 0.15
	if on and _night_lights == null:
		_night_lights = Node3D.new()
		root.add_child(_night_lights)
		var zf := PALACE.end.y
		for p in [Vector3(-24, 1, zf + 8), Vector3(24, 1, zf + 8), Vector3(0, 2, zf + 9), Vector3(0, ROOF + 2, -35 + 14)]:
			var l := OmniLight3D.new()
			l.position = p
			l.light_color = Color(1.0, 0.78, 0.45)
			l.light_energy = 3.0
			l.omni_range = 26.0
			l.omni_attenuation = 0.6
			_night_lights.add_child(l)
	if _night_lights:
		_night_lights.visible = on


## W1 kit piece repeated: one MultiMesh (all surfaces) for every transform.
func kit_mm(name: String, xforms: Array, vis: float) -> MultiMeshInstance3D:
	var src: Node3D = load("res://assets/world/mahal/%s.glb" % name).instantiate()
	var mi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
	_grab_glass(mi.mesh)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mi.mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i] * mi.transform)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if vis > 0.0:
		mmi.visibility_range_end = vis
	root.add_child(mmi)
	src.free()
	return mmi


func wall(a: Vector2, b: Vector2, y0: float, h: float, gaps := [], door_h := 4.0, col := CREAM, side := 0) -> void:
	var along_x := absf(a.y - b.y) < 0.01
	var lo := minf(a.x, b.x) if along_x else minf(a.y, b.y)
	var hi := maxf(a.x, b.x) if along_x else maxf(a.y, b.y)
	var fixed := a.y if along_x else a.x
	gaps = gaps.duplicate()
	gaps.sort_custom(func(x, y): return x[0] < y[0])   # cuts must run low → high (unsorted gaps got walled over)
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
		if g[1] < 12.0:   # the estate gate is a 32 m gateway: its "doors" lay across the road as two 15 m walls (owner 2026-12-24)
			_open_doors(along_x, fixed, y0, g, minf(door_h, h))
	if side != 0:
		trim(a, b, y0, h, gaps, side, door_h)


## Wainscot on a wall face: dark-wood dado + gold rail (cut at doors), gold crown band under the ceiling.
## side 1 = +normal face (+z / +x), -1 = -normal face, 2 = both.
func trim(a: Vector2, b: Vector2, y0: float, h: float, gaps := [], side := 2, door_h := 4.0) -> void:
	var along_x := absf(a.y - b.y) < 0.01
	var lo := minf(a.x, b.x) if along_x else minf(a.y, b.y)
	var hi := maxf(a.x, b.x) if along_x else maxf(a.y, b.y)
	var fixed := a.y if along_x else a.x
	var cuts := [lo]
	for g in gaps:
		cuts.append(g[0] - g[1] / 2.0 - 0.25)   # stop short of the gold door frame
		cuts.append(g[0] + g[1] / 2.0 + 0.25)
	cuts.append(hi)
	cuts.sort()
	for sd in ([-1.0, 1.0] if side == 2 else [float(side)]):
		var off: float = sd * 0.33
		var parts := [[WOOD, 0.55, 1.1, 0.06, 0.6, 0.0], [GOLD, 1.13, 0.07, 0.1, 0.3, 0.45]]
		for i in range(0, cuts.size(), 2):
			var len: float = cuts[i + 1] - cuts[i]
			if len < 0.1:
				continue
			var mid: float = (cuts[i] + cuts[i + 1]) / 2.0
			for pt in parts:
				var pos := Vector3(mid, y0 + pt[1], fixed + off) if along_x else Vector3(fixed + off, y0 + pt[1], mid)
				box(pos, Vector3(len, pt[2], pt[3]) if along_x else Vector3(pt[3], pt[2], len), pt[0], false, pt[4], pt[5])
		if h > door_h + 0.6:
			var mid2 := (lo + hi) / 2.0
			var cp := Vector3(mid2, y0 + h - 0.2, fixed + off) if along_x else Vector3(fixed + off, y0 + h - 0.2, mid2)
			box(cp, Vector3(hi - lo, 0.25, 0.14) if along_x else Vector3(0.14, 0.25, hi - lo), GOLD, false, 0.3, 0.45)


## Dark-wood double doors standing open (80°) on the +normal side of a doorway; mesh only, never blocks.
func _open_doors(along_x: bool, fixed: float, y0: float, g: Array, door_h: float) -> void:
	var w: float = g[1] / 2.0
	for side in [-1.0, 1.0]:
		var a: float = side * deg_to_rad(80.0)
		var hinge: float = g[0] + side * w
		var off_along: float = -side * w / 2.0 * cos(a)
		var off_n: float = absf(w / 2.0 * sin(a)) + 0.32
		var leaf := Vector3(w - 0.05, door_h - 0.1, 0.1)
		var knob_along: float = hinge + off_along * 1.8
		if along_x:
			var p := Vector3(hinge + off_along, y0 + (door_h - 0.1) / 2.0, fixed + off_n)
			Beast.part(root, Beast.box(leaf), Color(0.3, 0.15, 0.06), p, Vector3.ONE, Vector3(0, a, 0), 0.5)
			_solid(p, leaf, a)
			Beast.part(root, Beast.box(Vector3(0.08, 0.3, 0.22)), GOLD, Vector3(knob_along, y0 + 1.1, fixed + off_n * 1.8), Vector3.ONE, Vector3(0, a, 0), 0.3, 0.6)
		else:
			var p2 := Vector3(fixed + off_n, y0 + (door_h - 0.1) / 2.0, hinge + off_along)
			Beast.part(root, Beast.box(Vector3(leaf.z, leaf.y, leaf.x)), Color(0.3, 0.15, 0.06), p2, Vector3.ONE, Vector3(0, a, 0), 0.5)
			_solid(p2, Vector3(leaf.z, leaf.y, leaf.x), a)
			Beast.part(root, Beast.box(Vector3(0.22, 0.3, 0.08)), GOLD, Vector3(fixed + off_n * 1.8, y0 + 1.1, knob_along), Vector3.ONE, Vector3(0, a, 0), 0.3, 0.6)


## Collision only.
func _solid(pos: Vector3, size: Vector3, yaw := 0.0) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	sb.position = pos
	sb.rotation.y = yaw
	root.add_child(sb)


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
	if size < 150:   # G8: small signs only near (each Label3D is its own draw)
		l.visibility_range_end = 50.0
	root.add_child(l)


func poster(id: String, pos: Vector3, w: float, yaw := 0.0, energy := 0.6, dir := "posters", aspect := 0.5) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(w, w * aspect)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/ui/%s/%s.png" % [dir, id])
	if dir == "portraits":   # stickers have alpha: paint them on a dark velvet canvas
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		var nrm := Vector3(sin(yaw), 0, cos(yaw))
		box(pos - nrm * 0.03, Vector3(w, w, 0.04) if absf(sin(yaw)) < 0.5 else Vector3(0.04, w, w), Color(0.22, 0.03, 0.05), false, 0.9)
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = energy
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = yaw
	root.add_child(mi)
	box(pos - Vector3(sin(yaw), 0, cos(yaw)) * 0.06, Vector3(w + 0.5, w * aspect + 0.5, 0.1) if absf(sin(yaw)) < 0.5 else Vector3(0.1, w * aspect + 0.5, w + 0.5), GOLD, false, 0.3, 0.45)


# ---------------------------------------------------------------- grounds
func _grounds() -> void:
	# lawn: CC0 leafy-grass grain (was flat saturated green): the photo's own colour break-up does the work
	Beast.part(root, Beast.box(Vector3(ESTATE.size.x, 0.04, ESTATE.size.y)), Color.WHITE, Vector3(0, 0.03, (ESTATE.position.y + ESTATE.end.y) / 2)).material_override = Beast.tex_mat("grass", 4.0, Color(0.62, 0.95, 0.5), 0.95)
	# estate wall + grand gate (gap x -16..16)
	var x0 := ESTATE.position.x
	var x1 := ESTATE.end.x
	var z0 := ESTATE.position.y
	var z1 := ESTATE.end.y
	wall(Vector2(x0, z0), Vector2(x1, z0), 0, 3.0)
	wall(Vector2(x0, z0), Vector2(x0, z1), 0, 3.0)
	wall(Vector2(x1, z0), Vector2(x1, z1), 0, 3.0)
	wall(Vector2(x0, z1), Vector2(x1, z1), 0, 3.0, [[0.0, 32.0]], 9.0)
	for gx in [-16.6, 16.6]:   # gate towers (W1 kit, 0.42 scale ≈ 14 m) round the old collision pillars
		box(Vector3(gx, 3.0, z1), Vector3(1.6, 6.0, 1.6), CREAM)
		_solid(Vector3(gx, 3.0, z1), Vector3(3.4, 6.0, 3.4))   # as wide as the tower drawn round it
		kit("tower", Vector3(gx, 0, z1)).scale = Vector3.ONE * 0.42
	kit("gate", Vector3(0, 0, z1))
	label("SINGH NIWAS", Vector3(0, 7.4, z1 + 0.72), 170)
	# driveway gate → palace door
	box(Vector3(0, 0.06, -2), Vector3(8, 0.06, 32), Color(0.75, 0.7, 0.62), false)
	# hedges + flower beds along the drive, palm rows along the garden
	_gardens()
	var hedges: Array = []
	for z in range(-14, 10, 3):
		for x in [-5.2, 5.2]:
			if Vector2(x, z - FOUNTAIN.z).length() < 7.0:
				continue
			hedges.append(Transform3D(Basis().scaled(Vector3.ONE * 0.9), Vector3(x, 0, z)))
	fr._mm("bush_flowers", hedges, 0.0, root)


## W2 Mughal-style gardens (flora kit, tools/make_nature.py): flame trees + neem on the west lawn, ashoka avenue
## along the drive, flower beds round the fountain, trimmed hedges along the estate wall, potted topiary.
func _gardens() -> void:
	var f = fr.flora
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for z in [-14.0, -6.0, 2.0]:   # west lawn (was a palm grid)
		for x in [-24.0, -34.0, -44.0]:
			var sp := "gulmohar" if (x == -34.0 and z != -6.0) else ("mango" if z == -6.0 else "neem")   # 2 flame trees as accents (6 of 9 read as an orange blob carpet from above)
			f.plant(sp, Vector3(x + r.randf_range(-1.5, 1.5), 0, z), r.randf() * TAU, r.randf_range(0.9, 1.1))
	for z in [12.0, 7.0]:   # ashoka avenue: front half only, out at the drive edges (keeps the portico open from the gate)
		for x in [-8.8, 8.8]:
			f.plant("ashoka", Vector3(x, 0, z), r.randf() * TAU, 0.9)
	var beds := ["bed_marigold", "bed_rose", "bed_jasmine"]
	for i in 18:   # flower ring round the fountain
		var a := i * TAU / 18.0
		f.plant(beds[i % 3], FOUNTAIN + Vector3(cos(a), 0, sin(a)) * 6.4, a, 1.3)
	for z in range(-12, 12, 3):   # bed rows behind the drive hedges
		for x in [-6.4, 6.4]:
			if Vector2(x, z - FOUNTAIN.z).length() > 7.5:
				f.plant(beds[(z + 12) / 3 % 3], Vector3(x, 0, z), 0.0, 1.1)
	for x in range(-50, 51, 2):   # hedges inside the estate wall (front wall: not across the gate)
		if absf(x) > 19:
			f.plant("hedge_block", Vector3(x, 0, ESTATE.end.y - 1.2))
		f.plant("hedge_block", Vector3(x, 0, ESTATE.position.y + 1.2))
	for z in range(-50, 12, 2):
		for sx in [-1.0, 1.0]:
			f.plant("hedge_block", Vector3(sx * (ESTATE.end.x - 1.2), 0, z), PI / 2)
	for p in [Vector3(-5.5, 0, PALACE.end.y + 3.5), Vector3(5.5, 0, PALACE.end.y + 3.5), Vector3(-13, 0, 11.5), Vector3(13, 0, 11.5)]:
		f.plant("topiary_ball", p, 0.0, 1.2)


# ---------------------------------------------------------------- palace shell
func _shell() -> void:
	var x0 := PALACE.position.x
	var x1 := PALACE.end.x
	var zb := PALACE.position.y
	var zf := PALACE.end.y
	# floors: marble ground, first-floor slabs over the wings, roof over everything
	box(Vector3(0, 0.08, (zb + zf) / 2), Vector3(80, 0.1, 34), MARBLE, false, 0.25)
	plate(0, (zb + zf) / 2, 80, 34, 0.13)
	plate(0, (zb + zf) / 2, 4.5, 33, 0.18)   # hall carpet
	plate(0, -2, 8, 32, 0.09)                # drive
	plate(0, -2, 3.2, 32, 0.12)              # its carpet
	plate(0, (ESTATE.position.y + ESTATE.end.y) / 2, ESTATE.size.x, ESTATE.size.y, 0.05)   # lawn
	for sx in [-1.0, 1.0]:
		box(Vector3(sx * 26, F1 - 0.25, (zb + zf) / 2), Vector3(28, 0.5, 34), MARBLE, true, 0.25)
	box(Vector3(0, ROOF - 0.25, (zb + zf) / 2), Vector3(80.6, 0.5, 34.6), CREAM)
	# outer walls (front door x -4..4, 6 m high)
	var h := ROOF - 0.5
	wall(Vector2(x0, zf), Vector2(x1, zf), 0, h, [[0.0, 8.0]], 6.0)
	wall(Vector2(x0, zb), Vector2(x1, zb), 0, h)
	wall(Vector2(x0, zb), Vector2(x0, zf), 0, h)
	wall(Vector2(x1, zb), Vector2(x1, zf), 0, h)
	for lv in [[0.0, F1 - 0.5, [[0.0, 8.0]]], [F1, ROOF - F1 - 0.5, []]]:
		trim(Vector2(x0, zf), Vector2(x1, zf), lv[0], lv[1], lv[2], -1, 6.0)
		trim(Vector2(x0, zb), Vector2(x1, zb), lv[0], lv[1], [], 1)
		trim(Vector2(x0, zb), Vector2(x0, zf), lv[0], lv[1], [], 1)
		trim(Vector2(x1, zb), Vector2(x1, zf), lv[0], lv[1], [], -1)
	# facade: the whole outer house is ONE Blender GLB (tools/make_niwas.py: skin, plinth, pilasters, arcade,
	# jharokhas, chajja, windows, portico, towers, dome, chhatris, merlons). Its window centres match these.
	var nw := kit("niwas", Vector3(0, 0, (zb + zf) / 2))
	if ResourceLoader.exists("res://assets/world/mahal/niwas_shadow.glb"):   # G8: the sun shadow comes from a 14.7k-tri proxy
		for mi in nw.find_children("*", "MeshInstance3D", true, false):
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sh := kit("niwas_shadow", nw.position)
		for mi in sh.find_children("*", "MeshInstance3D", true, false):
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for sx in [-1.0, 1.0]:   # the carved facade stands 0.6 m proud of the walls: solid too
		_solid(Vector3(sx * 40.6, 6, (zb + zf) / 2), Vector3(0.6, 12, 35.2))
		_solid(Vector3(sx * 25.3, 6, zf + 0.6), Vector3(31.2, 12, 0.6))
	_solid(Vector3(0, 6, zb - 0.6), Vector3(81.8, 12, 0.6))
	for i in 14:
		var wx := -38.0 + i * 5.43 + 2.7
		if absf(wx) > 10.8:
			for wy in [3.0, F1 + 2.6]:
				_window_inside(Vector3(wx, wy, zf - 0.33))
	for sx in [-1.0, 1.0]:   # portico piers are solid (door opening x -5.5..5.5 stays free)
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(4.2, 22, 5)
		cs.shape = bs
		sb.add_child(cs)
		sb.position = Vector3(sx * 7.6, 11, zf + 2.5)
		root.add_child(sb)
	label("SINGH NIWAS", Vector3(0, 20.2, zf + 5.45), 300)
	# steps up to the door
	for s in 3:
		box(Vector3(0, 0.1 + s * 0.12, zf + 2.6 - s * 0.7), Vector3(14 - s * 2, 0.24, 1.4), MARBLE, false)


## Inside of a facade window: bright sky pane, gold frame, red silk curtains tied back + valance.
func _window_inside(p: Vector3) -> void:
	var pane := MeshInstance3D.new()
	pane.mesh = Beast.box(Vector3(2.2, 2.6, 0.04))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.88, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.55, 0.75, 1.0)
	m.emission_energy_multiplier = 0.8
	pane.material_override = m
	pane.position = p
	root.add_child(pane)
	box(p + Vector3(0, 0, -0.03), Vector3(2.5, 0.12, 0.08), GOLD, false, 0.3, 0.45)   # mullion
	box(p + Vector3(0, -1.4, -0.08), Vector3(2.6, 0.12, 0.25), MARBLE, false)           # sill
	for sx in [-1.0, 1.0]:
		box(p + Vector3(sx * 1.2, -0.1, -0.12), Vector3(0.55, 3.4, 0.12), SILK, false, 0.95)
		box(p + Vector3(sx * 1.2, -0.4, -0.2), Vector3(0.6, 0.1, 0.06), GOLD, false, 0.3, 0.45)   # tie-back
	box(p + Vector3(0, 1.6, -0.14), Vector3(3.0, 0.45, 0.14), SILK, false, 0.95)
	box(p + Vector3(0, 1.38, -0.22), Vector3(3.0, 0.06, 0.05), GOLD, false, 0.3, 0.45)


# ---------------------------------------------------------------- grand hall
func _grand_hall() -> void:
	var zf := PALACE.end.y
	var zb := PALACE.position.y
	# hall walls to the wings (ground doors into each wing room; first floor solid)
	for sx in [-12.0, 12.0]:
		wall(Vector2(sx, zb), Vector2(sx, zf), 0, F1 - 0.5, [[-23.5, 3.5], [-35.0, 3.5], [-46.5, 3.5]], 4.0, CREAM, 2)
		wall(Vector2(sx, zb), Vector2(sx, zf), F1, ROOF - F1 - 0.5, [], 4.0, CREAM, -1 if sx < 0 else 1)   # wing side only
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
	for z in [zf - 3.0, zb + 7.0, -29.2, -40.8]:
		for x in [-10.0, 10.0]:
			furn("plant", Vector3(x, 0.1, z), 0.0, 1.6)
	# family gallery high on the hall walls (above the wing doors)
	for g in [["rana", -11.66, -29.2], ["sheru", -11.66, -40.8], ["meera", 11.66, -29.2], ["karan", 11.66, -40.8]]:
		var yaw: float = PI / 2 if g[1] < 0 else -PI / 2
		poster(g[0], Vector3(g[1], 5.0, g[2]), 3.2, yaw, 0.35, "portraits", 1.0)
		label({"rana": "BADE SARKAR", "sheru": "SHERU SINGH", "meera": "MEERA", "karan": "KARAN"}[g[0]], Vector3(g[1] + signf(-g[1]) * 0.1, 3.05, g[2]), 50, yaw)
	lamp(Vector3(0, 4, zb + 5), 12.0, 1.4, Color(1, 0.75, 0.4))


# ---------------------------------------------------------------- west wing (ground): living, dining, kitchen
func _west_wing() -> void:
	var zf := PALACE.end.y
	var zb := PALACE.position.y
	wall(Vector2(-40, -29), Vector2(-12, -29), 0, F1 - 0.5, [[-26.0, 3.5]], 4.0, CREAM, 2)
	wall(Vector2(-40, -41), Vector2(-12, -41), 0, F1 - 0.5, [[-26.0, 3.5]], 4.0, CREAM, 2)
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
	furn("rug", Vector3(-26, 0.12, -35), 0.0, 9.0)
	for x in [-38.4, -13.6]:
		furn("plant", Vector3(x, 0.1, -39.8), 0.0, 1.5)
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
	wall(Vector2(12, -29), Vector2(40, -29), 0, F1 - 0.5, [[26.0, 3.5]], 4.0, CREAM, 2)
	wall(Vector2(12, -41), Vector2(40, -41), 0, F1 - 0.5, [[26.0, 3.5]], 4.0, CREAM, 2)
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
	furn("rug_round", Vector3(22, 0.12, -23.5), 0.0, 6.0)
	for z in [-19.5, -27.8]:
		furn("plant", Vector3(13.6, 0.1, z), 0.0, 1.5)
	label("SINGH CINEMA", Vector3(26, 6.2, -41.4), 90, PI)
	lamp(Vector3(24, 5, -46.5), 12.0, 0.6, Color(0.6, 0.6, 1.0))


# ---------------------------------------------------------------- first floor: bedroom + bath (west), office + khazana (east)
func _first_floor() -> void:
	wall(Vector2(-40, -41), Vector2(-12, -41), F1, ROOF - F1 - 0.5, [[-26.0, 3.5]], 3.6, CREAM, 2)
	wall(Vector2(12, -29), Vector2(40, -29), F1, ROOF - F1 - 0.5, [[26.0, 3.5]], 3.6, CREAM, 2)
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
	furn("rug", Vector3(26, y + 0.02, -23), PI / 2, 5.5)
	for x in [13.6, 38.4]:
		furn("plant", Vector3(x, y, -19.6), 0.0, 1.4)
	poster("rana", Vector3(39.66, y + 3.0, -24), 2.6, -PI / 2, 0.35, "portraits", 1.0)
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
			if Vector2(x, z - FOUNTAIN.z).length() < 7.0:
				continue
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


# ---------------------------------------------------------------- W1 fountain + gold Sheru statues
func _fountain() -> void:
	var s := 0.75
	kit("fountain", FOUNTAIN).scale = Vector3.ONE * s
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 6.9 * s
	cy.height = 1.2
	cs.shape = cy
	sb.add_child(cs)
	sb.position = FOUNTAIN + Vector3(0, 0.6, 0)
	root.add_child(sb)
	var drop := SphereMesh.new()
	drop.radial_segments = 6   # phone budget
	drop.rings = 3
	drop.radius = 0.07
	drop.height = 0.14
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.8, 0.93, 1.0, 0.75)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = wm
	# centre plume from the lotus + a ring of jets arcing in from the big pool's rim
	for j in [[Vector3(0, 6.6 * s, 0), 0.0, 5.5, 0.0, 70], [Vector3(0, 0.9 * s, 0), 5.6 * s, 4.2, -5.0, 90]]:
		var p := CPUParticles3D.new()
		p.mesh = drop
		p.amount = j[4]
		p.lifetime = 1.2
		p.direction = Vector3.UP
		p.spread = 6.0
		p.initial_velocity_min = j[2] * 0.9
		p.initial_velocity_max = j[2]
		p.gravity = Vector3(0, -9.8, 0)
		if j[1] > 0.0:
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
			p.emission_ring_axis = Vector3.UP
			p.emission_ring_radius = j[1]
			p.emission_ring_inner_radius = j[1]
			p.emission_ring_height = 0.0
			p.radial_accel_min = j[3]
			p.radial_accel_max = j[3]
		p.position = FOUNTAIN + j[0]
		p.visibility_range_end = 120.0
		root.add_child(p)


## Two giant gold Sheru statues mid-roar on marble plinths, flanking the portico steps.
func _statues() -> void:
	for sx in [-1.0, 1.0]:
		var at := Vector3(sx * 9.5, 0, PALACE.end.y + 7.0)
		box(at + Vector3(0, 1.0, 0), Vector3(2.8, 2.0, 2.8), CREAM)
		box(at + Vector3(0, 2.05, 0), Vector3(3.1, 0.12, 3.1), GOLD, false, 0.3, 0.45)
		box(at + Vector3(0, 0.15, 0), Vector3(3.2, 0.3, 3.2), MARBLE, false)
		var lion := kit("statue", at + Vector3(0, 2.1, 0), sx * 0.35)   # baked mid-roar pose (tools/make_mahal.py statue())
		lion.scale = Vector3.ONE * 1.9 * Beast.GLB_SCALE   # faces +Z (the drive), turned a little towards the gate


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
	interior.visible = PALACE.grow(14.0).has_point(Vector2(p.x - root.global_position.x, p.z - root.global_position.z))   # doors open: in view only up close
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
	# music + banner only on the pool lawn itself (was a 30 m circle: it reached the street, the gate and the hall)
	var q := p - root.global_position - POOL
	var pad := 2.0 if _at_party else 0.0   # hysteresis: no on/off at the edge
	_at_party = absf(q.x) < 14.5 + pad and absf(q.z) < 10.5 + pad and q.y < 4.0 and not inside(p)
	return _at_party


## Next floor for a pad at height `fy` (ground → first → roof → ground).
func next_floor(fy: float) -> float:
	if fy < 1.0:
		return F1
	if fy < ROOF - 1.0:
		return ROOF
	return 0.0


func inside(p: Vector3) -> bool:
	return PALACE.grow(1.0).has_point(Vector2(p.x, p.z))


# ---------------------------------------------------------------- staff (run by villages.gd's NPC system: tags, TALK, spawn/despawn)
func staff(v) -> void:
	var home := Vector3(0, 0, -20)
	var people := [
		["BHEEMA", "rhino", Vector3(-7, 0, 12), PI, "talk", {}, ["Singh Niwas is safe, Sheru bhai. Not even a fly gets in.", "Vikrant's men were sniffing around the gate. We chased them off.", "Boss, your cars are polished and ready."]],
		["SHERA", "rhino", Vector3(7, 0, 12), PI, "talk", {}, ["Jai Sheru bhai!", "Day shift or night shift, we never sleep.", "Ten guards, twenty cameras. Relax, boss."]],
		["RAMU KAKA", "jackal", Vector3(3.6, 0, -21), PI, "talk", {}, ["Welcome home, Sheru baba! Bade Sarkar would be proud.", "Your chai is on the table, baba.", "I served this house for forty years. I served your father too.", "The sky pool is warm today. Take the gold lift."]],
		["MAHARAJ", "hyena", Vector3(-30, 0, -48.6), PI, "feed", {}, ["Garam garam khana! Eat, Sheru baba. Full health!", "You just ate, baba! Come back a little later."]],
		["CHAMPA", "leopard", Vector3(-24, 0, -25.5), PI, "talk", {}, ["Namaste, Sheru bhaiya! The living room is spotless.", "Zara madam's flowers came this morning.", "Feet off the sofa, bhaiya! Just kidding."]],
		["GULABO", "leopard", Vector3(-21, F1, -33), PI / 2, "talk", {}, ["Your bed is made, bhaiya. Gold silk sheets!", "The khazana is locked. Only you have the key.", "So many crowns... which one today?"]],
		["PINTU", "jackal", Vector3(39.0, 0, -24), PI / 2, "shop", {"item": "SHER SODA", "price": 500, "heal": 0.5}, ["One Sher Special nimbu soda! Full josh!"]],
		["MUNSHI JI", "hyena", Vector3(28.6, F1, -26.4), PI, "pay", {"amount": 25000, "label": "₹25,000", "every": 1200.0}, ["Your pocket money, Sheru baba. Twenty-five thousand, cash.", "Already paid, baba! Earn the rest in the city."]],
		["MALI KAKA", "jackal", Vector3(-12, 0, -12), 0.0, "walker", [Vector3(-12, 0, -12), Vector3(-12, 0, 9)], ["The roses are blooming for you, baba.", "Careful! I just watered the lawn."]],
	]
	for s in people:
		v._npc(s[0], s[1], s[2], s[4], home, s[5], s[6])
		v.npcs[-1]["yaw"] = s[3]
