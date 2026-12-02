# ADR 0006: Swappable telemetry, only with consent

German original: [0006-swappable-telemetry-with-consent.md](../../adr/0006-swappable-telemetry-with-consent.md).

Status: accepted
Source: decisions 24 and 26 of the owner (18.11.2026)

## Context

The operator wants to know how the app is used and where it crashes. Statistics and crash reports require consent under the GDPR and the TDDDG. Which provider fits was open, and the operator did not want to commit to one.

## Decision

The app supports several providers behind one interface: Umami (statistics), GlitchTip or Sentry (crash reports), optionally Firebase. Only what is configured at build time is active. Without configuration, the app sends nothing and shows no dialog. With configuration, no service starts before consent, and a withdrawal stops it immediately. The web version can additionally load Google Analytics 4 through the Tag Manager, with its own consent. Firebase is not part of the standard build.

## Consequences

- The operator can change the provider without rebuilding the app. Docker Compose files for Umami and GlitchTip are in `deploy/telemetry/`.
- Privacy policy, consent text, Content Security Policy and store disclosures must match the enabled providers ([telemetry.md](../telemetry.md), [STORE-PRIVACY-DISCLOSURES.md](../store-privacy-disclosures.md)). After every change, rebuild and roll out the headers again.
- The data is pseudonymous, not anonymous (IP address at the recipient). This is documented.
- The operator must have the classification of the services as data processing and the privacy policy checked legally.

## Rejected alternatives

One fixed provider: simpler, but ties the operator down. No telemetry: no knowledge of crashes. Both rejected.
