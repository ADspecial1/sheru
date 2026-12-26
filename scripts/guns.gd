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
const RANGE_PRIZE := 2000   # ₹ per point
const DEAL_OFF := 0.3
const MASTERY := [20, 60, 150]   # landed shots for MK II, III, IV
const THROWN := ["kabaad_bomb", "sone_bomb", "bijli_gola"]   # lobbed by hand (_lob), not shot
## hits: punches per bullet · pellets: bullets per shot · spread: radians · splash: metres · fx: "" / rocket / cash / roar
## clip: rounds before a RELOAD · reload: seconds · auto: hold FIRE · style: how he holds it (gun_pose.gd) · scope: AIM zooms
## cash_shot: the gun fires your money instead of ammo (₹ per shot)
const GUNS := {
	"kabaad_bomb": {"name": "KABAAD BOMB", "price": 300000, "box": 5, "box_price": 30000, "hits": 7, "pellets": 1, "range": 18.0, "rate": 1.0, "spread": 0.0, "splash": 5.0, "fx": "rocket",
		"info": "Scrap-can grenade. Barbed wire, big bang."},
	"pistol":   {"clip": 12, "reload": 1.1, "style": "one", "snd": "shot_pistol", "name": "SONE KI PISTOL", "price": 500000, "box": 12, "box_price": 20000, "hits": 1, "pellets": 1, "range": 25.0, "rate": 0.35, "spread": 0.0, "splash": 0.0, "fx": "",
		"info": "Gold-plated 9mm. Light, quick, always ready."},
	"revolver": {"clip": 6, "reload": 1.7, "style": "one", "snd": "shot_revolver", "name": "SHER REVOLVER", "price": 1500000, "box": 6, "box_price": 40000, "hits": 3, "pellets": 1, "range": 35.0, "rate": 0.7, "spread": 0.0, "splash": 0.0, "fx": "",
		"info": "Six heavy rounds. One shot drops a goon."},
	"sone_bomb": {"name": "SONE KA BOMB", "price": 2000000, "box": 4, "box_price": 150000, "hits": 8, "pellets": 1, "range": 20.0, "rate": 1.0, "spread": 0.0, "splash": 6.0, "fx": "rocket",
		"info": "Gold-carbon grenade. The rich man's pineapple."},
	"donali":   {"clip": 2, "reload": 1.2, "style": "two", "snd": "shot_shotgun", "name": "DONALI SHOTGUN", "price": 4000000, "box": 8, "box_price": 60000, "hits": 1, "pellets": 5, "range": 12.0, "rate": 0.9, "spread": 0.06, "splash": 0.0, "fx": "",
		"info": "Double barrel. Clears a whole crowd up close."},
	"bijli_gola": {"name": "BIJLI GOLA", "price": 8000000, "box": 3, "box_price": 400000, "hits": 7, "pellets": 1, "range": 22.0, "rate": 1.2, "spread": 0.0, "splash": 8.0, "fx": "roar",
		"info": "Electric orb. Lightning knocks the whole gang down."},
	"toofan":   {"clip": 30, "reload": 1.5, "style": "two", "auto": true, "snd": "shot_smg", "name": "TOOFAN SMG", "price": 10000000, "box": 40, "box_price": 100000, "hits": 1, "pellets": 1, "range": 28.0, "rate": 0.1, "spread": 0.06, "splash": 0.0, "fx": "",
		"info": "A storm of lead. Hold FIRE."},
	"kabaad_top": {"clip": 1, "reload": 1.6, "style": "shoulder", "snd": "shot_launcher", "name": "KABAAD TOP", "price": 20000000, "box": 3, "box_price": 300000, "hits": 7, "pellets": 1, "range": 45.0, "rate": 1.8, "spread": 0.0, "splash": 5.0, "fx": "rocket",
		"info": "Junkyard rocket launcher. Pipes, gauges, boom."},
	"baaz":     {"clip": 5, "reload": 1.8, "style": "two", "scope": true, "snd": "shot_sniper", "name": "BAAZ SNIPER", "price": 25000000, "box": 5, "box_price": 150000, "hits": 6, "pellets": 1, "range": 120.0, "rate": 1.2, "spread": 0.0, "splash": 0.0, "fx": "",
		"info": "Hawk-eye scope. Hits anything you can see."},
	"brahmastra": {"clip": 1, "reload": 1.8, "style": "shoulder", "snd": "shot_launcher", "name": "BRAHMASTRA LAUNCHER", "price": 100000000, "box": 3, "box_price": 1000000, "hits": 10, "pellets": 1, "range": 60.0, "rate": 1.5, "spread": 0.0, "splash": 6.0, "fx": "rocket",
		"info": "Rocket launcher. Blows a gang off its feet."},
	"paisa_top": {"style": "heavy", "snd": "shot_launcher", "name": "PAISA TOP", "price": 200000000, "box": 0, "box_price": 0, "cash_shot": 100000, "hits": 2, "pellets": 1, "range": 30.0, "rate": 0.5, "spread": 0.0, "splash": 3.0, "fx": "cash",
		"info": "Cash cannon. Fires bundles of your own money (₹1 lakh a shot)."},
	"dahaad":   {"clip": 100, "reload": 2.4, "style": "heavy", "auto": true, "snd": "shot_bolt", "name": "DAHAAD CANNON", "price": 500000000, "box": 100, "box_price": 2000000, "hits": 1, "pellets": 1, "range": 45.0, "rate": 0.09, "spread": 0.035, "splash": 0.0, "fx": "bolt",
		"info": "Electric gatling. Hold FIRE and four barrels roar."},
}
const WM := preload("res://scripts/weapon_models.gd")
const Pose := preload("res://scripts/gun_pose.gd")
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
var _gun_node: Node3D     # on the RightHand bone
var _gun_model: Node3D
var _pose: Pose
var fx: Node3D            # gun_fx.gd
var wheel                 # weapon_wheel.gd
var aiming := false
var _spray := 0.0         # > 0: firing without AIM, camera comes over the shoulder, he strafes and shoots where it looks
var _back := NAN          # camera pitch to go back to afterwards
var _reload_t := 0.0      # seconds left
var _fire_yaw := NAN      # hip shot: he keeps facing it for a moment
var _aim_dir := Vector3.FORWARD
var _aim_at: Dictionary = {}   # what the crosshair is on (_trace)
var chota
var _keeper: Node3D
var _was_in := false
var _line := 0
var rng_on := false        # shooting range running
var rng_t := 0.0
var rng_score := 0
var _targets: Array = []   # [{node, t, gold}]
var _spawn_t := 0.0


