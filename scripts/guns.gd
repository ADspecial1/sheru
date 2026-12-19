extends Node
## BANDOOK GHAR: Sheru's gun shop + arsenal in free roam.
## - Walk into the shop → BAROOD BHAI (rhino shopkeeper) greets you → GUN SHOP / SHOOTING RANGE pills.
## - guns_ui.gd: SHOP (8 guns, AAJ KI DEAL −30 %, shopkeeper's tip) / INVENTORY (equip, ammo, mastery).
## - Equipped gun turns PUNCH into FIRE. SMART AIM locks the nearest enemy in front (gangs, wanted thug; never police).
## - A shot re-uses the punch pipeline: each hit = one `player.punched` at the target, so every system that
##   reacts to punches (street gangs, jobs, sena cars, story brawls) reacts to bullets for free. 13+: no blood, no bodies (see _finish).
## - MASTERY: every landed shot is XP; MK II / III / IV add +1 hit each.
## - SHOOTING RANGE behind the shop: 30 s of pop-up gold targets, free ammo, ₹ prize, best score saved.
## Saved in Game.arsenal: owned, gun, ammo {id: n}, xp {id: n}, best.

const SHOP_POS := Vector3(340, 0, 80)   # just south of Dubey Cars, front faces the city outer road (-X)
const SHOP_HALF := Vector2(9, 7)
const RANGE_POS := SHOP_POS + Vector3(14, 0, 0)   # range firing line, behind the shop; targets further +X
const RANGE_SECS := 30.0
const RANGE_PRIZE := 25000   # ₹ per point
const DEAL_OFF := 0.3
const MASTERY := [20, 60, 150]   # landed shots for MK II, III, IV
const THROWN := ["kabaad_bomb", "sone_bomb", "bijli_gola"]   # lobbed by hand (_lob), not shot
## hits: punches per bullet · pellets: bullets per shot · spread: radians · splash: metres · fx: "" / rocket / cash / roar
## cash_shot: the gun fires your money instead of ammo (₹ per shot)
const GUNS := {
	"kabaad_bomb": {"name": "KABAAD BOMB", "price": 300000, "box": 5, "box_price": 30000, "hits": 3, "pellets": 1, "range": 18.0, "rate": 1.0, "spread": 0.0, "splash": 5.0, "fx": "rocket",
		"info": "Scrap-can grenade. Barbed wire, big bang."},
	"pistol":   {"name": "SONE KI PISTOL", "price": 500000, "box": 12, "box_price": 20000, "hits": 1, "pellets": 1, "range": 25.0, "rate": 0.35, "spread": 0.0, "splash": 0.0, "fx": "",
		"info": "Gold-plated 9mm. Light, quick, always ready."},
	"revolver": {"name": "SHER REVOLVER", "price": 1500000, "box": 6, "box_price": 40000, "hits": 3, "pellets": 1, "range": 35.0, "rate": 0.7, "spread": 0.0, "splash": 0.0, "fx": "",
		"info": "Six heavy rounds. One shot drops a goon."},
	"sone_bomb": {"name": "SONE KA BOMB", "price": 2000000, "box": 4, "box_price": 150000, "hits": 4, "pellets": 1, "range": 20.0, "rate": 1.0, "spread": 0.0, "splash": 6.0, "fx": "rocket",
		"info": "Gold-carbon grenade. The rich man's pineapple."},
	"donali":   {"name": "DONALI SHOTGUN", "price": 4000000, "box": 8, "box_price": 60000, "hits": 1, "pellets": 5, "range": 12.0, "rate": 0.9, "spread": 0.35, "splash": 0.0, "fx": "",
		"info": "Double barrel. Clears a whole crowd up close."},
	"bijli_gola": {"name": "BIJLI GOLA", "price": 8000000, "box": 3, "box_price": 400000, "hits": 3, "pellets": 1, "range": 22.0, "rate": 1.2, "spread": 0.0, "splash": 8.0, "fx": "roar",
		"info": "Electric orb. Lightning knocks the whole gang down."},
	"toofan":   {"name": "TOOFAN SMG", "price": 10000000, "box": 40, "box_price": 100000, "hits": 1, "pellets": 1, "range": 28.0, "rate": 0.1, "spread": 0.06, "splash": 0.0, "fx": "",
		"info": "A storm of lead. Tap as fast as you can."},
	"kabaad_top": {"name": "KABAAD TOP", "price": 20000000, "box": 3, "box_price": 300000, "hits": 3, "pellets": 1, "range": 45.0, "rate": 1.8, "spread": 0.0, "splash": 5.0, "fx": "rocket",
		"info": "Junkyard rocket launcher. Pipes, gauges, boom."},
	"baaz":     {"name": "BAAZ SNIPER", "price": 25000000, "box": 5, "box_price": 150000, "hits": 6, "pellets": 1, "range": 120.0, "rate": 1.2, "spread": 0.0, "splash": 0.0, "fx": "",
		"info": "Hawk-eye scope. Hits anything you can see."},
	"brahmastra": {"name": "BRAHMASTRA LAUNCHER", "price": 100000000, "box": 3, "box_price": 1000000, "hits": 4, "pellets": 1, "range": 60.0, "rate": 1.5, "spread": 0.0, "splash": 6.0, "fx": "rocket",
		"info": "Rocket launcher. Blows a gang off its feet."},
	"paisa_top": {"name": "PAISA TOP", "price": 200000000, "box": 0, "box_price": 0, "cash_shot": 100000, "hits": 2, "pellets": 1, "range": 30.0, "rate": 0.5, "spread": 0.0, "splash": 3.0, "fx": "cash",
		"info": "Cash cannon. Fires bundles of your own money (₹1 lakh a shot)."},
	"dahaad":   {"name": "DAHAAD CANNON", "price": 500000000, "box": 5, "box_price": 2000000, "hits": 2, "pellets": 1, "range": 40.0, "rate": 2.0, "spread": 0.0, "splash": 9.0, "fx": "roar",
		"info": "A lion's roar in a barrel. The shockwave flattens everyone."},
}
const AIM_CONE := 0.6   # radians either side of Sheru's facing
const KEEPER_LINES := ["Aao Sheru bhai! Today's deal is hot.", "Smart aim, gold finish: only the best for the Sher.",
	"Try the range out back. Hit gold, win cash!", "Bhai, the Paisa Top fires real money. Only you can afford it."]

