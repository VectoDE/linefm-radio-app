# Wiedergabe-Oberflächen

English: [Playback surfaces](../en/playback-surfaces.md).

Die App spielt immer genau einen Sender. Jede Stelle, die die Wiedergabe zeigt oder steuert, liest denselben Zustand aus dem Audio-Handler (`LinefmAudioHandler` in `lib/services/audio/`). Keine Oberfläche führt eine eigene Kopie davon, was gerade läuft.

## Bestand

| Oberfläche | Plattformen | Liest den Zustand aus | Schickt Befehle über |
| --- | --- | --- | --- |
| App (Player, Mini-Player, Senderliste) | alle | `stateStream` über `playbackServiceProvider` und `playerStateProvider` | `PlayerController` → `playStation` / `stopPlayback` |
| Medien-Benachrichtigung | Android | `playbackState` und `mediaItem` (audio_service) | `play`, `pause` (= Stopp), `stop`, `skipToNext`, `skipToPrevious` |
| Sperrbildschirm, Kontrollzentrum, Kopfhörertasten | Android, iOS, macOS | `playbackState` und `mediaItem` | wie die Benachrichtigung |
| Android Auto | Android | `playbackState`, `mediaItem`, Menübaum (`audio_handler_browse.dart`) | `playFromMediaId`, `playFromSearch`, Weiterschalten |
| CarPlay | iOS | `AudioHandlerCarPlayHost.nowPlaying` (aus `playbackState` und `mediaItem`) | `AudioHandlerCarPlayHost.play` → `playStation` |
| Homescreen-Widget | Android, iOS | `HomeWidgetSync.update`, vom `PlayerController` bei jedem Wechsel von Sender, Titel oder Play/Stopp geschrieben | Android: Befehl an die Mediensitzung (`LinefmWidgetProvider`); iOS: öffnet die App |
| Tray-Menü | Windows, Linux, macOS | `DesktopActions` (liest die Provider); neu aufgebaut bei Änderung von Player-Zustand, Sender, Titel oder Sprache (`desktop_host.dart`) | `DesktopActions` → `PlayerController` |
| Mini-Fenster | Windows, Linux, macOS | dieselben Provider wie die App | `PlayerController` |
| Cast (Chromecast, Browser-Cast) | Android, iOS, Web | `CastHandoff` hört auf `stateStream` und den aktuellen Titel | stoppt die lokale Wiedergabe, startet den Sender auf dem Empfänger |
| Medientasten der Tastatur | Windows, Linux, macOS | Provider | Hotkeys → `DesktopActions` |

## Tests je Übergang

Jede Zeile ist ein Übergang: Ein Befehl kommt auf einer Oberfläche an, die anderen müssen folgen.

| Übergang | Test |
| --- | --- |
| Stopp in der Benachrichtigung → App und CarPlay zeigen gestoppt | `test/services/audio/surface_handoff_test.dart` |
| Play auf dem Sperrbildschirm → letzter Sender läuft überall | dieselbe Datei |
| Sender in Android Auto gewählt → App und CarPlay zeigen ihn | dieselbe Datei |
| Sender in CarPlay gewählt → App und Benachrichtigung zeigen ihn | dieselbe Datei |
| Weiterschalten am Kopfhörer oder im Auto → Sender wechselt überall | dieselbe Datei |
| Senderwechsel oder Stopp in der App → Benachrichtigung und Auto folgen | dieselbe Datei |
| App weggewischt → alle Oberflächen stoppen | dieselbe Datei |
| Alle Oberflächen lesen einen Handler-Zustand | `test/services/audio/audio_handler_watchdog_test.dart` |
| Sender, Titel und Play-Status erreichen das Widget | `test/app/player_controller_telemetry_control_test.dart`, `test/services/widgets/home_widget_sync_test.dart` |
| Play-Taste im Widget startet die Wiedergabe | `test/platform/android_widget_play_test.dart` |
| Aktionen aus Tray und Mini-Fenster | `test/platform/desktop/desktop_controller_test.dart` |
| Cast übernimmt, lokale Wiedergabe stoppt | `test/services/cast/cast_handoff_test.dart` |

Was die Tests nicht zeigen: wie das jeweilige System Benachrichtigung, Sperrbildschirm, Autodisplay oder Widget zeichnet. Das wird auf echten Geräten geprüft ([Gerätetests](../DEVICE-TESTS.md)).
