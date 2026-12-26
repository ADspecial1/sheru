extends Node
## Release checks. In the open world: `-- --screen=freeroam --demo=prod` (money, guns, police, gangs).
## Login (needs the Firebase auth emulator + a Firestore stand-in on this computer): `-- --screen=menu --emulator --demo=account`.
const LifeScript := preload("res://scripts/life.gd")
var fr
var fails := 0


func ok(c: bool, what: String) -> void:
	fails += 0 if c else 1
	print("[prod] %s %s" % ["PASS" if c else "FAIL", what])


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func go(p: Vector3) -> void:
	fr.player.global_position = p
	fr.player.velocity = Vector3.ZERO
	fr.player.reset_physics_interpolation()


func _ready() -> void:
	if fr == null:
		await wait(1.0)
		await _account()
	else:
		await wait(3.0)
		await _world()
	print("[prod] DONE fails=%d" % fails)
	get_tree().quit()


func _world() -> void:
	var st = fr.street
	# a brand-new player
	var z: Dictionary = Game.zara   # the live world holds these two; a real NEW GAME happens in the menu
	var so: Dictionary = Game.social
	Game.reset()
	Game.zara = z
	Game.social = so
	so.erase("day")
	ok(Game.cash == -1 and Game.garage.is_empty() and Game.business.is_empty() and Game.arsenal.is_empty(), "NEW GAME clears money, cars, businesses, guns")
	fr.guns.setup_save()
	fr.life.setup(fr)
	ok(fr.money >= 300000 and fr.money <= 600000, "a new player starts with ₹%d" % fr.money)
	ok(Game.arsenal["owned"].is_empty() and fr.guns.gun() == "", "and owns no gun")
	var g: Dictionary = fr.guns.GUNS
	ok(g.keys().all(func(id): return g[id]["price"] > 0), "every gun costs money")
	fr.money = 100000
	ok(not fr.guns.buy("pistol") and Game.arsenal["owned"].is_empty(), "too poor for the pistol: no pistol")
	fr.money = 600000
	ok(fr.guns.buy("pistol") and fr.money < 600000 and Game.arsenal["owned"] == ["pistol"], "bought it: money gone, gun his")
	Game.arsenal["owned"].clear()
	fr.guns.select("")
	fr.guns.start_range()
	ok(fr.guns.gun() == "pistol", "the range lends him a pistol")
	fr.guns._end_range()
	ok(Game.arsenal["owned"].is_empty() and fr.guns.gun() == "", "and takes it back")
	# playing pays, standing about does not
	var m0: int = fr.money
	fr.life._play_t = 599.5
	fr.life._still_t = 0.0
	await wait(1.2)
	ok(fr.money - m0 >= 10000, "10 minutes of play pay (+₹%d)" % (fr.money - m0))
	fr.life._still_t = 61.0
	fr.life._play_t = 599.5
	fr.life._play_at = fr.player.global_position
	m0 = fr.money
	await wait(1.2)
	ok(fr.money - m0 < 10000, "standing still pays nothing")
	# a fine never goes below zero
	fr.money = 1000
	st._lock_up()
	await wait(0.3)
	ok(fr.money == 0, "₹1,00,000 fine with ₹1,000 in his pocket: ₹%d left, not minus" % fr.money)
	st._release()
	await wait(0.3)
	# police: caught in the open, lost behind walls
	for stars in [2.0, 5.0]:
		go(Vector3(60, 0.6, 20))
		st.heat = 0.0
		st._clear_cops()
		st.add_heat(stars)
		fr.player.health = 1.0
		await wait(4.0)
		var n: int = st.cops.size()
		ok(n > 0 and not st.hiding() and st.heat >= stars - 0.01, "%d★: %d police on him, they see him" % [stars, n])
		ok(fr.controls.evading == false, "stars solid while seen")
		st.bust = 0.0
		go(Vector3(-140, 0.6, -140))
		await wait(2.5)
		if not st.hiding():
			print("[prod] info unseen %.1f busy %s jail %.1f heat %.1f bust %.2f at %s, police at %s, cars %d" % [st._unseen, fr.story.wasted.busy, st.jail_t, st.heat, st.bust, fr.player.global_position.round(), st.cops.map(func(c): return [c["node"].global_position.round(), c["insp"], c["t"]]), st.cop_cars.size()])
		ok(st.hiding() and fr.controls.evading, "ran 250 m: they lost sight of him, stars blink")
		var t := 0.0
		while st.heat > 0.0 and t < 60.0:
			await wait(0.5)
			t += 0.5
			fr.player.health = 1.0
		ok(st.heat <= 0.0 and st.cops.is_empty(), "%d★ gone after %.0f s hidden" % [stars, t + 2.5])
	# standing still in front of them = arrested
	go(Vector3(60, 0.6, 20))
	st.add_heat(2.0)
	var t2 := 0.0
	while st.jail_t <= 0.0 and t2 < 25.0:
		for gd in fr.guards:   # his bodyguards knock the police down again and again (as they should): keep them away
			gd["node"].global_position = Vector3(400, 0, 400)
		await wait(0.5)
		t2 += 0.5
		if fmod(t2, 5.0) == 0.0:
			print("[prod] info t %.0f unseen %.1f heat %.1f bust %.2f alert %.1f cops %s busy %s" % [t2, st._unseen, st.heat, st.bust, st._alert, st.cops.map(func(c): return [c["node"].global_position.round(), c["t"]]), fr.story.wasted.busy])
		fr.player.health = 1.0
	ok(st.jail_t > 0.0, "stands still with 2★: arrested after %.0f s" % t2)
	st._release()
	st._clear_cops()
	# gangs hit back
	var gang: Dictionary = st.gangs[0]
	var punches: int = ceili(gang["members"][1]["hp"] / 0.34)
	ok(punches >= 4 and punches <= 8, "a hyena thug takes %d punches" % punches)
	fr.player.health = 1.0
	go(gang["home"] + Vector3(0, 0.6, 4))
	st._damage(gang, gang["members"][1], 0.1, Vector3.ZERO)
	await wait(6.0)
	ok(fr.player.health < 0.85 or fr.story.wasted.busy, "6 s in their middle without fighting back: health %.2f" % fr.player.health)


