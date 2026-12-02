# Screenshot-Modus

English version: [docs/en/screenshot-mode.md](../en/screenshot-mode.md).

Store- und Vorschaubilder dürfen keine fremden Songtitel und keine Albumcover zeigen. Der Screenshot-Modus ersetzt die Live-Daten von laut.fm durch feste Demodaten. So zeigt jede Aufnahme denselben neutralen Stand.

## Was sich ändert

| Bereich | Normaler Build | Screenshot-Build |
|---|---|---|
| Läuft gerade | laut.fm (Abfrage, WebSocket) | Sender Nummer n spielt „Demotitel n“ von „Demo-Interpret“ (Englisch: „Demo Track n“ von „Demo Artist“) |
| Cover | Coversuche oder Senderlogo | Nur das Senderlogo, keine Suche im Netz |
| Verlauf | Letzte Songs von laut.fm | Acht Demotitel zu festen Zeiten vor 12:00 Uhr (11:56, 11:52, …) |
| Favoriten | Gespeicherte Favoriten | Drei Demo-Favoriten, solange nichts gespeichert ist |
| Hörerzahl | Von laut.fm (falls eingeschaltet) | Ausgeblendet |
| Android-Anwendungs-ID | `de.linefm.app` | `de.linefm.app.screenshots`, Name „LINEFM Screenshots“ |
| Ton | Spielt den Stream | Spielt den Stream stumm (Pegel 0), der Lautstärkeregler zeigt weiter seinen Wert |
| Autoplay beim Start | Folgt der Einstellung | Nie, egal was eingestellt ist |
| Speicher unter Windows, macOS, Linux | `shared_preferences`-Datei und Ordner `covers` der App | Eigener Ordner `screenshot-mode` im App-Support-Ordner (Einstellungen, Einwilligung, Favoriten) und `screenshot-mode/covers` im Cache-Ordner |

Die Demosprache folgt der App-Sprache: erst die Wahl in den Einstellungen, sonst die Systemsprache (Deutsch bleibt Deutsch, alles andere wird Englisch). Der Stream ist echt, aber stumm, und nichts spielt, bevor jemand auf Play drückt. Am Computer liest und ändert der Screenshot-Build weder Einstellungen noch Einwilligung oder Favoriten der normalen App im selben Konto; unter Android sorgt die eigene Anwendungs-ID dafür.

## Einschalten

Ein Build-Wert: `--dart-define=SCREENSHOT_MODE=true`.

- Dart: `kScreenshotMode` in `lib/core/config/app_config.dart` ist eine Konstante zur Übersetzungszeit. Im Release-Modus ist sie `false`, auch wenn der Wert gesetzt ist. Ohne den Modus entfernt das Tree Shaking die Demodaten aus dem Programm.
- Android: `android/app/build.gradle.kts` liest denselben Wert aus den `dart-defines` von Flutter und setzt die Endung `.screenshots` und den Namen. Ein Release-Build mit dem Wert bricht absichtlich ab.

Gebaut wird im Profilmodus. Er läuft so schnell wie ein Release und darf den Modus enthalten.

## Prüfungen

- `python3 -I tool/check_screenshot_mode.py --config` (Job in `ci.yml`) schlägt fehl, wenn ein Workflow außer `screenshots.yml`, `config/*.json`, `config/*.yaml` oder eine Packaging-Datei `SCREENSHOT_MODE=true` setzt. `screenshots.yml` (der Aufnahme-Workflow, siehe [Screenshots](screenshots.md)) darf ihn setzen, aber keine Secrets, kein Schlüsselmaterial, keinen Release- oder Store-Build nutzen und nur `shots-*`-Artefakte hochladen.
- `python3 -I tool/check_screenshot_mode.py PFAD …` durchsucht fertige Pakete nach den Demotexten, der Screenshot-ID und dem Namen. Das läuft auf AAB und APK, auf den Windows- und Linux-Builds (Direktdownload und Setup) in `build.yml` und auf den Store-Paketen für Google Play, Apple und Microsoft.
- Tests: `test/data/live/screenshot_now_playing_repository_test.dart`, `test/app/screenshot_providers_test.dart`, `test/tool/test_check_screenshot_mode.py`, `test/data/storage/screenshot_prefs_dir_io_test.dart` (eigene Speicherdatei), `test/services/audio/radio_player_volume_test.dart` (stumm), `test/app/player_controller_autoplay_mode_test.dart` (kein Autoplay).

## Aufnahmen mit einem Android-Telefon

Der Screenshot-Build landet neben der normalen App. Die normale App und ihre Daten bleiben unberührt.

```sh
flutter build apk --profile --dart-define=SCREENSHOT_MODE=true
adb install -r build/app/outputs/flutter-apk/app-profile.apk
```

1. Vorher den Gerätezustand notieren, der sich ändert: `adb shell settings get global sysui_demo_allowed`, `adb shell cmd uimode night`, Systemsprache und 12/24-Stunden-Anzeige.
2. Saubere Statusleiste mit dem Demo-Modus von Android (12:00 Uhr, voller Akku und WLAN, keine Benachrichtigungssymbole):

   ```sh
   adb shell settings put global sysui_demo_allowed 1
   adb shell am broadcast -a com.android.systemui.demo -e command enter
   adb shell am broadcast -a com.android.systemui.demo -e command clock -e hhmm 1200
   adb shell am broadcast -a com.android.systemui.demo -e command battery -e level 100 -e plugged false
   adb shell am broadcast -a com.android.systemui.demo -e command network -e wifi show -e level 4 -e mobile hide
   adb shell am broadcast -a com.android.systemui.demo -e command notifications -e visible false
   ```

3. Hell oder dunkel: `adb shell cmd uimode night no` oder `yes`. Sprache: in den App-Einstellungen Deutsch oder Englisch wählen.
4. In voller Auflösung aufnehmen: `adb exec-out screencap -p > stations-dark-de.png`. Jedes Bild bei 100 % ansehen und alles verwerfen, was Dialoge, Toasts oder private Benachrichtigungen zeigt.
5. Gerät zurücksetzen: `adb shell am broadcast -a com.android.systemui.demo -e command exit`, `sysui_demo_allowed` und den Nachtmodus auf die notierten Werte stellen, dann `adb uninstall de.linefm.app.screenshots`.

Motive: Senderliste, Player, Verlauf, Favoriten, Wecker, Widget auf dem Startbildschirm, Sperrbildschirm und Mediensteuerung in der Benachrichtigung, Android Auto (Desktop Head Unit, falls installiert).