var fr
var _cd := 0.0
var vendors   # vendors.gd
var phone     # phone_apps.gd
var races     # races.gd
var _since_fire := 99.0   # auto-holster: the gun shows for HOLSTER_SECS after a shot, then goes away
var _forced := false      # holster(true) from stores / hospital / cutscenes
const HOLSTER_SECS := 6.0
var _gun_node: Node3D
var _keeper: Node3D
var _was_in := false
var _line := 0
var rng_on := false        # shooting range running
var rng_t := 0.0
var rng_score := 0
var _targets: Array = []   # [{node, t, gold}]
var _spawn_t := 0.0


func setup(freeroam) -> void:
	fr = freeroam
	var defaults := {"owned": [], "gun": "", "ammo": {}, "xp": {}, "best": 0}
	for k in defaults:
		if not Game.arsenal.has(k):
			Game.arsenal[k] = defaults[k]
	_build_shop()
	_build_range()
	vendors = preload("res://scripts/vendors.gd").new().setup(fr)   # G13 street vendors (pills routed via guns)
	add_child(vendors)
	phone = preload("res://scripts/phone_apps.gd").new().setup(fr)   # G7 SherGram / Auto / Bank (pills via guns)
	add_child(phone)
	races = preload("res://scripts/races.gd").new().setup(fr)   # G23 races / stunts / drift zone
	add_child(races)
	_show_gun()
	if "--demo=guns" in Game.args():
		demo.call_deferred()
	if "--demo=grenades" in Game.args():
		demo_grenades.call_deferred()
	if "--demo=lethal" in Game.args():
		demo_lethal.call_deferred()


func gun() -> String:
	return Game.arsenal["gun"]


func ammo(id: String) -> int:
	return int(Game.arsenal["ammo"].get(id, 0))


func xp(id: String) -> int:
	return int(Game.arsenal["xp"].get(id, 0))


## 0..3 = MK I..IV
func level(id: String) -> int:
	var n := 0
	for need in MASTERY:
		if xp(id) >= need:
			n += 1
	return n


## Today's discounted gun (changes every day, same for everyone).
static func deal_id() -> String:
	var ids := GUNS.keys()
	return ids[int(Time.get_unix_time_from_system() / 86400.0) % ids.size()]


static func price(id: String) -> int:
	var p: int = GUNS[id]["price"]
	return int(p * (1.0 - DEAL_OFF)) if id == deal_id() else p


func at_shop() -> bool:
	var p: Vector3 = fr.player.global_position - SHOP_POS
	return absf(p.x) < SHOP_HALF.x + 4.0 and absf(p.z) < SHOP_HALF.y


## The shopkeeper's pick: the best gun you can afford and don't own yet ("" = nothing left to sell).
func advice() -> String:
	var best := ""
	for id in GUNS:
		if not Game.arsenal["owned"].has(id) and fr.money >= price(id):
			best = id   # GUNS is ordered cheap → expensive
	return best


func buy(id: String) -> bool:
	var g: Dictionary = GUNS[id]
	if Game.arsenal["owned"].has(id):
		return false
	if fr.money < price(id):
		fr.controls.notify("PAISE KAM HAIN!", 2.0)
		return false
	fr.money -= price(id)
	Game.arsenal["owned"].append(id)
	Game.arsenal["ammo"][id] = ammo(id) + g["box"] * 2   # two boxes free with the gun
	Game.arsenal["gun"] = ""
	equip(id)
	fr.controls.banner(g["name"], "NOW IN YOUR ARSENAL  •  PUNCH BUTTON = FIRE", 3.0)
	Audio.sfx("coin", 0.0)
	Cloud.track("gun_bought")
	return true


func buy_ammo(id: String) -> bool:
	var g: Dictionary = GUNS[id]
	if g["box"] == 0:
		return false
	if fr.money < g["box_price"]:
		fr.controls.notify("PAISE KAM HAIN!", 2.0)
		return false
	fr.money -= g["box_price"]
	Game.arsenal["ammo"][id] = ammo(id) + g["box"]
	Game.save_game()
	Audio.sfx("coin", -4.0)
	return true


## Tap the equipped gun again to holster it (back to fists).
func equip(id: String) -> void:
	Game.arsenal["gun"] = "" if gun() == id else id
	Game.save_game()
	_show_gun()


## Hide the gun mesh while a store/cutscene shows Sheru up close (stores_ui calls this). No gun = no-op.
func holster(on: bool) -> void:
	_forced = on
	_update_holster()


## GTA-style: the gun is in his hand only right after firing. Hidden while talking, driving, in a store, BUSTED/
## WASTED, jailed, or any cutscene (hud.hide_context), even if he just fired.
func _update_holster() -> void:
	if not (_gun_node and is_instance_valid(_gun_node)):
		return
	var c = fr.controls
	var busy: bool = fr.driving or c.get("hide_context") == true or float(c.get("_sub_t")) > 0.0 \
		or fr.street.get("jail_t") > 0.0 or c.paused
	_gun_node.visible = not _forced and not busy and (_since_fire < HOLSTER_SECS or rng_on)


## Pills routed here by freeroam (`gun_*`).
func button(id: String) -> void:
	match id:
		"gun_shop":
			fr.guns_ui.open(0)
		"gun_range":
			start_range()
		_ when id.begins_with("gun_race_") or id.begins_with("gun_trial_"):
			races.tap(id.trim_prefix("gun_"))
		_ when id.begins_with("gun_app_"):
			phone.tap(id.trim_prefix("gun_app_"))
		_ when id.begins_with("gun_ven_"):
			vendors.tap(id.trim_prefix("gun_ven_"))


func hud_label() -> String:
	var id := gun()
	if id == "" or fr.driving:
		return ""
	if rng_on:
		return "FIRE  ∞"
	if GUNS[id].has("cash_shot"):
		return "FIRE  ₹1L"
	return "FIRE  %d" % ammo(id) if ammo(id) > 0 else "NO AMMO"


