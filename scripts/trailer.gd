extends Node3D
## STORY TRAILER ("WATCH STORY" on the menu; also once before the first fight chapter): Sheru tells the story in 14 hard
## cuts, like a film ad: Ch1 (Papa attacked → gangs → Vikrant 1v1) → Vikrant's confession → Meera's traitors (panthers,
## Bhairav, Shamsher) → brothers together → Meera final → Ch3 tease. Each beat = an Arena set + the cast acting out a clip sequence + a camera move + a title slam,
## timed by its voice clip (tools/vo_trailer.py → tr_1..tr_10), so re-recording a line keeps everything in sync.
## Ends on the title, then Game.trailer_next (menu, or the cutscene that starts Chapter 1). Tap = skip.

const GOLD := Color(1.0, 0.702, 0.22)   # = UIKit.GOLD
const RED := Color(0.95, 0.15, 0.1)
const FONT := preload("res://assets/fonts/Teko.ttf")
const R := PI         # face the camera
const TO_R := -PI / 2 # face +x
const TO_L := PI / 2  # face -x

## Each beat: vo; at = [world anchor, yaw] in the free-roam world (cast/cam/lights are local to it; local -z = backdrop)
## or set = an Arena interior (built hidden under the map); tod night|sunset|day; cast [kind, x, z, yaw, [[t, clip]…], scale?, opts?]
## (opts: silhouette, eyes); cam [from, to, look_from, look_to]; cuts [[t, cam]…] = hard camera cuts inside the beat;
## lights [[pos, colour, energy, range, up?]…]; neon [[pos, yaw, text, colour]…]; title/sub/col; hits/hit/slowmo/freeze/punches/dim/sfx/final.
const NIWAS := [Vector3(4.5, 0, -7.5), 0.45]  # forecourt, right of the fountain: portico + gold statue behind, camera clear of the basin
const GATE := [Vector3(0, 0, 9), 0.0]          # the drive inside the gate, fountain + house behind
const GALI := [Vector3(100, 0, -40), 0.0]      # city street (x = 100 road), looking north down the block
const GODOWN := [Vector3(185, 0, 1712), 0.0]   # Harbour City: the alley between two warehouses
const FORT := [Vector3(-1700, 0, 25), PI / 2]  # Sand Fort walls behind (west)
const NADI := [Vector3(927, 0, -1100), PI / 2]  # east bank of the Sher Nadi, river + far woods behind
const QUAY := [Vector3(-20, 0, 2430), PI]      # Harbour quay, looking out at the cargo ship
const HALL := [Vector3(0, 0, -43), 0.0, true]  # Singh Niwas grand hall, throne dais behind (fixed floor: a ray would hit the roof)
const GALI2 := [Vector3(-100, 0, 40), PI]      # a second city street (x = -100 road), looking south
const HALL_LIGHTS := [[Vector3(-2.2, 1.2, -1.5), Color(1, 0.55, 0.25), 2.2, 6.0], [Vector3(2.2, 1.2, -1.5), Color(1, 0.55, 0.25), 2.2, 6.0],
	[Vector3(0, 2.6, 4), Color(1, 0.8, 0.55), 1.0, 9.0], [Vector3(0, 3.5, -4.5), Color(1, 0.45, 0.25), 4.0, 8.0]]
const RIM := [[Vector3(-4, 2.5, -3.5), Color(0.4, 0.6, 1), 5.0, 9.0], [Vector3(4, 2.5, -3.5), Color(1, 0.45, 0.25), 5.0, 9.0],
	[Vector3(0, 2.2, 5), Color(1, 0.8, 0.6), 1.2, 10.0]]
const GATE_LIGHTS := [[Vector3(-2.8, 0.3, -2), Color(1, 0.72, 0.3), 7.0, 14.0, true], [Vector3(2.8, 0.3, -2), Color(1, 0.72, 0.3), 7.0, 14.0, true],
	[Vector3(0, 2.4, 5), Color(1, 0.85, 0.65), 1.6, 12.0]]
