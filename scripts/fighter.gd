extends Node3D
## 2.5D side-view fighter. Moves along X only. Used by player, AI troops and cutscenes.

signal hit_landed(attacker, target, dmg: float, heavy: bool, blocked: bool)
signal knocked_out(f)
signal attack_started(f, move: String)
signal dazed(f)
signal tied(f)   # hit by PAISA BARSAAT: bound in cash, frozen for TIE_TIME

enum S { IDLE, WALK, ATTACK, BLOCK, HIT, DOWN, DODGE, KO, KNEEL, WIN, STUN, DAZED, TIED, JUMP }

const TIE_TIME := 2.6        # seconds a PAISA BARSAAT victim stays bound (free hits)
const DAHAAD_COST := 1.0 / 3.0  # player DAHAAD = one rage segment; PAISA = full meter

const MOVES := {
	"punch":  {"startup": 0.09, "active": 0.08, "recover": 0.15, "dmg": 6.0,  "range": 1.75, "push": 0.6, "heavy": false, "limb": "armR"},
	"punch2": {"startup": 0.08, "active": 0.08, "recover": 0.17, "dmg": 7.0,  "range": 1.75, "push": 0.7, "heavy": false, "limb": "armL"},
	"upper":  {"startup": 0.15, "active": 0.10, "recover": 0.32, "dmg": 12.0, "range": 1.7,  "push": 2.2, "heavy": true,  "limb": "upper"},
	"kick":   {"startup": 0.19, "active": 0.10, "recover": 0.28, "dmg": 10.0, "range": 2.25, "push": 1.5, "heavy": false, "limb": "leg"},
	# more moves (Mixamo, tools/make_moves.py)
	"body":   {"startup": 0.10, "active": 0.08, "recover": 0.18, "dmg": 8.0,  "range": 1.7,  "push": 0.5, "heavy": false, "limb": "armL"},
	"elbow":  {"startup": 0.11, "active": 0.08, "recover": 0.20, "dmg": 9.0,  "range": 1.55, "push": 0.9, "heavy": false, "limb": "armR"},
	"hook":   {"startup": 0.15, "active": 0.10, "recover": 0.32, "dmg": 13.0, "range": 1.75, "push": 2.4, "heavy": true,  "limb": "armR"},
	"knee":   {"startup": 0.13, "active": 0.10, "recover": 0.22, "dmg": 11.0, "range": 1.6,  "push": 1.0, "heavy": false, "limb": "leg"},
	"side":   {"startup": 0.18, "active": 0.10, "recover": 0.28, "dmg": 11.0, "range": 2.35, "push": 1.9, "heavy": false, "limb": "leg"},
	"sweep":  {"startup": 0.20, "active": 0.12, "recover": 0.34, "dmg": 8.0,  "range": 2.1,  "push": 0.6, "heavy": true,  "limb": "leg"},
	"round":  {"startup": 0.24, "active": 0.12, "recover": 0.36, "dmg": 15.0, "range": 2.3,  "push": 2.6, "heavy": true,  "limb": "leg"},
	"air_punch": {"startup": 0.12, "active": 0.16, "recover": 0.16, "dmg": 10.0, "range": 1.9, "push": 1.4, "heavy": false, "limb": "armR"},
	"air_kick":  {"startup": 0.14, "active": 0.18, "recover": 0.16, "dmg": 13.0, "range": 2.4, "push": 2.2, "heavy": false, "limb": "leg"},
	"air_spin":  {"startup": 0.18, "active": 0.18, "recover": 0.22, "dmg": 16.0, "range": 2.3, "push": 2.8, "heavy": true,  "limb": "leg"},
	"roar":   {"startup": 0.35, "active": 0.15, "recover": 0.45, "dmg": 24.0, "range": 4.2,  "push": 3.5, "heavy": true,  "limb": "roar"},
	# Sheru's PAISA BARSAAT: money rains on the enemy wherever he stands and binds him (TIED)
	"paisa":  {"startup": 0.5,  "active": 0.2,  "recover": 0.5,  "dmg": 14.0, "range": 9.0,  "push": 0.0, "heavy": true,  "limb": "roar"},
}

