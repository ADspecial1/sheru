extends Node
## Cloud content from the Sheru Control Panel (Firebase project sheru-d1f30, Firestore, public read).
##   stories/{id}: {title, published: bool, order: int, json: "<story pack JSON>"}   (format: stories/README.md)
##   ads/{id}:     {sponsor, active: bool, image: "<base64 JPEG 1024x512>", start, end: "YYYY-MM-DD"}
## Plain Firestore REST (no SDK, no key). Last good copy is cached in user:// so it works offline.
##   ad_stats/{ad}_{date}: {ad, date, views}: impressions the game adds (rules: +1..50 per write).
## ponytail: client-side counts are trust-based (rules cap the damage); move to a Cloud Function for audited billing.

signal updated

const BASE := "https://firestore.googleapis.com/v1/projects/sheru-d1f30/databases/(default)/documents/"
const CACHE := "user://cloud_cache.json"

var stories: Array = []      # [{id, title, pack: Dictionary}], built-in first
var ads: Array = []          # [{id, sponsor, texture: ImageTexture}]
var _raw := {"stories": [], "ads": [], "config": []}
var ad_config := {}          # config/ads from the panel: {enabled, first_sec, every_min, max_per_session}
var _views := {}             # ad id -> impressions not sent yet
var _clicks := {}            # ad id -> billboard taps not sent yet
## Game metrics: metrics/{UTC date} counters (panel ANALYTICS tab). Keep in sync with firestore.rules.
const METRICS := ["sessions", "dau", "new_players", "playtime_min", "story_starts", "story_done", "missions", "gang_fights", "gangs_beaten", "arrests", "cars_bought", "rewarded", "interstitial", "fights", "zara_level", "zara_gifts", "zara_dates", "test_drives", "hidden_found", "turfs_won", "turfs_lost", "paint_unlocks", "jobs_started", "jobs_done", "biz_bought", "rich_rank_up", "rw_imp", "rw_click", "in_imp", "in_click"]
var _metrics := {}
## Google Analytics 4. Android: native Firebase Analytics SDK via the SheruAnalytics plugin
## (android/build/src/main/java/com/godot/game/SheruAnalytics.java); it adds sessions, first_open, engagement,
## device/country and AdMob ad_impression revenue by itself. Shows in Firebase → Analytics and GA4 (Android stream).
## Desktop/other: Measurement Protocol to the web stream, only if GA_SECRET is set (GA4 Admin → Data streams →
## G-YMH6SR38HP → Measurement Protocol API secrets). Empty = desktop GA off (Firestore counters still work).
const GA_ID := "G-YMH6SR38HP"
const GA_SECRET := ""
var _fa: Object = null       # SheruAnalytics singleton (Android only)
var _screen := ""
var _ga: Array = []          # queued GA4 events, sent with the minute flush
var _ga_session := 0
var _play_t := 0.0
var _flush_t := 0.0
var _live_t := 145.0          # heartbeat soon after start, then every 60 s
var _device := ""            # random id (user://device.cfg), only for the "online now" count


func _ready() -> void:
	if Engine.has_singleton("SheruAnalytics"):
		_fa = Engine.get_singleton("SheruAnalytics")
		_fa.setUserProperty("app_version", str(ProjectSettings.get_setting("application/config/version", "")))
	print("[Cloud] firebase analytics=%s" % (_fa != null))
	_add_builtin()
	var t := Timer.new()   # pick up panel changes while playing
	t.wait_time = 300.0
	t.autostart = true
	t.timeout.connect(refresh)
	add_child(t)
	_session()
	var f := FileAccess.open(CACHE, FileAccess.READ)
	if f:
		var cached = JSON.parse_string(f.get_as_text())
		if cached is Dictionary:
			_raw = cached
			_apply()
	refresh()


func refresh() -> void:
	for col in ["stories", "ads", "config"]:
		var http := HTTPRequest.new()
		add_child(http)
		http.request_completed.connect(func(result, code, _h, body):
			http.queue_free()
			if result != HTTPRequest.RESULT_SUCCESS or code != 200:
				print("[Cloud] %s fetch failed (%d/%d)" % [col, result, code])
				return
			var d = JSON.parse_string(body.get_string_from_utf8())
			_raw[col] = d.get("documents", []) if d is Dictionary else []
			print("[Cloud] %s: %d docs" % [col, _raw[col].size()])
			_apply()
			var w := FileAccess.open(CACHE, FileAccess.WRITE)
			if w:
				w.store_string(JSON.stringify(_raw)))
		http.request(BASE + col + "?pageSize=100")


