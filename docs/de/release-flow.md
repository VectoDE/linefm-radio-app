# Release-Fluss

Von der Änderung bis zum Download. Die Prüfung der Dateien: [Release-Dateien prüfen](../RELEASE-VERIFICATION.md). Store-Abläufe im Detail: [Store-Pipelines](../stores-pipelines.md).

```mermaid
flowchart LR
    V0[Änderungsvorschlag] --> CI[Pflicht-Checks: Format, Analyse, Tests, Scanner]
    CI --> M[Merge auf main]
    M --> R[release.yml: bauen, signieren, attestieren]
    R --> GR[GitHub Release mit Prüfsummen, SBOM, Signaturen]
    GR --> V[verify-release.yml]
    GR --> G[Google Play]
    GR --> MS[Microsoft Store]
    GR --> SN[Snap Store]
    GR --> FH[Flathub-Vorbereitung]
    GR --> WEB[Web-Hosting]
    GR -.-> AP[Apple, zurückgestellt]
```

- Jeder Merge auf `main` erzeugt eine signierte Vorabversion: `0.1.0`, danach `0.1.1`, `0.1.2` und so weiter; ein geschlossener Meilenstein `0.N` hebt auf `0.N.0`, nur noch Betreiberaufgaben offen ergibt erst ab `0.9.x` `1.0.0-rc.N` (davor bleibt es bei 0.x, die Zusammenfassung des Laufs nennt den Grund), `1.0.0` folgt nur auf einen Release-Kandidaten.
- Ohne Android-Upload-Schlüssel bricht das Release ab, eine unsignierte APK wird nie veröffentlicht.
- Vorabversionen gehen in keinen Store und nicht ins Web. Das passiert erst ab `1.0.0`, nach Freigabe des Betreibers.
- Jede Store-Pipeline läuft nur, wenn ihre Secrets gesetzt sind, und überspringt sonst sauber ([Secrets](../secrets.md)).
- Jede Release-Datei hat eine Prüfsumme, eine GitHub-Attestierung und eine cosign-Signatur.
- Titel jedes Änderungsvorschlags folgen Conventional Commits (`typ(bereich): beschreibung`), `feat` und `fix` brauchen zusätzlich einen Abschnitt `## Versionshinweis` mit einem deutschen Satz für Nutzer. Der Workflow `pr-meta.yml` prüft beides. Die Release Notes beginnen mit diesen Hinweisen, gruppiert nach Neu, Verbessert, Behoben und Sicherheit; ohne Hinweis steht die Beschreibung aus dem Titel dort.
