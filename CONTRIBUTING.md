# Mitarbeiten

LINEFM Radio ist ein Projekt von [Tim Hauke](https://github.com/VectoDE) für LineFM Studios. Das Repository ist öffentlich einsehbar, der Quellcode steht aber unter "Alle Rechte vorbehalten" (siehe [LICENSE](LICENSE)): Lesen ja, Nutzungsrechte nein. Kopieren, Ändern oder Weitergeben braucht die schriftliche Erlaubnis des Rechteinhabers. Beiträge von außen sind nur nach Absprache möglich. Schreib vorher ein Ticket, bevor du Zeit in einen Änderungsvorschlag steckst.

## Vor dem ersten Beitrag

- Lies [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md): Aufbau, Bauen, Tests.
- Mit einem Beitrag stimmst du zu, dass der Rechteinhaber ihn im Projekt nutzen darf. Eine schriftliche Absprache dazu kommt vor dem ersten Merge.
- Sicherheitslücken nicht als Ticket melden, sondern nach [SECURITY.md](SECURITY.md).

## Arbeitsweise

1. Für jede Änderung gibt es ein Ticket mit einer Aufgabenliste (Checkboxen). Aufgaben werden erst abgehakt, wenn sie erledigt und geprüft sind.
2. Branch pro Änderung, kurzer Name, zum Beispiel `fix-wecker-zeitzone`.
3. Kleine, prüfbare Commits im Stil von Conventional Commits (`feat:`, `fix:`, `docs:`, `chore:`). Der Titel des Änderungsvorschlags folgt demselben Schema; bei `feat` und `fix` gehört ein Abschnitt `## Versionshinweis` auf Deutsch in die Beschreibung (CI-Prüfung `pr-meta.yml`).
4. Änderungsvorschlag gegen `main`. Die Zuordnung zu Tickets steht in Commit-Texten, Branch-Namen und der Beschreibung des Vorschlags, nie in Dateien. `python3 tool/check_no_issue_refs.py` prüft das, die CI auch. Tickets werden nicht automatisch geschlossen.

## Vor jedem Änderungsvorschlag

```bash
dart format --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
```

Alle drei müssen grün sein. Bei Web-Änderungen zusätzlich `flutter build web --release --wasm --no-web-resources-cdn` und `dart run tool/web_postbuild.dart build/web`, danach die Seite im Browser öffnen.

## Regeln für den Code

- Bestehende Konventionen übernehmen. Import immer `package:material_ui/material_ui.dart`.
- Keine neuen Abhängigkeiten ohne Begründung im Änderungsvorschlag.
- Code ist englisch (Dart, Skripte und der native Code unter `android/`, `ios/`, `macos/`, `linux/`, `windows/`): Datei- und Ordnernamen, Bezeichner, Kommentare, Testnamen und Logmeldungen. Sichtbare Texte stehen in den ARB-Dateien, Rechtstexte in `assets/legal/`. `python3 tool/check_english_code.py` prüft das in der CI. / Code is English (Dart, scripts and the native code under `android/`, `ios/`, `macos/`, `linux/`, `windows/`): file names, identifiers, comments, test names and log messages; the CI runs `python3 tool/check_english_code.py`.
- Keine Zugangsdaten, Schlüssel oder personenbezogenen Daten in Code, Commits oder Tickets. Konfiguration liegt in `config/*.yaml` (nur `*.example.yaml` und `stations.yaml` im Repo, siehe [docs/CONFIGURATION.md](docs/CONFIGURATION.md)).
- Texte für Menschen (App, Doku, Stores) gehen durch eine Sprachprüfung: klingen wie von einem Menschen geschrieben, echte Umlaute, Fachwörter erklärt.
- Neue sichtbare Texte kommen in beide Sprachen (Deutsch und Englisch).
- Barrierefreiheit: Neue Bedienelemente brauchen einen Namen für Screenreader und müssen per Tastatur bedienbar sein. Stand und bekannte Lücken: [.github/ACCESSIBILITY.md](.github/ACCESSIBILITY.md).

## Fragen

Im Bereich Discussions dieses Repositories.