var display_name := "SHERU"
var kind := "lion"
var max_hp := 100.0
var hp := 100.0
var dmg_mult := 1.0
var weapon_dmg := 0.0     # extra punch damage fraction (equipped weapon)
var weapon_reach := 0.0   # extra punch range (m)
const PUNCHES := ["punch", "punch2", "upper", "body", "elbow", "hook", "air_punch"]
## Every button string is a different combo; the last hit is always the heavy one.
const PUNCH_CHAINS := [["punch", "punch2", "upper"], ["punch", "body", "hook"], ["punch2", "elbow", "upper"], ["punch", "body", "elbow", "hook"]]
const KICK_CHAINS := [["kick", "side", "round"], ["side", "kick", "round"]]
var speed := 3.6
var rage := 0.0
var rage_gain := 1.0
var facing := 1
var opponent
var arena_half := 8.5
var cinematic := false
var talking := false            # cutscene: speaking its subtitle line (talk clip)
var can_be_finished := false   # match-deciding KO turns into DAZED (finisher window)

var state := S.IDLE
var state_t := 0.0
var move_name := ""
var _move_hit := false
var _combo_step := 0
var _chain := -1          # which PUNCH_CHAINS / KICK_CHAINS string is running
var _chain_kick := false
var _combo_window := 0.0
var _queued := ""
var vel_x := 0.0
var air := 0.0           # height of the feet (m); punches and kicks pass under a high jump
var vel_y := 0.0
var _land_t := 0.0
var invuln := 0.0
var flash := 0.0

var input_move := 0.0
var input_block := false

var face_pivot: Node3D
var model: Node3D
var anim: AnimationPlayer   # set when the kind has a baked GLB (Mixamo clips) instead of a Beast box model
var _clip := ""
var _last_t := 0.0

const ATTACK_CLIP := {"punch": "punch1", "punch2": "punch2", "upper": "uppercut", "kick": "kick", "roar": "roar", "paisa": "paisa",
	"body": "m_body", "elbow": "m_elbow", "hook": "m_hook", "knee": "m_knee", "side": "m_side", "sweep": "m_sweep", "round": "m_round",
	"air_punch": "air_punch", "air_kick": "air_kick", "air_spin": "air_spin"}
## Where the blow lands in the new clips (printed by tools/make_moves.py); the others: CONTACT
const ATTACK_AT := {"air_kick": 0.33, "air_punch": 0.64, "air_spin": 0.5, "m_body": 0.35, "m_elbow": 0.35, "m_hook": 0.35, "m_knee": 0.35, "m_round": 0.35, "m_side": 0.35, "m_sweep": 0.35}
const CLIP_FALLBACK := {"m_body": "punch2", "m_elbow": "punch1", "m_hook": "uppercut", "m_knee": "kick", "m_side": "kick", "m_sweep": "kick", "m_round": "kick",
	"air_punch": "punch1", "air_kick": "kick", "air_spin": "kick", "paisa": "roar", "tied": "dazed"}   # GLBs built before tools/add_money_clips.py
const CONTACT := 0.45            # fraction of an attack clip where the blow lands
var _phase := 0.0

# AI
var is_ai := false
var ai := {"aggr": 0.3, "block": 0.1, "react": 0.3, "combo": 0.1, "kick": 0.2, "dodge": 0.0}
var _ai_t := 0.0
var _reacted := false
var _block_hold := 0.0


func setup(p_kind: String, fur: Color, suit: Color, accent: Color, model_kind := "") -> void:
	kind = p_kind
	face_pivot = Node3D.new()
	add_child(face_pivot)
	var mk := model_kind if model_kind != "" else p_kind
	model = Beast.glb(p_kind, mk)
	if model:
		anim = Beast.anim(model)
	else:
		model = Beast.build(mk, fur, suit, accent)
	face_pivot.add_child(model)
	_apply_facing(true)


