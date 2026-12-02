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

| Platform | Capture | Status |
|---|---|---|
| Web (shell and information pages) | `tool/screenshots/web_screens.mjs` in the Screenshots workflow | automatic |
| Web app itself | same script with `--app` against a local screenshot build (`SCREENSHOT_MODE`); not in CI, because workflows must never set the mode | by hand |
| Android, iOS, desktop, installers | capture jobs of the platforms place their PNGs into an artifact `shots-<platform>` with the tree above | to be connected per platform |

The capture jobs use the [screenshot mode](screenshot-mode.md), so no image shows third-party titles or covers.

## Gallery, curated set, store formats

- `tool/screenshots/shots.py gallery` writes the gallery (`index.html`, `gallery.css`, `gallery.js`, `manifest.json`): filters, live count, alt text and image sizes for every capture, no inline script (works under the strict content security policy).
- `shots.py curate` copies the curated captures (inventory key `curated`) with flat names (`<platform>-<surface>-<theme>-<lang>.png`).
- `store_formats.py` fits the curated captures into the store sizes of `store_formats.json` (Google Play phone, tablet and TV, App Store iPhone and Mac, Microsoft Store, Flathub). Images are fitted, never stretched or cropped. The sizes come from the store help pages (December 2026) and must be re-checked before an upload.
- The curated set lives on the branch, not in `main`: `main` is protected and a bot commit per merge would trigger the next run.

## Social preview

`tool/screenshots/social_preview.mjs` renders the 1280 by 640 preview from the app icon, the claim and the newest phone and desktop captures (the station logo wall stands in while no capture exists). The file is `social-preview.png` on the branch. GitHub has no API for the repository social preview, so the owner uploads it in the browser (Settings, General, Social preview).

## Checks

- `test/tool/test_screenshots.py`: inventory, naming, coverage, gallery, curated set, store sizes.
- `tool/screenshots/gallery.test.mjs`: Playwright test of the gallery (filters, URL state, alt text, labels). Run: `cd tool/screenshots && npm ci --ignore-scripts && npx playwright install chromium && node --test gallery.test.mjs` (on Windows with `BROWSER_CHANNEL=msedge`).