func setup_save() -> void:
	var defaults := {"owned": [], "gun": "", "ammo": {}, "xp": {}, "best": 0, "melee": ""}
	for k in defaults:
		if not Game.arsenal.has(k):
			Game.arsenal[k] = defaults[k]
	if not Game.arsenal.has("clip"):   # first run with clips: Dahaad became a gatling, 1 old shot = 20 rounds
		Game.arsenal["clip"] = {}
		if Game.arsenal["ammo"].has("dahaad"):
			Game.arsenal["ammo"]["dahaad"] = ammo("dahaad") * 20


func setup(freeroam) -> void:
	fr = freeroam
	setup_save()
	if "--allguns" in Game.args():   # owner's play test: every weapon, plenty of ammo (test runs never touch the real save)
		for id in GUNS:
			if not Game.arsenal["owned"].has(id):
				Game.arsenal["owned"].append(id)
			Game.arsenal["ammo"][id] = 900
		for id in Game.WEAPONS:
			if not Game.owned.has(id):
				Game.owned.append(id)
	fx = preload("res://scripts/gun_fx.gd").new()
	add_child(fx)
	wheel = preload("res://scripts/weapon_wheel.gd").new()
	wheel.guns = self
	fr.guns_ui.add_sibling(wheel)
	_build_shop()
	_build_range()
	chota = preload("res://scripts/chota.gd").new().setup(fr)   # Sheru's son at home (pills via guns)
	vendors = preload("res://scripts/vendors.gd").new().setup(fr)   # G13 street vendors (pills routed via guns)
	add_child(vendors)
	phone = preload("res://scripts/phone_apps.gd").new().setup(fr)   # G7 SherGram / Auto / Bank (pills via guns)
	add_child(phone)
	races = preload("res://scripts/races.gd").new().setup(fr)   # G23 races / stunts / drift zone
	add_child(races)
	_show_gun()
	if "--demo=wheel" in Game.args():   # look check: the weapon wheel, open
		get_tree().create_timer(5.0).timeout.connect(func(): fr._on_button("gun_wheel"))
	if "--demo=guns" in Game.args():
		demo.call_deferred()
	if "--demo=gunplay" in Game.args():
		var chk = preload("res://scripts/gun_check.gd").new()
		chk.guns = self
		add_child(chk)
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
	return at_ghar() or fr.villages.gun_shops.any(func(c): return absf(fr.player.global_position.x - c.x) < 8.8 and absf(fr.player.global_position.z - c.z) < 9.0)


## BANDOOK GHAR itself: BAROOD BHAI and the range are only here.
func at_ghar() -> bool:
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
	select("" if gun() == id else id)


## What is in his hand: a gun, a melee weapon or "" (bare paws).
func held() -> String:
	return gun() if gun() != "" else str(Game.arsenal.get("melee", ""))


func select(id: String) -> void:
	Game.arsenal["gun"] = id if GUNS.has(id) else ""
	Game.arsenal["melee"] = id if Game.WEAPONS.has(id) else ""
	_reload_t = 0.0
	_fire_yaw = NAN
	fr.player.aim_yaw = NAN
	if not GUNS.has(id):
		aiming = false
	Game.save_game()
	_show_gun()
	_since_fire = 1.5   # show it for a few seconds
	if id != "":
		Audio.sfx("gun_empty", -4.0, 0.05)


## Rounds in the gun now. -1 = this one has no clip (bombs, cash).
func clip(id: String) -> int:
	var n: int = GUNS[id].get("clip", 0) if GUNS.has(id) else 0
	return mini(int(Game.arsenal["clip"].get(id, n)), ammo(id)) if n > 0 else -1


func ammo_text() -> String:
	var id := gun()
	if id == "":
		return ""
	if GUNS[id].has("cash_shot"):
		return "₹1 LAKH A SHOT"
	if clip(id) < 0:
		return "%d LEFT" % ammo(id)
	return "%d / %d" % [clip(id), ammo(id) - clip(id)]


