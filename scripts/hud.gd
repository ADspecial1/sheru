extends Control
## Full game HUD + multi-touch input. Everything is drawn in _draw (no textures needed).
## Theme: black glass panels, gold borders, Teko font, Material icons.

signal button_pressed(id: String)
signal world_tap(pos: Vector2)   # quick tap on the 3D view (sponsor billboard clicks)
var _look_start := Vector2.ZERO
var _look_t0 := 0

const GOLD := UIKit.GOLD   # one palette: ui_kit.gd
const GOLD_LIGHT := UIKit.GOLD_LIGHT
const GOLD_DARK := UIKit.GOLD_DARK
const PANEL := UIKit.PANEL
const PANEL_LIGHT := Color(0.1, 0.15, 0.28, 0.9)
const RED := UIKit.RED
const JOY_RADIUS := 120.0

const IC_CAR := ""
const IC_FIST := ""
const IC_JUMP := ""
const IC_ROAR := ""
const IC_PAUSE := ""
const IC_HEART := ""
const IC_BOLT := ""
const IC_RUN := ""
const IC_EXIT := ""
const IC_FLAG := ""
const IC_SUN := ""
const IC_WALLET := ""
const IC_TALK := ""   # chat
const IC_MONEY := ""
const IC_DOWN := "\uead0"   # keyboard_double_arrow_down
const IC_PHONE := "\ue32c"   # smartphone
const IC_ARROW := ""

# ---- input state (read by game)
var move := Vector2.ZERO
var look_delta := Vector2.ZERO
var sprint_on := false
var held := {}          # hold buttons (nitro, drift): id -> touch index
var nitro := 1.0        # car nitro tank 0..1 (drawn on the NITRO button)
const HOLD := ["nitro", "drift", "punch"]

# ---- display state (written by game)
var money := 0
var health := 1.0
var stamina := 1.0
var driving := false
var flying := false       # helicopter: NITRO/DRIFT buttons become UP/DOWN
var altitude := 0.0
var near_car := false
var near_npc := false
var speed_kmh := 0.0
var roar_cd := 0.0          # 0..1 remaining
var clock_text := "09:00 AM"
var fps := 0
var mission_tag := "MISSION 1"
var mission_title := "SHER KI WAPSI"
var mission_obj := ""
var paused := false

# minimap
var map_player := Vector3.ZERO
var map_facing := 0.0       # player world yaw
var map_cam_yaw := 0.0
var map_car := Vector3.ZERO
var map_coins: Array = []
var map_npcs: Array = []    # [{pos, color}]
var road_coords: Array = []
var road_w := 11.0
var mansion_rect := Rect2(-15, -15, 30, 30)
var map_pois: Array = []        # [{pos, color, name}]: labelled on the big map
var map_half := 320.0           # city half-size (m) for the big map
var map_isles: Array = []       # [centre, half, land colour, little drawings ("pine" crop dune block)]
var map_land := Rect2()          # the continent (world xz); drawn under every region
var map_area := Rect2()          # what zoom 1 shows (continent + the southern ocean)
var map_tapu: Array = []         # sea islands: [polygon world x/z, colour]
var map_lake := Rect2()          # inland lake (world xz)
var big_map := false:
	set(v):
		if v and not big_map:
			map_pan = Vector2.ZERO
		big_map = v
		_bm_touch = -1
var map_zoom := 1.0             # big map: 1 = whole city, 2 / 4 = closer around Sheru
var mini_zoom := 1.0            # minimap scale
var has_wp := false             # waypoint set from the big map (gold GPS route)
var waypoint := Vector3.ZERO
var evading := false            # street.gd: police have lost sight of Sheru
var wanted := 0.0               # street.gd: stars 0..5
var hunter := ""                # street.gd: "INSPECTOR VIKRAAL" while he's after Sheru
var police_pills: Array = []    # street.gd: [id, icon, label, hot] (bribe, lockpick, jailbreak)
var bag_open := false           # street.gd BAG overlay
var bag_items: Array = []       # [id, icon, title, status, ready]
var hide_context := false       # street.gd: WASTED / BUSTED screen up, no situation pills on top of it
var story_pills: Array = []     # gta_missions.gd: RETRY after a failed mission
var caller := {}                # gta_missions.gd: SHER PHONE incoming call {name, kind, until}
var cinema := false             # gta_missions.gd: mission intro cam (black bars)
var payout := {}                # gta_missions.gd: MISSION PASSED card {title, cash, respect, until}
var bust := 0.0
var jail_left := 0.0
var offer_t := 0.0              # "2× INAAM" ad button
var shop_label := ""
var paint_on := false
var reveal_on := false
var offline_amt := 0             # life.gd: offline business earnings (2× with an ad)
var networth := 0
var phone_page := 0              # phone_apps.gd: more than 6 apps → MORE tile flips to page 2
var fans := -1                   # phone_apps.gd SherGram fans (profile card); -1 = hidden
var phone_open := false         # SHER PHONE overlay (sena.gd apps)
var phone_apps: Array = []      # [id, icon, title, status, ready]
var car_hp := 1.0               # damage bar under the speedo
var store_btn := {}             # stores.gd: {"store": "KAPDE"/"KHANA"} inside a G1 store
var gun_btn := {}               # guns.gd: {"gunshop": label} inside BANDOOK GHAR
var vhud := false               # vehicle_hud.gd is up: no joystick / speedo / drive buttons here, pills move up
var has_gun := false             # guns.gd: a gun is in his hand (AIM / RELOAD buttons)
var aim_on := false
var can_reload := false
var reload_k := 0.0              # 1 → 0 while reloading
var weapon_id := ""              # picture on the weapon button
var cross := 0                   # crosshair: 0 none, 1 cross, 2 sniper scope
var cross_hot := false           # an enemy is under it
var hit_t := 0.0                 # hit marker
var fire_label := ""            # guns.gd: "FIRE 12" when a gun is equipped ("" = PUNCH)
var turf_btn := {}              # turf.gd: {"turf_war": label} at an enemy adda          # next to a hidden covered car           # near an owned paintable car: RANG button
var stories: Array = []         # [title] for the KAHANIYAN list on the big map
var story_on := ""              # title of the running story ("" = none)
var zara_btns := {}             # zara.gd hud_buttons(): id -> label
var dil := -1.0                 # Zara DIL meter 0..100 (-1 = hidden)
var dil_label := ""
var hearts_t := 0.0             # floating hearts burst            # Dubey Cars: "KHAREEDO ₹25 CR" when next to a car for sale

# ---- internals
var f_ui: Font
var f_bold: Font
var f_icon: Font
var _joy_index := -1
var _joy_center := Vector2.ZERO
var _joy_knob := Vector2.ZERO
var _look_index := -1
var _flash := {}
var _money_shown := 0.0
var _banner_t := 0.0
var _floaters: Array = []
var _notice := ""
var _sub_who := ""
var _sub := ""
var _sub_t := 0.0
var hero_kind := "lion"          # whose face/name the HUD shows (story: Vikrant)
var hero_name := "SHERU SINGH"
var _notice_t := 0.0
var _time := 0.0
var _sb_cache := {}


func _vs() -> Vector2:
	return get_viewport_rect().size


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var teko: FontFile = load("res://assets/fonts/Teko.ttf")
	var ts := TextServerManager.get_primary_interface()
	var fv := FontVariation.new()
	fv.base_font = teko
	fv.variation_opentype = {ts.name_to_tag("wght"): 500}
	f_ui = fv
	var fb := FontVariation.new()
	fb.base_font = teko
	fb.variation_opentype = {ts.name_to_tag("wght"): 700}
	f_bold = fb
	f_icon = load("res://assets/fonts/MaterialIcons.ttf")
	_money_shown = money


# ================================================================ API

func show_mission(tag: String, title: String, obj: String) -> void:
	mission_tag = tag
	mission_title = title
	mission_obj = obj
	_banner_t = 0.0


var _notice_born := 0.0
var area_name := "ROYAL HEIGHTS"   # shown under the name in the profile card
var _ban_title := ""
var _ban_sub := ""
var _ban_t := 0.0


var _ban_total := 2.6
var _sub_at := Vector3.INF
## ONE centre slot for banner() + notify(): higher prio replaces what's showing, the rest queue
## (max 3, same text merged), each one stays ≥ 1.5 s. prio: 0 ambient, 1 normal, 2 important, 3 must-see.
var _cq: Array = []          # queued [kind, title, sub, secs, prio, key, queued_at]
var _cur_prio := -1
var _cur_age := 0.0
var _cur_text := ""
var _cur_key := ""


## Big gold banner sliding down from the top (car name, new area).
## key: a live line (countdown, distance) with the same key updates in place instead of queueing.
func banner(title: String, sub := "", secs := 2.6, prio := 1, key := "") -> void:
	_centre(["banner", title, sub, secs, prio, key])


## Drop everything queued or showing (e.g. BUSTED: old chase news is stale).
func centre_clear() -> void:
	_cq.clear()
	_ban_t = 0.0
	_notice_t = 0.0


var _later: Array = []   # ambient banners held while the police are on Sheru: [item, held_at]


func _centre(it: Array) -> void:
	if it[0] == "banner" and it[4] <= 1 and (wanted > 0.0 or bust > 0.0):   # rich list / income / car name: not over a chase
		_later = _later.filter(func(q): return q[0][1] != it[1])
		_later.append([it, _time])
		if _later.size() > 3:
			_later.pop_front()
		return
	var showing := _ban_t > 0.0 or _notice_t > 0.0
	if it[5] != "":
		_cq = _cq.filter(func(q): return q[5] != it[5])   # only the newest of a keyed line matters
		if showing and it[5] == _cur_key:   # update in place: no pop, no fade, timer refreshed
			_cur_text = it[1]
			if _ban_t > 0.0:
				_ban_title = it[1]
				_ban_sub = it[2]
				_ban_t = maxf(_ban_t, it[3])
			else:
				_notice = it[1]
				_notice_t = maxf(_notice_t, it[3])
			return
	if showing and it[1] == _cur_text:   # same message again: keep it up longer
		_ban_t = maxf(_ban_t, it[3]) if it[0] == "banner" and _ban_t > 0.0 else _ban_t
		_notice_t = maxf(_notice_t, it[3]) if _notice_t > 0.0 else _notice_t
		return
	if not showing or it[4] > _cur_prio:
		_centre_show(it)
		return
	_cq = _cq.filter(func(q): return q[1] != it[1])
	_cq.append(it + [_time])   # [6] = queued at: news older than its own secs is stale, dropped
	if _cq.size() > 3:
		_cq.pop_front()


func _centre_show(it: Array) -> void:
	_cur_prio = it[4]
	_cur_age = 0.0
	_cur_text = it[1]
	_cur_key = it[5]
	if it[0] == "banner":
		_notice_t = 0.0
		_ban_title = it[1]
		_ban_sub = it[2]
		_ban_t = it[3]
		_ban_total = maxf(it[3], 0.5)
	else:
		_ban_t = 0.0
		_notice = it[1]
		_notice_t = it[3]
		_notice_born = _time


