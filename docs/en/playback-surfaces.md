# Playback surfaces

German version: [Wiedergabe-Oberflächen](../de/playback-surfaces.md).

The app plays one station at a time. Every place that shows or controls playback reads the same state from the audio handler (`LinefmAudioHandler` in `lib/services/audio/`). No surface keeps its own copy of "what is playing".

## Inventory

| Surface | Platforms | Reads state from | Sends commands through |
| --- | --- | --- | --- |
| App UI (player, mini player, station list) | all | `stateStream` via `playbackServiceProvider` and `playerStateProvider` | `PlayerController` → `playStation` / `stopPlayback` |
| Media notification | Android | `playbackState` and `mediaItem` (audio_service) | `play`, `pause` (= stop), `stop`, `skipToNext`, `skipToPrevious` |
| Lock screen, Control Center, headset buttons | Android, iOS, macOS | `playbackState` and `mediaItem` | same as the notification |
| Android Auto | Android | `playbackState`, `mediaItem`, browse tree (`audio_handler_browse.dart`) | `playFromMediaId`, `playFromSearch`, skip |
| CarPlay | iOS | `AudioHandlerCarPlayHost.nowPlaying` (built from `playbackState` and `mediaItem`) | `AudioHandlerCarPlayHost.play` → `playStation` |
| Home screen widget | Android, iOS | `HomeWidgetSync.update`, pushed by `PlayerController` on every station, title or play/stop change | Android: broadcast to the media session (`LinefmWidgetProvider`); iOS: opens the app |
| Tray menu | Windows, Linux, macOS | `DesktopActions` (reads the providers); refreshed when player state, station, title or language change (`desktop_host.dart`) | `DesktopActions` → `PlayerController` |
| Mini window | Windows, Linux, macOS | the same providers as the app UI | `PlayerController` |
| Cast (Chromecast, browser cast) | Android, iOS, web | `CastHandoff` listens to `stateStream` and the current title | stops local playback, starts the station on the receiver |
| Taskbar/global media keys | Windows, Linux, macOS | providers | hotkeys → `DesktopActions` |

## Hand-off tests

Each row is a transition where a command arrives on one surface and the others must follow.

| Transition | Test |
| --- | --- |
| Stop in the notification → app and CarPlay show stopped | `test/services/audio/surface_handoff_test.dart` |
| Play on the lock screen → last station plays everywhere | same file |
| Station picked in Android Auto → app and CarPlay show it | same file |
| Station picked in CarPlay → app and notification show it | same file |
| Skip on headset or car → station changes everywhere | same file |
| Station change or stop in the app → notification and car follow | same file |
| App swiped away → every surface stops | same file |
| All surfaces read one handler state | `test/services/audio/audio_handler_watchdog_test.dart` |
| Station, title and play flag reach the widget | `test/app/player_controller_telemetry_control_test.dart`, `test/services/widgets/home_widget_sync_test.dart` |
| Widget play button starts playback | `test/platform/android_widget_play_test.dart` |
| Tray and mini window actions | `test/platform/desktop/desktop_controller_test.dart` |
| Cast takes over and local playback stops | `test/services/cast/cast_handoff_test.dart` |

What the tests cannot show: how each system draws the notification, lock screen, car display or widget. That is checked on real devices ([Device tests](device-tests.md)).
