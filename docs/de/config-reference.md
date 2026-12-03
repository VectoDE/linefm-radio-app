# Konfigurationsreferenz

Alle Dateien in `config/` mit jedem Schlüssel auf einen Blick. Grundlage sind die Beispieldateien `config/*.example.yaml`, `config/stations.yaml` und die Schemas in `tool/check_config.dart`. Wie du die Dateien anlegst und baust, erklärt die Anleitung [Konfiguration](../CONFIGURATION.md). English: [Configuration reference](../en/config-reference.md).

## Grundregeln

- Im Repository liegen nur `<thema>.example.yaml`. Zum Nutzen kopierst du die Datei und entfernst `.example` aus dem Namen. Fehlt die echte Datei, gilt die Beispieldatei, also die Standardwerte.
- Echte Dateien bleiben lokal. Ausnahmen: `stations.yaml` liegt gefüllt im Repository, `trustpilot.yaml` gehört ins Repository.
- Alle Werte landen lesbar in der fertigen App. Trag nur öffentliche Kennungen ein.
- `dart run tool/check_config.dart` prüft jede Datei: Kommentar über jedem Schlüssel, keine unbekannten Schlüssel, Typ, Format und in Beispieldateien genau der Standardwert. Unbekannte Dateien im Ordner sind ein Fehler.
- `dart run tool/check_config.dart --defines config/app.json` (lokal, auch über `tool/build.ps1` oder `tool/build.sh`) oder `.github/actions/write-config` (CI) erzeugen daraus die Bauwerte. Gebaut wird mit `--dart-define-from-file=config/app.json`.

Spalte „Pflicht“: so steht es im Kommentar der Beispieldatei. Das Prüfwerkzeug selbst prüft Typ und Format; ein leerer Text ist dort überall erlaubt, wo das Format `^$|…` zulässt.

## Übersicht

