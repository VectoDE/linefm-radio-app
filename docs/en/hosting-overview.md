# Web hosting: overview

German original: [hosting-overview.md](../hosting-overview.md).

The web version of LINEFM Radio runs at **https://app.linefm.de** and consists of static files. It needs no application server and no database. This page explains the build, the cache strategy and the headers. The guide for each target is here:

- [hosting-nginx.md](hosting-nginx.md): your own Ubuntu/Debian server with nginx
- [hosting-traefik.md](hosting-traefik.md): Docker Compose behind Traefik (or Traefik in front of native nginx)
- [hosting-cloudflare.md](hosting-cloudflare.md): Cloudflare Pages
- [hosting-plesk.md](hosting-plesk.md): Plesk (Apache or nginx)
- [hosting-netlify-vercel.md](../hosting-netlify-vercel.md): Netlify and Vercel, with ready-made configuration in `netlify.toml` and `vercel.json` in the repository root (output folder `build/web`). Both carry the same header set and the same cache table as `deploy/cloudflare/_headers`.
- [hosting-github-pages.md](../hosting-github-pages.md): GitHub Pages cannot set custom response headers. `_headers`, `.htaccess` and `netlify.toml` are ignored there, and only the Pages defaults apply (no CSP, no HSTS preload, no COOP, no `Permissions-Policy`). GitHub Pages is therefore not suitable for public delivery with full protection. It serves only the measurement run in `pages.yml`. A `<meta http-equiv>` CSP does not replace the headers: `frame-ancestors` is ignored there.

The workflow `hosting-headers.yml` checks statically (without a server) that Cloudflare, Netlify, Vercel, nginx, Plesk nginx and Plesk Apache send the same header set and the same cache values. Locally: `bash tool/check_hosting_config.sh --static`. This includes the CORS rule: Cloudflare Pages sets `Access-Control-Allow-Origin: *` on its own, `_headers` removes it with `! Access-Control-Allow-Origin`, and no target may send the header. The live test on the real Pages delivery is up to the operator.

## Build

```bash
flutter build web --release --wasm --no-web-resources-cdn \
  --dart-define-from-file=config/app.json --base-href /
dart run tool/web_postbuild.dart build/web
```

- `--wasm`: browsers with WasmGC load `main.<hash>.dart.wasm`. All others fall back automatically to `main.<hash>.dart.js`.
- `--no-web-resources-cdn`: CanvasKit and fonts come from your own server, not from `gstatic.com`. As a result no IP addresses go to Google, and the CSP needs no third-party scripts.
- Fallback fonts: for characters that Poppins and Syncopate do not know (emoji, Cyrillic, Greek, CJK, symbols), the engine loads Noto fonts from `fontFallbackBaseUrl`. The bootstrap sets `assets/fonts/fallback/` for this. After `flutter build web` and before the postbuild, `dart run tool/fetch_font_fallback.dart build/web` places the files there: 728 font files from the lock file, 9.2 MiB without CJK and 25.2 MiB of CJK (34.4 MiB). With `OFL.txt` and the `Roboto-Regular.ttf` that Flutter places itself, the folder holds 730 files with 34.6 MiB. If `assets/fonts/OFL.txt` is missing, the tool aborts. The postbuild also checks that `OFL.txt` sits next to the fonts. Every file is checked against the checksum in `tool/font_fallback.lock.json`. Only what a text really needs is delivered. A visitor with German song titles loads none of these files. If you must save space, use `--groups core`, which drops only Chinese, Japanese and Korean characters. After every Flutter update, run `--check-sdk` and, if it reports a difference, `--update-lock`. CI aborts with `--strict` when the list no longer matches the SDK. If the folder is missing, the postbuild warns (with `--strict` it aborts).
- `web_postbuild.dart` does the following (details in the file header):
  1. Appends a content hash to `main.dart.js/.wasm/.mjs` and enters the new names in the bootstrap.
  2. Moves `canvaskit/` to `canvaskit/<engineRevision>/`, so these files can also be cached permanently.
  3. Sets the base URL, the Search Console token (`GSC_VERIFICATION`) and the build ID of the service worker.
  4. Writes the hosting files with the finished CSP: `_headers`, `_redirects` and `.htaccess` into `build/web`, all others into `build/hosting/`.
  5. Removes ballast: source maps (`*.map`), debug symbols (`*.symbols`), the unused engine variants `wimp.*` and `webparagraph/`, and the Flutter default files `flutter.js` and `flutter_service_worker.js`. That saves about 16 MB in the deploy folder (49.5 to 33.3 MB, measurement below). Everything that `flutter_bootstrap.js` can load stays: `main.<hash>.dart.wasm` with `skwasm` and `skwasm_heavy`, the dart2js fallback with `canvaskit/chromium/` (Chromium) and `canvaskit/canvaskit.*` (Firefox, Safari). If you need the debug files for an error analysis, start the postbuild with `--keep-debug`.
  6. Generates `asset-manifest.txt` with the SHA-256 and size of every file.