func can_reload() -> bool:
	var id := gun()
	return id != "" and clip(id) >= 0 and _reload_t <= 0.0 and clip(id) < int(GUNS[id]["clip"]) and ammo(id) > clip(id) and not rng_on


func reload() -> void:
	if can_reload():
		_reload_t = GUNS[gun()]["reload"]
		_since_fire = 0.0
		Audio.sfx("gun_reload", -3.0, 0.05)


func _busy() -> bool:
	var c = fr.controls
	return _forced or fr.driving or c.get("hide_context") == true or float(c.get("_sub_t")) > 0.0 or fr.street.get("jail_t") > 0.0 or c.paused or not fr.player.visible or fr.player.swimming


func toggle_aim() -> void:
	aiming = not aiming and gun() != "" and not _busy()
	_since_fire = minf(_since_fire, 1.0)


## Hide the gun mesh while a store/cutscene shows Sheru up close (stores_ui calls this). No gun = no-op.
func holster(on: bool) -> void:
	_forced = on
	_update_holster()


## GTA-style: the gun is in his hand only right after firing. Hidden while talking, driving, in a store, BUSTED/
## WASTED, jailed, or any cutscene (hud.hide_context), even if he just fired.
func _update_holster() -> void:
	if not (_gun_node and is_instance_valid(_gun_node)):
		return
	_gun_node.visible = not _busy() and (_since_fire < HOLSTER_SECS or rng_on or aiming or _reload_t > 0.0)


## Pills routed here by freeroam (`gun_*`).
func button(id: String) -> void:
	match id:
		"gun_shop":
			fr.guns_ui.open(0)
		"gun_range":
			start_range()
		"gun_aim":
			toggle_aim()
		"gun_reload":
			reload()
		"gun_wheel":
			if wheel.visible:
				wheel.close()
			elif not _busy():
				wheel.open()
		_ when id.begins_with("gun_race_") or id.begins_with("gun_trial_"):
			races.tap(id.trim_prefix("gun_"))
		_ when id.begins_with("gun_app_"):
			phone.tap(id.trim_prefix("gun_app_"))
		_ when id.begins_with("gun_ven_"):
			vendors.tap(id.trim_prefix("gun_ven_"))
		_ when id.begins_with("gun_son_"):
			chota.tap(id.trim_prefix("gun_son_"))


func hud_label() -> String:
	var id := gun()
	if id == "" or fr.driving:
		return ""
	if rng_on:
		return "FIRE  ∞"
	if GUNS[id].has("cash_shot"):
		return "FIRE  ₹1L"
	if _reload_t > 0.0:
		return "RELOADING"
	return ammo_text() if ammo(id) > 0 else "NO AMMO"


