class_name Beast
## Builds placeholder animal-boss characters from primitive meshes.
## Model faces -Z. Named pivots (LegL, LegR, ArmL, ArmR, Tail) are animated by owners.

static var _mat_cache := {}
static var vis_range := 0.0   # open world sets ~90 m for characters; fight scenes keep 0 (no limit)

## Kinds with a baked fighter GLB (assets/characters/<name>/<name>.glb, built by tools/build_fighter.py).
const GLB_KINDS := {"lion": "sheru", "tiger": "vikrant", "karan": "karan",
	"hyena": "hyena", "jackal": "jackal", "rhino": "rhino", "leopard": "leopard", "old_lion": "sheru", "zara": "zara", "panther": "panther", "meera": "meera",
	"bear": "bhalu", "bhalu": "bhalu", "snake": "naag", "naag": "naag"}
const GLB_SCALE := 1.25                 # GLBs are 1.9 m, Beast models ~2.4 m
const KIND_SCALE := {"rhino": 1.12, "bhalu": 1.3}   # bruisers: bigger than the shared base body


## Baked, toon-shaded GLB model for a campaign kind (checked first) or its base kind; null if none.
## Faces -Z like build(). Its AnimationPlayer: Beast.anim(model).
static func glb(kind: String, base := "") -> Node3D:
	var gk: String = GLB_KINDS.get(kind, GLB_KINDS.get(base, ""))
	var part: Dictionary = CAST.get(gk, {})   # shares Sheru's tailored body, own head and colours
	var girl: bool = part.get("girl", false)
	var body := "sheru" if not part.is_empty() and not girl else gk
	var path := "res://assets/characters/%s/%s.glb" % [body, body]
	if gk == "" or not ResourceLoader.exists(path):
		return null
	var model := Node3D.new()
	model.add_to_group("chars")   # camera_rig fades characters the camera is inside
	var m: Node3D = load(path).instantiate()
	m.scale = Vector3.ONE * GLB_SCALE * KIND_SCALE.get(gk, 1.0) * part.get("wide", Vector3.ONE)
	m.rotation.y = PI   # GLB faces +Z
	model.add_child(m)
	if body == "sheru":
		var worn: Dictionary = Game.wardrobe   # the wardrobe is global: other people's clothes are swapped in for the build only
		if kind == "old_lion":
			Game.wardrobe = ELDER_WEAR.duplicate(true)
		elif not part.is_empty():
			Game.wardrobe = CAST_WEAR.duplicate(true)
			Game.wardrobe.merge(part.get("wear", {}), true)
			Game.wardrobe["acc"] = part.get("acc", [])
			_cast_head(m, gk)
		var st = preload("res://scripts/stores.gd")
		st.wardrobe_attach(m, part.is_empty())   # G1c modular 3D garments + hem spring bones
		Toon.apply(m)
		st.wardrobe_style(m)    # fabric/colour uniforms on garment meshes only
		Game.wardrobe = worn
		if kind == "old_lion":
			_elder(m)
		elif not part.is_empty():
			_cast_style(m, part)
	elif girl:
		_girl(m, gk)
		var worn: Dictionary = Game.wardrobe
		Game.wardrobe = ELDER_WEAR.duplicate(true)
		Toon.apply(m)
		preload("res://scripts/stores.gd").wardrobe_style(m)
		Game.wardrobe = worn
		_cast_style(m, part)
	else:
		Toon.apply(m)
	for gi in m.find_children("*", "GeometryInstance3D", true, false):   # phone budget: 15-30k tris each
		(gi as GeometryInstance3D).visibility_range_end = vis_range
	_add_far(m, kind if kind == "old_lion" else gk)
	var ap := anim(model)
	_add_jump(m, ap)
	_add_moves(ap)
	_calm_talk(ap)
	for c in ["idle", "walk_fwd", "walk_back", "dazed", "stand", "talk", "tied", "walk", "run", "idle_casual", "swim", "tread"]:
		if ap.has_animation(c):
			ap.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	return model


