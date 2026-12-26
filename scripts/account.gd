extends Node
## Player profiles. Autoload "Account". Guests play as before; "Sign in with Google" (SheruLogin Android plugin) gives
## the player an own profile: an own save file on this phone + a copy in Firestore players/{uid}, so it follows him to a
## new phone. Plain REST like cloud.gd: Google ID token → Firebase Auth → Firestore (rules: only the owner reads / writes).
## Signing in / out happens in the menu only, so the open world never changes under the player.
## ponytail: newest = most play time, no merge. Two phones offline at once keep the longer-played one.

signal changed   # the menu redraws

const KEY := "AIzaSyDjctZqjZ8PnZj_k9epiNk9lO7-vVlUGJQ"   # Firebase app key: identifies the project, not a secret (it ships in every APK)
const WEB_CLIENT := "900280725358-l4bm6tbrg1v5hh3qdpdg2f6pvjm1cuvt.apps.googleusercontent.com"
const DOC := "https://firestore.googleapis.com/v1/projects/sheru-d1f30/databases/(default)/documents/players/"
const FILE := "user://account.cfg"
const PUSH_SECS := 300.0

var uid := ""
var player_name := ""
var busy := ""            # "" or what is going on ("SIGNING IN...")
var error := ""
var synced_at := 0        # unix time of the last good upload / download
var available := false    # Google sign-in exists on this device
var _refresh := ""
var _token := ""
var _token_end := 0.0
var _g: Object = null
var _dirty := false
var _push_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Engine.has_singleton("SheruLogin"):
		_g = Engine.get_singleton("SheruLogin")
		_g.connect("token", _on_google, CONNECT_DEFERRED)
		_g.connect("failed", _on_failed, CONNECT_DEFERRED)
	available = _g != null
	var cf := ConfigFile.new()
	if cf.load(FILE) == OK and Game.args()[0] == "--none":
		uid = cf.get_value("a", "uid", "")
		player_name = cf.get_value("a", "name", "")
		_refresh = cf.get_value("a", "refresh", "")
		synced_at = cf.get_value("a", "synced", 0)
	if "--demo=account" in Game.args():
		add_child(load("res://scripts/prod_check.gd").new())
	if uid != "":
		Game.use_profile(uid)
		_pull.call_deferred()


func signed_in() -> bool:
	return uid != ""


func sign_in() -> void:
	if busy != "" or signed_in() or _g == null:
		return
	_state("SIGNING IN...")
	_g.signIn(WEB_CLIENT)


func _on_failed(why: String) -> void:
	_state("", "" if why == "" else "Google sign-in did not work. Try again.")
	if why != "":
		print("[account] google: ", why)


func _on_google(id_token: String) -> void:
	var r: Dictionary = await _post("https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=" + KEY,
		{"postBody": "id_token=%s&providerId=google.com" % id_token, "requestUri": "http://localhost", "returnSecureToken": true})
	if not r.has("localId"):
		_state("", "Could not sign in. Check the internet and try again.")
		return
	await _enter(r)


## Signed in: open his profile (cloud copy if there is one; a first-timer brings his guest progress along).
func _enter(r: Dictionary) -> void:
	var id: String = r["localId"]
	_refresh = r["refreshToken"]
	_token = r["idToken"]
	_token_end = Time.get_unix_time_from_system() + float(r.get("expiresIn", 3600)) - 120.0
	var doc: Dictionary = await _http(DOC + id, HTTPClient.METHOD_GET)
	if not doc["code"] in [200, 404]:   # never guess "no save": that would overwrite his real one
		_token = ""
		_refresh = ""
		_state("", "Could not load your profile. Try again.")
		return
	uid = id
	player_name = str(r.get("displayName", "")).left(40)
	if player_name == "":
		player_name = "PLAYER"
	Game.use_profile(uid, doc["code"] == 404)
	if doc["code"] == 200:
		_take(doc["body"])
	else:
		await push()
	_store()
	Cloud.ga("login", {"method": "google"})
	_state("")


func sign_out() -> void:
	if busy != "" or not signed_in():
		return
	_state("SAVING...")
	await push()
	_leave()


func _leave() -> void:
	uid = ""
	player_name = ""
	_refresh = ""
	_token = ""
	synced_at = 0
	DirAccess.remove_absolute(FILE)
	if _g:
		_g.signOut()
	Game.use_profile("")
	_state("")


