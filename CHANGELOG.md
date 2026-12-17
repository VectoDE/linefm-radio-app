# Changelog

Alle nennenswerten Änderungen an LINEFM Radio stehen hier. Das Format folgt [Keep a Changelog](https://keepachangelog.com/de/1.1.0/), die Versionen folgen [Semantic Versioning](https://semver.org/lang/de/).

## [Unreleased]

Änderungen seit dem letzten Release stehen hier, bis das nächste Release erscheint. Der Release-Ablauf erzeugt den Eintrag je Release (`tool/release/changelog.py`) und legt die fortgeschriebene Datei als Artefakt `changelog` am Lauf ab.

### Hinzugefügt

- Jede Seite der Web-Version hat jetzt ein eigenes Vorschaubild für geteilte Links, auf Deutsch und Englisch, für Messenger, soziale Netzwerke und X.

### Geändert

- `sentry_flutter` auf 10.8.0 aktualisiert (#208); der iOS-Nullability-Fix aus getsentry/sentry-dart#4234 ist darin enthalten, die zugehörigen Build-Log-Allowlist-Einträge sind entfernt.

## [0.1.10] - 2026-11-30

Keine für Nutzer sichtbaren Änderungen.

## [0.1.9] - 2026-11-30

Keine für Nutzer sichtbaren Änderungen.

## [0.1.8] - 2026-11-30

Keine für Nutzer sichtbaren Änderungen.

## [0.1.7] - 2026-11-30

### Hinzugefügt

- Die Rechtsseiten der Web-Version liegen jetzt unter /legal-notice/ und /privacy/. Alte Links auf /impressum/ und /datenschutz/ leiten automatisch weiter.

## [0.1.6] - 2026-11-30

Keine für Nutzer sichtbaren Änderungen.

## [0.1.5] - 2026-11-30

### Geändert

- Android frame times via SurfaceFlinger and Poppins font subset

### Behoben

- Keine Änderung in der App: Die Messung der Bildzeiten auf Android im Testlauf liefert jetzt Werte.

## [0.1.4] - 2026-11-30

### Hinzugefügt

- name the developer as linked Tim Hauke
- move the about page into the settings
- link the accessibility statement from the settings footer
- link the license and support pages from the metainfo and check them in CI

### Geändert

- strip carriage returns from the saved layer list
- keep the raw SurfaceFlinger output as evidence
- read frame times from the BLAST child layer
- ship Poppins as a subset without Devanagari
- accept only expected layer names and quote them for the device shell
- measure frame times through SurfaceFlinger latency
- size the desktop LCP limit for the slowest hosted runner

### Behoben

- leave link syntax inside inline code untouched
- type the run-time fontTools objects for pyright
- pin every fontTools wheel the runners can pick and refresh switch goldens
- give the static pages an icon link

## [0.1.3] - 2026-11-29

Keine für Nutzer sichtbaren Änderungen.

## [0.1.2] - 2026-11-29

Keine für Nutzer sichtbaren Änderungen.

## [0.1.1] - 2026-11-29

Keine für Nutzer sichtbaren Änderungen.

## [0.1.0] - 2026-11-29

Erste Version, eine GitHub-Vorabversion. Noch in keinem Store veröffentlicht.

### Hinzugefügt

- Live-Wiedergabe von LineFM +MAIN, +RAP, +GAMING und +LOFI sowie der Partnersender Radio3FM und FobFM, mit Sendername, aktuellem Titel und Cover.
- Hintergrundwiedergabe mit Mediensteuerung (Sperrbildschirm, Kopfhörertaste, Medientasten).
- Favoriten für Songs und Sender, Teilen und Export. Verlauf der zuletzt gespielten Titel.
- Sleeptimer (15, 30, 45, 60 Minuten) und Radiowecker mit Sender und Ersatz-Alarmton.
- Android: Homescreen-Widget, Android Auto, Chromecast.
- Desktop: Tray-Symbol, Mini-Fenster, Tastenkürzel.
- Desktop: eigene Fenster-Titelleiste im App-Design (Logo, Name, Farben aus Dunkel und Hell). Windows und Linux mit eigenen Knöpfen für Minimieren, Maximieren und Schließen, Snap-Layouts von Windows 11 inklusive; macOS behält die Ampeln links.
- Deep Links `https://app.linefm.de/?station=<sender>` und `linefm://play?station=<sender>`.
- Deutsch und Englisch, heller und dunkler Modus. In den Einstellungen wählbar: Systemsprache, Deutsch oder English, sofort wirksam und gespeichert. Wecker-Benachrichtigungen, Tray-Menü, Auto-Menü, Widget und Favoriten-Export folgen der gewählten Sprache. Alle sichtbaren Texte stehen in den ARB-Dateien, auch die Spaltenköpfe des Favoriten-Exports und die Ordnernamen des Auto-Menüs.
- Web-Version mit Service Worker, Sicherheits-Headern und Hosting-Konfigurationen für nginx, Traefik, Cloudflare Pages und Plesk.
- Optionale, selbst gehostete Telemetrie (Umami, GlitchTip) nach Einwilligung.
- Rechtstexte (Entwurf) und Erklärung zur Barrierefreiheit (Entwurf), die Erklärung auch über die Fußzeile der Einstellungen erreichbar.
- Pipelines für Build, Release und Store-Upload (GitHub Actions).
- Anleitung [Bauen und Starten](docs/BUILD-AND-RUN.md) für Betreiber: Bau über GitHub Actions, lokal bauen, Ergebnisse öffnen. Start-Skripte `tool/build.ps1` und `tool/build.sh`.

- Konfigurationsordner `config/`: thematisch getrennte YAML-Dateien mit Kommentar über jedem Schlüssel, im Repository nur als vollständige `*.example.yaml` (Ausnahme: die Senderliste). Prüfwerkzeug `tool/check_config.dart`, läuft in der CI. Anleitung [Konfiguration](docs/CONFIGURATION.md).
- Schalter `showListenerCount` in `config/features.yaml`: Die Hörerzahl im Player ist optional und standardmäßig aus.

### Geändert

- iOS braucht mindestens iOS 16 (geplant war iOS 13). Das Google Cast SDK für Chromecast verlangt ab Version 4.8.6 iOS 16. Bis das Cast-Plugin das selbst erklärt, ist das SDK auf 4.8.4 festgelegt.
- Die Senderliste steht in einer einzigen Datei, `config/stations.yaml`, statt im Code. Die App lädt beim Start im Hintergrund die aktuelle Fassung von einer festen eigenen Adresse (`STATIONS_URL`) nach; ist sie nicht erreichbar, gilt die mitgelieferte Liste. Favoriten, Wecker und Links auf einen entfernten Sender führen zu keinem Fehler. Anleitung [Sender verwalten](docs/MANAGING-STATIONS.md), Entscheidung in [ADR 0008](docs/adr/0008-station-list-as-config-file.md).

- Der Web-Postbuild entfernt Sourcemaps, Debug-Symbole und ungenutzte Engine-Varianten. Der Ausrollordner schrumpft von 49,5 auf 33,3 MB, der Startsatz bleibt gleich.
- Der Service Worker legt beide Caches pro Build an und räumt alte Caches beim Update ab.
- Manifest-Dateien (`AssetManifest.*`, `FontManifest.json`, `NOTICES`) werden nicht mehr einen Tag gecacht, sondern bei jedem Aufruf geprüft.
- Komprimierung deckt jetzt Schriften und `application/octet-stream` ab.
- Der Speicher-Hinweis erscheint nur noch im Browser als Banner. In der App (Android, iOS) und auf dem Desktop (Windows, macOS, Linux) öffnet sich beim ersten Start stattdessen ein Popup, das mit „Verstanden“ bestätigt werden muss. Zurück, Esc und ein Tipp daneben schließen es nicht. Der Datenschutz-Link öffnet die Seite, danach steht das Popup weiter offen. Reihenfolge beim Start: Ladebildschirm, Speicher-Hinweis, Einwilligung, Autoplay. „Speicher löschen“ bringt das Popup zurück.

### Sicherheit

- Die selbst gehostete GlitchTip-Instanz startet mit ausgeschalteter Registrierung.
- Die Telemetrie-Container laufen ohne Linux-Capabilities und mit `no-new-privileges`.
- `security.txt` und `SECURITY.md` ergänzt. OCSP-Stapling im nginx-Beispiel ausgeschaltet.

### Bekannt

- Apple (iOS, macOS-Store, CarPlay, AirPlay) ist im Code vorbereitet, aber nicht Teil der ersten Veröffentlichung.
- Gerätetests auf Android, Linux und macOS stehen aus (siehe `docs/RELEASE-CHECKLIST.md`).
