extends Node
## Autoload "Game": save data, player progression, screen switching.

const SAVE_PATH := "user://save.cfg"
const SCREENS := {
	"menu": "res://scripts/menu.gd",
	"cutscene": "res://scripts/cutscene.gd",
	"interlude": "res://scripts/interlude.gd",
	"versus": "res://scripts/versus.gd",
	"fight": "res://scripts/fight.gd",
	"freeroam": "res://scripts/freeroam.gd",
}
const UPGRADES := {
	"power": {"name": "POWER", "desc": "+12% damage", "icon": ""},
	"body":  {"name": "BODY", "desc": "+20 max HP", "icon": ""},
	"speed": {"name": "SPEED", "desc": "+6% speed", "icon": ""},
	"rage":  {"name": "ROAR", "desc": "+25% rage gain", "icon": ""},
}
const MAX_UPGRADE := 5
## Weapon shop (ASLAHA). Bought once, one equipped; held in Sheru's right hand, boosts punches.
const WEAPONS := {
	"mukke":   {"name": "SONE KE MUKKE", "desc": "Gold knuckles: +20% punch dmg", "cost": 500, "dmg": 0.2, "reach": 0.0},
	"chhadi":  {"name": "SHAHI CHHADI", "desc": "Royal cane: +35% dmg, longer reach", "cost": 1200, "dmg": 0.35, "reach": 0.6},
	"hathoda": {"name": "SUNEHRA HATHODA", "desc": "Gold hammer: +60% dmg", "cost": 2500, "dmg": 0.6, "reach": 0.4},
}

var stage := 0
var coins := 0
var up := {"power": 0, "body": 0, "speed": 0, "rage": 0}
var intro_seen := false
var owned: Array = []   # weapon ids bought
var weapon := ""        # equipped weapon id ("" = bare paws)
var garage: Array = []
var cards := 0                    # car cards (₹10 starter pack = 3): each unlocks one showroom car
var starter_pack := false         # starter pack bought (Google Play, non-consumable)
var story_progress := {}
var zara := {}
var paint := {}
var turfs := {}
var unlocked_paints: Array = []
var cash := -1                    # open-world money (life.gd); -1 = not started yet
var business: Array = []          # owned business ids (life.gd)
var last_seen := 0                # unix time: offline business income   # premium paint indices unlocked by rewarded ads
var settings := {"sound": true, "gfx": "AUTO"}   # pause menu: sound on/off, graphics AUTO / LOW / HIGH   # turf.gd: gang index (as string) -> true when Sheru owns that adda   # car kind -> Car.PAINTS index (Dubey Cars paint shop)   # zara.gd: met, dil (0..100), dates, last   # cloud/built-in story pack id -> next mission   # Dubey Cars purchases (car kinds)
var roam_done: Array = []   # free-roam story missions finished (Act 1): wapsi, vikrant, rana, raat, faisla
var debug_screen := ""
var debug_auto := false


var _args: PackedStringArray


## Command-line test args + (debug builds only) one-shot user://debug_args.txt, so tests can run on the phone:
##   adb shell "run-as com.sherugame.khoonkataaj sh -c 'echo --screen=freeroam --auto --demo=street > files/debug_args.txt'"
func args() -> PackedStringArray:
	if _args.is_empty():
		_args = OS.get_cmdline_user_args()
		if OS.is_debug_build() and FileAccess.file_exists("user://debug_args.txt"):
			_args += FileAccess.get_file_as_string("user://debug_args.txt").strip_edges().split(" ", false)
			DirAccess.remove_absolute("user://debug_args.txt")
		if _args.is_empty():
			_args = PackedStringArray(["--none"])
	return _args


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_game()
	for a in args():
		if a.begins_with("--screen="):
			debug_screen = a.substr(9)
		elif a.begins_with("--stage="):
			stage = int(a.substr(8))
		elif a == "--auto":
			debug_auto = true
		elif a.begins_with("--coins="):
			coins = int(a.substr(8))
		elif a.begins_with("--weapon="):   # test: equip without buying
			weapon = a.substr(9)
			if not owned.has(weapon):
				owned.append(weapon)


## Dynamic resolution (phones): keep ~30+ FPS by trading 3D sharpness. HUD is unaffected (2D).
var _fps_low := 0.0
var _fps_high := 0.0

## Sound + graphics from the pause menu.
func apply_settings() -> void:
	AudioServer.set_bus_mute(0, not settings["sound"])
	var vp := get_viewport()
	match settings["gfx"]:
		"LOW":
			vp.scaling_3d_scale = 0.55
		"HIGH":
			vp.scaling_3d_scale = 0.85


