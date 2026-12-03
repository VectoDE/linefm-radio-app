# Threat model

German original: [THREAT-MODEL.md](../operations/THREAT-MODEL.md).

A STRIDE review along the real data flows of LINEFM Radio. As of 25.11.2026 (pentest round 1), derived from the source code and the configuration in the repository. It is a working basis, not an expert opinion and not a guarantee. Reported vulnerabilities: [SECURITY.md](../../SECURITY.md). Incidents: [incident.md](incident.md).

STRIDE stands for Spoofing (pretending to be someone else), Tampering (manipulation), Repudiation (denying an action), Information disclosure (data leak), Denial of service (outage) and Elevation of privilege.

## What needs protecting

| Asset | Why it matters |
|---|---|
| Listeners' trust and the LINEFM name | The app carries the operator's brands. A tampered stream or release harms the operator directly. |
| Integrity of the program (releases, web files) | Users run code that comes from our supply chain. |
| User data: favorites, history, settings, consent | Stored only locally. Harmless in a single case, but personal data. |
| Telemetry data (only with consent) | Pseudonymous, personal data in the sense of the GDPR (IP address at the recipient). |
| Signing keys and credentials (stores, hosting, GitHub) | Whoever has them can publish in the operator's name. |

There is no backend, no accounts, no passwords and no payments. That removes whole classes of attacks (account takeover, SQL injection, session theft). See [ADR 0001](adr/0001-no-backend-no-accounts.md).

## Trust boundaries

```
User device (app / browser)
   |-- HTTPS --> api.laut.fm            (station and title data, third party)
   |-- HTTPS --> *.stream.laut.fm       (audio, third party)
   |-- HTTPS --> itunes.apple.com       (cover search, third party)
   |-- HTTPS --> cdn.linefm.de          (station logos, web, operator)
   |-- HTTPS --> telemetry server       (only with consent, operator or service)
   |-- local network --> Cast device    (after a tap on Cast)
   |<-- deep link / share link / widget (other apps and system components)
   |-- local storage                    (settings, favorites, cover cache)
Source code (GitHub) --> CI --> release files --> stores / web server --> device
```

## Data flows and threats

The "Present" column lists measures that are documented in the repository. "Remaining" is the risk that stays. The severity follows the levels in [incident.md](incident.md), estimated for the worst realistic case.

### laut.fm API (`api.laut.fm`)

| STRIDE | Threat | Present | Remaining | Level |
|---|---|---|---|---|
| S | Forged responses (man-in-the-middle) | HTTPS, certificate validation by the system | Compromised certificate authority or user device | S3 |
| T | Manipulated or unexpected JSON data: overlong texts, wrong types, control characters, references to foreign addresses | Parser with type checks and fixtures in `test/fixtures/`. Covers and links are loaded only from fixed hosts (CSP on the web). | Robustness tests with random input are still missing | S3 |
| I | Leak of user data | The app sends only the station identifier, no user identifier | laut.fm sees the IP address (technically necessary) | S4 |
| D | API goes down or responds slowly | Polling with HTTP cache, the title display drops out, the stream keeps playing. WebSocket off ([ADR 0002](adr/0002-laut-fm-websocket-off-polling.md)) | No title display during the outage | S3 |
| E | not applicable | | | |

### Audio stream (`<station>.stream.laut.fm`)

| STRIDE | Threat | Present | Remaining | Level |
|---|---|---|---|---|
| S | Another server delivers sound under the station's name | HTTPS. Stream addresses fixed in the code, limited on the web by the CSP `media-src` to `*.laut.fm` | laut.fm account or the station itself taken over (outside our control) | S2 |
| T | Injected content in the stream | None, we only play it | Content is the responsibility of laut.fm and the station | S3 |
| I | IP address and listening time visible to laut.fm | Named in the privacy policy | Unavoidable | S4 |
| D | Stream unreachable | App reports an error and retries, the alarm falls back to the system sound | Listener without sound | S2 |

### Cover search (`itunes.apple.com`, images from `*.mzstatic.com`)

| STRIDE | Threat | Present | Remaining | Level |
|---|---|---|---|---|
| T | Wrong or unsuitable image for an ambiguous search | Fallback to the station logo on errors. The match is only a search by artist and title. | A wrong cover is possible | S4 |
| T | Image parser flaw through a crafted image | The Flutter engine decodes, hosts are fixed | Depends on Flutter and the platform | S3 |
| I | Apple receives artist, title and IP | "Load covers" switch, privacy policy section 5 | Unavoidable when the switch is on | S4 |
| D | Service goes down or limits requests | Cache for covers, fallback to the logo | No cover | S4 |

