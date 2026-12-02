# Screenshots

English version: [Screenshots](../en/screenshots.md).

Screenshots von allem im Projekt, immer nur die neuesten. Jeder Merge nach `main` ersetzt sie. Altes bleibt nicht liegen.

## Wo sie liegen

| Ort | Inhalt | Ersetzt |
|---|---|---|
| [Galerie](https://vectode.github.io/linefm-radio-app/screenshots/) | Alle Aufnahmen mit Filtern für Plattform, Sprache, Theme und Zustand | bei jedem Pages-Deploy |
| Branch `screenshots` | `gallery/` (alle Aufnahmen), `curated/` (kleine Auswahl für README und Store-Texte), `store/<Format>/` (Store-Größen), `social-preview.png`, `COVERAGE.md` | bei jedem Merge, als einzelner Orphan-Commit |
| Run-Artefakt `screenshots-result` | derselbe Inhalt, 14 Tage | je Lauf |

Der Branch wird jedes Mal von Grund auf neu angelegt, alte Bilder sind darin wirklich weg. Ersetzt wird nur dieser Branch, `main` bleibt geschützt.

## Bestandsaufnahme

`tool/screenshots/inventory.json` listet je Plattform jede Fläche, jeden Zustand, jedes Theme und jede Sprache, die es geben soll: Android Handy, Tablet und TV, iPhone, Windows, macOS, Linux, Web und die Installer (Windows, macOS, Linux, jeweils mit Deinstallation).

| Plattformgruppe | Flächen | Zustände |
|---|---|---|
| App-Bildschirme | Sender, Player, Verlauf, Favoriten, Wecker, Einstellungen, Über, Einwilligung, Rechtliches, Mini-Player, Update | Standard, dazu leer, ladend, Fehler, wo der Bildschirm sie hat |
| Web | Start-Shell, App-Start, Impressum, Datenschutz, Lizenz, Barrierefreiheit, Support | Standard |
| Installer | Willkommen, Optionen, Fortschritt, Abschluss, Deinstallation | Standard |

Jede Fläche wird hell und dunkel sowie auf Deutsch und Englisch erwartet, sofern das Inventar nichts anderes sagt (Web-Shell und Installer sind immer dunkel bzw. neutral). Dateiname: `<Plattform>/<Fläche>__<Zustand>__<Theme>__<Sprache>.png`.

Die Zusammenfassung des Screenshots-Workflows zeigt die Abdeckung: wie viele der erwarteten Aufnahmen je Plattform vorhanden sind. Was fehlt, steht in `COVERAGE.md` auf dem Branch.

## Wer was aufnimmt

| Plattform | Aufnahme | Ausgabe |
|---|---|---|
| Web (Shell und Infoseiten) | `tool/screenshots/web_screens.mjs` | `web` |
| Android | Emulator, `flutter drive` mit `test_driver/screenshots_driver.dart`, Debug-Build im Screenshot-Modus (Anwendungs-ID `de.linefm.app.screenshots`) | `android` (1080x2400), `android-tablet-7` und `android-tablet-10` (1440x2560 per `wm size`), `android-tv` (TV-Bild 1080p) |
| iOS | Simulator (iPhone Pro, iPad Pro 13 Zoll), `flutter drive` | `ios`, `ios-ipad` |
| Windows, macOS, Linux | `flutter test -d <System>` von `integration_test/screenshots_test.dart`, geschrieben aus der Flutter-Ansicht | `windows`, `macos`, `linux` |
| Installer | Widget-Test der Setup-Oberfläche (`installer/ui/test/screenshots_test.dart`), abgebildet durch `map_installer.py` | `installer-windows`, `installer-macos`, `installer-linux` |

`integration_test/screenshots_test.dart` steuert die echten App-Widgets mit den Demodaten des Screenshot-Modus durch Sender, Player, Verlauf, Favoriten (gefüllt und leer), Einstellungen, Wecker und Rechtliches, hell und dunkel sowie Deutsch und Englisch. Jeder Plattform-Job lädt seine Aufnahmen als Artefakt `shots-<Plattform>` hoch, der Publish-Job führt sie zusammen.

Die Demodatenquelle des Screenshot-Modus kann vier Situationen spielen (`ScreenshotScenario`: normal, laden, Fehler, leerer Verlauf). Der Capture-Test startet die App je Situation einmal, damit Sender und Player auch beim Laden und im Fehlerfall sowie der Verlauf leer aufgenommen werden. Außerdem öffnet der Test den Einwilligungsdialog, scrollt die Einstellungen zum Über-Abschnitt, zeigt den Mini-Player und, in Builds mit `UPDATER_ENABLED=true` (die Windows-Aufnahme), die Update-Hinweise „verfügbar“ und „bereit“. All das gibt es nur im Screenshot-Modus; Release-Builds enthalten nichts davon (Test `screenshot_providers_test.dart` und der Paketscan).

Noch offen: das DMG-Fenster des macOS-Installers. Die Abdeckungstabelle nennt jede Lücke.

## Screenshot-Modus nur in diesem Workflow

Der Screenshot-Modus ist in `screenshots.yml` erlaubt und sonst nirgends (Inhaberentscheidung). `tool/check_screenshot_mode.py --config` erzwingt das in der CI: Jeder andere Workflow sowie `config/` und `packaging/` dürfen ihn nicht einschalten, und `screenshots.yml` selbst darf keine Secrets, kein Signier- oder Schlüsselmaterial, keinen Release- oder Store-Build nutzen und nur `shots-*`- und `screenshots-result`-Artefakte hochladen. Die Aufnahme-Builds haben eine eigene Anwendungs-ID und berühren die normale App nie. Die Paketprüfungen der Release- und Store-Workflows bleiben und schlagen bei jedem Demo-Marker fehl.

## Galerie, Auswahl, Store-Formate

- `tool/screenshots/shots.py gallery` schreibt die Galerie (`index.html`, `gallery.css`, `gallery.js`, `manifest.json`): Filter, Live-Zähler, Alt-Texte und Bildgrößen für jede Aufnahme, ohne Inline-Skript (läuft unter der strengen Content Security Policy).
- `shots.py curate` kopiert die ausgewählten Aufnahmen (Inventar-Schlüssel `curated`) mit flachen Namen (`<Plattform>-<Fläche>-<Theme>-<Sprache>.png`).
- `store_formats.py` passt die ausgewählten Aufnahmen in die Store-Größen aus `store_formats.json` ein (Google Play Handy, Tablet und TV, App Store iPhone, iPad und Mac, Microsoft Store). Bilder werden eingepasst, nie gestreckt oder beschnitten. Größen und die Regel dahinter stehen in dieser Datei; sie wurden am 2. Dezember 2026 gegen die offiziellen Seiten geprüft (Google-Play-Console-Hilfe, App Store Connect Screenshot-Spezifikationen, Microsoft Learn, Flathub-Richtlinien). Flathub verbietet bearbeitete Screenshots ("Do not edit the screenshot, crop it, add text, or include promotional graphics") und verlangt Titelleiste, Schatten und runde Ecken eines unter Linux aufgenommenen Fensters, höchstens 1000x700 (2000x1400 HiDPI). Ein gezeichneter Rahmen ist deshalb nicht zulässig; der Linux-Job fotografiert stattdessen das echte Fenster (`linux_window_shot.sh`: Xvfb, openbox für die Titelleiste, picom für den Schatten, Fenster auf 1000x700, Schatten durch Aufnahme auf Schwarz und Weiß transparent) und das Format `flathub-desktop` kopiert die Datei unverändert. In der CI noch nicht geprüft: die runden Ecken (openbox und picoms xrender-Backend lassen sie evtl. eckig) und das Aussehen des openbox-Themes.
- Die Auswahl liegt auf dem Branch, nicht in `main`: `main` ist geschützt, und ein Bot-Commit je Merge würde den nächsten Lauf auslösen.

## Social Preview

`tool/screenshots/social_preview.mjs` rendert die Vorschau (1280 mal 640) aus App-Icon, Claim und den neuesten Aufnahmen von Handy und Desktop (solange keine Aufnahme existiert, steht die Senderlogo-Wand). Die Datei liegt als `social-preview.png` auf dem Branch. GitHub hat keine API für das Social Preview des Repositorys, deshalb lädt der Inhaber sie im Browser hoch (Settings, General, Social preview).

## Prüfungen

- `test/tool/test_screenshots.py`: Inventar, Benennung, Abdeckung, Galerie, Auswahl, Store-Größen.
- `tool/screenshots/gallery.test.mjs`: Playwright-Test der Galerie (Filter, URL-Zustand, Alt-Texte, Beschriftungen). Aufruf: `cd tool/screenshots && npm ci --ignore-scripts && npx playwright install chromium && node --test gallery.test.mjs` (unter Windows mit `BROWSER_CHANNEL=msedge`).

## Flathub: auf einen Tag festgelegte Links

Flathub akzeptiert keine Screenshot-Links auf einen Branch, und der Branch `screenshots` wird bei jedem Merge ersetzt. Die Metainfo im Repository zeigt auf den Branch (`raw.githubusercontent.com/.../screenshots/store/flathub-desktop/...`). Bei jedem Release legt der Job `pin-screenshots` in `flathub-prep.yml` den Tag `screenshots-<Version>` auf den Branch-Commit dieses Moments, und `prep` schreibt die Links in der Flathub-Kopie der Metainfo auf diesen Tag um und prüft, dass jedes Bild antwortet. Der Tag hält Commit und Bilder erreichbar. Die Tag-Regel `release-tags` gilt nur für `refs/tags/v*`, `screenshots-*`-Tags werden also nicht blockiert (geprüft am 2. Dezember 2026); die Branch-Regel gilt nur für den Standard-Branch.