## Called by the PUNCH button. Returns false when Sheru should punch instead (no gun / empty).
func fire() -> bool:
	var id := gun()
	if fr.driving:
		return false
	if fr.player.swimming:   # hands full: no gun, no punch
		return true
	if id == "":
		if Game.arsenal.get("melee", "") != "":   # club or blade in the paw: the punch reaches further and hits twice
			_since_fire = 0.0
			get_tree().create_timer(0.12).timeout.connect(func():
				var f := _facing()
				fr.player.punched.emit(fr.player.global_position + f * 1.9 + Vector3.UP * 1.2, f))
		return false
	var g: Dictionary = GUNS[id]
	var cash: int = g.get("cash_shot", 0)
	if not rng_on:
		if cash > 0 and fr.money < cash:
			fr.controls.notify("PAISA KHATAM!  THE PAISA TOP NEEDS ₹1 LAKH A SHOT", 1.5)
			return false
		if cash == 0 and ammo(id) <= 0:
			fr.controls.notify("NO AMMO!  BUY MORE AT BANDOOK GHAR", 1.5)
			Audio.sfx("gun_empty", -2.0, 0.0)
			aiming = false
			return false
	_since_fire = 0.0   # draw the gun (even on cooldown)
	if _cd > 0.0 or _reload_t > 0.0 or wheel.visible:
		return true
	if clip(id) == 0 and not rng_on:
		reload()
		return true
	_cd = g["rate"]
	if not rng_on:
		if cash > 0:
			fr.money -= cash
		else:
			if clip(id) > 0:
				Game.arsenal["clip"][id] = clip(id) - 1
			Game.arsenal["ammo"][id] = ammo(id) - 1
	var me: Vector3 = fr.player.global_position + Vector3.UP * 1.5
	var from := me
	var dir := _facing()
	var near := 0.0
	var target = null
	var first := not aiming and _spray <= 0.0
	if not THROWN.has(id) and not rng_on or _spray > 0.0:
		_spray = 0.9
	if aiming or (_spray > 0.0 and not first):   # straight down the crosshair; the joystick only moves his feet
		from = fr.rig.cam.global_position
		dir = -fr.rig.cam.global_basis.z
		near = maxf(0.0, (me - from).dot(dir))
		target = _aim_at.get("node")
	else:
		target = _smart_aim(g["range"])   # first shot: straight ahead of the camera, or at the enemy close to that line
		dir = (_chest(target) - me).normalized() if target else fr.rig.forward_flat()
		_fire_yaw = atan2(-dir.x, -dir.z)
		fr.player.model.rotation.y = _fire_yaw
		if _spray > 0.0:
			if is_nan(_back):
				_back = fr.rig.pitch
			fr.rig.yaw = _fire_yaw if target else fr.rig.yaw
			create_tween().tween_property(fr.rig, "pitch", asin(clampf(dir.y, -0.6, 0.6)), 0.1)
	if not rng_on:
		_alarm(fr.player.global_position)
	var landed := false
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	if THROWN.has(id):   # grenades: thrown, not shot (the punch clip is the throw)
		landed = target != null
		fr.player.punch()
		var at: Vector3 = target.global_position if target else fr.player.global_position + flat * g["range"] * 0.7
		if aiming and not target:
			at = _trace(from, dir, near + g["range"], near)["point"]
			var out: Vector3 = (at - fr.player.global_position).limit_length(g["range"])
			at = fr.player.global_position + out
		if not target:
			at.y = fr.terrain.lift(at.x, at.z) if fr.terrain else fr.player.global_position.y - 1.0
		_lob(me + flat * 0.6, at + Vector3.UP * 0.3, flat, g, id, target)
		Audio.sfx("whoosh", -4.0, 0.1)   # the bang comes on landing (_lob)
	else:
		var muzzle := muzzle_at()
		var seen := {}
		for p in g["pellets"]:
			var d := dir
			if p > 0 or (g["spread"] > 0.0 and g["pellets"] == 1):
				var s: float = g["spread"] * (0.45 if aiming else 0.6)
				d = (dir + fr.rig.cam.global_basis.x * randf_range(-s, s) + Vector3.UP * randf_range(-s, s) * 0.6).normalized()
			var h := _trace(from, d, near + g["range"], near)
			if g["fx"] == "rocket":
				var kick := flat
				fx.rocket(muzzle, h["point"], func() -> void: _blast(h["point"], kick, g, id, h["node"]))
				landed = h["node"] != null
				continue
			_tracer(muzzle, h["point"], g["fx"])
			if h["node"]:
				landed = true
				if rng_on:
					if not seen.has(h["node"]):
						_range_hit(h["node"])
					seen[h["node"]] = true
				elif g["fx"] == "cash":
					_hit(_chest(h["node"]), flat, g, id)
				else:   # one bullet, one body: whoever stands next to them is not touched
					_shoot(h["node"], flat, g["hits"] + level(id), h["head"])
			elif h["body"] is Node and h["body"].is_in_group("cars"):   # metal: dents on that side, smoke, fire, boom (car_damage.gd)
				landed = landed or not h["body"].wrecked
				_shoot_car(h["body"], h["point"], d, 0.05 * (g["hits"] + level(id)))
			elif h["wall"]:
				fx.mark(h["point"], h["normal"])
				_flash(h["point"], Color(0.75, 0.7, 0.62, 0.5), 0.4)
				if g["fx"] == "cash" and not rng_on:
					_hit(h["point"], flat, g, id)
		var col: Color = {"bolt": Color(0.35, 0.75, 1.0), "cash": Color(0.5, 1, 0.55)}.get(g["fx"], Color(1, 0.78, 0.4))
		fx.muzzle(muzzle, (h_dir(muzzle, dir)), col, 0.75 + 0.12 * g["hits"] + 0.1 * g["pellets"])
		if g["fx"] == "" and id != "revolver" and id != "donali":
			fx.shell(_point("Eject"), _right())
		Audio.sfx(g["snd"], -3.0, 0.05)
		if g["fx"] == "cash":
			Audio.sfx("coin", 0.0, 0.1)
		if _pose:
			_pose.recoil = 1.0 if g["rate"] > 0.2 else 0.45
	fr.rig.shake = maxf(fr.rig.shake, 0.03 + g["hits"] * 0.015)
	if aiming or not first:
		fr.rig.pitch += minf(0.03, 0.004 + g["hits"] * 0.006)   # muzzle climb
	if landed:
		_gain_xp(id)
		fr.controls.hit_t = 0.18
	if clip(id) == 0 and ammo(id) > 0 and not rng_on:   # empty: he reloads by himself
		get_tree().create_timer(0.3).timeout.connect(func():
			if gun() == id and clip(id) == 0:
				reload())
	if not rng_on:   # gunfire in public: someone calls the police (street.gd owns wanted)
		var heat := 0.1 if g["rate"] > 0.2 else 0.02
		if fr.street.has_method("add_heat"):
			fr.street.add_heat(heat, 1.0)
		elif fr.street.heat < 1.0:
			fr.street.heat = minf(1.0, fr.street.heat + heat)
	return true


func _facing() -> Vector3:
	return Vector3(-sin(fr.player.model.rotation.y), 0, -cos(fr.player.model.rotation.y))


func _right() -> Vector3:
	return _facing().cross(Vector3.UP)


func h_dir(muzzle: Vector3, dir: Vector3) -> Vector3:
	var b := _aim_dir if aiming else dir
	return b if b.length() > 0.1 else (muzzle - fr.player.global_position).normalized()


func _chest(n: Node3D) -> Vector3:
	return n.global_position + Vector3.UP * (2.55 if rng_on else 1.3)


