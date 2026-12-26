extends Node
## CHOTA SHERU: Sheru's own son at Singh Niwas (owner 2026-12-24). Sheru is the dad: "phone band karo", "padhai karo",
## maths questions, pocket money, playtime. Left alone he sneaks back to the phone. Study fills MARKS; 100 = class topper.
## Made by guns.setup; pills + taps go through guns.gd (`gun_son_*`). Saved in Game.chota {marks, tops}. Voice ids chota_* / papa_*.

const ROOM := Rect2(-40, -29, 28, 11)   # living room (x, z)
const SPOT := {   # activity: [place, yaw, clip, status over his head]
	"phone": [Vector3(-25.5, 0.13, -21.4), PI, "block", "ON THE PHONE"],
	"tv": [Vector3(-35.4, 0.13, -24.4), PI / 2, "idle_casual", "WATCHING TV"],
	"study": [Vector3(-15.6, 0.13, -25.9), 0.0, "idle_casual", "STUDYING"],
	"sleep": [Vector3(-30.0, 0.95, -24.6), 0.0, "idle_casual", "SLEEPING"],
	"play": [Vector3(-26.5, 0.13, -26.4), 0.0, "", "PLAYING"],
}
const LAP := [Vector3(-26.5, 0.13, -26.4), Vector3(-18.0, 0.1, -25.0), Vector3(-17.0, 0.1, -20.0), Vector3(-26.0, 0.1, -20.6)]
const SCALE := 0.56
## id: [who, subtitle]. Hindi audio of the same id (tools/vo_h2.py).
const LINES := {
	"papa_phone": ["SHERU", "Put that phone away, champ. Right now."],
	"papa_study": ["SHERU", "Books first. A lion needs a sharp mind too."],
	"papa_play": ["SHERU", "Come on, show Papa how fast you run!"],
	"papa_proud": ["SHERU", "That's my boy! Papa is proud of you."],
	"papa_caught": ["SHERU", "On the phone again? I saw that!"],
	"papa_sleep": ["SHERU", "Sleep well, my little lion."],
	"chota_hi": ["CHOTA SHERU", "Papa! You're home!"],
	"chota_5min": ["CHOTA SHERU", "Just five more minutes, Papa! Please!"],
	"chota_ok": ["CHOTA SHERU", "Okay, okay... I'm studying."],
	"chota_caught": ["CHOTA SHERU", "No Papa! I was... looking up homework!"],
	"chota_yay": ["CHOTA SHERU", "Yay! Try to catch me, Papa!"],
	"chota_right": ["CHOTA SHERU", "Correct! I'm the smartest lion!"],
	"chota_wrong": ["CHOTA SHERU", "Oops... wrong answer. Ask me again!"],
	"chota_money": ["CHOTA SHERU", "Thank you, Papa! Ice cream time!"],
	"chota_top": ["CHOTA SHERU", "Papa! I came first in class!"],
}

var fr
var node: Node3D
var ap: AnimationPlayer
var act := "phone"
var _t := 0.0          # seconds in this activity
var _tag: Label3D
var _phone: MeshInstance3D
var _lap := 0
var ui: Control
var _quiz := []        # [a, b, [three answers]] while a question is open
var _nagged := false   # sent to the books by Papa: he will sneak back
var _greeted := false
var _busy := 0.0       # a line is playing: no pills


func setup(freeroam) -> Node:
	fr = freeroam
	fr.add_child(self)
	ui = preload("res://scripts/chota_ui.gd").new()
	fr.controls.get_parent().add_child(ui)
	Game.chota.merge({"marks": 20, "tops": 0})
	return self


