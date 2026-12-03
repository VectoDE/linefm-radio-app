# ADR 0001: No backend, no accounts

German original: [0001-no-backend-no-accounts.md](../../adr/0001-no-backend-no-accounts.md).

Status: accepted
Source: decision of the owner, rounds 1 to 3 (18.11.2026)

## Context

The app lets people listen to LINEFM stations and mirrors the features of the web app app.linecast.de. The operator is LineFM Studios, and one person develops it without pay. laut.fm provides the track and station data publicly, without login.

## Decision

LINEFM Radio has no backend of its own, no database and no user accounts. Favorites, history and settings stay on the device. The web version consists of static files. The app calls laut.fm, the Apple cover search and the logo servers directly.

## Consequences

- There is nothing to back up or restore. Operation means serving static files ([runbook](../runbook.md)).
- Whole classes of attacks do not apply (accounts, sessions, database). See the [threat model](../threat-model.md).
- Privacy gets simpler: the app itself stores no user data on servers of the operator.
- Favorites do not move between devices. Export and import as a file cover this.
- We depend on the availability and terms of laut.fm and Apple. An outage there cannot be absorbed.
- Telemetry is the only exception and runs only with consent ([ADR 0006](0006-swappable-telemetry-with-consent.md)).

## Rejected alternatives

Own backend with accounts and sync: more effort, running costs, privacy and security duties, without listeners having asked for it. Rejected.
