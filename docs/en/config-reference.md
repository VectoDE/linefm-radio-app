# Configuration reference

Every file in `config/` with every key in one place. The sources are the example files `config/*.example.yaml`, `config/stations.yaml` and the schemas in `tool/check_config.dart`. How to create the files and build with them is in the guides: [Configuration](configuration.md) and the full German [Konfiguration](configuration.md). Deutsch: [Konfigurationsreferenz](../de/config-reference.md).

## Ground rules

- The repository only holds `<topic>.example.yaml`. To use one, copy it and drop `.example` from the name. If the real file is missing, the example file applies, which means the defaults.
- Real files stay local. Exceptions: `stations.yaml` is committed with content, and `trustpilot.yaml` belongs in the repository.
- Every value ends up readable in the finished app. Enter public identifiers only.
- `dart run tool/check_config.dart` checks every file: a comment above every key, no unknown keys, type, format, and in example files exactly the default value. Unknown files in the folder are an error.
- `dart run tool/check_config.dart --defines config/app.json` (locally, also through `tool/build.ps1` or `tool/build.sh`) or `.github/actions/write-config` (CI) turn them into build values. The build then uses `--dart-define-from-file=config/app.json`.

"Required" column: as stated in the comment of the example file. The checker itself validates type and format; an empty string is accepted wherever the format allows `^$|…`.

## Overview

