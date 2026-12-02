# Operator path: from the first account to live operation

This page is the common thread for LineFM Studios as operator. It walks through everything between "nothing set up" and "runs day to day" in the right order and points to the detailed guide at each stop. The details live there, not here. Links to guides that exist only in German are marked (German).

German version: [operator-path.md](../de/operator-path.md)

```mermaid
flowchart LR
    A[1 Requirements and accounts] --> B[2 Configuration]
    B --> C[3 Build]
    C --> D[4 Stores and web]
    D --> E[5 Releases and updater]
    E --> F[6 Live operation]
    F --> G[7 Emergency]
    G -.-> F
```

## 1. Requirements and accounts

What you need before anything is built: a GitHub account with access to the repository, accounts for the stores you want to serve, a domain with DNS access, and the legal texts.

| Task | Guide |
|---|---|
| Order, costs and accounts at a glance | [Setup guide introduction](setup-guide.md), [order](setup-guide.md#order-at-a-glance) and [costs](setup-guide.md#overview-what-does-it-cost) |
| Accounts and preparation | [Setup, 1. Preparation](setup-guide.md#1-preparation) |
| Store contracts and confirmations | [Setup, 2. Contracts](setup-guide.md#2-contracts-and-confirmations) |
| Imprint, privacy policy, mandatory information | [Setup, 3. Legal texts](setup-guide.md#3-legal-texts-and-mandatory-details) |
| Domain, DNS, HTTPS | [Setup, 4. Domain](setup-guide.md#4-domain-dns-https-cdn-mail-dns) |

This is operator work that nobody can do for you (accounts, contracts, payment details). All secrets and variables in one table: [Secrets](secrets.md).

## 2. Configuration

Everything that adapts the app to your project lives in `config/`: station list, operator data, telemetry, updater, Trustpilot. Copy an example file, drop `.example` from the name, fill it in. If a file is missing, the feature is off.

| Task | Guide |
|---|---|
| All files and keys | [Configuration](configuration.md), [Trustpilot switch](configuration.md), [config/README.md](../../config/README.md) (German) |
| Add, change or remove stations | [Manage stations](managing-stations.md) |
| Statistics and crash reports | [Telemetry](telemetry.md), [Consent data flow](consent-data-flow.md) |

Check with `dart run tool/check_config.dart`. CI does the same on every change.

## 3. Build

GitHub builds every platform for you, with nothing to install. If you prefer to build locally, the same guide covers that.

| Task | Guide |
|---|---|
| Build in GitHub Actions, no installation | [Build and run, part A](build-and-run.md#part-a-let-github-build-it-no-installation) |
| Build locally | [Build and run, part B](build-and-run.md#part-b-build-locally-yourself) |
| macOS first launch | [Build and run: macOS](build-and-run.md) |
| What the workflows do | [CI and releases](../CI.md#english) |

## 4. Stores and web

| Target | Guide |
|---|---|
| Web hosting and automatic roll-out | [Setup, 5. Web hosting](setup-guide.md#5-web-hosting-and-automatic-rollout) and [Hosting overview](hosting-overview.md) |
| Google Play | [Setup, 6. Google Play](setup-guide.md#6-google-play-android) |
| Microsoft Store | [Setup, 7. Partner Center](setup-guide.md#7-microsoft-partner-center-windows-store) |
| Flathub and Snap Store | [Setup, 8. Linux](setup-guide.md#8-linux-flathub-and-snap-store) |
| Apple (later) | [Setup, 15. Apple](setup-guide.md#15-apple-later-apple-round) |
| Privacy disclosures per store | [Store privacy disclosures](../STORE-PRIVACY-DISCLOSURES.md) (German) |
| Store texts, images, screenshots | [Store texts](../STORE-LISTINGS.md) (German) |
| Which workflow delivers where | [Store and deploy pipelines](stores-pipelines.md) |
| Store policies | [Store policies](../STORE-POLICIES.md) |

## 5. Releases and updater

A release comes from the version in the changelog, not by hand. `release.yml` builds, signs and checks all packages and attaches them to the GitHub release. Pre-releases go to no store.

| Task | Guide |
|---|---|
| Approval before publishing | [Release checklist](release-checklist.md) |
| From change to release | [Release flow](release-flow.md) |
| Verify signatures and checksums | [Verify a release](release-verification.md) |
| Automatic updates of the desktop app | [Desktop updater](desktop-updater.md) |

The updater is only active in direct downloads with an installer, only with a verified Ed25519 signature, and can be switched off in the settings. Store builds do not contain it.

## 6. Live operation and monitoring

| Task | Guide |
|---|---|
| What runs where, deploy, rollback | [Runbook](runbook.md) |
| Uptime monitoring | [Runbook, monitoring](runbook.md#monitoring-uptime-monitor) |
| Recurring tasks (monthly, quarterly) | [Runbook, recurring](runbook.md#recurring-tasks) |
| Reading statistics and crash reports | [Telemetry](telemetry.md) |
| Search Console, GA4, GTM | [Setup, 10. Search Console](setup-guide.md#10-search-console-ga4-and-gtm) |
| Support and upkeep | [Setup, 20. Support](setup-guide.md#20-support-and-maintenance) |

## 7. Emergency

| Situation | Guide |
|---|---|
| Outage or incident | [Incidents](incident.md) |
| Report or handle a vulnerability | [SECURITY.md](../../SECURITY.md) |
| Roll back a faulty version | [Runbook, rollback](runbook.md#rollback) |
| Threats and countermeasures | [Threat model](threat-model.md) |

A published app version cannot be withdrawn from a store. You publish a new, higher version with the old state, or stop the staged rollout.
