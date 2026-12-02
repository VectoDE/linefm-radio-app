# Hosting with Traefik and Docker Compose

German original: [hosting-traefik.md](../hosting-traefik.md).

For servers that already run Traefik (v3) with the Docker provider and a Let's Encrypt resolver. Overview: [hosting-overview.md](hosting-overview.md).

## Setup

An nginx container (`nginxinc/nginx-unprivileged`, version and SHA-256 digest pinned) serves the web files. Traefik terminates TLS and forwards to port 8080 of the container. Cache rules and security headers come only from the container, from the same snippets as native nginx. The container runs read-only, without Linux capabilities and with `no-new-privileges`.

## Start

```bash
# in the repo root
flutter build web --release --wasm --no-web-resources-cdn --dart-define-from-file=config/app.json --base-href /
dart run tool/web_postbuild.dart build/web

cd deploy/traefik
cp .env.example .env     # adjust host, network and resolver names
docker compose up -d --build
```

`.env` holds only names, no credentials:

| Variable | Meaning | Default |
|---|---|---|
| `APP_HOST` | Domain | `app.linefm.de` |
| `TRAEFIK_NETWORK` | External Docker network of Traefik | `traefik` |
| `TRAEFIK_ENTRYPOINT_SECURE` / `_HTTP` | Entrypoints | `websecure` / `web` |
| `TRAEFIK_CERTRESOLVER` | Name of the certresolver in the Traefik configuration | `letsencrypt` |
| `WEB_IMAGE` | Image name, for example `ghcr.io/vectode/linefm-radio-app-web:X.Y.Z` | `linefm-app-web:local` |

Traefik should share only the network `TRAEFIK_NETWORK` with the container. The HTTP router redirects to HTTPS with `redirectscheme`. If you already do this globally in Traefik, delete the labels `linefm-app-http` and `linefm-https`.

## TLS options

The router refers to the TLS option `linefm@file` (minimum version TLS 1.2,
`sniStrict`, cipher list after Mozilla "intermediate", guideline 6.0, retrieved on 27.11.2026). The option comes from
`deploy/traefik/linefm-tls.dynamic.yml` and must be copied once into the directory
of the file provider of your existing Traefik instance:

```bash
# path from providers.file.directory in the Traefik configuration
sudo cp deploy/traefik/linefm-tls.dynamic.yml /etc/traefik/dynamic/
```

Traefik loads the file without a restart if `providers.file.watch` is active.
If the option is missing, Traefik logs `unknown TLS options: linefm@file` and
uses the default options. If your file provider has a different name, adjust `TRAEFIK_TLS_OPTIONS`
in `.env`. To check: `openssl s_client -connect app.linefm.de:443 -tls1_1`
must fail, and so must `-servername` with a foreign name.

## Update and rollback

Make a new build, then run `docker compose up -d --build`. For rollbacks, build images with a version tag (`WEB_IMAGE=...:1.0.1`) and enter the old tag again.

To update the base image, fetch the new digest (`docker buildx imagetools inspect nginxinc/nginx-unprivileged:1.31-alpine`), replace it in `deploy/traefik/Dockerfile`, and rebuild. Dependabot can handle this for Dockerfiles.

## Compression

nginx compresses with gzip. The label `linefm-compress` (Traefik middleware) stays active, but Traefik does not touch responses that are already encoded. If you want Brotli, use the Brotli module in the image, or turn off gzip in `linefm-locations.conf` and let Traefik compress. Traefik v3 can also do Brotli and zstd in the compress middleware. The nginx type list contains `application/octet-stream` and fonts, so that `NOTICES` and `AssetManifest.bin` are compressed too. Afterwards, check ETag and `Vary: Accept-Encoding` with `curl -sI -H 'Accept-Encoding: br'`.

## Traefik in front of native nginx

If the site runs natively (see [hosting-nginx.md](hosting-nginx.md)), Traefik can sit in front of it:

1. In the nginx configuration, add a plain-text server on `listen 127.0.0.1:8080;` that uses the same `root` and `include snippets/linefm-locations.conf;`.
2. Put `deploy/traefik/traefik-native-nginx.dynamic.yml` into the directory of the file provider. Adjust router, resolver and target URL (`host.docker.internal:8080` or the Docker gateway IP).

Traefik then manages the TLS certificates, and nginx needs none.

## Checking

CI starts this Compose file with a real Traefik and the real web build (job "Hosting smoke (traefik)", override `tool/hosting/traefik-smoke.yml` without a Let's Encrypt resolver) and checks headers, caching, ETag, SPA fallback and the redirect to HTTPS. On the server itself:

```bash
docker compose ps                       # web: healthy
curl -sI https://app.linefm.de/ | grep -iE 'content-security|etag|cache-control'
```
