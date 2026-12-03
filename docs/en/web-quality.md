# Web quality: PageSpeed, Seobility, WebsiteScorer

German version: [Webqualität](../de/web-quality.md).

The web app is measured with three public tools on every web deploy. Target: 100 or the best reachable value, and clearly ahead of comparable radio web players. Measurement basics are in [Performance](performance.md), section "Public web quality checks".

## What runs automatically

| Check | Where | Gate |
|---|---|---|
| PageSpeed Insights API, mobile and desktop, four categories | job "Web quality gate" of `pages.yml` after each deploy | performance 95 or more, other categories 100 |
| Competitor comparison (radio.de, radio.net, laut.fm, tunein.com) | job "Competitor comparison" of `pages.yml`, started by hand (workflow input `competitors`) | fails when LINEFM is behind any competitor in any category (`tool/perf/competitors_table.py`) |

## What is measured by hand

Seobility and WebsiteScorer have no free API, and PageSpeed runs without a key in the owner's browser as well. After a deploy that changes the web output, the owner runs them in Edge:

1. PageSpeed: <https://pagespeed.web.dev/>, URL of the Pages site, mobile and desktop.
2. Seobility: <https://www.seobility.net/de/seocheck/>.
3. WebsiteScorer: <https://websitescorer.com/>.
4. Enter the date, the commit and the scores in the table below, and list every finding that stays with a reason.

| Date | Commit | PageSpeed mobile / desktop (Perf, A11y, BP, SEO) | Seobility | WebsiteScorer | Findings that stay, with reason |
|---|---|---|---|---|---|
| 2026-11-25 (baseline) | pre-fix | 65 / 62, 100, 77, 100 | 61 % | Performance 85, SEO 91, Mobile 90, Accessibility 93, Security 76, Content 53, Conversion 35 | see the findings below |
| open | | | | | measurement after the deploy of this change |

## Fixes in the web shell

The static start page (`web/index.html`) is what crawlers and the checks see before the app starts. Findings from the baseline and what was done:

| Finding | Fix |
|---|---|
| No skip link, no navigation landmark | skip link to the start button, legal links inside a `nav` landmark (`main` was already there) |
| About 79 words, one heading | crawler-visible sections (stations, features, platforms) with headings in German and English, in the DOM and the accessibility tree but not painted (unchanged first paint, so LCP and TBT stay) |
| Privacy link, contact route, call to action | privacy and support links and the start button are in the shell |

## What only own hosting can fix

GitHub Pages cannot set response headers or redirects. These findings stay on the Pages URL and are fixed on `app.linefm.de` with the configs in `deploy/`:

- www to non-www 301 redirect, HTTP to HTTPS redirect
- Content-Security-Policy, X-Content-Type-Options, framing protection, Referrer-Policy, Permissions-Policy
- `robots.txt` and `sitemap.xml` at the host root (on Pages they live in the sub path)
- cache lifetimes beyond the fixed 10 minutes

Off-page factors (backlinks, mentions) grow with real publication and cannot be coded.
