extends Node
## Google AdMob via the Poing Studios plugin (addons/admob, MIT). Autoload "Ads".
## Android only; elsewhere it's a no-op (rewarded just grants the reward, so desktop tests still work).
## Placement rules (player-friendly): rewarded = opt-in "2x reward" on the fight win screen;
## interstitial = timed ad break: first after first_ad seconds of play, then every ad_every seconds (owner's rule,
## 2026-12-10). It only fires at a safe moment: open world asks `due()` and shows a 2 s "AD BREAK" notice first
## (no mission, not driving fast, not wanted); Fight Mode shows it between fights. Never mid-action (AdMob policy).
## Until the user's own AdMob IDs are filled in, Google's TEST ids are used (test ads, no earnings).

## Defaults; the Control Panel (Firestore config/ads, via Cloud.ad_config) overrides them live, no new build needed.
var enabled := true         # interstitial ad breaks on/off (rewarded stays: it's opt-in)
var first_ad := 60.0        # seconds of play before the first ad break
var ad_every := 600.0       # then one every N seconds
var max_per_session := 0    # cap per app session, 0 = no cap
## Real ids (user's AdMob account, app id is in project.godot [admob]) are used ONLY in release builds;
## debug/test builds always use Google's test ids so the owner never clicks his own live ads (AdMob bans for that).
const TEST_IDS := {
	"rewarded": "ca-app-pub-3940256099942544/5354046379",   # Google test: rewarded interstitial
	"interstitial": "ca-app-pub-3940256099942544/1033173712",
}
const REAL_IDS := {
	"rewarded": "ca-app-pub-1488207695894612/3970921513",      # "Win 2x Paisa" (format: Rewarded interstitial)
	"interstitial": "ca-app-pub-1488207695894612/6134050421",  # "Between Fights" (format: Interstitial)
}
var IDS := TEST_IDS


var inited := false
var _rewarded = null
var _interstitial = null
var _play := 0.0           # seconds played this session (not counting ad time: the tree keeps running, fine)
var _next_ad := 60.0
var _shown := 0             # ad breaks this session
var _last_ad := -1.0        # play time of the last ad break


func _ready() -> void:
	if not OS.is_debug_build() and REAL_IDS["rewarded"] != "" and REAL_IDS["interstitial"] != "":
		IDS = REAL_IDS
	print("[Ads] available=%s real=%s" % [_available(), IDS == REAL_IDS])
	Cloud.updated.connect(_apply_config)
	_apply_config()
	if not _available():
		return
	_consent()


func _apply_config() -> void:
	var c: Dictionary = Cloud.ad_config
	enabled = bool(c.get("enabled", true))
	first_ad = clampf(float(c.get("first_sec", 60)), 30.0, 3600.0)       # floor: AdMob dislikes ads at launch
	ad_every = clampf(float(c.get("every_min", 10)) * 60.0, 120.0, 7200.0)  # floor 2 min: policy + player sanity
	max_per_session = maxi(0, int(c.get("max_per_session", 0)))
	_next_ad = first_ad if _last_ad < 0.0 else _last_ad + ad_every
	print("[Ads] config enabled=%s first=%.0fs every=%.0fs max=%d" % [enabled, first_ad, ad_every, max_per_session])


func _available() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton("PoingGodotAdMob")


# ---------------------------------------------------------------- consent (UMP) → init → preload
func _consent() -> void:
	var ump := UserMessagingPlatform.consent_information
	ump.update(ConsentRequestParameters.new(), func() -> void:
		if ump.get_is_consent_form_available():
			UserMessagingPlatform.load_consent_form(func(form: ConsentForm) -> void:
				if ump.get_consent_status() == ump.ConsentStatus.REQUIRED:
					form.show(func(_e) -> void: _init_ads())
				else:
					_init_ads(),
				func(_e) -> void: _init_ads())
		else:
			_init_ads(),
		func(_e) -> void: _init_ads())


