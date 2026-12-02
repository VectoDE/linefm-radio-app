# Secrets and variables

German original: [secrets.md](../secrets.md).

Complete list of all GitHub secrets and variables that the automated workflows read. Without an entry, the affected step is skipped cleanly, and the job summary then names the missing name (never the value). The workflows themselves are described in [stores-pipelines.md](stores-pipelines.md), and the step-by-step account setup in [setup-guide.md](setup-guide.md).

## How to enter something

- A secret (confidential, not readable afterwards): Repository > Settings > Secrets and variables > Actions > "Secrets" tab > "New repository secret". Copy the name exactly.
- A variable (not confidential, readable): same place, "Variables" tab > "New repository variable".
- The environment `production`: Repository > Settings > Environments > "New environment" > `production`. Enter "Required reviewers" there, and every web deploy then waits for your approval. Secrets for the web deploy may sit either in the repository or in this environment.
- Values that come from files (keys, certificates) are entered as Base64: `base64 -w0 datei` (Linux, macOS) or `[Convert]::ToBase64String([IO.File]::ReadAllBytes("datei"))` (PowerShell).
- Who creates it: the "Who" column says **LineFM Studios** (account holder, obtains the value) or **Developer** (can set it from repo details). Entries are always made by a person with write access to the repo settings. Passwords and keys never go into chat, email or tickets.

## Google Play

| Name | Type | Value / source | Who | Where to get it |
|---|---|---|---|---|
| `PLAY_SERVICE_ACCOUNT_JSON` | Secret | Full content of the service account's JSON key file | LineFM Studios | Setup guide 2.4 (Google Cloud Console, invite the service account in the Play Console) |
| `ANDROID_KEYSTORE_BASE64` | Secret | `upload-keystore.jks` as Base64 | LineFM Studios | `packaging/android/SIGNING.md` |
| `ANDROID_KEYSTORE_PASSWORD` | Secret | Store password | LineFM Studios | as above |
| `ANDROID_KEY_ALIAS` | Secret | e.g. `upload` | LineFM Studios | as above |
| `ANDROID_KEY_PASSWORD` | Secret | Key password | LineFM Studios | as above |
| `BUILD_NUMBER_OFFSET` | Variable, optional | Number added to the run number (`versionCode`). Default 100 | Developer | only raise it if Play demands a higher `versionCode` |

The upload needs a **signed** AAB. If the upload key is missing in the release build, `store-google.yml` aborts with a clear message.

## Microsoft Store

Values from the Partner Center: Account settings > Users > Azure AD application (tenant ID, client ID, client secret) and the app's product identity.

| Name | Type | Value / source | Who |
|---|---|---|---|
| `MS_STORE_TENANT_ID` | Secret | Azure AD directory / tenant ID | LineFM Studios |
| `MS_STORE_SELLER_ID` | Secret | Seller ID from the Partner Center (Account settings > Organization profile > Legal info) | LineFM Studios |
| `MS_STORE_CLIENT_ID` | Secret | Application (client) ID of the Azure AD app with the "Manager" role | LineFM Studios |
| `MS_STORE_CLIENT_SECRET` | Secret | Client secret of this app | LineFM Studios |
| `MS_STORE_PRODUCT_ID` | Variable | Store product ID of the app (12 characters, e.g. `9NXXXXXXXXXX`) | LineFM Studios |
| `MS_STORE_IDENTITY_NAME` | Variable | `Package/Identity/Name` | LineFM Studios |
| `MS_STORE_PUBLISHER` | Variable | `Package/Identity/Publisher` (`CN=...`) | LineFM Studios |
| `MS_STORE_PUBLISHER_DISPLAY_NAME` | Variable | `Package/Properties/PublisherDisplayName` | LineFM Studios |
| `WINDOWS_CERT_PFX_BASE64` | Secret, optional | Code-signing certificate for the GitHub installer (not for the store) | LineFM Studios |
| `WINDOWS_CERT_PASSWORD` | Secret, optional | Password for it | LineFM Studios |

The store needs no signature of its own; Microsoft signs it.

## Snap Store

