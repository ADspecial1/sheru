extends CanvasLayer
## G3 SHER FM: the car radio. Plays while Sheru drives; ◀ station ▶ under the mission bar; station saved in
## Game.settings["radio"]. Music is ours (tools/make_radio.py synth), RJ links/ads are Hindi Parler VO (tools/vo_radio.py).
## Music stations: track → (50 %) an RJ link → next track; BAKBAK 104 = talk + ads with the jingle between.
## The game's own music is ducked while the radio is on. Created by freeroam (one line).

const DIR := "res://assets/audio/radio/%s.ogg"
const VO := "res://assets/audio/vo/%s.ogg"
const STATIONS := [
	{"name": "SHER FM 98.3  •  FILMI", "tracks": ["filmi_1", "filmi_2"], "rj": ["radio_rj_1", "radio_rj_2", "radio_rj_3", "radio_rj_4"]},
	{"name": "PIND FM 92.7  •  BHANGRA", "tracks": ["bhangra_1", "bhangra_2"], "rj": ["radio_rj_5", "radio_rj_2", "radio_rj_3"]},
	{"name": "CHAI FM 91.1  •  LO-FI", "tracks": ["lofi_1", "lofi_2"], "rj": ["radio_rj_6", "radio_rj_4"]},
	{"name": "BAKBAK 104  •  TALK", "tracks": [], "rj": ["radio_talk_1", "radio_ad_dubey", "radio_talk_2", "radio_ad_taaj", "radio_ad_kapda_house",
		"radio_talk_3", "radio_ad_bhojan", "radio_ad_hospital", "radio_ad_insurance"]},
	{"name": "RADIO OFF", "tracks": [], "rj": []},
]

var fr
var station := 0
var _on := false
var _p: AudioStreamPlayer
var _ui: Control
var _lbl: Label
var _ti := 0          # track index within the station
var _ri := 0          # rj/talk index
var _last_was_rj := true
var _cache := {}
var force := false    # --demo=radio: on without a car (freeroam's auto tour keeps resetting `driving`)


func setup(freeroam) -> void:
	fr = freeroam
	layer = 6
	station = clampi(int(Game.settings.get("radio", 0)), 0, STATIONS.size() - 1)
	_p = AudioStreamPlayer.new()
	_p.volume_db = -4.0
	_p.bus = "Bed"   # ducks under any voice (GPS, dialogue) like the music
	_p.finished.connect(_next)
	add_child(_p)
	_build_ui()


func _build_ui() -> void:
	_ui = HBoxContainer.new()
	_ui.anchor_left = 0.5
	_ui.anchor_right = 0.5
	_ui.anchor_top = 0.17   # just under the mission bar
	_ui.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_ui.add_theme_constant_override("separation", 6)
	_ui.visible = false
	add_child(_ui)
	for k in [-1, 0, 1]:
		if k == 0:
			_lbl = Label.new()
			_lbl.custom_minimum_size = Vector2(300, 44)
			_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_lbl.add_theme_font_override("font", UIKit.bold())
			_lbl.add_theme_font_size_override("font_size", 24)
			_lbl.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
			var bg := PanelContainer.new()
			bg.add_theme_stylebox_override("panel", UIKit.sb(Color(0.08, 0.08, 0.1, 0.8), Color(1, 0.75, 0.2), 2, 12))
			bg.add_child(_lbl)
			_ui.add_child(bg)
			continue
		var b := Button.new()
		b.text = "◀" if k < 0 else "▶"
		b.custom_minimum_size = Vector2(56, 44)
		b.add_theme_font_size_override("font_size", 24)
		b.add_theme_stylebox_override("normal", UIKit.sb(Color(0.08, 0.08, 0.1, 0.8), Color(1, 0.75, 0.2), 2, 12))
		b.pressed.connect(tune.bind(k))
		_ui.add_child(b)


func _stream(path: String) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path)
	elif FileAccess.file_exists(path):   # not imported yet (dev): read the OGG directly
		s = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(path))
	_cache[path] = s
	return s


## Next/previous station (wraps), saved.
func tune(dir: int) -> void:
	station = posmod(station + dir, STATIONS.size())
	Game.settings["radio"] = station
	Game.save_game()
	_ti = randi() % 2
	_ri = 0
	_last_was_rj = false
	Audio.sfx("beep", -10.0, 0.0)
	if _on:
		_start()


