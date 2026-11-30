# Build and run (English): macOS first launch

This page is the English counterpart of the macOS passage in [BUILD-AND-RUN.md](../BUILD-AND-RUN.md). The German guide is the complete version; this page covers the macOS first launch, including the CI screenshots.

## macOS

The DMG is neither signed nor checked by Apple ("notarized"). For this reason macOS warns at the first launch. This is expected. The same instructions are also inside the DMG as `README.txt`.

1. Open the DMG with a double click and drag **LINEFM Radio** into **Applications**. The background of the DMG window shows these steps as a picture ([source](../../packaging/macos/dmg-background.svg)).
2. Start the app from the Applications folder. A warning appears. Close it with **Done**.
3. Open **System Settings > Privacy & Security**.
4. Scroll to **Security**. It says that "LINEFM Radio" was blocked. Click **Open Anyway** and confirm with your password or Touch ID.
5. From now on the app starts normally.

Screenshots of steps 2 to 4, created automatically on a macOS runner of the CI:

| | Light | Dark |
|---|---|---|
| Warning at the first launch (step 2) | ![macOS warning at the first launch of the unsigned app LINEFM Radio, light appearance](../assets/macos/gatekeeper-dialog-light.png) | ![macOS warning at the first launch of the unsigned app LINEFM Radio, dark appearance](../assets/macos/gatekeeper-dialog-dark.png) |
| System Settings, Privacy & Security (steps 3 and 4) | ![System Settings Privacy and Security with the notice about LINEFM Radio, light appearance](../assets/macos/privacy-security-light.png) | ![System Settings Privacy and Security with the notice about LINEFM Radio, dark appearance](../assets/macos/privacy-security-dark.png) |

GitHub does not document whether Gatekeeper is switched on for the runner. If an image shows no warning dialog, the reason is in `gatekeeper.txt` in the artifact `desktop-evidence-macos`.

Up to macOS 14, a right click on the app and **Open** was enough. From macOS 15 on, it only works through System Settings. Source: [packaging/macos/README.txt](../../packaging/macos/README.txt). This has not yet been replayed on a real Mac in this project.

## Fetching the screenshots from the CI

The four Gatekeeper images above live in `docs/assets/macos/`. They come from a real CI run (artifact `gatekeeper-screenshots`, run 46147813021 of 2026-11-28). To regenerate and update them:

```bash
gh workflow run widget-evidence.yml --ref main
gh run download <run-id> -n gatekeeper-screenshots -D docs/assets/macos
```

## CI on stacked change proposals

A `gh stack` stack is a chain of `stack/…` branches, each built on the one below. The top change proposal contains every change of the stack. So that not every change proposal in the stack starts the full CI of about 60 jobs:

- Every change proposal runs the nine required checks of the `main-schutz` ruleset in full: Analyze (format + analyzer), Tests, Golden tests (Windows), Check translations, Web build (smoke), axe (WCAG 2.2, Web), CodeQL actions, OSV (pubspec.lock, a11y tool), Secret scan (gitleaks). They carry no stack condition and are never skipped.
- Heavy jobs that are not required (platform builds, macOS, iOS, emulator, performance, Lighthouse, probes, DAST, load, Flatpak, Snap, widget evidence, release verification) run on a change proposal from a `stack/…` branch only when it carries the label `full-ci`. Put that label on the top change proposal of the stack.
- Pushes to `main`, schedules and manual runs are unchanged.
- The log gates stay green: skipped jobs have no log and are not scanned.
- Add the label before the next push. A label added later only restarts the Build workflow; the other workflows see it on the next push.

## Type check of the Python tooling

The Python scripts in `tool/` and their tests in `test/tool/` are also checked with Pyright in the CI (mode `standard`, `pyrightconfig.json`, version pinned exactly through `tool/pyright/package-lock.json`). Locally: `cd tool/pyright && npm ci --ignore-scripts && npx --no-install pyright --project ../../pyrightconfig.json`. Type errors are fixed in the code, not silenced with ignore comments.

## Copyright years: one source

The first year and whether the line runs on to the build year live only in `config/copyright.yaml` (`config/copyright.example.yaml` when the real file is missing): `firstYear` (1990 to 2100, default `2026`) and `continuing` (`true` appends the build year, `false` always shows only the first year; default `true`). Windows (`cmake/copyright.cmake`), web (`tool/web_postbuild.dart`) and macOS read it and, with `continuing: true`, append the build year (`2026` or `2026-2027`). In `web/index.html` the text between the `<!--copyright-years-->` markers is a readable fallback year, so local and dev builds never show a placeholder. `dart run tool/check_config.dart` validates the file. macOS gets the years from `Copyright.xcconfig`, which `dart tool/copyright_xcconfig.dart` writes before every `flutter build macos` (not committed; `AppInfo.xcconfig` holds the fallback line with the first year). `LICENSE` deliberately stays static with the first year. `python3 tool/check_copyright.py` (CI, job "Analyze") fails when a place carries its own year or a macOS build skips the generator. To change the start year, edit only `firstYear` and `LICENSE`.