func _point(nm: String) -> Vector3:
	if _gun_model and is_instance_valid(_gun_model) and _gun_model.is_inside_tree():
		var e := _gun_model.find_child(nm, true, false) as Node3D
		if e:
			return e.global_position
	return fr.player.global_position + Vector3.UP * 1.5 + _facing() * 0.8


## Barrel end; the arms may still be on their way up, then it is where they will be.
func muzzle_at() -> Vector3:
	if _pose and _pose.weight > 0.8 and not _pose.ready_pose:
		return _point("Muzzle")
	return fr.player.global_position + Vector3.UP * 1.65 + _facing() * 0.9 + _right() * 0.25


## First thing along the ray: {point, node (enemy or null), wall, normal}. Enemies have no physics bodies: upright capsules here.
func _trace(o: Vector3, d: Vector3, reach: float, near := 0.0) -> Dictionary:
	var best := reach
	var out := {"point": o + d * reach, "node": null, "wall": false, "normal": Vector3.UP, "body": null, "head": false}
	var q := PhysicsRayQueryParameters3D.create(o + d * near, o + d * reach, 1 | 2 | 256, [fr.player.get_rid()])
	var h: Dictionary = fr.get_world_3d().direct_space_state.intersect_ray(q)
	if h:
		best = o.distance_to(h["position"])
		out = {"point": h["position"], "node": null, "wall": true, "normal": h["normal"], "body": h["collider"], "head": false}
	var fl := Vector2(d.x, d.z).length_squared()
	if fl < 0.001:
		return out
	for n in _bodies():
		var to: Vector3 = n.global_position - o
		var t := (to.x * d.x + to.z * d.z) / fl
		if t < near or t > best + 0.4:
			continue
		var p := o + d * t
		var side := Vector2(p.x - n.global_position.x, p.z - n.global_position.z).length()
		var y: float = p.y - n.global_position.y
		if side < (0.95 if rng_on else 0.4) + 0.006 * t and y > -0.1 and y < (3.6 if rng_on else 2.7):
			best = t
			out = {"point": p, "node": n, "wall": false, "normal": -d, "body": null, "head": not rng_on and y > 1.85}
	return out


## street.gd: is Sheru pointing a gun at (or just shooting near) this one?
func threat(n: Node3D) -> bool:
	if gun() == "" or THROWN.has(gun()) or not (aiming or _since_fire < 2.0):
		return false
	var d: Vector3 = n.global_position - fr.player.global_position
	var look: Vector3 = fr.rig.forward_flat() if fr.rig.aim else _facing()
	return d.length() < 40.0 and absf(look.signed_angle_to(Vector3(d.x, 0, d.z), Vector3.UP)) < 0.6


## Grenade flight: a spinning grenade on an arc (0.8 s) to the aimed spot, a short fuse flash, then the gun's own splash.
func _lob(a: Vector3, b: Vector3, dir: Vector3, g: Dictionary, id: String, target) -> void:
	var n := Node3D.new()
	fr.add_child(n)
	n.global_position = a
	var model := WM.make(id)
	if model == null:   # GLB not there yet: a small ball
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
		n.add_child(model)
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
		_blast(b, dir, g, id, target))


## Explosion at b (bomb or rocket): the hits, then the show.
func _blast(b: Vector3, dir: Vector3, g: Dictionary, id: String, target) -> void:
	if "--demo=grenades" in Game.args():
		print("[guns] %s lands at %s, gang %s" % [id, b.round(), fr.street.gangs.slice(0, 3).map(func(q): return q["members"].map(func(m): return "%.0f m %s %.1f" % [m["node"].global_position.distance_to(b), m["state"], m["hp"]]))])
	if rng_on:
		if is_instance_valid(target):
			_range_hit(target)
	else:
		_hit(b + Vector3.UP * 0.8, dir, g, id)
	if not rng_on and g["fx"] != "cash":   # whoever and whatever stands in the blast
		_alarm(b)
		for n in _people():
			if n.global_position.distance_to(b) < g["splash"]:
				_knock(n, n.global_position - b)
				fr.street.add_heat(1.0, 4.0)
		for c in get_tree().get_nodes_in_group("cars"):
			var off: Vector3 = c.global_position - b
			if off.length() < g["splash"] + 2.0 and not c.active:
				_shoot_car(c, c.global_position - off.normalized() * 1.5 + Vector3.UP * 0.7, off.normalized(), 0.25 * g["hits"] * (1.0 - off.length() / (g["splash"] + 3.0)))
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
	fr.rig.shake = maxf(fr.rig.shake, 0.25)


func _gain_xp(id: String) -> void:
	var before := level(id)
	Game.arsenal["xp"][id] = xp(id) + 1
	if level(id) > before:
		fr.controls.banner("%s  MK %s" % [GUNS[id]["name"], ["I", "II", "III", "IV"][level(id)]], "MASTERY UP  •  +1 HIT PER SHOT", 3.0)
		Audio.sfx("ring", 0.0, 0.0)
		Game.save_game()


