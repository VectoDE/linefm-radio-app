# Dokumentation: Deutsch

Englische Fassung: [docs/en](../en/README.md). Die Dateien in `docs/` sind die Quelle. Dieses Verzeichnis ordnet sie nach Zielgruppe und Thema und enthält die Seiten, die es noch nicht gab (Architektur, Abläufe, Glossar). Ältere Dokumente liegen noch direkt unter `docs/` und ziehen später hierher um.

## Einstieg nach Zielgruppe

| Ich bin ... | Ich will ... | Start |
|---|---|---|
| Hörerin oder Hörer | die App nutzen | [README, Für Hörer](../../README.md#für-hörer), [FAQ](faq.md), [Plattformen](platforms.md), [Barrierefreiheit](../../.github/ACCESSIBILITY.md) |
| Betreiber (LineFM Studios) | Konten einrichten, freigeben, ausliefern | [Betreiber-Strecke](operator-path.md), [Repository-Einstellungen](repo-settings.md), [Einrichtung](../SETUP.md), [Freigabe-Checkliste](../RELEASE-CHECKLIST.md), [Bauen und Starten](../BUILD-AND-RUN.md) |
| Entwickler oder Admin | bauen, testen, erweitern, hosten | [Konfigurationsreferenz](config-reference.md), [Entwicklung](../DEVELOPMENT.md), [Architektur](architecture.md), [Hosting](../hosting-overview.md) |
| Presse, Partnersender, Prüfer | Stand, Datenschutz, Prüfbarkeit | [Datenfluss der Einwilligung](consent-data-flow.md), [Release prüfen](../RELEASE-VERIFICATION.md), [Standards und Konformität](../../README.md#standards-und-konformität) |

## Gliederung

```mermaid
flowchart LR
    R[README] --> N[Nutzer]
    R --> B[Betreiber]
    R --> E[Entwicklung]
    R --> P[Prüfer]
    B --> BO[Betrieb]
    E --> SI[Sicherheit]
    P --> RE[Recht]
    E --> RF[Referenz]
    E --> ADR[Entscheidungen]
    N --> FAQ[Glossar]
```

| Modul | Inhalt | Dokumente |
|---|---|---|
| Nutzer | Funktionen, Barrierefreiheit | [README](../../README.md), [ACCESSIBILITY.md](../../.github/ACCESSIBILITY.md), [Barrierefreiheit](../ACCESSIBILITY.md) |
| Betreiber | Konten, Konfiguration, Bauen, Stores, Freigabe | [Einrichtung](../SETUP.md), [Konfiguration](../CONFIGURATION.md), [Sender verwalten](../MANAGING-STATIONS.md), [Bauen und Starten](../BUILD-AND-RUN.md), [Store-Pipelines](../stores-pipelines.md), [Secrets](../secrets.md) |
| Entwicklung | Aufbau, Tests, Plattformen | [Entwicklung](../DEVELOPMENT.md), [Architektur](architecture.md), [Performance](../PERFORMANCE.md), [Gerätetests](../DEVICE-TESTS.md) |
| Betrieb | Hosting, Überwachung, Notfall | [Hosting](../hosting-overview.md), [CI und Releases](../CI.md), [Telemetrie](../telemetry.md) |
| Sicherheit | Prüfung von Releases | [Release prüfen](../RELEASE-VERIFICATION.md), [Desktop-Updater](desktop-updater.md), [SECURITY.md](../../SECURITY.md) |
| Recht | Datenschutz, Lizenzen, Store-Angaben | [Verarbeitungsverzeichnis](../RECORDS-OF-PROCESSING.md), [Store-Datenschutzangaben](../STORE-PRIVACY-DISCLOSURES.md), [Lizenzen Dritter](../THIRD-PARTY-LICENSES.md), [Unterlagen für den Anwalt](../LAWYER-BRIEFING.md) |
| Referenz | Store-Richtlinien, Wettbewerb | [Store-Richtlinien](../STORE-POLICIES.de.md), [Store-Texte](../STORE-LISTINGS.md), [Wettbewerb](../COMPETITORS.md) |
| Entscheidungen | ADRs | [Übersicht](../adr/README.md) |
| Hilfe | Fragen und Plattformen | [FAQ](faq.md), [Plattformen](platforms.md), [Konfigurationsreferenz](config-reference.md) |
| Neu in diesem Verzeichnis | Abläufe und Begriffe | [Architektur](architecture.md), [Datenfluss der Einwilligung](consent-data-flow.md), [Release-Fluss](release-flow.md), [Vorschaubilder der Webseiten](web-images.md), [Glossar](glossary.md), [Screenshot-Modus](screenshot-mode.md), [Wiedergabe-Oberflächen](playback-surfaces.md), [Screenshots](screenshots.md), [Webqualität](web-quality.md), [Stabile Wiedergabe und Wecker](audio-stability.md), [Android TV](android-tv.md) |

Betriebsdokumente (Runbook, Vorfall, Bedrohungsmodell) liegen unter `docs/operations/` und werden in einem eigenen Schritt eingeordnet. Was noch fehlt, steht in der [Bestandsaufnahme](inventory.md).