## Called by the PUNCH button. Returns false when Sheru should punch instead (no gun / empty).
func fire() -> bool:
	var id := gun()
	if id == "" or fr.driving:
		return false
	var g: Dictionary = GUNS[id]
	var cash: int = g.get("cash_shot", 0)
	if not rng_on:
		if cash > 0 and fr.money < cash:
			fr.controls.notify("PAISA KHATAM!  THE PAISA TOP NEEDS ₹1 LAKH A SHOT", 1.5)
			return false
		if cash == 0 and ammo(id) <= 0:
			fr.controls.notify("NO AMMO!  BUY MORE AT BANDOOK GHAR", 1.5)
			return false
	_since_fire = 0.0   # draw the gun (even on cooldown)
	if _cd > 0.0:
		return true
	_cd = g["rate"]
	if not rng_on:
		if cash > 0:
			fr.money -= cash
		else:
			Game.arsenal["ammo"][id] = ammo(id) - 1
	var me: Vector3 = fr.player.global_position + Vector3.UP * 1.3
	var target = _smart_aim(g["range"])
	var fwd := Vector3(-sin(fr.player.model.rotation.y), 0, -cos(fr.player.model.rotation.y))
	if target:
		var d: Vector3 = target.global_position - fr.player.global_position
		d.y = 0.0
		fwd = d.normalized()
		fr.player.model.rotation.y = atan2(-fwd.x, -fwd.z)   # turn to face the lock
	var landed := false
	if THROWN.has(id):   # grenades: thrown, not shot (the punch clip is the throw)
		landed = target != null
		fr.player.punch()
		var at: Vector3 = target.global_position if target else fr.player.global_position + fwd * g["range"] * 0.7
		if not target:
			at.y = fr.terrain.lift(at.x, at.z) if fr.terrain else fr.player.global_position.y - 1.0
		_lob(me + fwd * 0.6, at + Vector3.UP * 0.3, fwd, g, id, target)
	for p in (0 if THROWN.has(id) else g["pellets"]):
		var dir := fwd.rotated(Vector3.UP, (randf() - 0.5) * 2.0 * g["spread"]) if p > 0 or g["spread"] > 0.0 and g["pellets"] == 1 else fwd
		var end: Vector3 = me + dir * g["range"]
		if target and (p == 0 or g["pellets"] > 1 and _pellet_hits(target, dir)):
			end = target.global_position + Vector3.UP * 1.1
			landed = true
			if rng_on:
				_range_hit(target)
			else:
				_hit(end, dir, g, id)
		_tracer(me + dir * 0.8, end, g["fx"])
	match g["fx"]:
		_ when THROWN.has(id): Audio.sfx("whoosh", -4.0, 0.1)   # the bang comes on landing (_lob)
		"rocket": Audio.sfx("boom", -2.0, 0.1)
		"roar": Audio.sfx("roar", 0.0, 0.05)
		"cash": Audio.sfx("coin", 0.0, 0.1); Audio.sfx("whoosh_big", -4.0, 0.1)
		_: Audio.sfx("gunshot", -2.0, 0.1)
	fr.rig.shake = maxf(fr.rig.shake, 0.06 + g["hits"] * 0.02)
	if landed:
		_gain_xp(id)
	if not rng_on:   # gunfire in public: someone calls the police (street.gd owns wanted)
		if fr.street.has_method("add_heat"):
			fr.street.add_heat(0.1, 1.0)
		elif fr.street.heat < 1.0:
			fr.street.heat = minf(1.0, fr.street.heat + 0.1)
	return true


## Grenade flight: a spinning grenade on an arc (0.8 s) to the aimed spot, a short fuse flash, then the gun's own splash.
func _lob(a: Vector3, b: Vector3, dir: Vector3, g: Dictionary, id: String, target) -> void:
	var n := Node3D.new()
	fr.add_child(n)
	n.global_position = a
	if not preload("res://scripts/weapon_models.gd").attach(n, id):   # GLB not there yet: a small ball
		var mi := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.24   # 2× real size: it has to read from the chase cam
		ball.height = 0.48
		mi.mesh = ball
		var mat := StandardMaterial3D.new()
		mat.albedo_color = {"sone_bomb": Color(1, 0.78, 0.25), "bijli_gola": Color(0.35, 0.65, 1)}.get(id, Color(0.45, 0.42, 0.38))
		mat.metallic = 0.6
		mi.material_override = mat
		n.add_child(mi)
	else:
		n.scale = Vector3.ONE * 2.0   # GLB too: real size vanishes from the chase cam
	var trail_col: Color = {"sone_bomb": Color(1, 0.8, 0.3, 0.5), "bijli_gola": Color(0.4, 0.7, 1, 0.5)}.get(id, Color(0.8, 0.75, 0.65, 0.45))
	var peak := maxf(2.0, a.distance_to(b) * 0.25)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		n.global_position = a.lerp(b, t) + Vector3.UP * peak * 4.0 * t * (1.0 - t)
		n.rotation = Vector3(t * 14.0, t * 6.0, 0.0)
		fr.controls.centre_clear()   # no gang/area banner over the throw
		if Engine.get_process_frames() % 2 == 0:   # short trail
			_flash(n.global_position, trail_col, 0.35), 0.0, 1.0, 0.8)
	tw.tween_callback(func() -> void:   # fuse
		_flash(b, Color(1, 1, 0.85, 0.95), 1.0)
		Audio.sfx("beep", -4.0))
	tw.tween_interval(0.15)
	tw.tween_callback(func() -> void:
		n.queue_free()
		if rng_on:
			if is_instance_valid(target):
				_range_hit(target)
		else:
			_hit(b + Vector3.UP * 0.8, dir, g, id)
		# blast juice (13+: a golden puff, no gore): 2× flash, ground shockwave ring, flash light, shake
		var blast := Color(0.4, 0.7, 1, 0.9) if id == "bijli_gola" else Color(1, 0.55, 0.1, 0.9)
		_flash(b, blast, g["splash"] * 2.0)
		_flash(b + Vector3.UP * 0.5, Color(1, 0.85, 0.35, 0.8), g["splash"] * 1.2)   # golden puff
		var ring := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.85
		tor.outer_radius = 1.0
		ring.mesh = tor
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.albedo_color = Color(blast, 0.8)
		ring.material_override = rmat
		fr.add_child(ring)
		ring.global_position = b - Vector3.UP * 0.2
		ring.scale = Vector3(0.3, 0.3, 0.3)
		var light := OmniLight3D.new()
		light.light_color = blast
		light.light_energy = 6.0
		light.omni_range = g["splash"] * 3.0
		fr.add_child(light)
		light.global_position = b + Vector3.UP * 1.5
		var bt := ring.create_tween().set_parallel()
		bt.tween_property(ring, "scale", Vector3(1, 0.3, 1) * g["splash"] * 2.0, 0.45)
		bt.tween_property(rmat, "albedo_color:a", 0.0, 0.45)
		bt.tween_property(light, "light_energy", 0.0, 0.25)
		bt.chain().tween_callback(func() -> void: ring.queue_free(); light.queue_free())
		if id == "bijli_gola":   # blue sparks + crackle on top of the roar shockwave
			for k in 7:
				_flash(b + Vector3(randf_range(-1, 1) * g["splash"] * 0.5, randf() * 2.0, randf_range(-1, 1) * g["splash"] * 0.5), Color(0.35, 0.7, 1, 0.9), 1.2)
			Audio.sfx("zap", 0.0, 0.1)
		Audio.sfx("roar" if g["fx"] == "roar" else "boom", -2.0, 0.1)
		fr.rig.shake = maxf(fr.rig.shake, 0.25))


