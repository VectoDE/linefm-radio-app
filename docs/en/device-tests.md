# Device tests

German original: [DEVICE-TESTS.md](../DEVICE-TESTS.md).

As of 27.11.2026. The tests used the debug build of the current `main` in the Android emulator, on an emulator without Google services, the web version in Microsoft Edge and the Windows version through the integration test in CI. No real phones were involved.

The evidence is in [`assets/device-tests/`](../assets/device-tests/).

## Test environment

| Item | Value |
|---|---|
| Android | Emulator `linefm_api35`, Android 15 (API 35), system image "Google APIs Play Store", x86_64, 1080 × 2400 |
| App | `de.linefm.app`, debug APK, installed with `adb install` |
| Web | `flutter build web`, local at `http://localhost:8765`, Microsoft Edge through Playwright (channel `msedge`, fresh context) |
| Android without Google services | Emulator `linefm_api35_aosp`, Android 15, image "default" (AOSP), x86_64 |
| Windows | Integration test in CI (GitHub Actions, Windows runner) |
| Android TV | Emulator `linefm_tv`, Google TV, 1920 × 1080 at 320 dpi (960 × 540 dp), controlled with `adb shell input keyevent` |

## Results

| No. | Test | Result | Evidence |
|---|---|---|---|
| A1 | TalkBack walkthrough | Partial, with finding | `android-talkback-ansage-titel.png`, `android-talkback-ansage-tab.png`, `android-talkback-ansage-einstellungen.png` |
| A2 | System font 200 % | Passed with finding | `android-schrift-200.png`, `android-schrift-200-player.png`, `android-schrift-200-verlauf.png` |
| A3 | Swipe gestures in the player | Passed | `android-wischen-vorher.png`, `android-wischen-nachher.png` |
| A4 | Alarm with `SCHEDULE_EXACT_ALARM` and Doze | Passed with finding | `android-wecker-dialog.png`, `android-wecker-gesetzt.png`, `android-wecker-ausgeloest.png`, log below |
| A5 | Cast initialisation (§ 25 TDDDG, technical check) | Passed | Log below |
| A6 | Android widget | Passed | `android-widget.png`, `android-widget-spielt.png`, `android-mediensteuerung.png` |
| A7 | System image without Google Play services | Passed | `android-ohne-gms-start.png`, `android-ohne-gms-player.png`, `android-ohne-gms-cast.png`, log below |
| A8 | Android Auto with Desktop Head Unit | Not done | – |
| A9 | Store screenshots and feature graphic for Google Play | Created | `fastlane/metadata/android/*/images/` |
| W1 | Windows and web with NVDA | Not done | – |
| W2 | Windows: keyboard, tray, mini window | Through the CI integration test | Artifact `windows-itest-screens` |
| W3 | Web: autoplay in Edge | Passed | `web-edge-start.png`, `web-edge-nach-klick.png` |
| W4 | Web: autoplay in Firefox | Not done | – |
| T1 | Android TV: banner, remote control, alarm, legal texts | Passed after fix | Image series, see below |

## Details

### A1 TalkBack

TalkBack 15.0 ran with two developer settings: "Display speech output" shows every announcement, and "Log output level" was set to VERBOSE. Focus starts on the header area of the app.

Moving the focus further could not be remote-controlled:

- `adb shell input swipe` and `input tap` arrive as injected events. TalkBack does not treat them as a gesture or touch exploration, and a tap triggers the element directly.
- Keyboard shortcuts through the real emulator keyboard (`adb emu event send`, Alt + right arrow) did not move the focus.
- `sendevent` on the touch device needs root rights, and the Play image has none.
- Even with VERBOSE, TalkBack does not write the spoken text to the log.

So the evidence covers the announcements that TalkBack makes on its own:

| Situation | Announcement | Evidence |
|---|---|---|
| New title in the player | "I Like The Way She Do It, G-Unit ft. Young Buck" | `android-talkback-ansage-titel.png` |
| Tab change in the bottom navigation | "selected" | `android-talkback-ansage-tab.png` |
| Settings opened | no announcement | `android-talkback-ansage-einstellungen.png` |

Finding: when settings and favourites open, TalkBack says nothing. Blind users therefore do not notice the page change. On a tab change it says only "selected", without the tab name.

