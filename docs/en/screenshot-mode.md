# Screenshot mode

German version: [docs/de/screenshot-mode.md](../de/screenshot-mode.md).

Store and preview images must not show third-party song titles or album covers. The screenshot mode replaces the laut.fm live data with fixed demo data, so every capture shows the same neutral state.

## What changes

| Area | Normal build | Screenshot build |
|---|---|---|
| Now playing | laut.fm (polling, WebSocket) | Station number n plays "Demo Track n" by "Demo Artist" (German: "Demotitel n" by "Demo-Interpret") |
| Artwork | Cover lookup or station logo | Station logo only, no network lookup |
| History | Last songs from laut.fm | Eight demo titles at fixed times before 12:00 (11:56, 11:52, ...) |
| Favourites | Stored favourites | Three demo favourites, as long as nothing is stored |
| Listener count | From laut.fm (if enabled) | Hidden |
| Android application id | `de.linefm.app` | `de.linefm.app.screenshots`, label "LINEFM Screenshots" |
| Sound | Plays the stream | Plays the stream muted (player level 0), the volume control still shows its value |
| Autoplay at start | Follows the setting | Never, whatever the setting |
| Storage on Windows, macOS, Linux | `shared_preferences` file and `covers` folder of the app | Own folder `screenshot-mode` in the app support folder (settings, consent, favourites) and `screenshot-mode/covers` in the cache folder |

The demo language follows the app language: the language chosen in the settings, otherwise the system language (German stays German, everything else is English). The stream is real but muted, and nothing starts playing until you press play. On a desktop the screenshot build never reads or changes the settings, consent or favourites of the regular app on the same account; on Android the separate application id does the same.

## How it is switched on

One build value: `--dart-define=SCREENSHOT_MODE=true`.

- Dart: `kScreenshotMode` in `lib/core/config/app_config.dart` is a compile-time constant and is `false` in release mode even when the value is set. Without the mode, tree shaking removes the demo data from the binary.
- Android: `android/app/build.gradle.kts` reads the same value from Flutter's `dart-defines` and sets the application id suffix `.screenshots` and the label. A release build with the value fails on purpose.

Use a profile build. It runs at release speed and is allowed to carry the mode.

## Checks

- `python3 -I tool/check_screenshot_mode.py --config` (job in `ci.yml`) fails when a workflow other than `screenshots.yml`, `config/*.json`, `config/*.yaml` or a packaging file sets `SCREENSHOT_MODE=true`. `screenshots.yml` (the capture workflow, see [Screenshots](screenshots.md)) may set it but must use no secrets, no key material, no release or store build and upload only `shots-*` artifacts.
- `python3 -I tool/check_screenshot_mode.py PATH ...` scans built packages for the demo strings, the screenshot application id and the label. It runs on the AAB and APK, on the Windows and Linux builds (direct download and setup) in `build.yml` and on the store packages for Google Play, Apple and Microsoft.
- Tests: `test/data/live/screenshot_now_playing_repository_test.dart`, `test/app/screenshot_providers_test.dart`, `test/tool/test_check_screenshot_mode.py`, `test/data/storage/screenshot_prefs_dir_io_test.dart` (own storage file), `test/services/audio/radio_player_volume_test.dart` (muted), `test/app/player_controller_autoplay_mode_test.dart` (no autoplay).

## Capturing on an Android phone

The screenshot build installs next to the regular app. The regular app and its data stay untouched.

```sh
flutter build apk --profile --dart-define=SCREENSHOT_MODE=true
adb install -r build/app/outputs/flutter-apk/app-profile.apk
```

1. Note the device state you are about to change: `adb shell settings get global sysui_demo_allowed`, `adb shell cmd uimode night`, the system language and the 12/24-hour setting.
2. Clean status bar with Android demo mode (time 12:00, full battery and Wi-Fi, no notification icons):

   ```sh
   adb shell settings put global sysui_demo_allowed 1
   adb shell am broadcast -a com.android.systemui.demo -e command enter
   adb shell am broadcast -a com.android.systemui.demo -e command clock -e hhmm 1200
   adb shell am broadcast -a com.android.systemui.demo -e command battery -e level 100 -e plugged false
   adb shell am broadcast -a com.android.systemui.demo -e command network -e wifi show -e level 4 -e mobile hide
   adb shell am broadcast -a com.android.systemui.demo -e command notifications -e visible false
   ```

3. Light or dark: `adb shell cmd uimode night no` or `yes`. Language: choose German or English in the app settings.
4. Capture at native resolution: `adb exec-out screencap -p > stations-dark-de.png`. Look at every image at 100 % and discard any with dialogs, toasts or personal notifications.
5. Restore the device: `adb shell am broadcast -a com.android.systemui.demo -e command exit`, set `sysui_demo_allowed` and the night mode back to the noted values, then `adb uninstall de.linefm.app.screenshots`.

Motifs: stations, player, history, favourites, alarm, home-screen widget, lock screen and notification media controls, Android Auto (Desktop Head Unit, if installed).