| Datei | Liest die App? |
|---|---|
| [`app.yaml`](#appyaml) | ja, als Bauwerte |
| [`features.yaml`](#featuresyaml) | ja, als Bauwert |
| [`updater.yaml`](#updateryaml) | ja, als `UPDATER_ENABLED`, `UPDATER_CHANNEL` |
| [`trustpilot.yaml`](#trustpilotyaml) | ja, als `TRUST_TRUSTPILOT_URL`, `TRUSTPILOT_*` |
| [`copyright.yaml`](#copyrightyaml) | Web-Build, Windows, macOS beim Bauen |
| [`stations.yaml`](#stationsyaml) | ja, gebündelt und optional über `STATIONS_URL` |
| [`operator.yaml`](#operatoryaml) | noch nicht, nur Schema |
| [`telemetry.yaml`](#telemetryyaml) | noch nicht, nur Schema |

## app.yaml

Vorlage `config/app.example.yaml`. Die App liest die Werte in `lib/core/config/app_config.dart` über `String.fromEnvironment` oder `bool.fromEnvironment` unter demselben Namen. Die CI nimmt die Werte aus Variablen und Secrets der Repository-Einstellungen ([Einrichtung](../SETUP.md)).

| Schlüssel | Typ | Pflicht | Format / Werte | Standard | Wirkung |
|---|---|---|---|---|---|
| `APP_ENV` | Auswahl | ja | `dev`, `prod` | `dev` | Umgebung der App; Rückfall für `SENTRY_ENVIRONMENT` |
| `WEB_BASE_URL` | Text | ja | https-Adresse ohne `/` am Ende | `https://app.linefm.de` | Adresse der Web-App für Deep Links, Sitemap, Canonical |
| `UMAMI_URL` | Text | optional | https-Adresse oder leer | leer (aus) | Umami-Server für anonyme Statistik, nur nach Einwilligung |
| `UMAMI_WEBSITE_ID` | Text | optional, nur mit `UMAMI_URL` | UUID | leer | Website-ID in Umami |
| `SENTRY_DSN` | Text | optional | https-Adresse oder leer | leer (aus) | Absturzberichte (GlitchTip/Sentry), nur nach Einwilligung |
| `SENTRY_ENVIRONMENT` | Text | optional | Text | leer (dann `APP_ENV`) | Umgebungsname in den Absturzberichten |
| `FIREBASE_ENABLED` | Bool | optional | `true`, `false` | `false` | Firebase (Push, Crashlytics) einschalten |
| `FIREBASE_API_KEY` | Text | optional, nur mit `FIREBASE_ENABLED: true` | Text | leer | Kennung aus der Firebase-Konsole |
| `FIREBASE_PROJECT_ID` | Text | wie oben | Text | leer | Kennung aus der Firebase-Konsole |
| `FIREBASE_MESSAGING_SENDER_ID` | Text | wie oben | Text | leer | Kennung aus der Firebase-Konsole |
| `FIREBASE_APP_ID_ANDROID` | Text | wie oben | Text | leer | App-ID Android |
| `FIREBASE_APP_ID_IOS` | Text | wie oben | Text | leer | App-ID iOS |
| `FIREBASE_APP_ID_MACOS` | Text | wie oben | Text | leer | App-ID macOS |
| `FIREBASE_APP_ID_WEB` | Text | wie oben | Text | leer | App-ID Web |
| `WS_ENABLED` | Bool | optional | `true`, `false` | `false` | laut.fm-WebSocket statt Abfrage im Intervall ([ADR 0002](../adr/0002-laut-fm-websocket-off-polling.md)) |
| `GSC_VERIFICATION` | Text | optional | Text | leer (kein Meta-Tag) | Bestätigungscode der Google Search Console in der Web-App |
| `GTM_ID` | Text | optional | `GTM-` + Großbuchstaben/Ziffern oder leer | leer (aus) | Google Tag Manager, nur nach Einwilligung |
| `GA4_MEASUREMENT_ID` | Text | optional | `G-` + Großbuchstaben/Ziffern oder leer | leer (aus) | Google Analytics 4, nur nach Einwilligung |
| `TRUST_GRIDINSOFT_URL` | Text | optional | https-Adresse oder leer | leer (kein Siegel) | Profil-Link für das Gridinsoft-Siegel, nur mit echtem Eintrag |
| `STATIONS_URL` | Text | optional | https-Adresse ohne Port, Zugangsdaten und `#` | leer (nur gebündelte Liste) | Adresse, von der die App die Senderliste beim Start nachlädt, siehe [stations.yaml](#stationsyaml) |

Die `FIREBASE_*`-Kennungen außer `FIREBASE_ENABLED` liest `lib/` nicht über `fromEnvironment`; sie stehen im Schema und werden geprüft.

## features.yaml

Vorlage `config/features.example.yaml`. Fehlt die Datei, ist jede Funktion aus. In der CI kommt der Wert aus der Variable `FEATURES_JSON`, z. B. `{"showListenerCount": true}`; unbekannte Schlüssel oder andere Werte als `true`/`false` brechen den Build ab.

| Schlüssel | Typ | Pflicht | Werte | Standard | Wirkung |
|---|---|---|---|---|---|
| `showListenerCount` | Bool | optional | `true`, `false` | `false` | Hörerzahl im Player zeigen; nur dann fragt die App sie bei laut.fm ab. Bauwert `showListenerCount` |

## updater.yaml

Vorlage `config/updater.example.yaml`. Gilt nur für die direkten Desktop-Downloads; Store-Builds setzen immer `--dart-define=UPDATER_ENABLED=false`. Details: [Desktop-Updater](desktop-updater.md).

| Schlüssel | Typ | Pflicht | Werte | Standard | Bauwert | Wirkung |
|---|---|---|---|---|---|---|
| `enabled` | Bool | optional | `true`, `false` | `false` | `UPDATER_ENABLED` | `false`: keine Anfrage an GitHub, nur ein Link zur Release-Seite |
| `channel` | Auswahl | optional | `auto`, `stable`, `rc`, `beta`, `alpha` | `auto` | `UPDATER_CHANNEL` | Standardkanal, solange in den Einstellungen nichts gewählt ist; `auto` folgt der Stufe der installierten Version |

## trustpilot.yaml

Vorlage `config/trustpilot.example.yaml`. Fehlt die Datei, ist sie leer oder ist `profileUrl` leer, erscheint nirgends etwas von Trustpilot. Eine leere echte Datei ist gültig. Die Stufen Aus, Link und Widget beschreibt [Konfiguration, Trustpilot](../CONFIGURATION.md#trustpilot).

| Schlüssel | Typ | Pflicht | Format | Standard | Bauwert | Wirkung |
|---|---|---|---|---|---|---|
| `profileUrl` | Text | optional | `https://www.trustpilot.com/review/<domain>` oder `https://de.trustpilot.com/review/<domain>` | leer (aus) | `TRUST_TRUSTPILOT_URL` | schaltet alles ein: Eintrag in den Einstellungen, Link in der Fußzeile, README-Badge |
| `businessUnitId` | Text | optional | 24 Hexzeichen (klein) | leer (nur Link) | `TRUSTPILOT_BUSINESS_UNIT_ID` | nötig für das TrustBox-Widget |
| `templateId` | Text | optional | 24 Hexzeichen (klein) | leer (nur Link) | `TRUSTPILOT_TEMPLATE_ID` | Vorlage des TrustBox-Widgets; lädt nur nach Einwilligung |

Außer `check_config --defines` und `write-config` lesen `tool/web_postbuild.dart` (Link und CSP) und `tool/trustpilot_readme.py` (README-Badge) die Datei.

## copyright.yaml

Vorlage `config/copyright.example.yaml`; fehlt `copyright.yaml`, gilt die Vorlage. Gelesen beim Bauen von `tool/web_postbuild.dart` (Web-Fußzeile), `cmake/copyright.cmake` (Windows) und `tool/copyright_xcconfig.dart` (macOS). Details: [Konfiguration, Copyright-Zeile](../CONFIGURATION.md#copyright-zeile).

| Schlüssel | Typ | Pflicht | Werte | Standard | Wirkung |
|---|---|---|---|---|---|
| `firstYear` | Ganzzahl | ja | 1990 bis 2100 | `2026` | Jahr der Erstveröffentlichung, Anfang der Copyright-Zeile |
| `continuing` | Bool | optional | `true`, `false` | `true` | `true`: Zeile läuft bis zum Baujahr (`2026-2027`); `false`: immer nur `firstYear` |

## stations.yaml

Die Senderliste. Sie liegt gefüllt im Repository und wird mit der App gebündelt. Die App und `tool/check_config.dart` nutzen dieselbe Prüfung (`lib/domain/stations_config.dart`). Mit gesetztem `STATIONS_URL` lädt die App beim Start eine Fassung von dieser Adresse nach; ist sie nicht erreichbar oder fehlerhaft, gilt die gebündelte Liste. Anleitung: [Sender verwalten](../MANAGING-STATIONS.md).

Oberste Ebene:

| Schlüssel | Typ | Pflicht | Werte | Wirkung |
|---|---|---|---|---|
| `schemaVersion` | Ganzzahl | ja | `1` | Fassung des Formats |
| `sender` | Liste | ja | mindestens ein angezeigter Sender, höchstens 50 (aktive und ausgeblendete zusammen) | Reihenfolge in der Datei = Reihenfolge in der App |

Je Sender:

| Schlüssel | Typ | Pflicht | Format | Standard | Wirkung |
|---|---|---|---|---|---|
| `kuerzel` | Text | ja | `^[a-z0-9_-]{1,64}$` | – | Kürzel aus `laut.fm/<kuerzel>`; daran hängen Favoriten und Wecker, später nicht ändern. Stream- und API-Adresse leitet die App daraus ab |
| `name` | Text | ja | höchstens 40 Zeichen, keine Steuerzeichen | – | Anzeigename |
| `farbe` | Text | ja | `"#RRGGBB"` in Anführungszeichen | – | Farbe des Senders |
| `logo` | Text | ja | https-Adresse auf `cdn.linefm.de` oder `assets.laut.fm`, höchstens 512 Zeichen | – | Logo-Adresse; die erlaubten Hosts stehen fest im Code |
| `logoDatei` | Text | optional | `assets/images/stations/<name>.png` | keins | gebündeltes Logo (offline, Android Auto, Widget, CarPlay); neue Logos brauchen eine neue App-Version |
| `aktiv` | Bool | optional | `true`, `false` | `true` | Sender anzeigen oder vorübergehend ausblenden |

Die Datei darf höchstens 64 KiB groß sein. JSON wird als Teilmenge von YAML ebenfalls angenommen; jedes Release hängt `stations.json` an.

## operator.yaml

Vorlage `config/operator.example.yaml`. Nur Schema: Die App liest die Datei noch nicht. Die Pflichtangaben fürs Impressum sollte ein Anwalt prüfen.

| Schlüssel | Typ | Pflicht | Format | Standard |
|---|---|---|---|---|
| `name` | Text | ja | Text | leer |
| `rechtsform` | Text | optional | Text | leer |
| `vertretenDurch` | Text | bei Unternehmen | Text | leer |
| `strasse` | Text | ja | Text | leer |
| `plz` | Text | ja | 3 bis 10 Zeichen aus Ziffern, Buchstaben, Leerzeichen, `-` | leer |
| `ort` | Text | ja | Text | leer |
| `land` | Text | ja | Text | leer |
| `email` | Text | ja | `name@domain.tld` | leer |
| `telefon` | Text | optional | 5 bis 30 Zeichen aus Ziffern, Leerzeichen, `+ ( ) / -` | leer |
| `ustId` | Text | optional | Text | leer |
| `verantwortlichInhalt` | Text | optional | Text | leer |

## telemetry.yaml

Vorlage `config/telemetry.example.yaml`. Nur Schema: Die App liest die Datei noch nicht, heute stehen diese Werte in `app.yaml` (`UMAMI_*`, `SENTRY_*`, `FIREBASE_ENABLED`). Betrieb: [Telemetrie](../telemetry.md).

| Schlüssel | Typ | Pflicht | Format | Standard | Entspricht heute |
|---|---|---|---|---|---|
| `umamiUrl` | Text | optional | https-Adresse oder leer | leer | `UMAMI_URL` |
| `umamiWebsiteId` | Text | optional | UUID | leer | `UMAMI_WEBSITE_ID` |
| `sentryDsn` | Text | optional | https-Adresse oder leer | leer | `SENTRY_DSN` |
| `sentryEnvironment` | Text | optional | Text | leer | `SENTRY_ENVIRONMENT` |
| `firebaseEnabled` | Bool | optional | `true`, `false` | `false` | `FIREBASE_ENABLED` |

## Ein neues Thema ergänzen

Neue Datei `config/<thema>.example.yaml` mit Kommentar über jedem Schlüssel anlegen, das Schema in `_schemas` in `tool/check_config.dart` eintragen und die Tabelle in [Konfiguration](../CONFIGURATION.md) sowie diese Seite ergänzen.