func _gain_xp(id: String) -> void:
	var before := level(id)
	Game.arsenal["xp"][id] = xp(id) + 1
	if level(id) > before:
		fr.controls.banner("%s  MK %s" % [GUNS[id]["name"], ["I", "II", "III", "IV"][level(id)]], "MASTERY UP  •  +1 HIT PER SHOT", 3.0)
		Audio.sfx("ring", 0.0, 0.0)
		Game.save_game()


func _hit(at: Vector3, dir: Vector3, g: Dictionary, id: String) -> void:
	var standing := _foes().filter(func(m): return not _is_down(m))
	for h in g["hits"] + level(id):
		fr.player.punched.emit(at, dir)
	match g["fx"]:
		"roar":   # shockwave: knocks back everyone around the impact
			fr.street.on_roar(at)
			_flash(at, Color(1, 0.9, 0.5, 0.8), g["splash"])
		"cash":
			MoneyStorm.spawn(fr, at)
			_flash(at, Color(0.4, 1, 0.5, 0.7), g["splash"])
		"rocket":
			_flash(at, Color(1, 0.55, 0.1, 0.9), g["splash"])
	if g["splash"] > 0.0 and g["fx"] != "roar":   # a ring of hits around the blast
		for k in 6:
			var off: Vector3 = Vector3(cos(k * TAU / 6.0), 0, sin(k * TAU / 6.0)) * g["splash"] * 0.6
			fr.player.punched.emit(at + off, off.normalized())
	if g["fx"] in ["", "rocket"]:   # bullets + rockets are lethal; cash and roar cannons only knock out
		for m in standing:
			if _is_down(m):
				_finish(m)


## Street gang members (they have "state") + rivals.gd hit squads (only "hp").
func _foes() -> Array:
	var out := []
	for g in fr.street.gangs:
		out.append_array(g["members"])
	if fr.story and fr.story.rivals:
		out.append_array(fr.story.rivals.thugs)
	return out


func _is_down(m: Dictionary) -> bool:
	return m["state"] == "down" if m.has("state") else m["hp"] <= 0


## Owner 2026-12-12: guns and cars may kill, but 13+ is the prime rule. So: no blood, no body left behind, no
## "killed" text. Falls, then a golden puff and gone. Gang members only, never police or civilians.
## street._reset_gang brings a NEW crew (visible again) when the gang respawns.
func _finish(m: Dictionary) -> void:
	if m.get("gone", false):
		return
	m["gone"] = true
	await get_tree().create_timer(2.0, false).timeout
	m["gone"] = false
	if is_instance_valid(m["node"]) and _is_down(m) and m["node"].visible:
		_flash(m["node"].global_position + Vector3.UP * 0.5, Color(1, 0.85, 0.45, 0.6), 2.0)
		m["node"].visible = false


## street.gd runs gang members over (speed > 8); whoever just went down at the bumper is finished too.
func _car_kills() -> void:
	var fast: bool = fr.driving and fr.car and absf(fr.car.speed) > 6.0
	for m in _foes():
		var down := _is_down(m)
		if down and not m.get("was_down", false) and fast and is_instance_valid(m["node"]) \
				and m["node"].global_position.distance_to(fr.car.global_position) < 6.0:
			_finish(m)
		m["was_down"] = down


func _pellet_hits(target: Node3D, dir: Vector3) -> bool:
	var d: Vector3 = target.global_position - fr.player.global_position
	d.y = 0.0
	return absf(d.normalized().signed_angle_to(dir, Vector3.UP)) < 0.18 or d.length() < 4.0


## SMART AIM: the closest live gang member / wanted thug (or range target) inside the cone in front of Sheru.
func _smart_aim(reach: float):
	var me: Vector3 = fr.player.global_position
	var face := Vector3(-sin(fr.player.model.rotation.y), 0, -cos(fr.player.model.rotation.y))
	var best = null
	var best_d := reach
	for n in _enemies():
		var d: Vector3 = n.global_position - me
		d.y = 0.0
		if d.length() < best_d and (d.length() < 3.0 or absf(face.signed_angle_to(d, Vector3.UP)) < AIM_CONE):
			best = n
			best_d = d.length()
	return best


