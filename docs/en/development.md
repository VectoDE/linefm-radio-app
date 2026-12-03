# Development

German original: [DEVELOPMENT.md](../DEVELOPMENT.md).

For developers who build, test or extend LINEFM Radio. Operators read [setup-guide.md](setup-guide.md) instead. The source code is visible but not freely licensed (all rights reserved, see the [README](../../README.md)).

## Requirements

| Tool | Version | Note |
|---|---|---|
| Flutter | 3.50.0 (Dart 3.14) | `pubspec.yaml` requires `sdk: ^3.14.0` and `flutter: >=3.50.0` |
| Git | current | |
| Android | JDK 17, Android SDK (platform 37 (`compileSdk`) and higher, build tools) | Accept the licenses with `flutter doctor --android-licenses` |
| Windows | Visual Studio 2022 with the "Desktop development with C++" workload, **Rust** (rustup) | see below |
| Linux | Flutter Linux packages (clang, cmake, ninja, pkg-config, GTK 3), libmpv | untested, no Linux machine so far |
| macOS and iOS | Xcode, CocoaPods | untested, no Mac so far |
| Web | Chrome | |

Quick start:

```bash
flutter pub get
flutter analyze --fatal-infos
flutter test
flutter run -d chrome        # or windows, android, ...
```

### Flutter version: one source

The version lives in `.fvmrc` (`3.50.0`). FVM reads that file if you use it (`fvm use`, optional, not required). The same version appears in four more places: the default value in `.github/actions/setup-flutter/action.yml` (CI), `.devcontainer/Dockerfile`, the lower bound in `pubspec.yaml` and the table above. The test `test/tool/flutter_version_test.dart` fails as soon as one place differs. It also checks that no workflow sets its own version. A Flutter update changes all places in one change proposal. For the new Dockerfile, also copy the checksum from `https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json` (the `sha256` field of the version).

### Copyright years: one source

