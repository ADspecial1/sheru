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
	"power": {"name": "TAAQAT", "desc": "+12% damage", "icon": ""},
	"body":  {"name": "BADAN", "desc": "+20 max HP", "icon": ""},
	"speed": {"name": "RAFTAAR", "desc": "+6% speed", "icon": ""},
	"rage":  {"name": "DAHAAD", "desc": "+25% rage gain", "icon": ""},
}
const MAX_UPGRADE := 5

var stage := 0
var coins := 0
var up := {"power": 0, "body": 0, "speed": 0, "rage": 0}
var intro_seen := false
var debug_screen := ""
var debug_auto := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_game()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screen="):
			debug_screen = a.substr(9)
		elif a.begins_with("--stage="):
			stage = int(a.substr(8))
		elif a == "--auto":
			debug_auto = true
		elif a.begins_with("--coins="):
			coins = int(a.substr(8))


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


func save_game() -> void:
	var cf := ConfigFile.new()
	cf.set_value("p", "stage", stage)
	cf.set_value("p", "coins", coins)
	cf.set_value("p", "up", up)
	cf.set_value("p", "intro_seen", intro_seen)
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


func reset() -> void:
	stage = 0
	coins = 0
	for k in up:
		up[k] = 0
	intro_seen = false
	save_game()
