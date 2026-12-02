# Betreiber-Strecke: vom Konto bis zum Live-Betrieb

Diese Seite ist der rote Faden für LineFM Studios als Betreiber. Sie führt in der richtigen Reihenfolge durch alles, was zwischen "nichts eingerichtet" und "läuft im Alltag" liegt, und verweist je Station auf die ausführliche Anleitung. Die Details stehen dort, nicht hier.

English version: [operator-path.md](../en/operator-path.md)

```mermaid
flowchart LR
    A[1 Voraussetzungen und Konten] --> B[2 Konfiguration]
    B --> C[3 Bauen]
    C --> D[4 Stores und Web]
    D --> E[5 Releases und Updater]
    E --> F[6 Live-Betrieb]
    F --> G[7 Notfall]
    G -.-> F
```

## 1. Voraussetzungen und Konten

Was du brauchst, bevor irgendetwas gebaut wird: ein GitHub-Zugang zum Repository, Zugänge zu den Stores, die du bedienen willst, eine Domain mit DNS-Zugriff und die Rechtstexte.

| Aufgabe | Anleitung |
|---|---|
| Reihenfolge, Kosten und Konten im Überblick | [Einrichtung, Reihenfolge im Überblick](../SETUP.md#reihenfolge-im-überblick) und [Was kostet das](../SETUP.md#übersicht-was-kostet-das) |
| Konten und Vorbereitung | [Einrichtung, 1. Vorbereitung](../SETUP.md#1-vorbereitung) |
| Verträge und Bestätigungen der Stores | [Einrichtung, 2. Verträge](../SETUP.md#2-verträge-und-bestätigungen) |
| Impressum, Datenschutzerklärung, Pflichtangaben | [Einrichtung, 3. Rechtstexte](../SETUP.md#3-rechtstexte-und-pflichtangaben) |
| Domain, DNS, HTTPS | [Einrichtung, 4. Domain](../SETUP.md#4-domain-dns-https-cdn-mail-dns) |

Das ist Betreiber-Arbeit, die niemand für dich übernehmen kann (Konten, Verträge, Zahlungsdaten). Alle Secrets und Variablen in einer Tabelle: [Secrets](../secrets.md).

## 2. Konfiguration

Alles, was die App an dein Projekt anpasst, liegt in `config/`: Senderliste, Betreiberdaten, Telemetrie, Updater, Trustpilot. Eine Beispieldatei kopieren, `.example` aus dem Namen nehmen, ausfüllen. Fehlt eine Datei, ist die Funktion aus.

| Aufgabe | Anleitung |
|---|---|
| Alle Dateien und Schlüssel | [Konfiguration](../CONFIGURATION.md) und [config/README.md](../../config/README.md) |
| Sender hinzufügen, ändern, entfernen | [Sender verwalten](../MANAGING-STATIONS.md) |
| Statistik und Absturzberichte | [Telemetrie](../telemetry.md) und [Datenfluss der Einwilligung](consent-data-flow.md) |
| Trustpilot-Badge | [Konfiguration, Trustpilot](../CONFIGURATION.md#trustpilot) |

Prüfen: `dart run tool/check_config.dart`. Die CI macht dasselbe bei jeder Änderung.

## 3. Bauen

GitHub baut alle Plattformen für dich, ohne dass du etwas installieren musst. Wer lokal bauen will, findet in derselben Anleitung auch diesen Weg.

| Aufgabe | Anleitung |
|---|---|
| Bauen in GitHub Actions, ohne Installation | [Bauen und Starten, Teil A](../BUILD-AND-RUN.md#teil-a-bauen-lassen-auf-github-ohne-installation) |
| Lokal selbst bauen | [Bauen und Starten, Teil B](../BUILD-AND-RUN.md#teil-b-lokal-selbst-bauen) |
| Wenn etwas schiefgeht | [Bauen und Starten, Wenn etwas schiefgeht](../BUILD-AND-RUN.md#wenn-etwas-schiefgeht) |
| Welche Workflows es gibt | [CI und Releases](../CI.md) |

## 4. Stores und Web

| Ziel | Anleitung |
|---|---|
| Web-Hosting und automatisches Ausrollen | [Einrichtung, 5. Web-Hosting](../SETUP.md#5-web-hosting-und-automatisches-ausrollen) und [Hosting-Übersicht](../hosting-overview.md) |
| Google Play | [Einrichtung, 6. Google Play](../SETUP.md#6-google-play-android) |
| Microsoft Store | [Einrichtung, 7. Partner Center](../SETUP.md#7-microsoft-partner-center-windows-store) |
| Flathub und Snap Store | [Einrichtung, 8. Linux](../SETUP.md#8-linux-flathub-und-snap-store) |
| Apple (später) | [Einrichtung, 15. Apple](../SETUP.md#15-apple-später-apple-runde) |
| Datenschutzangaben je Store | [Einrichtung, 13. Datenschutzangaben](../SETUP.md#13-datenschutzangaben-je-store) und [Store-Datenschutzangaben](../STORE-PRIVACY-DISCLOSURES.md) |
| Store-Texte, Bilder, Screenshots | [Store-Texte](../STORE-LISTINGS.md) |
| Welcher Workflow wohin liefert | [Store- und Deploy-Pipelines](../stores-pipelines.md) |

## 5. Releases und Updater

Ein Release entsteht aus der Versionsnummer im Changelog, nicht von Hand. `release.yml` baut, signiert und prüft alle Pakete und legt sie am GitHub-Release ab. Vorabversionen gehen in keinen Store.

| Aufgabe | Anleitung |
|---|---|
| Freigabe vor dem Veröffentlichen | [Freigabe-Checkliste](../RELEASE-CHECKLIST.md) |
| Ablauf von der Änderung bis zum Release | [Release-Ablauf](release-flow.md) |
| Signaturen und Prüfsummen prüfen | [Release prüfen](../RELEASE-VERIFICATION.md) und [Einrichtung, 12. Signierte Releases](../SETUP.md#12-signierte-releases-und-sicherheits-scanner) |
| Automatische Updates der Desktop-Version | [Desktop-Updater](desktop-updater.md) |

Der Updater ist nur in Direkt-Downloads mit Installer aktiv, nur mit geprüfter Ed25519-Signatur, und lässt sich in den Einstellungen abschalten. Store-Builds enthalten ihn nicht.

## 6. Live-Betrieb und Überwachung

| Aufgabe | Anleitung |
|---|---|
| Was läuft wo, Deploy, Rollback | [Betriebshandbuch](../operations/RUNBOOK.md) |
| Uptime-Überwachung | [Betriebshandbuch, Überwachung](../operations/RUNBOOK.md#überwachung-uptime-monitor) |
| Regelmäßige Aufgaben (monatlich, quartalsweise) | [Betriebshandbuch, Regelmäßig](../operations/RUNBOOK.md#regelmäßig) |
| Statistik und Fehlerberichte lesen | [Telemetrie](../telemetry.md) |
| Search Console, GA4, GTM | [Einrichtung, 10. Search Console](../SETUP.md#10-search-console-ga4-und-gtm) |
| Support und Pflege | [Einrichtung, 20. Support und Pflege](../SETUP.md#20-support-und-pflege) |

## 7. Notfall

| Lage | Anleitung |
|---|---|
| Störung oder Ausfall | [Störungen und Vorfälle](../operations/INCIDENT.md) |
| Sicherheitslücke melden oder behandeln | [SECURITY.md](../../SECURITY.md) |
| Fehlerhafte Version zurücknehmen | [Betriebshandbuch, Rollback](../operations/RUNBOOK.md#rollback) |
| Bedrohungen und Gegenmaßnahmen | [Bedrohungsmodell](../operations/THREAT-MODEL.md) |

Eine veröffentlichte App-Version lässt sich im Store nicht zurücknehmen. Du veröffentlichst eine neue, höhere Version mit dem alten Stand oder stoppst den gestaffelten Rollout.
