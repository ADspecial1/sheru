extends SceneTree
## F6 save-safety self-check (never touches the owner's save: any arg = test mode → user://save_test.cfg).
## godot --headless --path . -s res://tools/savecheck.gd -- --savecheck   → prints [savecheck] PASS / FAIL, exit code 0 / 1
const T := "user://save_test.cfg"


func _init() -> void:
	_run.call_deferred()


func _fresh() -> Node:
	var g: Node = load("res://scripts/game.gd").new()
	root.add_child(g)   # _ready loads the owner's save read-only; the test overwrites the fields below
	return g


func _run() -> void:
	var ok := true
	var a := _fresh()
	assert(a.args()[0] != "--none", "run with an arg so saves go to save_test.cfg")
	a.cash = 4242
	a.coins = 77
	a.respect = 9
	a.outfit = "kaala"
	a.save_game()
	a.save_game()   # second save: .bak = a good copy of the same data
	var cf := ConfigFile.new()
	ok = ok and cf.load(T) == OK and cf.get_value("p", "version", 0) == 1 and not FileAccess.file_exists(T + ".tmp")
	for broken in ["corrupt", "missing"]:
		if broken == "corrupt":
			var f := FileAccess.open(T, FileAccess.WRITE)
			f.store_string("[p]\ncash=4242\n}}} half-written garbage")
			f.close()
		else:
			DirAccess.remove_absolute(T)
		var b := _fresh()
		b.cash = 0
		b.load_game(T)
		var same: bool = b.cash == 4242 and b.coins == 77 and b.respect == 9 and b.outfit == "kaala"
		print("[savecheck] %s main file -> recovered from .bak: %s" % [broken, same])
		ok = ok and same
		b.queue_free()
	a.queue_free()
	print("[savecheck] ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
