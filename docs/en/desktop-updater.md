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
3. What happens next depends on Settings → Updates → "Install updates automatically" (on by default). On: a version found by the background check is downloaded and verified on its own (steps 4 to 6). Off, and always after "Check now": the app only **reports** the version and downloading starts after "Download". "Skip this version" remembers the version: the background check stays quiet about it, a newer version is reported as usual. "Check now" shows the skipped version again.
4. For the download it fetches `SHA256SUMS.txt`, its Ed25519 signature `SHA256SUMS.txt.sig` and the installer for the system from `github.com`. Exactly one redirect to `objects.githubusercontent.com` or `release-assets.githubusercontent.com` is allowed. The installer may not be larger than the size GitHub announces and at most 512 MiB.
5. Before it reads a single checksum, it verifies `SHA256SUMS.txt.sig` (raw 64-byte Ed25519 signature) over the exact bytes of `SHA256SUMS.txt` against the public keys pinned in the app (`updateSigningPublicKeysBase64` in `lib/core/update/update_policy.dart`). A release without the signature file is not offered. A missing, short or wrong signature stops the download ("The checksum signature is missing or invalid").
6. If the SHA-256 checksum does not match or is missing, the file is deleted and nothing is installed.
7. Automatic install: once the download is verified, a notice says the version is about to install. After 15 seconds the installer starts, unless "Not now" was tapped or the switch was turned off in the meantime; then the verified file waits for "Install". With the switch off, the installer starts only after "Install" and a confirmation dialog.
8. Nothing is installed without a valid Ed25519 signature: every failure in steps 4 to 6 ends the run, the file is deleted and the settings show the reason. Builds without the updater (stores, packages, mobile, web) never download or install anything, whatever the switch says.

"Install updates automatically: off" is kept even without the storage notice and survives "Clear storage", so the app never goes back to installing on its own after the user said no.

## Origin check: the Ed25519 signature

`SHA256SUMS.txt` sits in the same release as the installer. Whoever can change a release can swap both files, so the checksum alone proves integrity, not origin. The app does not check the Sigstore bundles (`<file>.sigstore.json`, see [Verify a release](../RELEASE-VERIFICATION.md), German): that would mean checking the certificate chain, the workflow identity and the Rekor log itself, and there is no maintained Dart package for that.

Instead the release workflow (job "Updater signature (Ed25519)" in `release.yml`) signs `SHA256SUMS.txt` with an Ed25519 key that exists only as the secret `UPDATER_ED25519_PRIVATE_KEY` of the protected environment `release`. Right after signing it verifies the signature against the keys pinned in the app, attests it and signs it with cosign like every other release file. The app checks with the pure-Dart package `cryptography` (Apache-2.0), because Dart's `crypto` package has hashes only.

Formats:

- Secret: base64 of the raw 32-byte seed (recommended). `tool/release/updater_signature.sh` also accepts base64 of seed plus public key (64 bytes), base64 PKCS#8 DER, or PEM.
- Signature file `SHA256SUMS.txt.sig`: the raw 64-byte signature, not base64.
- Pinned public key: base64 of the raw 32-byte key.

The updater stays off (`enabled: false` in `config/updater.yaml`) until a signed release has been checked end to end with a real build.

### Verify by hand (OpenSSL 3)

```sh
# public key from lib/core/update/update_policy.dart
echo 'MCowBQYDK2VwAyEA' | base64 -d > pub.der   # SPKI prefix for Ed25519
echo 'cQV3FXDIk5h7TfcTxC7tIU/x8Z0LtHluLde6ye3GZmo=' | base64 -d >> pub.der
openssl pkeyutl -verify -pubin -keyform DER -inkey pub.der -rawin \
  -in SHA256SUMS.txt -sigfile SHA256SUMS.txt.sig
sha256sum -c SHA256SUMS.txt --ignore-missing
```

Expected: `Signature Verified Successfully`. In the repository, `tool/release/updater_signature.sh verify SHA256SUMS.txt SHA256SUMS.txt.sig` does the same against every pinned key.

### Create and rotate the key

Create (maintainer, offline machine):

```sh
openssl genpkey -algorithm ed25519 -outform DER | tail -c 32 | base64   # secret value
UPDATER_ED25519_PRIVATE_KEY='<value>' tool/release/updater_signature.sh pubkey   # key for the app
```

Store the value under `release` > Environment secrets and back it up as described in setup guide step 19.3.

Rotation (planned, or on suspicion of misuse):

1. Create a new key pair as above. Leave the secret unchanged for now.
2. Add the new public key next to the old one in `updateSigningPublicKeysBase64` and release that app version (still signed with the old key).
3. Once that version is out, replace `UPDATER_ED25519_PRIVATE_KEY` with the new seed. The next release is signed with the new key, and the transitional app accepts it.
4. In the following release, remove the old public key from the list and destroy the old private key and its backups.

Installations older than the transitional version know only the old key. They reject releases signed with the new key and need one manual update from the release page. If the old key leaked, skip the transition: pin only the new key, swap the secret at once and ask users of the direct downloads to reinstall once.

## Web: new version notice

The service worker (`web/sw.js`) installs a new build and takes over the page. The app asks the browser hourly whether `sw.js` changed. When a new service worker takes over a page that already had one, "A new version of the app is available" appears with "Reload". The page reloads only after the tap. This check goes to our own server only, not to GitHub.

## Privacy

The privacy policy (section "Sharing and external links") names the request to GitHub for the direct desktop downloads.