### Logos: `cdn.linefm.de` (station logos) and bundled RadioGruppe logo

| STRIDE | Threat | Present | Remaining | Level |
|---|---|---|---|---|
| T | A third party replaces the logo (takeover of the CDN or domain) | HTTPS, CSP on the web. The apps' station logos ship as assets in the package (`assets/images/stations/`) | The RadioGruppe logo ships unchanged as an asset in the package (`assets/brand/radiogruppe/`) and is not loaded remotely. | S3 |
| I | The site's operator sees IP and time | The privacy policy names it (Art. 6(1)(f)) | Only for `cdn.linefm.de`. The RadioGruppe logo causes no request | S4 |
| D | Site offline | Logo missing, app works | | S4 |

### Telemetry providers (Umami, GlitchTip, Sentry, optionally Firebase)

| STRIDE | Threat | Present | Remaining | Level |
|---|---|---|---|---|
| S | Fake events from third parties, because website ID and DSN are readable in the binary | Known and accepted (public identifiers, [SECURITY.md](../../SECURITY.md)) | Statistics can be skewed | S4 |
| T | Crash reports containing user data | `sendDefaultPii: false`, `scrubEvent`, no tracing, no screenshots | Text in error messages can contain titles or stations | S4 |
| I | Sending without consent | Sinks start only after consent, withdrawal stops them ([telemetry.md](telemetry.md)). Without configuration, nothing is sent. | A bug in the consent logic would be a legal violation. Tests guard against it. | S2 |
| I | IP address at the recipient, retention in the proxy log | Named in the privacy policy and docs, with notes on turning logs off | The operator must configure the servers correctly | S3 |
| D | Telemetry server goes down | Queue is capped (50), dropped on error | | S4 |

### Google Cast (Chromecast)

| STRIDE | Threat | Present | Remaining | Level |
|---|---|---|---|---|
| S | A device on the local network poses as a Chromecast | The user selects it in the device list | An attacker on the same network can offer a device. It receives only the stream address and title (public data). | S4 |
| I | The Cast SDK sends usage data to Google | Cast starts only after a tap on the Cast button | On Android the plugin may initialize the SDK when the app exits (reported upstream in the felnanuke2/flutter_google_cast repository) | S3 |
| E | Local network permission (iOS, Android 13 and higher) | Permission is needed only when used | | S4 |

### Deep links, share links, widget

| STRIDE | Threat | Present | Remaining | Level |
|---|---|---|---|---|
| S | A foreign app or web page triggers `linefm://play?station=…` | Only links with a known station are accepted (`stations_catalog`), everything else is discarded. A link only starts playback of a known station. | A foreign page can start a station (nuisance, no data access) | S4 |
| T | Link with overlong or crafted parameters | Parameters are checked against the fixed station list, not interpreted | | S4 |
| E | Exported Android components (media service for Android Auto, widget receiver) are addressed by foreign apps | `exported` only where Android Auto requires it (reason in the manifest). Intent filter `autoVerify=false` for https | App Links are not verified, other apps could claim the same https links | S4 |

### Local storage and favorites import/export

| STRIDE | Threat | Present | Remaining | Level |
|---|---|---|---|---|
| T | Manipulated import file for favorites | File chosen by the user, parser with validation, import only into favorites | Covered by random-based robustness tests (test/data/fuzz) | S4 |
| I | Access to device data by other apps or backups | Data in the app container. An iOS backup can contain it (the privacy policy names this). Web: `localStorage` per origin | Device with root or jailbreak | S4 |
| I | Export file lying around openly | The user chooses the location | | S4 |
| D | Full or corrupted storage | Defaults when reading, "Delete storage" function | | S4 |

### Web delivery

| STRIDE | Threat | Present | Remaining | Level |
|---|---|---|---|---|
| T | Manipulated files on the server, script injection (XSS) | Strict CSP without `unsafe-eval` and without `unsafe-inline` (scripts and styles; styles through hash and build nonce), HSTS, `nosniff`, hash in the file name, `asset-manifest.txt` with checksums | The build nonce for styles is publicly readable (styles only, no scripts). Server access is the weak point. | S1 |
| S | Domain takeover or DNS manipulation | HSTS | Registrar account and DNS belong to the operator. Two-factor login there is mandatory (cannot be checked from the repository). | S1 |
| D | Host outage | Static files, four possible targets, rollback ([runbook.md](runbook.md)), uptime monitor | No automatic failover | S2 |
| I | Leak through referrer or headers | `Referrer-Policy`, `Permissions-Policy`, COOP, CORP | | S4 |

### Update and release chain