func _enemies() -> Array:
	if rng_on:
		return _targets.map(func(t): return t["node"])
	var out := []
	for m in _foes():
		if not _is_down(m) and is_instance_valid(m["node"]) and m["node"].visible:
			out.append(m["node"])
	# Teen-safe (oversight 2026-12-12): smart aim never locks police or civilians, only gangs + the wanted thug.
	if fr.jobs.npc and is_instance_valid(fr.jobs.npc):
		out.append(fr.jobs.npc)
	return out


func _process(delta: float) -> void:
	if fr == null:
		return
	_cd = maxf(0.0, _cd - delta)
	_since_fire += delta
	_update_holster()
	_car_kills()
	fr.controls.fire_label = hud_label()
	var inside: bool = not fr.driving and at_shop()
	fr.controls.gun_btn = ({"gun_shop": "GUN SHOP", "gun_range": "SHOOTING RANGE"} if inside and not rng_on else {}).merged(vendors.pills() if vendors else {}).merged(races.pills() if races else {})
	if inside and not _was_in:   # BAROOD BHAI greets you
		fr.controls.subtitle("BAROOD BHAI", KEEPER_LINES[_line % KEEPER_LINES.size()], 3.0)
		_line += 1
	_was_in = inside
	if _keeper and inside:   # keeper turns to watch you
		var d: Vector3 = fr.player.global_position - _keeper.global_position
		_keeper.rotation.y = lerp_angle(_keeper.rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 4.0))
	if rng_on:
		_range_tick(delta)


# ---------------------------------------------------------------- shooting range

func start_range() -> void:
	if gun() == "":   # no gun yet: the house lends a pistol for the round
		if not Game.arsenal["owned"].has("pistol"):
			Game.arsenal["owned"].append("pistol")
			Game.arsenal["ammo"]["pistol"] = 0
			fr.controls.notify("BAROOD BHAI LENDS YOU HIS PISTOL. KEEP IT!", 2.5)
		equip("pistol")
	rng_on = true
	rng_t = RANGE_SECS
	rng_score = 0
	_spawn_t = 0.0
	fr.player.global_position = RANGE_POS + Vector3(0, 1, 0)
	fr.player.velocity = Vector3.ZERO
	fr.player.model.rotation.y = -PI / 2   # face +X, down the lane
	fr.rig.yaw = -PI / 2                   # camera looks down the lane too
	fr.controls.banner("SHOOTING RANGE", "HIT THE GOLD TARGETS  •  GOLDEN = 3 POINTS  •  30 SECONDS", 2.5)
	Audio.sfx("ring", 0.0, 0.0)


func _range_tick(delta: float) -> void:
	rng_t -= delta
	_spawn_t -= delta
	if _spawn_t <= 0.0 and _targets.size() < 3:
		_spawn_t = randf_range(0.4, 0.9)
		_spawn_target()
	for t in _targets.duplicate():
		t["t"] -= delta
		var n: Node3D = t["node"]
		n.scale = Vector3.ONE * clampf(minf(1.8 - t["t"], t["t"]) * 6.0, 0.05, 1.0) * float(n.get_meta("s", 1.0))   # pop up, pop down
		if t["t"] <= 0.0:
			_targets.erase(t)
			n.queue_free()
	fr.controls.notify("RANGE  %d s   •   SCORE %d   •   BEST %d" % [ceili(rng_t), rng_score, int(Game.arsenal["best"])], 0.3)
	if rng_t <= 0.0 or fr.player.global_position.distance_to(RANGE_POS) > 30.0:
		_end_range()


func _spawn_target() -> void:
	var gold := randf() < 0.2
	var n := Node3D.new()
	var post := CylinderMesh.new()
	post.top_radius = 0.05
	post.bottom_radius = 0.05
	post.height = 1.4
	Beast.part(n, post, Color(0.2, 0.2, 0.22), Vector3(0, 0.7, 0))
	for ring in 3:   # bullseye rings, facing the firing line (-X)
		var disc := CylinderMesh.new()
		disc.top_radius = 0.6 - ring * 0.2
		disc.bottom_radius = disc.top_radius
		disc.height = 0.06 + ring * 0.02
		var col := (Color(1, 0.8, 0.2) if gold else Color.WHITE) if ring % 2 == 0 else (Color(1, 0.5, 0.1) if gold else Color(0.85, 0.12, 0.1))
		Beast.part(n, disc, col, Vector3(-ring * 0.01, 1.7, 0), Vector3.ONE, Vector3(0, 0, PI / 2), 0.4, 0.5 if gold else 0.0)
	fr.add_child(n)
	n.global_position = RANGE_POS + Vector3(randf_range(7.0, 22.0), 0, randf_range(-6.0, 6.0))
	n.set_meta("s", 1.5)   # readable at phone size
	_targets.append({"node": n, "t": 1.8, "gold": gold})


func _range_hit(node: Node3D) -> void:
	for t in _targets:
		if t["node"] == node:
			rng_score += 3 if t["gold"] else 1
			fr.controls.add_floater("+%d" % (3 if t["gold"] else 1), Color(1, 0.85, 0.3))
			Audio.sfx("ring", -6.0, 0.15)
			_flash(node.global_position + Vector3.UP * 1.7, Color(1, 0.85, 0.3, 0.8), 1.2)
			_targets.erase(t)
			node.queue_free()
			return


func _end_range() -> void:
	rng_on = false
	for t in _targets:
		t["node"].queue_free()
	_targets.clear()
	var prize := rng_score * RANGE_PRIZE
	fr.money += prize
	var record := rng_score > int(Game.arsenal["best"])
	if record:
		Game.arsenal["best"] = rng_score
	Game.save_game()
	fr.controls.banner("NEW RECORD: %d!" % rng_score if record else "SCORE: %d" % rng_score, "PRIZE  +₹%s" % preload("res://scripts/life.gd")._fmt(prize), 3.5)
	Audio.sfx("coin", 0.0)
	Cloud.track("gun_range")


# ---------------------------------------------------------------- visuals

