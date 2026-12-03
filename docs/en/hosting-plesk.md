# Hosting on Plesk

German original: [hosting-plesk.md](../hosting-plesk.md).

Overview and cache rules: [hosting-overview.md](hosting-overview.md).

Test status: CI checks the directives for syntax (`nginx -t` in a server block, `httpd -t`), compares headers and cache rules with the other targets, and starts the `.htaccess` in a real Apache 2.4 with `AllowOverride All` (job "Hosting smoke (apache)"). They are not yet tested on a real Plesk installation. After setup, please check with the `curl` commands below. Plesk versions differ in the configurations they generate.

## Which variant?

In Plesk under Websites & Domains > `app.linefm.de` > Apache & nginx Settings:

| Setting in Plesk | File used |
|---|---|
| "Proxy mode" off (Apache only) | `.htaccess` (lies in `build/web` after the postbuild) |
| Proxy mode on and "Smart static files processing" **off** | `.htaccess` for Apache |
| Plain nginx (Plesk variant without Apache) or static files through nginx | `nginx-additional.conf` in "Additional nginx directives" |

Use only **one** of the two header sources. Otherwise the headers are duplicated. For the nginx variant, run the postbuild with `--targets cloudflare`, so no `.htaccess` ends up in the upload. (Deleting the `.htaccess` from the upload also works.)

## Setup (one-time)

1. Create the domain `app.linefm.de`, document root for example `httpdocs`.
2. SSL/TLS certificates: enable Let's Encrypt (no wildcard needed). Turn on "Permanent SEO-safe 301 redirect from HTTP to HTTPS".
3. Hosting & DNS > Apache & nginx Settings: disable "Smart static files processing". Otherwise nginx serves static files without the headers.
4. For the nginx variant, paste the content of `deploy/plesk/nginx-additional.conf` (rendered: `build/hosting/plesk/nginx-additional.conf`) into "Additional nginx directives" and save. Plesk checks the syntax and rejects errors.
5. Disable PHP for the domain (not needed).

## Deploy

Upload the content of `build/web/` to the document root by SFTP or SSH (`rsync -a --delete build/web/ user@host:httpdocs/`). The `.htaccess` file must be uploaded too (hidden file).

With the Plesk Git extension, create a repository with the finished `build/web` content (for example branch `web-release`, filled by the workflow) and choose the target "Document root" under Git in Plesk. Plesk pulls by webhook or by hand.

For automatic deploys over SSH (`deploy-web.yml`, target `plesk`), the workflow syncs `build/web` into the document root with `rsync` over SSH. Nothing is deleted in `.well-known/` and `cgi-bin/` (Plesk stores ACME files there, for example). The own files `security.txt`, `assetlinks.json` and `apple-app-site-association` are transferred by a second `rsync` run without `--delete`, so they stay current. The `.htaccess` from the upload is delivered along. This requires a Plesk subscription with SSH access and key login (Plesk > Websites & Domains > Webspace access, enable shell, enter the public key under "SSH keys"). The operator enters the secrets `PLESK_SSH_HOST`, `PLESK_SSH_USER`, `PLESK_SSH_KEY`, `PLESK_SSH_KNOWN_HOSTS` and the variable `PLESK_DOCROOT` (for example `httpdocs`), and adds `plesk` to `WEB_DEPLOY_TARGETS` ([secrets.md](secrets.md)). Password login over SFTP is deliberately not supported. If you only have SFTP, use the Git extension or upload by hand.

## Compression and Brotli

Both variants also compress `application/octet-stream` and fonts, so that `assets/NOTICES` and `AssetManifest.bin` do not go out uncompressed. On Plesk, Brotli works only if the server brings `mod_brotli` (Apache) or `ngx_brotli` (nginx). Plesk ships neither by default. If the module is missing, gzip stays active. Check with `curl -sI -H 'Accept-Encoding: br' https://app.linefm.de/ | grep -i content-encoding`. The build also puts precompressed `.gz` and `.br` files next to the originals. Plesk nginx uses them only once `gzip_static on;` (or, with ngx_brotli, `brotli_static on;`) is active in `nginx-additional.conf`. The line is there as a comment, because not every Plesk installation brings the module `http_gzip_static` (the check is next to it). Apache alone does not use the files and keeps compressing itself.

## What the files do

- `.htaccess`: security headers (`mod_headers`), cache rules, `AddType application/wasm`, ETag (`FileETag MTime Size`), Deflate, SPA fallback through `mod_rewrite`. Missing files with an extension and missing legal-text subpages return 404.
- `nginx-additional.conf`: the same for nginx. The cache rules run through a variable (`$linefm_cache`), so all `add_header` directives sit at server level and are inherited by Plesk's locations.

## Checking

```bash
curl -sI https://app.linefm.de/ | grep -iE 'content-security|etag|cache-control'
curl -sI https://app.linefm.de/main.<hash>.dart.wasm | grep -iE 'content-type|cache-control'   # application/wasm, immutable
curl -sI https://app.linefm.de/legal-notice/ | head -1      # 200
curl -sI https://app.linefm.de/radio/favoriten | head -1 # 200 (SPA)
curl -sI https://app.linefm.de/gibtsnicht.js | head -1   # 404
```

If a header is missing: Plesk shows a preview of the generated configuration under Apache & nginx Settings. Check whether a Plesk-own `location` with its own `add_header` or `expires` gets in the way.
