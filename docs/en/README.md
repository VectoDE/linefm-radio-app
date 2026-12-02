# Documentation: English

German version: [docs/de](../de/README.md). The files in `docs/` are the source. This directory sorts them by audience and topic and holds the pages that did not exist before (architecture, flows, glossary). Most older documents are still German and sit directly under `docs/`; they will be renamed and moved here later. Links to them are marked (German).

## Start by audience

| I am ... | I want to ... | Start |
|---|---|---|
| A listener | use the app | [README, For listeners](../../README.en.md#for-listeners), [Accessibility](../../.github/ACCESSIBILITY.md) |
| The operator (LineFM Studios) | set up accounts, approve, ship | [Operator path](operator-path.md), [Repository settings](repo-settings.md), [Setup](../SETUP.md) (German), [Release checklist](../RELEASE-CHECKLIST.md) (German), [Build and run](../BUILD-AND-RUN.md) (German) |
| A developer or admin | build, test, extend, host | [Development](../DEVELOPMENT.md) (German), [Architecture](architecture.md), [Hosting](../hosting-overview.md) (German) |
| Press, partner station, auditor | state, privacy, verifiability | [Consent data flow](consent-data-flow.md), [Verify a release](../RELEASE-VERIFICATION.md) (German), [Standards and compliance](../../README.en.md#standards-and-compliance) |

## Structure

```mermaid
flowchart LR
    R[README] --> N[Users]
    R --> B[Operators]
    R --> E[Development]
    R --> P[Auditors]
    B --> BO[Operations]
    E --> SI[Security]
    P --> RE[Legal]
    E --> RF[Reference]
    E --> ADR[Decisions]
    N --> FAQ[Glossary]
```

| Module | Content | Documents |
|---|---|---|
| Users | Features, accessibility | [README](../../README.en.md), [ACCESSIBILITY.md](../../.github/ACCESSIBILITY.md), [Accessibility statement](../ACCESSIBILITY.md) (German) |
| Operators | Accounts, configuration, build, stores, approval | [Setup](../SETUP.md), [Configuration](../CONFIGURATION.md), [Manage stations](../MANAGING-STATIONS.md), [Build and run](../BUILD-AND-RUN.md), [Store pipelines](../stores-pipelines.md), [Secrets](../secrets.md) (all German) |
| Development | Structure, tests, platforms | [Development](../DEVELOPMENT.md), [Architecture](architecture.md), [Performance](../PERFORMANCE.md), [Device tests](../DEVICE-TESTS.md) |
| Operations | Hosting, monitoring, emergencies | [Hosting](../hosting-overview.md), [CI and releases](../CI.md#english), [Telemetry](../telemetry.md) (German) |
| Security | Verifying releases | [Verify a release](../RELEASE-VERIFICATION.md) (German), [Desktop updater](desktop-updater.md), [SECURITY.md](../../SECURITY.md) |
| Legal | Privacy, licenses, store disclosures | [Record of processing](../RECORDS-OF-PROCESSING.md), [Store privacy disclosures](../STORE-PRIVACY-DISCLOSURES.md), [Third-party licenses](../THIRD-PARTY-LICENSES.md), [Material for the lawyer](../LAWYER-BRIEFING.md) (all German) |
| Reference | Store policies, competition | [Store policies](../STORE-POLICIES.md) (English), [Store texts](../STORE-LISTINGS.md), [Competition](../COMPETITORS.md) (German) |
| Decisions | ADRs | [Index](../adr/README.md) (German) |
| New in this directory | Flows and terms | [Architecture](architecture.md), [Consent data flow](consent-data-flow.md), [Operator path](operator-path.md), [Setup guide introduction](setup-guide.md), [Build and run: macOS](build-and-run.md), [Configuration: Trustpilot](configuration.md), [Release flow](release-flow.md), [Web share images](web-images.md), [Glossary](glossary.md), [Screenshot mode](screenshot-mode.md), [Stable playback and alarm](audio-stability.md), [Android TV](android-tv.md) |

Operations documents (runbook, incident, threat model) live in `docs/operations/` and are filed in a separate step. What is still missing is listed in the [inventory](inventory.md).
