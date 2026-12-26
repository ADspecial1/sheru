extends Node3D
## Fight jump + roar, headless: godot --headless --path . --quit-after 2000 res://tools/jump_check.tscn
const F := preload("res://scripts/fighter.gd")


func _ready() -> void:
	var a = F.new()
	var b = F.new()
	for f in [a, b]:
		add_child(f)
	a.setup("lion", Color.WHITE, Color.WHITE, Color.WHITE)
	b.setup("hyena", Color.WHITE, Color.WHITE, Color.WHITE)
	a.opponent = b
	b.opponent = a
	a.reset_round(-0.8, 1)
	b.reset_round(0.8, -1)
	await _ticks(20)
	var fails := 0
	a.jump()
	var top := 0.0
	var clips := {}
	for i in 90:
		await get_tree().physics_frame
		top = maxf(top, a.air)
		clips[a.anim.current_animation] = true
		if i == 14:
			b.punch()   # lands while he is high: must miss
	fails += _ok(top > 1.0 and top < 1.7, "height %.2f" % top)
	fails += _ok(a.hp == a.max_hp, "a punch passes under him")
	fails += _ok(a.air == 0.0 and a.face_pivot.position.y == 0.0 and a.can_act(), "back on the ground")
	fails += _ok(clips.has("jump") and clips.has("land"), "clips %s" % [clips.keys()])
	a.jump()
	await _ticks(16)
	a.kick()
	await _ticks(60)
	fails += _ok(b.hp < b.max_hp, "flying kick lands")
	b.reset_round(0.8, -1)
	a.jump()
	await _ticks(14)
	a.receive_hit(b, "upper")   # hit in the air: falls, does not hang
	await _ticks(90)
	fails += _ok(a.hp < a.max_hp and a.air == 0.0, "a hit in the air brings him down")
	a.reset_round(-0.8, 1)
	a.rage = 1.0
	await _ticks(5)
	a.special()
	await _ticks(27)
	var t: float = a.anim.current_animation_position
	fails += _ok(a.anim.current_animation == "roar" and t > 1.1 and t < 1.6, "roar at its peak when it hits (%.2f s)" % t)
	# every attack: comes out, lands from its range, and its clip exists on both fighters
	for m in F.MOVES:
		a.reset_round(-0.8, 1)
		b.reset_round(0.8, -1)
		b.invuln = 0.0
		var clip: String = F.ATTACK_CLIP[m]
		a.force_attack(m)
		await _ticks(int((F.MOVES[m]["startup"] + F.MOVES[m]["active"]) * 60.0) + 3)
		fails += _ok(b.hp < b.max_hp, "%s lands" % m)
		fails += _ok(a.anim.has_animation(clip) and b.anim.has_animation(clip), "clip %s" % clip)
		await _ticks(70)
	# strings: mashing punch / kick must show more than the old 4 moves
	var seen := {}
	a.attack_started.connect(func(_f, m): seen[m] = true)
	for btn in ["punch", "kick"]:
		for i in 26:
			b.reset_round(0.8, -1)
			a.position.x = -0.8
			a.call(btn)
			await _ticks(18)
	a.input_move = -1.0
	await _ticks(60)
	a.kick()
	fails += _ok(seen.has("sweep"), "stick back + kick = sweep")
	fails += _ok(seen.size() >= 9, "%d different moves from two buttons: %s" % [seen.size(), seen.keys()])
	print("[jump] DONE fails=%d" % fails)
	get_tree().quit()


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ok(good: bool, what: String) -> int:
	print("[jump] %s %s" % ["PASS" if good else "FAIL", what])
	return 0 if good else 1
