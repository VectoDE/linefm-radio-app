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

- Jeder Merge auf `main` erzeugt eine signierte Vorabversion: `0.1.0`, danach `0.1.1`, `0.1.2` und so weiter. Ein geschlossener Meilenstein `0.N` hebt auf `0.N.0`. Sind nur noch Betreiberaufgaben offen, folgt `1.0.0-rc.N`, aber erst ab `0.9.x`; davor bleibt es bei 0.x, und die Zusammenfassung des Laufs nennt den Grund. `1.0.0` folgt nur auf einen Release-Kandidaten.
- Ohne Android-Upload-Schlüssel bricht das Release ab, eine unsignierte APK wird nie veröffentlicht.
- Montags um 05:00 UTC läuft der Workflow zusätzlich. Er veröffentlicht nur, wenn sich `main` seit dem letzten Release geändert hat; ein Commit mit Release-Tag wird übersprungen. So kommt ein Merge doch noch heraus, dessen eigener Release-Lauf fehlgeschlagen ist oder abgebrochen wurde.
- Bevor signiert wird, öffnet `tool/release/check_artifact_versions.py` die Dateien für Web, Windows, Linux und Android und prüft, ob jede die Version des Tags trägt (Build-Name, Build-Nummer, `APP_VERSION`). Weicht eine ab, bricht das Release ab.
- Ein manueller Lauf (Actions, Release, Run workflow) kann eine Version und einen Commit festlegen: die Eingaben `version` (zum Beispiel `0.4.0`) und `ref` (der volle 40-stellige Hash eines Commits auf `main`) gehören zusammen. Der Lauf bricht ab, wenn das Tag schon existiert oder der Commit nicht auf `main` liegt. Er baut diesen Commit mit den aktuellen Workflow-Dateien, signiert und beglaubigt ihn wie ein normales Release und legt es als Vorabversion an, die nie als neueste markiert wird. So lässt sich ein fehlendes Release für einen früheren Merge nachholen.
- Vorabversionen gehen in keinen Store und nicht ins Web. Das passiert erst ab `1.0.0`, nach Freigabe des Betreibers.
- Jede Store-Pipeline läuft nur, wenn ihre Secrets gesetzt sind, und wird sonst ohne Fehler übersprungen ([Secrets](../secrets.md)).
- Jede Release-Datei hat eine Prüfsumme, eine GitHub-Attestierung und eine cosign-Signatur.
- Titel jedes Änderungsvorschlags folgen Conventional Commits (`typ(bereich): beschreibung`), `feat` und `fix` brauchen zusätzlich einen Abschnitt `## Versionshinweis` mit einem deutschen Satz für Nutzer. Der Workflow `pr-meta.yml` prüft beides. Die Release Notes beginnen mit diesen Hinweisen, gruppiert nach Neu, Verbessert, Behoben und Sicherheit; ohne Hinweis steht die Beschreibung aus dem Titel dort.
- Die Hinweise gehören zu den Änderungen im Bereich des Releases: Maßgeblich sind die Merge-Commits zwischen dem letzten Tag und dem neuen Stand, nicht die Uhrzeit des Merges (GitHub stempelt den Merge einen Moment später als den Commit, sonst stünde der letzte Hinweis im nächsten Release noch einmal). Den Eintrag für `CHANGELOG.md` schreibt `tool/release/changelog.py` und legt die fortgeschriebene Datei als Artefakt `changelog` am Lauf ab, weil der Workflow nicht auf `main` pushen darf.
