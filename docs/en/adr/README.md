# Architecture decisions (ADR)

German original: [README.md](../../adr/README.md).

Each file records one decision that shapes the app or its operation: context, decision, consequences, rejected alternatives. The decisions come from the owner and from the planning of 18 and 19.11.2026. A file is not rewritten when the situation changes. Instead, a new file is added, and the old one gets the status "superseded by ADR NNNN".

For a new decision: take the next number, name the file `NNNN-short-title.md`, use the same sections, and add it here.

| No. | Decision |
|---|---|
| 0001 | [No backend, no accounts](0001-no-backend-no-accounts.md) |
| 0002 | [laut.fm WebSocket off, track updates by polling](0002-laut-fm-websocket-off-polling.md) |
| 0003 | [Station list fixed in code](0003-station-list-fixed-in-code.md) (superseded by 0008) |
| 0004 | [Two languages, German and English](0004-two-languages-de-en.md) |
| 0005 | [Proprietary licence with public code](0005-proprietary-licence-with-public-code.md) |
| 0006 | [Swappable telemetry, only with consent](0006-swappable-telemetry-with-consent.md) |
| 0007 | [Audio with just_audio and audio_service, media_kit on the desktop](0007-audio-just-audio-audio-service-media-kit.md) |
| 0008 | [Station list as a config file with reloading](0008-station-list-as-config-file.md) (supersedes 0003) |
| 0009 | [Updater not in store builds](0009-updater-not-in-store-builds.md) |
