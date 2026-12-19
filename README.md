# LINEFM Radio

Deutsch | [English](README.en.md)

Die App zum Live-Hören der LINEFM-Sender: LineFM +MAIN, +RAP, +GAMING, +LOFI sowie Radio3FM und FobFM. LineFM ist ein Angebot der RadioGruppe Deutschland im Auftrag der LINEFM Gruppe. LineFM Studios gehört Julian Gebauer. Gebaut mit Flutter (ein Framework von Google) für Android, Windows, macOS, Linux und das Web. iOS ist vorbereitet, aber nicht veröffentlicht.

[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/VectoDE/linefm-radio-app/badge)](https://scorecard.dev/viewer/?uri=github.com/VectoDE/linefm-radio-app)
[![CI](https://github.com/VectoDE/linefm-radio-app/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/VectoDE/linefm-radio-app/actions/workflows/ci.yml)
[![Barrierefreiheit](https://github.com/VectoDE/linefm-radio-app/actions/workflows/a11y.yml/badge.svg?branch=main)](https://github.com/VectoDE/linefm-radio-app/actions/workflows/a11y.yml)
[![Lieferkette](https://github.com/VectoDE/linefm-radio-app/actions/workflows/supply-chain.yml/badge.svg?branch=main)](https://github.com/VectoDE/linefm-radio-app/actions/workflows/supply-chain.yml)
[![CodeQL](https://github.com/VectoDE/linefm-radio-app/actions/workflows/codeql.yml/badge.svg?branch=main)](https://github.com/VectoDE/linefm-radio-app/actions/workflows/codeql.yml)
[![Semgrep](https://github.com/VectoDE/linefm-radio-app/actions/workflows/semgrep.yml/badge.svg?branch=main)](https://github.com/VectoDE/linefm-radio-app/actions/workflows/semgrep.yml)
[![Release](https://img.shields.io/github/v/release/VectoDE/linefm-radio-app?include_prereleases&sort=semver&label=Release)](https://github.com/VectoDE/linefm-radio-app/releases)
[![SonarCloud](https://github.com/VectoDE/linefm-radio-app/actions/workflows/sonar.yml/badge.svg?branch=main)](https://github.com/VectoDE/linefm-radio-app/actions/workflows/sonar.yml)
[![Snyk](https://github.com/VectoDE/linefm-radio-app/actions/workflows/snyk.yml/badge.svg?branch=main)](https://github.com/VectoDE/linefm-radio-app/actions/workflows/snyk.yml)
[![DAST](https://github.com/VectoDE/linefm-radio-app/actions/workflows/dast.yml/badge.svg?branch=main)](https://github.com/VectoDE/linefm-radio-app/actions/workflows/dast.yml)
[![Wiki](https://github.com/VectoDE/linefm-radio-app/actions/workflows/wiki-sync.yml/badge.svg?branch=main)](https://github.com/VectoDE/linefm-radio-app/actions/workflows/wiki-sync.yml)
[![Release prüfen](https://github.com/VectoDE/linefm-radio-app/actions/workflows/verify-release.yml/badge.svg?event=release)](https://github.com/VectoDE/linefm-radio-app/actions/workflows/verify-release.yml)
[![Lizenz: proprietär](https://img.shields.io/badge/Lizenz-propriet%C3%A4r-lightgrey)](LICENSE)
<!-- trustpilot:start -->
<!-- trustpilot:end -->


Das Projekt ist in Entwicklung. Jeder Merge auf `main` erzeugt eine signierte Vorabversion unter [Releases](https://github.com/VectoDE/linefm-radio-app/releases) (Ablauf: [Bauen und Starten, A4](docs/BUILD-AND-RUN.md#a4-der-weg-über-ein-release)). Noch in keinem Store veröffentlicht, iOS ist vorbereitet, aber nicht veröffentlicht. Die Web-Version ist für `https://app.linefm.de` vorgesehen. Die Vorschaubilder für geteilte Links erzeugt ein Skript bei jedem Release neu ([Vorschaubilder der Webseiten](docs/de/web-images.md)).

**Version:** Das Badge oben zeigt die aktuelle Version. Das Schema: `0.1.x` bis `0.9.x` (eine Patch-Version je Merge, eine neue Minor-Version je abgeschlossenem Meilenstein), danach `1.0.0-rc.N` und `1.0.0`. Alle 0.x- und RC-Versionen sind GitHub-Vorabversionen und gehen in keinen Store. Änderungen je Version: [CHANGELOG.md](CHANGELOG.md).

<img src="docs/assets/device-tests/android-station-list-en.png" alt="Stationsliste der App auf einem Android-Gerät: LINEFM +MAIN, +RAP, +GAMING, +LOFI und Radio3FM mit aktuellem Titel, unten der Mini-Player" width="270">

## Download

Alle Dateien liegen unter [Releases](https://github.com/VectoDE/linefm-radio-app/releases) (`X.Y.Z` steht für die Version). Jede Datei hat eine cosign-Signatur, Prüfsummen und SBOM liegen dabei: [Release-Dateien prüfen](docs/RELEASE-VERIFICATION.md).

| Gerät | Datei | Hinweis |
|---|---|---|
| Android | `linefm-radio-X.Y.Z-android.apk` | direkt installieren, ab Android 10; `.aab` nur für Stores |
| Windows | `linefm-radio-X.Y.Z-windows-x64-setup.exe` | Installer, empfohlen; alternativ `.msix` oder `.zip` ohne Installation |
| macOS | `linefm-radio-X.Y.Z-macos-setup.dmg` | unsigniert, [Öffnen-Anleitung](packaging/macos/README.txt); alternativ `linefm-radio-X.Y.Z-macos.dmg` |
| Linux | `linefm-radio-X.Y.Z-linux-x64.AppImage` | außerdem `.deb`, `.rpm`, `.tar.gz` und `-setup.AppImage` |
| Web | `linefm-radio-X.Y.Z-web.zip` | zum Selbsthosten; `-web-hosting.zip` mit Server-Konfiguration |
| iOS | nicht veröffentlicht | im Code vorbereitet |

Welche Datei für welches Gerät und wie du sie öffnest: [Bauen und Starten](docs/BUILD-AND-RUN.md).

## Wer liest was?

| Ich bin ... | Ich will ... | Weiter bei |
|---|---|---|
| Hörerin oder Hörer | wissen, was die App kann | [Für Hörer](#für-hörer) |
| Mensch mit Screenreader, Tastatur oder Vergrößerung | wissen, was geht und was nicht | [Barrierefreiheit](#barrierefreiheit) |
| Entscheider | Stand, Kosten, Risiken auf einen Blick | [Für Entscheider](#für-entscheider) |
| Betreiber (LineFM Studios) | Konten einrichten und freigeben | [Für Betreiber](#für-betreiber) |
| Neu im Code | zum ersten Mal bauen | [Erste Schritte](#erste-schritte) |
| Betreiber oder Tester | die App selbst bauen lassen, herunterladen, öffnen und nutzen | [Bauen und Starten](docs/BUILD-AND-RUN.md) |
| Entwickler | bauen, testen, erweitern | [Für Entwickler](#für-entwickler) |
| Unsicher, wohin mit der Frage | Hilfe finden | [SUPPORT.md](SUPPORT.md) |

## Für Hörer

Alle Sender in einer App, kostenlos und ohne Konto.

Die neuesten Screenshots aller Bildschirme, nach Plattform, Sprache und Theme, stehen in der [Screenshot-Galerie](https://vectode.github.io/linefm-radio-app/screenshots/). Jeder Merge nach `main` ersetzt sie (Details: [Screenshots](docs/de/screenshots.md)).

- Live hören mit Sendername, aktuellem Titel und Cover. Die Wiedergabe läuft im Hintergrund weiter, auch bei gesperrtem Bildschirm, und lässt sich mit Medientasten und Kopfhörern steuern.
- Song merken: Favoriten sammeln, teilen und exportieren. Sender lassen sich ebenfalls als Favorit markieren.
- Verlauf der zuletzt gespielten Titel.
- Schlafen und Wecken: Sleeptimer (15, 30, 45 oder 60 Minuten) und Radiowecker mit Sender.
- Unterwegs: Homescreen-Widget (Android), Android Auto, Chromecast. iOS, AirPlay und CarPlay sind vorbereitet, aber noch nicht veröffentlicht.
- Am Computer: Tray-Symbol (Symbol im Infobereich der Taskleiste), Mini-Fenster, das im Vordergrund bleibt, Tastenkürzel.
- Deutsch und Englisch (Systemsprache oder in den Einstellungen festgelegt), hell und dunkel, für Handy, Tablet und Desktop. Warum nur zwei Sprachen: [Sprachen](#sprachen).
- Links: `https://app.linefm.de/?station=<sender>` und `linefm://play?station=<sender>` öffnen direkt den Sender.

Datenschutz: Favoriten, Verlauf und Einstellungen bleiben auf deinem Gerät. Statistik und Absturzberichte sind nur aktiv, wenn der Betreiber sie einschaltet, und dann nur nach deiner Einwilligung. In der Web-Version kann der Betreiber zusätzlich eine Reichweitenmessung mit Google Analytics einrichten; auch die läuft nur, wenn du gesondert zustimmst. Impressum und Datenschutzerklärung stehen in der App und unter `/legal-notice/` und `/privacy/` auf der Web-Seite.

Fehler melden und Ideen: im Bereich Tickets oder Discussions dieses Repositories.

## Barrierefreiheit

Die App lässt sich mit Tastatur bedienen, alle Bereiche sind für Screenreader ausgezeichnet, hell und dunkel erreichen die Texte mindestens 4,5:1 Kontrast. Jeder Änderungsvorschlag lässt axe-core über die Web-Version laufen (Workflow `a11y.yml`); bei einem schweren Fund schlägt der Lauf fehl. Mit echten Screenreadern (TalkBack, VoiceOver, NVDA) ist die App noch nicht geprüft. Was geht, was fehlt und wie du uns erreichst: [ACCESSIBILITY.md](.github/ACCESSIBILITY.md) (Deutsch und Englisch) und die ausführliche [Erklärung zur Barrierefreiheit](docs/ACCESSIBILITY.md).

## Für Entscheider

- Stand: Vorabversionen erscheinen bei jedem Merge automatisch unter Releases, noch in keinem Store. Was vor dem Start fehlt, sind Konten, Zugangsdaten und schriftliche Freigaben des Betreibers, keine Programmierarbeit: [Freigabe-Checkliste](docs/RELEASE-CHECKLIST.md).
- Laufende Kosten: kein eigenes Backend, keine Nutzerkonten. Es fallen nur Store-Gebühren (Google Play einmalig, Apple jährlich, falls später gewünscht) und das Web-Hosting an. Die Sender kommen über die öffentliche laut.fm-API.
- Daten: Ohne aktivierte Statistik schickt die App von sich aus nur Anfragen an laut.fm (API und Streams), an Apple (iTunes-Cover-Suche, abschaltbar) und an cdn.linefm.de (Sender-Icons). Das RadioGruppe-Logo ist in der App gebündelt. Statistik und Absturzberichte nur nach Einwilligung, siehe [Telemetrie](docs/telemetry.md). Im Web optional Google Analytics, nur nach eigener Einwilligung (siehe [Einrichtung](docs/SETUP.md)).
- Prüfbarkeit: Jedes Release hat Prüfsummen, eine SBOM, eine Herkunfts-Attestierung von GitHub und eine cosign-Signatur je Datei, auf Wunsch zusätzlich eine GPG-Signatur: [Release-Dateien prüfen](docs/RELEASE-VERIFICATION.md).
- Risiken: Abhängigkeit von laut.fm als einziger Datenquelle; Marken- und Rechtsfragen (Name, Logo, Rechtstexte) klärt der Betreiber mit einem Anwalt, bevor etwas veröffentlicht wird.

## Für Betreiber

Du musst keinen Code anfassen. Was du tun musst, steht in zwei Listen:

1. [Einrichtung](docs/SETUP.md): Konten und Zugangsdaten für Google Play, Microsoft Store, Flathub, Snap Store, Web-Hosting, Statistik, später Apple. Alles als Checkboxen, Schritt für Schritt.
2. [Freigabe-Checkliste](docs/RELEASE-CHECKLIST.md): Was du vor dem Start schriftlich bestätigst (Marke, Name, Icon, Rechtstexte, laut.fm, Übergabe) und welche Gerätetests laufen.

Welches Secret wohin gehört, steht gesammelt in [docs/secrets.md](docs/secrets.md). Wie die Store-Abläufe zusammenhängen und in welcher Reihenfolge du sie zum ersten Mal startest: [docs/stores-pipelines.md](docs/stores-pipelines.md).

Hosting der Web-Version: [Überblick](docs/hosting-overview.md) mit Anleitungen für [nginx](docs/hosting-nginx.md), [Traefik](docs/hosting-traefik.md), [Cloudflare Pages](docs/hosting-cloudflare.md), [Netlify und Vercel](docs/hosting-netlify-vercel.md), [GitHub Pages](docs/hosting-github-pages.md) und [Plesk](docs/hosting-plesk.md). Statistik und Absturzberichte: [Telemetrie](docs/telemetry.md).

Verteilung: Google Play, Microsoft Store, Flathub, Snap Store und GitHub Releases (Installer, APK, unsigniertes macOS-DMG mit [Öffnen-Anleitung](packaging/macos/README.txt)). iOS, Apple App Store und Mac App Store sind bewusst zurückgestellt (vorbereitet, nicht veröffentlicht), der Code ist dafür vorbereitet. Übersicht der Pakete: [packaging/README.md](packaging/README.md).

## Erste Schritte

Du brauchst [Flutter 3.50](https://docs.flutter.dev/get-started/install) und Git. Für Android zusätzlich Android Studio, für Windows Visual Studio mit C++ und Rust.

1. Repository klonen und im Ordner `flutter pub get` ausführen.
2. Optional: `config/app.example.yaml` nach `config/app.yaml` kopieren, ausfüllen und mit `dart run tool/check_config.dart --defines config/app.json` die Bauwerte erzeugen. Ohne diesen Schritt startet die App mit Standardwerten, Statistik bleibt aus. Siehe [Konfiguration](docs/CONFIGURATION.md).
3. `flutter run -d chrome --dart-define-from-file=config/app.json` startet die Web-Version im Browser.
4. Vor einem Änderungsvorschlag: `dart format .`, `flutter analyze --fatal-infos` und `flutter test` müssen ohne Fehler durchlaufen.

Hängt etwas, steht die Lösung oft in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md), sonst frag in den Discussions ([SUPPORT.md](SUPPORT.md)). Wie wir miteinander umgehen: [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## Für Entwickler

```bash
flutter pub get
flutter analyze --fatal-infos
flutter test
flutter run -d chrome
```

- Flutter 3.50 (Dart 3.14), UI mit `material_ui`, State mit Riverpod. Windows-Build braucht Rust und kurze Pfade.
- Konfiguration über `--dart-define-from-file=config/app.json` (erzeugt aus `config/app.yaml`, siehe [Konfiguration](docs/CONFIGURATION.md)).
- Aufbau, Tests und Goldens, Deep Links, Entscheidung zum laut.fm-WebSocket: **[Entwicklung](docs/DEVELOPMENT.md)**.
- Datenquelle: öffentliche [laut.fm-API](https://docs.api.laut.fm/api-spec.yaml). Es gibt kein eigenes Backend und keine Konten.
- Ordner: `lib/` (App), `test/`, `android/ ios/ macos/ windows/ linux/ web/` (Plattformen), `deploy/` (Web-Server-Konfiguration), `packaging/` (Installer und Store-Pakete), `tool/` (Generatoren).

### CI/CD im Überblick

<!-- ci-diagrams:readme:start -->
Welche Workflow-Datei bei welchem Auslöser läuft (Stern: nur bei passenden Pfaden). Details je Workflow, der Weg bis in die Stores und die Artefakte je Plattform stehen in [docs/CI.md](docs/CI.md).

```mermaid
flowchart LR
  t_pr(["Änderungsvorschlag (pull_request)"])
  t_pr --> t_pr_list["a11y.yml<br/>branch-cleanup.yml<br/>build-scripts.yml *<br/>build.yml<br/>ci.yml<br/>codeql.yml<br/>dast.yml *<br/>flatpak-check.yml *<br/>hosting-headers.yml *<br/>itest-linux.yml *<br/>itest-windows.yml *<br/>labeler.yml<br/>load.yml *<br/>pages.yml *<br/>performance.yml *<br/>pr-meta.yml<br/>repo-settings.yml *<br/>screenshots.yml *<br/>semgrep.yml<br/>snyk.yml<br/>sonar.yml<br/>store-snap.yml<br/>supply-chain.yml<br/>verify-release.yml *<br/>widget-evidence.yml *<br/>zap.yml *"]
  t_label_ci_apple(["Label ci:apple"])
  t_label_ci_apple --> t_label_ci_apple_list["build.yml"]
  t_label_full_ci(["Label full-ci"])
  t_label_full_ci --> t_label_full_ci_list["a11y.yml<br/>build-scripts.yml<br/>build.yml<br/>ci.yml<br/>dast.yml<br/>flatpak-check.yml<br/>itest-linux.yml<br/>itest-windows.yml<br/>load.yml<br/>pages.yml<br/>performance.yml<br/>store-snap.yml<br/>verify-release.yml<br/>widget-evidence.yml<br/>zap.yml"]
  t_push_main(["Push auf main"])
  t_push_main --> t_push_main_list["a11y.yml<br/>build-scripts.yml *<br/>ci.yml<br/>codeql.yml<br/>dast.yml<br/>hosting-headers.yml *<br/>pages.yml *<br/>release.yml<br/>scorecard.yml<br/>screenshots.yml *<br/>semgrep.yml<br/>snyk.yml<br/>sonar.yml<br/>supply-chain.yml<br/>wiki-sync.yml *<br/>zap.yml"]
  t_schedule(["Zeitplan (cron)"])
  t_schedule --> t_schedule_list["a11y.yml<br/>branch-cleanup.yml<br/>ci.yml<br/>codeql.yml<br/>dast.yml<br/>itest-linux.yml<br/>itest-windows.yml<br/>load.yml<br/>observatory.yml<br/>performance.yml<br/>release.yml<br/>repo-settings.yml<br/>scorecard.yml<br/>security-alerts.yml<br/>semgrep.yml<br/>snyk.yml<br/>sonar.yml<br/>stale.yml<br/>store-policy-watch.yml<br/>supply-chain.yml<br/>uptime.yml<br/>zap.yml"]
  t_dispatch(["Manuell (workflow_dispatch)"])
  t_dispatch --> t_dispatch_list["a11y.yml<br/>branch-cleanup.yml<br/>build-scripts.yml<br/>build.yml<br/>ci.yml<br/>codeql.yml<br/>dast.yml<br/>deploy-web.yml<br/>flathub-prep.yml<br/>flatpak-check.yml<br/>hosting-headers.yml<br/>itest-linux.yml<br/>itest-windows.yml<br/>load.yml<br/>observatory.yml<br/>pages.yml<br/>performance.yml<br/>release.yml<br/>repo-settings.yml<br/>scorecard.yml<br/>screenshots.yml<br/>security-alerts.yml<br/>semgrep.yml<br/>snyk.yml<br/>sonar.yml<br/>stale.yml<br/>store-apple.yml<br/>store-google.yml<br/>store-microsoft.yml<br/>store-policy-watch.yml<br/>store-snap.yml<br/>supply-chain.yml<br/>uptime.yml<br/>verify-release.yml<br/>widget-evidence.yml<br/>wiki-sync.yml<br/>zap.yml"]
  t_call(["Aufruf durch anderen Workflow"])
  t_call --> t_call_list["build.yml<br/>deploy-web.yml<br/>flathub-prep.yml<br/>store-apple.yml<br/>store-google.yml<br/>store-microsoft.yml<br/>store-snap.yml"]
  t_workflow_run(["Nach Abschluss anderer Workflows"])
  t_workflow_run --> t_workflow_run_list["security-alerts.yml"]
  t_branch_protection_rule(["Branch-Schutzregel geändert"])
  t_branch_protection_rule --> t_branch_protection_rule_list["scorecard.yml"]
  t_issues(["Ticket geschlossen"])
  t_issues --> t_issues_list["reopen-unfinished-tickets.yml"]
  t_release(["Ereignis release"])
  t_release --> t_release_list["verify-release.yml"]
```
<!-- ci-diagrams:readme:end -->

## Sprachen

Die App gibt es auf Deutsch und Englisch. Das weicht bewusst vom Hausstandard mit 31 Sprachen ab, der Inhaber hat das am 19.11.2026 so entschieden. Die Gründe:

- Wer LINEFM hört, spricht fast immer Deutsch. Die Sender moderieren auf Deutsch, Titel und Sendungsnamen kommen aus laut.fm und bleiben unübersetzt. Englisch deckt alle anderen Geräte-Sprachen ab: Ist das Gerät auf eine andere Sprache gestellt, zeigt die App Englisch. In den Einstellungen lässt sich die Sprache festlegen (Systemsprache, Deutsch oder English); die Wahl gilt sofort und wird sofort dauerhaft gespeichert, auch wenn der Speicher-Hinweis noch nicht bestätigt ist (alle anderen Einstellungen folgen weiter der Bestätigung). Rangfolge: Wahl in dieser Sitzung, dann `?lang=de|en` der Web-Adresse, dann gespeicherte Wahl, dann die Systemsprache. „Speicher löschen“ stellt wieder die Systemsprache ein.
- Jede weitere Sprache brauchte geprüfte Übersetzungen der Rechtstexte (Impressum, Datenschutz) und der Store-Texte. Maschinell übersetzte Rechtstexte wollen wir nicht veröffentlichen.
- Die Struktur ist erweiterbar. Texte stehen in ARB-Dateien unter `lib/l10n/` (Vorlage `app_de.arb`), Rechtstexte unter `assets/legal/<sprache>/`. Für eine neue Sprache kommen `app_<code>.arb` und die übersetzten Rechtstexte dazu, Flutter erzeugt die Zugriffsklassen beim Bauen. Dazu werden `resolveAppLocale` in `lib/app/app.dart` und `AppLanguage` in `lib/domain/app_settings.dart` um die Sprache ergänzt, dazu ein Eintrag in der Sprachwahl der Einstellungen.

## OpenSSF und Prüfsiegel

| Siegel | Stand |
|---|---|
| OpenSSF Scorecard | läuft wöchentlich und bei jedem Push auf `main` (`scorecard.yml`), Ergebnis im Badge oben |
| OpenSSF Best Practices (bestpractices.dev) | **strukturell nicht erreichbar.** Schon die Stufe „passing“ verlangt eine FLOSS-Lizenz (Kriterium `floss_license`). LINEFM Radio ist proprietär, das bleibt so |
| Signierte Releases mit Herkunftsnachweis | GitHub-Attestierung (SLSA Build Provenance) und cosign keyless je Release-Datei, siehe [Release-Dateien prüfen](docs/RELEASE-VERIFICATION.md) |

Einige Scorecard-Prüfungen können hier nicht voll punkten, und das schreiben wir offen hin:

- Code-Review: Das Projekt hat einen einzigen Entwickler. Änderungsvorschläge laufen durch die Pflicht-Checks, eine zweite Person, die freigibt, gibt es nicht.
- Maintained: Scorecard wertet Repositories unter 90 Tagen Alter ab. Das Repository ist im November 2026 entstanden.
- CII-Best-Practices: hängt am Badge von bestpractices.dev, siehe oben.
- Fuzzing: Scorecard erkennt OSS-Fuzz, ClusterFuzzLite und Fuzz- bzw. Property-Tests in Go, Haskell, JavaScript/TypeScript, Erlang und C#/F#. Für Dart gibt es weder eine passende Fuzzing-Engine noch eine Erkennung. ClusterFuzzLite unterstützt Dart nicht, ein Ersatz-Fuzzer nur für die Hilfsskripte in Python würde die Wertung heben, ohne die App sicherer zu machen. Die Begründung steht im Repository.
- Branch-Protection und CI-Tests steigen mit der Zeit: Seit dem 19.11.2026 schützt das Ruleset `main-schutz` den Branch `main`, jede Änderung läuft als Änderungsvorschlag durch die Pflicht-Checks. Scorecard bewertet aber auch die älteren Commits.

## Standards und Konformität

Stand: 30. November 2026. Status heißt: **erfüllt** = die Prüfung läuft in der CI und war grün, **teilweise** = ein Teil ist belegt, der Rest steht offen daneben, **Ziel** = angestrebt, noch nicht belegt. Nichts steht auf „erfüllt“, was wir nicht nachweisen können. Das ist keine Rechtsberatung und keine Zertifizierung.

| Bereich | Standard oder Praxis | Status | Beleg und offene Punkte |
|---|---|---|---|
| Barrierefreiheit | WCAG 2.2 AA | teilweise | axe-core bei jedem Änderungsvorschlag ohne Verstöße ([a11y.yml](.github/workflows/a11y.yml)). Screenreader-Prüfung und Zoom 400 % fehlen, siehe [ACCESSIBILITY.md](.github/ACCESSIBILITY.md) |
| Barrierefreiheit | EN 301 549 | Ziel | Maßstab, kein Nachweis ([ACCESSIBILITY.md](.github/ACCESSIBILITY.md)) |
| Barrierefreiheit | BFSG | Ziel | Ob das BFSG für diese App gilt und eine Erklärung Pflicht ist, wird geprüft; Entwurf in [docs/ACCESSIBILITY.md](docs/ACCESSIBILITY.md). Falls es gilt, ist die MLBF in Magdeburg zuständig ([mlbf-barrierefrei.de](https://www.mlbf-barrierefrei.de)) |
| Sicherheit | OpenSSF Scorecard | teilweise | Läuft wöchentlich und bei jedem Push auf `main` ([scorecard.yml](.github/workflows/scorecard.yml)); einige Prüfungen können nicht voll punkten, siehe [OpenSSF und Prüfsiegel](#openssf-und-prüfsiegel) |
| Sicherheit | Signierte Releases (cosign, Sigstore) | erfüllt | Jedes Release seit 0.1.0 trägt je Datei ein cosign-Bündel (`*.sigstore.json`). [verify-release.yml](.github/workflows/verify-release.yml) prüft es nach jeder Veröffentlichung mit allen festgelegten cosign-Versionen, der letzte Lauf war grün; Anleitung: [docs/RELEASE-VERIFICATION.md](docs/RELEASE-VERIFICATION.md) |
| Sicherheit | Herkunftsnachweis (GitHub-Attestierung, SLSA Build Provenance) | erfüllt | Jede Release-Datei hat eine GitHub-Attestierung (für die SBOM von 0.1.10 mit `gh attestation verify` geprüft). Eine SLSA-Stufe behaupten wir nicht |
| Sicherheit | SBOM (SPDX, CycloneDX) | erfüllt | Jedes Release enthält `*-sbom.spdx.json` und `*-sbom.cdx.json`, selbst cosign-signiert und attestiert ([release.yml](.github/workflows/release.yml)) |
| Sicherheit | CodeQL | teilweise | GitHub-Actions-Workflows bei jedem Änderungsvorschlag, Kotlin und Java wöchentlich; Dart unterstützt CodeQL nicht ([codeql.yml](.github/workflows/codeql.yml)) |
| Sicherheit | Semgrep CE | teilweise | Läuft bei jedem Änderungsvorschlag; Dart ist nicht abgedeckt, dort prüft `flutter analyze` ([semgrep.yml](.github/workflows/semgrep.yml)) |
| Sicherheit | Trivy, OSV, gitleaks | erfüllt | Abhängigkeiten, Konfiguration und Git-Historie, bei jedem Änderungsvorschlag ([supply-chain.yml](.github/workflows/supply-chain.yml)) |
| Sicherheit | zizmor (Workflow-Prüfung) | erfüllt | Bei jedem Änderungsvorschlag ([supply-chain.yml](.github/workflows/supply-chain.yml), Regeln in [zizmor.yml](.github/zizmor.yml)) |
| Datenschutz | DSGVO | teilweise | Favoriten, Verlauf und Einstellungen bleiben auf dem Gerät ([ADR 0001](docs/adr/0001-no-backend-no-accounts.md)). Die Datenschutzerklärung ist ein Entwurf mit offenen Platzhaltern; Prüfung durch einen Anwalt steht aus |
| Datenschutz | TDDDG, Einwilligung | teilweise | Statistik und Reichweitenmessung starten nur nach Einwilligung, Widerruf stoppt sie ([docs/telemetry.md](docs/telemetry.md), Tests `test/features/consent_storage_dialog_banner_test.dart`, `google_consent_test.dart`). Rechtliche Prüfung steht aus |
| Recht | DDG (Impressum) | Ziel | Text als Entwurf vorhanden, die Betreiberangaben sind noch nicht eingetragen. Der Build einer stabilen Version (ab 1.0.0) und der Upload zu Google Play und Snap brechen bei offenen Platzhaltern ab (`tool/legal_store_check.py`, `build.yml`); die Vorabversionen 0.x sind davon ausgenommen und enthalten den Entwurf |
| Recht | MStV | Ziel | Angabe der verantwortlichen Person ist als Pflichtfeld vorgesehen, aber noch offen; ob sie nötig ist, klärt ein Anwalt |
| Qualität | Tests und Pflicht-Checks | erfüllt | Testsuite, Format- und Analyseprüfung bei jedem Änderungsvorschlag ([ci.yml](.github/workflows/ci.yml)); `main` ist per Ruleset geschützt |
| Qualität | Coverage | teilweise | Zeilen- und Zweigabdeckung von `lib/` (ohne generierten Code) wird bei jedem Lauf gemessen, mit Bericht je Datei. Ein Änderungsvorschlag schlägt fehl, wenn die Zeilenabdeckung mehr als 0,10 Prozentpunkte unter dem letzten Lauf auf `main` liegt ([ci.yml](.github/workflows/ci.yml)). Eine feste Mindestschwelle gibt es nicht; Ziel 100 % in `lib/` |
| Qualität | Golden-Tests | teilweise | Kernkomponenten und einzelne Ansichten in Hell und Dunkel; alle Bildschirme und Breiten stehen im Tracker offen |
| Qualität | Lasttests | teilweise | [load.yml](.github/workflows/load.yml) fährt k6 gegen den eigenen Web-Build auf dem Runner (Anstieg auf 200 gleichzeitige virtuelle Nutzer), wöchentlich und bei Änderungen an den Lasttest- und Hosting-Dateien. Schwellen: unter 1 % Fehler, p95 der Seite unter 1 s, der Dateien unter 3 s. Der Bericht (k6-Dashboard und JSON) liegt als Artefakt `load-report-*` am Lauf. Offen: ein Lauf auf `main` fehlt noch, nur Änderungsvorschläge liefen (grün) |

## Dokumentation

| Dokument | Inhalt |
|---|---|
| [docs/de/README.md](docs/de/README.md) | Dokumentation nach Zielgruppe und Thema ([Bestandsaufnahme](docs/de/inventory.md), [Architektur](docs/de/architecture.md), [Release-Fluss](docs/de/release-flow.md), [Glossar](docs/de/glossary.md)); englisch: [docs/en](docs/en/README.md) |
| [Wiki](https://github.com/VectoDE/linefm-radio-app/wiki) | Die Dokumentation als Wiki, bei jedem Merge aus `docs/` erzeugt |
| [Discussions](https://github.com/VectoDE/linefm-radio-app/discussions) | Fragen, Ideen, Entscheidungen und Wissensbasis |
| [docs/BUILD-AND-RUN.md](docs/BUILD-AND-RUN.md) | Bauen, Herunterladen, Öffnen und Nutzen, welche Datei für welches Gerät |
| [docs/SETUP.md](docs/SETUP.md) | Konten und Secrets für den Betreiber |
| [docs/RELEASE-CHECKLIST.md](docs/RELEASE-CHECKLIST.md) | Freigaben, Rechtsprüfung, Gerätetests, Store-Texte |
| [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) | Bauen, Testen, Architektur |
| [docs/hosting-overview.md](docs/hosting-overview.md) | Web-Hosting, Cache, Header |
| [docs/STORE-LISTINGS.md](docs/STORE-LISTINGS.md) | Texte für Play, Microsoft Store, Snap, Flathub, Tester-Einladung |
| [docs/STORE-POLICIES.de.md](docs/STORE-POLICIES.de.md) | Store-Richtlinien als Prüfliste je Store, mit Quellen und Status (englisch: [STORE-POLICIES.md](docs/STORE-POLICIES.md)) |
| [.github/ACCESSIBILITY.md](.github/ACCESSIBILITY.md) | Barrierefreiheit: Ziel, Stand, bekannte Lücken, Barriere melden (de/en) |
| [docs/ACCESSIBILITY.md](docs/ACCESSIBILITY.md) | Erklärung zur Barrierefreiheit (Entwurf) |
| [docs/secrets.md](docs/secrets.md) | Alle Secrets und Variablen der Abläufe |
| [docs/stores-pipelines.md](docs/stores-pipelines.md) | Store- und Deploy-Abläufe, Erstveröffentlichung |
| [docs/RELEASE-VERIFICATION.md](docs/RELEASE-VERIFICATION.md) | Downloads prüfen: Prüfsummen, SBOM, Signaturen |
| [docs/THIRD-PARTY-LICENSES.md](docs/THIRD-PARTY-LICENSES.md) | Lizenzen von libmpv, FFmpeg und weiteren Bausteinen |
| [SECURITY.md](SECURITY.md) | Sicherheitslücke melden |
| [CHANGELOG.md](CHANGELOG.md) | Änderungen je Version |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Mitarbeiten |
| [SUPPORT.md](SUPPORT.md) | Wo du Hilfe bekommst |
| [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) | Verhaltensregeln |
| [docs/telemetry.md](docs/telemetry.md) | Statistik, Absturzberichte, Selbsthosting |
| [packaging/README.md](packaging/README.md) | Installer, Store-Pakete, Signierung |

## Credits

Entwickelt von [Tim Hauke](https://github.com/VectoDE) für LineFM Studios. LINEFM und diese App gehören LineFM Studios.

Made by [Tim Hauke](https://github.com/VectoDE) with ♥. LineFM ist ein Angebot der RadioGruppe Deutschland im Auftrag der LINEFM Gruppe. LineFM Studios gehört Julian Gebauer. Die Sender werden über laut.fm ausgespielt. Schriften: Poppins und Syncopate (Lizenztexte in der App).

## Rechte

**Alle Rechte vorbehalten, keine Open-Source-Lizenz.** Das Repository ist seit dem 19.11.2026 öffentlich. Du darfst den Quellcode lesen und auf GitHub ansehen. Nutzungsrechte gibt dir das nicht: Nutzung, Kopie, Änderung und Weitergabe brauchen die schriftliche Erlaubnis des Rechteinhabers. Der verbindliche Text steht in [LICENSE](LICENSE). Es ist eine eigene Lizenz mit allen Rechten vorbehalten, deshalb zeigt GitHub keine SPDX-Lizenz an.

LINEFM, die Logos, das App-Icon und die Sendernamen sind Marken und Eigentum des Betreibers beziehungsweise der jeweiligen Inhaber (u. a. LINEFM, Radio3FM, FobFM, RadioGruppe Deutschland, laut.fm) und von dieser Rechtevergabe ausgenommen. Android, Google Play, Android Auto und Chromecast sind Marken von Google, Apple, iOS, CarPlay und AirPlay von Apple, Windows und Microsoft Store von Microsoft. Diese Namen werden nur zur Beschreibung der Kompatibilität genannt.

## English

The full English version is in [README.en.md](README.en.md), with the standards and compliance table. English documentation entry: [docs/en](docs/en/README.md).
