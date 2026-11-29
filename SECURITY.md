# Sicherheitsrichtlinie

Hier steht, wie du eine Sicherheitslücke in LINEFM Radio meldest und was danach passiert.

## Lücke melden

Bitte **nicht** öffentlich als Ticket oder in den Discussions melden. Nutze das vertrauliche Meldeformular von GitHub:

**<https://github.com/VectoDE/linefm-radio-app/security/advisories/new>**

(Reiter Security > "Report a vulnerability". Du brauchst ein GitHub-Konto. Die Meldung sehen nur die Betreuer des Repositorys. Dieselbe Angabe steht in [web/.well-known/security.txt](web/.well-known/security.txt). Eine E-Mail-Adresse veröffentlichen wir bewusst nicht.)

Hilfreich sind:

- betroffene Version oder Plattform (Android, Windows, Web usw.)
- Schritte zum Nachstellen oder ein kleines Beispiel
- was du für die Auswirkung hältst
- ob und wann du die Lücke veröffentlichen willst

Bitte keine Daten Dritter abgreifen, keine Last-Tests gegen app.linefm.de oder die Dienste von laut.fm, Apple und Google und keine Social-Engineering-Versuche gegen Personen.

## Was du von uns erwarten kannst

Das Projekt wird von einer Einzelperson betreut. Die Fristen sind deshalb Zielwerte, keine Zusagen:

| Schritt | Ziel |
|---|---|
| Eingang bestätigen | innerhalb von 7 Tagen |
| erste Einschätzung | innerhalb von 14 Tagen |
| Fehlerbehebung | je nach Schwere, kritische Lücken zuerst |
| Veröffentlichung der Korrektur | gemeinsam mit dir abgestimmt, üblich sind bis zu 90 Tage |

Wir nennen dich auf Wunsch im Changelog. Ein Kopfgeld gibt es nicht.

## Unterstützte Versionen

| Version | Unterstützt |
|---|---|
| 1.0.x (noch nicht veröffentlicht) | ja, sobald veröffentlicht |
| ältere Vorabstände | nein |

## Was zum Umfang gehört

- die App (Android, iOS, macOS, Windows, Linux) und die Web-Version unter app.linefm.de
- die Konfigurationen in `deploy/` (nginx, Traefik, Plesk, Cloudflare, Telemetrie)
- die Build- und Release-Abläufe in `.github/workflows/`

Nicht dazu gehören Lücken in Diensten Dritter (laut.fm, Apple iTunes Search, Google Cast, Hosting-Anbieter). Bitte melde sie dem jeweiligen Betreiber.

## Bekannte, bewusst akzeptierte Punkte