The accessibility tree is also documented through `uiautomator dump`: every station, every favourite star, the player bar and the navigation have a label, for example "LineFM +MAIN, now playing: Teddy Swims - Lose Control" or "Add LineFM +RAP to favorite stations", in German "LineFM +LOFI als Favoriten-Sender merken".

Open: a manual walkthrough with swipe gestures in the emulator window or on a phone.

### A2 System font 200 %

`settings put system font_scale 2.0`. Station list, player and history stay usable, and nothing overlaps the controls.

Finding: the three labels of the bottom navigation run together without spacing and read as "STATIONSPLAYERHISTORY". Long titles are cut off or run as a band, and the icons in the header do not grow with the text.

### A3 Swipe gestures

In the player, a swipe to the left switches to the next station (LineFM +MAIN to LineFM +RAP). This matches the code in `player_view.dart` (threshold 300 pixels per second).

### A4 Alarm, exact alarms and Doze

1. After installation, "Alarms & reminders" is not granted. The app shows the notice with "Open settings" (`android-wecker-dialog.png`).
2. Permission granted with `appops set de.linefm.app SCHEDULE_EXACT_ALARM allow`.
3. Alarm set to 11:26. `dumpsys alarm` shows it as `RTC_WAKEUP` with `showIntent`, so as an alarm through `setAlarmClock`, and as "Next wake from idle".
4. Screen off, battery unplugged (`dumpsys battery unplug`), `dumpsys deviceidle force-inactive` and `step light`: light Doze stage `IDLE`.
5. The alarm fired at 11:26:00:

```text
11:26:00.189 ActivityManager: Background started FGS: Allowed [callingPackage: de.linefm.app ...]
11:26:00.611 MediaFocusControl: requestAudioFocus() ... AA=USAGE_ALARM ...
11:26:05.382 AlarmService: Alarm rang notification ... was processed successfully by Flutter.
11:26:05.512 AlarmPlugin: Making app visible on lock screen...
```

After that the app showed "LineFM +MAIN is about to start." with "Snooze" and "Turn off" (`android-wecker-ausgeloest.png`).

The deep Doze stage could not be forced in the emulator, and `force-idle` stayed at `INACTIVE`. The test therefore proves the light stage. Because the alarm runs through `setAlarmClock`, Android fires it from the deep stage as well. This is documented Android behaviour, but it was not measured here.

Finding: after the permission was granted through `appops`, the notice "Without the 'Alarms & reminders' permission …" stayed until the page was reopened. The cause is the test route: `appops` changes the permission while the app stays in the foreground. The app rechecks the permission every time it returns to the foreground (`AlarmBootstrap`, `AppLifecycleState.resumed`). Anyone who goes to the system settings through "Open settings" and comes back no longer sees the notice. A widget test covers this.

### A5 Cast and § 25 TDDDG

Logcat cleared, app freshly started, left running for 30 seconds, then left with Back and Home. In the app's process there is no line about `CastContext`, `MediaRouter` or a device search. The only Cast line appears on exit:

```text
11:28:33.336 GoogleCastPlugin: App destroyed - stopCastingOnAppTerminated is false, keeping cast session alive
```

This is the plugin shutting down, not a device search. Without a tap on the Cast button, no Cast session is set up. Limitation: we only evaluated the log and did not capture network traffic (mDNS). The legal assessment under § 25 TDDDG is a matter for a lawyer or the data protection officer.

### A6 Widget

The widget "LINEFM Radio" (4 × 1) was placed on the home screen through the widget picker of the Pixel launcher. It shows station, title and artist. A tap on Play starts the stream, and the media session goes from `CONNECTING` to `PLAYING`.

### A7 Without Google Play services

Image `system-images;android-35;default;x86_64` (AOSP, revision 2, file `x86_64-35_r02.zip`), downloaded through `sdkmanager` from dl.google.com, 1.7 GB unpacked. The new device `linefm_api35_aosp` runs on it. The package `com.google.android.gms` does not exist on the image.

- Start: the app starts without errors, and the storage notice appears (`android-ohne-gms-start.png`).
- Playback: the stream plays, and the media session is `PLAYING` (`android-ohne-gms-player.png`).
- Cast button: only on tap does the app try to start Cast. This fails, but the app does not crash. It reports "Google Cast is not available on this device. On Android it needs Google Play services." and then hides the Cast button. The stream keeps playing (`android-ohne-gms-cast.png`).

