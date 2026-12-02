# Verifying release files

German original: [RELEASE-VERIFICATION.md](../RELEASE-VERIFICATION.md).

This page shows how to check that a file from a LINEFM Radio GitHub release is unchanged and comes from this repository. Which check applies depends on what was set up for the release. The summary of the release run (Actions > Release) tells you for each version.

## 1. Checksums (always present)

Every release contains `SHA256SUMS.txt` with the SHA-256 sum of every file.

Linux and macOS, in the folder with the downloads:

```sh
sha256sum -c SHA256SUMS.txt --ignore-missing
# macOS without coreutils:
shasum -a 256 -c SHA256SUMS.txt --ignore-missing
```

Windows (PowerShell), per file:

```powershell
(Get-FileHash .\linefm-radio-X.Y.Z-windows-x64.zip -Algorithm SHA256).Hash
# compare with the line in SHA256SUMS.txt (upper/lower case does not matter)
```

The checksums show that the file was not damaged during download. On their own they do not prove origin, because whoever can change the release can also change `SHA256SUMS.txt`. Steps 2 to 4 cover that.

## 2. Origin (GitHub attestation)

The release workflow creates a build provenance for every file in `SHA256SUMS.txt` (`actions/attest-build-provenance`, through Sigstore). It shows which workflow built the file from which commit. An SBOM attestation comes with it. The repository is public, so the attestation is mandatory: if it fails, the release is aborted.

```sh
gh attestation verify linefm-radio-X.Y.Z-android.apk -R VectoDE/linefm-radio-app
# stricter: only builds from the release workflow on main
gh attestation verify linefm-radio-X.Y.Z-android.apk -R VectoDE/linefm-radio-app \
  --signer-workflow VectoDE/linefm-radio-app/.github/workflows/release.yml \
  --source-ref refs/heads/main
```

## 3. Signature with cosign (keyless, Sigstore)

Every release file and `SHA256SUMS.txt` has a bundle `<file>.sigstore.json`. The release workflow itself signed, without a fixed key: Sigstore creates a short-lived certificate for the workflow's identity and records the signature in the public Rekor transparency log. The workflow checks every signature right after signing.

