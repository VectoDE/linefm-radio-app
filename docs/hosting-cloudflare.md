# Hosting auf Cloudflare Pages

Überblick und Cache-Regeln: [hosting-uebersicht.md](hosting-uebersicht.md).

## Dateien

Der Postbuild legt `_headers` und `_redirects` in `build/web` (aus `deploy/cloudflare/`). Pages liest sie beim Deploy und liefert sie nicht aus. `deploy/cloudflare/wrangler.toml` enthält Projektname und Ausgabeordner.

- `_headers`: Security-Header für alle Pfade (`/*`), Cache-Control je Pfadgruppe nach der Cache-Strategie. Cache-Control steht absichtlich nur in den Pfadregeln, weil Pages die Header mehrerer passender Regeln zusammenführt.
- `_redirects`: enthält keine SPA-Regel, nur die 301-Umleitungen der früheren Pfade `/impressum/` und `/datenschutz/` auf `/legal-notice/` und `/privacy/`. Ohne `404.html` schaltet Pages automatisch in den SPA-Modus und liefert für unbekannte Pfade `index.html`. Die Regel `/* /index.html 200` würde Pages als Endlosschleife ablehnen. Vorhandene Dateien, auch `/legal-notice/` und `/privacy/`, gehen vor.
- ETags setzt Pages selbst.
- `/.htaccess` gehört nicht auf Pages: Pages liefert jede Datei im Ausgabeordner aus. Den Postbuild deshalb mit `--targets cloudflare` starten (dann entstehen nur `_headers` und `_redirects`) oder `build/web/.htaccess` vor dem Upload löschen.
- `assets/*` ist in `_headers` pro Unterordner geregelt (`assets/assets`, `fonts`, `packages`, `shaders`). Pages führt passende Regeln zusammen, und `AssetManifest.*`, `FontManifest.json` und `NOTICES` müssen `no-cache` bleiben.

## Einmalige Einrichtung (Betreiber)

1. Im Cloudflare-Dashboard unter Workers & Pages ein Pages-Projekt `linefm-app` anlegen (Direct Upload).
2. Eigene Domain `app.linefm.de` unter "Custom domains" hinzufügen. Liegt `linefm.de` bei Cloudflare, legt Cloudflare den CNAME selbst an, sonst wird ein CNAME auf `linefm-app.pages.dev` beim DNS-Anbieter gesetzt.
3. API-Token mit Berechtigung "Cloudflare Pages: Edit" erstellen. Als GitHub-Secrets `CLOUDFLARE_API_TOKEN` und `CLOUDFLARE_ACCOUNT_ID` sowie die Variable `CLOUDFLARE_PAGES_PROJECT` (`linefm-app`) eintragen und `cloudflare` in die Variable `WEB_DEPLOY_TARGETS` aufnehmen, damit `deploy-web.yml` bei jedem Release ausrollt (Umgebung `production`, siehe [secrets.md](secrets.md)).

## Deploy von Hand

```bash
# im Repo-Wurzelordner, nach Build + Postbuild (dart run tool/web_postbuild.dart build/web --targets cloudflare)
npx wrangler pages deploy build/web --project-name linefm-app
```

Rollback: im Dashboard bei Deployments ein früheres Deployment auswählen und "Rollback to this deployment".

## Lokal prüfen

```bash
npx wrangler pages dev build/web
curl -sI http://localhost:8788/ | grep -iE 'content-security|cache-control'
```

## Abgleich mit den anderen Zielen

`_headers` trägt dieselben Security-Header wie nginx und `.htaccess` (gleiche CSP, gleiche Cache-Control-Werte, auch für `/.well-known/*`). Die CI vergleicht das bei jeder Änderung (`tool/hosting_check.py consistency`, Job „Hosting config“); weicht ein Wert ab, schlägt sie fehl. Pages selbst startet die CI nicht. Das Ausrollen übernimmt `deploy-web.yml` (Ziel `cloudflare`), sobald der Betreiber die Secrets gesetzt hat.

## Grenzen

- Fehlende Pfade unter `/legal-notice/` und `/privacy/` liefern im SPA-Modus die App statt eines 404. Pages kann einzelne Pfade nicht auf 404 setzen, solange der SPA-Modus aktiv ist. Das betrifft nur falsch eingetippte Adressen.
- Ebenso liefert eine fehlende Datei mit Endung die App. Browser-Folgen gibt es nicht, weil die App ihre Dateien nur über die gehashten Namen lädt.
- `_headers` erlaubt höchstens 100 Regeln mit je 2000 Zeichen. Die CSP liegt deutlich darunter. Kommen viele Telemetrie-Domains dazu, Länge prüfen.
- Pages entscheidet über Kompression selbst (Brotli/gzip). Einstellen lässt sich das nicht.
