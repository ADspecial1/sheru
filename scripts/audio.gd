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
	return _play_on(_dialog, id, interrupt)


## Announcer channel (doesn't cut dialogue).
func announce(id: String) -> float:
	return _play_on(_ann, id, true)


func _play_on(p: AudioStreamPlayer, id: String, interrupt: bool) -> float:
	if not interrupt and p.playing:
		return 0.0
	var s := _stream(VO_DIR % id)
	if s == null:
		return 0.0
	p.stream = s
	p.play()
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


## Car engine: on/off + 0..1 throttle/speed ratio.
func engine(on: bool, ratio := 0.0) -> void:
	if not on:
		if _engine.playing:
			_engine.stop()
		return
	if not _engine.playing:
		var s := _stream(SFX_DIR % "engine_loop")
		if s == null:
			return
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		_engine.stream = s
		_engine.play()
	_engine.pitch_scale = 0.8 + ratio * 1.6
	_engine.volume_db = -14.0 + ratio * 8.0
