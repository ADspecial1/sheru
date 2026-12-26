# Releasing Sheru: Crown of Blood on Google Play

## 1. One-time: create the upload key (you do this; never share the password)
```
keytool -genkeypair -v -keystore ~/sheru-upload.keystore -alias sheru -keyalg RSA -keysize 2048 -validity 10000
```
Keep `~/sheru-upload.keystore` and its password safe (back it up). Play App Signing holds the real app signing key.

## 2. Build the release bundle (.aab)
First: `python3 tools/setup_android.py --check` (Analytics, Crashlytics, Billing and Google login live in `android/build`, and reinstalling the Android template wipes them; run it without `--check` to put them back).
```
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=~/sheru-upload.keystore
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=sheru
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD='your password'
godot --headless --path . --export-release "Android Release" build/sheru-release.aab
```
Preset "Android Release": AAB, arm64-v8a + armeabi-v7a, debug/test tools excluded. Bump `version/code` (both presets) + `application/config/version` for every upload. v0.41.0 (`build/sheru_v0.41.1.aab`): the game files sit in the install-time asset pack (147 MB), the base module is about 35 MB for an arm64 phone, so the 200 MB base limit is far away. Check: `unzip -lv build/x.aab`. All arm64 libraries are 16 KB aligned, target API 36, min Android 10.

## 3. Before the first upload
- **AdMob**: create two ad units in the app `ca-app-pub-1488207695894612~5838536958`: *Rewarded* ("Rewarded bonuses") and *Interstitial* ("Between fights"). Put their IDs in `scripts/ads.gd` → `REAL_IDS` (release builds use them; debug builds always use Google test ads; never tap your own live ads).
- **app-ads.txt**: hosted at https://sheru-d1f30.web.app/app-ads.txt — set **https://sheru-d1f30.web.app** as the developer website in the Play listing, then AdMob verifies it.
- **Privacy policy**: https://sheru-d1f30.web.app/privacy.html (contact email filled in 2026-12-25; publish with `firebase deploy --only hosting`).
- **Google login**: Firebase → Project settings → Android app → the SHA-1 of the debug, upload and *Play app signing* keys are all registered (2026-12-26; found in Play Console → Protected with Play → Play Store protection → app signing). Deploy `firestore.rules` (players/{uid}).
- **Firebase**: Project settings → Integrations → Google Analytics → Enable (GA4 for the analytics SDK already in the app).

## 4. Play Console
1. Create app → name "Sheru: Crown of Blood", Game, Free, default language English (en-US).
2. Store listing: text from `docs/store_listing.md`, icon `docs/store/icon_512.png`, feature graphic `docs/store/feature_graphic_1024x500.png`, phone screenshots `docs/store/flagship/` (all 8, in order).
3. App content:
   - Privacy policy URL (above). Ads: **Yes, the app contains ads**.
   - Target audience: **13-15, 16-17, 18+** (not designed for children). Not in the Families programme.
   - Content rating (IARC questionnaire): category Game; violence: **cartoon/fantasy violence between animal characters, including guns and car hits; defeated gang enemies vanish in a puff; no blood or gore** (answer YES to weapons); no sexual content, no gambling, no drugs; users cannot interact or share info (Google sign-in is only a private save); no location sharing; digital purchases: **YES** (the ₹10 STARTER PACK, `shop.gd`; no random items). Re-check every answer against the final build before submitting.
   - Data safety: data collected and shared: **Device or other IDs** (advertising ID — advertising, analytics), **App activity / interactions** (analytics), **App info and performance: crash logs, diagnostics** (Crashlytics). Plus, only for players who sign in (optional): **Name, Email address, User IDs** and **App activity: other user-generated content (game progress)**, purpose *App functionality + Account management*, not shared. Encrypted in transit: Yes. Users can request deletion: Yes, in the app (menu → name → DELETE ACCOUNT + SAVE) and at https://sheru-d1f30.web.app/privacy.html#delete (put this URL in the *Delete account URL* field). Data is not sold.
   - Government apps / news / health: No.
4. **Testing (required for new personal accounts):** create a **Closed testing** track, add **at least 12 testers** (their Google account emails), upload the AAB, and keep it running for **14 days** with testers opted in. Then apply for production access.
5. Production release → upload the same/newer AAB → staged rollout (e.g. 20 %).

## 5. After launch
- Watch Crashlytics + the Control Panel ANALYTICS tab.
- Add stories / sponsor ads in the Control Panel (no app update needed).