const UPLIGHTS := [[Vector3(-4.5, 0.3, -6.5), Color(1, 0.72, 0.3), 9.0, 18.0, true], [Vector3(4.5, 0.3, -6.5), Color(1, 0.72, 0.3), 9.0, 18.0, true],
	[Vector3(-11, 0.3, -6.5), Color(1, 0.72, 0.3), 9.0, 18.0, true], [Vector3(11, 0.3, -6.5), Color(1, 0.72, 0.3), 9.0, 18.0, true],
	[Vector3(0, 3.2, 2.5), Color(1, 0.85, 0.6), 0.7, 9.0]]
const NEON := [[Vector3(-9.5, 4.5, -6), PI / 2, "PAAN HOUSE", Color(1, 0.2, 0.6)], [Vector3(9.5, 5.2, -9), -PI / 2, "RAJA CINEMA", Color(0.2, 0.9, 1)],
	[Vector3(-9.5, 5.5, -17), PI / 2, "BIRYANI 24x7", Color(1, 0.85, 0.2)], [Vector3(9.5, 4.2, -21), -PI / 2, "HOTEL RAJ", Color(1, 0.25, 0.15)],
	[Vector3(-9.5, 4.0, -28), PI / 2, "CHAI", Color(0.3, 1, 0.4)]]
const SODIUM := [[Vector3(-3, 5.5, -2), Color(1, 0.6, 0.25), 4.0, 14.0], [Vector3(3.5, 5.5, -9), Color(1, 0.6, 0.25), 4.0, 14.0], [Vector3(0, 3, 4), Color(0.6, 0.7, 1), 1.5, 10.0]]