| File | Read by the app? |
|---|---|
| [`app.yaml`](#appyaml) | yes, as build values |
| [`features.yaml`](#featuresyaml) | yes, as a build value |
| [`updater.yaml`](#updateryaml) | yes, as `UPDATER_ENABLED`, `UPDATER_CHANNEL` |
| [`trustpilot.yaml`](#trustpilotyaml) | yes, as `TRUST_TRUSTPILOT_URL`, `TRUSTPILOT_*` |
| [`copyright.yaml`](#copyrightyaml) | web build, Windows, macOS at build time |
| [`stations.yaml`](#stationsyaml) | yes, bundled and optionally through `STATIONS_URL` |
| [`operator.yaml`](#operatoryaml) | not yet, schema only |
| [`telemetry.yaml`](#telemetryyaml) | not yet, schema only |

## app.yaml

Template `config/app.example.yaml`. The app reads the values in `lib/core/config/app_config.dart` through `String.fromEnvironment` or `bool.fromEnvironment` under the same name. In CI the values come from the repository's variables and secrets ([Setup guide](setup-guide.md)).

| Key | Type | Required | Format / values | Default | Effect |
|---|---|---|---|---|---|
| `APP_ENV` | choice | yes | `dev`, `prod` | `dev` | app environment; fallback for `SENTRY_ENVIRONMENT` |
| `WEB_BASE_URL` | string | yes | https URL without a trailing `/` | `https://app.linefm.de` | web app address for deep links, sitemap, canonical |
| `UMAMI_URL` | string | optional | https URL or empty | empty (off) | Umami server for anonymous statistics, only after consent |
| `UMAMI_WEBSITE_ID` | string | optional, only with `UMAMI_URL` | UUID | empty | website ID in Umami |
| `SENTRY_DSN` | string | optional | https URL or empty | empty (off) | crash reports (GlitchTip/Sentry), only after consent |
| `SENTRY_ENVIRONMENT` | string | optional | text | empty (then `APP_ENV`) | environment name in crash reports |
| `FIREBASE_ENABLED` | bool | optional | `true`, `false` | `false` | enable Firebase (push, Crashlytics) |
| `FIREBASE_API_KEY` | string | optional, only with `FIREBASE_ENABLED: true` | text | empty | identifier from the Firebase console |
| `FIREBASE_PROJECT_ID` | string | as above | text | empty | identifier from the Firebase console |
| `FIREBASE_MESSAGING_SENDER_ID` | string | as above | text | empty | identifier from the Firebase console |
| `FIREBASE_APP_ID_ANDROID` | string | as above | text | empty | Android app ID |
| `FIREBASE_APP_ID_IOS` | string | as above | text | empty | iOS app ID |
| `FIREBASE_APP_ID_MACOS` | string | as above | text | empty | macOS app ID |
| `FIREBASE_APP_ID_WEB` | string | as above | text | empty | web app ID |
| `WS_ENABLED` | bool | optional | `true`, `false` | `false` | laut.fm WebSocket instead of interval polling ([ADR 0002](../adr/0002-laut-fm-websocket-off-polling.md)) |
| `GSC_VERIFICATION` | string | optional | text | empty (no meta tag) | Google Search Console verification code in the web app |
| `GTM_ID` | string | optional | `GTM-` plus capitals/digits, or empty | empty (off) | Google Tag Manager, only after consent |
| `GA4_MEASUREMENT_ID` | string | optional | `G-` plus capitals/digits, or empty | empty (off) | Google Analytics 4, only after consent |
| `TRUST_GRIDINSOFT_URL` | string | optional | https URL or empty | empty (no seal) | profile link for the Gridinsoft seal, only with a real listing |
| `STATIONS_URL` | string | optional | https URL without port, credentials and `#` | empty (bundled list only) | address the app reloads the station list from at start, see [stations.yaml](#stationsyaml) |

The `FIREBASE_*` identifiers other than `FIREBASE_ENABLED` are not read through `fromEnvironment` in `lib/`; they are in the schema and get checked.

## features.yaml

Template `config/features.example.yaml`. Without the file every feature is off. In CI the value comes from the `FEATURES_JSON` variable, for example `{"showListenerCount": true}`; unknown keys or values other than `true`/`false` fail the build.

| Key | Type | Required | Values | Default | Effect |
|---|---|---|---|---|---|
| `showListenerCount` | bool | optional | `true`, `false` | `false` | show the listener count in the player; only then does the app query it from laut.fm. Build value `showListenerCount` |

## updater.yaml

Template `config/updater.example.yaml`. Applies only to the direct desktop downloads; store builds always set `--dart-define=UPDATER_ENABLED=false`. Details: [Desktop updater](desktop-updater.md).

| Key | Type | Required | Values | Default | Build value | Effect |
|---|---|---|---|---|---|---|
| `enabled` | bool | optional | `true`, `false` | `false` | `UPDATER_ENABLED` | `false`: no request to GitHub, only a link to the release page |
| `channel` | choice | optional | `auto`, `stable`, `rc`, `beta`, `alpha` | `auto` | `UPDATER_CHANNEL` | default channel while nothing is chosen in the settings; `auto` follows the level of the installed version |

## trustpilot.yaml

Template `config/trustpilot.example.yaml`. If the file is missing or empty, or `profileUrl` is empty, nothing from Trustpilot appears anywhere. An empty real file is valid. The off, link and widget levels are described in [Configuration](configuration.md).

| Key | Type | Required | Format | Default | Build value | Effect |
|---|---|---|---|---|---|---|
| `profileUrl` | string | optional | `https://www.trustpilot.com/review/<domain>` or `https://de.trustpilot.com/review/<domain>` | empty (off) | `TRUST_TRUSTPILOT_URL` | switches everything on: settings entry, footer link, README badge |
| `businessUnitId` | string | optional | 24 lower-case hex characters | empty (link only) | `TRUSTPILOT_BUSINESS_UNIT_ID` | needed for the TrustBox widget |
| `templateId` | string | optional | 24 lower-case hex characters | empty (link only) | `TRUSTPILOT_TEMPLATE_ID` | template of the TrustBox widget; loads only after consent |

Besides `check_config --defines` and `write-config`, `tool/web_postbuild.dart` (link and CSP) and `tool/trustpilot_readme.py` (README badge) read the file.

## copyright.yaml

Template `config/copyright.example.yaml`; without `copyright.yaml` the template applies. Read at build time by `tool/web_postbuild.dart` (web footer), `cmake/copyright.cmake` (Windows) and `tool/copyright_xcconfig.dart` (macOS). Details (German): [Konfiguration, Copyright-Zeile](configuration.md#copyright-line).

| Key | Type | Required | Values | Default | Effect |
|---|---|---|---|---|---|
| `firstYear` | integer | yes | 1990 to 2100 | `2026` | year of first publication, start of the copyright line |
| `continuing` | bool | optional | `true`, `false` | `true` | `true`: the line runs to the build year (`2026-2027`); `false`: always `firstYear` only |

## stations.yaml

The station list. It is committed with content and bundled with the app. The app and `tool/check_config.dart` share one validation (`lib/domain/stations_config.dart`). With `STATIONS_URL` set, the app loads a version from that address at start; if it is unreachable or invalid, the bundled list applies. The field names are German, as in the file. Guide (German): [Sender verwalten](managing-stations.md).

Top level:

| Key | Type | Required | Values | Effect |
|---|---|---|---|---|
| `schemaVersion` | integer | yes | `1` | format version |
| `sender` | list | yes | at least one visible station, at most 50 (active and hidden together) | order in the file = order in the app |

Per station:

| Key | Type | Required | Format | Default | Effect |
|---|---|---|---|---|---|
| `kuerzel` | string | yes | `^[a-z0-9_-]{1,64}$` | – | slug from `laut.fm/<kuerzel>`; favourites and alarms hang on it, do not change it later. The app derives stream and API addresses from it |
| `name` | string | yes | at most 40 characters, no control characters | – | display name |
| `farbe` | string | yes | `"#RRGGBB"` in quotes | – | station colour |
| `logo` | string | yes | https URL on `cdn.linefm.de` or `assets.laut.fm`, at most 512 characters | – | logo address; the allowed hosts are fixed in the code |
| `logoDatei` | string | optional | `assets/images/stations/<name>.png` | none | bundled logo (offline, Android Auto, widget, CarPlay); new logos need a new app version |
| `aktiv` | bool | optional | `true`, `false` | `true` | show the station or hide it for a while |

The file may be at most 64 KiB. JSON is accepted as a subset of YAML; every release attaches `stations.json`.

## operator.yaml

Template `config/operator.example.yaml`. Schema only: the app does not read the file yet. Have the mandatory legal-notice details reviewed by a lawyer.

| Key | Type | Required | Format | Default |
|---|---|---|---|---|
| `name` | string | yes | text | empty |
| `rechtsform` | string | optional | text | empty |
| `vertretenDurch` | string | for companies | text | empty |
| `strasse` | string | yes | text | empty |
| `plz` | string | yes | 3 to 10 characters of digits, letters, spaces, `-` | empty |
| `ort` | string | yes | text | empty |
| `land` | string | yes | text | empty |
| `email` | string | yes | `name@domain.tld` | empty |
| `telefon` | string | optional | 5 to 30 characters of digits, spaces, `+ ( ) / -` | empty |
| `ustId` | string | optional | text | empty |
| `verantwortlichInhalt` | string | optional | text | empty |

## telemetry.yaml

Template `config/telemetry.example.yaml`. Schema only: the app does not read the file yet; today these values live in `app.yaml` (`UMAMI_*`, `SENTRY_*`, `FIREBASE_ENABLED`). Operations (German): [Telemetrie](telemetry.md).

| Key | Type | Required | Format | Default | Today's equivalent |
|---|---|---|---|---|---|
| `umamiUrl` | string | optional | https URL or empty | empty | `UMAMI_URL` |
| `umamiWebsiteId` | string | optional | UUID | empty | `UMAMI_WEBSITE_ID` |
| `sentryDsn` | string | optional | https URL or empty | empty | `SENTRY_DSN` |
| `sentryEnvironment` | string | optional | text | empty | `SENTRY_ENVIRONMENT` |
| `firebaseEnabled` | bool | optional | `true`, `false` | `false` | `FIREBASE_ENABLED` |

## Adding a new topic

Create `config/<topic>.example.yaml` with a comment above every key, add the schema to `_schemas` in `tool/check_config.dart`, and extend the table in [Konfiguration](configuration.md) and this page.