```text
12:13:22.394 GoogleApiManager: The service for com.google.android.gms.cast.internal.zzo is not available: ConnectionResult{statusCode=SERVICE_INVALID ...}
12:13:22.422 CastContext: Failed to set shared instance
12:13:22.422 CastContext:   at com.felnanuke.google_cast.CastContextMethodChannel.setSharedInstance(CastContextMethodChannel.kt:193)
```

This confirms A5: `CastContext` is created only after a tap on the Cast button, not at start.

### A8 Android Auto

Not done. The Desktop Head Unit is in the SDK (`extras/google/auto/desktop-head-unit.exe`). On the emulator, however, Android Auto is installed only as a placeholder (`1.2.542030-stub`). The head-unit server needs the full app from the Play Store, and that needs a signed-in Google account on the emulator. According to the manifest, the app registers as a `MediaBrowserService` for Android Auto.

Checked automatically (`test/services/audio/audio_handler_car_test.dart`): at start, when state is restored and when the browse tree is read, no playback begins (no autoplay on connect). The session announces the voice and transport actions (`playFromMediaId`, `playFromSearch`, play/pause, stop, next, previous). A voice request starts the named station, and an empty or unknown request starts the last one. The media notification uses the `audio_service` channel without heads-up. Still to check on the head unit: real voice commands through Google Assistant or Gemini, no heads-up notification while driving, and the alarm case (waits for the cause in the alarm bug).

### A9 Store screenshots

Seven images per language, 1080 × 1920 (9:16). Google Play allows 2:1 at most. The real display of 1080 × 2400 is above that, so the emulator ran with `wm size 1080x1920` for this.

| File (de-DE and en-US) | Content |
|---|---|
| `1_stations.png` | Station list, dark |
| `2_player.png` | Player, dark |
| `3_history.png` | History, dark |
| `4_favorites.png` | Favourites, dark |
| `5_alarm.png` | Alarm, dark |
| `6_player_light.png` | Player, light |
| `7_stations_light.png` | Station list, light |

The images show real app data with the programme running. "Load covers" was switched off, so only the LINEFM station logos are visible, no album covers. Titles and artists from the programme appear as text in the images. The status bar ran in the Android demo mode (fixed time, full battery, no notifications).

New captures come from the screenshot mode: fixed demo titles instead of programme data, only station logos, its own app ID next to the normal app. The procedure is in [docs/en/screenshot-mode.md](screenshot-mode.md).

Feature graphic: `featureGraphic.png`, 1024 × 500, 24 bit without transparency, one per language. Built from the station logos under `assets/images/stations/` (only the four LINEFM stations), the fonts Syncopate and Poppins and the brand colours.

Icon: `images/icon.png`, 512 × 512, 32 bit with alpha, one per language; `tool/generate_icons.sh` creates it from the brand icon. Tablet screenshots (7 and 10 inch) belong in `images/sevenInchScreenshots/` and `images/tenInchScreenshots/`.

### W1 NVDA

Not done. The installers are downloaded, and their signatures are valid (`Get-AuthenticodeSignature`, status "Valid"):

| Program | File | Source | Size | Signed by |
|---|---|---|---|---|
| NVDA 2026.3.1 | `nvda_2026.3.1.exe` | download.nvaccess.org | 66.7 MB | NV Access Limited |
| Firefox 161.0 (de) | `Firefox Setup 161.0.exe` | download-installer.cdn.mozilla.net | 92.1 MB | Mozilla Corporation |

The permission management of the test environment rejected the silent installation (`--install-silent` or `-ms`). Without NVDA there is no walkthrough of the Windows app and the web app, and without Firefox no autoplay test there. The owner has to start the installation or allow it with a permission rule.

### W2 Windows: keyboard, tray, mini window