func _process(delta: float) -> void:
	if not OS.has_feature("mobile") or settings["gfx"] != "AUTO":
		return
	var fps := Engine.get_frames_per_second()
	var vp := get_viewport()
	_fps_low = _fps_low + delta if fps < 28 else 0.0
	_fps_high = _fps_high + delta if fps > 50 else 0.0
	if _fps_low > 3.0 and vp.scaling_3d_scale > 0.56:
		vp.scaling_3d_scale = maxf(0.55, vp.scaling_3d_scale - 0.1)
		_fps_low = 0.0
		print("[perf] 3D scale -> %.2f (fps %d)" % [vp.scaling_3d_scale, fps])
	elif _fps_high > 5.0 and vp.scaling_3d_scale < 0.79:
		vp.scaling_3d_scale = minf(0.8, vp.scaling_3d_scale + 0.05)
		_fps_high = 0.0


func goto(screen: String) -> void:
	_goto.call_deferred(screen)


func _goto(screen: String) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	var cur := get_tree().current_scene
	if cur:
		cur.queue_free()
	var n := Node3D.new()
	n.name = screen.capitalize()
	n.set_script(load(SCREENS[screen]))
	get_tree().root.add_child(n)
	get_tree().current_scene = n


func level() -> int:
	return 1 + up["power"] + up["body"] + up["speed"] + up["rage"]


func player_stats() -> Dictionary:
	return {
		"hp": 100.0 + 20.0 * up["body"],
		"dmg": 1.0 + 0.12 * up["power"],
		"speed": 3.6 * (1.0 + 0.06 * up["speed"]),
		"rage_gain": 1.0 + 0.25 * up["rage"],
	}


func upgrade_cost(key: String) -> int:
	var n: int = up[key] + 1
	return 150 * n * n


func buy(key: String) -> bool:
	if up[key] >= MAX_UPGRADE:
		return false
	var c := upgrade_cost(key)
	if coins < c:
		return false
	coins -= c
	up[key] += 1
	save_game()
	return true


## Buy (if not owned) or toggle-equip a weapon. Returns false if too poor.
func weapon_action(id: String) -> bool:
	if not owned.has(id):
		var c: int = WEAPONS[id]["cost"]
		if coins < c:
			return false
		coins -= c
		owned.append(id)
		weapon = id
	else:
		weapon = "" if weapon == id else id
	save_game()
	return true


func save_game() -> void:
	var cf := ConfigFile.new()
	cf.set_value("p", "stage", stage)
	cf.set_value("p", "coins", coins)
	cf.set_value("p", "up", up)
	cf.set_value("p", "intro_seen", intro_seen)
	cf.set_value("p", "owned", owned)
	cf.set_value("p", "weapon", weapon)
	cf.set_value("p", "roam_done", roam_done)
	cf.set_value("p", "garage", garage)
	cf.set_value("p", "cards", cards)
	cf.set_value("p", "starter_pack", starter_pack)
	cf.set_value("p", "story_progress", story_progress)
	cf.set_value("p", "zara", zara)
	cf.set_value("p", "paint", paint)
	cf.set_value("p", "turfs", turfs)
	cf.set_value("p", "settings", settings)
	cf.set_value("p", "unlocked_paints", unlocked_paints)
	cf.set_value("p", "cash", cash)
	cf.set_value("p", "business", business)
	cf.set_value("p", "last_seen", last_seen)
	cf.save(SAVE_PATH)


func load_game() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	stage = cf.get_value("p", "stage", 0)
	coins = cf.get_value("p", "coins", 0)
	var u: Dictionary = cf.get_value("p", "up", {})
	for k in up:
		up[k] = u.get(k, 0)
	intro_seen = cf.get_value("p", "intro_seen", false)
	owned = cf.get_value("p", "owned", [])
	weapon = cf.get_value("p", "weapon", "")
	roam_done = cf.get_value("p", "roam_done", [])
	garage = cf.get_value("p", "garage", [])
	cards = cf.get_value("p", "cards", 0)
	starter_pack = cf.get_value("p", "starter_pack", false)
	story_progress = cf.get_value("p", "story_progress", {})
	zara = cf.get_value("p", "zara", {})
	paint = cf.get_value("p", "paint", {})
	turfs = cf.get_value("p", "turfs", {})
	settings.merge(cf.get_value("p", "settings", {}), true)
	unlocked_paints = cf.get_value("p", "unlocked_paints", [])
	cash = cf.get_value("p", "cash", -1)
	business = cf.get_value("p", "business", [])
	last_seen = cf.get_value("p", "last_seen", 0)
	apply_settings.call_deferred()


func reset() -> void:
	stage = 0
	coins = 0
	for k in up:
		up[k] = 0
	intro_seen = false
	owned = []
	weapon = ""
	roam_done = []
	save_game()