var BEATS := [
	{"vo": "tr_1", "at": NIWAS, "tod": "night", "lights": UPLIGHTS, "cast": [["lion", 0, 0, R, [[0, "idle_casual"], [1.4, "roar"]]]],
		"cam": [Vector3(0, 3.0, 7.5), Vector3(0, 0.9, 3.2), Vector3(0, 2.2, 0), Vector3(0, 1.7, 0)],
		"title": "SHERU SINGH", "sub": "SINGH NIWAS KA SHER", "col": GOLD},
	{"vo": "tr_2", "at": HALL, "tod": "night", "lights": HALL_LIGHTS, "cast": [["old_lion", 0, -1, R, [[0, "talk"]]]],
		"cam": [Vector3(-2.4, 1.3, 6), Vector3(-0.7, 1.4, 3.0), Vector3(0, 1.9, -4), Vector3(0, 1.5, -1)],
		"title": "BADE SARKAR", "sub": "PAPA  •  POORE SHEHER KA RAJA", "col": GOLD},
	{"vo": "tr_3", "at": HALL, "tod": "night", "lights": HALL_LIGHTS, "cast": [["meera", -1.5, -1, R - 0.35, [[0, "idle_casual"], [1.0, "talk"]]],
		["tiger", 1.5, -1, R + 0.35, [[0, "stand"], [2.2, "roar"]]]],
		"cam": [Vector3(2.5, 1.3, 7), Vector3(0.6, 1.4, 4.4), Vector3(0, 1.9, -4), Vector3(0, 1.5, -1)],
		"title": "MEERA DEVI  &  VIKRANT", "sub": "NAYI MAA  •  SAUTELA BHAI", "col": RED},
	{"vo": "tr_4", "at": NIWAS, "tod": "sunset", "cast": [["lion", -1.3, 0, TO_R, [[0, "stand"], [-1, "roar"]]],
		["tiger", 1.3, 0, TO_L, [[0, "stand"], [-1, "roar"]]]],
		"cam": [Vector3(0, 1.4, 7), Vector3(0, 1.6, 5), Vector3(0, 2.2, -2), Vector3(0, 1.9, 0)],
		"cuts": [[1.3, [Vector3(-0.2, 1.75, 1.6), Vector3(0.1, 1.8, 1.3), Vector3(1.3, 1.95, 0), Vector3(1.3, 1.95, 0)]],
			[2.45, [Vector3(0.2, 1.75, 1.5), Vector3(-0.1, 1.8, 1.15), Vector3(-1.3, 1.95, 0), Vector3(-1.3, 1.95, 0)]]],
		"punches": ["EK GHAR.", "DO KHOON.", "TAAJ... SIRF EK."], "col": GOLD},
	{"vo": "tr_5", "at": GALI, "tod": "night", "neon": NEON, "sfx": "hyena_laugh", "cast": [["karan", 0, -1.6, R, [[0, "paisa"], [1.6, "win"]]],
		["hyena", -1.8, -0.6, R - 0.6, [[0, "talk"], [1.3, "punch1"]]], ["hyena", 1.8, -0.6, R + 0.6, [[0, "talk"], [1.5, "kick"]]],
		["old_lion", 0, 1.0, 0, [[0, "block"], [1.6, "knockdown"]]]],
		"hit": 1.7, "cam": [Vector3(4.5, 1.2, 7.5), Vector3(1.4, 1.0, 4.4), Vector3(0, 2.4, -4), Vector3(0, 1.4, 0)],
		"title": "KARAN KI HYENA GANG", "sub": "EK RAAT... PAPA PAR HAMLA", "col": RED},
	{"vo": "tr_6", "at": GODOWN, "tod": "night", "lights": SODIUM, "cast": [["lion", -1.1, 0, TO_R, [[0, "stand"], [0.25, "punch1"], [0.8, "punch2"], [1.35, "punch1"], [1.75, "punch2"]]],
		["hyena", 0.3, 0, TO_L, [[0, "block"], [0.4, "knockdown"]]], ["jackal", 1.6, -0.7, TO_L, [[0, "stand"], [1.0, "knockdown"]]],
		["rhino", 2.9, 0.3, TO_L, [[0, "stand"], [1.5, "hit_heavy"], [2.1, "knockdown"]]]],
		"hits": [0.35, 0.9, 1.45], "freeze": 2.15, "title_at": 2.15,   # punch2 is at full reach 0.40 s in
		"cam": [Vector3(-3.4, 0.8, 4.2), Vector3(1.2, 1.1, 3.2), Vector3(-0.6, 1.5, 0), Vector3(1.6, 1.5, 0)],
		"title": "GALI SE GODAAM TAK", "sub": "HYENA  •  JACKAL  •  RHINO GANG", "col": GOLD},
	{"vo": "tr_7", "at": GATE, "tod": "night", "lights": UPLIGHTS, "cast": [["tiger", 0, 0, R, [[0, "idle_casual"], [1.9, "roar"]]]],
		"cam": [Vector3(0.6, 0.45, 3.4), Vector3(0.25, 0.7, 2.2), Vector3(0, 2.3, 0), Vector3(0, 2.0, 0)],
		"title": "VIKRANT", "sub": "HAR RAASTA... BHAI TAK", "col": RED},
	{"vo": "tr_8", "at": NIWAS, "tod": "night", "lights": UPLIGHTS, "cast": [["lion", -0.95, 0, TO_R, [[0, "stand"], [0.2, "punch1"], [1.0, "hit_heavy"], [1.35, "punch2"]]],
		["tiger", 0.95, 0, TO_L, [[0, "stand"], [0.25, "block"], [0.8, "kick"], [1.6, "hit_heavy"]]]],
		"hits": [0.3, 1.0], "freeze": 1.75, "title_at": 1.75,
		"cam": [Vector3(-4.2, 0.9, 3.4), Vector3(3.6, 1.2, 3.6), Vector3(0, 1.6, 0), Vector3(0, 1.6, 0)],
		"title": "CHAPTER 1 FINAL", "sub": "SHERU  vs  VIKRANT  •  1 vs 1", "col": GOLD},
	{"vo": "tr_11", "at": NIWAS, "tod": "night", "lights": UPLIGHTS, "cast": [["lion", -0.9, 0.2, TO_R + 0.3, [[0, "stand"]]],
		["tiger", 0.9, 0, TO_L, [[0, "dazed"], [1.2, "talk"]]]],
		"cam": [Vector3(-0.3, 1.8, 2.6), Vector3(-0.1, 1.85, 1.6), Vector3(0.9, 1.9, 0), Vector3(0.9, 1.95, 0)],
		"title": "SACH SAAMNE AAYA", "sub": "HUKM... MEERA DEVI KA THA", "col": RED},
	{"vo": "tr_12", "at": GALI2, "tod": "night", "lights": RIM, "neon": NEON, "cast": [["panther", -2.5, -1.0, R + 0.25, [[0, "stand"], [0.4, "roar"]]],
		["rhino", 0, -1.6, R, [[0, "stand"], [1.3, "roar"]], 1.15], ["leopard", 2.5, -1.0, R - 0.25, [[0, "stand"], [2.2, "roar"]]]],
		"hits": [0.45, 1.35, 2.25],
		"cam": [Vector3(-1.5, 0.5, 6.5), Vector3(0, 0.8, 4.2), Vector3(0, 3.5, -12), Vector3(0, 2.1, -1.2)],
		"title": "HAR MOD PE NAYA GADDAAR", "sub": "PANTHER FAUJ  •  BHAIRAV  •  SHAMSHER", "col": RED},
	{"vo": "tr_13", "at": NADI, "tod": "sunset", "cast": [["lion", -0.85, 0, R + 0.2, [[0, "stand"], [1.6, "win"]]],
		["tiger", 0.85, 0, R - 0.2, [[0, "stand"], [1.8, "win"]]]],
		"cam": [Vector3(-4, 3.2, 7), Vector3(-1.5, 2.4, 4.2), Vector3(0, 0.6, -8), Vector3(0, 1.5, -1)],
		"title": "BHAI + BHAI", "sub": "JISSE LADA... WAHI AB SAATH", "col": GOLD},
	{"vo": "tr_14", "at": HALL, "tod": "night", "lights": HALL_LIGHTS, "dim": 0.15, "cast": [["meera", 0, -2.2, R, [[0, "talk"], [0.9, "roar"]]],
		["panther", -2.3, -2.7, R, [[0, "stand"]]], ["panther", 2.3, -2.7, R, [[0, "stand"]]],
		["lion", -0.7, 1.4, 0.15, [[0, "stand"], [0.6, "roar"]]], ["tiger", 0.7, 1.4, -0.15, [[0, "stand"]]]],
		"hits": [0.9],
		"cam": [Vector3(0.4, 2.4, 6.2), Vector3(0.2, 2.2, 4.4), Vector3(0, 1.4, -4), Vector3(0, 1.4, -2.4)],
		"title": "FINAL: MEERA DEVI", "sub": "PANTHER QUEEN  •  PAPA KA BADLA", "col": RED},
	{"vo": "tr_15", "at": QUAY, "tod": "night", "dim": 0.2, "cast": [["panther", 0, -1.5, R, [[0, "stand"]], 1.0, {"silhouette": true, "eyes": true}]],
		"cam": [Vector3(0, 1.4, 6), Vector3(0, 1.8, 2.6), Vector3(0, 6, -60), Vector3(0, 1.9, -1.5)],
		"title": "CHAPTER 3...?", "sub": "SAMUNDAR PAAR SE... KAALI PAAL", "col": RED},
	{"vo": "tr_10", "at": GATE, "tod": "night", "lights": GATE_LIGHTS, "final": true, "cast": [["lion", 0, 0, R, [[0, "stand"]]]],
		"cam": [Vector3(0, 0.9, 11.5), Vector3(0, 1.0, 9.5), Vector3(0, 3.4, 0), Vector3(0, 3.3, 0)], "col": GOLD},
]

