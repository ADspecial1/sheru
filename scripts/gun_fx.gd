extends Node3D
## Muzzle flash, flying shells, bullet marks, rockets. Small fixed pools: nothing is created per shot except rockets.

const SHELLS := 14
const MARKS := 24
var _flash: Node3D
var _light: OmniLight3D
var _flash_mat: StandardMaterial3D
var _flash_t := 0.0
var _shells: Array = []   # [node, velocity, seconds left]
var _shell_i := 0
var _marks: Array = []
var _mark_i := 0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_flash = Node3D.new()
	add_child(_flash)
	_flash_mat = _soft(Color(1, 0.8, 0.4), true)
	for k in 3:   # a star round the barrel + a long tongue
		var q := MeshInstance3D.new()
		var m := QuadMesh.new()
		m.size = Vector2(0.5, 0.5) if k == 0 else Vector2(0.28, 0.9)
		q.mesh = m
		q.material_override = _flash_mat
		if k > 0:
			q.basis = Basis(Vector3.BACK, PI / 2 * k) * Basis(Vector3.RIGHT, PI / 2)
			q.position.z = -0.3
		_flash.add_child(q)
	_light = OmniLight3D.new()
	_light.omni_range = 7.0
	_light.light_energy = 3.0
	_flash.add_child(_light)
	_flash.visible = false
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.95, 0.7, 0.28)
	brass.metallic = 0.4
	brass.roughness = 0.3
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.012
	cyl.bottom_radius = 0.014
	cyl.height = 0.05
	cyl.radial_segments = 6
	cyl.rings = 0
	cyl.material = brass
	for i in SHELLS:
		var s := MeshInstance3D.new()
		s.mesh = cyl
		s.visible = false
		add_child(s)
		_shells.append([s, Vector3.ZERO, 0.0])
	var hole := QuadMesh.new()
	hole.size = Vector2(0.17, 0.17)
	hole.material = _soft(Color(0.03, 0.03, 0.03), false)
	for i in MARKS:
		var h := MeshInstance3D.new()
		h.mesh = hole
		h.visible = false
		h.visibility_range_end = 40.0
		add_child(h)
		_marks.append(h)


static func _soft(col: Color, add: bool) -> StandardMaterial3D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = t
	m.albedo_color = col
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func muzzle(at: Vector3, dir: Vector3, col: Color, size: float) -> void:
	_flash.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).rotated(dir, randf() * TAU).scaled(Vector3.ONE * size), at)
	_flash_mat.albedo_color = col
	_light.light_color = col
	_flash.visible = true
	_flash_t = 0.05


func shell(at: Vector3, right: Vector3) -> void:
	var s: Array = _shells[_shell_i]
	_shell_i = (_shell_i + 1) % SHELLS
	s[0].global_position = at
	s[0].visible = true
	s[1] = right * randf_range(1.6, 2.6) + Vector3.UP * randf_range(1.8, 2.8)
	s[2] = 1.4


func mark(at: Vector3, normal: Vector3) -> void:
	var h: MeshInstance3D = _marks[_mark_i]
	_mark_i = (_mark_i + 1) % MARKS
	h.global_transform = Transform3D(Basis.looking_at(-normal, Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT), at + normal * 0.015)
	h.visible = true


## A visible rocket from a to b, then `boom`.
func rocket(a: Vector3, b: Vector3, boom: Callable) -> void:
	var n := Node3D.new()
	add_child(n)
	var body := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.02
	c.bottom_radius = 0.06
	c.height = 0.45
	body.mesh = c
	body.rotation.x = -PI / 2
	n.add_child(body)
	var fire := MeshInstance3D.new()
	var q := SphereMesh.new()
	q.radius = 0.16
	q.height = 0.7
	fire.mesh = q
	fire.material_override = _soft(Color(1, 0.6, 0.2), true)
	fire.rotation.x = PI / 2
	fire.position.z = 0.5
	n.add_child(fire)
	n.global_position = a
	if a.distance_to(b) > 0.1:
		n.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
	var tw := n.create_tween()
	tw.tween_property(n, "global_position", b, maxf(0.05, a.distance_to(b) / 55.0))
	tw.tween_callback(boom)
	tw.tween_callback(n.queue_free)


func _process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0:
			_flash.visible = false
	for s in _shells:
		if s[2] <= 0.0:
			continue
		s[2] -= delta
		s[1].y -= 11.0 * delta
		var n: Node3D = s[0]
		n.global_position += s[1] * delta
		n.rotation += Vector3(17, 9, 0) * delta
		if s[2] <= 0.0:
			n.visible = false
