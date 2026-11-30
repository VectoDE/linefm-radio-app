# Vorschaubilder der Webseiten

Jede Webseite hat ein eigenes Vorschaubild für geteilte Links in Messengern und sozialen Netzwerken: ein Open-Graph-Bild (1200 × 630) und ein Bild für Twitter/X (1200 × 600), je Seite und Sprache. English version: [Web share images](../en/web-images.md).

| Seite | Deutsch | Englisch |
|---|---|---|
| Start (`/`) | `og-start-de.png`, `twitter-start-de.png` | keine eigene englische Seite |
| Impressum (`/legal-notice/`) | `og-legal-notice-de.png`, `twitter-legal-notice-de.png` | `og-legal-notice-en.png`, `twitter-legal-notice-en.png` |
| Datenschutz (`/privacy/`) | `og-privacy-de.png`, `twitter-privacy-de.png` | `og-privacy-en.png`, `twitter-privacy-en.png` |
| Lizenz (`/license/`) | `og-license-de.png`, `twitter-license-de.png` | `og-license-en.png`, `twitter-license-en.png` |
| Barrierefreiheit (`/accessibility/`) | `og-accessibility-de.png`, `twitter-accessibility-de.png` | `og-accessibility-en.png`, `twitter-accessibility-en.png` |
| Support (`/support/`) | `og-support-de.png`, `twitter-support-de.png` | `og-support-en.png`, `twitter-support-en.png` |

## Woher sie kommen

- `tool/media/social_images.json` legt Seiten, Größen, Claims und Beschriftungen fest.
- `tool/media/generate.mjs` zeichnet die Bilder mit Playwright aus den echten Assets (App-Icon, Senderlogos, Schriften Syncopate und Poppins) nach `web/social/`. Jedes Bild wird auf Textüberlauf und auf Elemente außerhalb des Rahmens geprüft. Kein Bild zeigt eine Versionsnummer.
- Die Bilder gibt es nur dunkel: Ein geteilter Link zeigt immer genau ein Bild, egal welches Design jemand eingestellt hat.
- Die Meta-Tags der Rechts- und Infoseiten schreibt `tool/gen_legal_html.dart`. Die Startseite trägt sie in `web/index.html`, ihre strukturierten Daten nutzen dasselbe Bild.

Lokal neu erzeugen:

```sh
cd tool/media
npm ci --ignore-scripts
npx playwright install chromium   # unter Windows geht auch --channel=msedge
node generate.mjs --quantize   # braucht ImageMagick (magick) für die eingecheckte Fassung
```

## Prüfung und Releases

- `tool/check_social_images.py` (läuft in CI mit den Python-Tests) prüft, dass jede Seite auf ein vorhandenes Bild in der richtigen Größe zeigt, mit absoluter Adresse auf `https://app.linefm.de`, dass in `web/social/` keine überzähligen Dateien liegen und dass hreflang beide Sprachen verknüpft.
- Jedes Release erzeugt die Bilder im Job `web-images` von `release.yml` neu. Das ZIP `linefm-radio-<Version>-web-images.zip` bekommt Prüfsumme, Herkunftsnachweis und cosign-Bundle wie jede andere Release-Datei. Der Web-Build liefert die eingecheckte Fassung aus `web/social/` aus.