Options: `--config`, `--csp-connect-extra`, `--targets cloudflare,plesk|none`, `--deploy-dir`, `--hosting-out`, `--base-url`, `--gsc`, `--keep-debug`. Without `--csp-connect-extra`, the telemetry domains are derived from `config/app.json` (`UMAMI_URL`, `SENTRY_DSN`, `FIREBASE_ENABLED`). To render the server configuration once without a build, set `CSP_CONNECT_EXTRA` as an environment variable.

No `.htaccess` may sit on Cloudflare Pages. Without `--targets`, the postbuild puts `_headers`, `_redirects` and `.htaccess` into `build/web`. Pages serves every file in the output folder publicly, including `/.htaccess`. If you upload to Pages by hand, use `--targets cloudflare` or delete `build/web/.htaccess` before the upload. The workflow `deploy-web.yml` does this itself (`rm -f build/web/.htaccess` before `pages deploy`). On nginx servers, including the Plesk additional directives, the supplied rules block hidden files such as `/.htaccess`, and also `/_headers`, with a 404. Apache does not serve `.htaccess` on its own.

Important: **after every change to the telemetry settings, rebuild and redeploy the rendered header files.** Otherwise the CSP blocks the new domains.

### Fallback fonts: the CJK group stays (trade-off)

Measured on the build of 19.11.2026 (`build/web/assets/fonts/fallback/`): 730 files with 34.6 MiB (728 fonts, `OFL.txt`, `Roboto-Regular.ttf`). Of these, 568 files with 25.2 MiB belong to the CJK group (Noto Sans SC, TC, HK, JP, KR). The largest single file is 4.0 MiB. The whole deploy folder with fallback fonts has 799 files and 69.8 MB.

Decision: the CJK group stays in the build.

- It is loaded only if a song title contains Chinese, Japanese or Korean characters, and then only the partial files for exactly those characters. If you listen to German or English titles, you load none of it.
- Without it, the app shows such titles as boxes. For stations with K-pop or anime titles, that would be a visible defect.
- Cloudflare Pages allows 20,000 files per deployment and 25 MiB per file. With 799 files and at most 4.0 MiB per file, the build is far below that. nginx, Traefik and Plesk have no such limit.
- Cost: storage and upload time when deploying, nothing else. Thanks to `immutable`, a browser loads each file at most once.

If you must save space, build with `--groups core` and accept the boxes.

## Cache strategy

| Path | Cache-Control | Reason |
|---|---|---|
| `/`, `/index.html`, `/flutter_bootstrap.js`, `/sw.js`, `/manifest.webmanifest`, `/version.json`, `/asset-manifest.txt`, `/legal-notice/`, `/privacy/` | `no-cache` | Always ask the server. With an ETag the answer is usually a cheap 304. |
| `/main.<hash>.dart.js|mjs|wasm`, `/canvaskit/<revision>/**` | `public, max-age=31536000, immutable` | The hash is in the file name. A new version means a new name. |
| `/assets/AssetManifest.*`, `/assets/FontManifest.json`, `/assets/NOTICES` | `no-cache` | Fixed file name, but the content changes with every build. With one day of cache, a user could get an old manifest for new files for up to 24 hours after an update. |
| `/assets/fonts/fallback/**` | `public, max-age=31536000, immutable` | Fallback fonts sit under versioned paths (`notosans/v39/<hash>.woff2`). A new font version gets a new path. |
| other `/assets/**`, `/icons/**`, `/favicon.png` | `public, max-age=86400, stale-while-revalidate=604800` | Not hashed, changes rarely. |
| `/robots.txt`, `/sitemap.xml`, `/llms.txt` | `public, max-age=3600` | Crawlers should see changes within an hour. |