func _spawn() -> void:
	# the full Sheru model in a kid's clothes: the wardrobe is global, so swap it for the build only
	var worn: Dictionary = Game.wardrobe
	Game.wardrobe = {"top": "shirt", "bottom": "cargo", "shoes": "sneaker", "acc": [], "top_style": "default", "bottom_style": "default", "owned": []}
	node = Beast.glb("lion")
	Game.wardrobe = worn
	if node == null:
		return
	node.scale = Vector3.ONE * SCALE
	Beast.unscar(node)
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fr.add_child(node)
	(node.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).add_child(Kid.new())
	ap = Beast.anim(node)
	_tag = Label3D.new()
	_tag.font_size = 22
	_tag.outline_size = 8
	_tag.modulate = Color(1, 0.88, 0.5)
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.visibility_range_end = 16.0
	fr.add_child(_tag)
	_phone = MeshInstance3D.new()   # the glowing screen he can't put down (model space, in the raised hands)
	_phone.mesh = Beast.box(Vector3(0.16, 0.3, 0.03))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.4, 0.7, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.35, 0.65, 1.0)
	m.emission_energy_multiplier = 1.6
	_phone.material_override = m
	_phone.position = Vector3(0.05, 1.5, -0.74)
	_phone.rotation.x = -0.5
	node.add_child(_phone)
	# study corner: desk, books, bookcase
	fr.palace.furn("table", Vector3(-15.6, 0.1, -27.0), 0.0, 1.8, true)
	var tb: AABB = fr.palace._cache["table"][1]
	var top := 0.13 + tb.size.y * 1.8 / maxf(tb.size.x, tb.size.z)
	fr.palace.furn("bookcase", Vector3(-13.2, 0.1, -28.2), 0.0, 1.6, true)
	for b in [[-15.9, 0.0, Color(0.7, 0.1, 0.1)], [-15.9, 0.07, Color(0.1, 0.3, 0.7)], [-15.3, 0.0, Color(0.95, 0.93, 0.85)]]:
		Beast.part(fr, Beast.box(Vector3(0.34, 0.06, 0.46)), b[2], Vector3(b[0], top + b[1], -26.9))
	_go("sleep" if _night() else "phone", true)


func _night() -> bool:
	return fr.game_minutes > 22.0 * 60.0 or fr.game_minutes < 6.0 * 60.0


func _go(a: String, jump := false) -> void:
	act = a
	_t = 0.0
	_lap = 0
	_quiz = []
	node.rotation = Vector3(0, node.rotation.y, 0)
	if jump or a == "sleep":
		_settle()


## In place: pose, facing, phone.
func _settle() -> void:
	var s: Array = SPOT[act]
	node.global_position = s[0]
	node.rotation = Vector3(PI / 2 if act == "sleep" else 0.0, s[1], 0)
	if s[2] != "" and ap.current_animation != s[2]:
		ap.play(s[2], 0.2)
		ap.speed_scale = 1.0
	if act == "phone":   # the guard pose, held: both hands up in front of the face
		ap.seek(ap.get_animation("block").length * 0.45, true)
		ap.pause()


func _process(delta: float) -> void:
	if fr.player == null or fr.palace == null:
		return
	var me: Vector3 = fr.car.global_position if fr.driving else fr.player.global_position
	var d := Vector2(me.x + 26.0, me.z + 23.5).length()
	if node == null:
		if d < 60.0:
			_spawn()
		return
	node.visible = d < 70.0
	_tag.visible = node.visible
	if not node.visible:
		return
	_t += delta
	_busy = maxf(0.0, _busy - delta)
	if _night() and act != "sleep":
		_go("sleep")
	elif not _night() and act == "sleep":
		_go("phone", true)
	var goal: Vector3 = SPOT[act][0]
	if act == "play":
		goal = LAP[_lap]
	var to := goal - node.global_position
	to.y = 0.0
	if act != "sleep" and to.length() > 0.12:
		var v := 3.2 if act == "play" else 1.5
		node.global_position += to.normalized() * minf(v * delta, to.length())
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 10.0))
		Beast.gait(ap, v)
		_phone.visible = false
	elif act == "play":
		_lap = (_lap + 1) % LAP.size()
	else:
		_settle()
		_phone.visible = act == "phone"
	# what happens by itself
	var near := _near()
	if near and not _greeted and act != "sleep":
		_greeted = true
		_say("chota_hi")
	elif d > 45.0:
		_greeted = false
	if act == "study" and _nagged and not near and _t > 25.0:
		_go("phone")          # Papa has gone...
	elif act == "phone" and _nagged and near and _busy <= 0.0 and _phone.visible:
		_nagged = false       # ...and Papa is back
		_say("papa_caught", "chota_caught")
	elif act == "play" and _t > 40.0:
		_go("tv")
	_tag.global_position = node.global_position + Vector3(0, 0.7 if act == "sleep" else 2.55 * SCALE + 0.25, 0)
	_tag.text = "CHOTA SHERU"
	_tag.visible = not ui.visible