const CAST_WEAR := {"top": "suit", "bottom": "trousers", "shoes": "oxford", "acc": [], "top_style": "default", "bottom_style": "default", "owned": [], "bare_eyes": true}
## Who wears Sheru's cut: fur of the hands and tail, coat, trousers, shirt. Heads: tools/make_heads.py.
const CAST := {
	"vikrant": {"fur": Color(0.90, 0.50, 0.17), "coat": Color(0.075, 0.075, 0.09), "legs": Color(0.07, 0.07, 0.085), "shirt": Color(0.52, 0.04, 0.06), "acc": ["chains"]},
	"karan": {"fur": Color(0.66, 0.56, 0.42), "coat": Color(0.36, 0.22, 0.13), "legs": Color(0.20, 0.22, 0.26), "shirt": Color(0.09, 0.09, 0.10)},
	"hyena": {"fur": Color(0.66, 0.58, 0.44), "coat": Color(0.17, 0.22, 0.16), "legs": Color(0.10, 0.12, 0.11), "shirt": Color(0.74, 0.72, 0.66)},
	"jackal": {"fur": Color(0.84, 0.54, 0.30), "coat": Color(0.38, 0.10, 0.09), "legs": Color(0.11, 0.11, 0.12), "shirt": Color(0.78, 0.76, 0.72)},
	"rhino": {"fur": Color(0.47, 0.47, 0.52), "coat": Color(0.07, 0.12, 0.26), "legs": Color(0.06, 0.10, 0.21), "shirt": Color(0.50, 0.55, 0.64)},
	"leopard": {"fur": Color(0.90, 0.68, 0.32), "coat": Color(0.10, 0.10, 0.11), "legs": Color(0.09, 0.09, 0.10), "shirt": Color(0.22, 0.22, 0.24)},
	"panther": {"fur": Color(0.13, 0.13, 0.15), "coat": Color(0.22, 0.09, 0.34), "legs": Color(0.13, 0.06, 0.20), "shirt": Color(0.08, 0.08, 0.09), "acc": ["chains"]},
	"bhalu": {"fur": Color(0.36, 0.23, 0.14), "coat": Color(0.25, 0.14, 0.07), "legs": Color(0.13, 0.14, 0.20), "shirt": Color(0.58, 0.36, 0.08), "acc": ["chains"], "no_tail": true, "wide": Vector3(1.12, 1.0, 1.18)},
	"naag": {"fur": Color(0.20, 0.42, 0.12), "coat": Color(0.80, 0.77, 0.68), "legs": Color(0.16, 0.27, 0.52), "shirt": Color(0.80, 0.77, 0.68), "vest": Color(0.36, 0.07, 0.09), "no_tail": true, "wear": {"top": "kurta", "bottom": "dhoti", "shoes": "kolhapuri"}},
	"zara": {"fur": Color(0.80, 0.79, 0.79), "coat": Color(0.33, 0.07, 0.42), "legs": Color(0.80, 0.74, 0.62), "shirt": Color(0.72, 0.16, 0.42), "girl": true},
	"meera": {"fur": Color(0.12, 0.12, 0.14), "coat": Color(0.44, 0.03, 0.06), "legs": Color(0.07, 0.07, 0.08), "shirt": Color(0.09, 0.08, 0.09), "girl": true},
}
static var _heads := {}   # kind -> [mesh, skin, material]


const FAR := 16.0          # metres: past this a cast member is one light mesh, one draw call (up close: 5-7)
static var _fars := {}     # kind -> [mesh, skin]
static var _far_mat: StandardMaterial3D
static var _bits := {}     # Hands (no tail), Girl_Top / Bot / Shoe / Hands -> [mesh, skin]
static var _paw_mat: Material


## The talk clip waves both hands in front of the face: bring its arms halfway back to the standing pose (once, the clip is shared).
static func _calm_talk(ap: AnimationPlayer) -> void:
	if not (ap.has_animation("talk") and ap.has_animation("stand")):
		return
	var a := ap.get_animation("talk")
	if a.has_meta("calm"):
		return
	a.set_meta("calm", true)
	var rest := ap.get_animation("stand")
	for t in a.get_track_count():
		var path := a.track_get_path(t)
		if a.track_get_type(t) != Animation.TYPE_ROTATION_3D or not "Arm" in str(path):
			continue
		var r := rest.find_track(path, Animation.TYPE_ROTATION_3D)
		if r < 0:
			continue
		var q := rest.rotation_track_interpolate(r, 0.0)
		for k in a.track_get_key_count(t):
			a.track_set_key_value(t, k, q.slerp(a.track_get_key_value(t, k), 0.5))


static func _load_heads() -> void:
	if _heads.is_empty():
		var inst := Node.new()
		inst.add_child(load("res://assets/characters/heads.glb").instantiate())
		inst.add_child(load("res://assets/characters/girls.glb").instantiate())
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			if str(mi.name).begins_with("Girl_") or mi.name == "Hands":
				_bits[str(mi.name)] = [mi.mesh, mi.skin]
		var sh: Node = load("res://assets/characters/sheru/sheru.glb").instantiate()
		_paw_mat = (sh.find_child("Sheru_Body", true, false) as MeshInstance3D).get_active_material(0)
		sh.free()
		for mi in inst.find_children("Far_*", "MeshInstance3D", true, false):
			_fars[str(mi.name).trim_prefix("Far_")] = [mi.mesh, mi.skin]
		for mi in inst.find_children("Head_*", "MeshInstance3D", true, false):
			var k := str(mi.name).trim_prefix("Head_")
			var dir := "res://assets/characters/%s/%s_%s_" % [k, k, k]
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = load(dir + "albedo.png")
			mat.normal_enabled = true
			mat.normal_texture = load(dir + "normal.png")
			mat.metallic = 1.0
			mat.metallic_texture = load(dir + "metallic-%s_roughness.png" % k)
			_heads[k] = [mi.mesh, mi.skin, mat]
		inst.free()


static func _add_far(m: Node3D, k: String) -> void:
	if not (CAST.has(k) or k == "old_lion"):
		return
	_load_heads()
	if _far_mat == null:
		_far_mat = StandardMaterial3D.new()
		_far_mat.vertex_color_use_as_albedo = true
		_far_mat.roughness = 0.9
	for gi in m.find_children("*", "GeometryInstance3D", true, false):
		gi.visibility_range_end = FAR if vis_range <= 0.0 else minf(FAR, vis_range)
	var f := MeshInstance3D.new()
	f.name = "Far"
	f.mesh = _fars[k][0]
	f.skin = _fars[k][1]
	f.skeleton = NodePath("..")
	f.material_override = _far_mat
	f.visibility_range_begin = FAR
	f.visibility_range_end = vis_range
	m.find_children("*", "Skeleton3D", true, false)[0].add_child(f)


