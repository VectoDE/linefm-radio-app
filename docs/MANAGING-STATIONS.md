# Sender verwalten

Alle Sender der App stehen in einer Datei: [`config/stations.yaml`](../config/stations.yaml). Hier steht, wie du Sender hinzufügst, entfernst, umbenennst und umsortierst. Programmierkenntnisse brauchst du dafür nicht. Oben in der Datei ist jedes Feld noch einmal als Kommentar erklärt.

## So sieht ein Sender aus

```yaml
  - kuerzel: linefmrap
    name: "LineFM +RAP"
    farbe: "#FF0084"
    logo: https://cdn.linefm.de/images/icons/rap.png
    logoDatei: assets/images/stations/rap.png
```

| Feld | Pflicht | Bedeutung |
|---|---|---|
| `kuerzel` | ja | Das Kürzel aus der laut.fm-Adresse. Bei `https://laut.fm/linefmrap` ist es `linefmrap`. Nur Kleinbuchstaben, Ziffern, `_` und `-`. Darüber merkt sich die App Favoriten und Wecker, also später nicht mehr ändern. |
| `name` | ja | So heißt der Sender in der App, höchstens 40 Zeichen. |
| `farbe` | ja | Farbe des Senders, `#` und sechs Zeichen aus 0-9 und A-F, **in Anführungszeichen**. Ohne sie gilt alles ab `#` als Kommentar. |
| `logo` | ja | Adresse des Logos. Nur `https://cdn.linefm.de/...` oder `https://assets.laut.fm/...`. |
| `logoDatei` | nein | Logo, das die App mitbringt (`assets/images/stations/<name>.png`). Nur nötig, wenn das Logo auch ohne Netz, in Android Auto, im Widget und in CarPlay erscheinen soll. Dafür braucht es eine neue App-Version. |
| `aktiv` | nein | `false` blendet den Sender vorübergehend aus. Fehlt das Feld, wird er angezeigt. |

Die Stream-Adresse trägst du nicht ein. Die App nimmt immer `https://stream.laut.fm/<kuerzel>`.

## Sender hinzufügen

1. Öffne `config/stations.yaml` auf GitHub und klicke auf den Stift („Edit this file“).
2. Kopiere einen vorhandenen Sender ab der Zeile mit `- kuerzel:` bis vor den nächsten und setze ihn an die gewünschte Stelle unter `sender:`.
3. Achte auf die Einrückung: `- kuerzel` mit zwei Leerzeichen davor, die übrigen Felder mit vier. Keine Tabs.
4. Trage Kürzel, Namen, Farbe und Logo-Adresse ein. Lass `logoDatei` weg, wenn es kein mitgeliefertes Logo gibt.
5. Unten „Propose changes“ bzw. einen Änderungsvorschlag anlegen. Die Prüfung („Konfigurationsordner pruefen“) zeigt dir sofort, ob die Datei stimmt, mit Zeilennummer und Hinweis.

## Sender entfernen

Lösche alle Zeilen des Senders, von `- kuerzel:` bis vor den nächsten Sender. Was dann passiert:

- Der Sender verschwindet aus Senderliste, Player, Android Auto, CarPlay, Tray und Widget.
- Favoriten auf ihn bleiben im Gerät gespeichert, werden aber nicht angezeigt. Kommt der Sender zurück, ist der Stern wieder da.
- Ein Wecker auf diesen Sender weckt mit dem ersten Sender der Liste.
- Ein Link auf den Sender zeigt einen Hinweis und spielt nichts.

Willst du einen Sender nur kurz ausblenden, setze stattdessen `aktiv: false`.

## Umbenennen und umsortieren

- Umbenennen: nur `name` ändern. Das Kürzel bleibt gleich, sonst gehen Favoriten verloren.
- Umsortieren: Sender in der Liste verschieben. Die App zeigt sie in dieser Reihenfolge.

## Wann die Änderung ankommt

