# Releasing Sheru: Crown of Blood on Google Play

## 1. One-time: create the upload key (you do this; never share the password)
```
keytool -genkeypair -v -keystore ~/sheru-upload.keystore -alias sheru -keyalg RSA -keysize 2048 -validity 10000
```
Keep `~/sheru-upload.keystore` and its password safe (back it up). Play App Signing holds the real app signing key.

## 2. Build the release bundle (.aab)
```
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=~/sheru-upload.keystore
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=sheru
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD='your password'
godot --headless --path . --export-release "Android Release" build/sheru-release.aab
```
Preset "Android Release": AAB, arm64-v8a + armeabi-v7a, debug/test tools excluded. Bump `version/code` (both presets) + `application/config/version` for every upload. Tested: builds a ~114 MB AAB.

## 3. Before the first upload
- **AdMob**: create two ad units in the app `ca-app-pub-1488207695894612~5838536958`: *Rewarded* ("Rewarded bonuses") and *Interstitial* ("Between fights"). Put their IDs in `scripts/ads.gd` → `REAL_IDS` (release builds use them; debug builds always use Google test ads; never tap your own live ads).
- **app-ads.txt**: hosted at https://sheru-d1f30.web.app/app-ads.txt — set **https://sheru-d1f30.web.app** as the developer website in the Play listing, then AdMob verifies it.
- **Privacy policy**: https://sheru-d1f30.web.app/privacy.html (replace CONTACT_EMAIL, redeploy with `firebase deploy --only hosting`).
- **Firebase**: Project settings → Integrations → Google Analytics → Enable (GA4 for the analytics SDK already in the app).

## 4. Play Console
1. Create app → name "Sheru: Crown of Blood", Game, Free, default language English (en-US).
2. Store listing: text from `docs/store_listing.md`, icon `docs/store/icon_512.png`, feature graphic `docs/store/feature_graphic_1024x500.png`, phone screenshots `docs/store/screenshots/` (at least 2; use 4-8).
3. App content:
   - Privacy policy URL (above). Ads: **Yes, the app contains ads**.
   - Target audience: **13-15, 16-17, 18+** (not designed for children). Not in the Families programme.
   - Content rating (IARC questionnaire): category Game; violence: **cartoon/fantasy violence between animal characters, including guns and car hits; defeated gang enemies vanish in a puff; no blood or gore** (answer YES to weapons); no sexual content, no gambling, no drugs; users cannot interact or share info; no location sharing; digital purchases: **YES** (the ₹10 STARTER PACK, `shop.gd`; no random items). Re-check every answer against the final build before submitting.
   - Data safety: data collected and shared: **Device or other IDs** (advertising ID — advertising, analytics), **App activity / interactions** (analytics), **App info and performance: crash logs, diagnostics** (Crashlytics). Encrypted in transit: Yes. No account, so deletion = uninstall. Data is not sold.
   - Government apps / news / health: No.
4. **Testing (required for new personal accounts):** create a **Closed testing** track, add **at least 12 testers** (their Google account emails), upload the AAB, and keep it running for **14 days** with testers opted in. Then apply for production access.
5. Production release → upload the same/newer AAB → staged rollout (e.g. 20 %).

## 5. After launch
- Watch Crashlytics + the Control Panel ANALYTICS tab.
- Add stories / sponsor ads in the Control Panel (no app update needed).