## Sheru's head and mane off, this one's own head on.
static func _cast_head(m: Node3D, gk: String) -> void:
	_load_heads()
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	for n in ["Sheru_Head", "Sheru_Hair"]:
		var old := m.find_child(n, true, false)
		old.get_parent().remove_child(old)
		old.free()
	if CAST[gk].get("no_tail", false):
		var b := m.find_child("Sheru_Body", true, false) as MeshInstance3D
		b.mesh = _bits["Hands"][0]
		b.skin = _bits["Hands"][1]
		b.set_surface_override_material(0, _paw_mat)
	_put_head(sk, gk)


static func _put_head(sk: Skeleton3D, gk: String) -> void:
	var h := MeshInstance3D.new()
	h.name = "Cast_Head"
	h.mesh = _heads[gk][0]
	h.skin = _heads[gk][1]
	h.set_surface_override_material(0, _heads[gk][2])
	h.skeleton = NodePath("..")
	sk.add_child(h)


## Zara, Meera: their own skeleton, dressed from girls.glb.
static func _girl(m: Node3D, gk: String) -> void:
	_load_heads()
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var old: Node = m.find_children("*_Game", "MeshInstance3D", true, false)[0]
	old.get_parent().remove_child(old)
	old.free()
	for e in [["Girl_Top", "top", "bandhgala"], ["Girl_Bot", "bottom", "churidar"], ["Girl_Shoe", "shoes", "jutti"], ["Girl_Hands", "", ""]]:
		var g := MeshInstance3D.new()
		g.name = e[0]
		g.mesh = _bits[e[0]][0]
		g.skin = _bits[e[0]][1]
		g.skeleton = NodePath("..")
		if e[1] == "":
			g.name = "Sheru_Body"   # coloured as fur by _cast_style
			g.set_surface_override_material(0, _paw_mat)
		else:
			g.set_meta("_wardrobe_part", true)
			g.set_meta("_w_slot", e[1])
			g.set_meta("_w_id", e[2])
		sk.add_child(g)
	_put_head(sk, gk)


static func _cast_style(m: Node3D, part: Dictionary) -> void:
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		for s in mi.get_surface_override_material_count():
			var mat := mi.get_surface_override_material(s) as ShaderMaterial
			if mat == null:
				continue
			match str(mi.get_meta("_w_slot", mi.name)):
				"top":
					mat.set_shader_parameter("outfit_suit", part["coat"])
					mat.set_shader_parameter("w_shirt", part["shirt"])
					if part.get("girl", false):   # silk with a small gold motif, sash and cuffs in the second colour
						mat.set_shader_parameter("w_accent", part["shirt"])
						mat.set_shader_parameter("fab_w", Vector4(0.7, 0, 0.10, 0))
						mat.set_shader_parameter("motif_color", Color(0.80, 0.60, 0.26))
						mat.set_shader_parameter("silk", 0.6)
					elif part.has("vest"):
						mat.set_shader_parameter("w_accent", part["vest"])
				"bottom":
					mat.set_shader_parameter("outfit_suit", part["legs"])
					if part.get("girl", false):
						mat.set_shader_parameter("w_accent", part["legs"])
					if part.has("wear"):   # Naag's checked lungi cloth
						mat.set_shader_parameter("fab_w", Vector4(0.6, 0.7, 0, 0))
						mat.set_shader_parameter("stripe_color", Color(0.62, 0.70, 0.86))
				"Cast_Head":
					if part["fur"].r > 0.75:   # white fur blew out: no shape left in the face
						mat.set_shader_parameter("albedo", Color(0.84, 0.83, 0.84))
						mat.set_shader_parameter("shade_color", Color(0.62, 0.61, 0.70))
				"shoes":
					if part.has("wear"):   # bare feet in the sandals
						mat.set_shader_parameter("w_dark", part["fur"])
				"Sheru_Body", "Sheru_BodyUnder":   # hands and tail: the cream fur, turned to this one's colour
					var f: Color = part["fur"]
					mat.set_shader_parameter("albedo", Color(minf(1.0, f.r / 0.80), minf(1.0, f.g / 0.735), minf(1.0, f.b / 0.645)))


const ELDER_WEAR := {"top": "bandhgala", "bottom": "churidar", "shoes": "jutti", "acc": [], "top_style": "default", "bottom_style": "default", "owned": [], "bare_eyes": true}


## Dada ji: Sheru's own model, aged. Silver fur, ivory bandhgala, a stoop and a walking stick.
static func _elder(m: Node3D) -> void:
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		for s in mi.get_surface_override_material_count():
			var mat := mi.get_surface_override_material(s) as ShaderMaterial
			if mat == null:
				continue
			if mi.has_meta("_wardrobe_part"):
				if mi.get_meta("_w_slot") == "top":
					mat.set_shader_parameter("outfit_suit", Color(0.80, 0.74, 0.62))
					mat.set_shader_parameter("w_accent", Color(0.42, 0.10, 0.10))
					mat.set_shader_parameter("fab_w", Vector4(0.9, 0, 0.30, 0))      # raw silk with a small woven motif
					mat.set_shader_parameter("motif_color", Color(0.66, 0.52, 0.30))
			else:
				mat.set_shader_parameter("age", 1.0)
	unscar(m)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var el := Elder.new()
	el.root = m
	sk.add_child(el)