const EYE := [0.05, 0.08, 0.12, 0.2]   # radius, half spacing, up, forward from the head bone, metres (tuned by render)
var fr: Node3D = null      # the free-roam world (freeroam.gd adds the trailer once its world is built)
var _fr_env: Environment
var _fr_we: WorldEnvironment
var _cam_path: Array = []
var _cam_t0 := 0.0
var _cam_t1 := 3.0
var _cut_i := 0
var _freeze_done := false
var cam: Camera3D
var set_root: Node3D
var cast: Array = []      # [{node, ap, seq, next}]
var beat := -1
var bt := 0.0             # time in the beat
var blen := 3.0
var shake := 0.0
var _slow_done := false
var _hits_done := 0
var _punch_i := 0
var _done := false
var _end_t := -1.0
var title: Label
var sub: Label
var big: Label
var tag: Label
var hint: Label
var flash: ColorRect
var dim: ColorRect


func _ready() -> void:
	if fr == null:   # screen "trailer": the trailer plays inside the free-roam world
		Game.trailer_on = true
		Game.goto.call_deferred("freeroam")
		return
	cam = Camera3D.new()
	cam.fov = 48
	cam.far = 2500
	add_child(cam)
	cam.current = true
	_fr_we = fr.find_children("*", "WorldEnvironment", false, false)[0]
	_fr_env = _fr_we.environment
	fr.controls.visible = false
	fr.player.visible = false
	fr.player.process_mode = Node.PROCESS_MODE_DISABLED
	for k in ["street", "zara", "sena", "turf", "jobs", "life", "rivals", "guns", "stores", "traffic"]:   # no gameplay under the trailer
		var n = fr.get(k)
		if n is Node:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	for l in fr.find_children("*", "Label3D", true, false):   # name tags, speech, "COME IN": game UI, not set dressing
		if (l as Label3D).billboard != BaseMaterial3D.BILLBOARD_DISABLED:
			l.visible = false
	for g in fr.guards:
		g["node"].visible = false
	for n in fr.get_children():   # Vikrant + Rana standing in the forecourt (the cast plays them)
		if n is Node3D and n != self and (n.position.distance_to(fr.VIKRANT_POS) < 2.0 or n.position.distance_to(fr.RANA_POS) < 2.0):
			n.visible = false
	for arg in Game.args():   # test: --tbeat=N starts at beat N (1-based)
		if arg.begins_with("--tbeat="):
			beat = int(arg.substr(8)) - 2
	_ui()
	if not "--tnomusic" in Game.args():   # test: per-beat renders get one continuous music bed mixed in afterwards
		Audio.music("music_fight", 0.4)
	_next()


