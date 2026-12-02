# Configuration

German original: [CONFIGURATION.md](../CONFIGURATION.md).

All settings that are fixed when the app is built live in the [`config/`](../../config/) folder. Each topic has its own YAML file. A comment above every key says what it means, whether it is required or optional, which values or format are allowed, the default value, and an example.

## Basic rule

- The repository holds each file only as a complete example: `<topic>.example.yaml`. All keys are there, each with its default value (empty or off).
- To use a setting, copy the example file, remove `.example` from the name, and fill in the values. For example, copy `features.example.yaml` and save it as `features.yaml`.
- Real files (without `example`) never go into the repository. `.gitignore` excludes them. Exception: `trustpilot.yaml` belongs in the repository because it contains only public identifiers.
- If a real file is missing, the safe default applies: the feature is off.
- Another exception is the station list `stations.yaml`. It is filled in and kept in the repository so the app works without further files. Instructions: [Managing stations](managing-stations.md).

## YAML in three rules

1. Every line has the form `key: value`. Anything after `#` is a comment.
2. Indent with two spaces, never with tabs.
3. Text that contains `#` or `:` goes in quotation marks, for example `farbe: "#4B4B7D"`. `true` and `false` have no quotation marks.

## The files

| File | Purpose | Does the app read it? |
|---|---|---|
| `stations.yaml` | Station list | yes |
| `app.example.yaml` → `app.yaml` | Environment, web address, telemetry, Firebase, Google Tag, trust badges, `STATIONS_URL` (fixed https address for reloading the station list) | yes |
| `features.example.yaml` → `features.yaml` | Switches. `showListenerCount`: show the listener count in the player (`true`/`false`, default `false`) | yes |
| `operator.example.yaml` → `operator.yaml` | Operator details for the legal notice | not yet, schema only |
| `telemetry.example.yaml` → `telemetry.yaml` | Telemetry, kept separate from `app.yaml` | not yet, schema only; today the values are in `app.yaml` |
| `copyright.example.yaml` → `copyright.yaml` | Copyright line of all builds: `firstYear` (year of first publication, 1990 to 2100, default `2026`), `continuing` (`true` = up to the build year, for example `2026-2027`; `false` = always only the first year; default `true`). If `copyright.yaml` is missing, the example file applies. Details: [Copyright line](#copyright-line) | yes (web build, Windows, macOS) |
| `trustpilot.example.yaml` → `trustpilot.yaml` | Trustpilot: `profileUrl` (profile page, switches everything on), `businessUnitId` and `templateId` (widget only). If the file is missing or `profileUrl` is empty, nothing from Trustpilot is shown. Details: [Trustpilot](#trustpilot) | yes (as `TRUST_TRUSTPILOT_URL`, `TRUSTPILOT_*`) |
| `updater.example.yaml` → `updater.yaml` | Desktop updater for direct downloads: `enabled` (`true`/`false`, default `false`), `channel` (`auto`, `stable`, `rc`, `beta`, `alpha`, default `auto`). Store builds always set `UPDATER_ENABLED=false`. Details: [Desktop updater](desktop-updater.md) | yes (as `UPDATER_ENABLED`, `UPDATER_CHANNEL`) |

All values end up in the finished app and can be read there. Enter only public identifiers, never passwords or secret keys.

## Building locally

1. Copy and rename the example file, for example `config/features.example.yaml` → `config/features.yaml`.
2. Enter the values, for example `showListenerCount: true`.
3. Check: `dart run tool/check_config.dart`. Each file gets `OK` or a message with the line and the error.
4. Build with `tool/build.ps1` (Windows) or `tool/build.sh`, see [Build and run](build-and-run.md). The scripts check `app.yaml`, `features.yaml` and `updater.yaml` and generate the build values `config/app.json` from them.

Without the scripts: `dart run tool/check_config.dart --defines config/app.json`, then `flutter build <target> --dart-define-from-file=config/app.json`. `config/app.json` is a generated file. Do not edit it by hand.

## Building in GitHub Actions

CI has no real files. The values come from the repository settings (Settings → Secrets and variables → Actions). `.github/actions/write-config` takes the defaults from `app.example.yaml` and `features.example.yaml`, inserts the variables, and writes `config/app.json`:

- Values for `app.yaml`: variables and secrets as described in [Setup guide](setup-guide.md).
- Updater: `config/updater.example.yaml` applies unchanged (off, channel `auto`). Turn it on only through a `config/updater.yaml` with `enabled: true`, which the workflow creates before `write-config`. Store builds, as well as the Windows ZIP, MSIX, `tar.gz`, `.deb`, `.rpm` and the app AppImage, additionally append `--dart-define=UPDATER_ENABLED=false`. Only the setup EXE, the DMG and the setup AppImage take the value as set.
- Switches: variable `FEATURES_JSON` with the switches as JSON, for example `{"showListenerCount": true}`. Without the variable, `features.example.yaml` applies, so everything is off. Unknown keys or values other than `true`/`false` abort the build with a message.

## Checks in CI

Every change proposal runs `dart run tool/check_config.dart`. It checks:

- A comment stands above every key.
- Every example file contains all keys of its schema, no unknown ones, with the right type and exactly the default value.
- Formats: https addresses, version (SemVer), `GTM-…`, `G-…`, choice values, email, postal code, phone number.
- `app.example.yaml` contains every value the app code reads.
- The station list passes the app's strict check (short name `^[a-z0-9_-]{1,64}$`, color `#RRGGBB`, logos only from allowed hosts).
- Unknown files in the folder are an error, so a typo in a file name stands out.

## Copyright line

One source for all builds: `config/copyright.yaml`, or `config/copyright.example.yaml` as a fallback.

```yaml
firstYear: 2026
continuing: true
```

- `firstYear` is the year of first publication (an integer from 1990 to 2100).
- `continuing: true` appends the build year (`2026`, from 2027 on `2026-2027`). `continuing: false` always shows only the first year. The build year follows `SOURCE_DATE_EPOCH`, so reproducible builds stay reproducible.
- Web: `tool/web_postbuild.dart` replaces the text between the markers `<!--copyright-years-->` in `web/index.html`. Local and dev builds show the first year there as a readable fallback, never a placeholder.
- Windows (app, setup UI, setup engine): `cmake/copyright.cmake` reads the same file. macOS: `tool/copyright_xcconfig.dart` writes `Copyright.xcconfig` before every `flutter build macos`.
- `dart run tool/check_config.dart` checks type and limits. `python3 tool/check_copyright.py` (CI) checks that no place carries its own year and that the fallback in `web/index.html` matches the first year. `LICENSE` deliberately stays static at the first year and must match `firstYear`.
- The app itself shows no copyright line with a year. Only the web footer and the application information of the desktop builds do.

## Trustpilot

Everything is built in and stays invisible until a real `config/trustpilot.yaml` is in the repository (template: `config/trustpilot.example.yaml`). There is no second source: the former variable `TRUST_TRUSTPILOT_URL` in `app.yaml` and in the GitHub variables is gone.

```yaml
profileUrl: "https://www.trustpilot.com/review/linefm.de"
businessUnitId: "<24 Hexzeichen>"
templateId: "<24 Hexzeichen>"
```

(`Hexzeichen` means hex characters: each ID has 24 of them.)

| Level | Condition | What appears |
|---|---|---|
| Off | File is missing, is empty, or `profileUrl` is empty | Nothing: no link, no widget, no badge, no text in the consent dialog or the privacy policy, strict CSP |
| Link | `profileUrl` only | An entry "LINEFM bei Trustpilot bewerten" (rate LINEFM on Trustpilot) in the settings (opens the profile only on tap), a plain link in the footer of the loading page, a badge in both READMEs, a paragraph about the link in the privacy policy |
| Widget | `profileUrl`, `businessUnitId` and `templateId` | Additionally, in the web version only: its own consent (dialog at startup, switch in the settings, withdrawal reloads the page once), then the TrustBox in "Über die App" (About the app); CSP allows `widget.trustpilot.com` in `script-src` and `frame-src`; a section about the widget in the privacy policy |

- Check: `dart run tool/check_config.dart` (https address on `www.trustpilot.com` or `de.trustpilot.com`, path `/review/<domain>`; IDs with 24 hex characters). An empty real file counts as valid and means "off".
- Build values: `check_config --defines` and `.github/actions/write-config` read the file and set `TRUST_TRUSTPILOT_URL`, `TRUSTPILOT_BUSINESS_UNIT_ID`, `TRUSTPILOT_TEMPLATE_ID`; `tool/web_postbuild.dart` derives the link and the CSP from them.
- README badge: `python3 tool/trustpilot_readme.py --write` sets the badge from the file in `README.md` and `README.en.md` (between the markers `trustpilot:start` and `trustpilot:end`) and removes it again; `python3 tool/trustpilot_readme.py` without an option only checks, and CI calls it.
- Privacy policy: the provider keys `trustpilot` (link) and `trustpilot-widget` (widget) unlock the blocks through `requires`. The wording is a draft and needs a lawyer's review, see [Material for the lawyer](../LAWYER-BRIEFING.md).
- Account, profile and choosing the free widget: [Setup guide, step 11.2](setup-guide.md).

## Adding a new topic

Create a new file `config/<topic>.example.yaml` with a comment above every key, add the schema in `tool/check_config.dart` (`_schemas`), and add it to the table here.
