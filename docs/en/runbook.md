# Runbook

German original: [RUNBOOK.md](../operations/RUNBOOK.md).

For operating the web version at https://app.linefm.de and for publishing the app packages. Audience: LineFM Studios as operator, plus a developer who steps in later. Reporting paths for incidents: [incident.md](incident.md).

The app has no backend, no database and no accounts. There is nothing to back up or restore from a backup. Operations come down to three things: serve static web files, keep an eye on the third-party services (laut.fm, stream, cover search) and roll back releases when needed.

## What runs where

| Component | Who operates it | Effect of an outage |
|---|---|---|
| Web files at app.linefm.de | Operator (nginx, Traefik, Cloudflare Pages or Plesk) | Web version unreachable. Installed apps keep running. |
| api.laut.fm (titles, stations, history) | laut.fm | No title and cover updates. The stream keeps playing. |
| stream.laut.fm (audio) | laut.fm | No sound. The app shows an error and retries. |
| itunes.apple.com (covers) | Apple | The station logo appears instead of a cover. |
| cdn.linefm.de (station logos in the web version) | Operator | Logos are missing. |
| Telemetry (Umami, GlitchTip, Sentry, Firebase) | Depends on the setup | No statistics. The app keeps running. |
| GitHub (source code, releases, CI) | GitHub | No new releases. Versions already shipped keep running. |

The station list is fixed in the app. If a stream link changes at laut.fm, only an app update helps (see [ADR 0003](../adr/0003-station-list-fixed-in-code.md)).

## Monitoring (uptime monitor)

The workflow `.github/workflows/uptime.yml` checks the web version and `api.laut.fm` every 30 minutes. It runs only if the repository variable `WEB_BASE_URL` is set (Settings > Secrets and variables > Actions > Variables, value `https://app.linefm.de`). Without the variable it skips itself with a note.

- On a failure, the workflow creates a ticket with the label `uptime`. If an open uptime ticket already exists, it comments there instead of creating a new one.
- The operator closes the ticket by hand once the problem is fixed. The workflow closes nothing.
- GitHub notifies you through the usual channels (email, mobile app) if you watch the repository.
- Limits: GitHub does not run scheduled workflows to the minute and can delay them under high load. This is a notifier, not a service with a guarantee. If you want alerts by SMS or phone call, you need a monitoring service of your own. That is the operator's decision and is not set up.

## Deploy

The normal path is the workflow `deploy-web.yml`. It rolls out the web artifact from a GitHub release to the targets in the variable `WEB_DEPLOY_TARGETS` (`cloudflare`, `ssh`, `plesk`). The secrets setup is described in [secrets.md](secrets.md), and the server setup in the `hosting-*.md` documents.

To start it by hand, go to Actions > Deploy Web > Run workflow with the tag (form `vX.Y.Z`) and optionally the targets. The `production` target requires an approver if one is set in the environment settings.

Check after every deploy:

```bash
curl -sI https://app.linefm.de/ | head -1                          # 200
curl -sI https://app.linefm.de/radio/favoriten | head -1           # 200, the app page
curl -s  https://app.linefm.de/version.json                        # the expected version
```

## Rollback

Every release stays available in its GitHub release. The universal path is therefore: run the Deploy Web workflow again with the **tag of the last good version**. That works for all four targets. There is also a faster path for each target.

| Target | Fast rollback | Duration |
|---|---|---|
| nginx (native installation, target `ssh`) | Point the symlink `current` at the previous folder in `releases/`: `ln -sfn <alt> current.new && mv -Tf current.new current`. The workflow keeps the last five releases. | Seconds |
| Traefik with Docker Compose | Enter the previous image tag in `.env` (`WEB_IMAGE=...:<alte Version>`), then run `docker compose up -d`. This assumes that images were built with a version tag. | Minutes |
| Cloudflare Pages | In the dashboard under Workers & Pages > linefm-app > Deployments, pick an earlier deployment and choose "Rollback to this deployment". | Seconds |
| Plesk | No fast path. The document root is overwritten. Start the workflow with the old tag. If you need it faster, create a Plesk backup before every deploy. | Minutes |

After the rollback, run the check commands from above. Then create a ticket for the cause (template in [incident.md](incident.md)). When you roll back to a version that needs different header files, restore the header files from `build/hosting/` of that same version. The Content-Security-Policy is tied to the telemetry settings of the respective version.

## Recovery (disaster recovery)

There is no operator data that could be lost. User data (favorites, history, settings) lives only on the user's device. The repository is the source for everything else.

| What is gone | Recovery |
|---|---|
| Web server or hosting account | Set up a new server following `hosting-*.md`, switch DNS, start Deploy Web with the current tag. The secrets are in the operator's password manager, not in the repository. |
| Domain app.linefm.de | Restore DNS at the provider. The domain belongs to the operator. Without it, share links and deep links do not work. |
| GitHub repository | Every developer copy (`git clone`) holds the complete state with history. There is no further service that mirrors the repository. Recommendation: a second person with admin access and a clone on a machine of their own. |
| Android signing key (upload keystore) | Only in the operator's password manager. Without a backup, the Play Console may offer an upload key reset (Google's procedure, duration open). **The operator must check that the backup exists.** |
| Apple, Microsoft and Play accounts | Recovery through the respective provider. Not part of the repository. |
| Telemetry servers (Umami, GlitchTip) | Needed only if self-hosted. In that case, back up the volumes as described in `deploy/telemetry/`. Losing them costs only statistics, no functionality. |

A recovery test on a fresh server has not been run yet, because no target server has been set up so far (as of 21.11.2026). After the first setup, practice the complete path once: empty server, Deploy Web, check commands, rollback. Record the result here.

## Certificates and domain

- nginx and Traefik: Let's Encrypt renews automatically (certbot timer or certresolver). Once a quarter, check that the expiry date is in the future: `echo | openssl s_client -connect app.linefm.de:443 -servername app.linefm.de 2>/dev/null | openssl x509 -noout -enddate`.
- Cloudflare Pages: certificate is automatic.
- Domain renewal: at the operator's registrar.

## Releasing the apps

For the procedure and for verifying the signatures, see [release-verification.md](release-verification.md). Store pipelines: [stores-pipelines.md](stores-pipelines.md). Approvals: [release-checklist.md](release-checklist.md). A published app version cannot be withdrawn from the store. You publish a new, higher version with the old state, or you stop the staged rollout in the Play Console or App Store Connect (if set up that way).

## Recurring tasks

| When | What |
|---|---|
| On every uptime monitor alert | [incident.md](incident.md) |
| Monthly | Review open Dependabot change proposals, read security alerts in the Security tab |
| Quarterly | Certificate expiry, check the laut.fm interface (`flutter test tool/dev/now_playing_probe.dart`, makes real requests, duration set by `PROBE_MINUTES`), recovery exercise |
| On every Flutter update | `dart run tool/fetch_font_fallback.dart --check-sdk`, see [hosting-overview.md](hosting-overview.md) |