## Sheru's scar is his own: his son and Dada ji get the same face without it.
static func unscar(m: Node3D) -> void:
	var h := m.find_child("Sheru_Head", true, false) as MeshInstance3D
	if h:
		(h.get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("albedo_tex", load("res://assets/characters/sheru/head_clean.png"))


## After the clip has posed him: bent back, head up, right hand on the stick (only while he stands or walks).
class Elder extends SkeletonModifier3D:
	const CALM := ["idle", "idle_casual", "stand", "talk", "walk", "walk_fwd", "walk_back", "wave"]
	const LEN := 0.98          # metres, top to tip, in the model's own size
	var root: Node3D           # the GLB scene: +Z is his front
	var stick: MeshInstance3D
	var ap: AnimationPlayer
	var k := 1.0

	func _ready() -> void:
		ap = root.find_children("*", "AnimationPlayer", true, false)[0]
		stick = MeshInstance3D.new()
		stick.mesh = stick_mesh()
		stick.top_level = true
		stick.visibility_range_end = 40.0
		add_child(stick)

	static func stick_mesh() -> Mesh:
		var st := SurfaceTool.new()
		var pts: Array[Vector3] = [Vector3(0, -LEN, 0), Vector3(0.004, -0.55, 0.002), Vector3(0, 0.03, 0)]
		for i in range(1, 9):       # the crook, bending back over the hand
			var a := PI * i / 8.0
			pts.append(Vector3(0, 0.03 + sin(a) * 0.055, 0.055 - cos(a) * 0.055))
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in pts.size():
			var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var side := Vector3.RIGHT
			var up := side.cross(t).normalized()
			var r := lerpf(0.011, 0.017, clampf(float(i) / 2.0, 0, 1))
			for q in 8:
				var a := TAU * q / 8.0
				st.set_normal(side * cos(a) + up * sin(a))
				st.add_vertex(pts[i] + (side * cos(a) + up * sin(a)) * r)
		for i in pts.size() - 1:
			for q in 8:
				var a := i * 8 + q
				var b := i * 8 + (q + 1) % 8
				for v in [a, a + 8, b, b, a + 8, b + 8]:
					st.add_index(v)
		var me := st.commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.30, 0.15, 0.07)
		mat.roughness = 0.45
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		me.surface_set_material(0, mat)
		return me

	func _turn(sk: Skeleton3D, bone: String, axis: Vector3, deg: float) -> void:
		var i := sk.find_bone("mixamorig_" + bone)
		var g := sk.get_bone_global_pose(i)
		g.basis = Basis(axis, deg_to_rad(deg)) * g.basis
		sk.set_bone_global_pose(i, g)

	## Turn a bone so that its child points along `to` (skeleton space).
	func _aim(sk: Skeleton3D, bone: String, child: String, to: Vector3, w: float) -> void:
		var i := sk.find_bone("mixamorig_" + bone)
		var g := sk.get_bone_global_pose(i)
		var now := (sk.get_bone_global_pose(sk.find_bone("mixamorig_" + child)).origin - g.origin).normalized()
		g.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(now, to.normalized()), w)) * g.basis
		sk.set_bone_global_pose(i, g)

	func _process_modification_with_delta(delta: float) -> void:
		var sk := get_skeleton()
		var calm := ap.current_animation in CALM or ap.current_animation == ""
		k = move_toward(k, 1.0 if calm else 0.0, delta * 4.0)
		var inv := sk.global_basis.inverse()
		var body := root.global_basis.orthonormalized()
		var up := (inv * Vector3.UP).normalized()
		var fwd := (inv * body.z).normalized()
		var right := (inv * -body.x).normalized()     # his right hand
		var lean := up.cross(fwd).normalized()        # turning about this bends him forward
		for b in [["Spine", 7.0], ["Spine1", 7.0], ["Spine2", 6.0], ["Neck", -6.0], ["Head", -9.0]]:
			_turn(sk, b[0], lean, b[1] * (0.35 + 0.65 * k))
		var step := 0.0
		if ap.current_animation.begins_with("walk"):   # the stick swings with the steps
			step = sin(TAU * ap.current_animation_position / maxf(0.1, ap.current_animation_length)) * 0.30
		_aim(sk, "RightArm", "RightForeArm", -up + right * 0.30 + fwd * (0.25 + step * 0.6), k)
		_aim(sk, "RightForeArm", "RightHand", -up * 0.55 + right * 0.10 + fwd * (0.80 + step), k)
		var hand := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_RightHand"))
		var size := root.global_basis.get_scale().y
		var grip := hand.origin + hand.basis.y.normalized() * 0.085 * size
		var foot := root.global_position.y
		stick.visible = sk.is_visible_in_tree() and k > 0.5
		var h := maxf(0.2, grip.y - foot) / (LEN * size)      # the tip always meets the floor
		stick.global_transform = Transform3D(body.scaled(Vector3(size, size * h, size)), grip)


