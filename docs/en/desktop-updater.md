# Desktop updater and new web version notice

German version: [docs/de/desktop-updater.md](../de/desktop-updater.md)

## Where the updater runs

| Edition | Updater |
|---|---|
| Direct download from the GitHub release page: Windows setup (`…-windows-x64-setup.exe`), macOS DMG (`…-macos-setup.dmg`), Linux AppImage (`…-linux-x64-setup.AppImage`) | yes, if switched on at build time |
| Windows ZIP, sideload MSIX, Linux `tar.gz`, `.deb`, `.rpm` and the app AppImage (`…-linux-x64.AppImage`) | never. The build workflow builds these packages with `--dart-define=UPDATER_ENABLED=false`; the settings only show the link to the release page. Only the setup EXE, the DMG and the setup AppImage are rebuilt with the value from `updater.yaml`, and only when it is `true` |
| Store builds (Microsoft Store, Mac App Store, Flathub, Snap, Google Play, App Store) | never. Every store build sets `--dart-define=UPDATER_ENABLED=false`; updates come through the store |
| Android, iOS | never (updates through the store) |
| Web | no updater, a "Reload" notice instead (see below) |
| Local builds without `APP_VERSION` | never |

The switch is the compile-time value `UPDATER_ENABLED` (default `false`). It comes from `config/updater.yaml` (`enabled`) through `tool/check_config.dart --defines` or the `write-config` action. When it is `false`, the app does not create the update service at all: no request to GitHub. A `--dart-define` on the command line is appended after the values from `--dart-define-from-file` and therefore wins.

## Flow with the updater switched on

1. 20 seconds after the start and every 12 hours after that, the app requests `https://api.github.com/repos/VectoDE/linefm-radio-app/releases`. It refuses other repositories, addresses or `http`. The request carries no version and no device or user identifier.
2. It picks the newest version above the installed one that fits the channel (Settings → Updates, else `channel` from `updater.yaml`; `auto` = stage of the installed version). Drafts never count.
3. It only **reports** the version. Downloading starts after "Download". "Skip this version" remembers the version: the background check stays quiet about it, a newer version is reported as usual. "Check now" shows the skipped version again.
4. For the download it fetches `SHA256SUMS.txt` and the installer for the system from `github.com`. Exactly one redirect to `objects.githubusercontent.com` or `release-assets.githubusercontent.com` is allowed. The installer may not be larger than the size GitHub announces and at most 512 MiB.
5. If the SHA-256 checksum does not match or is missing, the file is deleted and nothing is installed.
6. The installer starts only after "Install" and a confirmation dialog. Nothing is ever installed without consent.

## Why the default is "off"

`SHA256SUMS.txt` sits in the same release as the installer. Whoever can change a release can swap both files. The checksum proves integrity, not origin. The release files do carry Sigstore bundles (`<file>.sigstore.json`, see [Verify a release](../RELEASE-VERIFIZIEREN.md), German), but the app does not verify them: that would mean checking the certificate chain, the workflow identity and the Rekor transparency log entry itself, and there is no maintained Dart package for that.

Decided: the release workflow signs `SHA256SUMS.txt` with Ed25519 (secret `UPDATER_ED25519_PRIVATE_KEY` in the environment `release`); the app pins the public key and trusts the checksums only after the signature checks out. Until that is in place, the updater stays off. The work is tracked on the project board under the title "Sign SHA256SUMS.txt with Ed25519 so the desktop updater can verify release origin".

## Web: new version notice

The service worker (`web/sw.js`) installs a new build and takes over the page. The app asks the browser hourly whether `sw.js` changed. When a new service worker takes over a page that already had one, "A new version of the app is available" appears with "Reload". The page reloads only after the tap. This check goes to our own server only, not to GitHub.

## Privacy

The privacy policy (section "Sharing and external links") names the request to GitHub for the direct desktop downloads.
