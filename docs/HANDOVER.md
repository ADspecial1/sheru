# HANDOVER — Sheru: Crown of Blood (updated 2026-12-09, late)

Read this first, then `docs/PLAN.md` (§0 protocol + the full log at the bottom, newest last).
Game: Godot 4.7.2 mobile (Android), teen 13+, original IP. Owner's own personal Play account.
**All work is uncommitted** in git (only "first commit" + v0.5.1 exist). Commit only when the owner asks.

---------------------------------------------------------------------------------------------------
## 1. Where we are (v0.27.0, code 41 — installed on the owner's phone)

| Area | State | Notes |
|---|---|---|
| Open world (5 islands ≈ 7.5 km²) | ✅ done | city + Singh Mansion palace, beach, gardens, Golden Island, Pine Hills, Sand Fort, Harbour City, 4 bridges |
| Helicopter | ✅ v0.26.0 | SHERU ONE on the mansion roof helipad (`heli.gd`), UP/DOWN buttons, `--demo=heli` |
| Hero cars | ✅ v0.28.0 | Owner's 10 concept cars (`art/cars_concept/`) as models + garage cards; jet-car BHOOT hover-jumps on nitro |
| Driving | ✅ done | 14 named cars + 12 Kenney traffic kinds, nitro, drift combo, paint shop (12 skins, 3 premium by ad), hidden cars |
| Street life | ✅ done | 3 gangs, police on foot + cars, WANTED stars, lockup (bail by ad), turf wars + hideouts |
| Life sim / money | ✅ done | saved cash, jobs (taxi/delivery/race/wanted thug), 8 businesses + offline income, Rich List |
| Storyline (open world) | ✅ 7 chapters | marker-based, voiced; Act 1 (5 family missions) before it |
| Zara | ✅ done | own model, dil meter, gifts, 5 date types, beach + hills chapters |
| Fight Mode | ✅ 2 chapters | Ch1 (6 stages, ends at Vikrant) + **Ch2 "The Real Enemy"** (6 stages: panthers, Bhairav, raiders, Shamsher, ambush, **Meera Devi** final) |
| UI | ✅ overhaul done | computed HUD, pills, speedometer, garage + Empire screens, big map, pause/settings, English |
| Voices | ✅ English | Owner (2026-12-10): keep the earlier **English** voices, no new voice generation. Hindi re-record stopped; English set restored |
| Monetisation | 🟡 | Ad break after 1 min then every 10 min (idle moments only); AdMob impressions/clicks → panel CTR. |
| AdMob ids | 🟡 | AdMob live with TEST ids; rewarded + interstitial placements; real unit ids needed |
| Online | ✅ | Firebase `sheru-d1f30`: stories, sponsor ads + views/clicks, analytics counters, Control Panel |
| Website / SEO | ✅ | https://sheru-d1f30.web.app (landing page, sitemap, robots, app-ads.txt), panel at /admin/ |
| Play Store | 🟡 launch kit ready | AAB preset tested; listing, icon, feature graphic, captioned screenshots; needs owner items below |
| Performance (Redmi, Mali-G57) | ✅ playable | ~30 FPS city (dynamic 3D scale), ~40 regions; batcher + vis ranges |

**Execution level overall:** content-complete prototype, ~85 % to a first public release. Blockers are owner-side
(keys/ids/testers) + the Hindi voice regen + Fight Mode chapter 2.

---------------------------------------------------------------------------------------------------
## 2. Blocked on the owner
1. **Upload key**: `keytool -genkeypair -v -keystore ~/sheru-upload.keystore -alias sheru -keyalg RSA -keysize 2048 -validity 10000`
2. **AdMob**: plain *Rewarded* + *Interstitial* unit ids → `scripts/ads.gd` `REAL_IDS` (release builds only).
3. **Contact email** → `docs/privacy.html` (CONTACT_EMAIL) → copy to `site/privacy.html`, deploy, add to sitemap.
4. **12 testers × 14 days** closed test (new personal account rule). Steps: `docs/RELEASE.md`.
5. **GA4 API secret**: GA4 Admin → Data streams → web stream G-YMH6SR38HP → Measurement Protocol API secrets → Create → paste into `scripts/cloud.gd` `GA_SECRET`. Optional: Search Console verification tag; custom domain.