## Jump clips for any Mixamo rig, keyed here (no such clip in the GLBs): "jump" = crouch, launch, tuck, reach for the ground; "land".
## Key: [time, on the ground?, spine, thigh L/R, shin L/R, foot, arms, arms out, forearm] in degrees round the hips' left-right axis,
## added to the stand pose (never 180+ between two keys: the turn would go the short way, round his back). Children follow their parent; + leans the body forward, - lifts a leg or an arm to the front.
const JUMP_KEYS := {
	"jump": [[0.0, true, 0, 0, 0, 0, 0, 0, 0, 0, 0], [0.09, true, 24, -50, -50, 84, 84, -34, 32, 8, -20],
		[0.2, false, -8, 8, 4, 6, 10, 38, -100, 14, -30], [0.42, false, 14, -78, -36, 98, 88, 12, -70, 32, -38],
		[0.74, false, 6, -30, -10, 34, 24, 4, -38, 36, -25]],
	"land": [[0.0, false, 6, -30, -10, 34, 24, 4, -38, 36, -25], [0.08, true, 32, -62, -54, 104, 96, -42, 14, 26, -30],
		[0.36, true, 0, 0, 0, 0, 0, 0, 0, 0, 0]],
	# 12th number: the whole body tips forward round the hips. swim = breaststroke, tread = upright, paddling
	"swim": [[0.0, false, -6, 4, 4, 6, 6, 50, -168, 4, -4, 74], [0.3, false, -8, 6, 6, 8, 8, 50, -150, -52, -8, 70],
		[0.6, false, -14, -20, -20, 60, 60, 20, -84, -22, -76, 62], [0.8, false, -10, -48, -48, 104, 104, -10, -112, -4, -60, 64],
		[1.05, false, -6, 4, 4, 6, 6, 50, -168, 4, -4, 74]],
	"tread": [[0.0, false, 4, -46, -8, 70, 34, 24, -44, 34, -46, 12], [0.55, false, 4, -8, -46, 34, 70, 24, -52, 66, -30, 12],
		[1.1, false, 4, -46, -8, 70, 34, 24, -44, 34, -46, 12]],
}
const SWIM_DEPTH := 1.35   # how far under the surface a swimmer's origin (his feet when standing) sits


## The extra attacks (assets/characters/moves.glb), re-pointed to this model's own rig. Turns only + the hips' height: every body keeps its joints.
static var _moves := {}    # rig path: AnimationLibrary, shared by everyone on that rig
static func _add_moves(ap: AnimationPlayer) -> void:
	const FILE := "res://assets/characters/moves.glb"
	if ap == null or not ap.has_animation("punch1") or not ResourceLoader.exists(FILE):
		return
	var path := ""
	var own := ap.get_animation("idle")
	for t in own.get_track_count():
		if own.track_get_path(t).get_concatenated_subnames().ends_with("Hips"):
			path = str(own.track_get_path(t).get_concatenated_names())
	if path == "":
		return
	if not _moves.has(path):
		var lib := AnimationLibrary.new()
		var inst: Node = load(FILE).instantiate()
		var src: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
		for n in src.get_animation_list():
			var a: Animation = src.get_animation(n).duplicate(true)
			for t in range(a.get_track_count() - 1, -1, -1):
				var b := str(a.track_get_path(t).get_concatenated_subnames())
				var keep := a.track_get_type(t) == Animation.TYPE_ROTATION_3D or (a.track_get_type(t) == Animation.TYPE_POSITION_3D and b.ends_with("Hips"))
				if b == "" or not keep:
					a.remove_track(t)
				else:
					a.track_set_path(t, NodePath(path + ":" + b))
			lib.add_animation(n, a)
		inst.free()
		_moves[path] = lib
	for n in _moves[path].get_animation_list():
		if not ap.has_animation(n):
			ap.get_animation_library("").add_animation(n, _moves[path].get_animation(n))