func _tracer(a: Vector3, b: Vector3, fx: String) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = {"rocket": 0.06, "roar": 0.25, "cash": 0.08}.get(fx, 0.02)
	m.bottom_radius = m.top_radius
	m.height = a.distance_to(b)
	mi.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = {"cash": Color(0.4, 1, 0.5), "roar": Color(1, 0.95, 0.7, 0.6)}.get(fx, Color(1, 0.85, 0.4))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	fr.add_child(mi)
	mi.global_position = (a + b) / 2.0
	if (b - a).normalized().cross(Vector3.UP).length() > 0.01:
		mi.look_at(b, Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI / 2)   # cylinder axis Y → along the shot
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.08 if fx == "" else 0.3)
	tw.tween_callback(mi.queue_free)


func _flash(at: Vector3, col: Color, size: float) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	mi.mesh = s
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	fr.add_child(mi)
	mi.global_position = at
	mi.scale = Vector3.ONE * 0.2
	var tw := mi.create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3.ONE * size * 0.8, 0.35)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(mi.queue_free)


## The gun in Sheru's right hand (procedural, gold + black). Rebuilt on equip.
func _show_gun() -> void:
	if _gun_node and is_instance_valid(_gun_node):
		_gun_node.queue_free()
	_gun_node = null
	var id := gun()
	if id == "":
		return
	var sks: Array = fr.player.model.find_children("*", "Skeleton3D", true, false)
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
	_gun_node = att
	var w := Node3D.new()
	att.add_child(w)
	w.scale = Vector3.ONE / att.global_transform.basis.get_scale()   # metres, whatever the GLB scale
	if preload("res://scripts/weapon_models.gd").attach(w, id):   # owner's 3D weapon design; boxes below are the fallback
		return
	var big := {"pistol": 1.0, "revolver": 1.15, "donali": 2.6, "toofan": 1.8, "baaz": 3.2, "brahmastra": 3.0, "paisa_top": 2.4, "dahaad": 2.8}.get(id, 2.0) as float
	var gold := Color(1.0, 0.76, 0.3)
	var black := Color(0.06, 0.06, 0.07)
	# barrel along the hand bone −X (same frame as the fight weapons), grip down the fist
	Beast.part(w, Beast.box(Vector3(0.22 * big, 0.05, 0.035)), black, Vector3(-0.1 * big, 0.08, 0.0), Vector3.ONE, Vector3.ZERO, 0.4, 0.3)
	Beast.part(w, Beast.box(Vector3(0.13 * big, 0.06, 0.04)), gold, Vector3(-0.04 * big, 0.1, 0.0), Vector3.ONE, Vector3.ZERO, 0.3, 0.45)
	Beast.part(w, Beast.box(Vector3(0.04, 0.1, 0.035)), gold, Vector3(0.0, 0.04, 0.0), Vector3.ONE, Vector3.ZERO, 0.3, 0.45)
	var tube_col := {"brahmastra": Color(0.2, 0.25, 0.15), "paisa_top": Color(0.15, 0.5, 0.25), "dahaad": gold}
	if tube_col.has(id):
		var tube := CylinderMesh.new()
		tube.top_radius = 0.12 if id == "dahaad" else 0.07
		tube.bottom_radius = 0.07
		tube.height = 0.9
		Beast.part(w, tube, tube_col[id], Vector3(-0.3, 0.15, 0.0), Vector3.ONE, Vector3(0, 0, PI / 2), 0.4, 0.5 if id == "dahaad" else 0.0)
		for k in 3:   # gold bands along the tube
			var band := CylinderMesh.new()
			band.top_radius = tube.top_radius + 0.012
			band.bottom_radius = band.top_radius
			band.height = 0.04
			Beast.part(w, band, gold, Vector3(-0.05 - k * 0.25, 0.15, 0.0), Vector3.ONE, Vector3(0, 0, PI / 2), 0.3, 0.45)
		if id == "brahmastra":
			var tip := CylinderMesh.new()   # warhead poking out of the muzzle
			tip.top_radius = 0.0
			tip.bottom_radius = 0.065
			tip.height = 0.2
			Beast.part(w, tip, Color(0.75, 0.12, 0.08), Vector3(-0.85, 0.15, 0.0), Vector3.ONE, Vector3(0, 0, PI / 2), 0.4)
			Beast.part(w, Beast.box(Vector3(0.12, 0.08, 0.05)), black, Vector3(-0.25, 0.25, 0.0), Vector3.ONE, Vector3.ZERO, 0.4, 0.3)   # sight


func _build_shop() -> void:
	var c := SHOP_POS
	var dark := Color(0.1, 0.09, 0.08)
	var gold := Color(1, 0.78, 0.25)
	var w := SHOP_HALF.x * 2.0
	var d := SHOP_HALF.y * 2.0
	fr._static_box(c + Vector3(SHOP_HALF.x, 3, 0), Vector3(0.6, 6, d), dark)                 # back wall
	for s in [-1.0, 1.0]:
		fr._static_box(c + Vector3(0, 3, s * SHOP_HALF.y), Vector3(w, 6, 0.6), dark)           # side walls
	Beast.part(fr, Beast.box(Vector3(w + 0.6, 0.4, d + 0.6)), dark, c + Vector3(0, 6.2, 0), Vector3.ONE, Vector3.ZERO, 0.4)
	Beast.part(fr, Beast.box(Vector3(w, 0.04, d)), Color(0.35, 0.3, 0.26), c + Vector3(0, 0.05, 0), Vector3.ONE, Vector3.ZERO, 0.7)
	Beast.part(fr, Beast.box(Vector3(0.3, 0.4, d + 0.6)), gold, c + Vector3(-SHOP_HALF.x - 0.2, 5.8, 0), Vector3.ONE, Vector3.ZERO, 0.3, 0.6)
	fr._static_box(c + Vector3(SHOP_HALF.x - 2.5, 0.55, 0), Vector3(1.2, 1.1, d * 0.6), gold, Vector3.ZERO, 0.3)   # counter
	for k in 5:   # guns on the back-wall rack
		Beast.part(fr, Beast.box(Vector3(0.1, 0.18, 1.4 + k * 0.25)), gold if k % 2 == 0 else Color(0.06, 0.06, 0.07), c + Vector3(SHOP_HALF.x - 0.45, 1.8 + k * 0.7, 0), Vector3.ONE, Vector3.ZERO, 0.4, 0.3)
	var lamp := OmniLight3D.new()   # warm light over the counter
	lamp.light_color = Color(1, 0.85, 0.6)
	lamp.light_energy = 1.5
	lamp.omni_range = 12.0
	lamp.position = c + Vector3(2, 5, 0)
	fr.add_child(lamp)
	for t in [["BANDOOK GHAR", 260, 7.2], ["GUNS  •  AMMO  •  SMART AIM  •  RANGE", 90, 5.0]]:
		var l := Label3D.new()
		l.text = t[0]
		l.font_size = t[1]
		l.outline_size = 18
		l.modulate = gold if t[1] > 100 else Color.WHITE
		l.position = c + Vector3(-SHOP_HALF.x - 0.5, t[2], 0)
		l.rotation.y = -PI / 2   # faces -X: the road
		fr.add_child(l)
	_keeper = Beast.glb("rhino")   # BAROOD BHAI behind the counter
	if _keeper:
		fr.add_child(_keeper)
		_keeper.global_position = c + Vector3(SHOP_HALF.x - 1.4, 0.05, 0)
		_keeper.rotation.y = -PI / 2
		var ap := Beast.anim(_keeper)
		if ap and ap.has_animation("idle_casual"):
			ap.play("idle_casual")
		var name_tag := Label3D.new()
		name_tag.text = "BAROOD BHAI"
		name_tag.font_size = 64
		name_tag.outline_size = 12
		name_tag.modulate = gold
		name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_tag.position = Vector3(0, 2.9, 0)
		_keeper.add_child(name_tag)


