# Konfiguration

Alle Einstellungen, die beim Bauen der App festgelegt werden, liegen im Ordner [`config/`](../config/). Jedes Thema hat eine eigene Datei im Format YAML. Über jedem Schlüssel steht ein Kommentar: was er bedeutet, ob er Pflicht oder optional ist, welche Werte bzw. welches Format erlaubt sind, der Standardwert und ein Beispiel.

## Grundregel

- Im Repository liegt jede Datei nur als vollständiges Beispiel: `<thema>.example.yaml`. Alle Schlüssel sind da, jeweils mit dem Standardwert (leer bzw. aus).
- Wer etwas nutzen will, kopiert die Beispieldatei, entfernt `.example` aus dem Namen und füllt die Werte aus. Beispiel: `features.example.yaml` kopieren und als `features.yaml` speichern.
- Echte Dateien (ohne `example`) kommen nie ins Repository, `.gitignore` schließt sie aus. Ausnahme: `trustpilot.yaml` gehört ins Repository, weil sie nur öffentliche Kennungen enthält.
- Fehlt eine echte Datei, gilt der sichere Standard: Die Funktion ist aus.
- Weitere Ausnahme ist die Senderliste `stations.yaml`. Sie liegt gefüllt im Repository, damit die App ohne weitere Dateien funktioniert. Anleitung: [Sender verwalten](MANAGING-STATIONS.md).

## YAML in drei Regeln

1. Jede Zeile hat die Form `schluessel: wert`. Was hinter `#` steht, ist ein Kommentar.
2. Eingerückt wird mit zwei Leerzeichen, nie mit Tabs.
3. Text mit `#` oder `:` gehört in Anführungszeichen, z. B. `farbe: "#4B4B7D"`. `true` und `false` stehen ohne Anführungszeichen.

## Die Dateien