func _ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	dim = _rect(ui, Color(0, 0, 0, 0))
	for top in [true, false]:   # letterbox
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 0.9
		bar.anchor_bottom = 0.1 if top else 1.0
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(bar)
	flash = _rect(ui, Color(1, 1, 1, 0))
	title = _label(ui, 150, GOLD, 18, 0.56, 0.76)
	sub = _label(ui, 54, Color.WHITE, 10, 0.74, 0.86)
	big = _label(ui, 250, GOLD, 24, 0.12, 0.5)
	tag = _label(ui, 100, RED, 16, 0.44, 0.62)
	hint = _label(ui, 36, Color(1, 1, 1, 0.75), 8, 0.91, 0.99)
	hint.anchor_left = 0.66
	hint.anchor_right = 0.98
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.text = "TAP TO SKIP"


func _rect(ui: CanvasLayer, c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(r)
	return r


func _label(ui: CanvasLayer, size: int, col: Color, outline: int, top: float, bottom: float) -> Label:
	var l := Label.new()
	l.anchor_right = 1.0
	l.anchor_top = top
	l.anchor_bottom = bottom
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.0, 0.0))
	l.add_theme_constant_override("outline_size", outline)
	l.pivot_offset = Vector2(960, size * 0.6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(l)
	return l


func _next() -> void:
	beat += 1
	if beat >= BEATS.size():
		return
	var b: Dictionary = BEATS[beat]
	bt = 0.0
	_slow_done = false
	_freeze_done = false
	_cut_i = 0
	_hits_done = 0
	_punch_i = 0
	Engine.time_scale = 1.0
	if set_root:   # hard cut: new set under a flash (free now: two WorldEnvironments at once = the new one is ignored)
		remove_child(set_root)
		set_root.free()
	set_root = Node3D.new()
	add_child(set_root)
	_build_set(b)
	_cast(b)
	_after_set(b)


func _build_set(b: Dictionary) -> void:
	if b.has("set"):   # Arena interior, hidden under the map, with its own sky/fog for the beat
		set_root.position = Vector3(0, -600, 0)
		Arena.build(set_root, b["set"])
		for we in set_root.find_children("*", "WorldEnvironment", true, false):
			_fr_we.environment = we.environment
			we.get_parent().remove_child(we)
			we.free()
		fr._sun.visible = false
		return
	_fr_we.environment = _fr_env
	fr._sun.visible = true
	match b.get("tod", "night"):
		"night": fr._set_night(true)
		"sunset": fr._set_sunset()
		_: fr._set_night(false)
	var at: Vector3 = b["at"][0]
	if maxf(absf(at.x), absf(at.z)) > 600.0 and fr._env.fog_mode == Environment.FOG_MODE_EXPONENTIAL:
		fr._env.fog_density = 0.0012   # out in the regions: thin haze (free roam does the same)
	set_root.position = Vector3(at.x, at.y if b["at"].size() > 2 else _ground(at), at.z)
	set_root.rotation.y = b["at"][1]
	for c in fr.get_tree().get_nodes_in_group("cars"):   # parked/traffic cars would drive through the cast
		if c.global_position.distance_to(set_root.position) < 40.0:
			c.visible = false
			c.process_mode = Node.PROCESS_MODE_DISABLED
	for l in b.get("lights", []):
		var lt: Light3D = SpotLight3D.new() if l.size() > 4 else OmniLight3D.new()
		lt.light_color = l[1]
		lt.light_energy = l[2]
		if lt is SpotLight3D:
			lt.spot_range = l[3]
			lt.spot_angle = 32.0
			lt.rotation.x = deg_to_rad(80.0)   # up the facade
		else:
			lt.omni_range = l[3]
		lt.position = l[0]
		set_root.add_child(lt)
	for nn in b.get("neon", []):   # glowing shop signs + their colour spill
		var lb := Label3D.new()
		lb.text = nn[2]
		lb.font = FONT
		lb.font_size = 150
		lb.pixel_size = 0.006
		lb.modulate = (nn[3] as Color) * 2.2
		lb.outline_size = 0
		lb.shaded = false
		lb.position = nn[0]
		lb.rotation.y = nn[1]
		set_root.add_child(lb)
		var om := OmniLight3D.new()
		om.light_color = nn[3]
		om.light_energy = 3.0
		om.omni_range = 9.0
		om.position = (nn[0] as Vector3) + Vector3(0.8 * signf(-(nn[0] as Vector3).x), -0.6, 0)
		set_root.add_child(om)


## Ground under a world anchor (roads/estate/islands are boxes, the land is the W2 terrain).
func _ground(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 400, p.z), Vector3(p.x, -50, p.z))
	var hit := fr.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else fr.terrain.h(p.x, p.z)


