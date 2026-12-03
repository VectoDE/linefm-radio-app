# Telemetry: configuration and hosting

German original: [telemetry.md](../telemetry.md).

LINEFM Radio can send statistics and crash reports. This data is not anonymous: the service technically sees the IP address, Umami derives a visitor ID from it, and Firebase works with an app instance ID. Under data protection law it therefore counts as pseudonymous. Everything is optional and replaceable. Without configuration, the app sends nothing and does not show a consent dialog either.

## How it works

| Provider | Purpose | Keys in `config/app.json` | Active when |
|---|---|---|---|
| Umami (self-hosted or cloud) | Statistics | `UMAMI_URL`, `UMAMI_WEBSITE_ID` | both set |
| GlitchTip or Sentry | Crash reports | `SENTRY_DSN`, `SENTRY_ENVIRONMENT` | DSN set |
| Firebase (Analytics + Crashlytics) | both | `FIREBASE_ENABLED` and `FIREBASE_*` | see below |

The values are baked in at build time through `--dart-define-from-file=config/app.json` and can be read in the binary. Only public IDs therefore belong in it (website ID, DSN, Firebase web config), no secrets.

Consent (GDPR/TDDDG):

- Nothing configured: no dialog, no sinks, no network call.
- Configured but not consented: sinks are not initialised, and nothing goes to the telemetry hosts. Errors are only logged locally.
- Consent given: sinks start. Withdrawal stops them immediately, empties the Umami queue and ends the Sentry SDK.

Recorded events (personal data in the sense of the GDPR, because the IP address technically travels along and Firebase uses an app instance ID, but pseudonymised: no names, no accounts, no cookies, no advertising ID): `app_start`, screen views as `/screen/<name>`, `play` (station), `stop` (station, rough listening time in classes), `shuffle`, `favorite_add`, `favorite_remove`, `share_song`, `export_favorites` (format) and `error_stream` (station). The app sends nothing more. Umami also collects language and screen size. Sentry/GlitchTip removes device name, server name, user and IP from the event (`sendDefaultPii: false`, no tracing, no screenshots).

**The IP address is transmitted anyway.** Every HTTPS request to Umami or GlitchTip technically contains the device's IP address, otherwise no connection would come about. What the server does with it depends on its configuration. According to the vendor, Umami does not store the IP, but derives a visitor ID from it with a rotating salt. With GlitchTip and Sentry, the IP can appear in the server log and in the logs of a reverse proxy. If you do not want to process it, switch off the access log for the ingest path in the proxy and disable IP storage in GlitchTip. The privacy policy (section 11) and the consent text in the app (`lib/l10n/app_de.arb`) name the transmission of the IP address.

The privacy policy and consent text must match the enabled providers. This is a technical preliminary check, not legal advice; please agree it with a lawyer.

## Self-hosting with Docker Compose

Directory `deploy/telemetry/`. Prerequisite: Docker with Compose v2.24 or newer.

```bash
cd deploy/telemetry
cp .env.example .env
# vier Zufallswerte eintragen:
#   openssl rand -hex 32   (je einmal für DB-Passwoerter, App-Secret, Secret-Key)
docker compose up -d
```

Afterwards reachable locally (only `127.0.0.1`, not from outside):

- Umami: <http://localhost:3000>. First sign-in `admin` / `umami`. **Change the default password immediately**, before Umami is reachable from the network (Settings > Profile > Password). The Compose file therefore binds the port only to `127.0.0.1` and carries a warning note. Then create a website under Settings > Websites; `UMAMI_WEBSITE_ID` is the ID shown.
- GlitchTip: <http://localhost:8000>. Registration is **off** (`GLITCHTIP_ENABLE_USER_REGISTRATION=false`) so that not everyone can create an account on a publicly reachable instance. The first account is created on the command line: `docker compose exec glitchtip ./manage.py createsuperuser`. Then create an organisation and a project (platform Flutter); the DSN is in the project settings. Create further accounts by invitation, which does not need open registration.

Safe defaults:

