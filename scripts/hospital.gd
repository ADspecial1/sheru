extends Node3D
## G10b SHER CITY HOSPITAL: a place, not a respawn point.
## Outside (always built, cheap boxes): 4-storey block, glass entrance + canopy, lit red crosses, signboard in English +
## Devanagari, ambulance bay with 2 parked SHER CITY 108 ambulances, rooftop helipad, benches, one entrance lamp.
## Ground floor is hollow and walkable: LOBBY (front) with reception + nurse, ER (back) with 3 beds, curtains, heart
## monitor, IV stand and the doctor. The interior props/NPCs are built only while Sheru is close (phone budget).
## Reception: HEAL (full health) and FIRST AID kit (the BAG `dawa` item). City traffic ambulances get light bars and
## sirens now and then. wasted.gd uses ambulance() + bed()/out() for the WASTED → ambulance → ER → bill flow.

const C := Vector3(345, 0, -90)       # building centre (east outer road, north of Dubey Cars); front faces -X
const HALF := Vector2(9, 14)          # x = depth, z = front width
const GF := 4.5                       # ground-floor height (lobby + ER)
const H := 16.0                       # roof height
const DOOR := 2.5                     # half width of the entrance
const HEAL_COST := 10000
const KIT_COST := 25000               # = street.ITEMS.dawa cost
const RED := Color(0.85, 0.08, 0.08)
const WHITE := Color(0.95, 0.96, 0.97)
const GLASS := Color(0.45, 0.65, 0.75)

var fr
var y0 := 0.0
var inside: Node3D                    # interior props + NPCs (null while Sheru is away)
var doctor: Node3D
var monitor_lbl: Label3D
var _ui: CanvasLayer
var _beep := 0.0
var _scan := 0.0
var _amb_t := 0.0


func setup(freeroam) -> void:
	fr = freeroam
	if fr.terrain:
		y0 = fr.terrain.lift(C.x, C.z)
	_shell()
	_outside()
	_build_ui()
	if fr.get("_sun"):
		fr._sun.light_cull_mask &= ~INDOOR   # no sun (and no hard sun shadows) on the floor/walls inside


## Visual layer for everything under the roof: the sun skips it, the ceiling panels' fill lights do the work.
const INDOOR := 1 << 10


