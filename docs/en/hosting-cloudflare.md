# Hosting on Cloudflare Pages

German original: [hosting-cloudflare.md](../hosting-cloudflare.md).

Overview and cache rules: [hosting-overview.md](hosting-overview.md).

## Files

The postbuild puts `_headers` and `_redirects` into `build/web` (from `deploy/cloudflare/`). Pages reads them at deploy time and does not serve them. `deploy/cloudflare/wrangler.toml` holds the project name and the output folder.

- `_headers`: security headers for all paths (`/*`) and Cache-Control per path group, following the cache strategy. Cache-Control is deliberately set only in the path rules, because Pages merges the headers of several matching rules.
- `_redirects`: contains no SPA rule, only the 301 redirects from the old paths `/impressum/` and `/datenschutz/` to `/legal-notice/` and `/privacy/`. Without a `404.html`, Pages switches to SPA mode on its own and serves `index.html` for unknown paths. Pages would reject the rule `/* /index.html 200` as an infinite loop. Existing files, including `/legal-notice/` and `/privacy/`, take precedence.
- Pages sets ETags itself.
- `/.htaccess` does not belong on Pages: Pages serves every file in the output folder. Run the postbuild with `--targets cloudflare` (this creates only `_headers` and `_redirects`) or delete `build/web/.htaccess` before the upload.
- `assets/*` is handled in `_headers` per subfolder (`assets/assets`, `fonts`, `packages`, `shaders`). Pages merges matching rules, and `AssetManifest.*`, `FontManifest.json` and `NOTICES` must stay `no-cache`.

## One-time setup (operator)

1. In the Cloudflare dashboard, create a Pages project `linefm-app` under Workers & Pages (Direct Upload).
2. Add the custom domain `app.linefm.de` under "Custom domains". If `linefm.de` is hosted at Cloudflare, Cloudflare creates the CNAME itself. Otherwise, set a CNAME to `linefm-app.pages.dev` at your DNS provider.
3. Create an API token with the permission "Cloudflare Pages: Edit". Enter the GitHub secrets `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID` and the variable `CLOUDFLARE_PAGES_PROJECT` (`linefm-app`), and add `cloudflare` to the variable `WEB_DEPLOY_TARGETS`. Then `deploy-web.yml` rolls out on every release (environment `production`, see [secrets.md](secrets.md)).

## Manual deploy

```bash
# in the repo root, after build + postbuild (dart run tool/web_postbuild.dart build/web --targets cloudflare)
npx wrangler pages deploy build/web --project-name linefm-app
```

Rollback: in the dashboard under Deployments, pick an earlier deployment and choose "Rollback to this deployment".

## Check locally

```bash
npx wrangler pages dev build/web
curl -sI http://localhost:8788/ | grep -iE 'content-security|cache-control'
```

## Consistency with the other targets

`_headers` carries the same security headers as nginx and `.htaccess` (same CSP, same Cache-Control values, also for `/.well-known/*`). CI compares them on every change (`tool/hosting_check.py consistency`, job "Hosting config"). If a value differs, CI fails. CI does not start Pages itself. `deploy-web.yml` (target `cloudflare`) handles the rollout once the operator has set the secrets.

## Limits

- Missing paths under `/legal-notice/` and `/privacy/` return the app instead of a 404 in SPA mode. Pages cannot set single paths to 404 while SPA mode is active. This affects only mistyped addresses.
- A missing file with an extension also returns the app. This has no effect in browsers, because the app loads its files only through the hashed names.
- `_headers` allows at most 100 rules of 2000 characters each. The CSP is well below that. If many telemetry domains are added, check the length.
- Pages decides on compression itself (Brotli/gzip). It cannot be configured.