| Datei | Wofür | Liest die App? |
|---|---|---|
| `stations.yaml` | Senderliste | ja |
| `app.example.yaml` → `app.yaml` | Umgebung, Web-Adresse, Telemetrie, Firebase, Google Tag, Vertrauenssiegel, `STATIONS_URL` (feste https-Adresse zum Nachladen der Senderliste) | ja |
| `features.example.yaml` → `features.yaml` | Schalter. `showListenerCount`: Hörerzahl im Player zeigen (`true`/`false`, Standard `false`) | ja |
| `operator.example.yaml` → `operator.yaml` | Betreiberangaben fürs Impressum | noch nicht, nur Schema |
| `telemetry.example.yaml` → `telemetry.yaml` | Telemetrie getrennt von `app.yaml` | noch nicht, nur Schema; heute stehen die Werte in `app.yaml` |
| `copyright.example.yaml` → `copyright.yaml` | Copyright-Zeile aller Builds: `firstYear` (Jahr der Erstveröffentlichung, 1990 bis 2100, Standard `2026`), `continuing` (`true` = bis zum Baujahr, z. B. `2026-2027`, `false` = immer nur das erste Jahr, Standard `true`). Fehlt `copyright.yaml`, gilt die Beispieldatei. Details: [Copyright-Zeile](#copyright-zeile) | ja (Web-Build, Windows, macOS) |
| `trustpilot.example.yaml` → `trustpilot.yaml` | Trustpilot: `profileUrl` (Profilseite, schaltet alles ein), `businessUnitId` und `templateId` (nur für das Widget). Fehlt die Datei oder ist `profileUrl` leer, zeigt nichts Trustpilot. Details: [Trustpilot](#trustpilot) | ja (als `TRUST_TRUSTPILOT_URL`, `TRUSTPILOT_*`) |
| `updater.example.yaml` → `updater.yaml` | Desktop-Updater der direkten Downloads: `enabled` (`true`/`false`, Standard `false`), `channel` (`auto`, `stable`, `rc`, `beta`, `alpha`, Standard `auto`). Store-Builds setzen immer `UPDATER_ENABLED=false`. Details: [Desktop-Updater](de/desktop-updater.md) | ja (als `UPDATER_ENABLED`, `UPDATER_CHANNEL`) |

Alle Werte landen in der fertigen App und sind dort lesbar. Trage also nur öffentliche Kennungen ein, keine Passwörter oder geheimen Schlüssel.

## Lokal bauen

1. Beispieldatei kopieren und umbenennen, z. B. `config/features.example.yaml` → `config/features.yaml`.
2. Werte eintragen, z. B. `showListenerCount: true`.
3. Prüfen: `dart run tool/check_config.dart`. Jede Datei bekommt `OK` oder eine Meldung mit Zeile und Fehler.
4. Bauen mit `tool/build.ps1` (Windows) bzw. `tool/build.sh`, siehe [Bauen und Starten](BUILD-AND-RUN.md). Die Skripte prüfen `app.yaml`, `features.yaml` und `updater.yaml` und erzeugen daraus die Bauwerte `config/app.json`.

Ohne Skript: `dart run tool/check_config.dart --defines config/app.json`, danach `flutter build <ziel> --dart-define-from-file=config/app.json`. `config/app.json` ist eine erzeugte Datei, nicht von Hand bearbeiten.

## Bauen in GitHub Actions

In der CI gibt es keine echten Dateien. Die Werte kommen aus den Repository-Einstellungen (Settings → Secrets and variables → Actions). `.github/actions/write-config` nimmt die Standardwerte aus `app.example.yaml` und `features.example.yaml`, setzt die Variablen ein und schreibt `config/app.json`:

- Werte für `app.yaml`: Variablen und Secrets wie in [Einrichtung](SETUP.md) beschrieben.
- Updater: `config/updater.example.yaml` gilt unverändert (aus, Kanal `auto`). Einschalten nur über eine `config/updater.yaml` mit `enabled: true`, die der Workflow vor `write-config` anlegt. Store-Builds sowie Windows-ZIP, MSIX, `tar.gz`, `.deb`, `.rpm` und das App-AppImage hängen zusätzlich `--dart-define=UPDATER_ENABLED=false` an; nur Setup-EXE, DMG und Setup-AppImage übernehmen den Wert.
- Schalter: Variable `FEATURES_JSON` mit den Schaltern als JSON, z. B. `{"showListenerCount": true}`. Ohne Variable gilt `features.example.yaml`, also alles aus. Unbekannte Schlüssel oder andere Werte als `true`/`false` brechen den Build mit einer Meldung ab.

## Prüfung in der CI

Jeder Änderungsvorschlag führt `dart run tool/check_config.dart` aus. Geprüft wird:

- Über jedem Schlüssel steht ein Kommentar.
- Jede Beispieldatei enthält alle Schlüssel ihres Schemas, keine unbekannten, mit dem richtigen Typ und genau dem Standardwert.
- Formate: https-Adressen, Version (SemVer), `GTM-…`, `G-…`, Auswahlwerte, E-Mail, PLZ, Telefon.
- `app.example.yaml` enthält jeden Wert, den der App-Code liest.
- Die Senderliste besteht die strenge Prüfung der App (Kürzel `^[a-z0-9_-]{1,64}$`, Farbe `#RRGGBB`, Logos nur von erlaubten Hosts).
- Unbekannte Dateien im Ordner sind ein Fehler, damit ein Tippfehler im Dateinamen auffällt.

## Copyright-Zeile

Eine Quelle für alle Builds: `config/copyright.yaml`, ersatzweise `config/copyright.example.yaml`.

```yaml
firstYear: 2026
continuing: true
```

- `firstYear` ist das Jahr der Erstveröffentlichung (ganze Zahl von 1990 bis 2100).
- `continuing: true` hängt das Baujahr an (`2026`, ab 2027 `2026-2027`). `continuing: false` zeigt immer nur das erste Jahr. Das Baujahr folgt `SOURCE_DATE_EPOCH`, reproduzierbare Builds bleiben reproduzierbar.
- Web: `tool/web_postbuild.dart` ersetzt den Text zwischen den Markern `<!--copyright-years-->` in `web/index.html`. Lokale und Dev-Builds zeigen dort das erste Jahr als lesbaren Rückfall, nie einen Platzhalter.
- Windows (App, Setup-UI, Setup-Engine): `cmake/copyright.cmake` liest dieselbe Datei. macOS: `tool/copyright_xcconfig.dart` schreibt `Copyright.xcconfig` vor jedem `flutter build macos`.
- `dart run tool/check_config.dart` prüft Typ und Grenzen, `python3 tool/check_copyright.py` (CI) prüft, dass keine Stelle ein eigenes Jahr trägt und der Rückfall in `web/index.html` zum ersten Jahr passt. `LICENSE` bleibt bewusst statisch beim ersten Jahr und muss zu `firstYear` passen.
- Die App selbst zeigt keine Copyright-Zeile mit Jahr, nur die Web-Fußzeile und die Anwendungsinformationen der Desktop-Builds.

## Trustpilot

Alles ist eingebaut und bleibt unsichtbar, bis eine echte `config/trustpilot.yaml` im Repository liegt (Vorlage: `config/trustpilot.example.yaml`). Es gibt keine zweite Quelle: Die frühere Variable `TRUST_TRUSTPILOT_URL` in `app.yaml` und in den GitHub-Variablen entfällt.

```yaml
profileUrl: "https://www.trustpilot.com/review/linefm.de"
businessUnitId: "<24 Hexzeichen>"
templateId: "<24 Hexzeichen>"
```

| Stufe | Bedingung | Was erscheint |
|---|---|---|
| Aus | Datei fehlt, ist leer oder `profileUrl` ist leer | Nichts: kein Link, kein Widget, kein Badge, keine Texte in Einwilligung und Datenschutzerklärung, strenge CSP |
| Link | nur `profileUrl` | Eintrag „LINEFM bei Trustpilot bewerten“ in den Einstellungen (öffnet das Profil erst auf Tipp), schlichter Link in der Fußzeile der Ladeseite, Badge in beiden READMEs, Absatz zum Link in der Datenschutzerklärung |
| Widget | `profileUrl`, `businessUnitId` und `templateId` | zusätzlich nur in der Web-Version: eigene Einwilligung (Dialog beim Start, Schalter in den Einstellungen, Widerruf lädt die Seite einmal neu), danach die TrustBox in „Über die App“; CSP erlaubt `widget.trustpilot.com` in `script-src` und `frame-src`; Abschnitt zum Widget in der Datenschutzerklärung |

- Prüfung: `dart run tool/check_config.dart` (https-Adresse auf `www.trustpilot.com` oder `de.trustpilot.com`, Pfad `/review/<Domain>`; IDs mit 24 Hexzeichen). Eine leere echte Datei gilt als gültig und heißt „aus“.
- Bauwerte: `check_config --defines` und `.github/actions/write-config` lesen die Datei und setzen `TRUST_TRUSTPILOT_URL`, `TRUSTPILOT_BUSINESS_UNIT_ID`, `TRUSTPILOT_TEMPLATE_ID`; `tool/web_postbuild.dart` leitet daraus Link und CSP ab.
- README-Badge: `python3 tool/trustpilot_readme.py --write` setzt das Badge aus der Datei in `README.md` und `README.en.md` (zwischen den Marken `trustpilot:start` und `trustpilot:end`) und entfernt es wieder; `python3 tool/trustpilot_readme.py` ohne Option prüft nur, die CI ruft das auf.
- Datenschutzerklärung: Die Anbieter-Schlüssel `trustpilot` (Link) und `trustpilot-widget` (Widget) schalten die Blöcke mit `requires` frei. Der Wortlaut ist ein Entwurf und braucht die Anwaltsprüfung, siehe [Material für den Anwalt](LAWYER-BRIEFING.md).
- Konto, Profil und Auswahl des Gratis-Widgets: [Einrichtung, Schritt 11.2](SETUP.md).

## Ein neues Thema ergänzen

Neue Datei `config/<thema>.example.yaml` mit Kommentar über jedem Schlüssel anlegen, das Schema in `tool/check_config.dart` (`_schemas`) eintragen und hier in der Tabelle ergänzen.