| STRIDE | Threat | Present | Remaining | Level |
|---|---|---|---|---|
| T | Manipulated dependency state (Pub, Gradle, Actions, Docker) | `pubspec.lock` with `--enforce-lockfile`, Actions and images pinned by SHA or digest, Dependabot with a 7-day wait, OSV scanner and CodeQL | A malicious update of a package can slip in between publication and discovery. The wait mitigates this. | S1 |
| T | Injected code in the release | Release files carry a GitHub attestation (provenance) and a cosign signature. Verification guide: [release-verification.md](release-verification.md). Cross-checking with older cosign versions is open. | Users must run the verification themselves. The stores additionally sign with their own keys. | S1 |
| S | Stolen GitHub account or token | Actions with minimal `permissions:`, environment `production` with an approver (the operator must set it up), secret scan with gitleaks | Account security (2FA, hardware keys) is the operator's responsibility | S1 |
| I | Secrets in code or logs | gitleaks, secret gate action, no secrets in the repository | A mistake in a workflow could print secrets | S1 |
| R | Who published what | Git history, protected main branch, workflow runs with user and time, attestations | Rulesets and branch protection must be active (repository setting) | S3 |
| T | Unpinned build tool in the signing job | The Windows installer is built with the project's own packer from the repository (`installer/windows`), no third-party tool is installed afterwards | The Axe.Windows scanner in the check run is pinned by hash | S3 |
| E | A foreign change proposal runs code with privileges | No privileged job on `pull_request`, secrets only in protected runs | Misconfiguration in new workflows. Every new workflow is checked against this rule. | S2 |

### Desktop installation (Windows, Linux, macOS)

| STRIDE | Threat | Present | Remaining | Level |
|---|---|---|---|---|
| T | Program files replaced after installation | Windows: per-user installation (`PrivilegesRequired=lowest`), program files sit in the user profile and run without elevated rights. Signed EXE (once a certificate is set). | Anyone already running code as the same user can change the files. That is no new boundary. | S4 |
| E | The `linefm://` scheme handler starts the app with a foreign argument | The argument is read only as a URI, and only `linefm://play?station=<slug>` with a slug from the fixed station list has an effect (`lib/platform/deep_links.dart`) | A link can at most start a known station | S4 |
| T | Manipulated update | No in-app updater. Updates come through stores, package sources or a new installer with signature and provenance | | S4 |

## Out of scope

- Attacks on laut.fm, Apple, Google, Cloudflare and other providers themselves.
- Physical access to a device.
- Legal risks (trademarks, licenses, GDPR classification). The notes in the legal texts and the release checklist cover these, with review by a lawyer.

## Pentest round 2 (02.12.2026)

- Desktop updater reviewed: queries only over https to github.com, at most one redirect to GitHub download hosts, size limit, SHA256SUMS.txt used only after a valid Ed25519 signature against built-in keys. The installer name contains the version and is listed in the signed file of that version, so old files cannot be passed off as a new version (no downgrade). The download lands in its own randomly named temp folder of the user (Linux 0700); a DLL planted next to the installer requires write access of the same user. No new finding.
- Random-based robustness tests extended to deep links, the station file, favorites import and stored favorites, the checksum file and the updater's version tags (test/data/fuzz).
- DAST (dast.yml) also scans the web build on localhost with nuclei (pinned version and templates); findings of medium severity or higher fail the run.
- Finding fixed: the Linux updater called `chmod` through the PATH lookup; it now uses `/bin/chmod` (with a test).
- ZAP (zap.yml) runs the full scan against the local web build after the baseline. Findings of medium risk or higher fail the run unless `.zap/full-allowlist.tsv` lists them with a reason and an unexpired date.
- Android: the build workflow scans the release APK with MobSF (static analysis in a container) and apkleaks. Findings of medium severity or higher fail the run; exceptions only through `.mobsf/allowlist.tsv` with a reason and an expiry date.
- TLS: testssl.sh checks the shipped nginx configuration (`deploy/nginx`) behind a throwaway certificate on localhost. Certificate findings come from the test certificate and are only listed; every other finding of MEDIUM or higher fails the run. Production is not contacted.

## Open points from this model

| Point | Where tracked |
|---|---|
| Cross-check the signatures with cosign 2.x and 3.x | Task "cosign" |
| Verify App Links (`autoVerify`) | Open, requires `assetlinks.json` on the server (after app.linefm.de goes live) |
| Ship the RadioGruppe logo as an asset in the package instead of loading it remotely | Open, operator's decision (decision 47 in the project history provides for loading it remotely) |
| 2FA and hardware keys for GitHub, registrar, stores and hosting | Operator, not verifiable from the repository |

The model is revised for every new third-party service, every new platform and after every incident.