nginx (`etag on`), Apache (`FileETag MTime Size`) and Cloudflare Pages set the ETag themselves. The compressed types are `html`, `js`, `mjs`, `wasm`, `json`, `css`, `svg`, `txt`, `xml`, the manifest, fonts (`otf`, `ttf`) and `application/octet-stream`. The last one matters: nginx and Apache serve `assets/NOTICES` (1.4 MB, no file extension) and `AssetManifest.bin` as `octet-stream`, and without that entry they would stay uncompressed. Brotli: Cloudflare Pages compresses by itself (Brotli and gzip). On nginx and Apache, Brotli is an optional module (instructions in the hosting documents). Without the module, gzip applies, which is enough as a minimum. The MIME types `application/wasm` for `.wasm` and a JavaScript type for `.mjs` are important. The supplied configurations set both.

## Routing

The app uses path URLs. All paths without a file extension return `index.html`. Paths with a file extension that do not exist return 404. One exception is the static legal-text pages under `/legal-notice/` and `/privacy/` (each with `en/`): they are separate files and never fall back to `index.html`. On Cloudflare Pages this cannot be done completely, see [hosting-cloudflare.md](hosting-cloudflare.md).

The earlier German paths `/impressum/` and `/datenschutz/` (with everything below them, including `en/`) redirect permanently with 301 to `/legal-notice/` and `/privacy/`. The rules are in `deploy/cloudflare/_redirects`, `netlify.toml`, `vercel.json`, `deploy/nginx/snippets/linefm-locations.conf` (also applies to Traefik), `deploy/plesk/nginx-additional.conf` and `deploy/plesk/.htaccess`. GitHub Pages cannot redirect. There, the old paths end up in the app. `tool/hosting_check.py` checks the redirect on a running server.

## Security headers (identical for all targets)

| Header | Value |
|---|---|
| Content-Security-Policy | see below |
| Strict-Transport-Security | `max-age=63072000; includeSubDomains; preload` |
| X-Content-Type-Options | `nosniff` |
| Referrer-Policy | `strict-origin-when-cross-origin` |
| Permissions-Policy | `camera=(), microphone=(), geolocation=(), payment=(), usb=()` |
| Cross-Origin-Opener-Policy | `same-origin` |
| Cross-Origin-Resource-Policy | `same-origin` |
| X-Frame-Options | `DENY` |

The CSP allows only the own origin, plus these specific exceptions:

- Scripts: `'self'` and `'wasm-unsafe-eval'` (needed so the browser can compile the Wasm module). No `unsafe-inline`, no `unsafe-eval`. In addition `https://www.gstatic.com` for Google Cast: `cast.js` loads the Cast script from there only after someone has agreed to casting.
- Styles: `'self'`, SHA-256 hashes and a nonce, no `unsafe-inline`. The templates under `deploy/` still contain `'unsafe-inline'`, and `tool/web_postbuild.dart` replaces it at build time. The `<style>` blocks of the finished `index.html` (start page, `<noscript>`) each get a hash. At runtime the Flutter engine creates two `<style>` elements with content (`flt-internals-stylesheet`, `flt-text-editing-stylesheet`) whose text differs per browser. They carry the nonce from `config.nonce` in `web/flutter_bootstrap.js`. The build generates the nonce randomly (128 bits). It applies to the whole build and not per response, because the hosting is static. Limit: the nonce is publicly visible in `flutter_bootstrap.js`. Someone who can inject HTML could use it to inject styles, but not scripts (`script-src` has no nonce and no `unsafe-inline`). Checked locally with Chromium (Playwright): no CSP message, the app starts. Check again before every Flutter update.
- Images and requests: `api.laut.fm` (also `wss:`), `itunes.apple.com`, `*.mzstatic.com` (covers), `cdn.linefm.de` (station logos), `assets.laut.fm`. The RadioGruppe logo is bundled and needs no CSP entry.
- Audio: `*.laut.fm` (streams run through `<station>.stream.laut.fm`).
- Plus the telemetry domains, depending on the configuration.

Deliberate decisions:

- No COEP (`Cross-Origin-Embedder-Policy`). With `require-corp`, covers and logos from third-party servers would need CORP headers. Consequence: Skwasm runs single-threaded. That is not a problem for this app.
- HSTS with `preload`. The header alone does not add the domain to the preload list. Registering at hstspreload.org is a separate step and affects `linefm.de` with all subdomains. The operator of the main domain decides that.
- `interest-cohort` is missing from the Permissions-Policy because Chrome no longer knows the feature and prints a console warning for it.

### Do not rewrite the HTML (CSP hash)

