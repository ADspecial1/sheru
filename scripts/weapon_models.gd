extends RefCounted
## Owner's weapon designs (art/weapons_concept/<id>.png) as 3D: assets/weapons/<id>.glb (TRELLIS, like the hero cars).
## attach(): fit the GLB into Sheru's right-hand frame (Beast.arm / guns._show_gun: long axis along −X, grip at the
## fist). Returns false when the GLB isn't there yet, so callers keep their box weapon.

## real length in metres (longest side of the model)
const LEN := {"talwar": 0.95, "hathoda": 0.75, "kaanta": 0.85, "chhadi": 1.0, "mukke": 0.16, "bijli_gada": 0.8,
	"brahmastra": 1.3, "dahaad": 1.25, "kabaad_top": 1.25, "kabaad_bomb": 0.16, "sone_bomb": 0.13, "bijli_gola": 0.15}
## where the fist grips, as a fraction of the length from the back end (0 = butt/pommel)
const GRIP := {"talwar": 0.1, "hathoda": 0.12, "kaanta": 0.1, "chhadi": 0.85, "bijli_gada": 0.1,
	"brahmastra": 0.45, "dahaad": 0.4, "kabaad_top": 0.45}
const TURN := {}   # id -> extra yaw (radians) if a TRELLIS mesh comes out pointing backwards


static func path(id: String) -> String:
	return "res://assets/weapons/%s.glb" % id


static func attach(w: Node3D, id: String) -> bool:
	if not ResourceLoader.exists(path(id)):
		return false
	var m: Node3D = load(path(id)).instantiate()
	var box := _aabb(m)
	if box.size == Vector3.ZERO:
		return false
	# long axis → X, scaled to the real length, grip point at the origin
	var axis := box.size.max_axis_index()
	var holder := Node3D.new()
	w.add_child(holder)
	holder.add_child(m)
	m.position = -box.get_center()
	if axis == Vector3.AXIS_Y:
		holder.rotation.z = PI / 2
	elif axis == Vector3.AXIS_Z:
		holder.rotation.y = PI / 2
	holder.rotation.y += TURN.get(id, 0.0)
	var s: float = LEN.get(id, 0.5) / box.size[axis]
	holder.scale = Vector3.ONE * s
	holder.position = Vector3((0.5 - GRIP.get(id, 0.5)) * -LEN.get(id, 0.5), 0.06, 0.0)   # blade/barrel along −X
	return true


static func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).get_aabb()
		b = (mi as Node3D).transform * b
		out = b if first else out.merge(b)
		first = false
	return out
