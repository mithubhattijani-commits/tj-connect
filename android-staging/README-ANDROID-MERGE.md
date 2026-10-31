# TJ Connect — Android merge instructions (calls / push / app-hide)

For the owner of `android/`. Source files live in
`~/workspace/messaging-app/tj-connect/android-staging/` — copy them in, do NOT
edit in place.

## 1. Kotlin files → `android/app/src/main/kotlin/com/tjconnect/app/`

Copy these three files into that package directory:

| Staging file            | Destination action                                   |
|-------------------------|------------------------------------------------------|
| `AppHideHelper.kt`      | new file, package `com.tjconnect.app`                |
| `SecretCodeReceiver.kt` | new file, package `com.tjconnect.app`                |
| `MainActivity.kt`       | **replaces** the existing `MainActivity.kt` (adds the `tj_connect/app_hide` MethodChannel; keeps the FlutterActivity base) |

If the android tree uses a different Kotlin source root (e.g. `java/` instead
of `kotlin/`), put them in the same package folder there.

## 2. Manifest — `android/app/src/main/AndroidManifest.xml`

a. **Move the launcher intent-filter off MainActivity.** In the existing
   `<activity android:name=".MainActivity" ...>` block, DELETE this filter:

```xml
<intent-filter>
    <action android:name="android.intent.action.MAIN" />
    <category android:name="android.intent.category.LAUNCHER" />
</intent-filter>
```

   (Keep the activity itself, its theme meta-data and configChanges.)

b. **Paste the app-hide block.** Copy the full contents of
   `MANIFEST_SNIPPET.xml` (the `<activity-alias>` + `<receiver>`) INSIDE the
   `<application>` element, e.g. right after the `</activity>` closing tag.

c. **Paste the permissions.** Copy the three `<uses-permission>` lines from
   `PERMISSIONS_SNIPPET.xml` INSIDE the `<manifest>` element, next to
   `android.permission.INTERNET`:
   - `RECORD_AUDIO` — WebRTC microphone
   - `MODIFY_AUDIO_SETTINGS` — speakerphone toggle
   - `POST_NOTIFICATIONS` — push notifications (runtime on Android 13+)

## 3. Rebuild

`flutter build apk` (or the CI workflow). Verify:
- App icon launches normally (it now goes through `LauncherAlias`).
- In-app: set an app-hide password → icon disappears from the launcher;
  dial `*#*#4321#*#*` in the phone dialer → icon returns and the app opens.
- Make a test call between two devices/emulators on the same Firestore
  project; accept from the incoming-call screen.

## Notes

- Do NOT keep a MAIN/LAUNCHER filter on `.MainActivity` itself — two launcher
  entries would appear and the hide trick would break.
- `MainActivity` reads the hide-password hash from SharedPreferences file
  `FlutterSharedPreferences` under key `flutter.app_hide_hash` — that is the
  exact key the `shared_preferences` plugin writes for Dart key
  `app_hide_hash`. Do not rename it on either side.
- `SecretCodeReceiver` must stay `android:exported="true"` or the dialer
  secret code will never be delivered (Android 12+ requirement).