static func _add_jump(m: Node3D, ap: AnimationPlayer) -> void:
	if ap == null or ap.has_animation("jump") or not ap.has_animation("stand"):
		return
	var src := ap.get_animation("stand")
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var id := {}      # short name: bone
	for i in sk.get_bone_count():
		id[sk.get_bone_name(i).replace("mixamorig_", "").replace("mixamorig:", "")] = i
	if not (id.has("Hips") and id.has("Head") and id.has("LeftToeBase")):
		return
	var at := func(n: String) -> Vector3: return sk.get_bone_global_rest(id[n]).origin
	var up: Vector3 = (at.call("Head") - at.call("Hips")).normalized()
	var toe: Vector3 = at.call("LeftToeBase") - at.call("LeftFoot")
	var fwd := (toe - up * toe.dot(up)).normalized()
	var left := up.cross(fwd)
	var l1: float = (at.call("LeftUpLeg") - at.call("LeftLeg")).length()
	var l2: float = (at.call("LeftLeg") - at.call("LeftFoot")).length()
	var rot := {}     # bone: stand rotation
	var path := {}    # bone: track path
	var still := []   # [path, type, value]: stand's position / scale tracks, held
	var hips_pos: Vector3 = sk.get_bone_rest(id["Hips"]).origin
	for t in src.get_track_count():
		var b := sk.find_bone(src.track_get_path(t).get_concatenated_subnames())
		if b < 0:
			continue
		match src.track_get_type(t):
			Animation.TYPE_ROTATION_3D:
				rot[b] = src.rotation_track_interpolate(t, 0.0)
				path[b] = src.track_get_path(t)
			Animation.TYPE_POSITION_3D:
				if b == id["Hips"]:
					hips_pos = src.position_track_interpolate(t, 0.0)
				else:
					still.append([src.track_get_path(t), Animation.TYPE_POSITION_3D, src.position_track_interpolate(t, 0.0)])
			Animation.TYPE_SCALE_3D:
				still.append([src.track_get_path(t), Animation.TYPE_SCALE_3D, src.scale_track_interpolate(t, 0.0)])
	if not path.has(id["Hips"]):
		return
	var hp := sk.get_bone_parent(id["Hips"])
	var to_parent := sk.get_bone_global_rest(hp).basis.inverse() if hp >= 0 else Basis.IDENTITY
	for clip in JUMP_KEYS:
		var an := Animation.new()
		an.length = JUMP_KEYS[clip][-1][0]
		var tr := {}
		for b in path:
			tr[b] = an.add_track(Animation.TYPE_ROTATION_3D)
			an.track_set_path(tr[b], path[b])
		var ht := an.add_track(Animation.TYPE_POSITION_3D)
		an.track_set_path(ht, path[id["Hips"]])
		for e in still:
			var st := an.add_track(e[1])
			an.track_set_path(st, e[0])
			an.track_insert_key(st, 0.0, e[2])
		for k in JUMP_KEYS[clip]:
			var tip: float = deg_to_rad(k[11]) if k.size() > 11 else 0.0
			var fwd2 := Quaternion(left, tip) * fwd
			var turn := {"Hips": Quaternion(left, tip), "Spine": Quaternion(left, deg_to_rad(k[2])), "Head": Quaternion(left, deg_to_rad(-0.7 * k[2]) - tip * 0.7),
				"LeftUpLeg": Quaternion(left, deg_to_rad(k[3])), "RightUpLeg": Quaternion(left, deg_to_rad(k[4])),
				"LeftLeg": Quaternion(left, deg_to_rad(k[5])), "RightLeg": Quaternion(left, deg_to_rad(k[6])),
				"LeftFoot": Quaternion(left, deg_to_rad(k[7])), "RightFoot": Quaternion(left, deg_to_rad(k[7])),
				"LeftArm": Quaternion(fwd2, deg_to_rad(k[9])) * Quaternion(left, deg_to_rad(k[8])),
				"RightArm": Quaternion(fwd2, deg_to_rad(-k[9])) * Quaternion(left, deg_to_rad(k[8])),
				"LeftForeArm": Quaternion(left, deg_to_rad(k[10])), "RightForeArm": Quaternion(left, deg_to_rad(k[10]))}
			var by_bone := {}
			for n in turn:
				if id.has(n):
					by_bone[id[n]] = turn[n]
			var g := {}   # bone: posed rotation in skeleton space (parents come first)
			for b in sk.get_bone_count():
				var p := sk.get_bone_parent(b)
				var pq: Quaternion = g[p] if p >= 0 else Quaternion.IDENTITY
				var q: Quaternion = pq * (rot[b] if rot.has(b) else sk.get_bone_rest(b).basis.get_rotation_quaternion())
				if by_bone.has(b):
					q = by_bone[b] * q
				g[b] = q.normalized()
				if tr.has(b):
					an.rotation_track_insert_key(tr[b], k[0], (pq.inverse() * g[b]).normalized())
			var drop := 0.0   # bent knees on the ground: the hips come down, the soles stay
			if k[1]:
				drop = l1 * (1.0 - cos(deg_to_rad(k[3]))) + l2 * (1.0 - cos(deg_to_rad(k[3] + k[5])))
			an.position_track_insert_key(ht, k[0], hips_pos - to_parent * (up * drop))
		ap.get_animation_library("").add_animation(clip, an)


static func anim(model: Node3D) -> AnimationPlayer:
	var a := model.find_children("*", "AnimationPlayer", true, false)
	return a[0] if a.size() > 0 else null


## Walk or run clip at the rate that makes the feet cover `spd` m/s (no skating / "moonwalk"). Every mover uses this.
## Clips cover 1.6 (walk) / 6.5 (run) m/s at GLB_SCALE; a smaller body (kids) takes quicker steps.
static func gait(ap: AnimationPlayer, spd: float) -> void:
	if ap == null:
		return
	var body := ap.get_parent() as Node3D
	var k: float = body.global_basis.get_scale().x / GLB_SCALE if body and body.is_inside_tree() else 1.0
	var v := spd / maxf(k, 0.1)
	var clip := "run" if v > (3.2 if ap.current_animation == "run" else 4.0) else "walk"   # hysteresis: no flicker
	if not ap.has_animation(clip):
		return
	if ap.current_animation != clip:
		ap.play(clip, 0.2)
	ap.speed_scale = clampf(v / (6.5 if clip == "run" else 1.6), 0.5, 2.6)


