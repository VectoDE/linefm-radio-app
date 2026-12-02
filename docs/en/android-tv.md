# Android TV

German version: [docs/de/android-tv.md](../de/android-tv.md).

The Android app also runs on Android TV, Google TV and Fire TV devices, operated with the remote control only.

## What the app declares

- Leanback launcher: `MainActivity` has an intent filter with `LEANBACK_LAUNCHER`, so the app shows up on the TV home screen.
- TV banner: `android/app/src/main/res/drawable-xhdpi/tv_banner.png` (320 x 180 px, app icon and wordmark on the brand background). `tool/generate_icons.sh` rebuilds it.
- Optional features: touchscreen, faketouch and leanback are `required="false"` (plus telephony, microphone and camera), so one build installs on phones and TVs.

## Remote control

- The host reports `isTelevision` over the existing Android channel (UI mode television). Everywhere else the app behaves as before.
- On TV the first arrow key puts the focus on the first control. Normally the arrows step the station and the volume while no control has focus; on TV they are navigation only.
- From there the directional focus of Flutter moves between controls with the D-pad. OK (DPAD_CENTER, select) activates the focused control. Back returns to the stations.
- Visible focus: all controls draw the focus ring. On TV the ring is 4 dp instead of 2 dp and the focus fill is stronger (`LinefmFocusStyle`, `buildLinefmTheme(television: true)`), so it reads from the sofa. On TV the ring always shows (`FocusHighlightStrategy.alwaysTraditional`); in the automatic mode Flutter stayed on "touch" with remote keys, so the focus moved invisibly. Focused filled buttons turn into the page colour with the accent ring; segment groups and dropdowns get the ring around the whole group. `test/app/tv_focus_ring_walk_test.dart` checks every focus stop of the main pages and the alarm page.
- On TV the player area itself is no focus stop. Before, Right or Up from the gear put the focus on the invisible area of the whole player column, where Left and Right only stepped the station. On TV the arrows never step the station in the player, they only move the focus.

## Tests

`test/app/tv_focus_test.dart` sends D-pad keys on the Android target platform with the TV flag: focus moves instead of stepping the station, every main screen (stations, player, history, favorites, settings) is reachable with several controls, the ring has the TV thickness, every step from the gear lands on a single control, and the alarm row and the alarm page are reachable. No emulator needed.

## Emulator check

Not part of CI. Create a TV AVD (`system-images;android-36;android-tv;x86_64`), install the debug APK, move with `adb shell input keyevent KEYCODE_DPAD_DOWN` and `KEYCODE_DPAD_CENTER`, and take screenshots with `adb exec-out screencap -p`. Results go into the device test list.
