extends SceneTree
## Regression: game sound must stop when the phone app goes to the background (tester 2026-12-14).
## Run: godot --headless --audio-driver Dummy --path . -s res://tools/checks/bg_audio_check.gd   → prints PASS / FAIL


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var audio := root.get_node("Audio")
	var game := root.get_node("Game")
	game.settings["sound"] = true
	AudioServer.set_bus_mute(0, false)
	audio.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var muted := AudioServer.is_bus_mute(0)
	audio.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	var back := not AudioServer.is_bus_mute(0)
	game.settings["sound"] = false   # sound OFF in settings must stay off after resume
	audio.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	var respects := AudioServer.is_bus_mute(0)
	game.settings["sound"] = true
	AudioServer.set_bus_mute(0, false)
	print("bg_audio_check %s (muted on pause %s, back on resume %s, setting respected %s)" % ["PASS" if muted and back and respects else "FAIL", muted, back, respects])
	quit(0 if muted and back and respects else 1)