static func mat(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [c.to_html(), rough, metal]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	_mat_cache[key] = m
	return m


static func part(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3,
		scl := Vector3.ONE, rot := Vector3.ZERO, rough := 0.8, metal := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, rough, metal)
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	parent.add_child(mi)
	return mi


## World-space tiled photo texture (assets/world/tex/<name>.jpg, CC0 Poly Haven): `tile` metres per repeat.
## Roads, brick, planks and concrete get real relief (pom.gdshader, maps by tools/make_relief.py) unless deep = false.
const RELIEF := {"asphalt": 0.035, "brick": 0.05, "planks": 0.03, "concrete": 0.02, "rock": 0.06}


static func tex_mat(name: String, tile: float, tint := Color.WHITE, rough := 0.85, deep := true) -> Material:
	deep = deep and RELIEF.has(name)
	var key := "tex_%s_%s_%s_%s" % [name, tile, tint.to_html(), deep]
	if _mat_cache.has(key):
		return _mat_cache[key]
	if deep:
		var d := ShaderMaterial.new()
		d.shader = load("res://assets/world/tex/pom.gdshader")
		d.set_shader_parameter("albedo_tex", load("res://assets/world/tex/%s.jpg" % name))
		d.set_shader_parameter("relief_tex", load("res://assets/world/tex/%s_n.png" % name))
		d.set_shader_parameter("albedo", tint)
		d.set_shader_parameter("tile", tile)
		d.set_shader_parameter("depth", RELIEF[name] * minf(tile / 3.0, 1.5))
		d.set_shader_parameter("roughness", rough)
		_mat_cache[key] = d
		return d
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/world/tex/%s.jpg" % name)
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / tile
	_mat_cache[key] = m
	return m


static func sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return s


static func capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 12
	c.rings = 4
	return c


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func pivot(parent: Node3D, name: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = name
	p.position = pos
	parent.add_child(p)
	return p


## kind: "lion" or "tiger"
static func build(kind: String, fur: Color, suit: Color, accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var fur_light := fur.lightened(0.35)
	var black := Color(0.06, 0.06, 0.07)
	var gold := Color(1.0, 0.78, 0.25)

	# Legs (trousers + shoes)
	for side in [-1, 1]:
		var leg := pivot(root, "LegL" if side < 0 else "LegR", Vector3(0.17 * side, 0.95, 0))
		part(leg, capsule(0.13, 0.9), suit.darkened(0.15), Vector3(0, -0.45, 0))
		part(leg, box(Vector3(0.22, 0.12, 0.34)), Color(0.25, 0.13, 0.06), Vector3(0, -0.9, -0.06), Vector3.ONE, Vector3.ZERO, 0.3)

	# Torso (suit), shirt, pocket square
	part(root, capsule(0.33, 0.95), suit, Vector3(0, 1.38, 0), Vector3(1, 1, 0.75), Vector3.ZERO, 0.5)
	part(root, box(Vector3(0.16, 0.34, 0.05)), Color(0.95, 0.95, 0.92), Vector3(0, 1.62, -0.235))
	part(root, box(Vector3(0.1, 0.07, 0.03)), accent, Vector3(0.16, 1.58, -0.25))

	# Arms with paws, gold kada on right wrist
	for side in [-1, 1]:
		var arm := pivot(root, "ArmL" if side < 0 else "ArmR", Vector3(0.43 * side, 1.72, 0))
		part(arm, capsule(0.1, 0.75), suit, Vector3(0, -0.35, 0), Vector3.ONE, Vector3.ZERO, 0.5)
		part(arm, sphere(0.12), fur, Vector3(0, -0.76, 0))
		if side > 0:
			var t := TorusMesh.new()
			t.inner_radius = 0.09
			t.outer_radius = 0.13
			part(arm, t, gold, Vector3(0, -0.64, 0), Vector3.ONE, Vector3.ZERO, 0.2, 1.0)

	# Head
	var head := pivot(root, "Head", Vector3(0, 2.1, 0))
	part(head, sphere(0.3), fur, Vector3.ZERO)
	part(head, sphere(0.16), fur_light, Vector3(0, -0.08, -0.25), Vector3(1.1, 0.8, 1))
	part(head, box(Vector3(0.11, 0.06, 0.06)), black, Vector3(0, -0.02, -0.4))
	# Aviators
	part(head, box(Vector3(0.44, 0.09, 0.05)), black, Vector3(0, 0.08, -0.27), Vector3.ONE, Vector3.ZERO, 0.1, 0.6)
	# Ears
	for side in [-1, 1]:
		part(head, sphere(0.085), fur.darkened(0.1), Vector3(0.21 * side, 0.27, 0.03))

	var spot := Color(0.18, 0.11, 0.05)
	match kind:
		"lion", "old_lion":
			var mane := fur.darkened(0.55) if kind == "lion" else Color(0.72, 0.7, 0.66)
			part(head, sphere(0.46), mane, Vector3(0, -0.02, 0.2), Vector3(1.05, 1.1, 0.8), Vector3.ZERO, 1.0)
			part(root, sphere(0.38), mane, Vector3(0, 1.82, 0.14), Vector3(1.1, 1, 0.8), Vector3.ZERO, 1.0)
		"tiger":
			for i in 3:
				part(head, box(Vector3(0.05, 0.03, 0.22)), black, Vector3(-0.08 + 0.08 * i, 0.28, -0.05))
			for side in [-1, 1]:
				part(head, box(Vector3(0.03, 0.18, 0.04)), black, Vector3(0.29 * side, 0.02, -0.05))
			part(head, sphere(0.14), Color(0.95, 0.93, 0.88), Vector3(0, -0.12, -0.2), Vector3(1.4, 0.7, 1))
		"hyena":
			for p in [Vector3(-0.15, 0.15, -0.18), Vector3(0.16, 0.1, -0.2), Vector3(0.0, 0.25, -0.12), Vector3(-0.22, -0.05, -0.1)]:
				part(head, sphere(0.045), spot, p)
			for side in [-1, 1]:
				part(head, sphere(0.12), fur.darkened(0.25), Vector3(0.22 * side, 0.27, 0.03))
			part(head, sphere(0.15), fur.darkened(0.35), Vector3(0, -0.06, -0.3), Vector3(0.9, 0.7, 1.2))
			# mohawk ridge
			part(head, box(Vector3(0.06, 0.12, 0.45)), fur.darkened(0.5), Vector3(0, 0.3, 0.1))
		"jackal":
			for side in [-1, 1]:
				part(head, cone(0.08, 0.28), fur.darkened(0.2), Vector3(0.17 * side, 0.36, 0.02))
			part(head, sphere(0.13), fur.lightened(0.3), Vector3(0, -0.06, -0.33), Vector3(0.8, 0.7, 1.5))
		"rhino":
			part(head, sphere(0.2), fur.lightened(0.1), Vector3(0, -0.08, -0.28), Vector3(1.2, 0.9, 1.1))
			part(head, cone(0.08, 0.32), Color(0.9, 0.88, 0.8), Vector3(0, 0.12, -0.42), Vector3.ONE, Vector3(-0.5, 0, 0))
			part(head, cone(0.05, 0.16), Color(0.9, 0.88, 0.8), Vector3(0, 0.22, -0.3), Vector3.ONE, Vector3(-0.3, 0, 0))
		"leopard":
			for p in [Vector3(-0.15, 0.15, -0.18), Vector3(0.16, 0.12, -0.2), Vector3(0.0, 0.26, -0.1), Vector3(-0.24, 0.0, -0.08), Vector3(0.24, -0.02, -0.08), Vector3(0.08, 0.2, -0.22)]:
				part(head, sphere(0.035), spot, p)

	# Tail
	var tail := pivot(root, "Tail", Vector3(0, 1.0, 0.24))
	tail.rotation.x = -0.9  # tip toward +Z (back); model faces -Z
	part(tail, capsule(0.045, 0.85), fur, Vector3(0, -0.4, 0))
	if kind == "lion" or kind == "old_lion":
		part(tail, sphere(0.09), fur.darkened(0.55), Vector3(0, -0.85, 0))
	if kind == "rhino":
		root.scale = Vector3(1.25, 1.12, 1.25)
	elif kind == "jackal":
		root.scale = Vector3(0.92, 0.95, 0.92)
	return root


static func cone(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 10
	return c


static func animate_walk(model: Node3D, phase: float, amount: float) -> void:
	var s := sin(phase) * 0.75 * amount
	model.get_node("LegL").rotation.x = s
	model.get_node("LegR").rotation.x = -s
	model.get_node("ArmL").rotation.x = -s * 0.8
	model.get_node("ArmR").rotation.x = s * 0.8
	model.get_node("Tail").rotation.z = sin(phase * 0.5) * 0.4


## Put weapon `id` (Game.WEAPONS) in the model's right hand. Model must be in the tree.
static func arm(model: Node3D, id: String) -> void:
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var sk: Skeleton3D = sks[0]
	var bone := -1
	for i in sk.get_bone_count():
		if sk.get_bone_name(i).ends_with("RightHand"):
			bone = i
	if bone < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_idx = bone
	sk.add_child(att)
	var w := Node3D.new()   # weapon in metres, cancels the armature/GLB scale
	att.add_child(w)
	w.scale = Vector3.ONE / att.global_transform.basis.get_scale()
	if preload("res://scripts/weapon_models.gd").attach(w, id):   # owner's 3D weapon design; boxes below are the fallback
		return
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.76, 0.3)
	gold.metallic = 0.45   # full metal reads black without an env map
	gold.roughness = 0.3
	var part := func(mesh: Mesh, pos: Vector3, rot := Vector3.ZERO, mat: Material = gold) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = pos
		mi.rotation = rot
		w.add_child(mi)
	match id:
		"mukke":   # four gold rings across the knuckles
			for k in 4:
				var t := TorusMesh.new()
				t.inner_radius = 0.022
				t.outer_radius = 0.034
				part.call(t, Vector3(-0.045 + k * 0.03, 0.09, 0.0), Vector3(0, 0, PI / 2))
		"chhadi":  # ivory cane with gold knob, held across the fist
			var ivory := StandardMaterial3D.new()
			ivory.albedo_color = Color(0.95, 0.92, 0.85)
			ivory.roughness = 0.35
			var c := CylinderMesh.new()
			c.top_radius = 0.02
			c.bottom_radius = 0.016
			c.height = 1.1
			part.call(c, Vector3(0.25, 0.06, 0), Vector3(0, 0, PI / 2), ivory)
			var knob := SphereMesh.new()
			knob.radius = 0.045
			knob.height = 0.09
			part.call(knob, Vector3(-0.32, 0.06, 0))
		"hathoda":  # gold hammer: grip through the fist, head on top
			var g := CylinderMesh.new()
			g.top_radius = 0.022
			g.bottom_radius = 0.022
			g.height = 0.55
			part.call(g, Vector3(-0.14, 0.06, 0), Vector3(0, 0, PI / 2))
			var head := BoxMesh.new()
			head.size = Vector3(0.16, 0.16, 0.32)
			part.call(head, Vector3(-0.44, 0.06, 0))
