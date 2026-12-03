# Screenshots

German version: [Screenshots](../de/screenshots.md).

Screenshots of everything in the project, always only the newest. Every merge to `main` replaces them. Nothing old is kept.

## Where to find them

| Place | Content | Replaced |
|---|---|---|
| [Gallery](https://vectode.github.io/linefm-radio-app/screenshots/) | All captures with filters for platform, language, theme and state | on every Pages deploy |
| Branch `screenshots` | `gallery/` (all captures), `curated/` (small set for README and store texts), `store/<format>/` (store sizes), `social-preview.png`, `COVERAGE.md` | on every merge, as a single orphan commit |
| Run artifact `screenshots-result` | the same content, 14 days | per run |

The branch is recreated from scratch, so old images are gone from it. Only this branch is replaced; `main` stays protected.

## Inventory

`tool/screenshots/inventory.json` lists every surface, state, theme and language that should exist, per platform: Android phone, tablet and TV, iPhone, Windows, macOS, Linux, web, and the installers (Windows, macOS, Linux, including uninstall).

| Platform group | Surfaces | States |
|---|---|---|
| App screens | stations, player, history, favourites, alarm, settings, about, consent, legal, mini player, update | default, plus empty, loading, error where the screen has them |
| Web | start shell, app start, imprint, privacy, license, accessibility, support | default |
| Installers | welcome, options, progress, finish, uninstall | default |

Every surface is expected in light and dark and in German and English, unless the inventory says otherwise (the web shell and the installers are always dark or neutral). File name: `<platform>/<surface>__<state>__<theme>__<lang>.png`.

The run summary of the Screenshots workflow shows the coverage: how many of the expected captures exist per platform. What is missing is listed in `COVERAGE.md` on the branch.

## Who captures what

| Platform | Capture | Output |
|---|---|---|
| Web (shell and information pages) | `tool/screenshots/web_screens.mjs` | `web` |
| Android | emulator, `flutter drive` with `test_driver/screenshots_driver.dart`, debug build in the screenshot mode (application id `de.linefm.app.screenshots`) | `android` (1080x2400), `android-tablet-7` and `android-tablet-10` (1440x2560 through `wm size`), `android-tv` (1080p TV image) |
| iOS | simulator (iPhone Pro, iPad Pro 13 inch), `flutter drive` | `ios`, `ios-ipad` |
| Windows, macOS, Linux | `flutter test -d <system>` of `integration_test/screenshots_test.dart`, written from the Flutter view | `windows`, `macos`, `linux` |
| Installers | widget test of the setup UI (`installer/ui/test/screenshots_test.dart`), mapped by `map_installer.py` | `installer-windows`, `installer-macos`, `installer-linux` |

`integration_test/screenshots_test.dart` drives the real app widgets with the demo data of the screenshot mode through stations, player, history, favourites (filled and empty), settings, alarm and legal, in light and dark and in German and English. Every platform job uploads its captures as the artifact `shots-<platform>`; the publish job merges them.

The demo data source of the screenshot mode can play four situations (`ScreenshotScenario`: normal, loading, error, empty history). The capture test runs the app once per situation, so stations and player are also captured while loading and on error, and the history when empty. The test also opens the consent dialog, scrolls the settings to the about section, shows the mini player and, in builds with `UPDATER_ENABLED=true` (the Windows capture), the update notices "available" and "ready". All of this exists only in the screenshot mode; release builds contain none of it (test `screenshot_providers_test.dart` and the package scan).

Still missing: the DMG window of the macOS installer. The coverage table names every gap.

## Screenshot mode only in this workflow

The screenshot mode is allowed in `screenshots.yml` and nowhere else (owner decision). `tool/check_screenshot_mode.py --config` enforces it in CI: every other workflow, `config/` and `packaging/` must not enable it, and `screenshots.yml` itself must use no secrets, no signing or key material, no release or store build and upload only `shots-*` and `screenshots-result` artifacts. The capture builds have their own application id, so they never touch the regular app. The package scans of the release and store workflows stay in place and fail on any demo marker.

## Gallery, curated set, store formats

- `tool/screenshots/shots.py gallery` writes the gallery (`index.html`, `gallery.css`, `gallery.js`, `manifest.json`): filters, live count, alt text and image sizes for every capture, no inline script (works under the strict content security policy).
- `shots.py curate` copies the curated captures (inventory key `curated`) with flat names (`<platform>-<surface>-<theme>-<lang>.png`).
- `store_formats.py` fits the curated captures into the store sizes of `store_formats.json` (Google Play phone, tablet and TV, App Store iPhone, iPad and Mac, Microsoft Store). Images are fitted, never stretched or cropped. Sizes and the rule behind each one are in that file; they were checked against the official pages on 2 December 2026 (Google Play Console help, App Store Connect screenshot specifications, Microsoft Learn, Flathub guidelines). Flathub forbids edited screenshots ("Do not edit the screenshot, crop it, add text, or include promotional graphics") and wants the native title bar, shadow and rounded corners of a window taken on Linux, at most 1000x700 (2000x1400 HiDPI). So a drawn frame is not allowed; the Linux job photographs the real window instead (`linux_window_shot.sh`: Xvfb, openbox for the title bar, picom for the shadow, window set to 1000x700, shadow made transparent by capturing on black and white) and the format `flathub-desktop` copies that file unchanged. Not yet verified in CI: the rounded corners (openbox and picom's xrender backend may leave them square) and the look of the openbox theme.
- The curated set lives on the branch, not in `main`: `main` is protected and a bot commit per merge would trigger the next run.

## Social preview

`tool/screenshots/social_preview.mjs` renders the 1280 by 640 preview from the app icon, the claim and the newest phone and desktop captures (the station logo wall stands in while no capture exists). The file is `social-preview.png` on the branch. GitHub has no API for the repository social preview, so the owner uploads it in the browser (Settings, General, Social preview).

## Checks

- `test/tool/test_screenshots.py`: inventory, naming, coverage, gallery, curated set, store sizes.
- `tool/screenshots/gallery.test.mjs`: Playwright test of the gallery (filters, URL state, alt text, labels). Run: `cd tool/screenshots && npm ci --ignore-scripts && npx playwright install chromium && node --test gallery.test.mjs` (on Windows with `BROWSER_CHANNEL=msedge`).

## Flathub: links pinned to a tag

Flathub does not accept screenshot links to a branch, and the branch `screenshots` is replaced on every merge. The metainfo in the repository points at the branch (`raw.githubusercontent.com/.../screenshots/store/flathub-desktop/...`). On every release the job `pin-screenshots` of `flathub-prep.yml` creates the tag `screenshots-<version>` on the branch commit of that moment, and `prep` rewrites the links in the Flathub copy of the metainfo to that tag and checks that every image answers. The tag keeps the commit and the images reachable. The tag ruleset `release-tags` only covers `refs/tags/v*`, so `screenshots-*` tags are not blocked (checked 2 December 2026); the branch ruleset covers only the default branch.