func set_stats(p_hp: float, p_dmg: float, p_speed: float, p_rage_gain := 1.0) -> void:
	max_hp = p_hp
	hp = p_hp
	dmg_mult = p_dmg
	speed = p_speed
	rage_gain = p_rage_gain


func reset_round(x: float, face: int) -> void:
	hp = max_hp
	rage = minf(rage, 0.66)
	position.x = x
	facing = face
	vel_x = 0.0
	air = 0.0
	vel_y = 0.0
	_land_t = 0.0
	face_pivot.position.y = 0.0
	invuln = 0.0
	input_move = 0.0
	input_block = false
	_queued = ""
	_combo_step = 0
	model.rotation = Vector3.ZERO
	_clip = ""
	_set_state(S.IDLE)
	_apply_facing(true)
	reset_physics_interpolation()   # round reset is a teleport


func is_busy() -> bool:
	return state in [S.ATTACK, S.HIT, S.DOWN, S.DODGE, S.KO, S.STUN, S.WIN, S.TIED]


func can_act() -> bool:
	return state in [S.IDLE, S.WALK, S.BLOCK]


# ---------------------------------------------------------------- commands

func jump() -> void:
	if can_act() and air <= 0.0 and _land_t <= 0.0:
		_set_state(S.JUMP)


func punch() -> void:
	if not can_act() and not _airborne():
		if state == S.ATTACK:
			_queued = "punch"
		return
	if _airborne():
		_start_attack("air_punch")
		return
	_start_attack(_next_in(PUNCH_CHAINS, false))


## The next hit of the running string; a new string when the last one ended, timed out or the button changed.
func _next_in(chains: Array, kicking: bool) -> String:
	if _combo_window <= 0.0 or _combo_step == 0 or kicking != _chain_kick:
		_combo_step = 0
		_chain = (_chain + 1) % chains.size()   # in turn, so every string is seen
		_chain_kick = kicking
	var c: Array = chains[_chain % chains.size()]
	var m: String = c[_combo_step]
	_combo_step = (_combo_step + 1) % c.size()
	return m


## Up in a jump: one flying punch or kick.
func _airborne() -> bool:
	return state == S.JUMP and air > 0.3


func kick() -> void:
	if not can_act() and not _airborne():
		if state == S.ATTACK:
			_queued = "kick"
		return
	if _airborne():
		_start_attack("air_spin" if input_move * facing > 0.3 else "air_kick")   # forward in the air: the spinning one
		return
	if input_move * facing < -0.3:   # stick held back: low sweep
		_combo_step = 0
		_start_attack("sweep")
		return
	if _combo_window > 0.0 and _combo_step > 0 and not _chain_kick and opponent and absf(opponent.position.x - position.x) < 1.7:   # punches into a knee
		_combo_step = 0
		_start_attack("knee")
		return
	_start_attack(_next_in(KICK_CHAINS, true))


## DAHAAD (roar). Enemies pay the full meter; the player passes DAHAAD_COST.
func special(cost := 1.0) -> bool:
	if rage < cost - 0.001 or not can_act():
		return false
	rage = maxf(0.0, rage - cost)
	_start_attack("roar")
	return true


func dodge() -> void:
	if not can_act():
		return
	_set_state(S.DODGE)
	invuln = 0.3
	vel_x = -facing * 9.0


## PAISA BARSAAT (Sheru): full meter.
func paisa() -> bool:
	if rage < 0.999 or not can_act():
		return false
	rage = 0.0
	_start_attack("paisa")
	return true


## Ends a DAZED (or live) fighter: KO state, knocked away from the facing side.
func finish_ko(push := 6.0, emit := true) -> void:
	can_be_finished = false
	hp = 0.0
	_set_state(S.KO)
	vel_x = -facing * push
	if emit:
		knocked_out.emit(self)


func force_attack(m: String) -> void:
	_start_attack(m)


func _start_attack(m: String) -> void:
	move_name = m
	_move_hit = false
	_set_state(S.ATTACK)
	attack_started.emit(self, m)