func _init_ads() -> void:
	var done := OnInitializationCompleteListener.new()
	done.on_initialization_complete = func(_s) -> void:
		inited = true
		print("[Ads] initialized")
		_load_rewarded()
		_load_interstitial()
	var rc := RequestConfiguration.new()   # game is rated 13+: teen-safe ads only, not child-directed
	rc.max_ad_content_rating = RequestConfiguration.MAX_AD_CONTENT_RATING_T
	rc.tag_for_child_directed_treatment = RequestConfiguration.TagForChildDirectedTreatment.FALSE
	MobileAds.set_request_configuration(rc)
	MobileAds.initialize(done)


func _load_rewarded() -> void:
	var cb := RewardedInterstitialAdLoadCallback.new()
	cb.on_ad_loaded = func(ad) -> void:
		print("[Ads] rewarded loaded")
		_rewarded = ad
		var fs := FullScreenContentCallback.new()
		fs.on_ad_dismissed_full_screen_content = func() -> void: _drop_rewarded()
		fs.on_ad_impression = func() -> void: Cloud.track("rw_imp")
		fs.on_ad_clicked = func() -> void: Cloud.track("rw_click")
		fs.on_ad_failed_to_show_full_screen_content = func(_e) -> void: _drop_rewarded()
		ad.full_screen_content_callback = fs
	cb.on_ad_failed_to_load = func(e) -> void:
		print("[Ads] rewarded failed: %s" % e.message)
		get_tree().create_timer(30.0).timeout.connect(_load_rewarded)
	RewardedInterstitialAdLoader.new().load(IDS["rewarded"], AdRequest.new(), cb)


func _drop_rewarded() -> void:
	if _rewarded:
		_rewarded.destroy()
	_rewarded = null
	_load_rewarded()


func _load_interstitial() -> void:
	var cb := InterstitialAdLoadCallback.new()
	cb.on_ad_loaded = func(ad) -> void:
		print("[Ads] interstitial loaded")
		_interstitial = ad
		var fs := FullScreenContentCallback.new()
		fs.on_ad_dismissed_full_screen_content = func() -> void: _drop_interstitial()
		fs.on_ad_impression = func() -> void: Cloud.track("in_imp")
		fs.on_ad_clicked = func() -> void: Cloud.track("in_click")
		fs.on_ad_failed_to_show_full_screen_content = func(_e) -> void: _drop_interstitial()
		ad.full_screen_content_callback = fs
	cb.on_ad_failed_to_load = func(_e) -> void:
		get_tree().create_timer(30.0).timeout.connect(_load_interstitial)
	InterstitialAdLoader.new().load(IDS["interstitial"], AdRequest.new(), cb)


func _drop_interstitial() -> void:
	if _interstitial:
		_interstitial.destroy()
	_interstitial = null
	_load_interstitial()


# ---------------------------------------------------------------- game API
## True when an opt-in rewarded ad can be offered (always true off-Android, for testing).
func rewarded_ready() -> bool:
	return _rewarded != null or not _available()


## Show a rewarded ad; `on_reward` runs only if the player watched it to the end.
func show_rewarded(on_reward: Callable) -> void:
	if not _available():
		on_reward.call()
		return
	if _rewarded == null:
		return
	var l := OnUserEarnedRewardListener.new()
	l.on_user_earned_reward = func(_item) -> void: on_reward.call_deferred()
	_rewarded.show(l)
	Cloud.track("rewarded")


func _process(delta: float) -> void:
	_play += delta


## True when a timed ad break is owed (and an ad is loaded, or off-Android for tests).
func due() -> bool:
	return enabled and _play >= _next_ad and (max_per_session == 0 or _shown < max_per_session) \
		and (_interstitial != null or not _available())


## Show the owed ad break now (callers check due() at a safe moment first).
func ad_break() -> void:
	if not due():
		return
	_last_ad = _play
	_shown += 1
	_next_ad = _play + ad_every
	Cloud.track("interstitial")
	if not _available():
		print("[Ads] ad break at %.0f s (desktop: no ad)" % _play)
		return
	_interstitial.show()


## Fight Mode: a fight ended and the player moves on; a safe moment for an owed ad break.
func fight_break() -> void:
	ad_break()