func _cast(b: Dictionary) -> void:
	cast.clear()
	for c in b["cast"]:
		var n := Beast.glb(c[0])
		if n == null:
			continue
		set_root.add_child(n)
		n.position = Vector3(c[1], 0, c[2])
		n.rotation.y = c[3]
		if c.size() > 5:
			n.scale *= c[5]
		var opts: Dictionary = c[6] if c.size() > 6 else {}
		if opts.get("silhouette", false):   # black shape against the lights
			var black := StandardMaterial3D.new()
			black.albedo_color = Color(0.01, 0.01, 0.015)
			black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			for gi in n.find_children("*", "GeometryInstance3D", true, false):
				(gi as GeometryInstance3D).material_override = black
		if opts.get("eyes", false):
			_eyes(n)
		var ap := Beast.anim(n)
		var seq: Array = c[4]
		ap.play(seq[0][1])
		ap.seek(randf() * 0.5, true)
		cast.append({"node": n, "ap": ap, "seq": seq, "next": 1})


## Two glowing eyes on the head bone (the Ch3 panther in the dark). The offsets are metres off the head in the rest pose,
## converted into bone space (Mixamo bones are scaled and rotated), so the eyes follow every clip.
func _eyes(n: Node3D) -> void:
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	var head := sk.find_bone("mixamorig_Head")
	var rest: Transform3D = sk.global_transform * sk.get_bone_global_rest(head)
	var ba := BoneAttachment3D.new()
	sk.add_child(ba)
	ba.bone_name = "mixamorig_Head"
	var fwd := -n.global_transform.basis.z.normalized()   # Beast models face their wrapper's -z
	var side := n.global_transform.basis.x.normalized()
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1, 0.85, 0.1)
	glow.emission_enabled = true
	glow.emission = Color(1, 0.8, 0.1)
	glow.emission_energy_multiplier = 8.0
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for sx in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = EYE[0]
		sm.height = EYE[0] * 2.0
		e.mesh = sm
		e.material_override = glow
		ba.add_child(e)
		e.transform = rest.affine_inverse() * Transform3D(Basis(), rest.origin + side * sx * EYE[1] + Vector3.UP * EYE[2] + fwd * EYE[3])


