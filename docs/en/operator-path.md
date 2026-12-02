# Operator path: from the first account to live operation

This page is the common thread for LineFM Studios as operator. It walks through everything between "nothing set up" and "runs day to day" in the right order and points to the detailed guide at each stop. The details live there, not here. Most of the detailed guides are German; links to them are marked (German).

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
| Order, costs and accounts at a glance | [Setup guide introduction](setup-guide.md), [order](../SETUP.md#reihenfolge-im-überblick) and [costs](../SETUP.md#übersicht-was-kostet-das) (German) |
| Accounts and preparation | [Setup, 1. Preparation](../SETUP.md#1-vorbereitung) (German) |
| Store contracts and confirmations | [Setup, 2. Contracts](../SETUP.md#2-verträge-und-bestätigungen) (German) |
| Imprint, privacy policy, mandatory information | [Setup, 3. Legal texts](../SETUP.md#3-rechtstexte-und-pflichtangaben) (German) |
| Domain, DNS, HTTPS | [Setup, 4. Domain](../SETUP.md#4-domain-dns-https-cdn-mail-dns) (German) |

This is operator work that nobody can do for you (accounts, contracts, payment details). All secrets and variables in one table: [Secrets](../secrets.md) (German).

## 2. Configuration

Everything that adapts the app to your project lives in `config/`: station list, operator data, telemetry, updater, Trustpilot. Copy an example file, drop `.example` from the name, fill it in. If a file is missing, the feature is off.

| Task | Guide |
|---|---|
| All files and keys | [Configuration](../CONFIGURATION.md) (German), [Trustpilot switch](configuration.md), [config/README.md](../../config/README.md) (German) |
| Add, change or remove stations | [Manage stations](../MANAGING-STATIONS.md) (German) |
| Statistics and crash reports | [Telemetry](../telemetry.md) (German), [Consent data flow](consent-data-flow.md) |

Check with `dart run tool/check_config.dart`. CI does the same on every change.

## 3. Build

GitHub builds every platform for you, with nothing to install. If you prefer to build locally, the same guide covers that.

| Task | Guide |
|---|---|
| Build in GitHub Actions, no installation | [Build and run, part A](../BUILD-AND-RUN.md#teil-a-bauen-lassen-auf-github-ohne-installation) (German) |
| Build locally | [Build and run, part B](../BUILD-AND-RUN.md#teil-b-lokal-selbst-bauen) (German) |
| macOS first launch | [Build and run: macOS](build-and-run.md) |
| What the workflows do | [CI and releases](../CI.md#english) |

## 4. Stores and web

| Target | Guide |
|---|---|
| Web hosting and automatic roll-out | [Setup, 5. Web hosting](../SETUP.md#5-web-hosting-und-automatisches-ausrollen) and [Hosting overview](../hosting-overview.md) (German) |
| Google Play | [Setup, 6. Google Play](../SETUP.md#6-google-play-android) (German) |
| Microsoft Store | [Setup, 7. Partner Center](../SETUP.md#7-microsoft-partner-center-windows-store) (German) |
| Flathub and Snap Store | [Setup, 8. Linux](../SETUP.md#8-linux-flathub-und-snap-store) (German) |
| Apple (later) | [Setup, 15. Apple](../SETUP.md#15-apple-später-apple-runde) (German) |
| Privacy disclosures per store | [Store privacy disclosures](../STORE-PRIVACY-DISCLOSURES.md) (German) |
| Store texts, images, screenshots | [Store texts](../STORE-LISTINGS.md) (German) |
| Which workflow delivers where | [Store and deploy pipelines](../stores-pipelines.md) (German) |
| Store policies | [Store policies](../STORE-POLICIES.md) |

## 5. Releases and updater

A release comes from the version in the changelog, not by hand. `release.yml` builds, signs and checks all packages and attaches them to the GitHub release. Pre-releases go to no store.

| Task | Guide |
|---|---|
| Approval before publishing | [Release checklist](../RELEASE-CHECKLIST.md) (German) |
| From change to release | [Release flow](release-flow.md) |
| Verify signatures and checksums | [Verify a release](../RELEASE-VERIFICATION.md) (German) |
| Automatic updates of the desktop app | [Desktop updater](desktop-updater.md) |

The updater is only active in direct downloads with an installer, only with a verified Ed25519 signature, and can be switched off in the settings. Store builds do not contain it.

## 6. Live operation and monitoring

| Task | Guide |
|---|---|
| What runs where, deploy, rollback | [Runbook](../operations/RUNBOOK.md) (German) |
| Uptime monitoring | [Runbook, monitoring](../operations/RUNBOOK.md#überwachung-uptime-monitor) (German) |
| Recurring tasks (monthly, quarterly) | [Runbook, recurring](../operations/RUNBOOK.md#regelmäßig) (German) |
| Reading statistics and crash reports | [Telemetry](../telemetry.md) (German) |
| Search Console, GA4, GTM | [Setup, 10. Search Console](../SETUP.md#10-search-console-ga4-und-gtm) (German) |
| Support and upkeep | [Setup, 20. Support](../SETUP.md#20-support-und-pflege) (German) |

## 7. Emergency

| Situation | Guide |
|---|---|
| Outage or incident | [Incidents](../operations/INCIDENT.md) (German) |
| Report or handle a vulnerability | [SECURITY.md](../../SECURITY.md) |
| Roll back a faulty version | [Runbook, rollback](../operations/RUNBOOK.md#rollback) (German) |
| Threats and countermeasures | [Threat model](../operations/THREAT-MODEL.md) (German) |

A published app version cannot be withdrawn from a store. You publish a new, higher version with the old state, or stop the staged rollout.
