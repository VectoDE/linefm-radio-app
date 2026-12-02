# ADR 0008: Station list as a config file with reloading

German original: [0008-station-list-as-config-file.md](../../adr/0008-station-list-as-config-file.md).

Status: accepted
Source: requirement and decision of the owner of 21.11.2026, supersedes [ADR 0003](0003-station-list-fixed-in-code.md)

## Context

Stations should be easy to add, remove, rename and reorder without programming skills. Until now the list was fixed in the code (ADR 0003), and every change was an app update with a store review.

## Decision

- The station list lives in a single file, `config/stations.yaml`. It is the only real file in `config/` that is checked into the repository, and it ships with every app. The app therefore runs without any other files.
- At startup, after the first frame, the app fetches the current version from a fixed address of its own (`STATIONS_URL`, set at build time). If it is unreachable or invalid, the last valid list or the bundled one applies.
- Protection against a manipulated file: https only, fixed host, no redirects, at most 64 KB, only YAML/JSON content types, limited depth and node count (no alias bombs), strict schema that fails on unknown fields, slugs only `[a-z0-9_-]`, logo hosts fixed in the code (not in the file), stream addresses derived from the slug and not enterable. Empty lists are never accepted.
- Only slugs are stored. A removed station disappears from the display; favorites stay stored, an alarm wakes with the first station, and a link shows a notice.
- Native parts (Android widget, Android Auto, CarPlay) keep no copy of the list.
- All files in `config/` are YAML with a comment above every key (meaning, required/optional, values, default, example), so they can be read without a manual. The app reads YAML through the official package `yaml`, which was already in the project as a transitive dependency.
- Other configuration parts (`features`, `operator`, `telemetry`, `updater`) live in the same folder, each as `*.example.yaml`, and are checked by the same tool (`tool/check_config.dart`). See [Configuration](../configuration.md).

## Consequences

- Station changes take effect without a new app version once the file at `STATIONS_URL` is updated.
- New attack surface: a manipulated file at our own address. It can only enter stations from laut.fm and logos from the allowed hosts.
- New stations without a bundled logo show the LINEFM logo in Android Auto, the widget and CarPlay until an app version brings the logo.

## Rejected alternatives

- Bundled file only, no reloading: simpler, but every change stays an app update. Rejected by the owner.
- Station list from the server only: no stations on first start without a network. Rejected.
