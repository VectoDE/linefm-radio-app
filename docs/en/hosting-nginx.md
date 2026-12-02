# Hosting on Ubuntu/Debian with nginx

German original: [hosting-nginx.md](../hosting-nginx.md).

For your own server with natively installed nginx. Overview and cache rules: [hosting-overview.md](hosting-overview.md).

## Files

| File in the repo | Target on the server |
|---|---|
| `deploy/nginx/linefm-app.conf` | `/etc/nginx/sites-available/linefm-app.conf` (symlink into `sites-enabled/`) |
| `build/hosting/nginx/snippets/linefm-headers.conf` | `/etc/nginx/snippets/linefm-headers.conf` |
| `build/hosting/nginx/snippets/linefm-locations.conf` | `/etc/nginx/snippets/linefm-locations.conf` |
| `build/web/` | `/var/www/linefm-app/releases/<version>/` |

The snippets come from `build/hosting/` (after the postbuild), not from `deploy/`. Only there are `__CSP_CONNECT_EXTRA__`, `__CSP_SCRIPT_EXTRA__`, `__CSP_IMG_EXTRA__` and `__CSP_FRAME_EXTRA__` replaced (telemetry domains; `https://www.gstatic.com` is always in `script-src`, for Google Cast, which loads only after consent; Google Tag sources only with `GTM_ID` or `GA4_MEASUREMENT_ID`, otherwise empty).

## Setup (one-time)

1. Install nginx and certbot: `sudo apt install nginx certbot`.
2. Create the folders: `sudo mkdir -p /var/www/linefm-app/releases /var/www/certbot`.
3. Get a certificate. Before the first start, comment out the `listen 443` block in `linefm-app.conf`, then run:
   `sudo certbot certonly --webroot -w /var/www/certbot -d app.linefm.de`
   Then enable the block again. Renewal runs through the certbot timer.
4. Install the configuration (table above), then `sudo nginx -t && sudo systemctl reload nginx`.

## Deploy and rollback

```bash
# locally after build + postbuild
V=$(date +%Y%m%d-%H%M%S)
rsync -a --delete build/web/ deploy@server:/var/www/linefm-app/releases/$V/
rsync -a build/hosting/nginx/snippets/ deploy@server:/tmp/linefm-snippets/   # only if the headers changed
ssh deploy@server "ln -sfn /var/www/linefm-app/releases/$V /var/www/linefm-app/current.new && mv -Tf /var/www/linefm-app/current.new /var/www/linefm-app/current"
```

`mv -T` swaps the symlink in one step, so the site is never half rolled out. **Rollback:** point the symlink `current` at the previous folder. Clean up old releases with `ls -t releases | tail -n +6 | xargs -I{} rm -rf releases/{}`. If the headers changed, copy the snippets to `/etc/nginx/snippets/`, then run `nginx -t` and `reload`.

The GitHub workflow `deploy-web.yml` performs exactly these steps over SSH (target `ssh`, environment `production`). For this, the operator enters the secrets `DEPLOY_SSH_KEY`, `DEPLOY_HOST`, `DEPLOY_USER`, `DEPLOY_KNOWN_HOSTS` and the variable `DEPLOY_PATH`, and optionally `DEPLOY_PORT` and `DEPLOY_RELOAD_COMMAND` (for example `sudo systemctl reload nginx`). The workflow puts the header snippets under `$DEPLOY_PATH/hosting/`. When they change, they must be copied by hand to `/etc/nginx/snippets/`. Details in [secrets.md](secrets.md).

## OCSP stapling (deliberately off)

`linefm-app.conf` sets `ssl_stapling off`. Let's Encrypt shut down its OCSP services in 2025 and relies on certificate revocation lists (CRL). For certificates without an OCSP address, `ssl_stapling on` has no effect and only produces warnings in the log. Turn stapling on only if the certificate authority of your own certificate still offers OCSP (the lines for it are in the file as a comment). Please check against the current Let's Encrypt announcement before rolling out.

## Precompressed files

`tool/web_postbuild.dart` puts a `.gz` version (gzip 9) next to every compressible file of 1 KB or more and, if `node` is available during the build, a `.br` version (Brotli 11). `linefm-locations.conf` turns on `gzip_static on`; nginx then serves the ready-made `.gz` file instead of compressing at level 5 on every request. The module `http_gzip_static` is part of the official nginx images and the Debian/Ubuntu packages; check with `nginx -V 2>&1 | grep -o http_gzip_static_module`. nginx uses the `.br` files only with ngx_brotli (`brotli_static on`, see below). If you serve only Cloudflare Pages, build with `--no-precompress`.

## Brotli (optional)

With the module `libnginx-mod-http-brotli-filter` (Debian/Ubuntu package; for `.br` files also `libnginx-mod-http-brotli-static` and `brotli_static on;`), add the following to `linefm-locations.conf` below `gzip_types`. The type list must contain the same types as `gzip_types`, above all `application/octet-stream` (NOTICES, AssetManifest.bin) and fonts:

```nginx
brotli on;
brotli_comp_level 5;
brotli_types text/plain text/css text/xml application/xml application/json application/javascript text/javascript application/manifest+json application/wasm image/svg+xml application/octet-stream font/otf font/ttf application/vnd.ms-fontobject;
```

## nginx as a container (without Traefik)

`deploy/nginx/docker-compose.yml` starts the same container as the Traefik variant (`deploy/traefik/Dockerfile`, same snippets), but publishes port 8080 only on `127.0.0.1`. TLS is handled by an upstream proxy that forwards to `127.0.0.1:8080`. Build and start in the folder `deploy/nginx` after the postbuild: `docker compose up -d --build`. `WEB_BIND`, `WEB_PORT` and `WEB_IMAGE` change the address, port and image tag. CI checks it with `docker compose config`.

## Traefik in front of this nginx

See [hosting-traefik.md](hosting-traefik.md), section "Traefik in front of native nginx".

## Checking

CI checks the syntax of `linefm-app.conf` with its snippets using `nginx -t` in the pinned nginx image (job "Hosting config", script `tool/check_hosting_config.sh`, with a throwaway certificate). This proves the syntax, not the behavior on the server. On the server, run `nginx -t` before every reload.

```bash
sudo nginx -t
curl -sI https://app.linefm.de/ | grep -iE 'content-security|etag|cache-control'
curl -sI https://app.linefm.de/legal-notice/ | head -1      # 200
curl -sI https://app.linefm.de/gibtsnicht.js | head -1   # 404
curl -sI https://app.linefm.de/radio/favoriten | head -1 # 200 (SPA)
```
