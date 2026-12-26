extends MultiMeshInstance3D
## Real grass on the open countryside: a carpet of 8 m cells that follows the camera. A cell is filled once, when it comes
## into range, at places that depend only on where it is, so the same tuft always stands in the same spot.

const CELL := 8.0
const SIDE := 9          # cells across
const PER := 52          # tufts in a cell
var fr
var _have := {}          # slot -> cell
var _t := 0.0


func _ready() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		var d := Vector3(0.62, 0, 0).rotated(Vector3.UP, k * PI / 2 + 0.3)
		var q := [[-d, Vector2(0, 1)], [d, Vector2(1, 1)], [d + Vector3.UP * 0.55, Vector2(1, 0)], [-d + Vector3.UP * 0.55, Vector2(0, 0)]]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv(q[i][1])
			st.set_normal(Vector3.UP)
			st.add_vertex(q[i][0])
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = st.commit()
	multimesh.instance_count = SIDE * SIDE * PER
	for i in multimesh.instance_count:
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/world/nature/grass.gdshader")
	m.set_shader_parameter("tex", load("res://assets/world/nature/grass.png"))
	material_override = m
	custom_aabb = AABB(Vector3(-9000, -100, -9000), Vector3(18000, 500, 18000))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	visible = Game.saver == 0
	var cam := get_viewport().get_camera_3d()
	if not visible or cam == null:
		return
	var c := Vector2i(floori(cam.global_position.x / CELL), floori(cam.global_position.z / CELL))
	var left := 2   # cells a frame
	for dz in range(-(SIDE / 2), SIDE / 2 + 1):
		for dx in range(-(SIDE / 2), SIDE / 2 + 1):
			var cell := c + Vector2i(dx, dz)
			var slot := posmod(cell.y, SIDE) * SIDE + posmod(cell.x, SIDE)
			if _have.get(slot) == cell:
				continue
			_have[slot] = cell
			_fill(slot, cell)
			left -= 1
			if left <= 0:
				return


func _fill(slot: int, cell: Vector2i) -> void:
	var mid := Vector3((cell.x + 0.5) * CELL, 0, (cell.y + 0.5) * CELL)
	var kind := _open(mid)
	var r := RandomNumberGenerator.new()
	r.seed = hash(cell)
	for i in PER:
		var x := (cell.x + r.randf()) * CELL
		var z := (cell.y + r.randf()) * CELL
		var y := -1.0
		if kind == 1:
			y = fr.terrain.h(x, z) - fr.terrain.FLAT
		elif kind == 2 and i % 2 == 0 and fr.villages.meadow(Vector3(x, 0, z)):   # half as thick where people live
			y = _yard(x, z)
		var s := r.randf_range(0.5, 1.1) * (0.75 if kind == 2 else 1.0) if y > -0.15 else 0.0
		multimesh.set_instance_transform(slot * PER + i, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, maxf(y, 0.0) - 0.03, z)))


var _ray := PhysicsRayQueryParameters3D.new()
## Village ground height at x/z, -1 when a house, wall, pond or anything else stands there.
func _yard(x: float, z: float) -> float:
	_ray.from = Vector3(x, 9.0, z)
	_ray.to = Vector3(x, -1.0, z)
	_ray.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	return hit["position"].y if hit and hit["collider"] is StaticBody3D and hit["position"].y < 0.12 else -1.0


## 1 = open country, 2 = village land (hamlets, Shapua, Bhalu), 0 = no grass: other regions, roads, water.
func _open(p: Vector3) -> int:
	if not fr.coast.WORLD.grow(-40.0).has_point(Vector2(p.x, p.z)) or fr.coast.over_water(p):
		return 0
	for isl in fr.coast.ISLANDS:
		if maxf(absf(p.x - isl[0].x), absf(p.z - isl[0].z)) < isl[1] + 6.0:
			return 2 if isl[2] in ["shapua", "bhalu"] else 0
	if fr.coast._near_link(p, 20.0):
		return 0
	return 2 if fr.villages._hamlets.any(func(h: Vector3) -> bool: return absf(h.x - p.x) < 60.0 and absf(h.z - p.z) < 60.0) else 1