| Name | Type | Value / source | Who |
|---|---|---|---|
| `SNAPCRAFT_STORE_CREDENTIALS` | Secret | Output of `snapcraft export-login --snaps linefm-radio --channels edge,beta,candidate --acls package_upload,package_release -` (credentials with an expiry date, repeat when they expire) | LineFM Studios |

## Flathub

No secrets. `flathub-prep.yml` only fills in the manifest and stores it as an artifact. Submission is done by hand, see [packaging/flathub/README.md](../../packaging/flathub/README.md).

## Apple (off by default)

Everything sits behind the variable `APPLE_PUBLISHING_ENABLED`. As long as it is not `true`, `store-apple.yml` and the signing and notarisation steps in `build.yml` do not run.

| Name | Type | Value / source | Who |
|---|---|---|---|
| `APPLE_PUBLISHING_ENABLED` | Variable | `true`, only once everything else is in place | LineFM Studios |
| `APPLE_TEAM_ID` | Secret | 10-character team ID (Account > Membership) | LineFM Studios |
| `APP_STORE_CONNECT_API_KEY_ID` | Secret | Key ID of the App Store Connect API key | LineFM Studios |
| `APP_STORE_CONNECT_API_KEY_ISSUER_ID` | Secret | Issuer ID (Users and Access > Integrations) | LineFM Studios |
| `APP_STORE_CONNECT_API_KEY_P8` | Secret | Content of the `.p8` file (text, not Base64) | LineFM Studios |
| `APPLE_DISTRIBUTION_CERT_P12_BASE64` | Secret | "Apple Distribution" certificate with private key as `.p12`, Base64 | LineFM Studios |
| `APPLE_DISTRIBUTION_CERT_PASSWORD` | Secret | Password of the `.p12` | LineFM Studios |
| `APPLE_MAC_INSTALLER_CERT_P12_BASE64` | Secret | "Mac Installer Distribution" certificate (`.p12`, Base64), only for the Mac App Store package | LineFM Studios |
| `APPLE_MAC_INSTALLER_CERT_PASSWORD` | Secret | Password for it | LineFM Studios |
| `APPLE_IOS_PROVISIONING_PROFILES_BASE64` | Secret | App Store profiles for `de.linefm.app` **and** `de.linefm.app.widget`, one line of Base64 per profile | LineFM Studios |
| `APPLE_MACOS_PROVISIONING_PROFILE_BASE64` | Secret | Mac App Store profile for `de.linefm.app` (`.provisionprofile`, Base64) | LineFM Studios |
| `APPLE_DEVELOPER_ID_CERT_P12_BASE64` | Secret | "Developer ID Application" certificate for the signed DMG outside the store | LineFM Studios |
| `APPLE_DEVELOPER_ID_CERT_PASSWORD` | Secret | Password for it | LineFM Studios |

The macOS gate in `build.yml` (Developer ID + notarisation) uses `APPLE_TEAM_ID`, the two `APPLE_DEVELOPER_ID_*` secrets and the three `APP_STORE_CONNECT_*` secrets. The store pipeline `store-apple.yml` uses the `APPLE_DISTRIBUTION_*`, `APPLE_MAC_INSTALLER_*`, profile and `APP_STORE_CONNECT_*` secrets.

## Web deploy

Triggers are a release tag (final versions only) or a manual start of `deploy-web.yml`. The variable `WEB_DEPLOY_TARGETS` (or the input `targets`) decides which targets run.

| Name | Type | Value / source | Who |
|---|---|---|---|
| `WEB_DEPLOY_TARGETS` | Variable | Comma-separated: `cloudflare`, `ssh`, `plesk`. Empty = nothing is rolled out | LineFM Studios |

**Cloudflare Pages** ([hosting-cloudflare.md](../hosting-cloudflare.md)):

| Name | Type | Value / source | Who |
|---|---|---|---|
| `CLOUDFLARE_API_TOKEN` | Secret | API token with the permission "Cloudflare Pages: Edit" (Dashboard > My Profile > API Tokens) | LineFM Studios |
| `CLOUDFLARE_ACCOUNT_ID` | Secret | Account ID (Dashboard, right column of the overview) | LineFM Studios |
| `CLOUDFLARE_PAGES_PROJECT` | Variable | Project name, `linefm-app` (see `deploy/cloudflare/wrangler.toml`) | Developer |

