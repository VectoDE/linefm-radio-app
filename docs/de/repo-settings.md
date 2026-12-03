# Repository-Einstellungen und Prüfliste je Stapel

Alles, was auf GitHub eingestellt ist und sich nicht in einem Änderungsvorschlag prüfen lässt (Beschreibung, Themen, Startseite, Merge-Optionen, Regelsätze, Meilensteine, Discussion-Kategorien, angeheftete Tickets), steht als Soll-Zustand in [.github/repo-settings.json](../../.github/repo-settings.json). Der Workflow `repo-settings.yml` vergleicht den Soll-Zustand jeden Montag und bei jeder Änderung der Datei mit den echten Einstellungen. Weicht etwas ab, schlägt der Lauf fehl.

English version: [repo-settings.md](../en/repo-settings.md)

## Was geprüft wird

| Schlüssel | Bedeutung |
|---|---|
| `description`, `homepage` | genau dieser Text |
| `topics` | diese Themen müssen gesetzt sein, weitere sind erlaubt |
| `flags` | Repository-Felder mit festem Wert, zum Beispiel `has_discussions`, `allow_squash_merge`, `delete_branch_on_merge` |
| `rulesets` | diese Regelsätze müssen existieren |
| `milestones` | diese Meilensteine müssen existieren |
| `discussion_categories` | diese Kategorien müssen existieren |
| `min_pinned_issues` | mindestens so viele angeheftete Tickets |

Lokal prüfen (mit angemeldeter GitHub-CLI): `python3 tool/check_repo_settings.py --repo VectoDE/linefm-radio-app`. Nur die Datei selbst prüfen: `--validate`.

## Wenn sich eine Einstellung ändern soll

1. Einstellung auf GitHub ändern.
2. Soll-Zustand in `.github/repo-settings.json` im selben Änderungsvorschlag nachziehen.
3. Dokumentation, die die Einstellung nennt, im selben Änderungsvorschlag anpassen.

Der umgekehrte Weg (erst die Datei, dann die Einstellung) gilt für Dinge, die der Workflow selbst nicht setzen kann, etwa neue Discussion-Kategorien: Die Datei nennt den Soll-Zustand, der Betreiber legt die Kategorie im Webinterface an, der nächste Lauf wird grün.

## Prüfliste je Stapel von Änderungen

Was sich nicht automatisch prüfen lässt, steht hier. Nach jedem Stapel durchgehen:

- [ ] Wiki: der Lauf `Wiki sync` auf `main` ist grün und der Wiki-Stand gehört zum neuesten Merge.
- [ ] README (Deutsch und Englisch): Badges, Stand-Datum, Screenshots, Links sind aktuell (die CI prüft das).
- [ ] Discussions: Ankündigung zum Release, neue Fragen für die FAQ übernommen.
- [ ] Project: jedes Ticket und jeder Änderungsvorschlag hat Status, Bereich, Priorität, Größe und Ziel-Release.
- [ ] Meilensteine: erledigte Tickets zugeordnet, Meilenstein geschlossen, wenn alles fertig ist.
- [ ] Repository-Einstellungen: der Lauf `Repository settings` ist grün.
- [ ] Inventar der GitHub-Funktionen: neue Funktionen, die dem Repository nützen, ergänzt.