func _hit(at: Vector3, dir: Vector3, g: Dictionary, id: String) -> void:
	var standing := _foes().filter(func(m): return not _is_down(m))
	if g["splash"] > 0.0:   # everyone in the blast once, weaker towards the edge (repeated punches push them out of their own reach)
		var near: Array = standing + fr.street.cops + (fr.story._thugs if fr.story else [])
		for n in near.map(func(m): return m["node"]):
			if is_instance_valid(n):
				var off: Vector3 = (n.global_position - at) * Vector3(1, 0, 1)
				if off.length() < g["splash"]:
					_shoot(n, off.normalized(), ceili((g["hits"] + level(id)) * (1.0 - 0.5 * off.length() / g["splash"])), false, true, g["fx"] == "rocket")
		fr.player.punched.emit(at, dir)   # the chain thief and the wanted thug listen to this
	else:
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
	if g["fx"] in ["", "rocket", "bolt"]:   # bullets + rockets are lethal; cash and roar cannons only knock out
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


## SMART AIM: the closest live gang member / wanted thug (or range target) inside the cone in front of Sheru.
func _smart_aim(reach: float):
	var me: Vector3 = fr.player.global_position
	var face: Vector3 = fr.rig.forward_flat()   # the camera, not where the joystick walks him
	var best = null
	var best_d := reach
	for n in _enemies():
		var d: Vector3 = n.global_position - me
		d.y = 0.0
		if d.length() < best_d and (d.length() < 3.0 or absf(face.signed_angle_to(d, Vector3.UP)) < AIM_CONE) and _sees(n):
			best = n
			best_d = d.length()
	return best


