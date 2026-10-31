# TJ Connect

Jaani's WhatsApp-style messaging app (private build).

- **Package:** `com.tjconnect.app` · **Version:** 1.0.0+1 · **minSdk 24 / targetSdk 36**
- **Backend:** Firebase (free tier) — Firestore, Auth, Storage, FCM
- **Phase 1:** 1:1 + group chat (text/photo/voice), online/last-seen, typing
  indicators, blue ticks, 1:1 voice calls (WebRTC), push notifications,
  app-hide (password → icon disappears; unhide via `*#*#4321#*#*`)
- **V1 auth:** email/username verification only (phone/WhatsApp later)
- **In-app updates:** manifest at `https://nigraantv.xyz/apps/tjconnect-version.json`
  — one install, all future updates inside the app (Jaani's requirement)
- **Ads:** Unity Ads (test mode until Game ID is wired) + AdMob (test units)

## Repo layout

- `lib/` — Dart source (services, screens, models, widgets)
- `lib/firebase_options.dart` — Firebase config, PLACEHOLDERS until filled
  from the Firebase console
- `android/` — full Android Gradle scaffold (`com.tjconnect.app`)
- `android-staging/` — original merge notes for the app-hide/call native code
- `firestore.rules` — Firestore security rules (Phase 1 schema)
- `.github/workflows/build-apk.yml` — CI: debug APK, keystore-signed when
  `KEYSTORE_BASE64` secret exists, artifact `tjconnect-debug-apk`

## First-time setup (owner only)

1. **Firebase console:** create project → Android app `com.tjconnect.app` →
   copy values into `lib/firebase_options.dart` (never commit real keys;
   placeholders keep the app in degraded mode until filled).
2. **Keystore:** create `tjconnect.keystore` (alias `tjconnect`), add
   `KEYSTORE_BASE64`, `KEYSTORE_STORE_PASSWORD`, `KEYSTORE_KEY_PASSWORD`
   as GitHub Actions secrets in this repo. Then replace
   `EXPECTED_SIGNER_SHA256` in the workflow with the real SHA-256.
3. **Unity Ads:** create a "TJ Connect" Android app entry in the Unity
   dashboard (same org as TJ Earn/TJ Pro/Doner), paste the Game ID into
   `lib/services/unity_ads_service.dart`, set `testMode = false`.
4. **Updater manifest:** publish `tjconnect-version.json` on nigraantv.xyz
   (format `{"versionCode":N,"versionName":"x.y.z","url":"...apk","notes":"..."}`).

## Contracts

Cross-module APIs are frozen in `~/workspace/messaging-app/CONTRACTS.md`
(local only, not committed). Services never throw; Firestore writes use
`FieldValue.serverTimestamp()`; no tokens/keys in code; no covert
recording features, ever.