func _near() -> bool:
	return not fr.driving and fr.player.global_position.distance_to(node.global_position) < 4.0


## One pill while Papa stands next to him (merged into guns.gd's dict).
func pills() -> Dictionary:
	if node == null or not node.visible or _busy > 0.0 or not _near():
		return {}
	return {} if ui.visible else {"gun_son_open": "CHOTA SHERU"}


## Cards of the close-up panel: [id, title, what it does, icon].
func choices() -> Array:
	var play := ["play", "PLAY TOGETHER", "Run around the living room", UIKit.IC_FIRE]
	var study := ["study", "BOOKS TIME", "To the desk. Marks go up", UIKit.IC_STAR]
	match act:
		"phone": return [["study", "PHONE AWAY!", "Stop the games, open the books", UIKit.IC_LOCK], play]
		"study": return [["quiz", "ASK A QUESTION", "Maths: right answer = +12 marks", UIKit.IC_STAR],
				["money", "POCKET MONEY  ₹500", "Ice cream. +2 marks", UIKit.IC_MONEY], play]
		"sleep": return [["night", "GOOD NIGHT", "Tuck him in", UIKit.IC_HEART]]
		"play": return [study]
	return [study, play]


func tap(id: String) -> void:
	match id:
		"open":
			ui.open(self)
		"study":
			_say("papa_phone" if act == "phone" else "papa_study", "chota_5min" if act == "phone" and randf() < 0.5 else "chota_ok")
			_nagged = true
			_go("study")
		"play":
			_say("papa_play", "chota_yay")
			_nagged = false
			_go("play")
		"quiz":
			var a := randi_range(3, 12)
			var b := randi_range(3, 12)
			var ans := [a * b, a * b + randi_range(1, 4), a * b - randi_range(1, 4)]
			ans.shuffle()
			_quiz = [a, b, ans]
		"money":
			if fr.money >= 500:
				fr.money -= 500
				Audio.sfx("coin", -4.0)
				_say("chota_money")
				_marks(2)
		"night":
			_say("papa_sleep")
		"a0", "a1", "a2":
			if _quiz.is_empty():
				return
			var right: bool = _quiz[2][int(id.substr(1))] == _quiz[0] * _quiz[1]
			_quiz = []
			if right:
				_say("chota_right", "papa_proud")
				_marks(12)
			else:
				_say("chota_wrong")


func _marks(n: int) -> void:
	Game.chota["marks"] = int(Game.chota["marks"]) + n
	if Game.chota["marks"] >= 100:
		Game.chota["marks"] = 20
		Game.chota["tops"] = int(Game.chota["tops"]) + 1
		Game.respect += 10
		_say("chota_top", "papa_proud")
		fr.controls.banner("CLASS TOPPER!", "CHOTA SHERU CAME FIRST  •  +10 RESPECT", 3.5)
	Game.save_game()


## One line, or a line and the answer to it.
func _say(id: String, answer := "") -> void:
	var secs := maxf(Audio.voice(id), 2.2)
	fr.controls.subtitle(LINES[id][0], LINES[id][1], secs)
	ui.say(LINES[id][0], LINES[id][1], secs)
	_busy = secs
	if answer != "":
		_busy += 2.0
		get_tree().create_timer(secs + 0.15).timeout.connect(func(): _say(answer))


## A boy's proportions on Papa's rig, after the clip has posed it: big head, narrow shoulders, thin arms.
class Kid extends SkeletonModifier3D:
	func _process_modification_with_delta(_delta: float) -> void:
		var sk := get_skeleton()
		for i in sk.get_bone_count():
			var n := sk.get_bone_name(i)
			if n.ends_with("Head"):
				sk.set_bone_pose_scale(i, Vector3.ONE * 1.38)
			elif n.ends_with("LeftShoulder") or n.ends_with("RightShoulder"):
				sk.set_bone_pose_scale(i, Vector3.ONE * 0.74)