## Nothing solid between Sheru and n.
func _sees(n: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(fr.player.global_position + Vector3.UP * 1.6, _chest(n), 1 | 256, [fr.player.get_rid()])
	var h: Dictionary = fr.get_world_3d().direct_space_state.intersect_ray(q)
	return h.is_empty() or h["position"].distance_to(_chest(n)) < 1.2


func _enemies() -> Array:
	if rng_on:
		return _targets.map(func(t): return t["node"])
	var out := []
	for m in _foes():
		if not _is_down(m) and is_instance_valid(m["node"]) and m["node"].visible:
			out.append(m["node"])
	if fr.story:   # story brawl: they carry hp, not state
		for th in fr.story._thugs:
			if th["hp"] > 0 and is_instance_valid(th["node"]) and th["node"].visible:
				out.append(th["node"])
	# Teen-safe (oversight 2026-12-12): smart aim never locks police or civilians, only gangs + the wanted thug.
	# 2026-12-24 (owner): the police who are hunting him count too. Passers-by never do: only a bullet aimed by hand reaches them.
	if fr.jobs.npc and is_instance_valid(fr.jobs.npc):
		out.append(fr.jobs.npc)
	for c in fr.street.cops:
		if c["t"] <= 0.0:
			out.append(c["node"])
	return out


## Everyone a bullet can touch: enemies + passers-by. Never children.
func _bodies() -> Array:
	return _enemies() if rng_on else _enemies() + _people()


## Passers-by in the city + villagers.
func _people() -> Array:
	return fr.react.everyone()


func _knock(n: Node3D, dir: Vector3) -> bool:
	return fr.traffic.knock(n, dir) or fr.villages.knock(n, dir) or fr.react.knock(n, dir)


## One hit on exactly this one. 13+: police and passers-by are knocked out, bloodless, and get up again.
func _shoot(n: Node3D, dir: Vector3, hits: int, head := false, mine := true, lethal := true) -> void:
	if head:
		hits *= 3
		if mine:
			fr.controls.add_floater("HEADSHOT!", Color(1, 0.85, 0.3))
	for g in fr.street.gangs:
		for m in g["members"]:
			if m["node"] == n:
				fr.street._damage(g, m, 0.34 * hits, dir, mine)
				if lethal and _is_down(m):
					_finish(m)
				return
	for c in fr.street.cops:
		if c["node"] == n:
			fr.street._knock_cop(c, mine, 7.0)
			return
	if fr.story:
		for t in fr.story.rivals.thugs:
			if t["node"] == n:
				fr.story.rivals.hit(t, hits)
				if lethal and t["hp"] <= 0:
					_finish(t)
				return
		for t in fr.story._thugs:
			if t["node"] == n:
				fr.story.hit(t, hits)
				return
	if _knock(n, dir):
		if mine:
			fr.street.add_heat(1.0, 3.0)
		return
	fr.player.punched.emit(_chest(n), dir)   # the wanted thug (jobs.gd)


func _shoot_car(c, at: Vector3, dir: Vector3, amount: float) -> void:
	c.damage(amount, at, dir)
	c.panic = 7.0
	_flash(at, Color(1, 0.85, 0.5, 0.9), 0.35)   # sparks
	Audio.sfx("block", -8.0, 0.25)


var _alarm_t := 0.0


## Gunfire: passers-by run, drivers step on it.
func _alarm(at: Vector3) -> void:
	hot = 10.0
	if _alarm_t > 0.0:
		return
	_alarm_t = 0.5
	fr.traffic.panic(at, 38.0)
	fr.villages.panic(at, 38.0)
	fr.react.panic(at, 38.0)
	fr.react.terror = 25.0
	for c in get_tree().get_nodes_in_group("cars"):
		if c.ai and c.global_position.distance_to(at) < 45.0:
			c.panic = 7.0


var hot := 0.0   # seconds since-gunfire countdown: the bodyguards keep their pistols out


func _process(delta: float) -> void:
	if fr == null:
		return
	_cd = maxf(0.0, _cd - delta)
	_since_fire += delta
	_alarm_t -= delta
	hot = maxf(0.0, hot - delta)
	_aim_tick(delta)
	_update_holster()
	_car_kills()
	fr.controls.fire_label = hud_label()
	var inside: bool = not fr.driving and at_shop()
	fr.controls.gun_btn = ({"gun_shop": "GUN SHOP"}.merged({"gun_range": "SHOOTING RANGE"} if at_ghar() else {}) if inside and not rng_on else {}).merged(vendors.pills() if vendors else {}).merged(races.pills() if races else {}).merged(chota.pills() if chota else {})
	inside = inside and at_ghar()
	if inside and not _was_in:   # BAROOD BHAI greets you
		fr.controls.subtitle("BAROOD BHAI", KEEPER_LINES[_line % KEEPER_LINES.size()], 3.0)
		_line += 1
	_was_in = inside
	if _keeper and inside:   # keeper turns to watch you
		var d: Vector3 = fr.player.global_position - _keeper.global_position
		_keeper.rotation.y = lerp_angle(_keeper.rotation.y, atan2(-d.x, -d.z), minf(1.0, delta * 4.0))
	if rng_on:
		_range_tick(delta)


func _aim_tick(delta: float) -> void:
	var id := gun()
	var c = fr.controls
	if held() != "" and not (_gun_node and is_instance_valid(_gun_node)):   # Sheru was rebuilt (outfit, story)
		_show_gun()
	if aiming and (id == "" or _busy()):
		aiming = false
	if _busy():
		wheel.close()
	if _reload_t > 0.0:
		_reload_t -= delta
		if _reload_t <= 0.0 and id != "":
			Game.arsenal["clip"][id] = mini(GUNS[id]["clip"], ammo(id))
	var g: Dictionary = GUNS.get(id, {})
	var pull: bool = id != "" and not _busy() and not wheel.visible and (c.held.has("punch") or Input.is_physical_key_pressed(KEY_F))
	if pull and g["fx"] in ["", "bolt"] and (rng_on or ammo(id) > 0):   # hold FIRE = keep firing, every gun at its own speed
		fire()
	_spray = 0.0 if id == "" or _busy() else (maxf(_spray, 0.5) if pull and _spray > 0.0 else maxf(0.0, _spray - delta))
	if _spray <= 0.0 and not aiming and not is_nan(_back):
		if fr.rig.pitch > _back:
			create_tween().tween_property(fr.rig, "pitch", _back, 0.35)
		_back = NAN
	var up := aiming or _spray > 0.0
	var rig = fr.rig
	var scoped: bool = aiming and g.get("scope", false)
	rig.aim = up
	rig.scope = scoped
	_aim_at = {}
	if up:
		c._ban_t = 0.0   # no area banner over the crosshair (notices stay)
		var o: Vector3 = rig.cam.global_position
		var d: Vector3 = -rig.cam.global_basis.z
		var near := maxf(0.0, (fr.player.global_position + Vector3.UP * 1.5 - o).dot(d))
		_aim_at = _trace(o, d, near + g["range"], near)
		_aim_dir = (_aim_at["point"] - (fr.player.global_position + Vector3.UP * 1.7)).normalized()
		if near + 1.5 > o.distance_to(_aim_at["point"]):   # a wall right at his nose: point along the view
			_aim_dir = d
		_magnet(o, d, near, g["range"], delta)
	elif not is_nan(_fire_yaw) and _since_fire < 0.7:
		var t = _smart_aim(g.get("range", 1.0))
		_aim_dir = Vector3(-sin(_fire_yaw), 0, -cos(_fire_yaw)) if t == null else (_chest(t) - fr.player.global_position - Vector3.UP * 1.7).normalized()
	else:
		_aim_dir = _facing()
	fr.player.aim_yaw = rig.yaw if up else (_fire_yaw if _since_fire < 0.7 and id != "" else NAN)
	fr.player.aiming = up
	c.cross = 0 if not up else (2 if scoped else 1)
	var on = _aim_at.get("node")
	c.cross_hot = on != null and on in _enemies()
	if on != null and not c.cross_hot and not rng_on:   # a gun in the face: that passer-by runs
		fr.traffic.panic(fr.player.global_position, 0.0, on)
		fr.villages.panic(fr.player.global_position, 0.0, on)
	c.has_gun = id != ""
	c.aim_on = aiming
	c.can_reload = can_reload()
	c.reload_k = _reload_t / g["reload"] if _reload_t > 0.0 and g.has("reload") else 0.0
	c.weapon_id = held()
	if _pose and is_instance_valid(_pose):
		var shown: bool = _gun_node != null and is_instance_valid(_gun_node) and _gun_node.visible
		var raised: bool = up or _since_fire < 0.9 or _reload_t > 0.0 or rng_on
		_pose.ready_pose = not raised
		_pose.want = 1.0 if shown and (raised or _pose.style != "one") else 0.0
		_pose.aim = _aim_dir
		_pose.lean = wrapf(fr.player.model.rotation.y - atan2(-_aim_dir.x, -_aim_dir.z), -PI, PI) if raised else 0.0
		_pose.reload = 1.0 - _reload_t / g["reload"] if _reload_t > 0.0 and g.has("reload") else -1.0


## Thumbs are not mice: the view leans gently towards an enemy who is almost under the crosshair.
func _magnet(o: Vector3, d: Vector3, near: float, reach: float, delta: float) -> void:
	var best := 0.075
	var pull := Vector2.ZERO
	for n in _enemies():
		var to := _chest(n) - o
		if to.length() < near + 1.0 or to.length() > near + reach:
			continue
		var a := d.angle_to(to)
		if a < best and a > 0.004 and _sees(n):
			best = a
			var u := to.normalized()
			pull = Vector2(wrapf(atan2(-u.x, -u.z) - atan2(-d.x, -d.z), -PI, PI), asin(clampf(u.y, -1, 1)) - asin(clampf(d.y, -1, 1)))
	fr.rig.yaw += pull.x * minf(1.0, delta * 3.0)
	fr.rig.pitch += pull.y * minf(1.0, delta * 3.0)


# ---------------------------------------------------------------- shooting range

var _lent := false   # Barood Bhai's pistol: goes back when the round ends


func _give_back() -> void:
	if _lent:
		_lent = false
		Game.arsenal["owned"].erase("pistol")
		equip("")


func start_range() -> void:
	if gun() == "":   # no gun yet: the house lends a pistol for the round
		if not Game.arsenal["owned"].has("pistol"):
			Game.arsenal["owned"].append("pistol")
			_lent = true
			fr.controls.notify("BAROOD BHAI LENDS YOU HIS PISTOL FOR THIS ROUND", 2.5)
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
	_give_back()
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
	mat.albedo_color = {"cash": Color(0.4, 1, 0.5), "bolt": Color(0.4, 0.8, 1), "roar": Color(1, 0.95, 0.7, 0.6)}.get(fx, Color(1, 0.85, 0.4))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	fr.add_child(mi)
	mi.global_position = (a + b) / 2.0
	if (b - a).normalized().cross(Vector3.UP).length() > 0.01:
		mi.look_at(b, Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI / 2)   # cylinder axis Y → along the shot
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.08 if fx in ["", "bolt"] else 0.3)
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


