# Hosting: Netlify und Vercel

Überblick und Cache-Regeln: [hosting-overview.md](hosting-overview.md).

Beide Ziele liefern die statische Web-Variante aus dem Ordner `build/web` aus. `netlify.toml` und `vercel.json` liegen im Repo-Wurzelverzeichnis und tragen denselben Header-Satz und dieselbe Cache-Tabelle wie `deploy/cloudflare/_headers`. Der Workflow `hosting-headers.yml` schlägt fehl, sobald eine der Dateien abweicht (lokal: `bash tool/check_hosting_config.sh --static`).

## Konfiguration rendern

In den Dateien im Repo stehen Platzhalter (`__CSP_SCRIPT_EXTRA__`, `__CSP_IMG_EXTRA__`, `__CSP_FRAME_EXTRA__`, `__CSP_CONNECT_EXTRA__` und die Hashes). Der Postbuild setzt die fertige CSP ein und legt die Kopien nach `build/hosting/`:

```bash
flutter build web --release --wasm --no-web-resources-cdn \
  --dart-define-from-file=config/app.json --base-href /
dart run tool/web_postbuild.dart build/web --targets none
```

Ergebnis: `build/hosting/netlify.toml` und `build/hosting/vercel.json`. Mit `--targets none` entstehen weder `_headers` noch `.htaccess` in `build/web`. Die Dateien im Repo bleiben unverändert und behalten ihre Platzhalter; ausgerollt wird immer die gerenderte Kopie.

Wichtig: Nach jeder Änderung der Telemetrie-Einstellungen neu bauen und neu rendern, sonst blockiert die CSP die neuen Domains.

## Netlify

1. Die gerenderte `build/hosting/netlify.toml` in den Repo-Wurzelordner kopieren (nicht einchecken).
2. `netlify deploy --dir build/web --prod`.
3. Netlify setzt ETag selbst, komprimiert (Brotli, gzip) und liefert `.wasm` als `application/wasm`.

Grenze: Die SPA-Regel ist ein nicht erzwungener 200-Rewrite auf `/index.html`. Vorhandene Dateien, auch `/legal-notice/` und `/privacy/`, gehen vor. Eine fehlende Datei mit Endung liefert deshalb `index.html` statt 404, weil Netlify-Regeln Endungen nicht ausschließen können.

## Vercel

1. Die gerenderte `build/hosting/vercel.json` in den Repo-Wurzelordner kopieren (nicht einchecken). Sie nennt `build/web` als Ausgabeordner.
2. Vercel baut Flutter nicht selbst. Den fertigen Ordner `build/web` mit der Vercel-CLI ausrollen (`vercel deploy --prod`, Vorgehen für vorgebaute Ausgaben in der Vercel-Dokumentation).
3. Vercel setzt ETag selbst und komprimiert. Dateien gehen vor Rewrites. Der Rewrite greift nur bei Pfaden ohne Dateiendung, deshalb liefern fehlende Dateien 404, auch unter `/.well-known/`.

Vercel ergänzt eigene Header (zum Beispiel HSTS). Welcher Wert bei doppelten Namen gewinnt, am echten Host mit `curl -sI` prüfen.

## HTML nicht umschreiben (CSP-Hash)

`index.html` hat ein Inline-Skript, das die CSP nur über seinen SHA-256-Hash erlaubt. Jede Änderung am Text bricht den Hash, der Browser blockiert dann das Skript. Deshalb auf beiden Zielen alles abschalten, was HTML umschreibt: HTML-Minify und Nachbearbeitung von HTML in den Projekteinstellungen (bei Netlify die Asset-Optimierung, soweit im Projekt vorhanden), dazu Edge-Funktionen und Plugins, die HTML verändern. Der Funktionsumfang dieser Einstellungen ändert sich bei den Anbietern; nach dem ersten Deploy prüfen, dass das ausgelieferte `index.html` Byte für Byte dem Build entspricht (`curl -s https://<ziel>/ | sha256sum` gegen `build/web/index.html`).