func _sign_in(sub: String, who: String) -> void:
	Account.busy = "SIGNING IN..."
	await Account._on_google(JSON.stringify({"sub": sub, "email": sub + "@example.com", "email_verified": true, "name": who}).uri_encode())


func _account() -> void:
	for f in DirAccess.get_files_at("user://"):   # leftovers of an earlier run (names from this test's own profiles only)
		if f == "account_test_uids.txt":
			for u in FileAccess.get_file_as_string("user://" + f).split("\n", false):
				Game.drop_profile(u)
	Game.reset()
	Game.cash = 1234567
	Game.garage = ["sherx"]
	Game.turfs = {"0": true}
	Game.play_s = 500
	var sub := "test%d" % Time.get_unix_time_from_system()
	await _sign_in(sub, "Test Sher")
	ok(Account.signed_in() and Account.player_name == "Test Sher" and Account.error == "", "signed in as %s (%s)" % [Account.player_name, Account.error])
	if not Account.signed_in():
		return
	var id: String = Account.uid
	var log_f := FileAccess.open("user://account_test_uids.txt", FileAccess.WRITE)
	log_f.store_string(id)
	log_f.close()
	ok(Game.cash == 1234567 and Game.garage == ["sherx"], "guest progress came along")
	ok(Account.synced_at > 0, "and is saved online")
	var dir := OS.get_environment("BASE_SHOTS")
	if dir != "":   # pictures of the profile panel, then of the menu behind it
		var ui = get_tree().root.find_children("*", "", true, false).filter(func(n): return n.has_method("_profile_tap"))[0]
		for nm in ["profile", "menu"]:
			ui._profile_tap("profile" if nm == "profile" else "p_close")
			await get_tree().create_timer(1.0).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, nm])
	Game.cash = 9999999
	Game.play_s = 900
	await Account.sign_out()
	ok(not Account.signed_in() and Game.save_path == Game.SAVE_PATH, "signed out: guest again")
	Game.drop_profile(id)   # a new phone: nothing on it
	Game._unpack(ConfigFile.new())
	await _sign_in(sub, "Test Sher")
	ok(Account.uid == id and Game.cash == 9999999 and Game.garage == ["sherx"] and Game.turfs == {"0": true} and Game.play_s == 900, "new phone, same login: ₹%d, %s, %d s are back" % [Game.cash, Game.garage, Game.play_s])
	Account._token = ""
	Account._token_end = 0.0
	ok(await Account.push(), "an expired login renews by itself")
	await Account.sign_out()
	await _sign_in(sub + "b", "Dusra Player")
	ok(Account.uid != id and Account.signed_in(), "a second player gets an own profile")
	var other: String = Account.uid
	var r: Dictionary = await Account._http(Account.DOC + id, HTTPClient.METHOD_GET)
	ok(r["code"] == 403, "and cannot open the first one's save (%d)" % r["code"])
	ok(not Game.import_save("{\"x\":1}") and not Game.import_save("rubbish"), "a broken cloud save is refused")
	Account._token_end = 0.0
	await Account.delete_account()
	ok(not Account.signed_in() and Account.error == "", "account deleted (%s)" % Account.error)
	ok(not FileAccess.file_exists("user://save_%s.cfg" % other), "its save is gone from the phone")
	await _sign_in(sub, "Test Sher")
	await Account.delete_account()
	ok(not Account.signed_in(), "first account deleted too")
