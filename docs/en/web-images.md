# Web share images

Every web page has its own preview image for links shared in messengers and social networks: one Open Graph image (1200 × 630) and one Twitter/X image (1200 × 600) per page and language. German version: [Vorschaubilder der Webseiten](../de/web-images.md).

| Page | German | English |
|---|---|---|
| Start (`/`) | `og-start-de.png`, `twitter-start-de.png` | no separate English page |
| Imprint (`/legal-notice/`) | `og-legal-notice-de.png`, `twitter-legal-notice-de.png` | `og-legal-notice-en.png`, `twitter-legal-notice-en.png` |
| Privacy (`/privacy/`) | `og-privacy-de.png`, `twitter-privacy-de.png` | `og-privacy-en.png`, `twitter-privacy-en.png` |
| License (`/license/`) | `og-license-de.png`, `twitter-license-de.png` | `og-license-en.png`, `twitter-license-en.png` |
| Accessibility (`/accessibility/`) | `og-accessibility-de.png`, `twitter-accessibility-de.png` | `og-accessibility-en.png`, `twitter-accessibility-en.png` |
| Support (`/support/`) | `og-support-de.png`, `twitter-support-de.png` | `og-support-en.png`, `twitter-support-en.png` |

## Where they come from

- `tool/media/social_images.json` lists the pages, sizes, claims and labels.
- `tool/media/generate.mjs` renders the images with Playwright from the real assets (app icon, station logos, Syncopate and Poppins fonts) into `web/social/`. Each image is checked for text overflow and for elements outside the frame. No image shows a version number.
- The images are dark only: a shared link shows one image, whatever theme the reader uses.
- The meta tags of the legal and information pages come from `tool/gen_legal_html.dart`. The start page carries them in `web/index.html`, and its structured data uses the same image.

To render them again locally:

```sh
cd tool/media
npm ci --ignore-scripts
npx playwright install chromium   # or pass --channel=msedge on Windows
node generate.mjs --quantize   # needs ImageMagick (magick) for the committed copy
```

## Checks and releases

- `tool/check_social_images.py` (run by the Python tests in CI) checks that every page points to an existing image of the right size with an absolute URL on `https://app.linefm.de`, that `web/social/` holds no extra files and that hreflang links both languages.
- Every release renders the images again in the `web-images` job of `release.yml`. The ZIP `linefm-radio-<version>-web-images.zip` gets a checksum, provenance and a cosign bundle like every other release file. The web build ships the committed copy from `web/social/`.