## Range lane behind the shop: sand floor, side berms, a back stop and a sign.
func _build_range() -> void:
	var c := RANGE_POS + Vector3(13, 0, 0)
	Beast.part(fr, Beast.box(Vector3(30, 0.04, 16)), Color(0.78, 0.66, 0.45), c + Vector3(0, 0.05, 0), Vector3.ONE, Vector3.ZERO, 0.9)
	for s in [-1.0, 1.0]:
		fr._static_box(c + Vector3(0, 1.0, s * 8.3), Vector3(30, 2.0, 0.6), Color(0.45, 0.36, 0.25))
	fr._static_box(c + Vector3(15.3, 2.0, 0), Vector3(0.8, 4.0, 17), Color(0.4, 0.32, 0.22))   # back stop
	Beast.part(fr, Beast.box(Vector3(0.3, 0.15, 16)), Color(1, 0.78, 0.25), RANGE_POS + Vector3(-1, 0.1, 0), Vector3.ONE, Vector3.ZERO, 0.3, 0.6)   # firing line
	var l := Label3D.new()
	l.text = "SHOOTING RANGE"
	l.font_size = 160
	l.outline_size = 16
	l.modulate = Color(1, 0.78, 0.25)
	l.position = c + Vector3(14.8, 4.8, 0)
	l.rotation.y = -PI / 2
	fr.add_child(l)


## Test: `-- --screen=freeroam --demo=guns --rich`: walk-in, shop, buy, inventory, range, then shoot a gang.
func demo() -> void:
	var step := func(secs: float, f: Callable) -> void:
		await get_tree().create_timer(secs, true).timeout
		f.call()
	fr.player.global_position = SHOP_POS + Vector3(-16, 1, 0)
	fr.player.model.rotation.y = -PI / 2
	await step.call(3.0, func(): fr.player.global_position = SHOP_POS + Vector3(-3, 1, 0); print("[guns] at shop: ", at_shop(), " deal: ", deal_id()))
	await step.call(2.0, func(): fr._on_button("gun_shop"))
	if "--shop-pages" in Game.args():   # look check: each SHOP page
		for c in 3:
			await step.call(1.2, func(): fr.guns_ui._tap("cat_%d" % c))
		await step.call(1.2, func(): get_tree().quit())
	await step.call(2.0, func(): fr.guns_ui._tap("buy_pistol"); fr.guns_ui._tap("buy_donali"); fr.guns_ui._tap("buy_paisa_top"); fr.guns_ui._tap("buy_dahaad"))
	await step.call(2.0, func(): fr.guns_ui._tap("tab_1"))
	await step.call(2.0, func(): fr.guns_ui._tap("equip_pistol"); print("[guns] arsenal ", Game.arsenal))
	await step.call(1.0, func(): fr.guns_ui.close(); fr._on_button("gun_range"))
	for i in 40:   # range: fire as fast as the gun allows
		await step.call(0.4, func(): fr._on_button("punch"))
	await step.call(2.0, func(): print("[guns] range done, best %d, money %d" % [Game.arsenal["best"], fr.money]))
	if rng_on:
		_end_range()
	_since_fire = 0.0
	print("[guns] holster: visible right after range=%s" % _gun_node.visible)
	await step.call(7.0, func(): print("[guns] holster: after 7 s idle visible=%s (want false)" % _gun_node.visible))
	fire()
	await step.call(0.1, func(): print("[guns] holster: after FIRE visible=%s (want true)" % _gun_node.visible))
	holster(true)
	await step.call(0.1, func(): print("[guns] holster: forced visible=%s (want false)" % _gun_node.visible))
	holster(false)
	var g: Dictionary = fr.street.gangs[0]
	var tgt: Node3D = g["members"][0]["node"]
	var down := func() -> int: return g["members"].filter(func(m): return m["state"] == "down").size()
	for id in ["paisa_top", "dahaad"]:
		equip(id)
		fr.player.global_position = tgt.global_position + Vector3(0, 1, 9)
		fr.player.model.rotation.y = 0.0   # face -Z, towards the gang
		for i in 3:
			await step.call(2.1, func(): fr._on_button("punch"); print("[guns] %s shot, down %d/%d" % [id, down.call(), g["members"].size()]))