func _indoor(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = INDOOR


func base() -> Vector3:
	return Vector3(C.x, y0, C.z)


## ER bed Sheru wakes up on (mattress top, centre).
func bed() -> Vector3:
	return base() + Vector3(HALF.x - 2.2, 0.75, 3.0)


## Just outside the entrance, on the steps.
func out() -> Vector3:
	return base() + Vector3(-HALF.x - 3.0, 0.2, 0)


func is_inside(p: Vector3) -> bool:
	var q := p - base()
	return absf(q.x) < HALF.x and absf(q.z) < HALF.y and q.y < GF


func _process(delta: float) -> void:
	var me: Vector3 = fr.player.global_position
	var d := Vector2(me.x - C.x, me.z - C.z).length()
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.5
		if d < 30.0 and inside == null:
			build_inside()
		elif d > 70.0 and inside != null:
			inside.queue_free()
			inside = null
			doctor = null
			_blip = null
	if inside != null and is_inside(me) and (me - base()).x > 0.0:   # ER half: the heart monitor beeps
		_beep -= delta
		if _beep <= 0.0:
			_beep = 1.0
			Audio.sfx("beep", -16.0, 0.0)
			monitor_lbl.text = "♥ %d" % randi_range(70, 78)
	if inside != null:
		_monitor(_amb_t)
	var desk := base() + Vector3(-HALF.x + 5.0, 0, -6.0)
	_ui.visible = inside != null and not fr.driving and Vector2(me.x - desk.x, me.z - desk.z).length() < 3.2 \
		and not (fr.story.wasted and fr.story.wasted.busy)
	_amb_t += delta
	_sirens()


# ---------------------------------------------------------------- shell (walls you can walk between)
func _wall(pos: Vector3, size: Vector3, tex := "plaster", tint := WHITE) -> void:
	var sb: StaticBody3D = fr._static_box(base() + pos, size, tint)
	for mi in sb.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = Beast.tex_mat(tex, 3.0, tint)


func _shell() -> void:
	var w := HALF.x * 2.0
	var d := HALF.y * 2.0
	_wall(Vector3(HALF.x, GF / 2.0, 0), Vector3(0.5, GF, d))                         # back
	for s in [-1.0, 1.0]:
		_wall(Vector3(0, GF / 2.0, s * HALF.y), Vector3(w, GF, 0.5))                 # sides
		var seg := HALF.y - DOOR
		_wall(Vector3(-HALF.x, GF / 2.0, s * (DOOR + seg / 2.0)), Vector3(0.5, GF, seg), "concrete", Color(0.85, 0.86, 0.88))   # front, door gap in the middle
		_wall(Vector3(0, GF / 2.0, s * (1.5 + (HALF.y - 1.5) / 2.0)), Vector3(0.3, GF, HALF.y - 1.5))   # lobby | ER partition, 3 m gap
	_wall(Vector3(0, GF + (H - GF) / 2.0, 0), Vector3(w, H - GF, d))                 # upper floors (solid)
	var fl := Beast.part(fr, Beast.box(Vector3(w, 0.06, d)), WHITE, base() + Vector3(0, 0.03, 0))
	fl.material_override = Beast.tex_mat("marble", 2.0)
	fl.layers = INDOOR
	Beast.part(fr, Beast.box(Vector3(w - 0.6, 0.1, d - 0.6)), Color(0.97, 0.97, 0.95), base() + Vector3(0, GF - 0.06, 0), Vector3.ONE, Vector3.ZERO, 0.9).layers = INDOOR   # ceiling


# ---------------------------------------------------------------- outside
func _glow(col: Color, e := 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = e
	return m


func _label(text: String, fs: int, col: Color, pos: Vector3, rot_y := -PI / 2) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UIKit.bold()   # Teko: Latin + Devanagari
	l.font_size = fs
	l.outline_size = fs / 10
	l.modulate = col
	l.position = pos
	l.rotation.y = rot_y
	return l


## Inside signs face the camera (seen from both rooms, they read backwards as flat boards).
func _sign(l: Label3D) -> Label3D:
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	return l


func _cross(parent: Node3D, at: Vector3, rot_y: float, s := 1.0) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = rot_y
	parent.add_child(n)
	var m := _glow(RED, 1.8)
	for v in [Vector3(0.3, 3.6, 1.2), Vector3(0.3, 1.2, 3.6)]:
		Beast.part(n, Beast.box(v * s), RED, Vector3.ZERO).material_override = m


func _outside() -> void:
	var b := base()
	var fx := -HALF.x - 0.3
	var glass_m := _glow(GLASS, 0.25)
	glass_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_m.albedo_color.a = 0.55
	# glass façade on the upper floors + glass entrance (open sliding doors parked at the sides)
	for f in 3:
		Beast.part(fr, Beast.box(Vector3(0.12, 2.6, HALF.y * 2.0 - 3.0)), GLASS, b + Vector3(fx, GF + 1.8 + f * 3.8, 0)).material_override = glass_m
	for s in [-1.0, 1.0]:
		Beast.part(fr, Beast.box(Vector3(0.08, 3.2, 1.6)), GLASS, b + Vector3(fx + 0.3, 1.6, s * (DOOR + 0.9))).material_override = glass_m
		Beast.part(fr, Beast.box(Vector3(0.2, 3.4, 0.2)), Color(0.75, 0.77, 0.8), b + Vector3(fx, 1.7, s * DOOR), Vector3.ONE, Vector3.ZERO, 0.3, 0.8)
	Beast.part(fr, Beast.box(Vector3(0.25, 0.4, DOOR * 2.0 + 0.4)), Color(0.75, 0.77, 0.8), b + Vector3(fx, 3.4, 0), Vector3.ONE, Vector3.ZERO, 0.3, 0.8)
	# canopy + lit strip, steps
	Beast.part(fr, Beast.box(Vector3(6.0, 0.35, 10.0)), WHITE, b + Vector3(-HALF.x - 3.0, GF, 0))
	Beast.part(fr, Beast.box(Vector3(5.6, 0.05, 0.25)), WHITE, b + Vector3(-HALF.x - 3.0, GF - 0.2, 0)).material_override = _glow(Color(1, 0.97, 0.9), 2.0)
	for s in [-1.0, 1.0]:
		Beast.part(fr, Beast.box(Vector3(0.35, GF, 0.35)), WHITE, b + Vector3(-HALF.x - 5.6, GF / 2.0, s * 4.6))
	Beast.part(fr, Beast.box(Vector3(3.0, 0.2, 8.0)), Color(0.8, 0.8, 0.82), b + Vector3(-HALF.x - 1.5, 0.1, 0)).material_override = Beast.tex_mat("concrete", 2.0)
	# signboard (English + Devanagari) on the canopy, red band, crosses
	# big lit sign across the whole front: glowing white board, red border, red unshaded letters (readable from the road)
	Beast.part(fr, Beast.box(Vector3(0.3, 4.0, HALF.y * 2.0 - 1.0)), RED, b + Vector3(-HALF.x - 0.35, GF + 2.3, 0)).material_override = _glow(RED, 1.0)
	Beast.part(fr, Beast.box(Vector3(0.3, 3.6, HALF.y * 2.0 - 1.4)), WHITE, b + Vector3(-HALF.x - 0.45, GF + 2.3, 0)).material_override = _glow(Color(1, 0.99, 0.96), 1.3)
	for t in [["SHER CITY HOSPITAL", 340, GF + 3.15], ["शेर सिटी अस्पताल", 260, GF + 1.45]]:
		var sl := _label(t[0], t[1], Color(0.8, 0.04, 0.04), b + Vector3(-HALF.x - 0.62, t[2], 0))
		sl.shaded = false
		sl.outline_size = 0
		sl.pixel_size = 0.006
		fr.add_child(sl)
	Beast.part(fr, Beast.box(Vector3(HALF.x * 2.0 + 0.2, 0.6, HALF.y * 2.0 + 0.2)), RED, b + Vector3(0, H - 0.5, 0))
	_cross(fr, b + Vector3(-HALF.x - 0.35, H - 3.2, -HALF.y + 3.0), 0.0)
	_cross(fr, b + Vector3(-HALF.x - 0.35, H - 3.2, HALF.y - 3.0), 0.0)
	_cross(fr, b + Vector3(0, H - 4.0, -HALF.y - 0.2), PI / 2, 1.2)
	_cross(fr, b + Vector3(0, H - 4.0, HALF.y + 0.2), PI / 2, 1.2)
	fr.add_child(_label("24 × 7  EMERGENCY  •  आपातकालीन", 70, WHITE, b + Vector3(-HALF.x - 0.6, GF + 2.9 + 3.8 * 3, 0)))
	# rooftop helipad
	var pad := CylinderMesh.new()
	pad.top_radius = 6.5
	pad.bottom_radius = 6.5
	pad.height = 0.12
	pad.radial_segments = 24
	Beast.part(fr, pad, Color(1, 0.8, 0.1), b + Vector3(0, H + 0.06, 0), Vector3.ONE, Vector3.ZERO, 0.7)
	var pad2 := pad.duplicate() as CylinderMesh
	pad2.top_radius = 5.9
	pad2.bottom_radius = 5.9
	Beast.part(fr, pad2, Color(0.18, 0.19, 0.2), b + Vector3(0, H + 0.1, 0), Vector3.ONE, Vector3.ZERO, 0.9)
	for v in [[Vector3(0.6, 0.05, 4.4), Vector3(-1.4, 0, 0)], [Vector3(0.6, 0.05, 4.4), Vector3(1.4, 0, 0)], [Vector3(2.4, 0.05, 0.6), Vector3.ZERO]]:
		Beast.part(fr, Beast.box(v[0]), WHITE, b + Vector3(0, H + 0.17, 0) + v[1], Vector3.ONE, Vector3.ZERO, 0.6)
	# ambulance bay (north side): canopy on posts, sign, 2 parked ambulances
	var bay := b + Vector3(-2.0, 0, -HALF.y - 6.5)
	Beast.part(fr, Beast.box(Vector3(14.0, 0.3, 11.0)), WHITE, bay + Vector3(0, 4.2, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Beast.part(fr, Beast.box(Vector3(0.3, 4.2, 0.3)), Color(0.8, 0.82, 0.85), bay + Vector3(sx * 6.6, 2.1, sz * 5.2))
	Beast.part(fr, Beast.box(Vector3(0.2, 0.8, 9.0)), RED, bay + Vector3(-7.0, 4.6, 0)).material_override = _glow(RED, 1.2)
	fr.add_child(_label("AMBULANCE  •  एम्बुलेंस", 90, WHITE, bay + Vector3(-7.15, 4.6, 0)))
	for k in 2:
		var a := ambulance(false)
		a.position = bay + Vector3(1.0, 0.05, -2.6 + k * 5.2)
		a.rotation.y = PI / 2   # nose to the road (-X)
		fr.add_child(a)
	# benches + planters by the entrance
	for s in [-1.0, 1.0]:
		for k in 2:
			var bz: float = s * (6.5 + k * 3.2)
			Beast.part(fr, Beast.box(Vector3(0.7, 0.12, 2.2)), Color(0.45, 0.3, 0.18), b + Vector3(-HALF.x - 2.0, 0.5, bz))
			Beast.part(fr, Beast.box(Vector3(0.12, 0.5, 2.2)), Color(0.45, 0.3, 0.18), b + Vector3(-HALF.x - 1.7, 0.8, bz))
			Beast.part(fr, Beast.box(Vector3(0.5, 0.45, 0.1)), Color(0.2, 0.2, 0.22), b + Vector3(-HALF.x - 2.0, 0.22, bz - 1.0))
			Beast.part(fr, Beast.box(Vector3(0.5, 0.45, 0.1)), Color(0.2, 0.2, 0.22), b + Vector3(-HALF.x - 2.0, 0.22, bz + 1.0))
	var lamp := OmniLight3D.new()   # one warm unshadowed lamp at the door (night)
	lamp.position = b + Vector3(-HALF.x - 3.0, GF - 0.5, 0)
	lamp.light_color = Color(1, 0.93, 0.8)
	lamp.light_energy = 1.6
	lamp.omni_range = 14.0
	fr.add_child(lamp)


## SHER CITY 108 ambulance (traffic GLB + light bar + "108" sides). `lit` = lights flashing (meta "lights").
func ambulance(lit := true) -> Node3D:
	var root := Node3D.new()
	var scn = load("res://assets/world/cars/traffic_ambulance.glb")
	if scn:
		root.add_child(scn.instantiate())
		if lit:   # on a call, not parked
			root.add_child(preload("res://scripts/car.gd").driver("traffic_ambulance"))
	var lights := _lightbar(root, 2.45)
	root.set_meta("lights", lights)
	for k in lights.size():
		lights[k].visible = lit or k == 0
	for s in [-1.0, 1.0]:
		var l := _label("SHER CITY 108", 56, RED, Vector3(s * 1.2, 1.5, 0.4), s * PI / 2)
		l.font_size = 56
		root.add_child(l)
	return root


func _lightbar(parent: Node3D, y: float) -> Array:
	Beast.part(parent, Beast.box(Vector3(1.5, 0.14, 0.35)), Color(0.15, 0.15, 0.17), Vector3(0, y - 0.1, -1.6))
	var out := []
	for k in 2:
		var mi := Beast.part(parent, Beast.box(Vector3(0.6, 0.18, 0.3)), Color.WHITE, Vector3(-0.38 + k * 0.76, y, -1.6))
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1, 0.1, 0.1) if k == 0 else Color(0.2, 0.45, 1)
		mi.material_override = m
		out.append(mi)
	return out


## Blink a light bar (call every frame while it should flash).
func blink(lights: Array) -> void:
	var on := fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25
	if lights.size() == 2:
		lights[0].visible = on
		lights[1].visible = not on


## City traffic ambulances: a light bar each; now and then (15 s of every 45) they run with siren on.
func _sirens() -> void:
	var me: Vector3 = fr.player.global_position
	var best := 1e9
	for c in get_tree().get_nodes_in_group("cars"):
		if c.get("kind") != "traffic_ambulance" or not c.get("ai"):
			continue
		if not c.has_meta("lights"):
			c.set_meta("lights", _lightbar(c, 2.45))
			c.set_meta("phase", randf() * 45.0)
		var on := fmod(_amb_t + float(c.get_meta("phase")), 45.0) < 15.0
		var ls: Array = c.get_meta("lights")
		if on:
			blink(ls)
			best = minf(best, me.distance_to(c.global_position))
		else:
			for l in ls:
				l.visible = false
	if best < 80.0 and fmod(_amb_t, 1.8) < get_process_delta_time():
		Audio.sfx("siren", lerpf(-6.0, -26.0, best / 80.0), 0.0)


# ---------------------------------------------------------------- inside (only while Sheru is near)
var _tiles := {}
var _blip: MeshInstance3D


## Hospital tiles: a small procedural texture (colour + grout lines), world-triplanar, 0.5 m tiles.
func _tile(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if _tiles.has(key):
		return _tiles[key]
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(col)
	var grout := col.darkened(0.18)
	for k in 64:
		for e in [0, 1, 32, 33]:
			img.set_pixel(k, e, grout)
			img.set_pixel(e, k, grout)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE   # 64 px = 1 m = 2 tiles
	m.roughness = 0.35
	_tiles[key] = m
	return m


## Tiled facing on an inner wall: teal up to 1.4 m, white above, a dark dado strip between.
func _facing(c: Vector3, along_z: bool, length: float) -> void:
	var sz := func(h: float) -> Vector3: return Vector3(0.04, h, length) if along_z else Vector3(length, h, 0.04)
	Beast.part(inside, Beast.box(sz.call(1.4)), Color.WHITE, c + Vector3(0, 0.7, 0)).material_override = _tile(Color(0.36, 0.72, 0.72))
	Beast.part(inside, Beast.box(sz.call(GF - 1.5)), Color.WHITE, c + Vector3(0, 1.45 + (GF - 1.5) / 2.0, 0)).material_override = _tile(Color(0.95, 0.97, 0.97))
	Beast.part(inside, Beast.box(sz.call(0.08)), Color(0.15, 0.4, 0.42), c + Vector3(0, 1.42, 0))


func build_inside() -> void:
	inside = Node3D.new()
	fr.add_child(inside)
	var b := base()
	var hx := HALF.x - 0.27
	var hz := HALF.y - 0.27
	# walls: tiled facings on every inner face (lobby x < 0, ER x > 0)
	_facing(b + Vector3(hx, 0, 0), true, HALF.y * 2.0 - 0.6)
	for s in [-1.0, 1.0]:
		_facing(b + Vector3(-HALF.x / 2.0, 0, s * hz), false, HALF.x - 0.6)
		_facing(b + Vector3(HALF.x / 2.0, 0, s * hz), false, HALF.x - 0.6)
		var seg := HALF.y - 1.5 - 0.3
		for side in [-0.18, 0.18]:
			_facing(b + Vector3(side, 0, s * (1.5 + seg / 2.0)), true, seg)
		_facing(b + Vector3(-hx, 0, s * (DOOR + (HALF.y - DOOR) / 2.0)), true, HALF.y - DOOR - 0.4)
	# ceiling light panels + two warm-white fill lights (no shadows: phone budget)
	var panel_m := _glow(Color(1, 0.99, 0.95), 2.2)
	for gx in [-6.0, -2.0, 3.0, 7.0]:
		for gz in [-9.0, -3.0, 3.0, 9.0]:
			Beast.part(inside, Beast.box(Vector3(1.6, 0.05, 0.9)), Color.WHITE, b + Vector3(gx, GF - 0.14, gz)).material_override = panel_m
	for lx in [-HALF.x / 2.0, HALF.x / 2.0]:
		var o := OmniLight3D.new()
		o.position = b + Vector3(lx, GF - 0.6, 0)
		o.light_color = Color(1, 0.98, 0.93)
		o.light_energy = 1.4
		o.omni_range = 13.0
		inside.add_child(o)
	# LOBBY: reception counter + computer, nurse facing the door, waiting chairs, plant, TV, poster
	var desk := b + Vector3(-HALF.x + 5.0, 0, -6.0)
	var sb := StaticBody3D.new()
	sb.position = desk + Vector3(0, 0.55, 0)
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	(col.shape as BoxShape3D).size = Vector3(1.0, 1.1, 4.0)
	sb.add_child(col)
	Beast.part(sb, Beast.box(Vector3(1.0, 1.1, 4.0)), WHITE, Vector3.ZERO)
	Beast.part(sb, Beast.box(Vector3(1.2, 0.06, 4.2)), Color(0.3, 0.32, 0.35), Vector3(0, 0.58, 0), Vector3.ONE, Vector3.ZERO, 0.3)
	Beast.part(sb, Beast.box(Vector3(0.05, 0.25, 4.0)), RED, Vector3(-0.53, 0.3, 0))
	inside.add_child(sb)
	Beast.part(inside, Beast.box(Vector3(0.08, 0.42, 0.62)), Color(0.12, 0.12, 0.14), desk + Vector3(0.2, 1.4, 0.8))   # computer
	Beast.part(inside, Beast.box(Vector3(0.02, 0.34, 0.54)), Color.BLACK, desk + Vector3(0.15, 1.4, 0.8)).material_override = _glow(Color(0.3, 0.6, 1.0), 0.8)
	Beast.part(inside, Beast.box(Vector3(0.22, 0.02, 0.5)), Color(0.2, 0.2, 0.22), desk + Vector3(-0.15, 1.13, 0.8))
	inside.add_child(_sign(_label("RECEPTION  •  स्वागत", 64, RED, desk + Vector3(1.6, 3.2, 0))))
	_npc("zara", "NURSE PINKY", desk + Vector3(1.3, 0, 0), PI / 2)   # faces -X: the door
	for r in 2:
		for k in 5:
			var cp := b + Vector3(-HALF.x + 3.0 + r * 2.4, 0, 2.5 + k * 1.9)
			Beast.part(inside, Beast.box(Vector3(0.6, 0.08, 0.6)), Color(0.15, 0.5, 0.55), cp + Vector3(0, 0.48, 0))
			Beast.part(inside, Beast.box(Vector3(0.08, 0.5, 0.6)), Color(0.15, 0.5, 0.55), cp + Vector3(0.28, 0.78, 0))
			Beast.part(inside, Beast.box(Vector3(0.05, 0.45, 0.05)), Color(0.6, 0.62, 0.65), cp + Vector3(0, 0.22, 0))
	var pot := CylinderMesh.new()
	pot.top_radius = 0.35
	pot.bottom_radius = 0.28
	pot.height = 0.6
	var leaf := SphereMesh.new()
	leaf.radius = 0.6
	leaf.height = 1.3
	for pz in [HALF.y - 1.2, -HALF.y + 1.2]:
		Beast.part(inside, pot, Color(0.6, 0.35, 0.2), b + Vector3(-HALF.x + 1.0, 0.3, pz))
		Beast.part(inside, leaf, Color(0.2, 0.5, 0.22), b + Vector3(-HALF.x + 1.0, 1.1, pz))
	Beast.part(inside, Beast.box(Vector3(0.08, 1.0, 1.8)), Color.BLACK, b + Vector3(-0.3, 2.6, 6.0)).material_override = _glow(Color(0.25, 0.55, 0.9), 0.9)   # waiting-room TV
	Beast.part(inside, Beast.box(Vector3(2.6, 1.5, 0.05)), Color(0.98, 0.95, 0.85), b + Vector3(-HALF.x / 2.0, 2.4, HALF.y - 0.32))
	inside.add_child(_sign(_label("SWACHH HAATH, SWASTH SHER\nस्वच्छ हाथ, स्वस्थ शेर", 34, Color(0.1, 0.45, 0.5), b + Vector3(-HALF.x / 2.0, 2.4, HALF.y - 0.4))))
	# ER: 6 beds (4 on the back wall, 1 on each side wall) with curtains, monitor + IV at Sheru's bed, cupboards
	inside.add_child(_sign(_label("EMERGENCY  •  आपातकालीन", 64, RED, b + Vector3(0.4, 3.5, 0))))
	var beds := []
	for z in [-9.0, -3.0, 3.0, 9.0]:
		beds.append([b + Vector3(HALF.x - 2.2, 0, z), 0.0])
	for s in [-1.0, 1.0]:
		beds.append([b + Vector3(3.4, 0, s * (HALF.y - 1.6)), PI / 2])
	for bd in beds:
		var n := Node3D.new()
		n.position = bd[0]
		n.rotation.y = bd[1]
		inside.add_child(n)
		Beast.part(n, Beast.box(Vector3(2.2, 0.5, 1.1)), Color(0.7, 0.72, 0.75), Vector3(0, 0.35, 0), Vector3.ONE, Vector3.ZERO, 0.4, 0.6)
		Beast.part(n, Beast.box(Vector3(2.1, 0.18, 1.0)), Color(0.97, 0.98, 1.0), Vector3(0, 0.66, 0))
		Beast.part(n, Beast.box(Vector3(0.45, 0.14, 0.8)), Color.WHITE, Vector3(0.75, 0.8, 0))
		Beast.part(n, Beast.box(Vector3(1.0, 0.04, 1.02)), Color(0.4, 0.75, 0.8), Vector3(-0.5, 0.76, 0))   # blanket
	for z in [-6.0, 0.0, 6.0]:   # curtains between the back-wall beds, on a rail
		Beast.part(inside, Beast.box(Vector3(3.0, 2.5, 0.05)), Color(0.55, 0.8, 0.85), b + Vector3(HALF.x - 2.0, 1.45, z))
		Beast.part(inside, Beast.box(Vector3(3.0, 0.05, 0.08)), Color(0.75, 0.77, 0.8), b + Vector3(HALF.x - 2.0, 2.75, z))
	for z in [-HALF.y + 4.5, HALF.y - 4.5]:   # cupboards on the partition, ER side
		Beast.part(inside, Beast.box(Vector3(0.6, 2.0, 1.6)), Color(0.92, 0.93, 0.95), b + Vector3(0.65, 1.0, z), Vector3.ONE, Vector3.ZERO, 0.4)
		Beast.part(inside, Beast.box(Vector3(0.02, 1.9, 0.02)), Color(0.5, 0.52, 0.55), b + Vector3(0.96, 1.0, z))
		Beast.part(inside, Beast.box(Vector3(0.04, 0.3, 0.3)), RED, b + Vector3(0.97, 1.7, z)).material_override = _glow(RED, 0.6)
	var bp: Vector3 = bed() - Vector3(0, 0.75, 0)
	var mon := bp + Vector3(1.4, 0, -1.2)
	var bedc := Color(0.82, 0.84, 0.86)
	Beast.part(inside, Beast.box(Vector3(0.1, 1.3, 0.1)), bedc, mon + Vector3(0, 0.65, 0))
	Beast.part(inside, Beast.box(Vector3(0.35, 0.5, 0.65)), Color(0.12, 0.12, 0.14), mon + Vector3(0, 1.5, 0))
	Beast.part(inside, Beast.box(Vector3(0.02, 0.38, 0.55)), Color.BLACK, mon + Vector3(-0.18, 1.5, 0)).material_override = _glow(Color(0.02, 0.12, 0.05), 0.4)
	_blip = Beast.part(inside, Beast.box(Vector3(0.03, 0.05, 0.05)), Color.WHITE, mon + Vector3(-0.2, 1.5, 0))
	_blip.material_override = _glow(Color(0.2, 1, 0.4), 3.0)
	monitor_lbl = _sign(_label("♥ 72", 32, Color(0.2, 1, 0.4), mon + Vector3(-0.25, 1.85, 0)))
	inside.add_child(monitor_lbl)
	var iv := bp + Vector3(-0.2, 0, 1.3)
	Beast.part(inside, Beast.box(Vector3(0.05, 2.0, 0.05)), bedc, iv + Vector3(0, 1.0, 0), Vector3.ONE, Vector3.ZERO, 0.3, 0.8)
	Beast.part(inside, Beast.box(Vector3(0.5, 0.04, 0.04)), bedc, iv + Vector3(0, 1.95, 0), Vector3.ONE, Vector3.ZERO, 0.3, 0.8)
	Beast.part(inside, Beast.box(Vector3(0.16, 0.28, 0.08)), Color(0.8, 0.92, 1.0), iv + Vector3(0.18, 1.75, 0))
	doctor = _npc("rhino", "DR. CHHABRA", bp + Vector3(0.7, 0, 1.45), 0.0)   # beyond the bed (out of the aisle camera's way), facing it
	dress(doctor, "doctor")
	_indoor(inside)


## Heart-monitor trace: the blip runs across the screen once a second and jumps on the beat.
func _monitor(t: float) -> void:
	if _blip == null or not is_instance_valid(_blip):
		return
	var f := fmod(t, 1.0)
	var mon := bed() - Vector3(0, 0.75, 0) + Vector3(1.4, 0, -1.2)
	var y := 0.0
	if f > 0.45 and f < 0.55:
		y = sin((f - 0.45) / 0.1 * TAU) * 0.13
	_blip.position = mon + Vector3(-0.2, 1.5 + y, -0.25 + f * 0.5)


func _npc(kind: String, name: String, at: Vector3, yaw: float) -> Node3D:
	var n := Beast.glb(kind)
	if n == null:
		return null
	n.position = at
	n.rotation.y = yaw
	var l := Label3D.new()
	l.text = name
	l.font_size = 40
	l.outline_size = 8
	l.modulate = Color(1, 0.9, 0.6)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.6
	n.add_child(l)
	inside.add_child(n)
	var ap := Beast.anim(n)
	if ap:
		ap.play("idle_casual" if ap.has_animation("idle_casual") else "idle")
	return n


## Hospital clothes over a character GLB (it must already be in the tree): "doctor" = white coat + stethoscope,
## "medic" = orange 108 vest with reflective bands. Rigid parts on the spine/hips/neck bones, so they follow every clip
## (offsets are metres in the rest pose, converted into bone space like trailer.gd's eyes).
func dress(n: Node3D, role: String) -> void:
	if n == null:
		return
	var sks := n.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var sk: Skeleton3D = sks[0]
	var s: float = n.global_transform.basis.get_scale().x
	var put := func(bone: String, mesh: Mesh, mat: Material, off: Vector3) -> void:
		var bi := sk.find_bone(bone)
		if bi < 0:
			return
		var rest: Transform3D = sk.global_transform * sk.get_bone_global_rest(bi)
		var ba := BoneAttachment3D.new()
		sk.add_child(ba)
		ba.bone_name = bone
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		ba.add_child(mi)
		var wb := n.global_transform.basis.orthonormalized()
		mi.transform = rest.affine_inverse() * Transform3D(wb.scaled(Vector3.ONE * s), rest.origin + wb * off * s)
	# a sleeve: a box along bone→child in the rest pose, thickness th (metres before the model's scale)
	var limb := func(bone: String, child: String, th: float, mat: Material) -> void:
		var bi := sk.find_bone(bone)
		var ci := sk.find_bone(child)
		if bi < 0 or ci < 0:
			return
		var r0: Transform3D = sk.global_transform * sk.get_bone_global_rest(bi)
		var r1: Transform3D = sk.global_transform * sk.get_bone_global_rest(ci)
		var dir: Vector3 = r1.origin - r0.origin
		var ba := BoneAttachment3D.new()
		sk.add_child(ba)
		ba.bone_name = bone
		var mi := MeshInstance3D.new()
		mi.mesh = Beast.box(Vector3(th * s, th * s, dir.length() * 1.05))
		mi.material_override = mat
		ba.add_child(mi)
		var up := Vector3.UP if absf(dir.normalized().y) < 0.9 else Vector3.FORWARD
		mi.transform = r0.affine_inverse() * Transform3D(Basis.looking_at(dir, up), (r0.origin + r1.origin) / 2.0)
	var white := Beast.mat(Color(0.97, 0.97, 0.98), 0.7)
	if role == "doctor":   # sized for the rhino's bruiser build: the coat must sit outside the suit
		put.call("mixamorig_Spine2", Beast.box(Vector3(0.86, 0.6, 0.62)), white, Vector3(0, 0.04, 0))
		put.call("mixamorig_Spine", Beast.box(Vector3(0.82, 0.5, 0.6)), white, Vector3(0, 0.0, 0))
		put.call("mixamorig_Hips", Beast.box(Vector3(0.84, 0.75, 0.6)), white, Vector3(0, -0.25, 0))
		for sd in ["Left", "Right"]:
			limb.call("mixamorig_%sArm" % sd, "mixamorig_%sForeArm" % sd, 0.3, white)
			limb.call("mixamorig_%sForeArm" % sd, "mixamorig_%sHand" % sd, 0.26, white)
		var tor := TorusMesh.new()
		tor.inner_radius = 0.1
		tor.outer_radius = 0.125
		put.call("mixamorig_Neck", tor, Beast.mat(Color(0.08, 0.08, 0.1), 0.4), Vector3(0, -0.04, 0))
		put.call("mixamorig_Spine2", Beast.box(Vector3(0.05, 0.05, 0.05)), Beast.mat(Color(0.75, 0.77, 0.8), 0.3, 0.8), Vector3(0.06, -0.1, -0.18))
	else:
		var orange := Beast.mat(Color(1.0, 0.45, 0.08), 0.6)
		var band := _glow(Color(0.95, 0.95, 0.85), 0.6)
		put.call("mixamorig_Spine2", Beast.box(Vector3(0.52, 0.48, 0.36)), orange, Vector3(0, 0.0, 0))
		put.call("mixamorig_Spine", Beast.box(Vector3(0.5, 0.34, 0.35)), orange, Vector3(0, 0.0, 0))
		put.call("mixamorig_Spine2", Beast.box(Vector3(0.54, 0.06, 0.38)), band, Vector3(0, -0.08, 0))
		put.call("mixamorig_Spine", Beast.box(Vector3(0.52, 0.06, 0.37)), band, Vector3(0, -0.06, 0))


# ---------------------------------------------------------------- reception service
func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 40
	_ui.visible = false
	add_child(_ui)
	var box := VBoxContainer.new()
	box.anchor_left = 0.36
	box.anchor_right = 0.64
	box.anchor_top = 0.62
	box.anchor_bottom = 0.62
	box.add_theme_constant_override("separation", 10)
	_ui.add_child(box)
	for it in [["heal", "ILAAJ  •  FULL HEALTH   ₹10,000"], ["kit", "FIRST AID KIT  •  BAG   ₹25,000"]]:
		var bt := Button.new()
		bt.text = it[1]
		bt.custom_minimum_size = Vector2(0, 64)
		bt.add_theme_font_override("font", UIKit.bold())
		bt.add_theme_font_size_override("font_size", 30)
		bt.add_theme_stylebox_override("normal", UIKit.sb(Color(0.08, 0.1, 0.14, 0.92), RED, 3, 14))
		bt.add_theme_stylebox_override("hover", UIKit.sb(Color(0.15, 0.06, 0.06, 0.95), RED, 3, 14))
		bt.add_theme_stylebox_override("pressed", UIKit.sb(Color(0.3, 0.05, 0.05, 0.95), RED, 3, 14))
		bt.pressed.connect(service.bind(it[0]))
		box.add_child(bt)


## Reception: "heal" (full health) or "kit" (+1 FIRST AID in the BAG). Returns true when paid.
func service(what: String) -> bool:
	var cost := HEAL_COST if what == "heal" else KIT_COST
	if fr.money < cost:
		fr.controls.notify("NOT ENOUGH CASH", 1.6)
		return false
	if what == "heal" and fr.player.health >= 0.999:
		fr.controls.notify("NURSE PINKY: You're already fit, Sheru bhai!", 2.0)
		return false
	fr.money -= cost
	Audio.sfx("coin", -4.0)
	if what == "heal":
		fr.player.health = 1.0
		Audio.voice("hosp_nurse_heal")
		fr.controls.notify("FULL HEALTH  -₹10,000", 2.0)
	else:
		Game.items["dawa"] = int(Game.items.get("dawa", 0)) + 1
		Game.save_game()
		fr.controls.notify("FIRST AID KIT → BAG  -₹25,000", 2.0)
	return true