func _set_state(s: int) -> void:
	state = s
	state_t = 0.0


# ---------------------------------------------------------------- damage

func receive_hit(attacker, mv_name: String) -> void:
	var mv: Dictionary = MOVES[mv_name]
	var is_paisa: bool = mv_name == "paisa"   # PAISA BARSAAT always lands (unblockable, ignores invuln)
	if state == S.KO or state == S.DAZED or ((state == S.DOWN or invuln > 0.0) and not is_paisa):  # PAISA also binds a downed enemy
		return
	if air > 0.65 and attacker.air <= 0.0 and not mv_name in ["upper", "roar", "paisa"]:   # jumped over it
		return
	var dmg: float = mv["dmg"] * attacker.dmg_mult
	if mv_name in PUNCHES:
		dmg *= 1.0 + attacker.weapon_dmg
	var heavy: bool = mv["heavy"]
	var push: float = mv["push"]
	var from_dir := signf(position.x - attacker.position.x)
	if from_dir == 0:
		from_dir = -facing
	if state == S.BLOCK and mv_name != "roar" and not is_paisa:
		hp = maxf(1.0, hp - dmg * 0.12)
		vel_x = from_dir * push * 2.5
		rage = minf(1.0, rage + dmg / 120.0 * rage_gain)
		hit_landed.emit(attacker, self, dmg * 0.12, false, true)
		return
	hp -= dmg
	flash = 0.12
	rage = minf(1.0, rage + dmg / 70.0 * rage_gain)
	attacker.rage = minf(1.0, attacker.rage + dmg / 110.0 * attacker.rage_gain)
	_queued = ""
	if hp <= 0.0 and can_be_finished:
		hp = 0.0
		_set_state(S.DAZED)
		vel_x = from_dir * 3.0
		hit_landed.emit(attacker, self, dmg, true, false)
		dazed.emit(self)
		return
	if hp <= 0.0:
		hp = 0.0
		_set_state(S.KO)
		vel_x = from_dir * 6.0
		hit_landed.emit(attacker, self, dmg, true, false)
		knocked_out.emit(self)
		return
	if is_paisa:
		_set_state(S.TIED)
		vel_x = 0.0
		hit_landed.emit(attacker, self, dmg, true, false)
		tied.emit(self)
		return
	if state == S.TIED:   # bound: takes the hit, no knockback, stays tied
		flash = 0.12
		hit_landed.emit(attacker, self, dmg, heavy, false)
		return
	if heavy:
		_set_state(S.DOWN)
		vel_x = from_dir * push * 3.0
	else:
		_set_state(S.HIT)
		vel_x = from_dir * push * 3.0
	hit_landed.emit(attacker, self, dmg, heavy, false)


# ---------------------------------------------------------------- loop

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # moves in physics steps (screens default to OFF: game.gd _goto)