func _after_set(b: Dictionary) -> void:
	var len := Audio.voice(b["vo"])
	blen = maxf(len + 0.55, 2.6)
	if b.has("punches"):   # word slams spread over the clip
		blen = maxf(blen, 3.6)
	flash.color = Color(1, 0.95, 0.85, 0.75) if beat > 0 else Color(0, 0, 0, 0)
	dim.color.a = b.get("dim", 0.0)
	Audio.sfx("whoosh_big", -4.0, 0.1)
	if b.has("sfx"):
		Audio.sfx(b["sfx"], -2.0, 0.05)
	title.text = b.get("title", "")
	sub.text = b.get("sub", "")
	title.add_theme_color_override("font_color", b["col"])
	title.scale = Vector2(1.8, 1.8)
	title.modulate.a = 0.0
	sub.modulate.a = 0.0
	big.visible = false
	tag.visible = false
	_cam_path = b["cam"]
	_cam_t0 = 0.0
	var cuts: Array = b.get("cuts", [])
	_cam_t1 = cuts[0][0] if cuts.size() > 0 else blen
	print("[trailer] beat %d %s %.1fs frame %d" % [beat + 1, b["vo"], blen, Engine.get_frames_drawn()])


func _process(delta: float) -> void:
	if title == null or beat >= BEATS.size():   # no title: _ready already left for the next screen
		return
	var real := delta / maxf(Engine.time_scale, 0.01)
	bt += real
	var b: Dictionary = BEATS[beat]
	# cast clip sequences (t = -1: on the last punch word)
	for c in cast:
		var seq: Array = c["seq"]
		while c["next"] < seq.size() and seq[c["next"]][0] >= 0 and bt >= seq[c["next"]][0]:
			c["ap"].play(seq[c["next"]][1], 0.08)
			if seq[c["next"]][1] == "knockdown":
				c["ap"].queue("ko")
			c["next"] += 1
	# hits: shake + sound + red flash
	var hits: Array = b.get("hits", [b["hit"]] if b.has("hit") else [])
	while _hits_done < hits.size() and bt >= hits[_hits_done]:
		_hits_done += 1
		shake = 0.35
		Audio.sfx("hit_heavy", -1.0, 0.12)
		flash.color = Color(1, 0.2, 0.1, 0.3)
	if b.has("freeze") and not _freeze_done and bt >= b["freeze"]:   # the punch lands: freeze-frame + white flash + shake
		_freeze_done = true
		Engine.time_scale = 0.02
		flash.color = Color(1, 1, 1, 0.8)
		shake = 0.8
		Audio.sfx("hit_heavy", 1.0, 0.0)
		get_tree().create_timer(0.6, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
	if b.has("slowmo") and not _slow_done and bt >= b["slowmo"]:   # the clash freezes for a beat
		_slow_done = true
		Engine.time_scale = 0.25
		get_tree().create_timer(0.5, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
	# word slams
	if b.has("punches"):
		var words: Array = b["punches"]
		var at := 0.15 + _punch_i * (blen - 0.9) / words.size()
		if _punch_i < words.size() and bt >= at:
			title.text = words[_punch_i]
			title.add_theme_color_override("font_color", RED if _punch_i == 1 else GOLD)
			title.scale = Vector2(2.0, 2.0)
			title.modulate.a = 1.0
			shake = 0.4
			Audio.sfx("hit_heavy", -3.0, 0.05)
			_punch_i += 1
			if _punch_i == words.size():
				for c in cast:
					c["ap"].play("roar", 0.1)
	elif title.text != "" and bt > b.get("title_at", 0.25):   # title slams in a beat after the cut (or on the freeze)
		if title.modulate.a == 0.0:
			Audio.sfx("hit_light", -4.0)
		title.modulate.a = 1.0
		sub.modulate.a = minf(1.0, (bt - 0.55) * 3.0)
	if b.get("final", false) and _end_t < 0.0 and bt > 0.9:
		_end_t = 0.0
		big.text = "SHERU"
		tag.text = "KHOON KA TAAJ"
		big.anchor_top = 0.08   # above Sheru's head (he stands in the lower third)
		big.anchor_bottom = 0.36
		tag.anchor_top = 0.35
		tag.anchor_bottom = 0.5
		big.visible = true
		big.scale = Vector2(2.4, 2.4)
		Audio.sfx("roar", 0.0, 0.0)
		shake = 0.6
		flash.color = Color(1, 0.85, 0.4, 0.6)
	if _end_t >= 0.0:
		_end_t += real
		big.scale = big.scale.lerp(Vector2.ONE, minf(real * 10.0, 1.0))
		if _end_t > 0.45 and not tag.visible:
			tag.visible = true
			tag.scale = Vector2(1.8, 1.8)
			Audio.sfx("hit_heavy", 0.0, 0.0)
			sub.text = "CHAPTER 1  •  BADLA KI SHURUAAT"
			sub.anchor_top = 0.9   # in the bottom bar: keeps Sheru's face clear
			sub.anchor_bottom = 0.99
			sub.modulate.a = 1.0
			hint.text = "TAP TO PLAY" if Game.trailer_next != "menu" else "TAP TO CONTINUE"
		tag.scale = tag.scale.lerp(Vector2.ONE, minf(real * 10.0, 1.0))
		if _end_t > 4.0:
			_finish()
	elif bt >= blen:
		_next()
	# camera
	var cuts: Array = b.get("cuts", [])
	if _cut_i < cuts.size() and bt >= cuts[_cut_i][0]:   # hard cut to the next angle
		_cam_path = cuts[_cut_i][1]
		_cam_t0 = cuts[_cut_i][0]
		_cut_i += 1
		_cam_t1 = cuts[_cut_i][0] if _cut_i < cuts.size() else blen
	var k := smoothstep(0.0, 1.0, clampf((bt - _cam_t0) / maxf(_cam_t1 - _cam_t0, 0.1), 0.0, 1.0))
	cam.global_position = set_root.to_global((_cam_path[0] as Vector3).lerp(_cam_path[1], k))
	cam.look_at(set_root.to_global((_cam_path[2] as Vector3).lerp(_cam_path[3], k)))
	if shake > 0.0:
		cam.global_position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.12
		shake = maxf(shake - real * 2.2, 0.0)
	title.scale = title.scale.lerp(Vector2.ONE, minf(real * 12.0, 1.0))
	flash.color.a = maxf(flash.color.a - real * 3.0, 0.0)


func _unhandled_input(e: InputEvent) -> void:
	if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	Engine.time_scale = 1.0
	Audio._dialog.stop()
	Game.trailer_on = false
	var to: String = Game.trailer_next
	Game.trailer_next = "menu"
	Game.goto(to)
