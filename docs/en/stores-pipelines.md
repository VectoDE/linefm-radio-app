# Store and deploy pipelines

German original: [stores-pipelines.md](../stores-pipelines.md).

All workflows load their files from the GitHub release (built, checked and attested by `release.yml`) and follow the same rules: the trigger is the release or a manual start with a tag, every step is guarded by secrets, and without secrets it is skipped cleanly. The list of all secrets is in [secrets.md](secrets.md).

| Workflow | Target | Trigger | Runs only if |
|---|---|---|---|
| `store-google.yml` | Google Play, track `internal` or `alpha` (closed test) | every release tag, manual | `PLAY_SERVICE_ACCOUNT_JSON` is set and the AAB is signed |
| `store-microsoft.yml` | Microsoft Store (MSIX with store identity, `msstore`) | final versions, manual | `MS_STORE_*` is set |
| `store-snap.yml` | Snap Store, channel `edge` | every release tag, manual | `SNAPCRAFT_STORE_CREDENTIALS` is set |
| `flathub-prep.yml` | Artifact with a filled-in Flatpak manifest and a submission template | final versions, manual | always (no secrets needed). Submits **nothing** to Flathub |
| `store-apple.yml` | TestFlight (iOS), Mac App Store | final versions, manual | `APPLE_PUBLISHING_ENABLED=true` and all Apple secrets |
| `deploy-web.yml` | Cloudflare Pages, SSH (nginx/Traefik), Plesk | final versions, manual | target in `WEB_DEPLOY_TARGETS` or input `targets`, secrets complete, environment `production` approved |

`release.yml` calls these workflows after it creates the release. Pre-releases (alpha, beta, rc) go to no store and not to the web; that only happens from `1.0.0`.

## Start manually

Actions > pick the workflow > "Run workflow", enter the tag (a release with this tag must exist). With the GitHub CLI: `gh workflow run store-google.yml -f tag=vX.Y.Z -f track=internal`.

Besides the AAB, `store-google.yml` sends the store listing (title, short and full description, 512 × 512 icon, feature graphic, phone and tablet screenshots from `fastlane/metadata/android/`) in one Play edit using `tool/play_listing.py`. Input `listing`: `upload` (default, committed), `validate` (the edit is checked against the API and discarded, as evidence without touching the console) or `skip`. Offline, `python3 tool/play_listing.py --check` verifies the layout and the image sizes. Tablet folders (`sevenInchScreenshots`, `tenInchScreenshots`) are optional and need 2 to 8 images.

## Order for the first release

1. Set the release tag (only with the owner's approval). `release.yml` builds, signs and publishes.
2. Google Play: new apps must start with status `draft` (the pipeline default). Check the draft in the Play Console and send it for review. Private account: first a 14-day closed test with at least 12 testers (track `alpha`).
3. Microsoft Store: the submission stays a draft in the Partner Center (`commit=false`). Check it, then submit it there or restart the workflow with `commit=true`.
4. Snap: test on `edge`, then raise it in the Snap Store web interface or by workflow with channel `candidate`/`stable`.
5. Flathub: download the artifact `flathub-manifest-<version>` and follow the notes in [packaging/flathub/README.md](../../packaging/flathub/README.md). Prerequisite: the repository is public.
6. Web: create the environment `production` with approvers, enter the secrets, set `WEB_DEPLOY_TARGETS`.

## Known limits (open)

- Everything is untested against real accounts. There is no Play, Partner Center, Snap, Cloudflare or Apple account yet, and no target server. `actionlint`, `zizmor` and `yamllint` are clean; the first real run for each target is a test and should be watched.
- Snap: the snap part fetches the Flutter version set in `.fvmrc` and builds with `config/app.json`, which `store-snap.yml` writes beforehand like the other release builds. A real snap build has not run yet (only possible on Linux with LXD/Multipass). It is also unclear whether tray and MPRIS work under strict confinement.
- Apple: the process uses `flutter build`, `xcodebuild`, `productbuild` and `altool` without fastlane (so no Ruby and no `Gemfile.lock` is needed). Signing is done manually with stored certificates and profiles. The profiles for the app and the widget must match the bundle IDs `de.linefm.app` and `de.linefm.app.widget`. For the Mac App Store package, the pipeline adds the team ID to the entitlements.
- Microsoft Store: the order of `msstore publish` with `--inputFile` and no project folder follows the documentation (as of October 2026) and has not been tried.
- Private repositories: artifact attestations in `release.yml` are only possible with GitHub Enterprise Cloud. This does not affect these pipelines, since they only load the release files.
- Actions quota: macOS minutes count tenfold in a private repo. That is why a cheap Ubuntu job checks the secrets first, and the macOS jobs do not start at all without `APPLE_PUBLISHING_ENABLED`.