- Ohne neue App-Version: Ist beim Bauen eine feste Adresse für die Senderliste gesetzt (`STATIONS_URL`, siehe [Konfiguration](CONFIGURATION.md)), lade die geprüfte Datei dort hoch. Jede App holt sie beim nächsten Start im Hintergrund. Ist die Adresse nicht erreichbar oder die Datei fehlerhaft, bleibt die bisherige Liste. Jedes Release hängt `stations.json` (aus `config/stations.yaml` erzeugt, mit Prüfsumme und cosign-Signatur) an. Als Adresse eignet sich `https://github.com/VectoDE/linefm-radio-app/releases/latest/download/stations.json`; die App folgt dabei genau einer Weiterleitung von github.com auf den GitHub-Download-Host, keiner anderen. Vor der Übernahme holt die App `SHA256SUMS.txt` aus demselben Verzeichnis (beim Release: aus demselben Release) und vergleicht die SHA-256-Prüfsumme der Datei mit der Zeile für ihren Dateinamen. Fehlt die Liste, fehlt die Zeile oder stimmt die Prüfsumme nicht, verwirft die App die Datei und behält die bisherige bzw. mitgelieferte Liste. Wer eine eigene Adresse nutzt, legt `SHA256SUMS.txt` (Ausgabe von `sha256sum`) neben die Datei. Die Prüfsumme schützt vor beschädigten oder halb geladenen Dateien; die Herkunft belegen die cosign-Signatur und die Provenance des Releases, die die App selbst nicht prüft.
- Mit neuer App-Version: Die Datei im Repository wird bei jedem Build mitgeliefert.

## Häufige Fehler

| Meldung | Lösung |
|---|---|
| „Das Feld "nmae" kennt die App nicht. Meintest du "name"?“ | Tippfehler im Feldnamen korrigieren. |
| „farbe“ fehlt, obwohl sie dasteht | Die Farbe steht ohne Anführungszeichen. Schreibe `farbe: "#4B4B7D"`. |
| „Kein gültiges YAML“ mit Zeilennummer | Meist ein Tab statt Leerzeichen oder eine verrutschte Einrückung in dieser Zeile. |
| Logo-Adresse nicht erlaubt | Logo auf `cdn.linefm.de` ablegen. Weitere Hosts gibt es nur mit einer neuen App-Version. |

## Nachweis in der CI

Die CI belegt in Web- und Windows-Build, dass die Datei bestimmt, was die App zeigt. Sie kopiert `test/fixtures/stations/stations_variant.yaml` (ohne `fobfm`, dafür mit dem Testsender `teststation`) nur im Arbeitsverzeichnis des Laufs über `config/stations.yaml` (`tool/ci/apply_station_variant.sh`, nie eingecheckt) und baut die App.

- Web (`Accessibility`, Job „Stations variant (Web)“): `tool/a11y/stations_variant.mjs` prüft die gebündelte Datei im Build und die Senderliste in der laufenden App.
- Windows (`Windows integration test`, Job „Windows stations variant“): `integration_test/windows_stations_variant_test.dart` lädt die echte Liste aus dem Build, prüft Anzahl, Reihenfolge und Karten und führt gespeicherte Favoriten, Wecker und Links auf `fobfm` ohne Fehler aus. Die Bilder liegen im Artefakt `windows-stations-variant`.

Lokal: `bash tool/ci/apply_station_variant.sh`, danach bauen oder testen und die Datei mit `git checkout config/stations.yaml` zurücksetzen.

## Proof in CI (English)

CI proves in the web and Windows builds that the file decides what the app shows. It copies `test/fixtures/stations/stations_variant.yaml` (without `fobfm`, with the test station `teststation`) over `config/stations.yaml` in the workspace of the run only (`tool/ci/apply_station_variant.sh`, never committed) and builds the app.

- Web (workflow `Accessibility`, job "Stations variant (Web)"): `tool/a11y/stations_variant.mjs` checks the bundled file in the build and the station list in the running app.
- Windows (workflow `Windows integration test`, job "Windows stations variant"): `integration_test/windows_stations_variant_test.dart` loads the real list from the build, checks count, order and cards, and runs stored favorites, alarms and links to `fobfm` without an error. The images are in the artifact `windows-stations-variant`.

Locally: `bash tool/ci/apply_station_variant.sh`, then build or test, and reset the file with `git checkout config/stations.yaml`.
