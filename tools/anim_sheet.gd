extends SceneTree
## One frame per clip of a fighter GLB (toon shader, street arena), for checking Mixamo clips.
## godot --path . -s tools/anim_sheet.gd --write-movie OUT/anim.png --fixed-fps 1 --quit-after 18 -- sheru
## Frame N shows clip N (sorted by name) at 45% of its length. Prints the clip list + hips drift.

var ap: AnimationPlayer
var clips: PackedStringArray
var skel: Skeleton3D
var frame := 0


func _initialize() -> void:
	var kind := "sheru"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		kind = args[0]
	var root := Node3D.new()
	get_root().add_child(root)
	Arena.build(root, "market")
	var f: Node3D = load("res://assets/characters/%s/%s.glb" % [kind, kind]).instantiate()
	root.add_child(f)
	Toon.set_fx(Toon.apply(f, 2.0, Color(1.0, 0.8, 0.5)), "back_glow", 0.1)
	ap = f.find_children("*", "AnimationPlayer", true, false)[0]
	skel = f.find_children("*", "Skeleton3D", true, false)[0]
	clips = ap.get_animation_list()
	print("[anim] clips ", clips)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 40
	cam.look_at_from_position(Vector3(2.6, 1.4, 3.4), Vector3(0, 0.95, 0))
	cam.current = true


func _process(_dt: float) -> bool:
	# the first rendered frame comes after the first _process, so frame N shows clip N
	if frame < clips.size():
		_show(frame)
	frame += 1
	return false


func _show(i: int) -> void:
	var c := clips[i]
	ap.play(c)
	var len := ap.get_animation(c).length
	ap.seek(0.0, true)
	var hips := skel.find_bone("mixamorig_Hips")
	if hips < 0:
		hips = 0
	var p0 := skel.get_bone_global_pose(hips).origin
	ap.seek(len, true)
	var p1 := skel.get_bone_global_pose(hips).origin
	ap.seek(len * 0.45, true)
	print("[anim] %d %s len %.2fs hips drift %.2f" % [i, c, len, Vector2(p1.x - p0.x, p1.z - p0.z).length()])
