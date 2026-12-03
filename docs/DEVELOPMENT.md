# Entwicklung

Für Entwickler, die LINEFM Radio bauen, testen oder erweitern. Betreiber lesen stattdessen [SETUP.md](SETUP.md). Der Quellcode ist sichtbar, aber nicht frei lizenziert (alle Rechte vorbehalten, siehe [README](../README.md)).

## Voraussetzungen

| Werkzeug | Version | Hinweis |
|---|---|---|
| Flutter | 3.50.0 (Dart 3.14) | `pubspec.yaml` verlangt `sdk: ^3.14.0` und `flutter: >=3.50.0` |
| Git | aktuell | |
| Android | JDK 17, Android SDK (Plattform 37 (`compileSdk`) und höher, Build-Tools) | Lizenzen mit `flutter doctor --android-licenses` bestätigen |
| Windows | Visual Studio 2022 mit Workload "Desktop development with C++", **Rust** (rustup) | siehe unten |
| Linux | Flutter-Linux-Pakete (clang, cmake, ninja, pkg-config, GTK 3), libmpv | ungetestet, kein Linux-Rechner in der bisherigen Entwicklung |
| macOS und iOS | Xcode, CocoaPods | ungetestet, kein Mac in der bisherigen Entwicklung |
| Web | Chrome | |

Schnellstart:

```bash
flutter pub get
flutter analyze --fatal-infos
flutter test
flutter run -d chrome        # oder windows, android, ...
```

### Flutter-Version: eine Quelle

Die Version steht in `.fvmrc` (`3.50.0`). FVM liest die Datei, wenn du es nutzt (`fvm use`, optional, nicht nötig). Dieselbe Version steht an vier weiteren Stellen: im Standardwert von `.github/actions/setup-flutter/action.yml` (CI), in `.devcontainer/Dockerfile`, als Untergrenze in `pubspec.yaml` und in der Tabelle oben. Der Test `test/tool/flutter_version_test.dart` schlägt fehl, sobald eine Stelle abweicht, und prüft auch, dass kein Workflow eine eigene Version setzt. Ein Flutter-Update ändert alle Stellen in einem Änderungsvorschlag. Bei dem neuen Dockerfile zusätzlich die Prüfsumme aus `https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json` übernehmen (Feld `sha256` der Version).

### Copyright-Jahre: eine Quelle

