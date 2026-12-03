# ADR 0003: Station list fixed in code

German original: [0003-station-list-fixed-in-code.md](../../adr/0003-station-list-fixed-in-code.md).

Status: superseded by [ADR 0008](0008-station-list-as-config-file.md) (21.11.2026)
Source: decision 7 of the owner (18.11.2026)

## Context

The web app reads its stations from a JSON file (`streams.json`). There are six stations: four from LINEFM (+MAIN, +RAP, +GAMING, +LOFI) and the partner stations Radio3FM and FobFM. They rarely change.

## Decision

The station list, colors, logos and stream addresses are fixed in the code (`lib/domain/stations_catalog.dart`). The station logos are also bundled as an asset in the package. Changing the list is an app update.

## Consequences

- No configuration server and no list download at startup. This also removes the attack surface of a manipulated list ([threat model](../threat-model.md)).
- If a stream address changes at laut.fm or a station is added, it takes an update and a store review. That takes days. The uptime monitor and the live probe (`tool/dev/now_playing_probe.dart`) are meant to show a change early.
- Deep links accept only stations from this list.

## Rejected alternatives

Load the station list from a server: more flexible, but an extra service with its own operating load and attack surface. Not justified for six stations that rarely change. Rejected.