func _physics_process(delta: float) -> void:
	state_t += delta
	invuln = maxf(0.0, invuln - delta)
	flash = maxf(0.0, flash - delta)
	_combo_window = maxf(0.0, _combo_window - delta)

	if is_ai and not cinematic and opponent:
		_ai_think(delta)

	match state:
		S.IDLE, S.WALK:
			if input_block:
				_set_state(S.BLOCK)
			else:
				vel_x = input_move * speed
				var want := S.WALK if absf(input_move) > 0.1 else S.IDLE
				if want != state:
					state = want
		S.BLOCK:
			vel_x = move_toward(vel_x, 0.0, 30.0 * delta)
			if not input_block:
				_set_state(S.IDLE)
		S.ATTACK:
			var mv: Dictionary = MOVES[move_name]
			var t_start: float = mv["startup"]
			var t_end: float = t_start + mv["active"]
			var total: float = t_end + mv["recover"]
			if state_t < t_end:
				vel_x = facing * (2.2 if move_name != "roar" else 0.0)
			else:
				vel_x = move_toward(vel_x, 0.0, 30.0 * delta)
			if not _move_hit and state_t >= t_start and state_t <= t_end and not cinematic:
				_try_hit(mv)
			if state_t >= total:
				_combo_window = 0.35
				_set_state(S.IDLE)
				if _queued != "":
					var q := _queued
					_queued = ""
					if q == "punch":
						punch()
					else:
						kick()
		S.HIT:
			vel_x = move_toward(vel_x, 0.0, 25.0 * delta)
			if state_t > 0.3:
				_set_state(S.IDLE)
		S.STUN:
			vel_x = move_toward(vel_x, 0.0, 25.0 * delta)
			if state_t > 1.0:
				_set_state(S.IDLE)
		S.DOWN:
			vel_x = move_toward(vel_x, 0.0, 14.0 * delta)
			if state_t > 1.05:
				invuln = 0.45
				_set_state(S.IDLE)
		S.JUMP:
			vel_x = input_move * speed * 1.2
			if vel_y == 0.0 and air <= 0.0:
				if state_t >= 0.08:   # crouch, then off
					vel_y = 7.4
			elif state_t > 2.0:
				_set_state(S.IDLE)
		S.TIED:
			vel_x = 0.0
			if state_t > TIE_TIME:
				invuln = 0.3
				_set_state(S.IDLE)
		S.DODGE:
			vel_x = move_toward(vel_x, 0.0, 40.0 * delta)
			if state_t > 0.3:
				_set_state(S.IDLE)
		S.KO, S.KNEEL, S.WIN, S.DAZED:
			vel_x = move_toward(vel_x, 0.0, 12.0 * delta)

	_land_t = maxf(0.0, _land_t - delta)
	if air > 0.0 or vel_y > 0.0:   # any state: a hit in the air still comes down
		vel_y -= (20.0 if vel_y > 0.0 else 28.0) * delta
		air = maxf(0.0, air + vel_y * delta)
		if air <= 0.0:
			vel_y = 0.0
			_land_t = 0.2
			if state == S.JUMP:
				_set_state(S.IDLE)
		face_pivot.position.y = air
	position.x += vel_x * delta
	if not cinematic:
		position.x = clampf(position.x, -arena_half, arena_half)
		if opponent and opponent.state != S.KO:
			var gap: float = opponent.position.x - position.x
			if absf(gap) < 1.3:
				position.x -= signf(gap if gap != 0 else -facing) * (1.3 - absf(gap)) * 0.5
			if state in [S.IDLE, S.WALK, S.BLOCK]:
				var f := 1 if gap >= 0 else -1
				if f != facing:
					facing = f
	_apply_facing(false, delta)
	_pose(delta)


func _try_hit(mv: Dictionary) -> void:
	if opponent == null:
		return
	var gap: float = opponent.position.x - position.x
	if signf(gap) != facing and absf(gap) > 0.3:
		return
	if absf(gap) <= mv["range"] + (weapon_reach if move_name in PUNCHES else 0.0):
		_move_hit = true
		opponent.receive_hit(self, move_name)


func _apply_facing(instant: bool, delta := 0.0) -> void:
	var target := -PI / 2 if facing > 0 else PI / 2
	if instant:
		face_pivot.rotation.y = target
	else:
		face_pivot.rotation.y = lerp_angle(face_pivot.rotation.y, target, minf(1.0, delta * 18.0))


# ---------------------------------------------------------------- animation