`index.html` contains a small inline script (the language of the start page before the first paint). The CSP allows it only through its SHA-256 hash, which `tool/web_postbuild.dart` enters into `script-src`. Any change to the script text breaks the hash, and the browser blocks the script. So turn off the following at the host and in the CDN: HTML minify, "Auto Minify", Rocket Loader, Email Obfuscation and other HTML rewriting (Cloudflare: Speed > Optimization; Plesk/nginx: no `sub_filter` or `pagespeed` on `index.html`).

English: `index.html` carries one small inline script that the CSP allows by its SHA-256 hash (set by `tool/web_postbuild.dart`). Turn off HTML minification and any HTML rewriting at the host or CDN (Cloudflare Auto Minify, Rocket Loader, Email Obfuscation; no `sub_filter`/`pagespeed` on `index.html`), otherwise the hash no longer matches and the browser blocks the script.

## Automatic checks in CI

CI (`.github/workflows/ci.yml`) checks the hosting files in three stages. Docker images are built only there, never on the development machine.

| Job | What it checks |
|---|---|
| "Hosting config" | `tool/hosting_check.py consistency`: security headers (names and values, above all the CSP) are identical in the nginx snippet, Plesk nginx, `.htaccess` and Cloudflare `_headers`. All four use the same Cache-Control values. For about 30 sample paths, `.htaccess`, Plesk nginx and `_headers` return the same Cache-Control. It also runs `docker compose config`, `nginx -t` and `httpd -t` with pinned images (`tool/check_hosting_config.sh`). The job fails on any difference. |
| "Hosting smoke (nginx)" | Builds the image from `deploy/nginx/docker-compose.yml` with the real web build and checks it with `tool/hosting_check.py smoke`: headers exact and unique, cache per path, ETag and 304, gzip, MIME types, SPA fallback, 404 for missing files, blocked hosting and dot files, `/healthz`. |
| "Hosting smoke (traefik)" | The same behind a real Traefik (Docker provider, Compose labels from `deploy/traefik`, default certificate instead of Let's Encrypt), plus HTTP-to-HTTPS redirect. |
| "Hosting smoke (apache)" | Apache 2.4 with the rendered `.htaccess` from `deploy/plesk` (`AllowOverride All`). |

Not covered: Cloudflare Pages itself (only header consistency, deployment through `deploy-web.yml`) and a real Plesk installation. The operator checks both after setup with the `curl` commands below.

`performance.yml` measures the load time before and after: Lighthouse against an unconfigured nginx (no compression, no cache headers) and against the project container, same build, same runner. The table is in the summary of the run (job "Web measure (lighthouse)"), see [PERFORMANCE.md](performance.md).

## Checking on the real host

```bash
curl -sI https://app.linefm.de/ | grep -iE 'content-security|strict-transport|etag|cache-control'
curl -sI https://app.linefm.de/main.*.dart.wasm   # take the file names from asset-manifest.txt
curl -sI -H 'If-None-Match: <etag>' https://app.linefm.de/   # expect 304
```

## Deploy folder size and startup payload (measured)

Measured on 19.11.2026 with `flutter build web --release --wasm --no-web-resources-cdn`, postbuild before and after, locally without compression, **without** fallback fonts (these add 729 files and about 34.6 MiB: 728 fonts plus `OFL.txt`. `Roboto-Regular.ttf` is already in the 70 base files, see above):

| | before | after |
|---|---|---|
| Deploy folder (bytes) | 49,527,699 (84 files) | 33,342,939 (70 files) |
| Start in Chromium with Wasm (transferred, bytes) | 8,206,471 | 8,206,295 |
| Start in Chromium with forced dart2js fallback (bytes) | 10,604,659 | 10,604,483 |

The startup payload stays the same because the browser never loaded the removed files. The gain is in deploy time, storage and cache size. Both startup paths run after the postbuild without a 404 and without a page error, checked with Playwright in Chromium (fallback forced by setting `WebAssembly.validate` to `false`). Firefox and Safari were not checked. Their fallback uses `canvaskit/canvaskit.wasm`, and that file is kept.

After that, run [Mozilla HTTP Observatory](https://developer.mozilla.org/en-US/observatory) and SSL Labs. The target is A+ on both. The measurement on the real host happens after the first deploy. For the Observatory the workflow `observatory.yml` does this: once the repository variable `WEB_BASE_URL` is set, it scans weekly (and on demand) and fails below score 100 (A+) or on any failed single test.