**Own server with nginx or Traefik** ([hosting-nginx.md](../hosting-nginx.md), [hosting-traefik.md](../hosting-traefik.md)):

| Name | Type | Value / source | Who |
|---|---|---|---|
| `DEPLOY_HOST` | Secret | Hostname or IP of the server | LineFM Studios |
| `DEPLOY_USER` | Secret | SSH user (a dedicated deploy user without root, with write access to `DEPLOY_PATH`) | LineFM Studios |
| `DEPLOY_SSH_KEY` | Secret | Private key (OpenSSH, without passphrase), generated only for this purpose: `ssh-keygen -t ed25519 -f deploy_key -C linefm-deploy`. Add the public part to the user's `~/.ssh/authorized_keys` | LineFM Studios |
| `DEPLOY_KNOWN_HOSTS` | Secret | Host key of the server: run `ssh-keyscan -t ed25519 <host>` once, compare the fingerprint with the server (`ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub` there) and enter the line. The pipeline checks strictly against it; there is no `StrictHostKeyChecking=no` | LineFM Studios |
| `DEPLOY_PATH` | Variable | Absolute target folder, e.g. `/var/www/linefm-app` (with `releases/`, `current`, `hosting/` below it) | Developer |
| `DEPLOY_PORT` | Variable, optional | SSH port, default 22 | Developer |
| `DEPLOY_RELOAD_COMMAND` | Variable, optional | Command that runs on the server after switching over, e.g. `sudo systemctl reload nginx` or, for Traefik, `cd /opt/linefm && docker compose up -d --build`. It must run without a password prompt (sudoers entry) | Developer |

**Plesk over SSH** ([hosting-plesk.md](../hosting-plesk.md)): a Plesk subscription with SSH access (shell "/bin/bash (chrooted)" or without chroot) and key login.

| Name | Type | Value / source | Who |
|---|---|---|---|
| `PLESK_SSH_HOST` | Secret | Plesk server | LineFM Studios |
| `PLESK_SSH_USER` | Secret | System user of the subscription | LineFM Studios |
| `PLESK_SSH_KEY` | Secret | Private key, as for `DEPLOY_SSH_KEY` | LineFM Studios |
| `PLESK_SSH_KNOWN_HOSTS` | Secret | Host key as for `DEPLOY_KNOWN_HOSTS` | LineFM Studios |
| `PLESK_DOCROOT` | Variable | Document root relative to the user's home or absolute, e.g. `httpdocs` | Developer |
| `PLESK_SSH_PORT` | Variable, optional | SSH port, default 22 | Developer |

## App configuration (public values only)

CI writes these variables to `config/app.json`. They end up in the finished program and are publicly readable, so use variables only, not secrets.

| Name | Type | Meaning |
|---|---|---|
| `WEB_BASE_URL` | Variable | `https://app.linefm.de` |
| `UMAMI_URL`, `UMAMI_WEBSITE_ID` | Variable | Umami (optional), see [telemetry.md](telemetry.md) |
| `SENTRY_DSN`, `SENTRY_ENVIRONMENT` | Variable | Sentry/GlitchTip (optional) |
| `GSC_VERIFICATION` | Variable | Search Console verification code (optional), the content of the meta tag from "HTML tag"; the web postbuild inserts it as `google-site-verification`, and without a value the tag is omitted |
| `GTM_ID` | Variable, optional | Google Tag Manager container, form `GTM-XXXXXXX` (tagmanager.google.com). Web only, loaded only after consent. Without a value Google is completely off and the CSP stays strict |
| `PAGESPEED_API_KEY` | Secret, optional | PageSpeed Insights API key for the web quality gate in `pages.yml` (free, console.cloud.google.com, restrict the key to the PageSpeed Insights API). Without it the gate uses Lighthouse on the runner |
| `GA4_MEASUREMENT_ID` | Variable, optional | GA4 measurement ID, form `G-XXXXXXXXXX` (analytics.google.com > Admin > Data streams). Without `GTM_ID`, the web version then loads `gtag.js` directly; with `GTM_ID` it is available to GTM as the data layer variable `ga4_measurement_id` |
| `TRUST_GRIDINSOFT_URL` | Variable | Profile link for the Gridinsoft badge (optional). Trustpilot is in `config/trustpilot.yaml`, not in a variable |
| `LEGAL_VALUES_JSON` | Variable | JSON with the legal notice and privacy placeholders, see the setup guide, section 9 |
| `FIREBASE_CONFIG_JSON` | Secret, optional | JSON with `FIREBASE_*` keys (enables Firebase) |
| `ANDROID_CERT_SHA256` | Variable, optional | SHA-256 fingerprints, form `AA:BB:…` (32 bytes), comma-separated, enter **both**: the app signing key (Play Console > App integrity, for Play installs) and the upload key (Play Console or `keytool -list -v -keystore upload.jks`, for the APK from the GitHub releases, which is signed with it). The web postbuild checks the format of each entry, removes duplicates and inserts them into `/.well-known/assetlinks.json`; without a value the file is missing. Only after that switch on `autoVerify` in the manifest. Not in `config/app.json`. |
| `SCORECARD_TOKEN` | Secret, optional | Fine-grained PAT (read-only) for `scorecard.yml`, so that checks such as branch protection can be evaluated. Without a value the workflow uses `github.token`; individual checks then score lower. |
| `CODE_SCANNING_ENABLED` | Variable, optional | `true` also uploads the CodeQL results (`codeql.yml`) to code scanning in a private repository. This requires GitHub Code Security. In public repositories it happens anyway. Without a value, the analysis runs and the upload is skipped. |