## Google Play rule: an app with accounts must delete them on request, from inside the app. The login first (it can refuse), then the cloud save.
func delete_account() -> void:
	if busy != "" or not signed_in():
		return
	_state("DELETING...")
	if not await _auth():
		_state("", "No connection. Nothing was deleted.")
		return
	var r: Dictionary = await _http("https://identitytoolkit.googleapis.com/v1/accounts:delete?key=" + KEY, HTTPClient.METHOD_POST, {"idToken": _token}, false)
	if r["code"] != 200:   # Google wants a fresh sign-in for this if the last one is old
		_state("", "Please sign out, sign in again, then delete. Nothing was deleted yet.")
		return
	for i in 3:   # the token still opens his document for up to an hour
		if (await _http(DOC + uid, HTTPClient.METHOD_DELETE))["code"] == 200:
			break
	Game.drop_profile(uid)
	Cloud.ga("account_deleted")
	_leave()


## Game.save_game calls this: something changed, upload soon.
func touch() -> void:
	_dirty = signed_in()


func _process(delta: float) -> void:
	if not _dirty:
		return
	_push_t += delta
	if _push_t > PUSH_SECS:
		push()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST] and _dirty:
		push()


func push() -> bool:
	if not signed_in() or not await _auth():
		return false
	_dirty = false
	_push_t = 0.0
	var f := {"name": {"stringValue": player_name}, "save": {"stringValue": Game.export_save()},
		"play": {"integerValue": str(Game.play_s)}, "ver": {"stringValue": str(ProjectSettings.get_setting("application/config/version", "")).left(12)}}
	var r: Dictionary = await _http(DOC + uid, HTTPClient.METHOD_PATCH, {"fields": f})
	if r["code"] != 200:
		_dirty = true
		print("[account] save upload failed %d" % r["code"])
		return false
	synced_at = int(Time.get_unix_time_from_system())
	_store()
	changed.emit()
	return true


## App start: another phone may have played further.
func _pull() -> void:
	if not await _auth():
		return
	var d: Dictionary = await _http(DOC + uid, HTTPClient.METHOD_GET)
	if d["code"] == 200:
		_take(d["body"])


func _take(doc: Dictionary) -> void:
	var play := int(doc.get("fields", {}).get("play", {}).get("integerValue", "0"))
	var cur := get_tree().current_scene
	if play > Game.play_s and (cur == null or not cur.name in ["Freeroam", "Fight"]):   # never swap the save under a running game
		if Game.import_save(str(doc["fields"].get("save", {}).get("stringValue", ""))):
			print("[account] cloud save loaded, play %d s" % play)
	synced_at = int(Time.get_unix_time_from_system())
	_store()
	changed.emit()


func _store() -> void:
	var cf := ConfigFile.new()
	for k in [["uid", uid], ["name", player_name], ["refresh", _refresh], ["synced", synced_at]]:
		cf.set_value("a", k[0], k[1])
	cf.save(FILE)


## A fresh Firebase token (they last an hour).
func _auth() -> bool:
	if _token != "" and Time.get_unix_time_from_system() < _token_end:
		return true
	if _refresh == "":
		return false
	var r: Dictionary = await _post("https://securetoken.googleapis.com/v1/token?key=" + KEY, {"grant_type": "refresh_token", "refresh_token": _refresh})
	if not r.has("id_token"):
		return false
	_token = r["id_token"]
	_refresh = r.get("refresh_token", _refresh)
	_token_end = Time.get_unix_time_from_system() + float(r.get("expires_in", 3600)) - 120.0
	return true


func _post(url: String, body: Dictionary) -> Dictionary:
	return (await _http(url, HTTPClient.METHOD_POST, body, false))["body"]


func _http(url: String, method: int, body = null, auth := true) -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = 15.0
	add_child(h)
	var head := ["Content-Type: application/json"]
	if auth:
		head.append("Authorization: Bearer " + _token)
	if h.request(_url(url), head, method, "" if body == null else JSON.stringify(body)) != OK:
		h.queue_free()
		return {"code": 0, "body": {}}
	var r: Array = await h.request_completed
	h.queue_free()
	var d = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8()) if r[0] == HTTPRequest.RESULT_SUCCESS else null
	return {"code": r[1], "body": d if d is Dictionary else {}}


## Tests talk to the Firebase emulators on this computer (`--emulator`), never to the real project.
func _url(u: String) -> String:
	if not "--emulator" in Game.args():
		return u
	return u.replace("https://firestore.googleapis.com", "http://127.0.0.1:8080") \
		.replace("https://identitytoolkit.googleapis.com", "http://127.0.0.1:9099/identitytoolkit.googleapis.com") \
		.replace("https://securetoken.googleapis.com", "http://127.0.0.1:9099/securetoken.googleapis.com")


func _state(b: String, e := "") -> void:
	busy = b
	error = e
	changed.emit()
