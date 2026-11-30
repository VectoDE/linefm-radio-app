# config/

Einstellungen zum Bauen der App, je Thema eine YAML-Datei mit Kommentar über jedem Schlüssel. Im Repository liegen Beispiele (`*.example.yaml`), die Senderliste (`stations.yaml`) und, sobald es ein Profil gibt, `trustpilot.yaml` (nur öffentliche Kennungen). Zum Nutzen eine Beispieldatei kopieren, `.example` aus dem Namen entfernen und ausfüllen. Echte Dateien bleiben lokal (`.gitignore`); fehlt eine, ist die Funktion aus (ohne `trustpilot.yaml` zeigt nichts Trustpilot).

Anleitung: [docs/CONFIGURATION.md](../docs/CONFIGURATION.md), Senderliste: [docs/MANAGING-STATIONS.md](../docs/MANAGING-STATIONS.md). Prüfen: `dart run tool/check_config.dart`.