`APPLE_TEAM_ID` (secret, see Apple) also fills `/.well-known/apple-app-site-association` for the universal links.

For the store check of the legal texts, this applies: if telemetry is active (`UMAMI_*`, `SENTRY_DSN` or `FIREBASE_CONFIG_JSON` set), then `TELEMETRIE_AUFBEWAHRUNG` and the operator of the respective service (`UMAMI_BETREIBER`, `SENTRY_BETREIBER`) are also mandatory in `LEGAL_VALUES_JSON`. Empty values count as open.

## Security scanners (optional)

Both workflows pass green without a secret and report "skipped, missing: …" in the summary. No secret is used in change proposals from forks. Step-by-step setup: [setup-guide.md](setup-guide.md), steps 12.4 and 12.5.

| Name | Type | Value / source | Who |
|---|---|---|---|

Semgrep (`semgrep.yml`), Trivy, zizmor and actionlint (`supply-chain.yml`) need no secret.

| Name | Type | Value / source | Who |
|---|---|---|---|
| `SONAR_TOKEN` | Secret | Token from the SonarCloud account, read by `sonar.yml`; if it is missing, the workflow skips itself with a note | Repo owner |
| `SNYK_TOKEN` | Secret | Auth token from the Snyk account, read by `snyk.yml`; if it is missing, the workflow skips itself with a note | Repo owner |

## Signed releases

Attestation and cosign signature (`release.yml`, job `sign`) need no secret: they run through the workflow's OIDC token (Sigstore, keyless). Only the additional GPG signature is optional.

| Name | Type | Value / source | Who |
|---|---|---|---|
| `GPG_PRIVATE_KEY` | Secret, optional | Private key, ASCII-armored: `gpg --armor --export-secret-keys <FINGERPRINT>` (first `gpg --full-generate-key`, ed25519 or RSA 4096, with an expiry date). Best a separate signing subkey only for releases | LineFM Studios or owner |
| `GPG_PASSPHRASE` | Secret, optional | Passphrase of the key | as above |

With both secrets, the release run creates `SHA256SUMS.txt.asc` (detached, ASCII) and checks it immediately. If one is missing, the secret gate skips the step and names the missing name in the summary. The key holder publishes the public key and its fingerprint themselves (e.g. on keys.openpgp.org and in SECURITY.md), otherwise nobody can verify the signature in a meaningful way. Verification commands: [release-verification.md](release-verification.md).

## Security rules of the workflows

- All actions are pinned to a commit SHA, `permissions` are set to `{}` and granted minimally per job.
- Secrets are passed to a step only through `env:` or `with:`, never interpolated into command lines or printed. Certificates and keys sit only briefly in the temporary runner folder and are deleted at the end.
- The server host key comes from a secret and is checked strictly.
- If a secret is changed or deleted, this applies from the next run. If one was exposed by accident: revoke it with the provider immediately, then enter it again.
