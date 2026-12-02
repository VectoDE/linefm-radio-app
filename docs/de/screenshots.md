# Screenshots

English version: [Screenshots](../en/screenshots.md).

Screenshots von allem im Projekt, immer nur die neuesten. Jeder Merge nach `main` ersetzt sie. Altes bleibt nicht liegen.

## Wo sie liegen

| Ort | Inhalt | Ersetzt |
|---|---|---|
| [Galerie](https://vectode.github.io/linefm-radio-app/screenshots/) | Alle Aufnahmen mit Filtern für Plattform, Sprache, Theme und Zustand | bei jedem Pages-Deploy |
| Branch `screenshots` | `gallery/` (alle Aufnahmen), `curated/` (kleine Auswahl für README und Store-Texte), `store/<Format>/` (Store-Größen), `social-preview.png`, `COVERAGE.md` | bei jedem Merge, als einzelner Orphan-Commit |
| Run-Artefakt `screenshots-result` | derselbe Inhalt, 14 Tage | je Lauf |

Der Branch wird jedes Mal von Grund auf neu angelegt, alte Bilder sind darin wirklich weg. Ersetzt wird nur dieser Branch, `main` bleibt geschützt.

## Bestandsaufnahme

`tool/screenshots/inventory.json` listet je Plattform jede Fläche, jeden Zustand, jedes Theme und jede Sprache, die es geben soll: Android Handy, Tablet und TV, iPhone, Windows, macOS, Linux, Web und die Installer (Windows, macOS, Linux, jeweils mit Deinstallation).

| Plattformgruppe | Flächen | Zustände |
|---|---|---|
| App-Bildschirme | Sender, Player, Verlauf, Favoriten, Wecker, Einstellungen, Über, Einwilligung, Rechtliches, Mini-Player, Update | Standard, dazu leer, ladend, Fehler, wo der Bildschirm sie hat |
| Web | Start-Shell, App-Start, Impressum, Datenschutz, Lizenz, Barrierefreiheit, Support | Standard |
| Installer | Willkommen, Optionen, Fortschritt, Abschluss, Deinstallation | Standard |

Jede Fläche wird hell und dunkel sowie auf Deutsch und Englisch erwartet, sofern das Inventar nichts anderes sagt (Web-Shell und Installer sind immer dunkel bzw. neutral). Dateiname: `<Plattform>/<Fläche>__<Zustand>__<Theme>__<Sprache>.png`.

Die Zusammenfassung des Screenshots-Workflows zeigt die Abdeckung: wie viele der erwarteten Aufnahmen je Plattform vorhanden sind. Was fehlt, steht in `COVERAGE.md` auf dem Branch.

## Wer was aufnimmt

| Plattform | Aufnahme | Stand |
|---|---|---|
| Web (Shell und Infoseiten) | `tool/screenshots/web_screens.mjs` im Screenshots-Workflow | automatisch |
| Web-App selbst | dasselbe Skript mit `--app` gegen einen lokalen Screenshot-Build (`SCREENSHOT_MODE`); nicht in der CI, weil Workflows den Modus nie setzen dürfen | von Hand |
| Android, iOS, Desktop, Installer | Aufnahme-Jobs der Plattformen legen ihre PNGs mit obigem Baum in ein Artefakt `shots-<Plattform>` | je Plattform anzubinden |

Die Aufnahme-Jobs nutzen den [Screenshot-Modus](screenshot-mode.md), damit kein Bild fremde Titel oder Cover zeigt.

## Galerie, Auswahl, Store-Formate

- `tool/screenshots/shots.py gallery` schreibt die Galerie (`index.html`, `gallery.css`, `gallery.js`, `manifest.json`): Filter, Live-Zähler, Alt-Texte und Bildgrößen für jede Aufnahme, ohne Inline-Skript (läuft unter der strengen Content Security Policy).
- `shots.py curate` kopiert die ausgewählten Aufnahmen (Inventar-Schlüssel `curated`) mit flachen Namen (`<Plattform>-<Fläche>-<Theme>-<Sprache>.png`).
- `store_formats.py` passt die ausgewählten Aufnahmen in die Store-Größen aus `store_formats.json` ein (Google Play Handy, Tablet und TV, App Store iPhone und Mac, Microsoft Store, Flathub). Bilder werden eingepasst, nie gestreckt oder beschnitten. Die Größen stammen aus den Hilfeseiten der Stores (Dezember 2026) und sind vor einem Upload erneut zu prüfen.
- Die Auswahl liegt auf dem Branch, nicht in `main`: `main` ist geschützt, und ein Bot-Commit je Merge würde den nächsten Lauf auslösen.

## Social Preview

`tool/screenshots/social_preview.mjs` rendert die Vorschau (1280 mal 640) aus App-Icon, Claim und den neuesten Aufnahmen von Handy und Desktop (solange keine Aufnahme existiert, steht die Senderlogo-Wand). Die Datei liegt als `social-preview.png` auf dem Branch. GitHub hat keine API für das Social Preview des Repositorys, deshalb lädt der Inhaber sie im Browser hoch (Settings, General, Social preview).

## Prüfungen

- `test/tool/test_screenshots.py`: Inventar, Benennung, Abdeckung, Galerie, Auswahl, Store-Größen.
- `tool/screenshots/gallery.test.mjs`: Playwright-Test der Galerie (Filter, URL-Zustand, Alt-Texte, Beschriftungen). Aufruf: `cd tool/screenshots && npm ci --ignore-scripts && npx playwright install chromium && node --test gallery.test.mjs` (unter Windows mit `BROWSER_CHANNEL=msedge`).