The first year and whether the line keeps running up to the build year live only in `config/copyright.yaml` (or `config/copyright.example.yaml` as a fallback, see [Configuration](configuration.md#copyright-line)). Windows (`cmake/copyright.cmake`), web (`tool/web_postbuild.dart`) and macOS read it and, with `continuing: true`, append the build year (`2026` or `2026-2027`). macOS gets the years from `Copyright.xcconfig`, which `dart tool/copyright_xcconfig.dart` writes before every `flutter build macos` (not checked in; `AppInfo.xcconfig` holds the fallback line with the first year). `LICENSE` deliberately stays static at the first year. `python3 tool/check_copyright.py` (CI, job "Analyze") fails if any place carries its own year or if a macOS build skips the generator. For a new start year, change only `firstYear` and `LICENSE`.

### Task runner: `tool/task.dart`

One entry point for all systems (Windows, Linux, macOS), without extra programs:

```bash
dart tool/task.dart help           # all tasks
dart tool/task.dart check          # format, analyzer, tests, like CI
dart tool/task.dart test test/tool/task_test.dart
dart tool/task.dart web-build      # build, fallback fonts, postbuild
```

| Task | What it does |
|---|---|
| `pub-get` | `flutter pub get --enforce-lockfile` |
| `format`, `format-check` | `dart format`, rewriting files or only checking |
| `analyze` | `flutter analyze --fatal-infos` |
| `test [paths]` | `flutter test`, all files or the ones you name |
| `gen-l10n` | `flutter gen-l10n` |
| `store-metadata [--write]` | Check the store metadata or regenerate it from `docs/STORE-LISTINGS.md` |
| `web-build` | Web build as in CI (needs `config/app.json`) |
| `check` | `format-check`, `analyze` and `test` in sequence |

Use `dart tool/task.dart` on purpose, not `dart run`. `dart run` also builds the native-asset hooks of the dependencies (Rust on Windows, GTK on Linux) and takes a long time for that. The runner itself uses only `dart:` libraries.

### Dev container

`.devcontainer/` sets up a Linux environment in VS Code (the "Dev Containers" extension) or in GitHub Codespaces: Ubuntu 24.04 (base image pinned by digest), Flutter from the official archive with a verified SHA-256, the Linux build packages from `.github/actions/linux-deps` and the Dart and Flutter extensions. `flutter pub get --enforce-lockfile` runs when the container is created.

What the container can do: analysis, tests, formatting, web build, Linux desktop build (headless, so build without launching). What it cannot do: Android (no Android SDK included), Windows, macOS and iOS. For those you need the matching machine. Dependabot keeps the base image digest up to date. **The container has not been built on a machine yet** (no Docker so far). The first build will show whether the packages and the checksum are correct.

### Store texts and fastlane structure

`docs/STORE-LISTINGS.md` is the source of truth for the store texts. `fastlane/metadata/` (Google Play under `android/<language>/`, App Store under `<language>/`) is generated from it:

```bash
dart tool/task.dart store-metadata --write   # after every text change
dart tool/task.dart store-metadata           # check
```

`test/tool/store_metadata_test.dart` checks character limits (Google Play: 30 / 80 / 4000, App Store: 30 / 30 / 4000, keywords 100 bytes), completeness in German and English, and that both sides match. The sources of the limits are in the header of `tool/store_metadata.dart`. fastlane itself is not installed and not needed, because the pipelines upload without fastlane ([stores-pipelines.md](stores-pipelines.md)). The structure only follows the file names of `supply` and `deliver`, so a later switch needs no rework. The details for the stores' privacy forms are in [STORE-PRIVACY-DISCLOSURES.md](store-privacy-disclosures.md).

### UI library: material_ui

The app imports `package:material_ui/material_ui.dart` and **not** `package:flutter/material.dart`. This applies to all files under `lib/` and `test/`. Localization delegates come from `material_ui` (`GlobalMaterialLocalizations.delegates`).

### Windows: Rust and MAX_PATH

- `smtc_windows` (Windows media controls) is connected through `flutter_rust_bridge` and builds Rust code. Without Rust (`rustup`, path `%USERPROFILE%\.cargo\bin`), `flutter build windows` fails.
- `pubspec.yaml` has a `dependency_overrides` entry pinning `flutter_rust_bridge: 2.11.1`. `smtc_windows` was generated against this version, and newer ones break the bridge's runtime check. When you update, test it. Do not bump it blindly.
- The Windows build fails on long paths (MAX_PATH, 260 characters), for example in a deeply nested Git worktree. Fix: build from a **short copy**.

```powershell
git worktree add C:\lf29 <branch>
cd C:\lf29
flutter build windows --release --dart-define-from-file=config/app.json
cd ..
git worktree remove --force C:\lf29
```

  Alternatively, shorten the path or enable long paths in Windows (registry value `LongPathsEnabled`). CI uses a short checkout path.

## Configuration: `--dart-define-from-file`

All runtime settings arrive at build time through `--dart-define-from-file=config/app.json`. The file is generated from `config/app.yaml` and `config/features.yaml` (templates `*.example.yaml`) with `dart run tool/check_config.dart --defines config/app.json`. All three are in `.gitignore`. See [Configuration](configuration.md).

```bash
cp config/app.example.yaml config/app.yaml
dart run tool/check_config.dart --defines config/app.json
flutter run -d windows --dart-define-from-file=config/app.json
```

| Key | Meaning |
|---|---|
| `APP_ENV` | Environment (the version comes from the release) |
| `WEB_BASE_URL` | Base for share links and the canonical URL, default `https://app.linefm.de` |
| `UMAMI_URL`, `UMAMI_WEBSITE_ID`, `SENTRY_DSN`, `SENTRY_ENVIRONMENT`, `FIREBASE_*` | Telemetry, see [telemetry.md](telemetry.md) |
| `WS_ENABLED` | laut.fm WebSocket, default `false` (see below) |
| `GSC_VERIFICATION` | Search Console token for the web version |
| `TRUST_GRIDINSOFT_URL` | Link for the Gridinsoft badge, empty = no badge |
| `TRUST_TRUSTPILOT_URL`, `TRUSTPILOT_BUSINESS_UNIT_ID`, `TRUSTPILOT_TEMPLATE_ID` | Come from `config/trustpilot.yaml` (not from `app.yaml`), empty = Trustpilot off, see [Configuration](configuration.md#trustpilot) |

The values are readable in the binary. Do not put secrets in them. Without telemetry values the app sends nothing.

## Building

| Target | Command |
|---|---|
| Android APK | `flutter build apk --release --dart-define-from-file=config/app.json` |
| Android App Bundle | `flutter build appbundle --release --dart-define-from-file=config/app.json` |
| Windows | `flutter build windows --release --dart-define-from-file=config/app.json` |
| Web | see [hosting-overview.md](hosting-overview.md): `flutter build web --release --wasm --no-web-resources-cdn ...`, then `dart run tool/web_postbuild.dart build/web` |
| Linux, macOS, iOS | `flutter build linux`, `macos`, `ipa` (untested) |

- Android signs only if `android/key.properties` exists. Otherwise you get an unsigned release. Details: [packaging/android/SIGNING.md](../../packaging/android/SIGNING.md).
- Packaging for distribution (own Windows installer in `installer/windows`, MSIX, Flatpak, Snap, DMG, iOS export): [packaging/README.md](../../packaging/README.md).
- `flutter build` rewrites `lib/l10n/gen/*` with different line endings. Do not commit these changes. Revert them.
- App icons are generated from one source with `tool/generate_icons.sh` (source `assets/branding/source/`). The icon is scaled technically, not altered.
- Translations: `lib/l10n/app_de.arb` is the template and `app_en.arb` the second language. `flutter gen-l10n` generates `lib/l10n/gen/`. Every key must exist in both languages (a CI job and `test/app/language_test.dart` check this). New visible text always goes into the ARB files, never into the code as a literal. Text without a BuildContext (alarm, tray, car menu) gets `systemLocalizations()` from `lib/l10n/system_l10n.dart`. That function respects the language chosen in the settings.

## Tests

```bash
dart format --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
```

- CI also checks the Python tools in `tool/` and their tests in `test/tool/` with Pyright (mode `standard`, `pyrightconfig.json`, version pinned through `tool/pyright/package-lock.json`). Locally: `cd tool/pyright && npm ci --ignore-scripts && npx --no-install pyright --project ../../pyrightconfig.json`. Fix type errors in the code. Do not suppress them with ignore comments.
- `test/` mirrors the structure of `lib/`: `domain`, `data`, `services`, `features`, `platform`, `ui`, `app`, `tool`. Network fixtures live in `test/fixtures/`.
- Test what protects you: logic, parsers, rules, alarm calculation, sleep timer, deep links, persistence, wiring. Test pure appearance only through goldens.
- Services are replaced with fakes through providers (see `test/app/app_host.dart` and `test/features/feature_host.dart`). Tests never use the real network.
- Goldens (image comparison) cover the core components in dark and light: station card, play button, mini player, player, favorites heart with badge, settings switch, buttons, section heading, dialog, sheet, app frame (header, navigation) and settings, plus history and favorites. Files: `test/ui/components_golden_test.dart`, `test/app/shell_golden_test.dart`, `test/features/history_favorites_golden_test.dart`. The images for each test sit next to it as `goldens/<name>_dark.png` and `goldens/<name>_light.png`.

### Updating goldens

Reference images depend on the platform's rasterization. They are therefore valid only where they were created: on the CI runner of the job "Golden tests (Windows)" (`windows-latest`). The tests carry the tag `golden` (`dart_test.yaml`) and end in `_golden_test.dart`. The normal test job skips them.

- Locally they run through (layout, no exceptions) but compare no pixels, so they do not turn red by mistake. The log shows the message "Golden comparison skipped". Set `GOLDENS=1` (PowerShell: `$env:GOLDENS=1`) to force the comparison locally too. On Windows 11 the images were byte-identical to the CI images when this was introduced. On other systems, expect differences.
- Fixed conditions make the images reproducible: real app fonts from the font manifest (not Ahem), fixed window size at pixel ratio 1, marquee text off, no network images (fakes, station logos without network), and stations without a loadable logo show their abbreviation.
- After an intended change to the appearance:
  1. Push the branch. The job "Golden tests (Windows)" turns red and uploads the artifact `golden-kandidaten` (all images, regenerated on the runner) and `golden-failures` (differences per image).
  2. Download the artifact with `gh run download <run-id> -n golden-kandidaten -D tmp-goldens` and copy the PNGs to `test/**/goldens/`.
  3. Review the images in the diff, commit only the intended changes and push. The job turns green.
- Alternatively, on Windows 11 locally: `flutter test --update-goldens test/ui/components_golden_test.dart` (one file at a time), review the images and commit them. CI stays authoritative. If it does not match, the artifact wins.
- A new golden test needs the tag (`@Tags(<String>['golden'])` and `library;` at the very top), the file name `*_golden_test.dart` and `setUpAll(prepareGoldens)` from `test/golden_support.dart`.

### Windows integration test

`integration_test/windows_app_test.dart` starts the real app in a real Windows window (network fakes for laut.fm, no audio). It checks station switching, language switching with a fixed rail width, and the custom title bar (maximize, double-click, minimize, close to tray, set size). It runs only in CI (workflow `itest-windows.yml`, on change proposals and manually), not locally. The images for each step are in the artifact `windows-itest-screens`: `gh run download <run-id> -n windows-itest-screens -D tmp-itest`. It does not cover dragging, docking and snap layouts (real mouse input from the operating system).

### Coverage

The CI job "Tests" measures line and branch coverage and requires 100 % in every measured file (gate in the step "Evaluate coverage (100 % gate, per file, HTML)"). You do not need it locally. Run it only in CI.

- Six sources are measured, each on its own at 100 % lines and branches:
  - `lib/` on the VM (`flutter test --coverage --branch-coverage`, without golden tests), plus the import run (`test/zz_coverage_all_test.dart`, generated only in CI), which pulls unloaded files into the figure at 0 %.
  - Compile-time switches (`UPDATER_ENABLED`, `SCREENSHOT_MODE`, `LINEFM_PERF_MARKS`) stay constants so release builds drop the dead code. Tests for the switched-on state carry the tag `define-updater`, `define-screenshot-mode` or `define-perf-marks`; the default run excludes them, a second run passes the matching `--dart-define`, and its hits are added to the default run. Locally: `flutter test --tags define-updater --dart-define=UPDATER_ENABLED=true`.
  - Browser-only files (`*_web.dart`, `package:web`, `dart:js_interop`): tests under `test/web` with `@TestOn('browser')`, measured with `dart test -p chrome --coverage`. `flutter test --platform chrome` produces no coverage. Branch coverage is a structural limit there: `dart test -p chrome` reports line hits only, no branch data. 100 % of the lines stays mandatory and every branch has its own test case, but the branch coverage of these files cannot be proven by a machine. If a `*_web.dart` file is missing from the measurement, the gate fails.
  - Dart tools `tool/*.dart` with `dart test --coverage` (`flutter test` reports `lib/` only). These tests import `package:test/test.dart`.
  - The setup UI `installer/ui` and every package under `packages/` with `flutter test --coverage --branch-coverage` in their own folder.
  - Python tools `tool/*.py` with pytest and pytest-cov over `test/tool` (both test styles). Versions pinned by hash in `tool/coverage/requirements.txt`.
- The only exception is generated code under `lib/l10n/gen/`. It comes from `flutter gen-l10n` and the job "Check translations" checks that it is up to date. Tests for it would test the generator, not the app. There are no other exclusions and no `coverage:ignore` comments.
- Files without measurement data (for example pure exports or constants) are listed in the report under "Without measurement data". The import run loads every VM-loadable file; if one is still missing, it has no executable line.
- Evaluation: `tool/coverage_report.py` (standard library). It merges several lcov files, turns Windows paths (backslashes, absolute paths) into relative paths, drops branches without a line record (genhtml aborts otherwise) and writes `summary.md`, `total.txt`, `unmeasured.txt` and `lcov.filtered.info`.
- Report: a table per part in the job summary, an HTML report for `lib/` in the artifact `coverage-html`, raw data and reports of all parts in `coverage-lcov`.
- Check "Coverage darf nicht sinken" (coverage must not drop): on change proposals the job also compares the line coverage of `lib/` with the last successful main run (tolerance 0.10 percentage points).
- To reproduce the evaluation locally (with an existing `lcov.info`, also on Windows): `python tool/coverage_report.py --lcov coverage/lcov.info --scan lib --min 100 --out coverage/report`.

- Heavy builds (APK, Windows, web) do not run in parallel with `flutter test`, which needs a lot of memory.
- A live probe of the laut.fm interface is in `tool/dev/now_playing_probe.dart`.

## CI for stacked change proposals (stacks)

A stack created with `gh stack` consists of `stack/…` branches that build on each other. The top change proposal contains all changes of the ones below it. So that not every change proposal in the stack starts the complete CI with about 60 jobs, the following applies:

- Every change proposal runs the nine required checks of the ruleset `main-schutz` in full: Analyze (format + analyzer), Tests, Golden tests (Windows), Check translations, Web build (smoke), axe (WCAG 2.2, Web), CodeQL actions, OSV (pubspec.lock, a11y tool), Secret scan (gitleaks). They have no stack condition and are never skipped.
- Heavy jobs without required status (platform builds, macOS, iOS, emulator, performance, Lighthouse, probes, DAST, load, Flatpak, Snap, widget evidence, release check) run for a change proposal from a `stack/…` branch only if it carries the label `full-ci`. The label belongs on the top change proposal of the stack.
- Pushes to `main`, schedules and manual starts are not affected.
- The log gates stay green: skipped jobs have no log and are not scanned.
- Set the label before the next push. A label set afterwards restarts only the build workflow. The other workflows see it only on the next push.

## Architecture overview

```
lib/
  main.dart        startup order, runApp with productionOverrides
  app/             app shell, providers, shell (navigation), PlayerController
  core/            configuration (AppConfig), clock, logging, Result
  domain/          data models and pure logic without a Flutter dependency
                   (station, track, favorites, alarm rules, sleep timer, settings)
  data/            laut.fm REST with HTTP cache, iTunes covers, live-data engine, storage
  services/        interfaces and implementations: audio, alarm, cast, share,
                   sleep_timer, telemetry, widgets
  platform/        platform bridges: deep links, desktop (tray, window, hotkeys),
                   web routes, AirPlay, CarPlay
  features/        screens: stations, player, mini_player, history, favorites,
                   settings, alarm, legal, consent, loader, storage_notice
  ui/              design system (light and dark theme, tokens, fonts), widgets, gallery
  l10n/            ARB files and generated code
android/ ios/ macos/ windows/ linux/ web/   platform projects
packages/linefm_firebase                      optional Firebase package (not in pubspec)
deploy/  server configuration for web hosting
packaging/  installers and store packages
tool/    generators and tools: icons, legal texts, web postbuild, Firebase switch,
         store metadata (store_metadata.dart), task runner (task.dart)
```

### Providers (Riverpod)

State management is `flutter_riverpod` 3. All providers live in `lib/app/providers.dart`.

- The **defaults are stubs** without network (`StubLautApi`, `NoopArtworkService`, `FakeNowPlayingRepository`). That lets tests and previews start without any setup.
- `main()` replaces them through **`productionOverrides(...)`** with the real services: the laut.fm client with cache, iTunes covers with a persistent cache, the live-data engine, system sharing, alarm and sleep-timer services, Chromecast, widget sync. Your own services go in as another override.
- Storage (`lib/data/storage/`): without a confirmed storage notice, `SharedPrefsStore` writes nothing and reads defaults. There are two exceptions that are saved permanently at once, even without confirmation, and are listed in `PrefsKeys`: "Load covers: off" (`privacyPreferences`) and the chosen app language (`explicitChoices`, only a value that differs from the system language). Both survive the withdrawal of the confirmation. "Delete storage" (`clearAll`) resets the language, while "Load covers: off" stays. New exceptions need a justification under § 25 (2) no. 2 TDDDG and a paragraph in `assets/legal/*/privacy.json` (then run `dart run tool/gen_legal_html.dart`).
- Before `runApp`, `main()` calls fixed init functions in this order: font licenses, configuration, `initAudio`, `initDesktop`, storage, telemetry including error handlers, `initAlarm`, `initCast`, `initHomeWidget`, `initDeepLinks`.
- Playback: `PlaybackService` wraps `just_audio` and `audio_service` (background, lock screen, media keys, Android Auto tree). Windows and Linux use `just_audio_media_kit` (`media_kit`), and Windows additionally gets media controls through `smtc_windows`.
- Live data: `LiveNowPlayingRepository` keeps the title per station current (see the WebSocket decision below).
- Platform code is separated by conditional imports (`*_io.dart`, `*_web.dart`, `*_stub.dart`), so web does not fail on `dart:io`.

### Adding a feature

1. Model and logic in `domain/`, with a test.
2. Service interface in `services/` or `data/`, with a fake for tests.
3. Provider with a stub in `providers.dart`, real service in `productionOverrides`.
4. Screen in `features/`, texts in both ARB files.
5. `dart format`, `flutter analyze --fatal-infos`, `flutter test`.

## Custom window title bar (desktop)

Windows, Linux and macOS show a custom bar in the app design instead of the system bar: logo (the motif of the app icon), the name "LINEFM RADIO" in Syncopate, `background` color like the header below it, dark and light. Web and mobile are not affected.

- Structure: `lib/platform/desktop/title_bar.dart` (widget), `window_caption.dart` (platform-neutral interface `WindowCaptionControls`, fakes in tests), `window_caption_impl.dart` (implementation with window_manager 0.7 / nativeapi). `DesktopHost` places the bar above the app. The tree around the app stays the same in every state.
- Hiding the system bar: `WindowManagerDesktopWindow.init` calls `setTitleBarStyle(TitleBarStyle.hidden)`. If that fails, the system bar stays and the app draws no bar of its own (`CaptionStyle.none`). The native window title ("LINEFM | Radio", taskbar, Alt+Tab, single-instance lookup in the runner) stays unchanged.
- Windows: custom buttons for minimize, maximize/restore and close (46 × 40, hover 8 %, pressed 12 %, close in red `#C42B1C`, inactive window dimmed). nativeapi leaves `WS_CAPTION`/`WS_SYSMENU` in place and gives only the top band to the content. Windows 11 frame, shadow and rounded corners, resizing on all edges (top via hit test), docking and Alt+Space stay. When maximized, the content fits the work area (no 8 px overhang). `MaximizeButtonArea` reports the maximize button as `HTMAXBUTTON`, so the Windows 11 snap layouts appear on hover. Dragging, double-click (maximize/restore) and right-click (system menu) come from `DragToMoveArea`. No custom code is needed in the runner.
- Closing: the button triggers the same close request as the system bar (`windowManager.close()` → `onWindowClose`): to tray or quit, depending on the setting.
- Linux: the GTK decoration is gone (nativeapi hides the header bar or turns the decoration off, `linux/runner` stays unchanged). Because the window frame is then missing under X11, `DragToResizeArea` provides 6 dp wide handles on edges and corners (off when maximized, in full screen and in the mini window). Under Wayland, the compositor moves and resizes the window through the same calls. The app draws no shadow there.
- macOS: title bar transparent and hidden, the traffic lights stay native on the left. The bar is 28 pt high (system height, so the traffic lights sit centered). Logo and name start at 78 pt. Double-click follows the system setting (zoom/minimize).
- Full screen and mini window: in full screen the bar is gone. The mini window (frameless) shows no bar. When you switch back, `exitMini` restores the hidden style.
- Keyboard and screen reader: as with native title bars, Tab runs only through the app (the navigator keeps focus in its area), so the bar never comes before the main content. Window actions by keyboard go through the system: Alt+Space (system menu), Win+arrow keys, Alt+F4. Screen readers reach the buttons through their semantics (a button with a name). The buttons also respond to Enter and Space when they have focus. Names and tooltips come from the ARB keys `windowMinimize`, `windowMaximize`, `windowRestore`, `windowClose` and follow the chosen app language. Logo and name are hidden from screen readers. The system reads out the window title.
- Tests: `test/platform/desktop/title_bar_windows_linux_test.dart`, `test/platform/desktop/title_bar_macos_host_test.dart`.

## Deep links: paths per platform

Format: `linefm://play?station=<slug>` and `https://app.linefm.de/?station=<slug>` (any path). Valid slugs are in `lib/domain/stations_catalog.dart`. Everything runs through `DeepLinks.dispatch` in `lib/platform/deep_links.dart`, with a buffer for cold start and a filter against duplicate delivery (2 seconds). Unknown stations and foreign schemes (for example `javascript:`) are discarded.

| Platform | Path |
|---|---|
| Web | Start address (`Uri.base`), evaluated by the `PlayerController` at startup. The page uses path URLs (`web_routes.dart`, `pushState`). |
| Android | Own channel `de.linefm.app/deep_links` in `MainActivity` (start link and running links). Flutter's own deep linking is turned off (`flutter_deeplinking_enabled=false`), so nothing arrives twice. Intent filters for `linefm://play` and `https://app.linefm.de`. `autoVerify` is off until `assetlinks.json` is on the server (see [setup-guide.md](setup-guide.md), section 2.8). The home screen widget is a source as well. |
| iOS | Scheme `linefm` in `Info.plist`. On cold start the framework reports the link through `PlatformDispatcher.defaultRouteName`, while running through `didPushRouteInformation` (`DeepLinkObserver`). Universal links: `Runner.entitlements` contains associated domains (`applinks:app.linefm.de`), the AASA template is in `web/.well-known/apple-app-site-association`, and the web postbuild fills in `APPLE_TEAM_ID`. Not tested on a device yet. |
| macOS | Scheme `linefm` in `Info.plist`. Delivery as on iOS, untested on a Mac. |
| Windows | Link as a start argument. A second instance (mutex per user session) hands its arguments to the first and brings that window to the front. `DeepLinks.dispatchFromArguments(args)`. The installer registers the scheme `linefm://`. |
| Linux | Start argument through the `.desktop` file. Single-instance handling exists only on Windows. |

Tests: `test/platform/deep_links_test.dart`, `android_deep_links_test.dart`, `web_routes_test.dart`.

## Android: back gesture, languages, edge-to-edge

- targetSdk comes from Flutter (`flutter.targetSdkVersion`, so API 36 with Flutter 3.50). `compileSdk` is fixed at 37 (`android/app/build.gradle.kts`). After a Flutter update, check whether the value has changed and look at the points below again.
- Edge-to-edge: from targetSdk 35, Android draws every app under the status and navigation bars. From API 36 you can no longer turn that off. Flutter draws edge to edge anyway, and the shell keeps content away from the bars with `SafeArea`. New screens need this too, otherwise buttons end up under the gesture bar.
- Predictive back: `android:enableOnBackInvokedCallback="true"` in the manifest. The shell uses `PopScope` (`canPop` only on the station list), which works with the gesture. The test "Vorhersagbares Zurueck" in `test/app/shell_phone_test.dart` replays the gesture through the channel `flutter/backgesture`. Do not use `WillPopScope`, it breaks the gesture.
- Per-app languages: `res/xml/locales_config.xml` lists de and en (Android 13+, Settings > Apps > Language). If a language is added under `lib/l10n/`, add it there too. The language choice in the app (Settings) is independent of this: without your own choice, the system language or the system's per-app language applies, and the choice in the app takes precedence over the system language.

## laut.fm: WebSocket deliberately off

The WebSocket `wss://api.laut.fm/song_change.ws.json` reports track changes for **all** stations on the platform. Measured on 19.11.2026:

- about **130 MB per hour** of traffic,
- 99.97 percent of it belongs to other stations that the app does not show.

That is not acceptable for mobile data and battery. So `WS_ENABLED` is `false` by default and applies on **all** platforms. Instead:

1. `ends_at` timer for the active station: fetch three seconds after the announced end of the track (wait at least 10 seconds, at most 10 minutes).
2. Polling every 60 seconds in the foreground (`current_song` of all stations, `last_songs` and `listeners` of the active station). In the background, only for the active station and only during playback.
3. Live shows with no known end (presenter segments): fetch every 30 seconds.
4. Responses are cached (the API returns about 121 seconds of cache). The code is still there, only the switch is off. If you turn it on with `WS_ENABLED=true`, you also get a traffic guard.

As a result, a title appears up to a few seconds later than with the WebSocket. The stream's ICY metadata is readable only on Android, iOS and macOS, so titles come from the API everywhere.

## Google Cast: open bug in the plugin

The app starts the Cast SDK only on the first tap on the Cast button (`initCast`). But on Android the plugin `flutter_chrome_cast` 2.0.0 calls `CastContext.getSharedInstance(appContext)` in `onDetachedFromEngine` (`android/src/main/kotlin/com/felnanuke/google_cast/CastContextMethodChannel.kt`, line 139) to unregister a listener. If that runs without Cast having been used before, exactly this call initializes the SDK, which means when the app exits.

Decision: no fork of the plugin. The privacy policy (section 7) names the exception. Upstream request to the plugin: in teardown, call `CastContext.getSharedInstance()` only if the context is already initialized (own flag, or `CastContext.getSharedInstance()` without a context argument inside try/catch). With every update of `flutter_chrome_cast`, check this spot again and adjust the privacy policy as soon as it is fixed.

## Further documents

- Operations: [Runbook](runbook.md) (deploy, rollback, recovery, uptime monitor), [Incidents](incident.md), [Threat model](threat-model.md)
- Architecture decisions: [adr/](adr/README.md)
- Competitor comparison: [COMPETITORS.md](competitors.md)
- Web hosting: [hosting-overview.md](hosting-overview.md) with [nginx](hosting-nginx.md), [Traefik](hosting-traefik.md), [Cloudflare](hosting-cloudflare.md), [Plesk](hosting-plesk.md)
- Telemetry and self-hosting Umami and GlitchTip: [telemetry.md](telemetry.md)
- Packaging and signing: [packaging/README.md](../../packaging/README.md)
- Release gate: [release-checklist.md](release-checklist.md)

## Web manifest (PWA)

Besides the icons, `web/manifest.webmanifest` contains `screenshots` and `shortcuts`.

- **Screenshots** (`web/screenshots/`): copies of the golden images `shell_stations_390_dark.png` (390x844, `form_factor: narrow`) and `shell_rail_1280_de_dark.png` (1280x800, `form_factor: wide`). Chrome shows them in the richer install prompt. Requirements follow web.dev ("Richer install UI") and MDN (`screenshots`): PNG/JPEG/WebP, edge length 320 to 3840 px, the longer side at most 2.3 times the shorter, the same aspect ratio per `form_factor`. They are stored as WebP (quality 60) because the image budget in `tool/perf/bundle_budget.json` does not allow for PNG. If the interface changes, regenerate the golden images and replace the copies: `magick <golden>.png -strip -quality 60 -define webp:method=6 web/screenshots/<name>.webp`.
- **Shortcuts**: four entries (+MAIN, +RAP, +GAMING, +LOFI) with `url: ./?station=<abbreviation>`. This is the web deep link that `DeepLinks` evaluates at startup (`lib/platform/deep_links.dart`). The icons `web/icons/shortcut-<abbreviation>.webp` (96x96, the minimum size for shortcut icons) are scaled-down station logos from `assets/images/stations/`. Android shows at most four shortcuts, so Radio3FM and FobFM are left out.
- **`related_applications`**: deliberately omitted, and `prefer_related_applications` stays `false`. While the apps are live in no store, there is nothing to link to, and setting `prefer_related_applications: true` would suppress installing the PWA. Decide again only after the store release (entry with `platform: play` and the package ID). This point stays open until then.
