extends Node3D
## PAPI glide-slope lights (SHERU INTERNATIONAL AIRPORT, coast._airport): 4 lamps in a row beside the touchdown zone.
## Each lamp shows WHITE when the viewer is above its angle, RED below: on the slope = 2 white + 2 red
## (too high = all white, too low = all red). Slope SLOPE deg (steeper than real-world 3 deg: SHER-1 flies a 4-5 deg
## arcade approach). Built along local +X (outermost lamp first); placed by coast.gd.

const SLOPE := 4.0
const STEP := 0.33          # deg between lamps
const RANGE := 3500.0       # only look at it when the camera is this close

var _mats: Array = []
var _t := 0.0


func _ready() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(1.4, 0.8, 0.8)
	for i in 4:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color.RED
		var mi := MeshInstance3D.new()
		mi.mesh = box
		mi.material_override = m
		mi.position = Vector3(i * 9.0, 0.6, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var stand := MeshInstance3D.new()   # dark housing
		var sb := BoxMesh.new()
		sb.size = Vector3(1.6, 0.25, 1.2)
		stand.mesh = sb
		stand.position = Vector3(i * 9.0, 0.12, 0)
		add_child(stand)
		_mats.append(m)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.15
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := cam.global_position - global_position
	var flat := Vector2(d.x, d.z).length()
	if flat > RANGE:
		return
	var ang := rad_to_deg(atan2(d.y, maxf(flat, 1.0)))
	for i in 4:   # outermost lamp has the lowest angle
		var white := ang > SLOPE - 1.5 * STEP + i * STEP
		_mats[i].albedo_color = Color(1.0, 0.97, 0.9) if white else Color(1.0, 0.1, 0.08)