## Test: `-- --screen=freeroam --demo=grenades --rich`: buy the 3 grenades, lob each at a street gang.
func demo_grenades() -> void:
	var wait := func(secs: float) -> void:   # no police in the middle of the test
		var t := 0.0
		while t < secs:
			fr.street.heat = 0.0
			fr.street.jail_t = 0.0
			await get_tree().process_frame
			t += get_process_delta_time()
	await wait.call(2.0)
	for i in THROWN.size():   # one gang each, so every throw is from range
		var id: String = THROWN[i]
		var g: Dictionary = fr.street.gangs[i % fr.street.gangs.size()]
		buy(id)
		if gun() != id:
			equip(id)
		fr.player.global_position = g["members"][0]["node"].global_position + Vector3(0, 1, 12)
		fr.player.model.rotation.y = 0.0   # face -Z, towards the gang
		await wait.call(1.0)
		fr._on_button("punch")
		await wait.call(2.0)
		print("[guns] %s thrown, down %d/%d" % [id, g["members"].filter(func(m): return _is_down(m)).size(), g["members"].size()])


## Test: `-- --screen=freeroam --demo=lethal --rich`: shotgun a gang, fists, reset, a rival squad, a car, a turf wave.
func demo_lethal() -> void:
	var wait := func(secs: float) -> void:   # no police / jail in the middle of the test
		var t := 0.0
		while t < secs:
			fr.street.heat = 0.0
			fr.street.jail_t = 0.0
			fr.player.health = 1.0
			await get_tree().process_frame
			t += get_process_delta_time()
	var count := func(i: int) -> String:
		var ms: Array = fr.street.gangs[i]["members"]
		return "down %d, gone %d of %d" % [ms.filter(func(m): return _is_down(m)).size(), ms.filter(func(m): return not m["node"].visible).size(), ms.size()]
	var aim_fire := func(list: Array) -> void:   # face the nearest one standing, shoot
		var best: Node3D = null
		for m in list:
			if is_instance_valid(m["node"]) and not _is_down(m) and (best == null or m["node"].global_position.distance_to(fr.player.global_position) < best.global_position.distance_to(fr.player.global_position)):
				best = m["node"]
		if best:
			var d: Vector3 = best.global_position - fr.player.global_position
			fr.player.model.rotation.y = atan2(-d.x, -d.z)
			fire()
	await wait.call(2.0)
	Game.turfs = {}   # test save only: every gang is at home
	for g in fr.street.gangs:
		fr.street._reset_gang(g)
	Game.arsenal["owned"] = ["donali"]
	Game.arsenal["ammo"]["donali"] = 99
	Game.arsenal["gun"] = ""
	equip("donali")
	fr.player.set_physics_process(false)   # stray keyboard input must not walk him off
	fr.rig.yaw = 0.0
	# 1. shotgun
	var g0: Dictionary = fr.street.gangs[0]
	fr.player.global_position = g0["home"] + Vector3(0, 0.1, 8)
	var cash: int = fr.money
	for k in 14:
		if g0["members"].all(func(m): return _is_down(m)):
			break
		aim_fire.call(g0["members"])
		await wait.call(1.0)
	print("[lethal] 1 shotgun, just after: ", count.call(0))
	await wait.call(2.6)
	print("[lethal] 1 shotgun, +2.6 s: %s | win: hostile=%s respawn=%.0f" % [count.call(0), g0["hostile"], g0["respawn"]])
	fr.street._reset_gang(g0)
	await wait.call(2.6)
	print("[lethal] 2 new crew ok: ", g0["members"].all(func(m): return m["node"].visible and m["hp"] >= 1.0 and not _is_down(m)))
	# 3. fists: knocked out, NOT gone
	equip("donali")
	var g1: Dictionary = fr.street.gangs[1]
	fr.player.global_position = g1["home"] + Vector3(0, 0.1, 8)
	for m in g1["members"]:
		fr.street._damage(g1, m, 9.0, Vector3.ZERO)
	await wait.call(3.0)
	print("[lethal] 3 fists: ", count.call(1))
	# 4. rival squad
	equip("donali")
	fr.story.rivals.hunt("naag", 3)
	await wait.call(0.5)
	var squad: Array = fr.story.rivals.thugs.duplicate()
	for k in 20:
		if fr.story.rivals.left() == 0:
			break
		aim_fire.call(squad)
		await wait.call(1.0)
	await wait.call(2.2)
	print("[lethal] 4 rivals: squad %d, left %d, bodies seen %d, war over=%s" % [squad.size(), fr.story.rivals.left(),
		squad.filter(func(t): return is_instance_valid(t["node"]) and t["node"].visible).size(), fr.story.rivals.who == ""])
	# 5. car
	var g2: Dictionary = fr.street.gangs[2]
	var tgt: Node3D = g2["members"][0]["node"]
	for m in g2["members"]:
		if m["node"].global_position.z > tgt.global_position.z:
			tgt = m["node"]
	fr.player.set_physics_process(true)
	fr.car = fr.cars[0]
	fr.player.global_position = fr.car.global_position + Vector3(3, 1, 0)
	fr._enter_car()
	fr.car.global_position = tgt.global_position + Vector3(0, 0.3, 12)
	fr.car.rotation = Vector3.ZERO
	fr.car._move_dir = Vector3.FORWARD
	fr.car.reset_physics_interpolation()
	for k in 40:
		if _is_down_node(g2, tgt):
			break
		fr.car.speed = 15.0
		await get_tree().physics_frame
	print("[lethal] 5 car hit: ", count.call(2))
	await wait.call(2.6)
	print("[lethal] 5 car, +2.6 s: ", count.call(2))
	# 6. turf war wave still counts finished enemies
	fr._on_button("exit")
	await wait.call(0.3)
	fr.player.set_physics_process(false)
	fr.player.global_position = g0["home"] + Vector3(0, 0.1, 8)
	fr.turf.start_war()
	for k in 25:
		if fr.turf.wave > 0:
			break
		aim_fire.call(g0["members"])
		await wait.call(1.0)
	print("[lethal] 6 turf war: wave counter %d (needs 1), cash %+d" % [fr.turf.wave, fr.money - cash])
	fr.player.set_physics_process(true)


func _is_down_node(g: Dictionary, n: Node3D) -> bool:
	return g["members"].any(func(m): return m["node"] == n and _is_down(m))