- No secrets in the Compose file. If a required value is missing in `.env`, `docker compose` aborts with a message. `.env` is in `.gitignore`.
- Databases and Valkey sit only in internal networks without a published port.
- Web ports are bound to `127.0.0.1`. Public access goes only through a reverse proxy with TLS.
- Images are pinned by digest; `no-new-privileges` is set and all Linux capabilities are dropped (`cap_drop: ALL`). Postgres and Valkey get back only `CHOWN`, `DAC_OVERRIDE`, `FOWNER`, `SETGID` and `SETUID` so that they can drop their privileges at startup. Umami sends no telemetry of its own (`DISABLE_TELEMETRY`).
- The capability drop was written without Docker and has not been started yet. If a container does not start, first read `docker compose logs <service>` and add the missing capability with `cap_add` in `compose.yml` for exactly that service.

### Running behind Traefik

```bash
# in .env: UMAMI_HOST, GLITCHTIP_HOST, GLITCHTIP_DOMAIN=https://<host>,
#          TRAEFIK_NETWORK, TRAEFIK_ENTRYPOINT, TRAEFIK_CERT_RESOLVER,
#          TELEMETRY_ADMIN_SOURCES (CIDR-Liste der Admin-Zugänge)
docker compose -f compose.yml -f compose.traefik.yml up -d
```

The override removes the local ports and attaches Umami and GlitchTip to the existing Traefik network. The proxy must know the names of the network, the entrypoint and the cert resolver.

After that, only the intake endpoints that the app uses are publicly reachable: Umami `POST /api/send`, GlitchTip `/api/<id>/envelope/` and `/api/<id>/store/`. Traefik lets all other paths (sign-in, dashboards, API) through only from `TELEMETRY_ADMIN_SOURCES`, otherwise `403`.

Mandatory order: first start with `compose.yml` only, sign in through `http://127.0.0.1:3000` and change the Umami default password, and only then switch on the override. Check from outside the admin networks: `curl -s -o /dev/null -w '%{http_code}' https://<UMAMI_HOST>/login` must return `403`.

Behind nginx, instead set `proxy_pass http://127.0.0.1:3000;` or `:8000` with `proxy_set_header Host $host;` and `X-Forwarded-Proto $scheme`, and set `GLITCHTIP_DOMAIN` to the public HTTPS URL.

### Web build (CORS)

The web app sends to `{UMAMI_URL}/api/send` and to GlitchTip. Both must allow requests from `https://app.linefm.de`. Umami allows this for `/api/send` by default; for GlitchTip, the ingest endpoint also has open CORS. Check in operation: the browser console of the web app shows no CORS errors.

### Updates

1. Find the new digest (registry page of the image or `docker buildx imagetools inspect <image>:<tag>`).
2. Enter it in `compose.yml`, then `docker compose pull && docker compose up -d`.
3. Back up the volumes `umami-db` and `glitchtip-db` first (`docker compose exec umami-db pg_dump -U umami umami > umami.sql`).

## App configuration

`config/app.yaml` (not checked in, template `config/app.example.yaml`, build values from it with `dart run tool/check_config.dart --defines config/app.json`):

```yaml
UMAMI_URL: https://statistik.example.org
UMAMI_WEBSITE_ID: "00000000-0000-0000-0000-000000000000"
SENTRY_DSN: https://key@fehler.example.org/1
SENTRY_ENVIRONMENT: prod
```

Build with `flutter build <target> --dart-define-from-file=config/app.json`. In CI, the workflow writes the file from secrets or variables.

Note on Umami: native platforms send the user agent `LINEFM-Radio/<version> (<os>)`. Umami filters known bot identifiers; if events do not arrive, check the dashboard and the server log. Browsers set the user agent themselves.

## Firebase (optional, separate)

Standard builds contain no Firebase code. The package `packages/linefm_firebase` is not in `pubspec.yaml` and is only activated when needed (Android, iOS, macOS, web; not Windows/Linux):

```bash
dart run tool/enable_firebase.dart            # Paket hinzufügen, Hook ersetzen
dart run tool/enable_firebase.dart --merge-config   # CI: FIREBASE_CONFIG_JSON einmischen
dart run tool/enable_firebase.dart --disable  # zurück zum Stub
```

Required values in `config/app.json`: `FIREBASE_ENABLED=true`, `FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_APP_ID_ANDROID|IOS|MACOS|WEB`. Neither `google-services.json` nor `GoogleService-Info.plist` is needed. `FIREBASE_CONFIG_JSON` is a JSON object with these keys. Activation changes `pubspec.yaml`, `pubspec.lock` and `firebase_hook.dart`; do not commit these changes.