func _centre_tick(delta: float) -> void:
	_cur_age += delta
	_cq = _cq.filter(func(q): return _time - q[6] < q[3])
	var showing := _ban_t > 0.0 or _notice_t > 0.0
	if not _cq.is_empty() and (not showing or _cur_age >= 1.5):
		var best := 0   # highest prio first, oldest among equals
		for i in _cq.size():
			if _cq[i][4] > _cq[best][4]:
				best = i
		_centre_show(_cq.pop_at(best))
	elif not showing and not _later.is_empty() and wanted <= 0.0 and bust <= 0.0:
		var held: Array = _later.pop_front()
		if _time - held[1] < 20.0:   # still fresh: show it now
			_centre(held[0])
	elif not showing:
		_cur_prio = -1
		_cur_text = ""
		_cur_key = ""


func _draw_area_banner() -> void:
	if _ban_t <= 0.0:
		return
	var s := _vs()
	var t := _ban_t
	var a := clampf(t * 2.5, 0.0, 1.0)
	var slide := clampf((_ban_total - t) * 6.0, 0.0, 1.0)
	var y := lerpf(s.y * 0.38 + 40.0, s.y * 0.38, 1.0 - pow(1.0 - slide, 3))   # same slot as notify(); short rise, never behind the mission banner
	var w := maxf(f_bold.get_string_size(_ban_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x, 260.0) + 80
	draw_rect(Rect2(s.x / 2 - w / 2, y + 12, w, 3), Color(GOLD, a))
	var lines := _fit_centre(f_bold, _ban_title, 64, Color(GOLD_LIGHT, a), y, 8)
	if _ban_sub != "":
		_fit_centre(f_ui, _ban_sub, 28, Color(1, 1, 1, a * 0.85), y + 46 + (lines - 1) * 56, 4)



func notify(text: String, secs := 2.0, prio := 1, key := "") -> void:
	_centre(["notice", text, "", secs, prio, key])


## Centre-column text that never runs under the money pill / minimap: shrink down to 70 %, then
## wrap to 2 lines. Returns the number of lines drawn.
func _fit_centre(font: Font, text: String, fs: int, col: Color, y: float, outline: int) -> int:
	var s := _vs()
	var colw := maxf(s.x - 2.0 * 400.0, s.x * 0.4)   # money pill (left) and minimap + side buttons (right)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w <= colw:
		_text(font, Vector2(0, y), text, fs, col, HORIZONTAL_ALIGNMENT_CENTER, s.x, outline)
		return 1
	var small := int(fs * maxf(0.7, colw / w))
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x <= colw:
		_text(font, Vector2(0, y), text, small, col, HORIZONTAL_ALIGNMENT_CENTER, s.x, outline)
		return 1
	var words := text.split(" ")
	var best := 1
	for i in range(1, words.size()):   # break at the space nearest the middle
		if absf(" ".join(words.slice(0, i)).length() - text.length() / 2.0) < absf(" ".join(words.slice(0, best)).length() - text.length() / 2.0):
			best = i
	var a := " ".join(words.slice(0, best)).strip_edges()
	var b := " ".join(words.slice(best)).strip_edges()
	var fs2 := int(fs * 0.7)
	for ln in [a, b]:   # still too wide on one line: shrink that line to fit
		fs2 = mini(fs2, int(fs2 * minf(1.0, colw / maxf(1.0, font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x))))
	_text(font, Vector2(0, y), a, fs2, col, HORIZONTAL_ALIGNMENT_CENTER, s.x, outline)
	_text(font, Vector2(0, y + fs2 * 1.0), b, fs2, col, HORIZONTAL_ALIGNMENT_CENTER, s.x, outline)
	return 2


## Dialogue subtitle: speaker in gold + wrapped line, lower centre.
## at = where it was said: hidden once the player is 12 m away (drove off).
func subtitle(who: String, text: String, secs: float, at := Vector3.INF) -> void:
	_sub_who = who
	_sub = text
	_sub_t = secs
	_sub_at = at


func add_floater(text: String, color := Color(0.4, 1.0, 0.45)) -> void:
	_floaters.append({"text": text, "t": 0.0, "color": color})


# ================================================================ layout

## Layout (computed, so nothing overlaps on any screen shape):
##   main action bottom-right + up to 5 quick actions on two arcs around it;
##   situation actions (GAADI, BAAT, KHAREEDO, TURF WAR, Zara…) as pills in a bar along the bottom;
##   menu column (pause / KAHANIYAN / GAADIYAN) left of the minimap.
const ARC := [[190.0, 168.0], [190.0, 214.0], [190.0, 262.0], [330.0, 196.0], [330.0, 236.0]]


func _buttons() -> Dictionary:
	var s := _vs()
	var b := {}
	b["pause"] = {"pos": Vector2(s.x - 300, 46), "r": 28.0, "icon": IC_PAUSE, "label": "", "side": true}
	if paused:
		return b
	if big_map:   # zoom
		b.clear()
		b["bm_in"] = {"pos": s - Vector2(48, 122), "r": 30.0, "icon": "", "label": "", "txt": "+"}
		b["bm_out"] = {"pos": s - Vector2(48, 50), "r": 30.0, "icon": "", "label": "", "txt": "−"}
		return b
	var mc := _minimap_c()
	b["mm_in"] = {"pos": mc + Vector2(-100, 84), "r": 20.0, "icon": "", "label": "", "txt": "+"}
	b["mm_out"] = {"pos": mc + Vector2(100, 84), "r": 20.0, "icon": "", "label": "", "txt": "−"}
	# G12: one menu button. MISSIONS / EMPIRE / GARAGE / BAG are apps in the phone (sena.gd apps()).
	if not phone_open:   # the open phone has its own ×
		b["phone"] = {"pos": Vector2(s.x - 300, 46 + 72), "r": 28.0, "icon": IC_PHONE, "label": "PHONE", "side": true, "pulse": story_on == ""}
	if phone_open:
		var pr := _phone_rect()
		b["phone_close"] = {"pos": pr.position + Vector2(pr.size.x - 36, 40), "r": 24.0, "icon": "", "label": "", "txt": "×", "tile": true}
		var page := phone_apps
		if phone_apps.size() > 6:   # 5 apps + MORE on page 1, the rest + BACK on page 2
			page = phone_apps.slice(0, 5) if phone_page == 0 else phone_apps.slice(5, 10)
			page = page + [["phone_more", "\ue5cc" if phone_page == 0 else "\ue5c4", "MORE" if phone_page == 0 else "BACK", "PAGE %d / 2" % (phone_page + 1), true]]
		for i in page.size():
			var a: Array = page[i]
			var tr := Rect2(pr.position + Vector2(24 + (i % 3) * 204, 96 + (i / 3) * 204), Vector2(188, 188))
			b[a[0]] = {"pos": tr.get_center(), "r": 80.0, "rect": tr, "icon": a[1], "label": a[2], "sub": a[3], "ready": a[4], "tile": true}
		return b
	if bag_open:   # street.gd BAG: same tiles as the phone, 4 across
		var br := _phone_rect()
		b["bag_close"] = {"pos": br.position + Vector2(br.size.x - 36, 40), "r": 24.0, "icon": "", "label": "", "txt": "×", "tile": true}
		for i in bag_items.size():
			var a: Array = bag_items[i]
			var tr := Rect2(br.position + Vector2(24 + (i % 4) * 172, 96 + (i / 4) * 204), Vector2(158, 188))
			b[a[0]] = {"pos": tr.get_center(), "r": 70.0, "rect": tr, "icon": a[1], "label": a[2], "sub": a[3], "ready": a[4], "tile": true}
		return b
	# main + quick actions
	var main := Vector2(s.x - 150, s.y - 150)
	var quick := []
	if vhud:
		pass
	elif flying:
		b["nitro"] = {"pos": main, "r": 80.0, "icon": IC_JUMP, "label": "UP  •  %d M" % int(altitude), "hot": true, "on": held.has("nitro")}
		quick = [["drift", IC_DOWN, "DOWN", {"on": held.has("drift")}], ["roar", IC_ROAR, "ROAR", {"cd": roar_cd}], ["exit", IC_EXIT, "EXIT", {}]]
	elif driving:
		b["nitro"] = {"pos": main, "r": 80.0, "icon": IC_BOLT, "label": "NITRO %d%%" % int(nitro * 100), "hot": true, "on": held.has("nitro")}
		quick = [["drift", IC_CAR, "DRIFT", {"on": held.has("drift")}], ["roar", IC_ROAR, "ROAR", {"cd": roar_cd}], ["exit", IC_EXIT, "EXIT", {}]]
	else:
		b["punch"] = {"pos": main, "r": 82.0, "icon": IC_FIST if fire_label == "" else "\ue55c", "label": "PUNCH" if fire_label == "" else fire_label, "hot": fire_label != "", "cd": reload_k}
		quick = [["jump", IC_JUMP, "JUMP", {}], ["roar", IC_ROAR, "ROAR", {"cd": roar_cd, "hot": true}], ["sprint", IC_RUN, "RUN", {"on": sprint_on}], ["paisa", IC_MONEY, "MAKE IT RAIN", {}]]
		if has_gun:   # AIM sits next to FIRE; RELOAD takes the money button's place while the clip is short
			quick.insert(1, ["gun_aim", "\ue3b4", "AIM", {"on": aim_on}])
			if can_reload:
				quick[4] = ["gun_reload", "\ue5d5", "RELOAD", {}]
		if not phone_open and not hide_context:
			b["gun_wheel"] = {"pos": Vector2(s.x - 300, 46 + 144), "r": 30.0, "icon": IC_FIST, "label": "WEAPON", "side": true}
	for i in quick.size():
		var q: Array = quick[i]
		var a: float = deg_to_rad(ARC[i][1])
		var d := {"pos": main + Vector2(cos(a), sin(a)) * ARC[i][0], "r": 56.0 if i < 3 else 48.0, "icon": q[1], "label": q[2]}
		d.merge(q[3], true)
		b[q[0]] = d
	# situation pills (priority order, right → left, wraps upward)
	if hide_context:
		return b
	var pills := []
	if jail_left > 0.0:
		pills.append(["bail", IC_MONEY, "BAIL (AD)", true])
	pills.append_array(police_pills)
	pills.append_array(story_pills)
	# ad offers: small chips under the money pill (under Zara's bar when it shows), never in the thumb zone
	var chip_y := 276.0 if dil >= 0.0 else 222.0
	for ad in [["ad_double", "2× REWARD (AD)", offer_t > 0.0], ["offline_double", "2× EARNINGS (AD)", offline_amt > 0]]:
		if ad[2]:
			var cr := Rect2(18, chip_y, 52.0 + f_bold.get_string_size(ad[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x, 40)
			b[ad[0]] = {"pos": cr.get_center(), "r": 20.0, "rect": cr, "icon": IC_MONEY, "label": ad[1], "pill": true, "chip": true}
			chip_y += 48.0
	if not driving:
		if reveal_on:
			pills.append(["reveal", IC_CAR, "UNCOVER", true])
		for gid in gun_btn:
			pills.append([gid, IC_FLAG, gun_btn[gid], true])
		for sid in store_btn:
			pills.append([sid, IC_WALLET, store_btn[sid], true])
		for tid in turf_btn:
			pills.append([tid, IC_FLAG, turf_btn[tid], true])
		if shop_label != "":
			pills.append(["buy", IC_CAR, shop_label, true])
			pills.append(["testdrive", IC_CAR, "TEST DRIVE (AD)", false])
		elif near_car:
			pills.append(["car", IC_CAR, "CAR", true])
		if near_npc:
			pills.append(["talk", IC_TALK, "TALK", true])
		if paint_on:
			pills.append(["paint", IC_CAR, "PAINT", false])
		for zid in zara_btns:
			pills.append([zid, IC_HEART, zara_btns[zid], zid == "zara_date"])
	var right := s.x - 560.0
	var x := right
	var y := 252.0 if vhud else s.y - 60.0   # vehicle HUD owns the bottom: pills stack under the money pill
	if vhud and chip_y > 222.0:   # below the ad chips
		y = maxf(y, chip_y + 34.0)
	var left_limit := 340.0   # joystick ring ends at x ~320: 2 pills per row, not a 4-high stack (Zara)
	for pl in pills:
		var w := 84.0 + f_bold.get_string_size(pl[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		if vhud:   # one per row, left edge
			x = 18.0 + w
		elif x - w < left_limit:   # wrap to the row above
			x = right
			y -= 86.0
		var rect := Rect2(x - w, y - 34, w, 68)
		if vhud:
			y += 76.0
		b[pl[0]] = {"pos": rect.get_center(), "r": 34.0, "rect": rect, "icon": pl[1], "label": pl[2], "pill": true, "hot": pl[3], "pulse": pl[3]}
		x -= w + 14.0
	return b


func _hit_button(p: Vector2) -> String:
	var b := _buttons()
	for id in b:
		if b[id].has("rect"):
			if (b[id]["rect"] as Rect2).grow(6).has_point(p):
				return id
		elif p.distance_to(b[id]["pos"]) <= b[id]["r"] * 1.15:
			return id
	return ""


# ================================================================ input

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if paused:
				for it in _pause_items():
					if (it[2] as Rect2).grow(6).has_point(t.position):
						button_pressed.emit(it[0])
						return
				return
			var zid := _hit_button(t.position)
			if zid in ["bm_in", "bm_out", "mm_in", "mm_out", "stories"]:
				_flash[zid] = 0.18
				match zid:
					"bm_in": map_zoom = minf(map_zoom * 2.0, 16.0)
					"bm_out": map_zoom = maxf(map_zoom / 2.0, 1.0)
					"mm_in": mini_zoom = minf(mini_zoom * 1.6, 4.1)
					"mm_out": mini_zoom = maxf(mini_zoom / 1.6, 0.4)
					"stories":
						phone_open = false
						big_map = true
						map_zoom = 1.0
				return
			if big_map:
				_big_map_press(t)
				return
			if t.position.distance_to(_minimap_c()) < 120.0:
				big_map = true
				return
			var id := _hit_button(t.position)
			if id != "":
				_flash[id] = 0.18
				if id == "sprint":
					sprint_on = not sprint_on
				if id in HOLD:
					held[id] = t.index
				if id == "phone_more":
					phone_page = 1 - phone_page
					return
				button_pressed.emit(id)
			elif t.position.x < _vs().x * 0.42 and t.position.y > _vs().y * 0.3 and _joy_index == -1 and not vhud:
				_joy_index = t.index
				_joy_center = t.position
				_joy_knob = t.position
			elif _look_index == -1:
				_look_index = t.index
				_look_start = t.position
				_look_t0 = Time.get_ticks_msec()
		else:
			if t.index == _bm_touch:
				_bm_touch = -1
				if big_map and not _bm_drag:
					_big_map_tap(t.position)
			for k in held.keys():
				if held[k] == t.index:
					held.erase(k)
			if t.index == _joy_index:
				_joy_index = -1
				move = Vector2.ZERO
			if t.index == _look_index and t.position.distance_to(_look_start) < 20.0 and Time.get_ticks_msec() - _look_t0 < 350:
				world_tap.emit(t.position)
			if t.index == _look_index:
				_look_index = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _bm_touch:
			if _bm_drag or d.position.distance_to(_bm_from) > 14.0:
				_bm_drag = true
				map_pan -= d.relative / _bm_xf().get_scale().x
			return
		if d.index == _joy_index:
			var off := d.position - _joy_center
			if off.length() > JOY_RADIUS:
				off = off.normalized() * JOY_RADIUS
			_joy_knob = _joy_center + off
			move = off / JOY_RADIUS
		elif d.index == _look_index:
			look_delta += d.relative


func _process(delta: float) -> void:
	_time += delta
	_sub_t = maxf(0.0, _sub_t - delta)
	if _sub_at != Vector3.INF and Vector2(map_player.x - _sub_at.x, map_player.z - _sub_at.z).length() > 12.0:
		_sub_t = 0.0
	_banner_t += delta
	_money_shown = lerpf(_money_shown, float(money), minf(1.0, delta * 6.0))
	hearts_t = maxf(0.0, hearts_t - delta)
	_ban_t = maxf(0.0, _ban_t - delta)
	if absf(_money_shown - money) < 1.0:
		_money_shown = money
	for k in _flash.keys():
		_flash[k] -= delta
		if _flash[k] <= 0:
			_flash.erase(k)
	for f in _floaters:
		f["t"] += delta
	_floaters = _floaters.filter(func(f): return f["t"] < 1.4)
	if _notice_t > 0:
		_notice_t -= delta
	_centre_tick(delta)
	queue_redraw()


# ================================================================ draw helpers

func _sb(bg: Color, border: Color, bw: int, radius: int) -> StyleBoxFlat:
	var key := "%s%s%d%d" % [bg.to_html(), border.to_html(), bw, radius]
	if _sb_cache.has(key):
		return _sb_cache[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	UIKit.shape(sb, radius)
	sb.anti_aliasing = true
	_sb_cache[key] = sb
	return sb


func _panel(r: Rect2, radius := 16, border := GOLD_DARK, bg := PANEL, bw := 2) -> void:
	_sb(bg, border, bw, radius).draw(get_canvas_item(), r)


func _text(font: Font, pos: Vector2, text: String, fs: int, col: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 0) -> void:
	if outline > 0:
		draw_string_outline(font, pos, text, align, width, fs, outline, Color(0, 0, 0, 0.85 * col.a))
	draw_string(font, pos, text, align, width, fs, col)


func _icon(code: String, center: Vector2, fs: int, col: Color) -> void:
	var w := f_icon.get_string_size(code, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := center + Vector2(-w / 2.0, (f_icon.get_ascent(fs) - f_icon.get_descent(fs)) / 2.0)
	draw_string(f_icon, base, code, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _bar(r: Rect2, frac: float, col: Color) -> void:
	_panel(r, 6, Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.55), 1)
	if frac > 0.001:
		var fr := Rect2(r.position + Vector2(2, 2), Vector2((r.size.x - 4) * clampf(frac, 0, 1), r.size.y - 4))
		_sb(col, col, 0, 4).draw(get_canvas_item(), fr)
		var hl := Rect2(fr.position, Vector2(fr.size.x, fr.size.y * 0.4))
		_sb(Color(1, 1, 1, 0.25), Color(1, 1, 1, 0), 0, 4).draw(get_canvas_item(), hl)


func _pie(center: Vector2, r: float, frac: float, col: Color) -> void:
	if frac <= 0.0:
		return
	var pts := PackedVector2Array([center])
	var steps := int(36 * frac) + 2
	for i in steps + 1:
		var a := -PI / 2 + TAU * frac * float(i) / steps
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, col)


func _fmt_inr(n: int) -> String:
	var s := str(absi(n))
	if s.length() > 3:
		var last := s.substr(s.length() - 3)
		var rest := s.substr(0, s.length() - 3)
		var out := ""
		while rest.length() > 2:
			out = "," + rest.substr(rest.length() - 2) + out
			rest = rest.substr(0, rest.length() - 2)
		s = rest + out + "," + last
	return ("-" if n < 0 else "") + s


# ================================================================ draw

func _draw() -> void:
	if cinema:   # mission intro shot: bars + title only
		_draw_story_cards()
		_draw_area_banner()
		_draw_subtitle()
		return
	_draw_profile()
	_draw_minimap()
	_draw_banner()
	_draw_wp_pointer()
	if not paused and not vhud:
		_draw_joystick()
	_draw_cross()
	_draw_buttons()
	if driving and not paused and not vhud:
		_draw_speedo()
	_draw_floaters()
	_draw_notice()
	_draw_subtitle()
	_draw_wanted()
	_draw_dil()
	_draw_area_banner()
	_draw_story_cards()
	if (phone_open or bag_open) and not paused:   # on top of every banner / notice, world dimmed
		draw_rect(Rect2(Vector2.ZERO, _vs()), Color(0, 0, 0, 0.55))
		_draw_phone()
	if big_map:
		_draw_big_map()
		_draw_buttons()   # zoom buttons over the map
	if paused:
		_draw_pause()


func _draw_cross() -> void:
	hit_t = maxf(0.0, hit_t - get_process_delta_time())
	if cross == 0 or paused or big_map or phone_open:
		return
	var s := _vs()
	var c := s / 2.0
	var col := Color(1, 0.25, 0.18) if cross_hot else Color(1, 1, 1, 0.92)
	if cross == 2:   # scope: black outside a round glass, fine hairs
		var r := s.y * 0.46
		var ring := PackedVector2Array()
		for i in 65:
			ring.append(c + Vector2.from_angle(TAU * i / 64.0) * r)
		for i in 64:
			var a := (ring[i] - c).normalized()
			var b := (ring[i + 1] - c).normalized()
			draw_colored_polygon(PackedVector2Array([ring[i], ring[i + 1], c + b * s.x, c + a * s.x]), Color(0, 0, 0, 0.97))
		draw_arc(c, r, 0, TAU, 64, GOLD_DARK, 5.0, true)
		draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(0, 0, 0, 0.7), 1.5)
		draw_line(c - Vector2(0, r), c + Vector2(0, r), Color(0, 0, 0, 0.7), 1.5)
		for i in range(1, 5):
			draw_line(c + Vector2(-8, i * r * 0.12), c + Vector2(8, i * r * 0.12), Color(0, 0, 0, 0.7), 1.5)
		draw_circle(c, 3.0, col)
	else:
		for a in 4:
			var v := Vector2.from_angle(a * PI / 2)
			draw_line(c + v * 9.0, c + v * 23.0, Color(0, 0, 0, 0.6), 6.0)
			draw_line(c + v * 10.0, c + v * 22.0, col, 3.0)
		draw_circle(c, 2.5, col)
	if hit_t > 0.0:
		for a in 4:
			var v := Vector2.from_angle(a * PI / 2 + PI / 4)
			draw_line(c + v * 14.0, c + v * 30.0, Color(1, 0.85, 0.3, hit_t / 0.18), 4.0)


func _draw_profile() -> void:
	var o := Vector2(18, 16)
	_panel(Rect2(o, Vector2(370, 128)), 20)
	# Avatar
	var c := o + Vector2(66, 64)
	UIKit.portrait(self, c, 50, hero_kind)   # painted face of whoever we play
	# Level badge
	draw_circle(c + Vector2(40, 40), 15, RED)
	draw_arc(c + Vector2(40, 40), 15, 0, TAU, 24, GOLD, 2, true)
	_text(f_bold, c + Vector2(25, 48), "1", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 30)
	# Name
	_text(f_bold, o + Vector2(134, 42), hero_name, 34, GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	# Health
	_icon(IC_HEART, o + Vector2(146, 66), 22, RED)
	_bar(Rect2(o + Vector2(162, 56), Vector2(190, 18)), health, Color(0.85, 0.12, 0.12))
	# Stamina
	_icon(IC_BOLT, o + Vector2(146, 94), 22, Color(0.3, 0.85, 1.0))
	_bar(Rect2(o + Vector2(162, 84), Vector2(190, 18)), stamina, Color(0.2, 0.7, 0.95))
	var fan_w := f_ui.get_string_size("%s FANS" % _fmt_inr(fans), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 10.0 if fans >= 0 else 0.0
	_text(f_ui, o + Vector2(162, 120), area_name, 20, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_LEFT, 190.0 - fan_w)
	if fans >= 0:   # SherGram (phone_apps.gd)
		_text(f_ui, o + Vector2(162, 120), "%s FANS" % _fmt_inr(fans), 20, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 190)
	# Money pill
	var m := o + Vector2(0, 138)
	var mt := "₹ " + _fmt_inr(int(_money_shown))
	var mw := f_bold.get_string_size(mt, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	var mp := clampf(mw + 86.0, 300.0, 370.0)
	_panel(Rect2(m, Vector2(mp, 58)), 29, GOLD, PANEL, 2)
	draw_circle(m + Vector2(29, 29), 22, GOLD)
	_icon(IC_WALLET, m + Vector2(29, 29), 26, UIKit.INK)
	var mfs := int(46.0 * minf(1.0, (mp - 86.0) / maxf(mw, 1.0)))
	_text(f_bold, m + Vector2(62, 29.0 + mfs * 0.37), mt, mfs, GOLD_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)


# ================================================================ map (minimap + big map share one drawing)
## "Dusk atlas": ink-teal sea, each region in its own land colour, ivory roads, marigold route, Sheru's portrait = you.
const M_SEA := Color("123c4a")
const M_RIPPLE := Color("2b6675")
const M_LAND := Color("5b6f45")
const M_SAND := Color("d3ad72")
const M_CITY := Color("3e4c6c")
const M_ROAD := Color("f1e0b9")
const M_EDGE := Color("0a1024")
const M_ROUTE := Color("ff9a1f")
const M_CITY_H := 320.0
const POI_ICONS := {"SINGH NIWAS": "\ue88a", "TAAJ TOWER": "\uea40", "DUBEY CARS": "\ue531", "DOCKS": "\uf1cd", "GHANTA GHAR": "\ue8b5",
	"SHERU BEACH": "\ueb3e", "SHER DEEP": "\uebce", "AIRSTRIP": "\ue539", "SHERU GARDEN": "\uea63", "BANDOOK GHAR": "\ue9e0",
	"SHER KAPDA HOUSE": "\uf19e", "SHER BHOJAN": "\ue56c", "JET SKI + BOAT": "\ue532", "POLICE STATION": "\uef56",
	"HYENA GANG": "\ue99a", "JACKAL GANG": "\ue99a", "RHINO GANG": "\ue99a", "SAAP GANG": "\ue99a", "BHALU SENA": "\ue99a", "SHERU KA ADDA": "\ue153",
	"SHERU GARAGE": "\uf011", "SAAP GARAGE": "\uea56", "BHALU GARAGE": "\uea56", "MUNNA MOTOR WORKS": "\uea56", "BHALU MOTORS": "\ue531", "SAANP MOTORS": "\ue531",
	"SHAPUA HAAT": "\uea12", "SHIV MANDIR": "\ueaaf", "PURANA MANDIR": "\ueaaf", "BHALU BABA": "\ueaaf", "GRAM PANCHAYAT": "\ue84f", "SARKARI SCHOOL": "\ue80c",
	"SHAPUA TALAB": "\ue798", "BHALU TAAL": "\ue798", "AKHADA": "\uea2c", "JUMBO KA AKHADA": "\uea2c", "BHALU MELA": "\uea52", "SHAHAD GHAR": "\ueaa6",
	"MACHAAN": "\ue8f4", "LAKDI TAAL": "\uf1f8", "SHER DHABA": "\ue56c", "LAKE VIEW DHABA": "\ue56c", "SHER-E-PUNJAB DHABA": "\ue56c", "SINGH FARMHOUSE": "\ue587",
	"SHAPUA BAZAAR": "\uea12", "BHALU HAAT": "\uea12", "NAAG BANDOOK BHANDAR": "\ue9e0", "BHALU BANDOOK BHANDAR": "\ue9e0", "NAAGIN VASTRALAYA": "\uf19e", "BHALU VASTRALAYA": "\uf19e",
	"SHAPUA BHOJANALAYA": "\ue56c", "BHALU BHOJANALAYA": "\ue56c", "SHAPUA DAWAKHANA": "\ue548", "BHALU DAWAKHANA": "\ue548", "NAAG TALKIES": "\ue02c", "BHALU TALKIES": "\ue02c",
	"SHAPUA MAIDAN": "\uea27", "BHALU MAIDAN": "\uea27", "SAPERA CHOWK": "\ue91d", "SHAPUA NAUTANKI": "\uea66", "VAN DEVI MANDIR": "\ueaaf", "BHALU GAON SCHOOL": "\ue80c",
	"SHAPUA RACE": "\ue153", "BHALU RACE": "\ue153"}
var map_roads: Array = []        # [from, to, width]: every region road (coast.gd records them as it builds)
var map_pan := Vector2.ZERO      # metres dragged away from Sheru
var _bm_touch := -1              # finger on the big map: drag = move, short tap = set the route
var _bm_from := Vector2.ZERO
var _bm_drag := false
var _land_cache: Array = []      # [polygon (world x/z), colour, bounds]
var _bits: Array = []            # little drawings: [world x/z, kind, size]
var f_map: FontVariation


func _round_rect(r: Rect2, k: float) -> PackedVector2Array:
	k = minf(k, minf(r.size.x, r.size.y) / 2.0)
	var out := PackedVector2Array()
	for q in [[Vector2(r.end.x - k, r.end.y - k), 0.0], [Vector2(r.position.x + k, r.end.y - k), PI / 2],
			[Vector2(r.position.x + k, r.position.y + k), PI], [Vector2(r.end.x - k, r.position.y + k), PI * 1.5]]:
		for i in 7:
			out.append(q[0] + Vector2.from_angle(q[1] + i * PI / 12.0) * k)
	return out


func _build_land() -> void:
	f_map = f_bold.duplicate()
	f_map.spacing_glyph = 3
	var add := func(r: Rect2, k: float, col: Color) -> void: _land_cache.append([_round_rect(r, k), col, r])
	var sq := func(c: Vector3, h: float) -> Rect2: return Rect2(c.x - h, c.z - h, h * 2, h * 2)
	if map_land.has_area():
		add.call(map_land, 420.0, M_SAND)
		add.call(map_land.grow(-45.0), 390.0, M_LAND)
	for isl in map_isles:
		add.call(sq.call(isl[0], isl[1]), isl[1] * 0.3, isl[2])
	add.call(sq.call(Vector3.ZERO, 560.0), 130.0, Color("7d8a55"))
	add.call(sq.call(Vector3.ZERO, M_CITY_H), 24.0, M_CITY)
	if map_lake.has_area():
		add.call(map_lake.grow(22.0), 190.0, M_SAND)
		add.call(map_lake, 170.0, M_SEA.lightened(0.08))
	for t in map_tapu:
		var box := Rect2((t[0] as PackedVector2Array)[0], Vector2.ZERO)
		for q in t[0]:
			box = box.expand(q)
		var c := box.get_center()
		_land_cache.append([t[0], M_SAND, box])
		_land_cache.append([Transform2D(0.0, Vector2.ONE * 0.84, 0.0, c * 0.16) * (t[0] as PackedVector2Array), t[1], box])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for isl in map_isles:
		if isl.size() < 4 or isl[3] == "":
			continue
		var h: float = isl[1] * 0.86
		for i in int(clampf(h / 14.0, 20, 90)):
			var p := Vector2(isl[0].x + rng.randf_range(-h, h), isl[0].z + rng.randf_range(-h, h))
			if absf(p.y - isl[0].z) > 120.0 or absf(p.x - isl[0].x) > h * 0.7:   # keep the name readable
				_bits.append([p, isl[3], rng.randf_range(0.8, 1.25)])


## Land, water and roads, clipped to `clip` (screen polygon). xf: world x/z -> screen.
func _draw_land(xf: Transform2D, px: float, clip: PackedVector2Array) -> void:
	if _land_cache.is_empty():
		_build_land()
	var inv := xf.affine_inverse()
	var view := Rect2(inv * clip[0], Vector2.ZERO)
	for p in clip:
		view = view.expand(inv * p)
	draw_colored_polygon(clip, M_SEA)
	if map_land.has_area() and not map_land.grow(-60.0).encloses(view):   # ripples off the coast
		for i in 3:
			var ring := _round_rect(map_land.grow(70.0 + i * 75.0), 460.0 + i * 70.0)
			ring.append(ring[0])
			_map_line(xf * ring, clip, Color(M_RIPPLE, 0.9 - i * 0.27), 2.0)
	for l in _land_cache:
		if not (l[2] as Rect2).intersects(view):
			continue
		for poly in Geometry2D.intersect_polygons(xf * (l[0] as PackedVector2Array), clip):
			if not Geometry2D.triangulate_polygon(poly).is_empty():
				draw_colored_polygon(poly, l[1])
	if px > 0.09:
		for b in _bits:
			if view.has_point(b[0]):
				_map_bit(xf * (b[0] as Vector2), b[1], b[2] * clampf(px * 26.0, 4.0, 11.0), clip)
	if px > 0.3:   # city blocks: a few shades, gardens among them
		for i in road_coords.size() - 1:
			for k in road_coords.size() - 1:
				var b := Rect2(road_coords[i], road_coords[k], road_coords[i + 1] - road_coords[i], road_coords[k + 1] - road_coords[k]).grow(-road_w * 0.5)
				var tone := (i * 7 + k * 13 + i * k) % 9
				if tone < 5 or not b.intersects(view):
					continue
				var quad := PackedVector2Array([b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)])
				for poly in Geometry2D.intersect_polygons(xf * quad, clip):
					if not Geometry2D.triangulate_polygon(poly).is_empty():
						draw_colored_polygon(poly, [Color("4b5b7f"), Color("33405e"), Color("566a86"), Color("4f7360")][tone - 5])
	# roads: all edges first, then all surfaces, so crossings join up
	var segs := []
	for r in map_roads:
		segs.append([Vector2(r[0].x, r[0].z), Vector2(r[1].x, r[1].z), r[2]])
	var q := 395.0   # city ring highway + Sone Ka Tapu circuit
	for sq in [[Vector2.ZERO, q], [Vector2(1100, 0), 150.0]]:
		for s in [-1.0, 1.0]:
			segs.append([sq[0] + Vector2(-sq[1], s * sq[1]), sq[0] + Vector2(sq[1], s * sq[1]), 12.0])
			segs.append([sq[0] + Vector2(s * sq[1], -sq[1]), sq[0] + Vector2(s * sq[1], sq[1]), 12.0])
	var step := 1 if px > 0.3 else 5   # from far away only the main avenues
	for i in range(0, road_coords.size(), step):
		var rc: float = road_coords[i]
		var w := road_w if i % 5 == 0 else road_w * 0.45
		segs.append([Vector2(rc, -M_CITY_H), Vector2(rc, M_CITY_H), w])
		segs.append([Vector2(-M_CITY_H, rc), Vector2(M_CITY_H, rc), w])
	segs.sort_custom(func(a, b): return a[2] < b[2])   # avenues over lanes
	var near := []
	for s in segs:
		if Rect2(s[0], Vector2.ZERO).expand(s[1]).grow(s[2]).intersects(view):
			near.append(s)
	for pass_i in 2:
		for s in near:
			var w := maxf(s[2] * px * 0.8, 1.6)
			_map_line(PackedVector2Array([xf * (s[0] as Vector2), xf * (s[1] as Vector2)]), clip,
				Color(M_EDGE, 0.55) if pass_i == 0 else (M_ROAD if s[2] > 8.0 else Color("a8957f")), w + 2.5 if pass_i == 0 else w)
	# Singh Niwas: the gold plot
	var home := PackedVector2Array([mansion_rect.position, Vector2(mansion_rect.end.x, mansion_rect.position.y), mansion_rect.end, Vector2(mansion_rect.position.x, mansion_rect.end.y)])
	for poly in Geometry2D.intersect_polygons(xf * home, clip):
		if not Geometry2D.triangulate_polygon(poly).is_empty():
			draw_colored_polygon(poly, GOLD)
	if has_wp:
		var pts := PackedVector2Array()
		for w in _route():
			pts.append(xf * Vector2(w.x, w.z))
		_map_line(pts, clip, M_EDGE, 9.0)
		_map_line(pts, clip, M_ROUTE, 5.5)


func _map_line(pts: PackedVector2Array, clip: PackedVector2Array, col: Color, w: float) -> void:
	for seg in Geometry2D.intersect_polyline_with_polygon(pts, clip):
		if seg.size() > 1:
			draw_polyline(seg, col, w, true)


func _map_bit(p: Vector2, kind: String, k: float, clip: PackedVector2Array) -> void:
	if not Geometry2D.is_point_in_polygon(p, clip):
		return
	match kind:
		"pine":
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -k), p + Vector2(k * 0.6, k * 0.6), p + Vector2(-k * 0.6, k * 0.6)]), Color(0.08, 0.2, 0.15, 0.5))
		"crop":
			for i in 3:
				draw_line(p + Vector2(-k, (i - 1) * k * 0.55), p + Vector2(k, (i - 1) * k * 0.55), Color(0.93, 0.85, 0.45, 0.4), 1.5)
		"dune":
			draw_arc(p, k, PI * 1.15, PI * 1.85, 8, Color(0.45, 0.28, 0.12, 0.5), 1.8, true)
		"block":
			draw_rect(Rect2(p - Vector2(k, k * 0.6), Vector2(k * 2, k * 1.2)), Color(0.12, 0.13, 0.2, 0.3))


## Sheru on the map: his portrait in a gold ring, with a wedge showing where he faces.
func _map_me(p: Vector2, ang: float, r: float) -> void:
	var f := Vector2.from_angle(ang)
	var side := f.orthogonal()
	draw_circle(p, r + 6.0, M_EDGE)
	draw_colored_polygon(PackedVector2Array([p + f * (r + 17.0), p + side * (r * 0.8) + f * r * 0.7, p - side * (r * 0.8) + f * r * 0.7]), GOLD_LIGHT)
	UIKit.portrait(self, p, r, hero_kind)


func _map_pin(p: Vector2, icon: String, col: Color, r := 13.0) -> void:
	draw_circle(p, r + 2.5, M_EDGE)
	draw_circle(p, r, col)
	_icon(icon, p, int(r * 1.45), M_EDGE if col.get_luminance() > 0.4 else Color.WHITE)


func _draw_minimap() -> void:
	var r := 112.0
	var c := _minimap_c()
	var px := 0.85 * mini_zoom  # px per metre
	var xf := Transform2D(map_cam_yaw, Vector2.ONE * px, 0.0, Vector2.ZERO)
	xf.origin = c - xf.basis_xform(Vector2(map_player.x, map_player.z))
	draw_circle(c + Vector2(0, 4), r + 9, Color(0, 0, 0, 0.35))
	var clip := PackedVector2Array()
	for i in 40:
		clip.append(c + Vector2.from_angle(i * TAU / 40.0) * r)
	_draw_land(xf, px, clip)
	for w in map_coins:
		var p := xf * Vector2(w.x, w.z)
		if p.distance_to(c) < r - 6:
			draw_circle(p, 5.0, M_EDGE)
			draw_circle(p, 3.5, GOLD)
	for n in map_pois:   # places close by, as on the big map
		var p := xf * Vector2(n["pos"].x, n["pos"].z)
		if p.distance_to(c) < r - 14 and not n.get("region", false):
			_map_pin(p, POI_ICONS.get(n["name"], "\ue55f"), n["color"], 10.0)
	for n in map_npcs:
		var p := xf * Vector2(n["pos"].x, n["pos"].z)
		var off := p.distance_to(c) > r - 8   # far targets stay on the rim to show the way
		if off:
			p = c + (p - c).normalized() * (r - 8)
		draw_circle(p, 7.5 if off else 7.0, M_EDGE)
		draw_circle(p, 5.0, n["color"])
	if has_wp:
		var wp := xf * Vector2(waypoint.x, waypoint.z)
		if wp.distance_to(c) > r - 12:
			wp = c + (wp - c).normalized() * (r - 12)
		_map_pin(wp, IC_FLAG, M_ROUTE, 11.0)
	if not driving:
		var pc := xf * Vector2(map_car.x, map_car.z)
		if pc.distance_to(c) < r - 12:
			_map_pin(pc, IC_CAR, RED, 11.0)
	var fdir := Vector2(-sin(map_facing), -cos(map_facing)).rotated(map_cam_yaw)
	_map_me(c, fdir.angle(), 13.0)
	draw_arc(c, r + 3, 0, TAU, 72, M_EDGE, 9, true)
	draw_arc(c, r + 4, 0, TAU, 72, GOLD, 3, true)
	var npos := c + Vector2(0, -1).rotated(map_cam_yaw) * (r + 2)
	draw_circle(npos, 13, M_EDGE)
	_text(f_bold, npos + Vector2(-10, 8), "N", 22, GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, 20)
	# Clock
	var cp := c + Vector2(-78, r + 22)
	_panel(Rect2(cp, Vector2(156, 38)), 19)
	_icon(IC_SUN, cp + Vector2(22, 19), 22, GOLD)
	_text(f_bold, cp + Vector2(38, 31), clock_text, 30, Color.WHITE)
	if OS.is_debug_build():   # left of the clock: RUN sits right under it
		_text(f_ui, cp + Vector2(-72, 27), "FPS %d" % fps, 18, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_RIGHT, 64)


func _minimap_c() -> Vector2:
	return Vector2(_vs().x - 140, 140)


## Road route (player → nearest road → along the grid → waypoint): only inside the city grid. Out in the
## countryside/villages the grid roads are kilometres away, so the old route pointed the wrong way: go straight.
const CITY_GRID := 420.0   # to the ring highway: the shops there are reached by road too


func _route() -> Array:
	var p := Vector3(map_player.x, 0, map_player.z)
	if maxf(absf(p.x), absf(p.z)) > CITY_GRID or maxf(absf(waypoint.x), absf(waypoint.z)) > CITY_GRID:
		return [p, waypoint]
	var ra := _nearest_road(p.x)
	var rz := _nearest_road(waypoint.z)
	var m := mansion_rect.grow(-2.0)   # the roads stop at Singh Niwas: go round the plot
	if m.has_area() and rz > m.position.y and rz < m.end.y and maxf(ra, waypoint.x) > m.position.x and minf(ra, waypoint.x) < m.end.x:
		rz = _nearest_road(waypoint.z, m.position.y, m.end.y)
	if m.has_area() and ra > m.position.x and ra < m.end.x and maxf(p.z, rz) > m.position.y and minf(p.z, rz) < m.end.y:
		ra = _nearest_road(p.x, m.position.x, m.end.x)
	return [p, Vector3(ra, 0, p.z), Vector3(ra, 0, rz), Vector3(waypoint.x, 0, rz), waypoint]


func _nearest_road(v: float, skip_a := INF, skip_b := -INF) -> float:
	var best := 0.0
	var bd := 1e9
	for rc in road_coords:
		if absf(rc - v) < bd and not (rc > skip_a and rc < skip_b):
			bd = absf(rc - v)
			best = rc
	return best


## Full screen; the missions column takes the left edge when there is something in it.
func _big_map_rect() -> Rect2:
	var x := 268.0 if stories.size() > 0 or story_on != "" else 0.0
	return Rect2(x, 0, _vs().x - x, _vs().y)


## World x/z -> screen. Zoom 1 = the whole continent; closer = around Sheru + the drag (kept on the land).
func _bm_xf() -> Transform2D:
	var r := _big_map_rect()
	var land := map_area if map_area.has_area() else map_land if map_land.has_area() else Rect2(-map_half, -map_half, map_half * 2, map_half * 2)
	var px := minf(r.size.x / (land.size.x + 500.0), r.size.y / (land.size.y + 500.0)) * map_zoom
	var half := r.size / px / 2.0
	var room := (land.size / 2.0 + Vector2(250, 250) - half).max(Vector2.ZERO)
	var mid := land.get_center()
	var me := Vector2(map_player.x, map_player.z)
	var at := (me + map_pan).clamp(mid - room, mid + room)
	if _bm_drag:
		map_pan = at - me   # no dead travel after pushing against the edge
	return Transform2D(0.0, Vector2.ONE * px, 0.0, r.get_center() - at * px)


func _bm_close() -> Vector2:
	return Vector2(_vs().x - 48, 48)


## Finger down: buttons answer at once; on the map itself we wait to see whether it is a tap or a drag.
func _big_map_press(t: InputEventScreenTouch) -> void:
	for i in stories.size() + (1 if story_on != "" else 0):
		if _story_row(i).has_point(t.position):
			big_map = false
			button_pressed.emit("story_%d" % i if i < stories.size() else "story_stop")
			return
	if t.position.distance_to(_bm_close()) < 44.0:
		big_map = false
	elif _big_map_rect().has_point(t.position) and _bm_touch == -1:
		_bm_touch = t.index
		_bm_from = t.position
		_bm_drag = false


## Tap: route to that spot, or to the place whose pin is under the finger. Tapping the flag removes the route.
func _big_map_tap(at: Vector2) -> void:
	var xf := _bm_xf()
	if has_wp and at.distance_to(xf * Vector2(waypoint.x, waypoint.z)) < 26.0:
		has_wp = false
		return
	var w := xf.affine_inverse() * at
	waypoint = Vector3(w.x, 0, w.y)
	var best := 28.0
	for n in map_pois:
		var d := at.distance_to(xf * Vector2(n["pos"].x, n["pos"].z))
		if d < best and not n.get("region", false):
			best = d
			waypoint = Vector3(n["pos"].x, 0, n["pos"].z)
	has_wp = true
	button_pressed.emit("waypoint")


func _draw_big_map() -> void:
	var r := _big_map_rect()
	var xf := _bm_xf()
	var px := xf.get_scale().x
	_draw_land(xf, px, PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(r.position.x, r.end.y)]))
	var me := xf * Vector2(map_player.x, map_player.z)
	var wp := xf * Vector2(waypoint.x, waypoint.z)
	var taken: Array[Rect2] = [Rect2(_bm_close() - Vector2(44, 44), Vector2(88, 88)), Rect2(me - Vector2(26, 26), Vector2(52, 52)),
		Rect2(r.end - Vector2(96, 170), Vector2(96, 170)), Rect2(r.position.x + r.size.x / 2.0 - 250, r.end.y - 56, 500, 56)]
	var free := func(b: Rect2) -> bool: return r.grow(-6).encloses(b) and not taken.any(func(q): return q.intersects(b))
	# region names lie on the land, big and quiet
	for n in map_pois:
		if not n.get("region", false):
			continue
		var fs := int(clampf(float(n["region"]) * px * 0.36, 19.0, 60.0))
		var w := f_map.get_string_size(n["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := xf * Vector2(n["pos"].x, n["pos"].z) + Vector2(-w / 2.0, fs * 0.3)
		var b := Rect2(p.x, p.y - fs * 0.75, w, fs * 0.85)
		if free.call(b):
			taken.append(b)
			_text(f_map, p, n["name"], fs, Color(1.0, 0.96, 0.84, 0.92), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	# pins; when two would touch, the first in the list wins until you zoom in
	var pins := []
	for n in map_pois:
		var p := xf * Vector2(n["pos"].x, n["pos"].z)
		var b := Rect2(p - Vector2(15, 15), Vector2(30, 30))
		if not n.get("region", false) and free.call(b):
			taken.append(b)
			pins.append([n, p])
	for pn in pins:
		var n: Dictionary = pn[0]
		var p: Vector2 = pn[1]
		_map_pin(p, POI_ICONS.get(n["name"], "\uea34"), n["color"])
		var w := f_bold.get_string_size(n["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		for o in [Vector2(20, 7), Vector2(-w - 20, 7), Vector2(-w / 2.0, 34), Vector2(-w / 2.0, -19)]:
			var b := Rect2(p + o - Vector2(2, 17), Vector2(w + 4, 21))
			if free.call(b):
				taken.append(b)
				_text(f_bold, p + o, n["name"], 22, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
				break
	if has_wp and r.has_point(wp):
		_map_pin(wp, IC_FLAG, M_ROUTE, 17.0)
	if r.grow(-10).has_point(me):
		_map_me(me, Vector2(-sin(map_facing), -cos(map_facing)).angle(), 19.0)
	# one line of help, or how far the route is
	var tip := "Tap a place to set your route"
	if has_wp:
		var m := 0.0
		var rt := _route()
		for i in rt.size() - 1:
			m += (rt[i] as Vector3).distance_to(rt[i + 1])
		tip = "Route %s. Tap the flag to remove it" % (("%.1f km" % (m / 1000.0)) if m >= 1000.0 else "%d m" % int(m))
	var tw := f_ui.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 44.0
	var tb := Rect2(r.position.x + (r.size.x - tw) / 2.0, r.end.y - 52, tw, 40)
	_panel(tb, 20, M_EDGE, Color(M_EDGE, 0.88), 0)
	_text(f_ui, tb.position + Vector2(22, 29), tip, 26, M_ROAD)
	if r.position.x > 0.0:   # missions column
		draw_rect(Rect2(0, 0, r.position.x, r.size.y), M_EDGE)
		draw_rect(Rect2(r.position.x - 3, 0, 3, r.size.y), GOLD)
		_text(f_bold, Vector2(22, 62), "Missions", 44, GOLD_LIGHT)
		for i in stories.size() + (1 if story_on != "" else 0):
			var row := _story_row(i)
			var stop := i >= stories.size()
			var playing: bool = not stop and stories[i] == story_on
			_panel(row, 10, GOLD, UIKit.RED_DARK if stop else (UIKit.TEAL if playing else Color("1c2947")), 2 if playing else 0)
			var t := "Stop this mission" if stop else str(stories[i])
			var ic := "\ue047" if stop else "\ue037"   # stop / play
			for st in [["DONE", "\ue5ca"], ["LOCKED", "\ue897"], ["NOW", "\ue037"]]:
				if t.begins_with(st[0] + " "):
					t = t.substr(st[0].length()).strip_edges()
					ic = st[1]
			var dim := ic == "\ue897"
			_icon(ic, row.position + Vector2(22, row.size.y / 2.0), 22, Color(1, 1, 1, 0.45) if dim else GOLD_LIGHT)
			var fs := 25
			while fs > 17 and f_bold.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > row.size.x - 52:
				fs -= 1
			_text(f_bold, row.position + Vector2(42, row.size.y / 2.0 + fs * 0.35), t, fs, Color(1, 1, 1, 0.6) if dim else Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 46)
	var close := _bm_close()
	draw_circle(close, 30, M_EDGE)
	draw_arc(close, 30, 0, TAU, 40, GOLD, 2.5, true)
	_icon("\ue5cd", close, 34, Color.WHITE)


func _story_row(i: int) -> Rect2:
	var n := stories.size() + (1 if story_on != "" else 0)
	var h := minf(60.0, (_vs().y - 96.0) / maxf(n, 1))
	return Rect2(14, 84 + i * h, 238, h - 8.0)


func _draw_dil() -> void:
	var pink := Color(1, 0.45, 0.7)
	if dil >= 0.0:
		var o := Vector2(18, 222)
		_panel(Rect2(o, Vector2(370, 46)), 23, pink, PANEL, 2)
		_icon(IC_HEART, o + Vector2(26, 23), 28, pink)
		_bar(Rect2(o + Vector2(48, 13), Vector2(130, 20)), dil / 100.0, pink)
		_text(f_bold, o + Vector2(186, 34), "ZARA: " + dil_label, 22, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 180, 3)
	if hearts_t > 0.0:
		var s := _vs()
		for i in 14:
			var k := 1.0 - hearts_t / 1.6
			var x := s.x * (0.3 + 0.4 * fposmod(i * 0.618, 1.0))
			var y := s.y * 0.75 - k * s.y * (0.4 + 0.2 * fposmod(i * 0.37, 1.0))
			_icon(IC_HEART, Vector2(x + sin(_time * 4 + i) * 12, y), 30 + (i % 3) * 10, Color(pink, clampf(hearts_t, 0.0, 1.0)))


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + i * PI / 5
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)


func _draw_wanted() -> void:
	var s := _vs()
	if wanted > 0.0:
		for i in 5:
			var c := Vector2(s.x / 2.0 - 100 + i * 50, 140)
			_star(c + Vector2(0, 3), 22, Color(0, 0, 0, 0.5))
			var lit := wanted > i
			var flash := lit and fmod(_time, 0.6) < 0.3
			_star(c, 20, ((Color(1, 1, 1, 0.25) if flash else Color.WHITE) if evading else (RED if flash else GOLD)) if lit else Color(1, 1, 1, 0.25))
		if evading:
			_panel(Rect2(s.x / 2 - 190, 166, 380, 26), 13, Color(1, 1, 1, 0.5), Color(0, 0, 0, 0.7), 1)
			_text(f_bold, Vector2(0, 187), "THEY LOST YOU  •  STAY HIDDEN", 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x, 3)
		elif hunter != "" and bust <= 0.0:
			var ht := hunter + " IS HUNTING YOU"
			var hw := f_bold.get_string_size(ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 36
			_panel(Rect2(s.x / 2 - hw / 2, 166, hw, 26), 13, Color(RED, 0.8), Color(0, 0, 0, 0.7), 1)
			_text(f_bold, Vector2(0, 187), ht, 24, RED if fmod(_time, 0.8) < 0.4 else GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, s.x, 3)
	if bust > 0.0:
		var r := Rect2(s.x / 2.0 - 160, 198, 320, 22)
		_panel(Rect2(s.x / 2 - 190, r.position.y - 34, 380, 32), 14, Color(RED, 0.8), Color(0, 0, 0, 0.7), 1)
		_text(f_bold, Vector2(0, r.position.y - 8), "POLICE ARE GRABBING YOU!", 28, RED, HORIZONTAL_ALIGNMENT_CENTER, s.x, 3)
		_bar(r, bust, RED)
	if jail_left > 0.0:
		_text(f_bold, Vector2(0, s.y * 0.5), "LOCKUP  %d:%02d" % [int(ceil(jail_left)) / 60, int(ceil(jail_left)) % 60], 72, GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, s.x, 8)


## Destination pointer under the mission banner: gold arrow turning with the camera + distance.
func _draw_wp_pointer() -> void:
	if not has_wp or big_map or paused:
		return
	var d := Vector2(waypoint.x - map_player.x, waypoint.z - map_player.z)
	var ang := d.rotated(map_cam_yaw).angle() + PI / 2.0   # same frame as the minimap: up = camera forward
	var c := Vector2(_vs().x / 2.0, 168.0)
	draw_circle(c + Vector2(0, 3), 34, Color(0, 0, 0, 0.35))
	draw_circle(c, 32, PANEL)
	draw_arc(c, 32, 0, TAU, 40, GOLD, 3, true)
	var tri := PackedVector2Array()   # proper arrow: wide head + shaft (a lone triangle read both ways)
	for q in [Vector2(0, -26), Vector2(15, -4), Vector2(-15, -4)]:
		tri.append(c + q.rotated(ang))
	draw_colored_polygon(tri, GOLD)
	draw_line(c + Vector2(0, -6).rotated(ang), c + Vector2(0, 20).rotated(ang), GOLD, 9.0, true)
	var m := d.length()
	_text(f_bold, c + Vector2(-80, 64), ("%.1f km" % (m / 1000.0)) if m >= 1000.0 else ("%d m" % int(m)), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 160, 4)


func _draw_banner() -> void:
	if mission_obj == "":
		return
	var expanded := _banner_t < 6.0
	var w := 490.0 if expanded else 440.0
	var h := 96.0 if expanded else 50.0
	var slide := clampf(_banner_t / 0.35, 0.0, 1.0)
	var y := lerpf(-h - 10, 18.0, 1.0 - pow(1.0 - slide, 3))
	var x := _vs().x / 2.0 - w / 2.0
	_panel(Rect2(x, y, w, h), 14, GOLD, PANEL, 2)
	draw_rect(Rect2(x + 2, y + 10, 6, h - 20), GOLD)
	if expanded:
		var title := area_name if mission_tag == "FREE ROAM" and area_name != "" else mission_title   # same region as the profile card
		_text(f_bold, Vector2(x + 24, y + 36), "%s  •  %s" % [mission_tag, title], 30, GOLD)
		_text(f_ui, Vector2(x + 24, y + 78), mission_obj, 30, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, w - 40)
	else:
		_icon(IC_FLAG, Vector2(x + 30, y + h / 2), 26, GOLD)
		_text(f_ui, Vector2(x + 52, y + 36), mission_obj, 28, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, w - 64)


func _draw_joystick() -> void:
	var active := _joy_index != -1
	var center := _joy_center if active else Vector2(200, _vs().y - 190)
	var knob := _joy_knob if active else center
	var a := 1.0 if active else 0.65
	draw_circle(center, JOY_RADIUS + 6, Color(0, 0, 0, 0.25 * a))
	draw_circle(center, JOY_RADIUS, Color(UIKit.NIGHT, 0.5 * a))
	draw_arc(center, JOY_RADIUS, 0, TAU, 64, Color(UIKit.CYAN, 0.7 * a), 3, true)
	draw_arc(center, JOY_RADIUS * 0.55, 0, TAU, 48, Color(1, 1, 1, 0.12 * a), 2, true)
	for i in 4:
		var dir := Vector2.UP.rotated(i * PI / 2)
		var tip := center + dir * (JOY_RADIUS - 14)
		var side := dir.orthogonal() * 9
		draw_colored_polygon(PackedVector2Array([tip, tip - dir * 12 + side, tip - dir * 12 - side]), Color(GOLD, 0.7 * a))
	draw_circle(knob + Vector2(0, 5), 50, Color(0, 0, 0, 0.35))
	draw_circle(knob, 50, UIKit.TEAL)
	draw_circle(knob, 45, UIKit.CYAN)
	draw_circle(knob + Vector2(-12, -14), 18, Color(1, 1, 1, 0.3))


var _appear := {}   # button id -> time it appeared (pop-in animation)


func _draw_buttons() -> void:
	var b := _buttons()
	for k in _appear.keys():
		if not b.has(k):
			_appear.erase(k)
	for id in b:
		var d: Dictionary = b[id]
		if d.get("tile", false):   # SHER PHONE: drawn by _draw_phone
			continue
		if not _appear.has(id):
			_appear[id] = _time
		var k: float = clampf((_time - _appear[id]) / 0.22, 0.0, 1.0)
		var pop := 1.0 + 0.18 * sin(k * PI) * (1.0 - k) * 3.0 if k < 1.0 else 1.0   # ease-out-back feel
		pop *= k * 0.4 + 0.6 if k < 1.0 else 1.0
		if d.get("pill", false):
			_draw_pill(id, d, maxf(pop, 1.0))
			continue
		var p: Vector2 = d["pos"]
		var r: float = d["r"] * pop
		if _flash.has(id):
			r *= 0.88
		if d.get("pulse", false):
			r *= 1.0 + sin(_time * 6.0) * 0.05
		var on: bool = d.get("on", false)
		var hot: bool = d.get("hot", false)
		draw_circle(p + Vector2(0, 5), r, Color(0, 0, 0, 0.35))
		if on or _flash.has(id):
			draw_circle(p, r, GOLD)
		elif hot:
			draw_circle(p, r, Color(UIKit.RED_DARK, 0.94))
			draw_circle(p + Vector2(0, -r * 0.2), r * 0.76, Color(UIKit.PINK, 0.7))
		else:
			draw_circle(p, r, PANEL)
			draw_circle(p + Vector2(0, -r * 0.2), r * 0.75, Color(1, 1, 1, 0.06))
		draw_arc(p, r, 0, TAU, 48, Color(1.0, 0.45, 0.66) if hot else Color(UIKit.CYAN, 0.8), 3.0, true)
		var icol := UIKit.INK if (on or _flash.has(id)) else (GOLD_LIGHT if not hot else Color.WHITE)
		if d.get("txt", "") != "":
			_text(f_bold, p + Vector2(-r, r * 0.55), d["txt"], int(r * 1.6), icol, HORIZONTAL_ALIGNMENT_CENTER, r * 2)
		else:
			var art: Texture2D = UIKit.tex("res://assets/ui/weapons/%s.png" % weapon_id) if id == "gun_wheel" and weapon_id != "" else null
			if art:
				draw_texture_rect(art, Rect2(p - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), false)
			else:
				_icon(d["icon"], p, int(r * 0.95), icol)
		var cd: float = d.get("cd", 0.0)
		if cd > 0.0:
			_pie(p, r - 2, cd, Color(0, 0, 0, 0.6))
		if d["label"] != "":
			if d.get("side", false):   # menu column: label to the left
				_text(f_bold, p + Vector2(-r - 210, 9), d["label"], 22, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 200, 4)
			else:
				var lw: float = maxf(r * 2 + 40, d["label"].length() * 12.5)
				_text(f_bold, p + Vector2(-lw / 2.0, r + 24), d["label"], 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, lw, 4)


## Situation action pill: icon disc + label, gold (important) or dark.
func _draw_pill(id: String, d: Dictionary, pop: float) -> void:
	var rect: Rect2 = d["rect"]
	var c := rect.get_center()
	var rr := Rect2(c - rect.size * pop / 2.0, rect.size * pop)
	if _flash.has(id):
		rr = rr.grow(-4)
	if d.get("pulse", false):
		rr = rr.grow(sin(_time * 6.0) * 2.0)
	if d.get("chip", false):   # small ad offer
		_panel(rr, 20, GOLD_DARK, PANEL, 2)
		_icon(d["icon"], rr.position + Vector2(22, rr.size.y / 2), 22, GOLD_LIGHT)
		_text(f_bold, rr.position + Vector2(40, rr.size.y / 2 + 8), d["label"], 22, GOLD_LIGHT)
		return
	var hot: bool = d.get("hot", false)
	_panel(Rect2(rr.position + Vector2(0, 5), rr.size), 34, Color(0, 0, 0, 0), Color(0, 0, 0, 0.35), 0)
	_panel(rr, 34, GOLD, GOLD if hot else PANEL, 3)
	var ic := rr.position + Vector2(34, rr.size.y / 2)
	draw_circle(ic, 24, UIKit.INK if hot else Color(1, 1, 1, 0.08))
	_icon(d["icon"], ic, 26, GOLD if hot else GOLD_LIGHT)
	_text(f_bold, rr.position + Vector2(62, rr.size.y / 2 + 11), d["label"], 30, UIKit.INK if hot else Color.WHITE)


var drift_live := 0.0   # metres in the current drift (freeroam), 0 = not drifting
var drift_mult := 1


## Speedometer: 270° gauge 0-300 km/h with ticks + needle, gear, nitro ring, drift combo above it.
func _draw_speedo() -> void:
	var c := Vector2(_vs().x / 2.0, _vs().y - 108)
	var r := 74.0
	var a0 := deg_to_rad(135.0)
	var sweep := deg_to_rad(270.0)
	var frac := clampf(speed_kmh / 300.0, 0.0, 1.0)
	draw_circle(c + Vector2(0, 4), r + 16, Color(0, 0, 0, 0.35))
	draw_circle(c, r + 14, Color(UIKit.NIGHT, 0.88))
	draw_arc(c, r + 14, 0, TAU, 64, GOLD_DARK, 3, true)
	draw_arc(c, r, a0, a0 + sweep, 64, Color(1, 1, 1, 0.12), 10, true)
	if frac > 0.0:
		draw_arc(c, r, a0, a0 + sweep * frac, 64, GOLD if frac < 0.7 else RED, 10, true)
	for i in 16:   # ticks every 20 km/h
		var a := a0 + sweep * i / 15.0
		var big := i % 3 == 0
		draw_line(c + Vector2(cos(a), sin(a)) * (r - (16 if big else 10)), c + Vector2(cos(a), sin(a)) * (r - 4), Color(1, 1, 1, 0.75 if big else 0.4), 3 if big else 2, true)
	var na := a0 + sweep * frac   # needle
	draw_line(c, c + Vector2(cos(na), sin(na)) * (r - 8), RED, 4, true)
	draw_circle(c, 9, GOLD)
	draw_arc(c, r - 26, a0, a0 + sweep * nitro, 48, Color(0.3, 0.85, 1.0, 0.9), 5, true)   # nitro ring
	_text(f_bold, c + Vector2(-70, 46), "%d" % int(speed_kmh), 46, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 140, 4)
	_text(f_ui, c + Vector2(-70, 70), "KM/H", 18, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 140)
	if car_hp < 0.999:   # damage: green → red bar under the dial
		_bar(Rect2(c + Vector2(-70, 84), Vector2(140, 12)), car_hp, Color(0.3, 0.9, 0.35).lerp(RED, 1.0 - car_hp) if car_hp > 0.25 else RED)
	var gear := clampi(int(speed_kmh / 50.0) + 1, 1, 6) if speed_kmh > 2.0 else 0
	_panel(Rect2(c + Vector2(r + 18, -30), Vector2(54, 60)), 12, GOLD, PANEL, 2)
	_text(f_bold, c + Vector2(r + 18, 16), "N" if gear == 0 else str(gear), 44, GOLD_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, 54)
	if drift_live > 1.0:   # drift combo
		var k := 1.0 + 0.08 * sin(_time * 12.0)
		_text(f_bold, c + Vector2(-200, -r - 46), "DRIFT  ×%d" % drift_mult, int(46 * k), GOLD_LIGHT if drift_mult < 3 else Color(1, 0.45, 0.2), HORIZONTAL_ALIGNMENT_CENTER, 400, 6)
		_text(f_ui, c + Vector2(-200, -r - 16), "%d m" % int(drift_live), 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 400, 4)


func _phone_rect() -> Rect2:
	var s := _vs()
	if bag_open:   # BAG: one row of 4 item tiles (rows grow with the item count)
		var h := 112.0 + ceilf(bag_items.size() / 4.0) * 204.0
		return Rect2(Vector2(s.x * 0.5 - 360, s.y * 0.5 - h / 2.0), Vector2(720, h))
	return Rect2(Vector2(s.x * 0.5 - 322, s.y * 0.5 - 260), Vector2(644, 520))   # 3 x 2 apps


func _draw_phone() -> void:
	var b := _buttons()
	var pr := _phone_rect()
	_panel(Rect2(pr.position + Vector2(-8, 4), pr.size + Vector2(16, 16)), 50, Color(0, 0, 0, 0), Color(0, 0, 0, 0.45), 0)
	_panel(pr.grow(9), 48, Color(0.92, 0.95, 1.0), Color(0.42, 0.48, 0.58), 3)   # steel frame
	_panel(pr, 40, UIKit.NIGHT, UIKit.NIGHT, 0)
	draw_colored_polygon(_round_poly(pr, 40.0), Color(0.42, 0.42, 0.5), _round_uv(pr, 40.0), UIKit.tex("res://assets/ui/monsoon/bg.jpg"))   # wallpaper
	_text(f_bold, pr.position + Vector2(30, 58), "BAG" if bag_open else "SHER PHONE", 38, GOLD_LIGHT)
	_text(f_bold, pr.position + Vector2(0, 56), clock_text, 30, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, pr.size.x - 80)
	var n := 0
	for id in b:
		var d: Dictionary = b[id]
		if not d.get("tile", false):
			continue
		if id.ends_with("_close"):
			draw_circle(d["pos"], d["r"], RED)
			_text(f_bold, d["pos"] + Vector2(-24, 13), "×", 38, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 48)
			continue
		var r: Rect2 = d["rect"]
		if _flash.has(id):
			r = r.grow(-5)
		var ready: bool = d["ready"]
		_panel(r, 40, Color(1, 1, 1, 0.12), Color(UIKit.NIGHT, 0.55), 1)
		UIKit.app_icon(self, r.position + Vector2(r.size.x / 2, 66), 44, d["icon"], APP_COL[(n + (5 if phone_page == 1 else 0)) % APP_COL.size()], ready)
		n += 1
		_text(f_bold, r.position + Vector2(0, 144), d["label"], 30, Color.WHITE if ready else Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		_text(f_ui, r.position + Vector2(0, 170), d["sub"], 21, Color(0.78, 0.84, 0.92) if ready else Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


const APP_COL := [Color(0.93, 0.16, 0.45), Color(0.96, 0.55, 0.13), Color(0.1, 0.66, 0.54), Color(0.46, 0.34, 0.9), Color(0.16, 0.5, 0.92), Color(0.88, 0.29, 0.22), Color(0.06, 0.6, 0.68)]


func _round_poly(r: Rect2, rad: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q in 4:
		var c: Vector2 = [Vector2(r.end.x - rad, r.position.y + rad), r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad), r.position + Vector2(rad, rad)][q]
		for i in 9:
			p.append(c + Vector2.from_angle(-PI / 2 + q * PI / 2 + i * PI / 16) * rad)
	return p


func _round_uv(r: Rect2, rad: float) -> PackedVector2Array:
	var uv := PackedVector2Array()
	for v in _round_poly(r, rad):
		uv.append(Vector2(0.02 + (v.x - r.position.x) / r.size.x * 0.68, 0.04 + (v.y - r.position.y) / r.size.y * 0.9))
	return uv


func _draw_floaters() -> void:
	for f in _floaters:
		var t: float = f["t"]
		var a := clampf(1.4 - t, 0.0, 1.0)
		var pos := Vector2(400, get_viewport_rect().size.y * 0.17 + 100 - t * 20)   # under the SHER FM chip (radio.gd anchor 0.17, 44 px), right of the money pill
		var col: Color = f["color"]
		_text(f_bold, pos, f["text"], 38, Color(col, a), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)


func _draw_notice() -> void:
	if _notice_t <= 0.0 or _notice == "":
		return
	var a := clampf(_notice_t * 2.0, 0.0, 1.0)
	var age := _time - _notice_born
	var punch := 1.0 + 0.35 * maxf(0.0, 1.0 - age * 6.0)   # pops in big, settles
	var y := _vs().y * 0.38   # same slot as banner(); stars + hunter line sit above, bust bar ends at 220
	_fit_centre(f_bold, _notice, int(54 * punch), Color(GOLD_LIGHT, a), y, 8)


## G6: incoming-call card, intro cinema bars, MISSION PASSED payout card.
func _draw_story_cards() -> void:
	var s := _vs()
	if cinema:
		draw_rect(Rect2(0, 0, s.x, s.y * 0.1), Color.BLACK)
		draw_rect(Rect2(0, s.y * 0.9, s.x, s.y * 0.1), Color.BLACK)
	if not caller.is_empty() and _time < caller["until"]:
		var r := Rect2(24, 300, 380, 96)
		_panel(r, 20, GOLD, PANEL, 2)
		UIKit.portrait(self, r.position + Vector2(50, 48), 36, caller["kind"])
		var ring := fmod(_time, 0.8) < 0.4
		_text(f_bold, r.position + Vector2(100, 38), "INCOMING CALL", 22, Color(0.4, 1.0, 0.5) if ring else Color(1, 1, 1, 0.7))
		_text(f_bold, r.position + Vector2(100, 76), caller["name"], 32, GOLD_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
		_icon(IC_PHONE, r.position + Vector2(r.size.x - 34, 48), 34, Color(0.4, 1.0, 0.5))
	if not payout.is_empty() and _time < payout["until"]:
		var a := clampf((payout["until"] - _time) * 2.0, 0.0, 1.0)
		var r2 := Rect2(s.x / 2 - 280, s.y * 0.42, 560, 196 if payout["respect"] > 0 else 160)
		_panel(r2, 24, Color(GOLD, a), Color(UIKit.NIGHT, 0.92 * a), 3)
		_text(f_bold, r2.position + Vector2(0, 58), "MISSION PASSED", 56, Color(GOLD_LIGHT, a), HORIZONTAL_ALIGNMENT_CENTER, r2.size.x, 6)
		_text(f_ui, r2.position + Vector2(0, 92), payout["title"], 26, Color(1, 1, 1, 0.8 * a), HORIZONTAL_ALIGNMENT_CENTER, r2.size.x, 3)
		_text(f_bold, r2.position + Vector2(0, 142), "+₹%s" % _fmt_inr(payout["cash"]), 46, Color(0.5, 1.0, 0.55, a), HORIZONTAL_ALIGNMENT_CENTER, r2.size.x, 5)
		if payout["respect"] > 0:
			_text(f_bold, r2.position + Vector2(0, 180), "+%d RESPECT" % payout["respect"], 30, Color(1.0, 0.6, 0.2, a), HORIZONTAL_ALIGNMENT_CENTER, r2.size.x, 4)


func _draw_subtitle() -> void:
	if _sub_t <= 0.0 or hide_context:   # WASTED / BUSTED screen up
		return
	var a := clampf(_sub_t * 3.0, 0.0, 1.0)
	var s := _vs()
	var w := minf(820.0, s.x - 760.0)
	var r := Rect2(s.x / 2 - w / 2, s.y - 250, w, 118)
	var fs := 26
	if not vhud and not driving:   # on foot: between the joystick and MAKE IT RAIN, above the pills
		var x0 := 340.0
		var x1 := s.x - 556.0
		w = minf(820.0, x1 - x0)
		fs = 26 if w > 560.0 else 22
		var top := s.y - 112.0   # sit just above the highest pill row (Zara can show 5 pills = 3 rows)
		var b := _buttons()
		for id in b:
			if b[id].get("pill", false) and not b[id].get("chip", false):
				top = minf(top, (b[id]["rect"] as Rect2).position.y - 12.0)
		r = Rect2((x0 + x1 - w) / 2.0, maxf(top - 140.0, 300.0), w, 140)
	_sb(Color(0, 0, 0, 0.72 * a), Color(GOLD, 0.8 * a), 2, 14).draw(get_canvas_item(), r)
	_text(f_bold, r.position + Vector2(20, 34), _sub_who, 26, Color(GOLD, a))
	draw_multiline_string(f_ui, r.position + Vector2(20, 66), _sub, HORIZONTAL_ALIGNMENT_LEFT, w - 40, fs, 2 if fs == 26 else 3, Color(1, 1, 1, a))


var sound_on := true
var gfx := "AUTO"


## Pause menu buttons: [id, label, rect]
func _pause_items() -> Array:
	var s := _vs()
	var w := 420.0
	var x := s.x / 2 - w / 2
	var y := s.y / 2 - 150
	var items := [["pause", "RESUME"], ["garage", "MY GARAGE"], ["stories", "MISSIONS"],
		["sound", "SOUND: " + ("ON" if sound_on else "OFF")], ["gfx", "GRAPHICS: " + gfx], ["menu", "MAIN MENU"]]
	var out := []
	for i in items.size():
		out.append([items[i][0], items[i][1], Rect2(x, y + i * 66, w, 56)])
	return out


func _draw_pause() -> void:
	var s := _vs()
	draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.72))
	var items := _pause_items()
	var top: Rect2 = items[0][2]
	var panel := Rect2(top.position.x - 40, top.position.y - 110, top.size.x + 80, items.size() * 66 + 140)
	_panel(panel, 26, GOLD, Color(UIKit.NIGHT, 0.97), 3)
	_text(f_bold, Vector2(panel.position.x, panel.position.y + 62), "SHERU: KHOON KA TAAJ", 44, GOLD, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
	_text(f_ui, Vector2(panel.position.x, panel.position.y + 94), "PAUSED", 24, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
	for it in items:
		var r: Rect2 = it[2]
		var main: bool = it[0] == "pause"
		_panel(r, 16, GOLD if main else GOLD_DARK, GOLD if main else Color(1, 1, 1, 0.05), 2)
		_text(f_bold, Vector2(r.position.x, r.position.y + 40), it[1], 32, UIKit.INK if main else (RED if it[0] == "menu" else Color.WHITE), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