Proven through the integration test `integration_test/windows_app_test.dart` in CI (workflow "Windows integration test"). Last run on `main`: [run 45976406020](https://github.com/VectoDE/linefm-radio-app/actions/runs/45976406020) of 27.11.2026, commit `370d3e6`, artifact `windows-itest-screens`.

- Tray: the test closes the window to the tray and brings it back (images `87-09-geschlossen-im-tray` and `87-10-aus-dem-tray-zurueck`).
- Keyboard and mini window: this report adds a test case. It moves the focus with Tab, starts the second station with the key 2, switches to the mini window (360 × 120, always on top) and back. Images `60-01-tab-fokus` to `60-04-zurueck-aus-mini-fenster`. Locally the test case is checked only statically (`flutter analyze` without findings). It will run in CI only after the push.

### W3 and W4 Web autoplay

In Edge, the start page with "Radio starten" appears after loading. No sound plays until the click, and the console reports no rejected autoplay attempt. After the click the stream plays: level display at the station, stop button in the player. The app follows the autoplay rules of browsers because it waits for a user action.

Chrome was excluded for this test. Firefox is downloaded but not installed (see W1).

Side finding: in the local web build the footer reads `© __COPYRIGHT_YEARS__`. The placeholder is apparently replaced only in the release pipeline. Whether that works there has not been checked here.

### T1 Android TV

As of 02.12.2026, debug build, emulator `linefm_tv` (Google TV, 1920 × 1080).

- Launcher: LINEFM appears under "Apps" with the TV banner (logo and wordmark).
- Finding before the fix: after start the remote moved the focus, but nothing was drawn. Flutter stayed in the "touch" highlight mode because the D-pad keys did not switch it. On top of that there was an invisible focus stop: from the gear icon, right and up led to the area of the whole player column, where left and right only switched the station.
- Fix: on the TV the focus ring is always visible, and the player area is no longer a focus target of its own. Widget tests were red before and are green now.
- After the fix: from the gear icon, right leads to the play button, up stays on the gear icon, and every key moves on from there. The "Alarm" row is reachable, OK opens the alarm page, and there the D-pad reaches Back, "Open settings" and "Add alarm". The footer links carry the focus ring, the privacy policy scrolls with up and down, and Back returns to the settings.
- Second finding, also fixed: filled buttons such as "Open settings" and "Add alarm" showed the focus only as a lighter surface. Segmented groups and selection lists (sleep timer, alarm station) had no ring at all. Now all of them carry the ring. A widget test walks through every focus target of the main pages and the alarm page.

The image series (25 captures, 1920 × 1080) is not in the repository.

## Automated checks (without a device)

What can be checked without a real device runs automatically. As of 27.11.2026.

| No. | Check | Where it runs | Result |
|---|---|---|---|
| S1 | Accessibility tree of the navigation: named buttons, exactly one target selected, announcement of the section on change, rail in the wide layout with "Tab n of 3", no unnamed button in the five sections (`test/a11y/semantics_tree_test.dart`) | Tests in CI (`ci.yml`) | 4 tests green |
| S2 | Tap targets, labels, contrast, text size 200 %, Tab order (`test/a11y/semantics_guidelines_test.dart`) | Tests in CI | 7 areas in light and dark without findings. New: text size 200 % also at 320 × 568 dp with tap targets and labels, Tab order of the content top to bottom and left to right |
| S3 | Keyboard shortcuts on the Linux platform: digits 1 to 6, space, Ctrl+comma, Esc, F, S, switching off single-character shortcuts (WCAG 2.1.4), Alt stays with the window manager (`test/a11y/keyboard_shortcuts_linux_test.dart`) | Tests in CI (Ubuntu runner) | 7 tests green |
| W5 | Web: autoplay in Chromium, Firefox, WebKit and Edge. Before the click: start button visible, no user activation, no sound, no rejected `play()` call. After the click: button gone, playback requested (`tool/perf/autoplay_browsers.mjs`, job "Web autoplay" in `performance.yml`) | Test in CI (Ubuntu runner), run pending | Run summary and images `autoplay-<browser>-before.png` and `-after.png` in the artifact `autoplay-<browser>`. Safari itself stays open: WebKit is the engine, but not the browser. |
| S6 | Keyboard shortcuts in the real Linux build under Xvfb with Openbox (`integration_test/linux_keyboard_test.dart` runs `test/a11y/keyboard_shortcuts_linux_test.dart`; workflow `itest-linux.yml`) | Test in CI (Ubuntu runner), run pending | Log in the artifact `linux-itest-log` |
| W6 | Windows: tray menu actions (playback, station, always on top, mini player, show window) and mini window 360 × 120 (`integration_test/windows_app_test.dart`, test case "tray menu actions and mini window") | Test in CI (Windows runner), run pending | Images `60-05-tray-station` to `60-07-tray-window-shown` in the artifact `windows-itest-screens` |
| S4 | axe-core against the web version (WCAG 2.2) | `a11y.yml` | existing |
| S5 | Accessibility tree on Android: `uiautomator dump` is the same tree that TalkBack reads. `tool/a11y/android_tree_check.py` checks that every operable element has a name and measures at least 48 × 48 dp, and `tool/a11y/android_walk.py` walks through the five sections | local, emulator `linefm_api35_aosp`, debug build of `main` | 5 of 5 sections without findings (41, 33, 59, 32 and 43 nodes, 20, 12, 18, 10 and 15 operable) |
| S6 | Accessibility tree on Android in CI: `tool/a11y/android_walk.py` walks through six screens (five sections, alarm), stores the tree and the focus targets per screen as a report, and fails on an unnamed operable element or a tap target under 48 × 48 dp. On the image `google_apis_playstore`, TalkBack is switched on if present, and the check confirms that the service is bound while the app runs | `a11y.yml`, job "Android accessibility tree and TalkBack (emulator)", artifact `android-a11y-tree-<commit>` | The result appears after the first run in the artifact and in the job summary |
| S7 | Apple accessibility audit (`performAccessibilityAudit`, iOS 17) in the simulator, `ios/RunnerUITests/AccessibilityAuditTests.swift`: the same six screens, names, hit areas, contrast, truncated text, elements reachable for VoiceOver. Without a Dynamic Type audit, because Flutter scales the font size itself (checked in S2). This is not spoken VoiceOver output | `a11y.yml`, job "iOS accessibility audit (simulator)", result bundle as artifact `ios-a11y-audit-<commit>` | The result appears after the first run in the artifact |

Limits of S3 and S6: S3 runs with the platform set to Linux without a display, and S6 runs in the real Linux build with an X server and window manager, but without a full GNOME or KDE desktop. Window manager, input method and global desktop shortcuts are checked only by a run on a Linux machine. Limits of S5: the tree proves names, sizes and clickability. It does not prove what TalkBack says or in which order swipe gestures move the focus (see A1).

Limits of S6 and S7: both check the tree that TalkBack or VoiceOver reads, not the spoken output. TalkBack has no supported speech logging, and VoiceOver cannot be started in the simulator. NVDA does not run in CI: there is no way, pinned through a package manager or an action and secured by checksum, to install NVDA on a Windows runner and read its output. The spoken output of TalkBack, VoiceOver and NVDA remains a check on real devices.

## Only with a device, program or account (owner or Julian)

These checks cannot be automated. They run by hand, and we add the results here.

| Check | What is needed | Why not automatic |
|---|---|---|
| TalkBack walkthrough with swipe gestures and speech output | Android phone or emulator with a window, operated by hand | TalkBack does not treat injected touch events as a gesture (A1), and the speech output is not in the log |
| NVDA with the Windows app and the web app (Chrome, Edge, Firefox) | NVDA 2026.3.1 and Firefox are downloaded, but the permission management of the test environment rejects the installation (W1) | Installation needs administrator rights |
| VoiceOver on iPhone and Mac, keyboard, screen reader and autoplay in Safari | Mac and iPhone | Safari and VoiceOver exist only on Apple devices |
| Chromecast: start, title change, station change, volume | Chromecast on the same network | Needs a real Cast device |
| Android Auto with head unit (A8) | Phone with Android Auto or emulator with a Google account, Desktop Head Unit | The full Android Auto app needs a signed-in Google account |
| Doze, deep stage, alarm on a phone (A4) | Real phone | Cannot be forced in the emulator |
| Desktop tray, mini window and keyboard shortcuts on a real Linux desktop | Linux machine (GNOME, KDE) | The tray depends on the desktop (S3 and S6 cover keyboard shortcuts, not the tray) |
| Autoplay in Safari (see W3 and W5; Firefox is covered by W5) | Firefox installed, Safari on a Mac | Browser not available |

## What remains open

- Manual TalkBack walkthrough with swipe gestures (the accessibility tree is proven automatically, see S5).
- Measure the deep Doze stage, ideally on a real phone.
- Android Auto with head unit: needs a Google account on the emulator and the full Android Auto app.
- Install NVDA and Firefox, then listen through the Windows app and the web app with NVDA and check autoplay in Firefox.
- Run the new Windows test case (keyboard, mini window) in CI and check the images.
- Check on a device: spacing of the navigation labels at 200 % font size, and the announcement of page and tab changes with TalkBack. Both are built in and proven by a widget test.