---------------------------------------------------------------------------------------------------
## 3. Code map (scripts/)
- `game.gd` (autoload Game): save/load (ConfigFile `user://save.cfg`), settings, dynamic resolution, `args()` (+ debug file).
- `audio.gd` (Audio): sfx pool, voice + announcer channels, music/engine on a ducking "Bed" bus, phone TTS fallback.
- `ads.gd` (Ads), `cloud.gd` (Cloud: Firestore REST stories/ads/metrics/ad_stats).
- Open world: `freeroam.gd` (scene root, city, Act 1, demos), `palace.gd`, `coast.gd` (islands, beaches, gardens,
  bridges, regions, sea shader), `street.gd` (gangs, police, lockup), `turf.gd`, `zara.gd`, `jobs.gd`, `life.gd`,
  `story_runner.gd` (chapters/markers/steps), `batcher.gd`, `car.gd`, `player.gd`, `camera_rig.gd`.
- UI: `ui_kit.gd`, `hud.gd`, `garage_ui.gd`, `life_ui.gd`, `menu_ui.gd`; Fight Mode: `fight.gd`, `fight_hud.gd`,
  `fighter.gd`, `campaign.gd`, `interlude_ui.gd`, `versus_ui.gd`, `cutscene*.gd`.
- Content: `stories/*.json` (built-in chapters, format in `stories/README.md`), `assets/audio/vo/*.ogg`.
- Tools: `tools/make_troops.py`, `bake_character.py`, `build_fighter.py`, `add_money_clips.py` (characters),
  `make_cars.py`, `make_hypercar.py`, `import_kenney_cars.py`, `car_thumbs.gd`, `gen_voices_parler.py` (+ `vo_english.py`),
  `firebase_setup.sh`. Site: `site/` (Firebase Hosting public), panel `site/admin/index.html`.

## 4. Build / test / install (Mac)
- Parse check: `godot --headless --path . --quit-after 60 -- --screen=freeroam`
- New assets: `godot --headless --path . --import`
- Autoplay tests: `godot --path . --write-movie OUT/x/f.png --fixed-fps 10 --quit-after N -- --screen=freeroam --auto --demo=<name>`
  (demos: palace street pack chase cars zara turf coast regions isle2 life campaign [--late] garage ui hero perf perfspot --at=x,z …).
  Back up the Mac save first (`~/Library/Application Support/Godot/app_userdata/Sheru- Khoon Ka Taaj/save.cfg`).
- APK: `godot --headless --path . --export-debug "Android" build/sheru.apk` (bump version/code + name in both presets
  and `application/config/version`).
- Phone install (Redmi; streamed install hangs): `adb push build/sheru.apk /data/local/tmp/` → `adb shell pm install -r …`
  (owner may need to tap Install). Launch: `adb shell monkey -p com.sherugame.khoonkataaj -c android.intent.category.LAUNCHER 1`.
- Phone tests without touch: `adb shell "run-as com.sherugame.khoonkataaj sh -c 'echo <args> > files/debug_args.txt'"`.
- Release AAB: `docs/RELEASE.md` (env vars GODOT_ANDROID_KEYSTORE_RELEASE_*).
- Voices: `~/Tools/parler-venv/bin/python tools/gen_voices_parler.py [--en] [keys…]` (~1 min/line on MPS).

## 5. Plan (next, in order)
1. ✅ Bridges fixed (2 cm ground lip at the bridge ends; `--demo=bridge` drives all three end to end).
2. ✅ Voices: English kept (owner, 2026-12-10). Helicopter added, v0.26.0 installed.
3. ✅ Fight Mode Chapter 2 built (stages 7-12 in `campaign.gd`, arenas harbour_night / fort_desert / pine_forest /
   throne_room in `arena.gd`, new models `panther` + `meera` via `make_troops.py`, portraits). Test on the phone.
4. Next ideas: Chapter 3 (black-sail ship tease), online leaderboards, promo video, in-app review; launch items (owner).

## 6. Gotchas
- Godot: untyped `:=` on Variant fails to parse (use explicit types); `class_name` needs an editor scan → use `preload`.
- Imported PNG drawn white in some 2D draws → convert to `ImageTexture` (`garage_ui._thumb`).
- Two ground planes at the same height flicker (z-fighting) → keep 2 cm apart.
- zsh does not word-split `$var` (use `for a b in …` or arrays).
- Never put real AdMob ids in debug builds; never tap own live ads. Never type the owner's passwords.
- Assets: CC0 only (Kenney, Quaternius, Poly Haven); no real car brands; original characters/names.