func _start() -> void:
	_lbl.text = STATIONS[station]["name"]
	var st: Dictionary = STATIONS[station]
	if st["tracks"].is_empty() and st["rj"].is_empty():
		_p.stop()
		_duck(false)
		return
	_duck(true)
	_p.stream = _stream(DIR % "jingle")
	_last_was_rj = true
	_p.play()


func _next() -> void:
	if not _on:
		return
	var st: Dictionary = STATIONS[station]
	var path := ""
	if st["tracks"].is_empty():   # talk station: talk/ad lines in order, jingle every 3
		if _ri > 0 and _ri % 3 == 0 and not _last_was_rj:
			path = DIR % "jingle"
			_last_was_rj = true
		else:
			path = VO % st["rj"][_ri % st["rj"].size()]
			_ri += 1
			_last_was_rj = false
	elif not _last_was_rj and randf() < 0.5:   # an RJ link between songs
		path = VO % st["rj"][_ri % st["rj"].size()]
		_ri += 1
		_last_was_rj = true
	else:
		path = DIR % st["tracks"][_ti % st["tracks"].size()]
		_ti += 1
		_last_was_rj = false
	var s := _stream(path)
	if s == null:   # a missing VO line: skip it
		_last_was_rj = true
		if st["tracks"].is_empty():
			_ri += 1
		_next.call_deferred()
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = false
	_p.stream = s
	_p.play()


func _duck(on: bool) -> void:
	var m: AudioStreamPlayer = Audio.get("_music")
	if m:
		create_tween().tween_property(m, "volume_db", -60.0 if on else Audio.music_volume_db, 0.6)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _ui:   # pause menu, garage, shops: _process sleeps, so hide the strip here
		_ui.visible = false


func _process(_d: float) -> void:
	var want: bool = fr != null and (fr.driving or force) and not fr.controls.get("paused")
	_ui.visible = want and not fr.controls.phone_open and not fr.controls.bag_open and not fr.controls.big_map   # music plays on, the strip hides
	if want != _on:
		_on = want
		if want:
			_start()
		else:
			_p.stop()
			_duck(false)


# ---------------------------------------------------------------- self-check: --screen=freeroam --auto --demo=radio
func _ready() -> void:
	if "--demo=radio" in Game.args():
		_demo.call_deferred()


func _demo() -> void:
	await get_tree().create_timer(3.0).timeout
	var ok := func(c: bool, what: String) -> void: print("[radio] %s %s" % ["ok  " if c else "FAIL", what])
	var keep: int = int(Game.settings.get("radio", 0))
	force = true   # as if in a car
	await get_tree().create_timer(0.5).timeout
	ok.call(_on and _ui.visible and _p.playing, "on while driving, jingle playing (%s)" % _lbl.text)
	for st in STATIONS.size():
		for t in st_tracks(st):
			ok.call(_stream(DIR % t) != null, "track %s loads" % t)
	var missing := []
	for st in STATIONS:
		for id in st["rj"]:
			if _stream(VO % id) == null:
				missing.append(id)
	ok.call(missing.is_empty(), "all RJ/ad lines load (missing: %s)" % [missing])
	_next()
	ok.call(_p.playing, "next item plays: %s" % (_p.stream.resource_path.get_file() if _p.stream and _p.stream.resource_path != "" else "file"))
	var s0 := station
	tune(1)
	ok.call(station == (s0 + 1) % STATIONS.size() and int(Game.settings["radio"]) == station, "▶ tunes + saves (%s)" % _lbl.text)
	await get_tree().create_timer(1.5).timeout
	station = STATIONS.size() - 2
	tune(1)
	ok.call(not _p.playing, "RADIO OFF is silent")
	tune(1)
	ok.call(_p.playing and station == 0, "wraps to SHER FM")
	await get_tree().create_timer(2.0).timeout
	force = false
	await get_tree().create_timer(0.3).timeout
	ok.call(not _on and not _ui.visible and not _p.playing, "off on foot")
	Game.settings["radio"] = keep
	print("[radio] done")


func st_tracks(i: int) -> Array:
	return STATIONS[i]["tracks"]