- Die Content-Security-Policy erlaubt Inline-Stile nur per SHA-256-Hash und Build-Nonce, ohne `unsafe-inline`. Hashes und Nonce erzeugt der Bau. Einzelheiten: [docs/hosting-uebersicht.md](docs/hosting-uebersicht.md), Abschnitt Security-Header. In den Vorlagen unter `deploy/` steht `'unsafe-inline'` nur als Platzhalter, den `tool/web_postbuild.dart` ersetzt; `tool/a11y/csp_check.mjs` bricht ab, wenn er im Ergebnis stehen bleibt.
- Trusted Types (`require-trusted-types-for 'script'`) sind nicht gesetzt. Google Tag Manager und gtag.js, die nach Einwilligung geladen werden, fügen Skripte ohne Trusted-Types-Policy ein; die Prüfung in der CI läuft ohne Tag-Manager-ID und könnte diesen Pfad nicht absichern. Alle anderen Direktiven bleiben streng (Test `test/tool/web_postbuild_csp_test.dart`).
- step-security/harden-runner läuft in allen Jobs mit `egress-policy: audit`, nicht `block`. Die Jobs laden aus vielen, je nach Plattform wechselnden Quellen (Flutter-SDK und Engine-Artefakte, pub.dev, Maven/Google, Gradle, CocoaPods, npm, Container-Registries); eine unvollständige Liste erlaubter Ziele bricht Builds und Releases ab, ohne dass sich das vorab prüfen lässt. Die Audit-Protokolle bleiben je Lauf einsehbar. Der Gradle-Wrapper prüft die Distribution per `distributionSha256Sum` (offizielle Prüfsumme von services.gradle.org); eine Gradle-Abhängigkeitsverifizierung (`verification-metadata.xml`) ist noch nicht eingerichtet.
- `smtc_windows` 1.1.0 (neueste Version auf pub.dev, 18.08.2025) bringt in `rust/Cargo.lock` tokio 1.39.2 (RUSTSEC-2025-0023 / GHSA-rr8g-9fpq-6wmg, CVSS 2.7; RUSTSEC-2026-0386), anyhow 1.0.82 (RUSTSEC-2026-0190) sowie die nicht mehr gepflegten Crates adler und pin-utils mit. Es gibt keine neuere Version des Plugins. Alle Funde betreffen Speichersicherheit nur bei bestimmten API-Aufrufen (Broadcast-Kanal mit nicht-`Sync`-Typen, `AsyncFd` nur unter Unix, `Error::downcast_mut`), die der Plugin-Code nicht nutzt; Eingaben aus dem Netz erreichen das Plugin nicht, es steuert nur die Windows-Mediensteuerung. Akzeptiert bis 31.05.2027 (`osv-scanner-native.toml`); danach schlägt die Prüfung wieder fehl und der Punkt wird neu bewertet.
- Windows: Die Wiedergabe nutzt die vorgebaute `libmpv-2.dll` mit FFmpeg aus dem Archiv `mpv-dev-x86_64-20230924-git-652a1dd.7z` (Stand 24.09.2023), geladen von `media_kit_libs_windows_audio` 1.0.9. Weder das Paket (neueste Version auf pub.dev: 1.0.9 vom 27.09.2023) noch das Build-Repository `media-kit/libmpv-win32-audio-build` (neueste Version 2023-09-24) haben einen neueren Stand. Die späteren FFmpeg-CVEs wurden einzeln gegen diesen Audio-Minimal-Build abgeglichen: Für den Audio-Pfad relevant sind CVE-2025-22919, CVE-2024-36618, CVE-2025-9951 und CVE-2025-22921 (die letzten beiden nur über eingebettete Cover-Bilder), möglicherweise betroffen sind CVE-2023-51793, CVE-2025-25473 und CVE-2026-30999. Die App spielt nur Sender von laut.fm über HTTPS ab (Stream-URLs nur `https`), Eingaben stammen damit von einer festen Quelle. Das Archiv wird zusätzlich zur MD5-Prüfung von upstream per SHA-256 geprüft (`cmake/third_party_patches.cmake`). Akzeptiert bis 31.05.2027; bis dahin wird geprüft, ob ein neuerer Build erscheint oder libmpv in der CI selbst gebaut wird, und die CVEs werden gegen die Bau-Konfiguration abgeglichen.
- Flatpak und Snap bauen FFmpeg 8.0 (`ffmpeg-8.0.tar.xz`). Auf ffmpeg.org gibt es die Fehlerkorrektur-Version 8.0.3 (`ffmpeg-8.0.3.tar.xz`, 11.407.656 Byte, https://ffmpeg.org/releases/). Die Aktualisierung braucht die SHA-256-Prüfsumme aus dem heruntergeladenen Archiv; der Download wartet auf die Freigabe des Inhabers. Beide Pakete sind noch nie veröffentlicht worden. Akzeptiert bis 28.02.2027, spätestens vor der ersten Veröffentlichung von Flatpak oder Snap wird auf 8.0.3 oder neuer umgestellt.
- Telemetrie-Schlüssel (Umami-Website-ID, Sentry-DSN) stehen im Binary. Das sind öffentliche Kennungen, keine Geheimnisse (siehe [docs/telemetry.md](docs/telemetry.md)).

## So wird die Sicherheit geprüft

| Prüfung | Werkzeug | Wo | Wann |
|---|---|---|---|
| Bekannte Schwachstellen in Dart- und npm-Paketen | OSV-Scanner auf `pubspec.lock` und `tool/a11y/package-lock.json` | `supply-chain.yml` | Push auf `main`, jeder Änderungsvorschlag, wöchentlich |
| Bekannte Schwachstellen in Lock-Dateien, die Plugins für ihren nativen Code mitbringen (z. B. `Cargo.lock` von `smtc_windows`) | OSV-Scanner über die Lock-Dateien aus dem Pub-Cache nach `flutter pub get`; akzeptierte Funde mit Ablaufdatum in `osv-scanner-native.toml` | `supply-chain.yml` | Push auf `main`, jeder Änderungsvorschlag, wöchentlich |
| Secrets in der Git-Historie | gitleaks (CLI, Version und SHA-256 fest im Workflow) | `supply-chain.yml` | Push auf `main`, jeder Änderungsvorschlag, wöchentlich |
| Schwachstellen, Secrets und Fehlkonfiguration (Dateisystem, Dockerfile) sowie der gebaute Web-Container (`deploy/traefik/Dockerfile`) | Trivy (CLI, Version und SHA-256 fest), Ergebnisse in Code Scanning, HIGH/CRITICAL brechen ab (im Container nur, wenn es eine Korrektur gibt) | `supply-chain.yml` | Push auf `main`, jeder Änderungsvorschlag, wöchentlich |
| Sicherheit der Workflows | zizmor (Ergebnisse in Code Scanning) und actionlint | `supply-chain.yml` | Push auf `main`, jeder Änderungsvorschlag, wöchentlich |
| Updates für Actions, Pub, Gradle, Docker, Compose und npm | Dependabot | `.github/dependabot.yml` | wöchentlich, mit 7 Tagen Wartezeit; Sicherheitsupdates sofort und je Ökosystem gebündelt |
| Statische Analyse | CodeQL (Workflows bei jedem Änderungsvorschlag, Kotlin wöchentlich, Swift von Hand) | `codeql.yml` | Push auf `main`, jeder Änderungsvorschlag, wöchentlich |
| Statische Analyse für Kotlin, Swift, JavaScript, Python, Bash, Dockerfile, Compose und Workflows | Semgrep Community Edition (ohne Konto, Image per Digest), Ergebnisse in Code Scanning | `semgrep.yml` | Push auf `main`, jeder Änderungsvorschlag, wöchentlich |
| Dart-Code | `flutter analyze --fatal-infos` (CodeQL und Semgrep kennen Dart nicht) | `ci.yml` | Push auf `main`, jeder Änderungsvorschlag, wöchentlich |
| Robustheit der Parser (laut.fm, iTunes, Cover-Cache) | zufallsbasierte Tests mit festem Seed, siehe unten | `ci.yml` (`test/data/fuzz/`) | Push auf `main`, jeder Änderungsvorschlag, wöchentlich |
| Abhängigkeiten und Code (SCA, SAST) | Snyk, Ergebnisse in Code Scanning | `snyk.yml` | Push auf `main`, jeder Änderungsvorschlag, wöchentlich |
| Code-Qualität und Sicherheits-Hotspots | SonarCloud (Quality Gate) | `sonar.yml` | Push auf `main`, jeder Änderungsvorschlag, wöchentlich |
| Repo-Hygiene | OpenSSF Scorecard | `scorecard.yml` | Push auf `main`, wöchentlich |
| Barrierefreiheit der Web-Version | axe-core mit Playwright | `a11y.yml` | Push auf `main`, jeder Änderungsvorschlag, wöchentlich |
| Offene Alerts als Tickets | eigener Abgleich, siehe unten | `security-alerts.yml` | nach jedem Scanner-Lauf auf `main`, wöchentlich |

Zum Fuzzing: Die Parser für die Antworten von laut.fm und der iTunes-Suche und das Laden des Cover-Caches bekommen in jedem Testlauf Tausende zufällig erzeugte, auch kaputte Eingaben (eigener Generator, fester Seed, keine zusätzliche Abhängigkeit). Sie dürfen dabei nie abstürzen; erlaubt ist nur der vorgesehene Fehlertyp `LautApiException`. Die Tests haben zwei echte Fehler gefunden, beide sind behoben: Zahlen wie `1e999` (in JSON gültig, in Dart unendlich) und Zeitstempel außerhalb des gültigen Bereichs im gespeicherten Cache. OpenSSF Scorecard wertet das nicht als Fuzzing. Erkannt werden dort nur OSS-Fuzz, ClusterFuzzLite und Fuzzing in einigen anderen Sprachen (Go, Haskell, JavaScript mit fast-check, Erlang, F#), Dart nicht.

Ein Eintrag bei bestpractices.dev ist nicht möglich: Das Badge verlangt eine Open-Source-Lizenz, LINEFM Radio ist proprietär.

Signierte Releases: Jede Release-Datei trägt eine GitHub-Attestierung und eine cosign-Signatur (`*.sigstore.json`), optional `SHA256SUMS.txt.asc` (GPG). Prüfen: [docs/RELEASE-VERIFIZIEREN.md](docs/RELEASE-VERIFIZIEREN.md).

## Vom Fund bis zur Behebung

1. Erkennen: Die Scanner aus der Tabelle laufen bei jedem Push auf `main` (also nach jedem Merge), bei jedem Änderungsvorschlag und wöchentlich. Ihre Ergebnisse landen in Code Scanning, Dependabot-Alerts oder Secret Scanning.
2. Erfassen: Nach jedem Lauf von CodeQL, Semgrep, Scorecard und Supply Chain auf `main` (und montags) gleicht `security-alerts.yml` die offenen Alerts ab. Für jeden neuen Alert entsteht ein Ticket mit dem Label `typ:sicherheit` und einer Aufgabenliste. Weil das Repository öffentlich ist, nennt das Ticket nur Quelle, Nummer, Schweregrad und den Link zum Alert; Details sehen nur Betreuer. Ein echter, ausnutzbarer Fund wird zusätzlich als privates Security Advisory geführt, nie in einem öffentlichen Ticket beschrieben.
3. Bewerten: Jeder Fund wird gegengeprüft (erreichbarer Pfad, echte Eingabequelle). Critical und High zuerst.
4. Beheben: Korrektur per Änderungsvorschlag mit Zuordnung zum Ticket im Commit-Text. Die CI muss grün sein. Dependabot-Sicherheitsupdates sind aktiv; ihre Änderungsvorschläge werden nach grüner CI zeitnah gemergt.
5. Abschließen: Nach dem Merge laufen die Scanner auf `main` erneut. Ist der Alert zu, schließt `security-alerts.yml` das Ticket automatisch; öffnet er sich wieder, wird das Ticket wieder geöffnet.
6. Verwerfen nur mit Begründung: Ein Alert wird nur als „False positive“ oder „Won't fix“ verworfen, wenn das sachlich begründet ist (z. B. strukturell nicht erreichbare Scorecard-Checks, siehe unten). Die Begründung steht im Alert.

Dependabot- und Secret-Scanning-Alerts kann der Standard-Token der Actions nicht lesen. Der Inhaber hat entschieden, dafür kein zusätzliches Token einzurichten. `security-alerts.yml` gleicht deshalb regulär nur Code Scanning ab und weist mit einem Hinweis darauf hin. Dependabot- und Secret-Funde werden über die Security-Ansicht des Repositories geprüft.

### Branch-Schutz und Merge-Ablauf

Der Branch-Schutz von `main` verlangt keine Pflicht-Freigabe durch eine zweite Person. Das ist eine Entscheidung des Inhabers; das Projekt hat einen einzigen Entwickler. Dependabot-Änderungen werden nach grüner CI zeitnah gemergt (Merge-Wächter). Die Scorecard-Checks Code-Review und Branch-Protection bleiben dadurch teilweise unerreicht (siehe unten). Der Scorecard-Alert zu Branch-Protection ist deshalb als „Won't fix“ verworfen. Begründung im Alert: Projekt mit einem einzigen Betreuer, keine zweite Person für Reviews; jede Änderung läuft über einen Änderungsvorschlag mit voller CI und Pflicht-Statusprüfungen.

### Scorecard-Checks, die strukturell nicht voll erreichbar sind

- Code-Review: Das Projekt hat einen einzigen Entwickler. Scorecard zählt nur Änderungen, die eine zweite Person freigegeben hat; Selbstfreigaben sind auf GitHub nicht möglich.
- Fuzzing: Die Parser werden mit zufallsbasierten Tests geprüft (siehe oben). Scorecard erkennt für Dart keine Fuzzing-Integration.
- CII Best Practices: Der Eintrag bei bestpractices.dev setzt eine Open-Source-Lizenz voraus; die App ist proprietär.
- Maintained: Scorecard vergibt 0 Punkte, solange das Repository jünger als 90 Tage ist. Das Repository wurde am 18.11.2026 angelegt; ab dem 16.02.2027 wertet Scorecard die tatsächliche Aktivität. Bis dahin ist der Alert als „Won't fix“ verworfen, mit dieser Begründung.
- SAST und CI-Tests: Scorecard bewertet die letzten 30 Commits bzw. Änderungsvorschläge. Ältere Merges ohne Prüfung fallen nach und nach aus diesem Fenster; laufen CodeQL, Semgrep und die CI bei jedem Änderungsvorschlag.

## In English

Please report security vulnerabilities privately through GitHub's form: <https://github.com/VectoDE/linefm-radio-app/security/advisories/new>. Do not open a public ticket. We aim to acknowledge a report within 7 days and to give a first assessment within 14 days. We follow coordinated disclosure: the fix and the advisory are published together with you, usually within 90 days. The project is maintained by one person, so these are targets, not guarantees.

**Review model.** LINEFM Radio is a single-maintainer project, so a review by a second person is not possible. Every change to `main` still goes through a change proposal on GitHub that has to pass the full CI suite and all required status checks (tests, static analysis, security scanners) before it is merged. All signing (platform code signing for Android, Windows and macOS as well as cosign keyless signatures and GitHub provenance attestations) happens only when the build is called from the release workflow (`release.yml`) with a version or runs on a `v*` release tag, never for a proposed change. The OpenSSF Scorecard findings for code review and branch protection are therefore accepted as structurally unreachable, not ignored.

**Accepted points.** The style-src `'unsafe-inline'` in the hosting templates under `deploy/` is only a placeholder; `tool/web_postbuild.dart` replaces it with the build nonce and SHA-256 hashes, and `tool/a11y/csp_check.mjs` fails if it survives. Trusted Types (`require-trusted-types-for 'script'`) are not enabled: Google Tag Manager and gtag.js, loaded after consent, inject scripts without a Trusted Types policy, and the CI check runs without a tag manager ID, so it could not cover that path. All other directives stay strict (`test/tool/web_postbuild_csp_test.dart`). harden-runner runs with `egress-policy: audit` instead of `block`: the jobs download from many platform-specific sources (Flutter SDK and engine artifacts, pub.dev, Maven/Google, Gradle, CocoaPods, npm, container registries), and an incomplete allowlist would break builds and releases in ways that cannot be checked beforehand; the audit logs stay available per run. The Gradle wrapper verifies the distribution with `distributionSha256Sum` (official checksum from services.gradle.org); Gradle dependency verification (`verification-metadata.xml`) is not set up yet. `smtc_windows` 1.1.0 (latest on pub.dev) ships tokio 1.39.2 (RUSTSEC-2025-0023 / GHSA-rr8g-9fpq-6wmg, CVSS 2.7; RUSTSEC-2026-0386), anyhow 1.0.82 (RUSTSEC-2026-0190) and the unmaintained crates adler and pin-utils in its `rust/Cargo.lock`. No newer plugin release exists; the findings need API calls the plugin code does not make, and no network input reaches the plugin. Accepted until 2027-05-31 in `osv-scanner-native.toml`, after which the supply-chain check fails again. Windows playback uses the prebuilt `libmpv-2.dll` with FFmpeg from `mpv-dev-x86_64-20230924-git-652a1dd.7z` (2023-09-24), loaded by `media_kit_libs_windows_audio` 1.0.9; neither the package nor `media-kit/libmpv-win32-audio-build` has a newer release. Later FFmpeg CVEs were matched one by one against this audio-only build: relevant to the audio path are CVE-2025-22919, CVE-2024-36618, CVE-2025-9951 and CVE-2025-22921 (the latter two only via embedded cover art), possibly affected are CVE-2023-51793, CVE-2025-25473 and CVE-2026-30999; the app only plays laut.fm stations over HTTPS. The archive is now verified by SHA-256 in addition to the upstream MD5 (`cmake/third_party_patches.cmake`). Accepted until 2027-05-31. Flatpak and Snap build FFmpeg 8.0; the bug-fix release 8.0.3 is available, and the bump waits for the owner to approve downloading the archive for its SHA-256. Neither package has been published yet. Accepted until 2027-02-28, and in any case switched to 8.0.3 or newer before the first Flatpak or Snap release.
