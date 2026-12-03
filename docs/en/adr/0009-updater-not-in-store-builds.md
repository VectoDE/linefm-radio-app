# ADR 0009: Updater only in direct downloads, not in store builds

German original: [0009-updater-not-in-store-builds.md](../../adr/0009-updater-not-in-store-builds.md).

Status: accepted
Source: decision of the owner of 26.11.2026; Microsoft Store Policies 10.2.2, Apple App Review Guidelines 2.4.5 and 2.5.2, Flathub requirements

## Context

In the direct downloads (Windows setup, macOS DMG), the app can update itself. The stores forbid this or require updates through the store: Microsoft Store 10.2.2, Apple 2.4.5 and 2.5.2 (no updater of your own, no downloaded code), and Snap and Flathub update through their own package source. An updater that is merely hidden would still be in the package as code.

## Decision

- The updater hangs on the build value `UPDATER_ENABLED`. The default is `false`. Only the jobs for direct downloads may set it to `true`.
- Every store build sets `--dart-define=UPDATER_ENABLED=false` explicitly (App Store, Mac App Store, Microsoft Store, Snap). The Flathub package uses the Linux archive of the release, which `build.yml` builds with the switch set to `false`. In `build.yml`, Android (APK, AAB), web, iOS, Windows ZIP/MSIX and the Linux archive also carry the switch; only the Windows setup, the macOS DMG and the setup AppImage are rebuilt with the value from `config/updater.yaml`. Linux packages point to the release page.
- The code is written so that it is removed from the program when the value is `false` (tree shaking). It is not merely hidden.
- CI enforces this with `tool/check_store_updater.py`: statically (store workflows and packaging never set the value to `true`; every `flutter build` in the store workflows, in `snapcraft.yaml`, in `flatpak-check.yml` and the Android, web and iOS builds in `build.yml` carry the switch; the example configuration stays `false`) and on the built package (search for updater markers in AAB, APK, MSIX, iOS and macOS app, Windows and Linux bundle, and the unpacked snap).

## Consequences

- A store build with updater code or an enabled switch makes CI fail.
- The markers of the package search follow the file names of the updater. If the updater is renamed, the marker list must be adjusted.
- The snap is unpacked in the job `store-snap.yml` (`unsquashfs`) and the result is searched. The Flathub package itself is only built at Flathub; what is checked is the Linux bundle from which the archive is made.
- The package search is only proven by a real CI run; until then, the static check applies.

## Note on the 16 KB check

The AAB is not checked with `bundletool dump config` for `PAGE_ALIGNMENT_16K`: bundletool is not preinstalled on the GitHub runners, and a download would be a new dependency. Instead, `tool/check_android_page_alignment.py` checks the ELF alignment of the libraries in the AAB and APK, and the APK additionally with `zipalign -v -c -P 16 4`.
