# ADR 0002: laut.fm WebSocket off, track updates by polling

German original: [0002-laut-fm-websocket-off-polling.md](../../adr/0002-laut-fm-websocket-off-polling.md).

Status: accepted
Source: decision 50 of the owner (19.11.2026)

## Context

laut.fm offers a WebSocket (`wss://api.laut.fm/song_change.ws.json`) that reports track changes. Measured on 19.11.2026, it delivered about 130 MB per hour, 99.97 percent of it data from other stations. That is not acceptable for a phone on mobile data.

## Decision

The WebSocket is off on all platforms (`WS_ENABLED=false` is the default). The app queries the current track through the REST API. It sets a timer to the reported end of the track (`ends_at`), polls every 60 seconds in the foreground, and every 30 seconds for live shows without a known end. An HTTP cache holds the responses. The WebSocket code stays in place and can be switched on for tests.

## Consequences

- Data usage stays small.
- The track change arrives with a small delay, up to 30 seconds for live shows.
- We put regular requests on the laut.fm API. A rate limit is not documented. If laut.fm throttles requests, the intervals must be adjusted.
- The WebSocket code must be maintained or removed later. The decision on this is open.

## Rejected alternatives

WebSocket with a filter on our own station: laut.fm offers no filter. Rejected.