## The weapon in Sheru's right paw. Guns also get gun_pose.gd, which puts both arms on them.
func _show_gun() -> void:
	for n in [_gun_node, _pose]:
		if n and is_instance_valid(n):
			n.queue_free()
	_gun_node = null
	_gun_model = null
	_pose = null
	var id := held()
	var sks: Array = fr.player.model.find_children("*", "Skeleton3D", true, false)
	if id == "" or sks.is_empty():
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
	var w := Node3D.new()   # metres, whatever the GLB scale
	att.add_child(w)
	w.scale = Vector3.ONE / att.global_transform.basis.get_scale()
	if not GUNS.has(id) or THROWN.has(id):
		WM.attach(w, id)
		return
	_gun_model = WM.make(id)
	var hold := Pose.hold()
	_pose = Pose.new()
	_pose.style = GUNS[id]["style"]
	_pose.fore = WM.point(_gun_model, "Fore")
	_pose.mag = WM.point(_gun_model, "Mag")
	_pose.under = _pose.style == "two"
	_gun_model.transform = Transform3D(hold.basis.scaled(_gun_model.scale), hold.origin)
	w.add_child(_gun_model)
	sk.add_child(_pose)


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
	var wall := ["pistol", "revolver", "donali", "toofan", "baaz", "kabaad_top", "brahmastra", "dahaad", "paisa_top"]
	Beast.part(fr, Beast.box(Vector3(0.06, 4.0, 10.4)), Color(0.36, 0.2, 0.11), c + Vector3(SHOP_HALF.x - 0.34, 3.2, 0), Vector3.ONE, Vector3.ZERO, 0.6)   # walnut panel
	var spot := OmniLight3D.new()
	spot.light_color = Color(1, 0.88, 0.68)
	spot.light_energy = 3.0
	spot.omni_range = 9.0
	spot.distance_fade_enabled = true
	spot.distance_fade_begin = 30.0
	fr.add_child(spot)
	spot.position = c + Vector3(SHOP_HALF.x - 4.5, 4.4, 0)
	for k in wall.size():   # the real guns on the back wall, three by three
		var gm := WM.make(wall[k])
		fr.add_child(gm)
		gm.position = c + Vector3(SHOP_HALF.x - 0.5, 2.1 + (k / 3) * 1.2, (k % 3 - 1) * 3.2)
		gm.scale *= 2.0 if k in [0, 1] else 1.7
		for mi in gm.find_children("*", "GeometryInstance3D", true, false):
			mi.visibility_range_end = 26.0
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
	await step.call(2.0, func(): print("[guns] range score %d (want 5+), money %d" % [rng_score, fr.money]))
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
		fr.rig.yaw = 0.0   # look -Z, towards the gang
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
	Game.turfs = {}   # a hideout already won has nobody standing
	for g in fr.street.gangs:
		fr.street._reset_gang(g)
	for i in THROWN.size():   # one gang each, so every throw is from range
		var id: String = THROWN[i]
		var g: Dictionary = fr.street.gangs[i % fr.street.gangs.size()]
		buy(id)
		if gun() != id:
			equip(id)
		fr.player.global_position = g["members"][0]["node"].global_position + Vector3(0, 1, 12)
		fr.rig.yaw = 0.0   # look -Z, towards the gang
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
			fr.rig.yaw = atan2(-d.x, -d.z)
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
