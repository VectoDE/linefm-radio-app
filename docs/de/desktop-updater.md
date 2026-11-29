# Desktop-Updater und Hinweis auf neue Web-Versionen

English version: [docs/en/desktop-updater.md](../en/desktop-updater.md)

## Wo der Updater läuft

| Ausgabe | Updater |
|---|---|
| Direkter Download von der GitHub-Release-Seite: Windows-Setup (`…-windows-x64-setup.exe`), macOS-DMG (`…-macos-setup.dmg`), Linux-AppImage (`…-linux-x64-setup.AppImage`) | ja, wenn beim Bauen eingeschaltet |
| Windows-ZIP, MSIX zum Querladen, Linux `tar.gz`, `.deb`, `.rpm` und das App-AppImage (`…-linux-x64.AppImage`) | nie. Der Build-Workflow baut diese Pakete mit `--dart-define=UPDATER_ENABLED=false`; die Einstellungen zeigen nur den Link zur Release-Seite. Nur Setup-EXE, DMG und Setup-AppImage werden mit dem Wert aus `updater.yaml` neu gebaut, und nur wenn er `true` ist |
| Store-Builds (Microsoft Store, Mac App Store, Flathub, Snap, Google Play, App Store) | nie. Jeder Store-Build setzt `--dart-define=UPDATER_ENABLED=false`; Updates kommen über den Store |
| Android, iOS | nie (Updates über den Store) |
| Web | kein Updater, sondern ein Hinweis „Neu laden“ (siehe unten) |
| Lokale Builds ohne `APP_VERSION` | nie |

Der Schalter ist der Kompilier-Wert `UPDATER_ENABLED` (Standard `false`). Er kommt aus `config/updater.yaml` (`enabled`) über `tool/check_config.dart --defines` bzw. die Action `write-config`. Ist er `false`, legt die App den Update-Dienst gar nicht an: keine Anfrage an GitHub. Ein `--dart-define` auf der Befehlszeile wird nach den Werten aus `--dart-define-from-file` angehängt und gewinnt deshalb.

## Ablauf mit eingeschaltetem Updater

1. 20 Sekunden nach dem Start und danach alle 12 Stunden fragt die App `https://api.github.com/repos/VectoDE/linefm-radio-app/releases` ab. Andere Repositories, Adressen oder `http` lehnt sie ab. Die Anfrage enthält keine Version, keine Geräte- oder Nutzerkennung.
2. Sie wählt die neueste Version über der installierten, die zum Kanal passt (Einstellungen → Updates, sonst `channel` aus `updater.yaml`; `auto` = Stufe der installierten Version). Entwürfe zählen nie.
3. Sie **meldet** die Version nur. Laden startet erst nach „Herunterladen“. „Diese Version überspringen“ merkt sich die Version: Die Prüfung im Hintergrund meldet sie nicht wieder, eine neuere Version schon. „Jetzt suchen“ zeigt auch die übersprungene Version wieder an.
4. Beim Laden holt sie `SHA256SUMS.txt` und den Installer des Systems von `github.com`. Genau eine Weiterleitung auf `objects.githubusercontent.com` bzw. `release-assets.githubusercontent.com` ist erlaubt. Der Installer darf nicht größer sein als die von GitHub gemeldete Größe und höchstens 512 MiB.
5. Stimmt die SHA-256-Prüfsumme nicht oder fehlt sie, wird die Datei gelöscht und nichts installiert.
6. Der Installer startet erst nach „Installieren“ und einer Rückfrage. Installiert wird nie ohne Zustimmung.

## Warum der Standard „aus“ ist

`SHA256SUMS.txt` liegt im selben Release wie der Installer. Wer ein Release verändern kann, kann beide Dateien austauschen. Die Prüfsumme belegt also Vollständigkeit, nicht Herkunft. Die Release-Dateien tragen zwar Sigstore-Bundles (`<datei>.sigstore.json`, siehe [Release prüfen](../RELEASE-VERIFIZIEREN.md)), die App prüft sie aber nicht: Dafür müsste sie Zertifikatskette, Identität des Workflows und den Eintrag im Transparenzlog Rekor selbst prüfen, und dafür gibt es kein gepflegtes Dart-Paket.

Entschieden ist: Der Release-Workflow signiert `SHA256SUMS.txt` mit Ed25519 (Secret `UPDATER_ED25519_PRIVATE_KEY` in der Umgebung `release`), die App enthält den öffentlichen Schlüssel fest und glaubt den Prüfsummen erst nach geprüfter Signatur. Bis das umgesetzt ist, bleibt der Updater aus. Die Aufgabe steht im Projekt-Board unter dem Titel „Sign SHA256SUMS.txt with Ed25519 so the desktop updater can verify release origin“.

## Web: Hinweis auf eine neue Version

Der Service Worker (`web/sw.js`) installiert einen neuen Build und übernimmt die Seite. Die App fragt den Browser stündlich, ob sich `sw.js` geändert hat. Übernimmt ein neuer Service Worker eine Seite, die schon einen hatte, erscheint „Eine neue Version der App ist da“ mit „Neu laden“. Neu geladen wird nur nach dem Tippen. Diese Prüfung geht nur an den eigenen Server, nicht an GitHub.

## Datenschutz

Die Datenschutzerklärung (Abschnitt „Teilen und externe Links“) nennt die Anfrage an GitHub für die direkten Desktop-Downloads.
