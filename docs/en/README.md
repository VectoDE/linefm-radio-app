# Documentation: English

German version: [docs/de](../de/README.md). The files in `docs/` are the source. This directory sorts them by audience and topic and holds the pages that did not exist before (architecture, flows, glossary). The operator, build and development guides have English versions here.

## Start by audience

| I am ... | I want to ... | Start |
|---|---|---|
| A listener | use the app | [README, For listeners](../../README.en.md#for-listeners), [FAQ](faq.md), [Platforms](platforms.md), [Accessibility](../../.github/ACCESSIBILITY.md) |
| The operator (LineFM Studios) | set up accounts, approve, ship | [Operator path](operator-path.md), [Repository settings](repo-settings.md), [Setup](setup-guide.md), [Release checklist](release-checklist.md), [Build and run](build-and-run.md), [Configuration reference](config-reference.md), [config folder](config-folder.md) |
| A developer or admin | build, test, extend, host | [Development](development.md), [Architecture](architecture.md), [Hosting](hosting-overview.md) |
| Press, partner station, auditor | state, privacy, verifiability | [Consent data flow](consent-data-flow.md), [Verify a release](release-verification.md), [Standards and compliance](../../README.en.md#standards-and-compliance) |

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
| Users | Features, accessibility | [README](../../README.en.md), [ACCESSIBILITY.md](../../.github/ACCESSIBILITY.md), [Accessibility statement](accessibility.md) |
| Operators | Accounts, configuration, build, stores, approval | [Setup](setup-guide.md), [Configuration](configuration.md), [Manage stations](managing-stations.md), [Build and run](build-and-run.md), [Store pipelines](stores-pipelines.md), [Secrets](secrets.md), [Configuration reference](config-reference.md), [config folder](config-folder.md) |
| Development | Structure, tests, platforms | [Development](development.md), [Architecture](architecture.md), [Performance](performance.md), [Device tests](device-tests.md) |
| Operations | Hosting, monitoring, emergencies | [Hosting](hosting-overview.md) ([Cloudflare](hosting-cloudflare.md), [nginx](hosting-nginx.md), [Traefik](hosting-traefik.md), [Plesk](hosting-plesk.md)), [Runbook](runbook.md), [Incident handling](incident.md), [CI and releases](ci.md), [Telemetry](telemetry.md) |
| Security | Verifying releases | [Verify a release](release-verification.md), [Desktop updater](desktop-updater.md), [Threat model](threat-model.md), [SECURITY.md](../../SECURITY.md) |
| Legal | Privacy, licenses, store disclosures | [Record of processing](records-of-processing.md), [Store privacy disclosures](store-privacy-disclosures.md), [Third-party licenses](third-party-licenses.md), [Material for the lawyer](lawyer-briefing.md) |
| Reference | Store policies, competition | [Store policies](../STORE-POLICIES.md) (English), [Store texts](store-listings.md), [Competition](competitors.md), [Flathub domain verification](flathub-domain-verification.md) |
| Decisions | ADRs | [Index](adr/README.md) |
| Help | Questions and platforms | [FAQ](faq.md), [Platforms](platforms.md) |
| New in this directory | Flows and terms | [Architecture](architecture.md), [Consent data flow](consent-data-flow.md), [Operator path](operator-path.md), [Setup guide introduction](setup-guide.md), [Build and run: macOS](build-and-run.md), [Configuration: Trustpilot](configuration.md), [Release flow](release-flow.md), [Web share images](web-images.md), [Glossary](glossary.md), [Screenshot mode](screenshot-mode.md), [Playback surfaces](playback-surfaces.md), [Screenshots](screenshots.md), [Web quality](web-quality.md), [Stable playback and alarm](audio-stability.md), [Android TV](android-tv.md) |

The German originals of the runbook, incident handling and threat model live in `docs/operations/`. What is still missing is listed in the [inventory](inventory.md).
