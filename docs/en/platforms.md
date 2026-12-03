# Platforms

Which devices the app supports, how it gets there, and what is already published. Deutsch: [Plattformen](../de/platforms.md).

Status: the app is in development. Every change produces a signed test version under [Releases](https://github.com/VectoDE/linefm-radio-app/releases). It is not published in any store yet. The automated store jobs (workflows) are ready but have never run with real store accounts ([Store pipelines](stores-pipelines.md#known-limits-open)).

## Overview

`X.Y.Z` stands for the version number. Linux has several formats: an AppImage is a single file that runs without installing; `.deb` and `.rpm` are install packages for common Linux systems; Snap and Flatpak are app stores for Linux. The `.yml` names are the jobs on GitHub that build or upload each package.

| Platform | Distribution | Formats | Desktop updater | Status |
|---|---|---|---|---|
| Android | GitHub Releases; Google Play through `store-google.yml` (track `internal` or `alpha`) | `linefm-radio-X.Y.Z-android.apk` for direct install, `.aab` for stores only | no | APK as pre-release; Google Play prepared, no account yet |
| Windows | GitHub Releases; Microsoft Store through `store-microsoft.yml` (final versions only) | `-windows-x64-setup.exe` (recommended), `.msix`, `.zip` without install | setup EXE only, and only when switched on | pre-releases; Microsoft Store prepared, no account yet |
| macOS | GitHub Releases | `-macos-setup.dmg`, `-macos.dmg`; both unsigned, see the [opening guide](../../packaging/macos/README.txt) | DMG, only when switched on | pre-releases; Mac App Store deliberately deferred |
| Linux | GitHub Releases; Snap Store through `store-snap.yml` (channel `edge`); Flathub through `flathub-prep.yml` | `-linux-x64.AppImage`, `-setup.AppImage`, `.deb`, `.rpm`, `.tar.gz`; Snap and Flatpak through the stores | setup AppImage only, and only when switched on | pre-releases; a real Snap build has not run yet; `flathub-prep.yml` only prepares and submits nothing |
| Web | self-hosting from the releases; deployment through `deploy-web.yml` (Cloudflare Pages, SSH for nginx/Traefik, Plesk) | `-web.zip`, `-web-hosting.zip` with server configuration | no | intended for `https://app.linefm.de`; no target server set up yet |
| iOS | App Store/TestFlight through `store-apple.yml`, only with `APPLE_PUBLISHING_ENABLED=true` | no release file | no | prepared in the code (including widget and CarPlay), deliberately deferred, not published |

## Desktop updater

The updater exists only in the direct downloads and is off by default (`config/updater.example.yaml`, `enabled: false`). Store builds and the Windows ZIP, MSIX, `tar.gz`, `.deb`, `.rpm` and the app AppImage always build with `UPDATER_ENABLED=false`. Only the setup EXE, the DMG and the setup AppImage take the value from the configuration. How it works and why it is off: [Desktop updater](desktop-updater.md).

## Features per platform

- Android: Android 8.0 (API 26) or newer; home screen widget, Android Auto, Chromecast.
- Desktop (Windows, macOS, Linux): tray icon, always-on-top mini window, keyboard shortcuts.
- iOS: AirPlay and CarPlay are prepared but, like iOS itself, not published.

## Further reading

- [Build and run](build-and-run.md): which file fits which device and how to open it.
- [Store pipelines](stores-pipelines.md): triggers, prerequisites and order of the store workflows.
- [Verifying release files](release-verification.md): signatures, checksums, SBOM.
- [packaging/README.md](../../packaging/README.md): installers and store packages in the repository.
- [Hosting overview](hosting-overview.md): running the web version yourself.