Verify with [cosign](https://docs.sigstore.dev/cosign/system_config/installation/) version 3 or later. The workflow signs with cosign 3 in the new bundle format (default since [cosign v3.0.0](https://github.com/sigstore/cosign/releases/tag/v3.0.0)). Whether older 2.x versions can verify these bundles is not documented.

```sh
cosign verify-blob \
  --bundle linefm-radio-X.Y.Z-android.apk.sigstore.json \
  --certificate-identity 'https://github.com/VectoDE/linefm-radio-app/.github/workflows/release.yml@refs/heads/main' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  linefm-radio-X.Y.Z-android.apk
```

Expected output: `Verified OK`. The safest order is to check `SHA256SUMS.txt` with its bundle first and then the downloads with `sha256sum -c` (step 1).

Checking several cosign versions in a row (for operators and reviewers): the script `tool/release/verify_cosign.sh` downloads the versions pinned in `tool/release/cosign-pins.txt` (2.4.3, 2.6.5, 3.1.4, 3.1.6) from sigstore/cosign, compares each download with the pinned SHA-256, and then checks all bundles in a folder:

```sh
# Download the release files with their .sigstore.json into an empty folder, then:
tool/release/verify_cosign.sh matrix ./release-dateien ./cosign-cache
# only one version:
tool/release/verify_cosign.sh matrix ./release-dateien ./cosign-cache 3.1.4
# with an existing binary:
tool/release/verify_cosign.sh verify /pfad/zu/cosign ./release-dateien
```

Since the switch, every release is created on merge to `main`. The identity is therefore the same for all versions. A file's name and `SHA256SUMS.txt` show which version it is; the attestation shows which commit it comes from (step 2).

## 4. Updater signature (Ed25519)

Next to `SHA256SUMS.txt` there is `SHA256SUMS.txt.sig`: the raw 64-byte Ed25519 signature that the desktop updater checks before it trusts a checksum. The private key is only in the protected environment `release`, and the public key is in `lib/core/update/update_policy.dart`. The signature file also has a cosign bundle and an attestation.

```sh
echo 'MCowBQYDK2VwAyEA' | base64 -d > pub.der
echo 'cQV3FXDIk5h7TfcTxC7tIU/x8Z0LtHluLde6ye3GZmo=' | base64 -d >> pub.der
openssl pkeyutl -verify -pubin -keyform DER -inkey pub.der -rawin \
  -in SHA256SUMS.txt -sigfile SHA256SUMS.txt.sig
```

Expected: `Signature Verified Successfully`. Key rotation: [desktop-updater.md](desktop-updater.md).

## 4a. GPG signature (optional)

If the operator has stored a GPG key (secrets `GPG_PRIVATE_KEY` and `GPG_PASSPHRASE`), the release also has `SHA256SUMS.txt.asc`. If the file is missing, no key was set up. The summary of the release run gives the fingerprint.

```sh
# import the operator's public key once (source: published by the operator)
gpg --import linefm-release-key.asc
gpg --verify SHA256SUMS.txt.asc SHA256SUMS.txt
sha256sum -c SHA256SUMS.txt --ignore-missing
```

`Good signature` alone is not enough: compare the displayed fingerprint with the one the operator has published.

## 5. Bill of materials (SBOM)

`linefm-radio-<version>-sbom.spdx.json` lists the dependencies in SPDX format (generated with Anchore Syft from the source). You can check it for known vulnerabilities with common tools, for example:

```sh
osv-scanner scan source -L linefm-radio-X.Y.Z-sbom.spdx.json
```

## 6. Platform signatures

These signatures exist only if the matching secrets were set during the build (see [secrets.md](secrets.md)).

| File | Check |
|---|---|
| Android `*.apk` | `apksigner verify --print-certs linefm-radio-X.Y.Z-android.apk` (Android SDK Build-Tools). The GitHub release APK is signed with the upload key, Play installs with the app signing key. Both SHA-256 fingerprints are in `/.well-known/assetlinks.json` of the web version (variable `ANDROID_CERT_SHA256`), once it is live. |
| Android `*.aab` | `jarsigner -verify linefm-radio-X.Y.Z-android.aab` (the upload key; Google re-signs for delivery). |
| Windows (`*.exe` in the ZIP and the installer `*-windows-x64-setup.exe`) | `signtool verify /pa /v <file>` or Properties > Digital Signatures. |
| macOS `*.dmg` | `spctl -a -t open --context context:primary-signature -v linefm-radio-X.Y.Z-macos.dmg` and `xcrun stapler validate linefm-radio-X.Y.Z-macos.dmg` (signed and notarised). |
| macOS installer `*-macos-setup.dmg` | Like the DMG above. After mounting, also run `codesign --verify --deep --strict -v "/Volumes/LINEFM Radio Setup/LINEFM Radio Setup.app"`. Without an Apple developer account, the installer is only ad-hoc signed and not notarised. In that case only steps 1 to 3 apply (checksum, cosign, origin). |
| Linux installer `*-linux-x64-setup.AppImage` | No platform signature. Check through steps 1 to 3 (checksum, cosign, origin). During installation the engine also checks the SHA-256 of the contained app. |
| Linux packages `*-linux-x64.deb`, `*-linux-x64.rpm`, `*-linux-x64.AppImage` | No package signature (no GPG key, no own package archive). Check through steps 1 to 3 (checksum, cosign, origin). |

## What we do not promise

- Bit-identical builds: the build workflows set `SOURCE_DATE_EPOCH` to the commit time. That makes timestamps equal wherever the tools use the value. We have not checked whether two builds of the same commit are bit-identical. Flutter, Gradle, Xcode and the packers partly write their own timestamps and paths. So rely on steps 1 to 3, not on a rebuild of your own.
- Long-term keys: cosign works without a fixed key. The signature is tied to the workflow's identity in the repository. Anyone with write access to `release.yml` and tags can sign validly. That is why the rulesets `main-schutz` (branch) and `release-tags` (tags) protect these places.

Please report errors or doubts about a file confidentially, as described in [SECURITY.md](../../SECURITY.md).
