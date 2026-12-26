extends Node
## Ripples that swimmers, boats, jet skis and splashes push into the sea: a real wave simulation on a 256 x 256 field
## (48 m) that follows the player. Two small viewports pass the heights to and fro, a third turns them into slopes the
## sea shader reads (coast._sea). Runs only while something has touched the water in the last few seconds.
## Never more than 60 steps a second. ponytail: below 60 fps waves travel a little slower; add steps if it ever shows.

const N := 256
const SIZE := 48.0
const CELL := SIZE / N
var sea: ShaderMaterial
var _a: SubViewport
var _b: SubViewport
var _out: SubViewport
var _ma: ShaderMaterial
var _mb: ShaderMaterial
var _pushes: Array = []    # [Vector3 world, radius m, strength]
var _corner := Vector2i.ZERO   # world texel of the field's corner
var _awake := 0.0
var _live := false
var _held := false
var _wait := 0.0


func _ready() -> void:
	_ma = _sheet("ripple_sim")
	_mb = _sheet("ripple_sim")
	var mo := _sheet("ripple_out")
	_a = _view(_ma)
	_b = _view(_mb)
	_out = _view(mo)
	_ma.set_shader_parameter("last", _b.get_texture())
	_mb.set_shader_parameter("last", _a.get_texture())
	mo.set_shader_parameter("last", _b.get_texture())
	sea.set_shader_parameter("ripple", _out.get_texture())


func _sheet(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/world/fx/%s.gdshader" % n)
	return m


func _view(m: ShaderMaterial) -> SubViewport:
	var v := SubViewport.new()
	v.size = Vector2i(N, N)
	v.disable_3d = true
	v.transparent_bg = true
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var r := ColorRect.new()
	r.size = Vector2(N, N)
	r.color = Color(0.50196, 0.0, 0.50196, 0.0)
	r.material = m
	v.add_child(r)
	add_child(v)
	return v


## Something moves the water here: radius in metres, strength -1..1 (minus = pressed down).
func push(at: Vector3, radius: float, strength: float) -> void:
	if Game.saver > 1 or _pushes.size() >= 12:
		return
	_pushes.append([at, radius, strength])


func _process(delta: float) -> void:
	if _pushes.is_empty() and _awake <= 0.0:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if not _pushes.is_empty():
		_awake = 7.0
	_awake -= delta
	_wait += delta
	if _wait < 0.0155:   # fast screens: hold the field still between steps
		if _live:
			for v in [_a, _b, _out]:
				v.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_live = false
			_held = true
		return
	_wait = fmod(_wait, 0.0155)
	_live = _live or _held
	_held = false
	for v in [_a, _b, _out]:
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _awake <= 0.0:
		_set_live(false)
		return
	# the field sits in front of the camera, where the swimmer / boat is
	var f := -cam.global_basis.z
	var c := Vector2(cam.global_position.x, cam.global_position.z) + Vector2(f.x, f.z).normalized() * SIZE * 0.3
	var want := Vector2i((c / CELL).round()) - Vector2i(N / 2, N / 2)
	var moved := want - _corner
	if not _live or absi(moved.x) > N or absi(moved.y) > N:
		moved = Vector2i(N * 2, 0)   # far away from the last field: start flat
	_set_live(true)
	_corner = want
	var list := PackedVector4Array()
	for p in _pushes:
		var q := Vector2(p[0].x, p[0].z) / CELL - Vector2(want)
		list.append(Vector4(q.x, q.y, maxf(p[1] / CELL, 1.5), p[2]))
	list.resize(12)
	_ma.set_shader_parameter("shift", Vector2(moved))
	_ma.set_shader_parameter("push", list)
	_ma.set_shader_parameter("pushes", _pushes.size())
	_pushes.clear()
	sea.set_shader_parameter("field", Vector4(want.x * CELL, want.y * CELL, 1.0 / SIZE, minf(1.0, _awake)))


func _set_live(on: bool) -> void:
	if on == _live:
		return
	_live = on
	if not on:
		sea.set_shader_parameter("field", Vector4.ZERO)