func _anim_pose() -> void:
	var c := ("talk" if talking else "stand") if cinematic else "idle"   # cutscenes: no boxing guard
	var secs := 0.0   # >0: squeeze/stretch the clip (or its CONTACT part) into this many seconds
	var part := 1.0
	if state == S.IDLE and _land_t > 0.0 and anim.has_animation("land"):
		c = "land"
	match state:
		S.JUMP:
			c = "jump"
		S.WALK:
			c = "walk_fwd" if signf(vel_x) == facing else "walk_back"
		S.BLOCK:
			c = "block"
		S.ATTACK:
			var mv: Dictionary = MOVES[move_name]
			c = ATTACK_CLIP[move_name]
			secs = mv["startup"] + mv["active"] * 0.5
			part = ATTACK_AT.get(c, CONTACT)
		S.HIT, S.STUN:
			c = "hit_light"
			secs = 0.45
		S.DOWN:
			c = "knockdown" if state_t < 0.55 else "getup"
			secs = 0.75 if c == "knockdown" else 0.5
		S.DODGE:
			c = "dodge"
			secs = 0.5
		S.KO:
			c = "ko"
		S.DAZED:
			c = "dazed"
		S.TIED:
			c = "tied"
		S.KNEEL:
			c = "getup"
		S.WIN:
			c = "win"
	if not anim.has_animation(c):
		c = CLIP_FALLBACK.get(c, "idle")
	var restart := state_t < _last_t   # same state re-entered (e.g. hit while hit)
	_last_t = state_t
	if c != _clip or restart:
		_clip = c
		var len := anim.get_animation(c).length
		anim.speed_scale = clampf(len * part / secs, 0.5, 4.0) if secs > 0.0 else 1.0
		anim.play(c, 0.0 if state == S.KNEEL else 0.08 if state == S.ATTACK or c in ["jump", "land"] else 0.15)
		if c == "roar" and state == S.ATTACK and len > 4.0:   # only its strong part: wind-up, arms wide, slam (it was cut off after the first shuffle)
			anim.seek(0.75, true)
			anim.speed_scale = 1.25
		if state == S.KNEEL:
			anim.seek(len * 0.3, true)
			anim.speed_scale = 0.0
	if state == S.BLOCK and anim.current_animation_position >= anim.current_animation_length * CONTACT:
		anim.speed_scale = 0.0   # hold the guard up


func _pose(delta: float) -> void:
	if anim:
		_anim_pose()
		return
	_phase += delta * (9.0 if state == S.WALK else 3.0)
	var arm_l := 1.1
	var arm_r := 0.85
	var arm_lz := 0.0
	var arm_rz := 0.0
	var leg_l := 0.28
	var leg_r := -0.28
	var tilt := 0.0
	var lift := sin(_phase) * 0.025
	var k := 14.0

	match state:
		S.WALK:
			var s := sin(_phase) * 0.55 * signf(vel_x) * facing
			leg_l = s
			leg_r = -s
		S.BLOCK:
			arm_l = 2.05
			arm_r = 2.05
			arm_lz = 0.35
			arm_rz = -0.35
			lift = -0.08
			tilt = 0.08
		S.ATTACK:
			var mv: Dictionary = MOVES[move_name]
			var t_hit: float = mv["startup"] + mv["active"] * 0.5
			var total: float = mv["startup"] + mv["active"] + mv["recover"]
			var p: float
			if state_t < t_hit:
				p = state_t / t_hit
			else:
				p = 1.0 - clampf((state_t - t_hit) / (total - t_hit), 0.0, 1.0)
			p = clampf(p, 0.0, 1.0)
			k = 40.0
			match mv["limb"]:
				"armR":
					arm_r = lerpf(0.4, 1.62, p)
					tilt = 0.12 * p
				"armL":
					arm_l = lerpf(0.4, 1.62, p)
					tilt = 0.12 * p
				"upper":
					arm_r = lerpf(-0.6, 2.9, p)
					tilt = lerpf(0.15, -0.15, p)
					lift = 0.15 * p
				"leg":
					leg_r = lerpf(-0.4, 1.55, p)
					leg_l = -0.15
					tilt = -0.25 * p
				"roar":
					arm_l = lerpf(1.1, 0.4, p)
					arm_r = arm_l
					arm_lz = -1.3 * p
					arm_rz = 1.3 * p
					tilt = -0.3 * p
					lift = 0.1 * p
		S.DAZED:
			tilt = sin(_phase * 1.3) * 0.18 - 0.1
			arm_l = 0.15
			arm_r = 0.25
			arm_lz = 0.3
			arm_rz = -0.3
			leg_l = 0.1
			leg_r = -0.1
			lift = -0.06
			k = 6.0
			model.rotation.z = sin(_phase * 0.9) * 0.12
		S.HIT, S.STUN:
			tilt = -0.35
			arm_l = 0.3
			arm_r = 0.3
			k = 30.0
		S.DODGE:
			tilt = -0.25
			lift = -0.05
		S.DOWN, S.KO:
			tilt = -1.45
			arm_l = 2.6
			arm_r = 2.4
			arm_lz = 0.5
			arm_rz = -0.5
			leg_l = 0.2
			leg_r = 0.05
			lift = 0.0
			k = 10.0
		S.KNEEL:
			leg_l = 1.45
			leg_r = -0.2
			lift = -0.42
			tilt = 0.25
			arm_l = 1.2
			arm_r = 1.0
		S.WIN:
			arm_l = 2.9
			arm_r = 2.9
			arm_lz = -0.4
			arm_rz = 0.4
			lift = 0.05 + absf(sin(_phase * 2.0)) * 0.08

	var w := minf(1.0, delta * k)
	var al: Node3D = model.get_node("ArmL")
	var ar: Node3D = model.get_node("ArmR")
	var ll: Node3D = model.get_node("LegL")
	var lr: Node3D = model.get_node("LegR")
	al.rotation.x = lerpf(al.rotation.x, arm_l, w)
	ar.rotation.x = lerpf(ar.rotation.x, arm_r, w)
	al.rotation.z = lerpf(al.rotation.z, arm_lz, w)
	ar.rotation.z = lerpf(ar.rotation.z, arm_rz, w)
	ll.rotation.x = lerpf(ll.rotation.x, leg_l, w)
	lr.rotation.x = lerpf(lr.rotation.x, leg_r, w)
	model.rotation.x = lerpf(model.rotation.x, tilt, w)
	model.position.y = lerpf(model.position.y, lift, w)
	model.get_node("Tail").rotation.z = sin(_phase * 0.7) * 0.4


