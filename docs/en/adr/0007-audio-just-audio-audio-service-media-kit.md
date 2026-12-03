# ADR 0007: Audio with just_audio and audio_service, media_kit on the desktop

German original: [0007-audio-just-audio-audio-service-media-kit.md](../../adr/0007-audio-just-audio-audio-service-media-kit.md).

Status: accepted
Source: spec and plan of 18.11.2026 (research result)

## Context

The app must play a live stream, keep playing in the background, be controllable from the lock screen, media keys, Android Auto and CarPlay, and run on Android, iOS, macOS, Windows, Linux and the web.

## Decision

Playback runs through `just_audio`, and `audio_service` handles the background service and system controls. On Windows and Linux, `just_audio_media_kit` (libmpv) provides the player. Media controls there come from `smtc_windows` (Windows) and `audio_service_mpris` (Linux). On Android, a foreground service of type `mediaPlayback` runs. The track comes from the API and not from the ICY metadata, because that is available only on Android, iOS and macOS.

## Consequences

- One codebase for all platforms, with native system features.
- On the desktop, playback depends on libmpv, a native library. It must be shipped and appears in the licences.
- The Windows media controls need Rust (`flutter_rust_bridge`, fixed version, see [development.md](../development.md)).
- Google requires a declaration in the Play Console for the foreground service ([STORE-LISTINGS.md](../store-listings.md)).
- The paths for Linux and macOS are not yet verified on real hardware.

## Rejected alternatives

A native player of our own per platform: a lot of effort and upkeep. `media_kit` alone everywhere: offers no background and system integration like `audio_service`. Both rejected.