## Prüfen

```bash
curl -sI https://<ziel>/ | grep -iE 'content-security|strict-transport|etag|cache-control'
curl -sI https://<ziel>/main.<hash>.dart.wasm   # erwartet application/wasm, immutable
```

Stand: Die Header-Gleichheit prüft die CI statisch, das Rendern der Kopien deckt `test/tool/web_postbuild_run_test.dart` ab. Ein Lauf gegen echte Netlify- und Vercel-Hosts steht aus (Konten und Projekte legt der Inhaber an).

---

## English

Both targets serve the static web build from `build/web`. `netlify.toml` and `vercel.json` sit in the repository root and carry the same header set and cache table as `deploy/cloudflare/_headers`. The workflow `hosting-headers.yml` fails as soon as one of them drifts (locally: `bash tool/check_hosting_config.sh --static`). Overview: [hosting-overview.md](hosting-overview.md) (German).

### Render the configuration

The files in the repo hold placeholders (`__CSP_SCRIPT_EXTRA__`, `__CSP_IMG_EXTRA__`, `__CSP_FRAME_EXTRA__`, `__CSP_CONNECT_EXTRA__` and the hashes). The postbuild fills in the final CSP and writes copies to `build/hosting/`:

```bash
flutter build web --release --wasm --no-web-resources-cdn \
  --dart-define-from-file=config/app.json --base-href /
dart run tool/web_postbuild.dart build/web --targets none
```

Result: `build/hosting/netlify.toml` and `build/hosting/vercel.json`. With `--targets none`, neither `_headers` nor `.htaccess` lands in `build/web`. The repo files stay untouched and keep their placeholders; always deploy the rendered copy.

Important: after any telemetry change, rebuild and re-render, otherwise the CSP blocks the new domains.

### Netlify

1. Copy the rendered `build/hosting/netlify.toml` to the repo root (do not commit it).
2. `netlify deploy --dir build/web --prod`.
3. Netlify sets ETag itself, compresses (Brotli, gzip) and serves `.wasm` as `application/wasm`.

Limit: the SPA rule is a non-forced 200 rewrite to `/index.html`. Existing files, including `/legal-notice/` and `/privacy/`, win. A missing file with an extension therefore returns `index.html` instead of 404, because Netlify rules cannot exclude extensions.

### Vercel

1. Copy the rendered `build/hosting/vercel.json` to the repo root (do not commit it). It names `build/web` as the output directory.
2. Vercel does not build Flutter itself. Deploy the finished `build/web` with the Vercel CLI (`vercel deploy --prod`; see the Vercel documentation for prebuilt output).
3. Vercel sets ETag itself and compresses. Files win over rewrites. The rewrite only applies to paths without a file extension, so missing files return 404, also under `/.well-known/`.

Vercel adds its own headers (for example HSTS). Check which value wins for duplicate names on the real host with `curl -sI`.

### Do not rewrite HTML (CSP hash)

`index.html` has one inline script that the CSP allows only by its SHA-256 hash. Any change to its text breaks the hash and the browser blocks the script. On both targets, turn off everything that rewrites HTML: HTML minification and HTML post-processing in the project settings (on Netlify the asset optimization, where the project still has it), plus edge functions and plugins that modify HTML. The feature set of these settings changes at the providers; after the first deploy, check that the served `index.html` matches the build byte for byte (`curl -s https://<target>/ | sha256sum` against `build/web/index.html`).

### Verify

```bash
curl -sI https://<target>/ | grep -iE 'content-security|strict-transport|etag|cache-control'
curl -sI https://<target>/main.<hash>.dart.wasm   # expect application/wasm, immutable
```

Status: CI checks header equality statically, and `test/tool/web_postbuild_run_test.dart` covers the rendered copies. A run against real Netlify and Vercel hosts is still open (the owner creates the accounts and projects).