## Count a game event for today (name must be in METRICS).
func track(event: String, n := 1) -> void:
	_metrics[event] = _metrics.get(event, 0) + n
	if event != "playtime_min":
		ga(event, {"count": n})


## Queue a GA4 event (snake_case name, ≤ 40 chars).
## session_start / first_open / user_engagement are automatic (and reserved) in the native SDK: MP only.
func ga(event: String, params := {}) -> void:
	var p: Dictionary = params.duplicate()
	p["screen"] = _screen if _screen != "" else "boot"
	if _fa:
		if not event in ["session_start", "first_open", "user_engagement"]:
			_fa.logEvent(event, p)
		return
	if GA_SECRET == "" or _ga.size() > 100:
		return
	p["session_id"] = str(_ga_session)
	if not p.has("engagement_time_msec"):
		p["engagement_time_msec"] = 100
	_ga.append({"name": event, "params": p})


func _ga_send() -> void:
	if _ga.is_empty() or _device == "":
		return
	var body := {"client_id": _device, "user_properties": {"app_version": {"value": str(ProjectSettings.get_setting("application/config/version", ""))}},
		"events": _ga.slice(0, 25)}
	_ga = _ga.slice(25)
	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(_r, _c, _h, _b): http.queue_free())
	http.request("https://www.google-analytics.com/mp/collect?measurement_id=%s&api_secret=%s" % [GA_ID, GA_SECRET],
		["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))


func _session() -> void:
	_ga_session = int(Time.get_unix_time_from_system())
	var cf := ConfigFile.new()
	cf.load("user://device.cfg")
	var today := Time.get_date_string_from_system(true)
	track("sessions")
	if not cf.get_value("d", "seen", false):
		track("new_players")
	if cf.get_value("d", "last_day", "") != today:
		track("dau")
	_device = cf.get_value("d", "id", "")
	if _device == "":
		_device = "%08x%08x" % [randi(), randi()]
		cf.set_value("d", "id", _device)
	ga("session_start")
	if not cf.get_value("d", "seen", false):
		ga("first_open")
	cf.set_value("d", "seen", true)
	cf.set_value("d", "last_day", today)
	cf.save("user://device.cfg")


func click(ad_id: String) -> void:
	_clicks[ad_id] = _clicks.get(ad_id, 0) + 1
	_flush_t = 300.0   # send soon


## One sponsor impression (freeroam calls this when an ad billboard is on screen and near).
func view(ad_id: String) -> void:
	_views[ad_id] = _views.get(ad_id, 0) + 1


func _process(delta: float) -> void:
	var cur := get_tree().current_scene
	if cur and String(cur.name) != _screen:   # GA4 screen_view per screen (menu, fight, freeroam…)
		_screen = String(cur.name)
		if _fa:
			_fa.setScreen(_screen)
		else:
			ga("screen_view", {"screen_name": _screen})
	_live_t += delta
	if _live_t >= 150.0:   # panel: "online" = seen in the last 3 min; Firestore free tier = 20k writes a day for everybody
		_live_t = 0.0
		_heartbeat()
		ga("user_engagement", {"engagement_time_msec": 150000})   # keeps the player "active" in GA4 Realtime
		_ga_send()
	_flush_t += delta
	_play_t += delta
	if _play_t >= 60.0:
		_play_t -= 60.0
		track("playtime_min")
	if _flush_t < 300.0 or (_views.is_empty() and _clicks.is_empty() and _metrics.is_empty()):
		return
	_flush_t = 0.0
	if Game.args()[0] != "--none":   # a test run is not a player
		_views.clear()
		_clicks.clear()
		_metrics.clear()
		return
	var date := Time.get_date_string_from_system(true)
	var writes := []
	var ids := _views.keys()
	for id in _clicks:
		if not id in ids:
			ids.append(id)
	for id in ids:
		var path := "projects/sheru-d1f30/databases/(default)/documents/ad_stats/%s_%s" % [id, date]
		var tr := []
		for f in [["views", _views], ["clicks", _clicks]]:
			if f[1].has(id):
				tr.append({"fieldPath": f[0], "increment": {"integerValue": str(mini(f[1][id], 50))}})
		writes.append({"update": {"name": path, "fields": {"ad": {"stringValue": id}, "date": {"stringValue": date}}},
			"updateMask": {"fieldPaths": ["ad", "date"]}, "updateTransforms": tr})
	for coll in ["metrics", "ad_metrics"]:   # Google-ad counters (rw_*, in_*) live in their own doc
		var mt := []
		for k in _metrics:
			if not k in METRICS:   # only in Google Analytics: one unknown name makes the rules refuse the whole batch
				continue
			if (coll == "ad_metrics") == (k.begins_with("rw_") or k.begins_with("in_")):
				mt.append({"fieldPath": k, "increment": {"integerValue": str(mini(_metrics[k], 50))}})
		if not mt.is_empty():
			writes.append({"update": {"name": "projects/sheru-d1f30/databases/(default)/documents/%s/%s" % [coll, date],
				"fields": {"date": {"stringValue": date}}}, "updateMask": {"fieldPaths": ["date"]}, "updateTransforms": mt})
	_views.clear()
	_clicks.clear()
	_metrics.clear()
	if writes.is_empty():
		return
	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(_r, code, _h, body):
		http.queue_free()
		if code != 200:
			print("[Cloud] stats write failed %d %s" % [code, body.get_string_from_utf8().left(200)]))
	http.request(BASE.trim_suffix("documents/") + "documents:commit", ["Content-Type: application/json"],
		HTTPClient.METHOD_POST, JSON.stringify({"writes": writes}))


## Realtime: live/<device> = {screen, ver, t: server time}. The panel counts docs with t in the last 3 minutes.
func _heartbeat() -> void:
	if Game.args()[0] != "--none":
		return
	var cur := get_tree().current_scene
	var w := {"update": {"name": "projects/sheru-d1f30/databases/(default)/documents/live/" + _device,
		"fields": {"screen": {"stringValue": String(cur.name).left(20) if cur else "boot"},
			"ver": {"stringValue": str(ProjectSettings.get_setting("application/config/version", "")).left(12)}}},
		"updateTransforms": [{"fieldPath": "t", "setToServerValue": "REQUEST_TIME"}]}
	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(func(_r, code, _h, body):
		http.queue_free()
		if code != 200:
			print("[Cloud] live write failed %d %s" % [code, body.get_string_from_utf8().left(200)]))
	http.request(BASE.trim_suffix("documents/") + "documents:commit", ["Content-Type: application/json"],
		HTTPClient.METHOD_POST, JSON.stringify({"writes": [w]}))


static func _field(doc: Dictionary, key: String, def = null):
	var f: Dictionary = doc.get("fields", {}).get(key, {})
	for k in ["stringValue", "booleanValue", "integerValue", "doubleValue"]:
		if f.has(k):
			return int(f[k]) if k == "integerValue" else f[k]
	return def


func _add_builtin() -> void:   # every stories/*.json ships with the game (sample.json first)
	stories = []
	var files := Array(DirAccess.get_files_at("res://stories")).filter(func(f): return f.ends_with(".json"))
	files.sort()
	files.erase("sample.json")
	files.push_front("sample.json")
	for i in files.size():
		var pack = JSON.parse_string(FileAccess.get_file_as_string("res://stories/" + files[i]))
		if pack is Dictionary:
			var id: String = "builtin_sample" if files[i] == "sample.json" else "builtin_" + files[i].get_basename()
			stories.append({"id": id, "title": pack.get("title", "Story"), "pack": pack, "order": -10 + i})


func _apply() -> void:
	var l := stories.filter(func(s): return s["id"].begins_with("builtin_"))
	for doc in _raw["stories"]:
		if not _field(doc, "published", false):
			continue
		var pack = JSON.parse_string(str(_field(doc, "json", "")))
		if pack is Dictionary and pack.get("missions", []) is Array:
			l.append({"id": str(doc["name"]).get_file(), "title": str(_field(doc, "title", pack.get("title", "Story"))),
				"pack": pack, "order": _field(doc, "order", 0)})
	l.sort_custom(func(a, b): return a["order"] < b["order"])
	stories = l
	var today := Time.get_date_string_from_system()
	ads = []
	for doc in _raw["ads"]:
		var s := str(_field(doc, "start", ""))
		var e := str(_field(doc, "end", ""))
		if not _field(doc, "active", false) or (s != "" and today < s) or (e != "" and today > e):
			continue
		var img := Image.new()
		if img.load_jpg_from_buffer(Marshalls.base64_to_raw(str(_field(doc, "image", "")))) != OK:
			continue
		img.generate_mipmaps()
		ads.append({"id": str(doc["name"]).get_file(), "sponsor": _field(doc, "sponsor", ""), "link": str(_field(doc, "link", "")),
			"texture": ImageTexture.create_from_image(img)})
	for doc in _raw.get("config", []):
		if str(doc.get("name", "")).get_file() == "ads":
			ad_config = {}
			for k in ["enabled", "first_sec", "every_min", "max_per_session"]:
				if doc.get("fields", {}).has(k):
					ad_config[k] = _field(doc, k, null)
	updated.emit()