# ---------------------------------------------------------------- AI

func _ai_think(delta: float) -> void:
	if state in [S.KO, S.WIN, S.DAZED] or opponent.state in [S.KO, S.DAZED]:
		input_move = 0.0
		input_block = false
		return
	var d: float = absf(opponent.position.x - position.x)
	# React to incoming attack
	if opponent.state == S.ATTACK and d < 2.8:
		if not _reacted:
			_reacted = true
			var r := randf()
			if r < ai["block"]:
				input_block = true
				_block_hold = randf_range(0.35, 0.6)
			elif r < ai["block"] + ai["dodge"]:
				if randf() < 0.35:
					jump()
				else:
					dodge()
	else:
		_reacted = false
	if _block_hold > 0.0:
		_block_hold -= delta
		if _block_hold <= 0.0:
			input_block = false
		return
	_ai_t -= delta
	if _ai_t > 0.0:
		return
	_ai_t = lerpf(0.7, 0.18, ai["react"]) * randf_range(0.7, 1.3)
	if rage >= 1.0 and d < 3.5 and randf() < 0.6:
		if kind == "lion":
			paisa()
		else:
			special()
		return
	if d > 1.6 and d < 3.0 and randf() < ai["aggr"] * 0.18:   # jumps in with a flying kick
		jump()
		input_move = float(facing)
		get_tree().create_timer(0.28).timeout.connect(func():
			if state == S.JUMP and is_ai:
				kick())
		return
	if d > 1.9:
		input_move = float(facing) if randf() < 0.45 + ai["aggr"] * 0.55 else 0.0
		if d < 2.4 and randf() < ai["kick"] * ai["aggr"]:
			kick()
	else:
		input_move = 0.0
		if randf() < ai["aggr"]:
			if randf() < ai["kick"]:
				input_move = -float(facing) if randf() < 0.3 else 0.0   # now and then the sweep
				kick()
				input_move = 0.0
			else:
				punch()
				if randf() < ai["combo"]:
					_queued = "punch"
		elif randf() < 0.35:
			input_move = -float(facing)
		elif randf() < ai["block"] * 0.5:
			input_block = true
			_block_hold = 0.4
