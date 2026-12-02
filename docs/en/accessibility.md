# Accessibility statement (draft)

German original: [ACCESSIBILITY.md](../ACCESSIBILITY.md).

A short version in German and English with known gaps and the reporting route: [ACCESSIBILITY.md](../../.github/ACCESSIBILITY.md).

This text is a voluntary draft. Whether LINEFM Radio needs a statement under the Barrierefreiheitsstärkungsgesetz (BFSG, the German Accessibility Strengthening Act) has not been clarified (see [release-checklist.md](release-checklist.md), section A4). It is a preliminary check and does not replace legal advice. Agree it with a lawyer or the responsible body before publication.

Status of the check: 19 November 2026. The web version (Chromium, Wasm build) was checked automatically with axe-core 4.14.0 (WCAG 2.0 to 2.2, levels A to AAA, and best practices) and by hand with the keyboard and the accessibility tree. axe ran over stations, player, history, favorites, settings, alarm, about, the dialogs "Clear storage" and "Enter time" and the pickers "Sleep timer" and "Export favorites" at 390 and 1280 px, each light and dark, plus the legal notice and privacy policy in German and English: 58 runs, no violations. axe could not decide 54 checks itself ("incomplete"): contrast of text on images (covers, logos) and the missing skip link in dialogs; the colour values for these are verified by test (`test/ui/theme/contrast_test.dart`). Found and fixed along the way: the "Clear storage" dialog had no accessible name, the bottom navigation bar in the phone layout could not be activated with a screen reader, the pickers were only called "Dialog", and the dial of the time dialog had unlabelled controls (on the web there is therefore only the text input). Device tests with TalkBack, VoiceOver and NVDA have **not** been run yet.

## Our goal

LINEFM Radio should be usable without a mouse, with a screen reader, with strong magnification and with low vision. The standard is WCAG 2.2 level AA and, where feasible, AAA. For apps, EN 301 549 applies as well.

## What works today

- All functions can be reached with the keyboard, and the order follows the screen. In the phone layout: header, content, notices, player, navigation at the bottom. In the wide layout: navigation on the left, header, content, notices, player on the right. Tab and Shift+Tab do not get stuck in any area; for the exception at the end of the page see "Known limitations".
- The areas are marked as landmarks (main content, navigation, player, header, notices).
- Text colours in the app reach at least 4.5:1 in the calculation from the colour values, and the main text is at 15:1 to 18:1 (light and dark). One exception is the value for a red heart icon on a raised surface in the light scheme, at about 4.2:1; this is a control and meets 3:1, but not 4.5:1 for text.
- Light and dark mode, also following the system setting.
- The web version was viewed at 320, 390 and 1280 px width, light and dark (screenshots in the quality round). A full check for horizontal scrolling at 400 percent zoom is still pending.
- The loading state of the start page is marked as a status for screen readers. Names and roles of the controls in the app are present in the accessibility tree, but have not yet been listened through with a real screen reader.
- The animated loading dots on the start page stand still when the system reports "reduce motion".
- German and English, and the language of the page is marked up.

## Known limitations

We know about these points and have not fixed them yet.

| Area | Limitation | What we do |
|---|---|---|
| Web | Flutter renders the interface onto a canvas. Contrast checks by tools are only partly possible there, so we calculated the values from the colour values | Manual check with a screen reader is pending |
| All platforms | TalkBack (Android) only partly checked: in the emulator TalkBack focuses the app, but a full run with swipe gestures is pending. Not checked with VoiceOver (iOS, macOS) and NVDA (Windows) | Report in [device tests](../DEVICE-TESTS.md), release checklist B10 |
| Android | At 200% system font size, the labels of the bottom navigation run into each other | Device tests, will be fixed |
| Radio alarm | The alarm rings on time, also in Doze mode. The system dialogs (alarm, full screen) have not been checked with a screen reader | [Device tests](../DEVICE-TESTS.md) |
| Web | When you tab past the end of the page, focus briefly lands on unlabelled Flutter elements without function before it starts again at the top. How many there are depends on the view and browser | Behaviour of Flutter web, being watched |
| Livestream | Radio has no subtitles. There is text for titles and stations, but no transcripts for spoken content | This is up to the programme of laut.fm or the stations |

## Feedback and contact

If a part is not accessible to you, write to us: {{BARRIEREFREIHEIT_KONTAKT}}. Please briefly describe which device and which assistive technology you use. We reply within {{BARRIEREFREIHEIT_ANTWORTFRIST}}.

For complaints, the responsible body is: {{SCHLICHTUNGS_BZW_MARKTUEBERWACHUNGSSTELLE}}. The text must be checked against the body that is actually responsible before publication.

The operator fills in the three placeholders in this section. As long as one is open, the release build aborts (`tool/gen_legal_html.dart --strict`).

## How we keep checking

- Automatically on every change proposal and every push to `main`, effective only after the merge of `p28-integration` (that is where `a11y.yml` lives; it is not on `main` yet): the workflow `a11y.yml` builds the web version and runs axe-core over the views named above (script `tool/a11y/run.mjs`). It fails on every violation, whatever the level, and when a view or dialog cannot be reached. What axe cannot decide is in the report and in the summary of the run. The report with commit ID and screenshots is attached to the run as an artifact. Since the end of November 2026, licence, support and the accessibility statement (German and English) are also among the checked pages; the statement can also be reached from the footer of the settings in the app. Lighthouse does not run there but in `performance.yml`: the step "Lighthouse static pages" requires 100 for accessibility, best practices and SEO on the same static pages (`tool/perf/lighthouse_pages.mjs`). Whether the web version can be installed is queried by `tool/a11y/installability.mjs` in the same workflow directly from Chromium (manifest errors and installability as in the DevTools "Application" panel), because Lighthouse has had no PWA category since version 12. axe finds only part of the problems; it does not check the screen reader flow or comprehensibility.
- Automatically on every change proposal in the widget tests (`test/a11y/`): accessibility tree of the navigation (names, selection, announcement on area change), tap targets, contrast, text size 200 percent, tab order and the keyboard shortcuts under the Linux platform. On Android, `tool/a11y/android_tree_check.py` checks the accessibility tree on the emulator (every operable element has a name and at least 48 by 48 dp). Results and limits: [device tests](../DEVICE-TESTS.md).
- By hand before every release: keyboard run-through, zoom to 200 percent, screen reader spot check (see [release-checklist.md](release-checklist.md), B7 and B10).
- Measure again after every change to colours, navigation or forms.

This statement is updated as soon as a limitation changes.
