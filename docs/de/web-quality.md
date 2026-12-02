# Webqualität: PageSpeed, Seobility, WebsiteScorer

English version: [Web quality](../en/web-quality.md).

Die Web-App wird bei jedem Web-Deploy mit drei öffentlichen Werkzeugen gemessen. Ziel: 100 oder der bestmögliche Wert, und deutlich vor vergleichbaren Radio-Webplayern. Messgrundlagen stehen in [PERFORMANCE.md](../PERFORMANCE.md), Abschnitt "Public web quality checks".

## Was automatisch läuft

| Prüfung | Wo | Gate |
|---|---|---|
| PageSpeed Insights API, mobil und Desktop, vier Kategorien | Job "Web quality gate" in `pages.yml` nach jedem Deploy | Performance ab 95, übrige Kategorien 100 |
| Wettbewerbsvergleich (radio.de, radio.net, laut.fm, tunein.com) | Job "Competitor comparison" in `pages.yml`, von Hand gestartet (Workflow-Eingabe `competitors`) | scheitert, wenn LINEFM in irgendeiner Kategorie hinter einem Wettbewerber liegt (`tool/perf/competitors_table.py`) |

## Was von Hand gemessen wird

Seobility und WebsiteScorer haben keine freie API. Nach einem Deploy, der die Web-Ausgabe ändert, startet der Inhaber sie in Edge:

1. PageSpeed: <https://pagespeed.web.dev/>, URL der Pages-Seite, mobil und Desktop.
2. Seobility: <https://www.seobility.net/de/seocheck/>.
3. WebsiteScorer: <https://websitescorer.com/>.
4. Datum, Commit und Werte in die Tabelle unten eintragen und jeden verbleibenden Befund mit Grund nennen.

| Datum | Commit | PageSpeed mobil / Desktop (Perf, A11y, BP, SEO) | Seobility | WebsiteScorer | Bleibende Befunde mit Grund |
|---|---|---|---|---|---|
| 25.11.2026 (Ausgangswert) | vor den Fixes | 65 / 62, 100, 77, 100 | 61 % | Performance 85, SEO 91, Mobile 90, Accessibility 93, Security 76, Content 53, Conversion 35 | siehe Befunde unten |
| offen | | | | | Messung nach dem Deploy dieser Änderung |

## Korrekturen in der Web-Shell

Die statische Startseite (`web/index.html`) sehen Crawler und Prüfwerkzeuge, bevor die App startet. Befunde aus dem Ausgangswert und was getan wurde:

| Befund | Korrektur |
|---|---|
| Kein Skip-Link, kein Navigations-Landmark | Skip-Link zum Start-Button, Rechtslinks in einem `nav`-Landmark (`main` war schon da) |
| Rund 79 Wörter, eine Überschrift | für Crawler sichtbare Abschnitte (Sender, Funktionen, Plattformen) mit Überschriften auf Deutsch und Englisch, im DOM und im Accessibility-Baum, aber nicht gemalt (erster Paint unverändert, LCP und TBT bleiben) |
| Datenschutz-Link, Kontaktweg, Handlungsaufforderung | Datenschutz- und Support-Link sowie der Start-Button stehen in der Shell |

## Was nur eigenes Hosting löst

GitHub Pages kann keine Antwort-Header und keine Weiterleitungen setzen. Diese Befunde bleiben auf der Pages-URL und werden auf `app.linefm.de` mit den Konfigurationen in `deploy/` behoben:

- Weiterleitung www auf non-www (301), HTTP auf HTTPS
- Content-Security-Policy, X-Content-Type-Options, Framing-Schutz, Referrer-Policy, Permissions-Policy
- `robots.txt` und `sitemap.xml` im Host-Root (auf Pages liegen sie im Unterpfad)
- Cache-Laufzeiten über die festen 10 Minuten hinaus

Externe Faktoren (Backlinks, Erwähnungen) wachsen mit echter Veröffentlichung und lassen sich nicht programmieren.