Das erste Jahr und ob die Zeile bis zum Baujahr weiterläuft, stehen nur in `config/copyright.yaml` (ersatzweise `config/copyright.example.yaml`, siehe [Konfiguration](CONFIGURATION.md#copyright-zeile)). Windows (`cmake/copyright.cmake`), Web (`tool/web_postbuild.dart`) und macOS lesen sie und hängen bei `continuing: true` das Baujahr an (`2026` oder `2026-2027`). macOS bekommt die Jahre aus `Copyright.xcconfig`, die `dart tool/copyright_xcconfig.dart` vor jedem `flutter build macos` schreibt (nicht eingecheckt, `AppInfo.xcconfig` hat die Rückfallzeile mit dem ersten Jahr). `LICENSE` bleibt bewusst statisch beim ersten Jahr. `python3 tool/check_copyright.py` (CI, Job „Analyze“) schlägt fehl, wenn eine Stelle ein eigenes Jahr trägt oder ein macOS-Build den Generator auslässt. Neues Startjahr: nur `firstYear` und `LICENSE` ändern.

### Aufgaben-Starter: `tool/task.dart`

Ein Einstieg für alle Systeme (Windows, Linux, macOS), ohne zusätzliche Programme:

```bash
dart tool/task.dart help           # alle Aufgaben
dart tool/task.dart check          # Format, Analyzer, Tests, wie die CI
dart tool/task.dart test test/tool/task_test.dart
dart tool/task.dart web-build      # Build, Ersatzschriften, Postbuild
```

| Aufgabe | Was sie tut |
|---|---|
| `pub-get` | `flutter pub get --enforce-lockfile` |
| `format`, `format-check` | `dart format` ändernd bzw. nur prüfend |
| `analyze` | `flutter analyze --fatal-infos` |
| `test [Pfade]` | `flutter test`, alle oder die genannten Dateien |
| `gen-l10n` | `flutter gen-l10n` |
| `store-metadata [--write]` | Store-Metadaten prüfen oder aus `docs/STORE-LISTINGS.md` neu erzeugen |
| `web-build` | Web-Build wie in der CI (braucht `config/app.json`) |
| `check` | `format-check`, `analyze` und `test` nacheinander |

Bewusst `dart tool/task.dart` und nicht `dart run`: `dart run` baut die Native-Asset-Hooks der Abhängigkeiten mit (unter Windows Rust, unter Linux GTK) und braucht dafür lange. Der Starter selbst nutzt nur `dart:`-Bibliotheken.

### Dev-Container

`.devcontainer/` richtet in VS Code (Erweiterung "Dev Containers") oder in GitHub Codespaces eine Linux-Umgebung ein: Ubuntu 24.04 (Basisimage per Digest gepinnt), Flutter aus dem offiziellen Archiv mit geprüfter SHA-256, die Linux-Build-Pakete aus `.github/actions/linux-deps` und die Dart- und Flutter-Erweiterungen. Beim Anlegen läuft `flutter pub get --enforce-lockfile`.

Was der Container kann: Analyse, Tests, Formatierung, Web-Build, Linux-Desktop-Build (ohne Anzeige, also Build ohne Start). Was er nicht kann: Android (kein Android SDK enthalten), Windows, macOS und iOS. Dafür brauchst du den jeweiligen Rechner. Dependabot hält den Digest des Basisimages aktuell. **Der Container ist noch nicht auf einem Rechner gebaut worden** (kein Docker in der bisherigen Entwicklung). Der erste Aufbau zeigt, ob die Pakete und die Prüfsumme stimmen.

### Store-Texte und fastlane-Struktur

`docs/STORE-LISTINGS.md` ist die Quelle der Wahrheit für die Store-Texte. `fastlane/metadata/` (Google Play unter `android/<Sprache>/`, App Store unter `<Sprache>/`) wird daraus erzeugt:

```bash
dart tool/task.dart store-metadata --write   # nach jeder Textänderung
dart tool/task.dart store-metadata           # prüfen
```

`test/tool/store_metadata_test.dart` prüft Zeichenlimits (Google Play: 30 / 80 / 4000, App Store: 30 / 30 / 4000, Schlüsselwörter 100 Bytes), Vollständigkeit in Deutsch und Englisch und dass beide Seiten übereinstimmen. Die Quellen der Limits stehen im Kopf von `tool/store_metadata.dart`. fastlane selbst ist nicht installiert und nicht nötig, die Pipelines laden ohne fastlane hoch ([stores-pipelines.md](stores-pipelines.md)). Die Struktur folgt nur den Dateinamen von `supply` und `deliver`, damit ein späterer Umstieg ohne Umbau geht. Die Angaben für die Datenschutz-Formulare der Stores stehen in [STORE-PRIVACY-DISCLOSURES.md](STORE-PRIVACY-DISCLOSURES.md).

### UI-Bibliothek: material_ui

Die App importiert `package:material_ui/material_ui.dart` und **nicht** `package:flutter/material.dart`. Das gilt für alle Dateien unter `lib/` und `test/`. Lokalisierungs-Delegates kommen aus `material_ui` (`GlobalMaterialLocalizations.delegates`).

### Windows: Rust und MAX_PATH

- `smtc_windows` (Windows-Mediensteuerung) ist über `flutter_rust_bridge` angebunden und baut Rust-Code. Ohne Rust (`rustup`, Pfad `%USERPROFILE%\.cargo\bin`) scheitert `flutter build windows`.
- In `pubspec.yaml` steht ein `dependency_overrides` auf `flutter_rust_bridge: 2.11.1`. `smtc_windows` ist gegen diese Version erzeugt, neuere brechen die Laufzeitprüfung der Brücke. Beim Aktualisieren prüfen, nicht blind anheben.
- Der Windows-Build scheitert bei langen Pfaden (MAX_PATH, 260 Zeichen), zum Beispiel in einem tief verschachtelten Git-Worktree. Lösung: aus einer **kurzen Kopie** bauen.

```powershell
git worktree add C:\lf29 <branch>
cd C:\lf29
flutter build windows --release --dart-define-from-file=config/app.json
cd ..
git worktree remove --force C:\lf29
```

  Alternativ den Pfad kürzen oder lange Pfade in Windows aktivieren (Registry `LongPathsEnabled`). Die CI nutzt einen kurzen Checkout-Pfad.

## Konfiguration: `--dart-define-from-file`

Alle Laufzeiteinstellungen kommen beim Build über `--dart-define-from-file=config/app.json`. Die Datei entsteht aus `config/app.yaml` und `config/features.yaml` (Vorlagen `*.example.yaml`) mit `dart run tool/check_config.dart --defines config/app.json`. Alle drei sind in `.gitignore`. Siehe [Konfiguration](CONFIGURATION.md).

```bash
cp config/app.example.yaml config/app.yaml
dart run tool/check_config.dart --defines config/app.json
flutter run -d windows --dart-define-from-file=config/app.json
```

| Schlüssel | Bedeutung |
|---|---|
| `APP_ENV` | Umgebung (die Version kommt aus dem Release) |
| `WEB_BASE_URL` | Basis für Share-Links und kanonische URL, Standard `https://app.linefm.de` |
| `UMAMI_URL`, `UMAMI_WEBSITE_ID`, `SENTRY_DSN`, `SENTRY_ENVIRONMENT`, `FIREBASE_*` | Telemetrie, siehe [telemetry.md](telemetry.md) |
| `WS_ENABLED` | laut.fm-WebSocket, Standard `false` (siehe unten) |
| `GSC_VERIFICATION` | Search-Console-Token für die Web-Version |
| `TRUST_GRIDINSOFT_URL` | Link für das Gridinsoft-Badge, leer = kein Badge |
| `TRUST_TRUSTPILOT_URL`, `TRUSTPILOT_BUSINESS_UNIT_ID`, `TRUSTPILOT_TEMPLATE_ID` | kommen aus `config/trustpilot.yaml` (nicht aus `app.yaml`), leer = Trustpilot aus, siehe [Konfiguration](CONFIGURATION.md#trustpilot) |

Die Werte sind im Binary lesbar. Keine Geheimnisse hinein. Ohne Telemetrie-Werte sendet die App nichts.

## Bauen

| Ziel | Befehl |
|---|---|
| Android APK | `flutter build apk --release --dart-define-from-file=config/app.json` |
| Android App Bundle | `flutter build appbundle --release --dart-define-from-file=config/app.json` |
| Windows | `flutter build windows --release --dart-define-from-file=config/app.json` |
| Web | siehe [hosting-overview.md](hosting-overview.md): `flutter build web --release --wasm --no-web-resources-cdn ...` und danach `dart run tool/web_postbuild.dart build/web` |
| Linux, macOS, iOS | `flutter build linux`, `macos`, `ipa` (ungetestet) |

- Android signiert nur, wenn `android/key.properties` existiert, sonst entsteht ein unsigniertes Release. Details: [packaging/android/SIGNING.md](../packaging/android/SIGNING.md).
- Verpackung für die Verteilung (eigener Windows-Installer in `installer/windows`, MSIX, Flatpak, Snap, DMG, iOS-Export): [packaging/README.md](../packaging/README.md).
- `flutter build` schreibt `lib/l10n/gen/*` mit anderen Zeilenenden neu. Diese Änderungen nicht committen, zurücksetzen.
- App-Icons entstehen aus einer Quelle mit `tool/generate_icons.sh` (Quelle `assets/branding/source/`). Das Icon wird technisch skaliert, nicht verändert.
- Übersetzungen: `lib/l10n/app_de.arb` ist die Vorlage, `app_en.arb` die zweite Sprache. `flutter gen-l10n` erzeugt `lib/l10n/gen/`. Jeder Schlüssel muss in beiden Sprachen stehen (CI-Job und `test/app/language_test.dart` prüfen das). Neue sichtbare Texte kommen immer in die ARB-Dateien, nie als Literal in den Code. Texte ohne BuildContext (Wecker, Tray, Auto-Menü) holen `systemLocalizations()` aus `lib/l10n/system_l10n.dart`; das berücksichtigt die in den Einstellungen gewählte Sprache.

## Tests

```bash
dart format --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
```

- Python-Werkzeuge in `tool/` und ihre Tests in `test/tool/` prüft die CI zusätzlich mit Pyright (Modus `standard`, `pyrightconfig.json`, Version fest über `tool/pyright/package-lock.json`). Lokal: `cd tool/pyright && npm ci --ignore-scripts && npx --no-install pyright --project ../../pyrightconfig.json`. Typfehler werden im Code behoben, nicht mit Ignore-Kommentaren übergangen.
- `test/` spiegelt die Struktur von `lib/`: `domain`, `data`, `services`, `features`, `platform`, `ui`, `app`, `tool`. Netzwerk-Fixtures liegen in `test/fixtures/`.
- Getestet wird, was absichert: Logik, Parser, Regeln, Wecker-Berechnung, Sleeptimer, Deep Links, Persistenz, Verdrahtung. Reine Optik nur über Goldens.
- Dienste werden über Provider mit Fakes ersetzt (siehe `test/app/app_host.dart` und `test/features/feature_host.dart`). Echtes Netzwerk gibt es in Tests nicht.
- Goldens (Bildvergleich) prüfen die Kernkomponenten in Dark und Hell: Stationskarte, Play-Knopf, Mini-Player, Player, Favoriten-Herz mit Badge, Einstellungs-Schalter, Knöpfe, Abschnittsüberschrift, Dialog, Sheet, App-Rahmen (Header, Navigation) und Einstellungen sowie Verlauf und Favoriten. Dateien: `test/ui/components_golden_test.dart`, `test/app/shell_golden_test.dart`, `test/features/history_favorites_golden_test.dart`; Bilder je Test in `goldens/<name>_dark.png` und `goldens/<name>_light.png` daneben.

### Goldens aktualisieren

Referenzbilder hängen von der Rasterung der Plattform ab. Sie gelten deshalb nur dort, wo sie entstanden sind: auf dem CI-Runner des Jobs „Golden tests (Windows)“ (`windows-latest`). Die Tests tragen das Tag `golden` (`dart_test.yaml`) und enden auf `_golden_test.dart`; der normale Testjob lässt sie aus.

- Lokal laufen sie durch (Layout, keine Ausnahmen), vergleichen aber keine Pixel und werden so nicht fälschlich rot. Die Meldung „Golden comparison skipped“ steht im Log. Mit `GOLDENS=1` (PowerShell: `$env:GOLDENS=1`) erzwingst du den Vergleich auch lokal; auf Windows 11 waren die Bilder bei der Einführung byte-gleich zu denen der CI, auf anderen Systemen sind Abweichungen zu erwarten.
- Feste Bedingungen machen die Bilder reproduzierbar: echte App-Schriften aus dem Font-Manifest (nicht Ahem), Fenstergröße fest bei Pixelverhältnis 1, Lauftext aus, keine Netzbilder (Fakes, Senderlogos ohne Netz), Sender ohne ladbares Logo zeigen das Kürzel.
- Nach einer gewollten Änderung der Darstellung:
  1. Branch pushen. Der Job „Golden tests (Windows)“ wird rot und lädt das Artifact `golden-kandidaten` (alle Bilder, auf dem Runner neu erzeugt) und `golden-failures` (Unterschiede je Bild) hoch.
  2. Artifact laden: `gh run download <run-id> -n golden-kandidaten -D tmp-goldens`, die PNGs unter `test/**/goldens/` kopieren.
  3. Die Bilder im Diff ansehen, nur gewollte Änderungen committen, pushen. Der Job wird grün.
- Alternativ lokal auf Windows 11: `flutter test --update-goldens test/ui/components_golden_test.dart` (je Datei), Bilder prüfen und committen. Die CI bleibt maßgeblich: stimmt sie nicht überein, gilt das Artifact.
- Ein neuer Golden-Test braucht das Tag (`@Tags(<String>['golden'])` und `library;` ganz oben), den Dateinamen `*_golden_test.dart` und `setUpAll(prepareGoldens)` aus `test/golden_support.dart`.

### Windows-Integrationstest

`integration_test/windows_app_test.dart` startet die echte App in einem echten Windows-Fenster (Netzwerk-Fakes für laut.fm, kein Audio) und prüft Senderwechsel, Sprachwechsel mit fester Rail-Breite und die eigene Titelleiste (Maximieren, Doppelklick, Minimieren, Schließen in den Tray, Größe setzen). Er läuft nur in der CI (Workflow `itest-windows.yml`, bei Änderungsvorschlag und manuell), nicht lokal. Die Bilder je Schritt liegen im Artifact `windows-itest-screens`: `gh run download <run-id> -n windows-itest-screens -D tmp-itest`. Nicht geprüft werden Ziehen, Andocken und Snap-Layouts (echte Mauseingaben des Betriebssystems).

### Coverage

Der Job „Tests“ der CI misst Zeilen- und Zweigabdeckung und verlangt 100 % in jeder gemessenen Datei (Gate im Schritt „Evaluate coverage (100 % gate, per file, HTML)“). Lokal nicht nötig; nur in der CI ausführen.

- Gemessen werden sechs Quellen, jeder für sich mit 100 % Zeilen und Zweigen:
  - `lib/` auf der VM (`flutter test --coverage --branch-coverage`, ohne Golden-Tests), dazu der Import-Lauf (`test/zz_coverage_all_test.dart`, nur in der CI erzeugt), der ungeladene Dateien mit 0 % in den Wert holt.
  - Compile-Zeit-Schalter (`UPDATER_ENABLED`, `SCREENSHOT_MODE`, `LINEFM_PERF_MARKS`) bleiben Konstanten, damit Release-Builds den toten Code verlieren. Tests für den eingeschalteten Zustand tragen das Tag `define-updater`, `define-screenshot-mode` bzw. `define-perf-marks`; der Standardlauf schließt sie aus, ein zweiter Lauf setzt den passenden `--dart-define`, und die Treffer werden zum Standardlauf addiert. Lokal: `flutter test --tags define-updater --dart-define=UPDATER_ENABLED=true`.
  - Reine Browser-Dateien (`*_web.dart`, `package:web`, `dart:js_interop`): Tests unter `test/web` mit `@TestOn('browser')`, gemessen mit `dart test -p chrome --coverage`. `flutter test --platform chrome` liefert keine Coverage. Zweigabdeckung ist dort eine strukturelle Grenze: `dart test -p chrome` liefert nur Zeilentreffer, keine Zweigdaten. Pflicht bleibt 100 % der Zeilen, und jeder Zweig hat einen eigenen Testfall; nachweisen lässt sich die Zweigabdeckung dieser Dateien maschinell nicht. Fehlt eine `*_web.dart` in der Messung, ist das Gate rot.
  - Dart-Werkzeuge `tool/*.dart` mit `dart test --coverage` (`flutter test` meldet nur `lib/`). Diese Tests importieren `package:test/test.dart`.
  - Einrichtungsprogramm `installer/ui` und jedes Paket unter `packages/` mit `flutter test --coverage --branch-coverage` im eigenen Ordner.
  - Python-Werkzeuge `tool/*.py` mit pytest und pytest-cov über `test/tool` (beide Teststile). Versionen per Hash in `tool/coverage/requirements.txt`.
- Einzige Ausnahme: generierter Code unter `lib/l10n/gen/`. Er kommt aus `flutter gen-l10n` und wird im Job „Check translations“ auf Aktualität geprüft; Tests dafür testen den Generator, nicht die App. Weitere Ausschlüsse gibt es nicht, auch keine `coverage:ignore`-Kommentare.
- Dateien ohne Messdaten (z. B. reine Exporte oder Konstanten) stehen im Bericht unter „Without measurement data“. Der Import-Lauf lädt jede VM-fähige Datei; fehlt sie trotzdem, hat sie keine ausführbare Zeile.
- Auswertung: `tool/coverage_report.py` (Standardbibliothek). Es führt mehrere lcov-Dateien zusammen, wandelt Windows-Pfade (Backslashes, absolute Pfade) in relative Pfade um, verwirft Zweige ohne Zeilendatensatz (sonst bricht genhtml ab) und schreibt `summary.md`, `total.txt`, `unmeasured.txt` und `lcov.filtered.info`.
- Bericht: Tabelle je Teil in der Job-Zusammenfassung, HTML-Bericht für `lib/` im Artifact `coverage-html`, Rohdaten und Berichte aller Teile in `coverage-lcov`.
- Check „Coverage darf nicht sinken“: Auf Änderungsvorschläge vergleicht der Job zusätzlich die Zeilenabdeckung von `lib/` mit dem letzten erfolgreichen main-Lauf (Toleranz 0,10 Prozentpunkte).
- Auswertung lokal nachstellen (mit vorhandener `lcov.info`, auch unter Windows): `python tool/coverage_report.py --lcov coverage/lcov.info --scan lib --min 100 --out coverage/report`.

- Schwere Builds (APK, Windows, Web) laufen nicht parallel zu `flutter test`, das braucht viel Arbeitsspeicher.
- Eine Live-Probe der laut.fm-Schnittstelle liegt in `tool/dev/now_playing_probe.dart`.

## CI bei gestapelten Änderungsvorschlägen (Stacks)

Ein Stack aus `gh stack` besteht aus Branches `stack/…`, die aufeinander aufbauen. Der oberste Änderungsvorschlag enthält alle Änderungen der darunterliegenden. Damit nicht jeder Änderungsvorschlag des Stacks die komplette CI mit rund 60 Jobs startet, gilt:

- Jeder Änderungsvorschlag führt die neun Pflichtprüfungen des Rulesets `main-schutz` vollständig aus: Analyze (format + analyzer), Tests, Golden tests (Windows), Check translations, Web build (smoke), axe (WCAG 2.2, Web), CodeQL actions, OSV (pubspec.lock, a11y tool), Secret scan (gitleaks). Sie haben keine Stack-Bedingung und werden nie übersprungen.
- Schwere Jobs ohne Pflichtstatus (Plattform-Builds, macOS, iOS, Emulator, Performance, Lighthouse, Proben, DAST, Last, Flatpak, Snap, Widget-Nachweise, Release-Prüfung) laufen bei einem Änderungsvorschlag aus einem Branch `stack/…` nur, wenn er das Label `full-ci` trägt. Das Label gehört auf den obersten Änderungsvorschlag des Stacks.
- Push auf `main`, Zeitpläne und manuelle Starts sind nicht betroffen.
- Die Log-Gates bleiben grün: übersprungene Jobs haben kein Protokoll und werden nicht gescannt.
- Das Label vor dem nächsten Push setzen. Ein nachträglich gesetztes Label startet nur den Build-Workflow neu; die übrigen Workflows sehen es erst beim nächsten Push.

## Architektur im Überblick

```
lib/
  main.dart        Startreihenfolge, runApp mit productionOverrides
  app/             App-Hülle, Provider, Shell (Navigation), PlayerController
  core/            Konfiguration (AppConfig), Uhr, Logging, Result
  domain/          Datenmodelle und reine Logik ohne Flutter-Abhängigkeit
                   (Station, Track, Favoriten, Wecker-Regeln, Sleeptimer, Einstellungen)
  data/            laut.fm-REST mit HTTP-Cache, iTunes-Cover, Live-Daten-Motor, Speicher
  services/        Schnittstellen und Implementierungen: audio, alarm, cast, share,
                   sleep_timer, telemetry, widgets
  platform/        Plattformbrücken: Deep Links, Desktop (Tray, Fenster, Hotkeys),
                   Web-Routen, AirPlay, CarPlay
  features/        Bildschirme: stations, player, mini_player, history, favorites,
                   settings, alarm, legal, consent, loader, storage_notice
  ui/              Design-System (Theme hell und dunkel, Tokens, Schriften), Widgets, Galerie
  l10n/            ARB-Dateien und generierter Code
android/ ios/ macos/ windows/ linux/ web/   Plattformprojekte
packages/linefm_firebase                      optionales Firebase-Paket (nicht in pubspec)
deploy/  Server-Konfiguration für das Web-Hosting
packaging/  Installer und Store-Pakete
tool/    Generatoren und Werkzeuge: Icons, Rechtstexte, Web-Postbuild, Firebase-Schalter,
         Store-Metadaten (store_metadata.dart), Aufgaben-Starter (task.dart)
```

### Provider (Riverpod)

State-Management ist `flutter_riverpod` 3. Alle Provider stehen in `lib/app/providers.dart`.

- Die **Standardwerte sind Stubs** ohne Netzwerk (`StubLautApi`, `NoopArtworkService`, `FakeNowPlayingRepository`). Dadurch starten Tests und Vorschauen ohne Aufbau.
- `main()` ersetzt sie über **`productionOverrides(...)`** durch die echten Dienste: laut.fm-Client mit Cache, iTunes-Cover mit dauerhaftem Cache, Live-Daten-Motor, System-Teilen, Wecker- und Sleeptimer-Dienste, Chromecast, Widget-Sync. Eigene Dienste kommen als weiterer Override hinein.
- Speicher (`lib/data/storage/`): Ohne bestätigten Speicher-Hinweis schreibt `SharedPrefsStore` nichts und liest Standardwerte. Zwei Ausnahmen, die auch ohne Bestätigung sofort dauerhaft gespeichert werden und in `PrefsKeys` stehen: „Cover laden: aus“ (`privacyPreferences`) und die gewählte App-Sprache (`explicitChoices`, nur ein Wert abweichend von der Systemsprache). Beide überstehen den Widerruf der Bestätigung; „Speicher löschen“ (`clearAll`) setzt die Sprache zurück, „Cover laden: aus“ bleibt. Neue Ausnahmen brauchen eine Begründung nach § 25 Abs. 2 Nr. 2 TDDDG und einen Absatz in `assets/legal/*/privacy.json` (danach `dart run tool/gen_legal_html.dart`).
- `main()` ruft vor `runApp` feste Init-Funktionen in dieser Reihenfolge: Schriftlizenzen, Konfiguration, `initAudio`, `initDesktop`, Speicher, Telemetrie samt Fehlerhandlern, `initAlarm`, `initCast`, `initHomeWidget`, `initDeepLinks`.
- Wiedergabe: `PlaybackService` kapselt `just_audio` und `audio_service` (Hintergrund, Sperrbildschirm, Medientasten, Android-Auto-Baum). Windows und Linux nutzen `just_audio_media_kit` (`media_kit`), Windows zusätzlich die Mediensteuerung über `smtc_windows`.
- Live-Daten: `LiveNowPlayingRepository` hält den Titel je Sender aktuell (siehe WebSocket-Entscheidung unten).
- Plattformcode wird über bedingte Importe getrennt (`*_io.dart`, `*_web.dart`, `*_stub.dart`), damit Web nicht an `dart:io` scheitert.

### Neue Funktion hinzufügen

1. Modell und Logik in `domain/` mit Test.
2. Dienst-Schnittstelle in `services/` oder `data/`, Fake für Tests.
3. Provider mit Stub in `providers.dart`, echter Dienst in `productionOverrides`.
4. Bildschirm in `features/`, Texte in beide ARB-Dateien.
5. `dart format`, `flutter analyze --fatal-infos`, `flutter test`.

## Eigene Fenster-Titelleiste (Desktop)

Windows, Linux und macOS zeigen statt der Systemleiste eine eigene Leiste im App-Design: Logo (Motiv des App-Symbols), Name „LINEFM RADIO“ in Syncopate, Hintergrund `background` wie der Header darunter, Dunkel und Hell. Web und Mobil sind nicht betroffen.

- Aufbau: `lib/platform/desktop/title_bar.dart` (Widget), `window_caption.dart` (plattformneutrale Schnittstelle `WindowCaptionControls`, Fakes in Tests), `window_caption_impl.dart` (Umsetzung mit window_manager 0.7 / nativeapi). `DesktopHost` setzt die Leiste über die App; der Baum um die App bleibt in jedem Zustand gleich.
- Ausblenden der Systemleiste: `WindowManagerDesktopWindow.init` ruft `setTitleBarStyle(TitleBarStyle.hidden)`. Schlägt das fehl, bleibt die Systemleiste und die App zeichnet keine eigene (`CaptionStyle.none`). Der native Fenstertitel („LINEFM | Radio“, Taskleiste, Alt+Tab, Einzelinstanz-Suche im Runner) bleibt unverändert.
- Windows: Eigene Schaltflächen Minimieren, Maximieren/Wiederherstellen, Schließen (46 × 40, Hover 8 %, gedrückt 12 %, Schließen rot `#C42B1C`, inaktives Fenster gedämpft). nativeapi lässt `WS_CAPTION`/`WS_SYSMENU` stehen und gibt nur das obere Band dem Inhalt: Rahmen, Schatten und runde Ecken von Windows 11, Größenänderung an allen Kanten (oben per Hit-Test), Andocken und Alt+Leertaste bleiben. Maximiert passt der Inhalt auf den Arbeitsbereich (kein 8-px-Überhang). `MaximizeButtonArea` meldet den Maximieren-Knopf als `HTMAXBUTTON`, damit die Snap-Layouts von Windows 11 beim Überfahren erscheinen. Ziehen, Doppelklick (maximieren/wiederherstellen) und Rechtsklick (Systemmenü) kommen von `DragToMoveArea`. Kein eigener Code im Runner nötig.
- Schließen: Der Knopf löst dieselbe Schließen-Anfrage aus wie die Systemleiste (`windowManager.close()` → `onWindowClose`): je nach Einstellung in den Tray oder Beenden.
- Linux: Die GTK-Dekoration entfällt (nativeapi blendet die Header-Bar aus bzw. schaltet die Dekoration ab, `linux/runner` bleibt unverändert). Weil der Fensterrahmen unter X11 dann fehlt, liefert `DragToResizeArea` 6 dp breite Griffe an Kanten und Ecken (aus bei maximiert, Vollbild, Mini-Fenster). Unter Wayland bewegt und skaliert der Compositor das Fenster über dieselben Aufrufe; einen Schatten zeichnet die App dort nicht.
- macOS: Titelzeile transparent und ausgeblendet, die Ampeln bleiben nativ links. Die Leiste ist 28 pt hoch (Systemhöhe, damit die Ampeln mittig stehen), Logo und Name beginnen bei 78 pt. Doppelklick folgt der Systemeinstellung (Zoomen/Minimieren).
- Vollbild und Mini-Fenster: Im Vollbild entfällt die Leiste. Das Mini-Fenster (rahmenlos) zeigt keine Leiste; beim Zurückwechseln stellt `exitMini` den versteckten Stil wieder her.
- Tastatur und Screenreader: Tab läuft wie bei nativen Titelleisten nur durch die App (der Navigator hält den Fokus in seinem Bereich), die Leiste steht also nie vor dem Hauptinhalt. Fenster-Aktionen per Tastatur gehen über das System: Alt+Leertaste (Systemmenü), Win+Pfeiltasten, Alt+F4. Screenreader erreichen die Schaltflächen über ihre Semantik (Knopf mit Namen), die Schaltflächen reagieren auch auf Enter und Leertaste, wenn sie den Fokus haben. Namen und Hinweisblasen kommen aus den ARB-Schlüsseln `windowMinimize`, `windowMaximize`, `windowRestore`, `windowClose` und folgen der gewählten App-Sprache. Logo und Name sind für Screenreader ausgeblendet, den Fenstertitel liest das System vor.
- Tests: `test/platform/desktop/title_bar_windows_linux_test.dart`, `test/platform/desktop/title_bar_macos_host_test.dart`.

## Deep Links: Wege pro Plattform

Format: `linefm://play?station=<slug>` und `https://app.linefm.de/?station=<slug>` (beliebiger Pfad). Gültige Slugs stehen in `lib/domain/stations_catalog.dart`. Alles läuft über `DeepLinks.dispatch` in `lib/platform/deep_links.dart` mit Puffer für den Kaltstart und Filter gegen doppelte Zustellung (2 Sekunden). Unbekannte Sender und fremde Schemata (z. B. `javascript:`) werden verworfen.

| Plattform | Weg |
|---|---|
| Web | Start-Adresse (`Uri.base`), vom `PlayerController` beim Start ausgewertet. Die Seite nutzt Pfad-URLs (`web_routes.dart`, `pushState`). |
| Android | Eigener Kanal `de.linefm.app/deep_links` in `MainActivity` (Start-Link und laufende Links). Flutters eigenes Deep-Linking ist abgeschaltet (`flutter_deeplinking_enabled=false`), damit nichts doppelt ankommt. Intent-Filter für `linefm://play` und `https://app.linefm.de`. `autoVerify` ist aus, bis `assetlinks.json` auf dem Server liegt (siehe [SETUP.md](SETUP.md), Abschnitt 2.8). Quelle ist auch das Homescreen-Widget. |
| iOS | Schema `linefm` in `Info.plist`. Das Framework meldet den Link beim Kaltstart über `PlatformDispatcher.defaultRouteName`, laufend über `didPushRouteInformation` (`DeepLinkObserver`). Universal Links: `Runner.entitlements` enthält Associated Domains (`applinks:app.linefm.de`), die AASA-Vorlage liegt in `web/.well-known/apple-app-site-association` und der Web-Postbuild füllt `APPLE_TEAM_ID` ein. Auf einem Gerät noch nicht getestet. |
| macOS | Schema `linefm` in `Info.plist`. Auslieferung wie bei iOS, auf dem Mac ungetestet. |
| Windows | Link als Startargument. Eine zweite Instanz (Mutex pro Benutzersitzung) reicht ihre Argumente an die erste weiter und holt deren Fenster nach vorn. `DeepLinks.dispatchFromArguments(args)`. Der Installer registriert das Schema `linefm://`. |
| Linux | Startargument über die `.desktop`-Datei. Die Einzel-Instanz ist nur unter Windows umgesetzt. |

Tests: `test/platform/deep_links_test.dart`, `android_deep_links_test.dart`, `web_routes_test.dart`.

## Android: Zurück-Geste, Sprachen, Edge-to-Edge

- targetSdk kommt aus Flutter (`flutter.targetSdkVersion`, mit Flutter 3.50 also API 36), `compileSdk` steht fest auf 37 (`android/app/build.gradle.kts`). Nach einem Flutter-Update prüfen, ob sich der Wert geändert hat, und die Punkte unten neu ansehen.
- Edge-to-Edge: Ab targetSdk 35 zeichnet Android jede App unter Status- und Navigationsleiste; ab API 36 lässt sich das nicht mehr abschalten. Flutter zeichnet ohnehin randlos, die Shell hält Inhalte mit `SafeArea` von den Leisten fern. Neue Bildschirme brauchen das ebenfalls, sonst liegen Knöpfe unter der Gestenleiste.
- Vorhersagbares Zurück: `android:enableOnBackInvokedCallback="true"` im Manifest. Die Shell nutzt `PopScope` (`canPop` nur auf der Senderliste), das mit der Geste zusammenarbeitet. Der Test „Vorhersagbares Zurueck“ in `test/app/shell_phone_test.dart` spielt die Geste über den Kanal `flutter/backgesture` nach. Kein `WillPopScope` verwenden, das bricht die Geste.
- Sprachen pro App: `res/xml/locales_config.xml` nennt de und en (Android 13+, Einstellungen > Apps > Sprache). Kommt eine Sprache unter `lib/l10n/` dazu, dort ergänzen. Die Sprachwahl in der App (Einstellungen) ist unabhängig davon: Ohne eigene Wahl gilt die Systemsprache bzw. die Per-App-Sprache des Systems, die Wahl in der App geht der Systemsprache vor.

## laut.fm: WebSocket bewusst aus

Der WebSocket `wss://api.laut.fm/song_change.ws.json` meldet Titelwechsel **aller** Sender der Plattform. Gemessen am 19.11.2026:

- ca. **130 MB pro Stunde** Datenverkehr,
- 99,97 Prozent davon gehören zu fremden Sendern, die die App nicht anzeigt.

Das ist für Mobilfunk und Akku nicht vertretbar. Deshalb ist `WS_ENABLED` standardmäßig `false` und gilt auf **allen** Plattformen. Stattdessen:

1. `ends_at`-Timer für den aktiven Sender: Abruf drei Sekunden nach dem angekündigten Ende des Titels (mindestens 10 Sekunden, höchstens 10 Minuten Wartezeit).
2. Polling alle 60 Sekunden im Vordergrund (`current_song` aller Sender, `last_songs` und `listeners` des aktiven Senders), im Hintergrund nur für den aktiven Sender und nur bei Wiedergabe.
3. Live-Sendungen ohne bekanntes Ende (Moderation): Abruf alle 30 Sekunden.
4. Antworten werden zwischengespeichert (die API liefert etwa 121 Sekunden Cache). Der Code steht noch, nur der Schalter ist aus. Wer ihn mit `WS_ENABLED=true` einschaltet, bekommt zusätzlich einen Traffic-Wächter.

Ein Titel erscheint dadurch bis zu einige Sekunden später als mit WebSocket. Die ICY-Metadaten des Streams sind nur auf Android, iOS und macOS lesbar, deshalb kommen Titel überall aus der API.

## Google Cast: offener Punkt beim Plugin

Die App startet das Cast-SDK erst beim ersten Tippen auf den Cast-Knopf (`initCast`). Das Plugin `flutter_chrome_cast` 2.0.0 ruft auf Android aber in `onDetachedFromEngine` `CastContext.getSharedInstance(appContext)` auf (`android/src/main/kotlin/com/felnanuke/google_cast/CastContextMethodChannel.kt`, Zeile 139), um einen Listener abzumelden. Läuft das, ohne dass Cast vorher genutzt wurde, initialisiert genau dieser Aufruf das SDK, also beim Beenden der App.

Entscheidung: kein eigener Fork des Plugins. Die Datenschutzerklärung (Abschnitt 7) nennt die Ausnahme. Upstream-Wunsch an das Plugin: im Abbau `CastContext.getSharedInstance()` nur aufrufen, wenn der Kontext schon initialisiert ist (eigenes Flag oder `CastContext.getSharedInstance()` ohne Kontext-Argument mit try/catch). Bei jedem Update von `flutter_chrome_cast` die Stelle neu prüfen und die Datenschutzerklärung anpassen, sobald sie behoben ist.

## Weiterführende Dokumente

- Betrieb: [Betriebshandbuch](operations/RUNBOOK.md) (Deploy, Rollback, Wiederherstellung, Uptime-Monitor), [Störungen und Vorfälle](operations/INCIDENT.md), [Bedrohungsmodell](operations/THREAT-MODEL.md)
- Architekturentscheidungen: [adr/](adr/README.md)
- Wettbewerbsabgleich: [COMPETITORS.md](COMPETITORS.md)
- Web-Hosting: [hosting-overview.md](hosting-overview.md) mit [nginx](hosting-nginx.md), [Traefik](hosting-traefik.md), [Cloudflare](hosting-cloudflare.md), [Plesk](hosting-plesk.md)
- Telemetrie und Selbsthosting von Umami und GlitchTip: [telemetry.md](telemetry.md)
- Verpackung und Signierung: [packaging/README.md](../packaging/README.md)
- Release-Gate: [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md)

## Web-Manifest (PWA)

`web/manifest.webmanifest` enthält neben den Symbolen `screenshots` und `shortcuts`.

- **Screenshots** (`web/screenshots/`): Kopien der Golden-Bilder `shell_stations_390_dark.png` (390x844, `form_factor: narrow`) und `shell_rail_1280_de_dark.png` (1280x800, `form_factor: wide`). Chrome zeigt sie in der erweiterten Installationsabfrage. Vorgaben nach web.dev ("Richer install UI") und MDN (`screenshots`): PNG/JPEG/WebP, Kantenlänge 320 bis 3840 px, längere Seite höchstens 2,3-mal die kürzere, je `form_factor` gleiches Seitenverhältnis. Sie liegen als WebP (Qualität 60) vor, weil das Bildbudget in `tool/perf/bundle_budget.json` für PNG nicht reicht. Ändert sich die Oberfläche, die Golden-Bilder neu erzeugen und die Kopien ersetzen: `magick <golden>.png -strip -quality 60 -define webp:method=6 web/screenshots/<name>.webp`.
- **Shortcuts**: vier Einträge (+MAIN, +RAP, +GAMING, +LOFI) mit `url: ./?station=<kürzel>`. Das ist der Web-Deep-Link, den `DeepLinks` beim Start auswertet (`lib/platform/deep_links.dart`). Die Symbole `web/icons/shortcut-<kürzel>.webp` (96x96, die Mindestgröße für Shortcut-Symbole) sind verkleinerte Senderlogos aus `assets/images/stations/`. Android zeigt höchstens vier Shortcuts, Radio3FM und FobFM bleiben deshalb draußen.
- **`related_applications`**: bewusst weggelassen, `prefer_related_applications` bleibt `false`. Solange die Apps in keinem Store live sind, gäbe es nichts zu verlinken, und ein gesetztes `prefer_related_applications: true` würde die Installation der PWA unterdrücken. Erst nach der Store-Veröffentlichung neu entscheiden (Eintrag mit `platform: play` und Package-ID); dieser Punkt bleibt bis dahin offen.
