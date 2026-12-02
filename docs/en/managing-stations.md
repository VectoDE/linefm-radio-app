# Managing stations

German original: [MANAGING-STATIONS.md](../MANAGING-STATIONS.md).

All stations of the app are in one file: [`config/stations.yaml`](../../config/stations.yaml). This page explains how to add, remove, rename and reorder stations. You do not need programming skills. Every field is also explained again as a comment at the top of the file.

## What a station looks like

```yaml
  - kuerzel: linefmrap
    name: "LineFM +RAP"
    farbe: "#FF0084"
    logo: https://cdn.linefm.de/images/icons/rap.png
    logoDatei: assets/images/stations/rap.png
```

| Field | Required | Meaning |
|---|---|---|
| `kuerzel` | yes | The short name from the laut.fm address. For `https://laut.fm/linefmrap` it is `linefmrap`. Lowercase letters, digits, `_` and `-` only. The app uses it to remember favorites and alarms, so do not change it later. |
| `name` | yes | The station's name in the app, at most 40 characters. |
| `farbe` | yes | The station's color: `#` and six characters from 0-9 and A-F, **in quotation marks**. Without them, everything from `#` on counts as a comment. |
| `logo` | yes | Address of the logo. Only `https://cdn.linefm.de/...` or `https://assets.laut.fm/...`. |
| `logoDatei` | no | A logo the app ships with (`assets/images/stations/<name>.png`). Needed only if the logo should also appear offline, in Android Auto, in the widget and in CarPlay. This requires a new app version. |
| `aktiv` | no | `false` hides the station temporarily. If the field is missing, the station is shown. |

You do not enter the stream address. The app always uses `https://stream.laut.fm/<kuerzel>`.

## Adding a station

1. Open `config/stations.yaml` on GitHub and click the pencil ("Edit this file").
2. Copy an existing station from the line with `- kuerzel:` up to just before the next one, and paste it where you want it under `sender:`.
3. Watch the indentation: `- kuerzel` with two spaces in front, the other fields with four. No tabs.
4. Enter the short name, name, color and logo address. Leave out `logoDatei` if there is no bundled logo.
5. At the bottom, click "Propose changes" or create a change proposal. The check ("Konfigurationsordner pruefen") shows you right away whether the file is correct, with the line number and a hint.

## Removing a station

Delete all lines of the station, from `- kuerzel:` up to just before the next station. Then this happens:

- The station disappears from the station list, the player, Android Auto, CarPlay, the tray and the widget.
- Favorites for it stay saved on the device but are not shown. If the station comes back, the star is back too.
- An alarm set to this station wakes you with the first station in the list.
- A link to the station shows a notice and plays nothing.

If you only want to hide a station for a short time, set `aktiv: false` instead.

## Renaming and reordering

- Renaming: change only `name`. The short name stays the same, otherwise favorites are lost.
- Reordering: move stations within the list. The app shows them in that order.

## When the change arrives

- Without a new app version: if a fixed address for the station list was set at build time (`STATIONS_URL`, see [Configuration](configuration.md)), upload the checked file there. Every app fetches it in the background at its next start. If the address is unreachable or the file is faulty, the previous list stays. Every release attaches `stations.json` (generated from `config/stations.yaml`, with a checksum and a cosign signature). A suitable address is `https://github.com/VectoDE/linefm-radio-app/releases/latest/download/stations.json`; the app follows exactly one redirect from github.com to the GitHub download host, and no other. Before accepting the file, the app fetches `SHA256SUMS.txt` from the same directory (for a release: from the same release) and compares the file's SHA-256 checksum with the line for its file name. If the list is missing, the line is missing, or the checksum does not match, the app discards the file and keeps the previous or bundled list. If you use your own address, put `SHA256SUMS.txt` (output of `sha256sum`) next to the file. The checksum protects against damaged or half-downloaded files. The cosign signature and the provenance of the release prove where the file came from, but the app does not check them itself.
- With a new app version: the file in the repository is bundled with every build.

## Common errors

| Message | Solution |
|---|---|
| "The app does not know the field "nmae". Did you mean "name"?" | Fix the typo in the field name. |
| "farbe" is reported missing although it is there | The color has no quotation marks. Write `farbe: "#4B4B7D"`. |
| "Not valid YAML" with a line number | Usually a tab instead of spaces, or a misaligned indentation in that line. |
| Logo address not allowed | Put the logo on `cdn.linefm.de`. Other hosts are possible only with a new app version. |

## Proof in CI

CI proves in the web and Windows builds that the file decides what the app shows. It copies `test/fixtures/stations/stations_variant.yaml` (without `fobfm`, with the test station `teststation`) over `config/stations.yaml` in the workspace of the run only (`tool/ci/apply_station_variant.sh`, never committed) and builds the app.

- Web (workflow `Accessibility`, job "Stations variant (Web)"): `tool/a11y/stations_variant.mjs` checks the bundled file in the build and the station list in the running app.
- Windows (workflow `Windows integration test`, job "Windows stations variant"): `integration_test/windows_stations_variant_test.dart` loads the real list from the build, checks count, order and cards, and runs stored favorites, alarms and links to `fobfm` without an error. The images are in the artifact `windows-stations-variant`.

Locally: `bash tool/ci/apply_station_variant.sh`, then build or test, and reset the file with `git checkout config/stations.yaml`.
