extends Node
## Autoload "Audio": SFX pool, two voice channels (dialog + announcer), looping music, car engine.

const SFX_DIR := "res://assets/audio/sfx/%s.ogg"
const VO_DIR := "res://assets/audio/vo/%s.ogg"
const MUSIC_DIR := "res://assets/audio/music/%s.ogg"

var music_volume_db := -10.0
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_i := 0
var _dialog: AudioStreamPlayer
var _ann: AudioStreamPlayer
var _music: AudioStreamPlayer
var _engine: AudioStreamPlayer
var _cache := {}
var _music_name := ""


## Phone home button / app switch: Android keeps Godot's audio thread running, so the game kept playing on the
## home screen until it was killed (tester 2026-12-14). Mute while the app is in the background.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		AudioServer.set_bus_mute(0, true)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		AudioServer.set_bus_mute(0, not Game.settings["sound"])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx.append(p)
	_dialog = _player(3.0)
	_ann = _player(1.0)
	_music = _player(music_volume_db)
	_engine = _player(-80.0)
	_skid = _player(-80.0)
	# music + engine share a "Bed" bus that ducks under any voice (dialogue stays clear)
	AudioServer.add_bus()
	_bed = AudioServer.bus_count - 1
	AudioServer.set_bus_name(_bed, "Bed")
	_music.bus = "Bed"
	_engine.bus = "Bed"
	_skid.bus = "Bed"
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		for lang in ["en_IN", "en_US", "en_GB", "en"]:   # English voices only (a Hindi voice reading English sounds wrong)
			var v := DisplayServer.tts_get_voices_for_language(lang)
			if v.size() > 0:
				_tts_voice = v[0]
				break
		if OS.is_debug_build():
			print("[Audio] TTS voices: ", DisplayServer.tts_get_voices().map(func(x): return "%s/%s" % [x.get("language", "?"), x.get("id", "?")]).slice(0, 12), " picked ", _tts_voice)


var _bed := 0
var _tts_voice := ""


func _process(delta: float) -> void:
	var talking := _dialog.playing or _ann.playing or (_tts_voice != "" and DisplayServer.tts_is_speaking())
	var cur := AudioServer.get_bus_volume_db(_bed)
	AudioServer.set_bus_volume_db(_bed, move_toward(cur, -18.0 if talking else 0.0, delta * (60.0 if talking else 20.0)))


## Read any text aloud with the phone's TTS (story lines from the Control Panel have no recorded clip).
func speak(text: String) -> void:
	if _tts_voice == "":
		return
	_dialog.stop()
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(text, _tts_voice, 80, 1.0, 1.05)
	if OS.is_debug_build():
		print("[Audio] tts %s: %s" % [_tts_voice, text.left(40)])


func _player(db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = db
	add_child(p)
	return p


func _stream(path: String) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	if not ResourceLoader.exists(path):
		push_warning("missing audio " + path)
		_cache[path] = null
		return null
	var s: AudioStream = load(path)
	_cache[path] = s
	return s


func sfx(sfx_name: String, db := 0.0, pitch_var := 0.08) -> void:
	var s := _stream(SFX_DIR % sfx_name)
	if s == null:
		return
	var p: AudioStreamPlayer = null
	for c in _sfx:
		if not c.playing:
			p = c
			break
	if p == null:
		p = _sfx[_sfx_i]
		_sfx_i = (_sfx_i + 1) % _sfx.size()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


## Character dialogue. Returns clip length (0 if skipped/missing).
func voice(id: String, interrupt := true) -> float:
	if interrupt:
		_ann.stop()   # one voice at a time: dialogue and announcer used to talk over each other
	return _play_on(_dialog, id, interrupt)


## Announcer channel (cuts dialogue: one voice at a time).
func announce(id: String) -> float:
	_dialog.stop()
	return _play_on(_ann, id, true)


func _play_on(p: AudioStreamPlayer, id: String, interrupt: bool) -> float:
	if not interrupt and p.playing:
		return 0.0
	var s := _stream(VO_DIR % id)
	if s == null:
		return 0.0
	p.stream = s
	p.play()
	if OS.is_debug_build():
		print("[Audio] voice %s %.1fs" % [id, s.get_length()])
	return s.get_length()


func voice_playing() -> bool:
	return _dialog.playing


func music(track: String, fade := 1.0) -> void:
	if _music_name == track and _music.playing:
		return
	_music_name = track
	var s := _stream(MUSIC_DIR % track)
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	_music.stream = s
	_music.volume_db = -40.0
	_music.play()
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", music_volume_db, fade)


func stop_music(fade := 0.8) -> void:
	_music_name = ""
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", -60.0, fade)
	tw.tween_callback(_music.stop)


## Car engine: on/off + 0..1 throttle/speed ratio. Real CC0 recordings (assets/audio/README.md);
## pitch range per recording: idle-ish loops climb further than ones recorded at high revs.
var _engine_id := ""
var _skid: AudioStreamPlayer
const PITCH := {"engine_loop": [0.75, 1.7], "engine_v8": [0.8, 2.0], "engine_super": [0.7, 1.35],
		"engine_rattle": [0.8, 1.8], "engine_jet": [0.85, 1.45], "heli_loop": [0.8, 2.4]}


## Tyre screech loop while drifting (volume follows speed).
func skid(on: bool, ratio := 1.0) -> void:
	if not on:
		if _skid.playing:
			_skid.stop()
		return
	if not _skid.playing:
		var s := _stream(SFX_DIR % "skid")
		if s == null:
			return
		(s as AudioStreamOggVorbis).loop = true
		_skid.stream = s
		_skid.play()
	_skid.volume_db = -16.0 + ratio * 10.0


func engine(on: bool, ratio := 0.0, id := "engine_loop") -> void:
	if not on:
		if _engine.playing:
			_engine.stop()
		return
	if id != _engine_id:   # car <-> helicopter
		_engine.stop()
		_engine_id = id
	if not _engine.playing:
		var s := _stream(SFX_DIR % id)
		if s == null:
			return
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		_engine.stream = s
		_engine.play()
	var pr: Array = PITCH.get(id, [0.8, 2.4])
	_engine.pitch_scale = lerpf(pr[0], pr[1], ratio)
	_engine.volume_db = -14.0 + ratio * 8.0
