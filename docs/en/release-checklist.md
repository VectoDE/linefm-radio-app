# Release checklist

German original: [RELEASE-CHECKLIST.md](../RELEASE-CHECKLIST.md).

This list says what must be checked and confirmed before LINEFM Radio is released. Part A is confirmed by LineFM Studios as the operator, part B is checked by someone with the real devices, part C covers texts and privacy statements.

How it works: tick off each item with date and name, or mark it "open". An item counts as done only when the answer exists in writing (an email or an entry in the ticket is enough).

All legal and tax questions here are a preliminary check. They do not replace a lawyer or a tax advisor.

Account setup is described in [setup-guide.md](setup-guide.md).

## Hard release blockers

You cannot justify these items as "open". As long as one of them is unmet, nothing is released or switched on.

- [ ] **Do not enable telemetry until a data processing agreement is signed.** Only when the data processing agreement (Art. 28 GDPR) with the operator of the statistics or error-report instance is signed and on file may `UMAMI_*`, `SENTRY_DSN` or Firebase be set in `config/app.json` or the CI variables. Reason: with telemetry active, the privacy policy states that these agreements exist (section 12). Without telemetry the sentence does not appear.
- [x] **App icon and brand logos: written approval from LineFM Studios.** Met: according to the owner, the written approval for the app icon and logos has been on file since 21 Nov 2026. It covers the icon from `https://cdn.linefm.de/images/icons/main.png` (Android, iOS, macOS, Windows, Linux, web), the store graphics and the social preview image. The blocker is lifted. For future new logos or changed motifs, the approval must again be on file in writing (email or ticket entry). The owner uploads the social preview image to GitHub personally.
- [ ] The release build with `--strict` passes: no open mandatory placeholders in the legal texts, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `ACCESSIBILITY.md` and `security.txt`.

## A. Confirmations by LineFM Studios

### A1. Brand and logos

- [ ] The LINEFM brand and logo may be used in the app and in the stores.
- [ ] The six stations are in the app: LineFM +MAIN, +RAP, +GAMING, +LOFI as well as **Radio3FM** and **FobFM**. For Radio3FM and FobFM, confirm that the names and logos may be shown and that the streams may play in the app. According to our research, these two are not LINEFM stations on laut.fm, so this is an explicit approval.
- [ ] The station logos come from `https://cdn.linefm.de/images/icons/`. Use in the stores is allowed.
- [ ] The RadioGruppe logo is bundled unchanged in the app (no request to radiogruppe.de). Use is allowed, and the privacy section on it is confirmed.

### A2. Name and identifier

- [ ] App name **"LINEFM Radio"**.
- [ ] Window title **"LINEFM | Radio"**.
- [ ] Package ID **`de.linefm.app`** (Android, Windows, iOS and macOS, Flathub, Snap). It cannot be changed after release.
- [ ] Web address **`https://app.linefm.de`**.

### A3. App icon

- [ ] The icon from `https://cdn.linefm.de/images/icons/main.png` may be used unchanged (technically scaled only) as the app icon in all stores. The approval has been given; only record it in writing here.

### A4. Legal notice and privacy

- [ ] The operator details match `https://linefm.de/impressum` (name, address, email). Provide the missing details: phone number or contact form, representative, data protection authority, hosting provider, CDN operator, log retention (list in `assets/legal/placeholders.json`).
- [ ] The privacy text matches the actual configuration (which telemetry is active, who hosts).
- [ ] A legal review by LineFM Studios or a lawyer has taken place. Open legal questions that LineFM Studios clarifies itself:
  - [ ] **Broadcasting law (MStV):** Does the web radio need a licence, or is it licence-exempt? What details does § 18 MStV require in the legal notice (responsible person)? The fields `AUFSICHTSBEHOERDE_MEDIEN` and `VERANTWORTLICHER_MSTV` are still open.
  - [ ] **GEMA and GVL:** Are the music rights covered for playback through a separate app? Our source (laut.fm) documents this only in an article from 2015. Recommendation: obtain written confirmation from laut.fm (`team@laut.fm`).
  - [ ] **Storage notice in the native apps:** In the browser the notice appears as a banner at the bottom edge. In the app and on the desktop it appears as a popup on first launch that must be confirmed with "Got it". Have it checked whether the notice is legally required or sufficient in the native apps.
  - [ ] **Consent under GDPR/TDDDG:** Check the wording of the consent dialog for statistics and crash reports in case telemetry is activated.
  - [ ] **Accessibility (BFSG):** Clarify whether the service needs an accessibility statement.

### A5. laut.fm data

- [ ] LineFM Studios confirms in writing whether, and to what extent, a licence for the stations exists through laut.fm. The app uses the public laut.fm API (title, cover hint, listener count, streams). The legal notice therefore deliberately makes no statement such as "own licence" and says only that licensing lies with the stations or with laut.fm. If this can be documented, the sentence can become more precise.
- [ ] Radio3FM and FobFM appear in the texts as partner stations (stations of other operators). Confirm that this description is correct.
- [ ] The note on laut.fm in the privacy policy and legal notice is worded correctly, above all the statement that we ourselves see no connection data from the stream. Check whether laut.fm provides listener statistics to the operator.
- [ ] Covers come from the iTunes search (Apple). Confirm that this is acceptable and that it is stated in the privacy policy.

### A6. Rights and handover

To be recorded so that no doubts arise later:

- [ ] Tim Hauke (VectoDE) developed the app **free of charge for LineFM Studios**.
- [ ] LINEFM, the brand, the logos and the app icon belong to LineFM Studios.
- [ ] The source code is under "All rights reserved", without an open-source licence. It is visible but not freely usable. Regulate in writing who holds the rights to the code and what LineFM Studios may do with it (further development by third parties, passing it on, handing over the repository).
- [ ] The note "Developed by Tim Hauke for LineFM Studios" with a GitHub link stays in the "About LINEFM Radio" section of the settings. LineFM Studios agrees to the wording.
- [ ] Handover: repository, access and keys. The upload key (Android) and accounts belong to LineFM Studios and are kept in the LineFM Studios password manager. Who manages the stores after launch?
- [ ] Maintenance after launch: who responds to errors, store queries and updates?

### A7. Publishing

- [ ] Approval to make the GitHub repository public. After that, everyone can see the code.
- [ ] Approval for the launch in each store individually (Google Play, Microsoft Store, Flathub, Snap, GitHub Releases; Apple App Store with Mac App Store later in a separate round, see SETUP.md section 15). For each store, tick off the items in [STORE-POLICIES.de.md](../STORE-POLICIES.de.md) beforehand: [Google Play](../STORE-POLICIES.de.md#google-play), [Apple](../STORE-POLICIES.de.md#apple-app-store), [Microsoft](../STORE-POLICIES.de.md#microsoft-store), [Snap](../STORE-POLICIES.de.md#snap-store), [Flathub](../STORE-POLICIES.de.md#flathub), [Web](../STORE-POLICIES.de.md#web-und-pwa).
- [ ] Flathub domain verification after acceptance: the token from the Developer Portal is set as DNS TXT record `_flathub.linefm.de` (`dig +short TXT _flathub.linefm.de` shows it), tick visible. Steps: [FLATHUB-DOMAIN-VERIFICATION.md](../FLATHUB-DOMAIN-VERIFICATION.md).

## B. Device tests (release gate)

Run each test on a **real device** or real hardware. Emulators are only a supplement for Android Auto (DHU) and the alarm. Record device, version, date and result, and for failures a screenshot or video.

Status: the following tests have **not** been run yet. During development so far there was no Android device, no emulator, no Mac and no Linux machine. Windows was started and checked, but the tray menu and the mini window were **not visibly** checked.

### B1. Android (phone and tablet)

- [ ] Install the signed version (from the test track of Google Play).
- [ ] Playback starts, keeps running in the background, and the notification shows station name, title, cover and controls.
- [ ] The lock screen and the headset button (play/pause) control playback.
- [ ] A call or another sound interrupts playback and releases it cleanly afterwards.
- [ ] Add the **home screen widget**: it shows station and title, the buttons work, and a tap opens the app at the right station.
- [ ] Sharing a song and opening a link `https://app.linefm.de/?station=...` and `linefm://play?station=...` starts the right station.
- [ ] Network change (Wi-Fi to mobile data, airplane mode on and off): playback reconnects.
- [ ] Light and dark mode, tablet layout (list on the left, player on the right).

### B2. Android Auto

- [ ] Test with the Desktop Head Unit (DHU, a Google simulator for the car display) and, if possible, in a real car.
- [ ] The app appears in the media list.
- [ ] The menu shows favorite stations, all stations and "Recently played".
- [ ] Stations start, and title and cover appear.

### B3. Radio alarm

- [ ] Set an alarm, lock the device, and the alarm fires on time (Android: exact alarm, full screen when the screen is locked).
- [ ] Waking with a station, with fallback: if the stream is not reachable, the device's default alarm tone sounds.
- [ ] The permission dialog for exact alarms and notifications appears and leads to the correct system settings.
- [ ] **Time zone:** change the device's time zone (for example on a trip), then check that the alarm rings at the new local time. Do the same at a clock change (summer/winter time) and with a manual time change.
- [ ] The alarm is still active after the device restarts.
- [ ] Snooze and switching off work.
- [ ] Sleep mode and battery saver (battery optimisation) do not interfere with the alarm.
- [ ] Windows and Linux: the alarm rings while the app is running, and the notice when the app is closed is understandable.
- [ ] iOS (later): a notice instead of the full alarm function, check the wording.

### B4. Windows

- [ ] Installer and MSIX (Windows package format for the store) install and uninstall cleanly.
- [ ] **Tray icon (icon in the notification area of the taskbar) and menu:** the right-click menu shows play/stop, stations, mini window, quit. Playback keeps running with the window closed.
- [ ] **Mini window:** opens, stays on top on request, remembers size and position.
- [ ] The keyboard's media keys and the Windows media controls (volume flyout) show the title and control playback.
- [ ] A second launch brings the existing window to the front (single instance only).
- [ ] Keyboard shortcuts work.
- [ ] **Deep link:** `linefm://play?station=linefmrap` in the browser or terminal opens the app at the right station, even if it is already running.
- [ ] High scaling (150 and 200 percent), multiple monitors.
- [ ] **Custom title bar:** logo and name sharp, colour like the header (dark and light); hover, press and red close; inactive window dimmed. Dragging, double-click, docking to edges, snap layouts when hovering over maximise, resizing on all edges, shadow and rounded corners (Windows 11), no cut-off edge when maximised, right-click and Alt+Space open the system menu. Closing behaves as before (tray or quit).

### B5. Linux

- [ ] Start from Flatpak and Snap (if published), otherwise from the tarball.
- [ ] Playback, media keys (MPRIS, the Linux standard for this), tray icon (icon in the notification area, depending on the desktop), mini window.
- [ ] Deep link `linefm://play?station=...` through the desktop file.
- [ ] Custom title bar without a second system bar, moving and resizing on all edges under X11 and Wayland (GNOME, KDE).

### B6. macOS

- [ ] Open the DMG and start the app following the [instructions](../../packaging/macos/README.txt) (macOS 15 requires the route through System Settings).
- [ ] Playback, media keys, tray icon in the menu bar, mini window.
- [ ] Title bar in the app colour, traffic lights vertically centred on the left, logo and name do not overlap them; dragging and double-click (according to the system setting), full screen through the green traffic light.

### B7. Web

- [ ] Chrome, Firefox, Safari and Edge on Windows, macOS, Android, iOS.
- [ ] Playback starts after a click. If the browser blocks autoplay, a button to start must appear. The browser's media controls show the title.
- [ ] Installation as an app (PWA, a web app that can be installed like an app) is possible.
- [ ] Lighthouse (Google's speed and quality check) and axe (automatic accessibility check): no critical findings. The current status with known limits is in [accessibility.md](accessibility.md) and in the short version [ACCESSIBILITY.md](../../.github/ACCESSIBILITY.md).
- [ ] Check the HTTP headers (security and cache settings the server sends along) after rollout (see [hosting-overview.md](hosting-overview.md)).
- [ ] Sharing and links `https://app.linefm.de/?station=...` open the right station.

### B8. Chromecast

- [ ] The cast icon appears in the player (only on Android and iOS; it is hidden on the web and on the desktop).
- [ ] Playback switches from the phone to the device and back, and volume and stop from the phone work.
- [ ] When the title changes, the cast device briefly rebuffers. This is a technical consequence and is not counted as a defect.
- [ ] Behaviour when the connection drops.

### B9. AirPlay and CarPlay (later, Apple only)

- [ ] AirPlay selection in the player, playback on HomePod or Apple TV.
- [ ] CarPlay simulator in Xcode: the app appears, and the list shows favorite stations, stations, "Recently played".
- [ ] CarPlay in a real car, only after the Apple entitlement is granted.

### B10. Cross-cutting

- [ ] Autoplay on start, on and off.
- [ ] The sleep timer (off, 15, 30, 45, 60 minutes) stops playback on time, also with the screen locked.
- [ ] Favorites (songs and stations) save, export, and are still there after a restart.
- [ ] Clearing storage removes all local data.
- [ ] German and English, and switching the system language. Placeholders, plurals and long texts (station names, error messages) do not break the layout.
- [ ] Design and usability: empty, loading and error states are designed and understandable, light and dark, phone and tablet or narrow and wide window.
- [ ] Media: station icons, logos and screenshots are sharp, with alt text or semantics label, licence and origin clarified, without unnecessarily large files.
- [ ] Tests: `flutter test` and the a11y workflow are green, and failure cases (no network, stream drops) are checked by hand.
- [ ] Screen readers (TalkBack, VoiceOver, NVDA): player, list and settings are operable.
- [ ] The consent dialog appears only when telemetry is configured; without consent, no data goes out.
- [ ] Battery and data use over one hour of playback are unremarkable. The app deliberately uses no WebSocket from laut.fm (measurements in [DEVELOPMENT.md](development.md)).

## C. Store texts and privacy statements

- [ ] Short and long descriptions in German and English have been read and approved (drafts in [STORE-LISTINGS.md](../STORE-LISTINGS.md)). They state only what the app can really do. Platform notes are correct (no CarPlay as long as Apple is missing).
- [ ] No statements such as "official app of RadioGruppe" unless LineFM Studios has confirmed them. The note "LINEFM is an offering of RadioGruppe Deutschland on behalf of LINEFM Gruppe" matches the web app.
- [ ] Screenshots show the real app and no fictional data, and nothing from third parties (no third-party covers in large view without approval).
- [ ] The age rating is correct: 13+ in all stores, OARS strong language moderate (+RAP: strong language possible). The answers per store are in [STORE-POLICIES.de.md](../STORE-POLICIES.de.md#antworten-zur-altersfreigabe-alle-stores).
- [ ] Google Play: "Data safety" and "App content" are filled in to match the privacy policy (see [SETUP.md](setup-guide.md), section 13.1).
- [ ] Google Play: declarations for health, finance, government, news, ads and advertising ID are each "no", review notes are filled in, and contact details are confirmed by code (steps 6.1, 6.5, 6.13, [G-10](../STORE-POLICIES.de.md#g-10), [G-35](../STORE-POLICIES.de.md#g-35), [G-36](../STORE-POLICIES.de.md#g-36), [G-37](../STORE-POLICIES.de.md#g-37), [G-38](../STORE-POLICIES.de.md#g-38), [G-39](../STORE-POLICIES.de.md#g-39), [G-40](../STORE-POLICIES.de.md#g-40), [G-53](../STORE-POLICIES.de.md#g-53)).
- [ ] Google Play: foreground service declaration with use case and video, full-screen intent with user prompt ([G-43](../STORE-POLICIES.de.md#g-43), [G-44](../STORE-POLICIES.de.md#g-44)).
- [ ] Data safety: the deletion question is answered, optional collection is marked, and SDK data (Sentry, Firebase, Cast) is included ([G-45](../STORE-POLICIES.de.md#g-45), [G-46](../STORE-POLICIES.de.md#g-46)).
- [ ] The IARC questionnaire is resubmitted after content changes ([G-49](../STORE-POLICIES.de.md#g-49)).
- [ ] Developer verification for the direct APK ([G-41](../STORE-POLICIES.de.md#g-41), [G-52](../STORE-POLICIES.de.md#g-52)).
- [ ] Microsoft: ads "no", texts and screenshots up to PEGI 12 (including song titles), trader status given, laut.fm reachable during certification ([M-25](../STORE-POLICIES.de.md#m-25), [M-26](../STORE-POLICIES.de.md#m-26), [M-27](../STORE-POLICIES.de.md#m-27), [M-29](../STORE-POLICIES.de.md#m-29)).
- [ ] Radio3FM and FobFM: written permission for names, logos and streams is on file ([M-28](../STORE-POLICIES.de.md#m-28), [D-03](../STORE-POLICIES.de.md#d-03)).
- [ ] Snap: privacy URL and contact in the listing ([S-09](../STORE-POLICIES.de.md#s-09)).
- [ ] Flathub: the manifest repository is created and maintained by a human, the AI share is disclosed only to Flathub, maintenance is visible, and the domain is verified by file or DNS ([F-15](../STORE-POLICIES.de.md#f-15), [F-16](../STORE-POLICIES.de.md#f-16), [F-20](../STORE-POLICIES.de.md#f-20)).
- [ ] Apple (later round): trader status per app, no advertising data in the labels ([A-34](../STORE-POLICIES.de.md#a-34), [A-43](../STORE-POLICIES.de.md#a-43)).
- [ ] Android Auto: form factor added, car review passed (step 6.10, [G-21](../STORE-POLICIES.de.md#g-21)).
- [ ] The 16 KB check has no errors (step 6.11, [G-22](../STORE-POLICIES.de.md#g-22)).
- [ ] Google Play: the declaration for `USE_FULL_SCREEN_INTENT` (full-screen alarm with the screen locked) and foreground service (service for background playback) is submitted, and the decision on how to handle a rejection is recorded.
- [ ] Microsoft Store: privacy URL and age rating are entered.
- [ ] Flathub: metainfo (description file for Linux stores) is valid, the age rating (OARS, the age classification there) is confirmed, and the domain verification is in place.
- [ ] The accessibility statement ([accessibility.md](accessibility.md)) has been read, placeholders are filled in, and a lawyer has clarified whether it is mandatory.
- [ ] Privacy details: the pages `/privacy/` and `/legal-notice/` (German and English) are reachable, contain no open placeholders any more, and are released to search engines (no `noindex`).
- [ ] The privacy information in the stores names the same providers as the privacy policy (laut.fm, Apple iTunes for covers, `cdn.linefm.de`, Google Cast SDK, active telemetry).
- [ ] Data processing agreements (Art. 28 GDPR) with the hosting, CDN and telemetry operators are on file. For US providers, DPF certification has been checked (<https://www.dataprivacyframework.gov/list>).
- [ ] Licence notices for Linux and Windows: libmpv and FFmpeg (LGPL or GPL) are described in [THIRD-PARTY-LICENSES.md](../THIRD-PARTY-LICENSES.md) and included in the package.

## E. Law, accounts, operations and maintenance

The steps for these are in [SETUP.md](setup-guide.md), sections 17 to 20. The store rules for each item are in [STORE-POLICIES.de.md](../STORE-POLICIES.de.md). Legal and tax points are a preliminary check, not advice.

### E1. Law and privacy

- [ ] The legal notice under § 5 DDG is complete, and the address is the same in all consoles (step 17.1).
- [ ] The privacy policy names Sentry, Firebase and Umami as optional services after consent, plus laut.fm, iTunes covers, `cdn.linefm.de`, Google Cast and the host (step 17.2).
- [ ] Without consent, no request goes out to Sentry, Firebase, Umami or Google, and withdrawal takes effect immediately (network capture).
- [ ] A data processing agreement is filed for each active processor, with DPF status and date (step 17.3).
- [ ] BFSG: the decision is recorded, and the accessibility statement is finished or a justification exists (step 17.4).
- [ ] DSA trader status is given at Google, and at Apple in the later Apple round, and agreed with the lawyer ([G-26](../STORE-POLICIES.de.md#g-26), [A-25](../STORE-POLICIES.de.md#a-25), step 17.5).
- [ ] The LINEFM trademark situation is checked (step 17.6).
- [ ] The laut.fm agreement is at hand at the client, and a note for reviewers is recorded in every submission (step 17.7).
- [ ] Written approvals for Radio3FM and FobFM are filed (step 17.8).
- [ ] `/license/` (de and en) is reachable, and third-party licences are complete ([F-07](../STORE-POLICIES.de.md#f-07), [W-04](../STORE-POLICIES.de.md#w-04), step 17.9).
- [ ] Age rating 13+ everywhere (IARC at Google and Microsoft), target audience 13+, OARS "Strong language: moderate", no children's target audience ([G-19](../STORE-POLICIES.de.md#g-19), [G-20](../STORE-POLICIES.de.md#g-20), [A-17](../STORE-POLICIES.de.md#a-17), [M-18](../STORE-POLICIES.de.md#m-18), [F-10](../STORE-POLICIES.de.md#f-10)).
- [ ] Protection of minors: the lawyer has decided whether a youth protection officer is appointed under § 7 JMStV or LineFM Studios joins the FSM (step 17.10, [D-06](../STORE-POLICIES.de.md#d-06), [D-07](../STORE-POLICIES.de.md#d-07)).
- [ ] GEMA/GVL: written confirmation from laut.fm is on file (step 2.1).
- [ ] The record of processing activities is taken from the template and checked (step 17.11, [RECORDS-OF-PROCESSING.md](../RECORDS-OF-PROCESSING.md)). It is mandatory, with no exception under Art. 30(5) ([D-05](../STORE-POLICIES.de.md#d-05), [D-08](../STORE-POLICIES.de.md#d-08)).
- [ ] The reporting route for data breaches (72 hours) is entered in INCIDENT.md (step 17.12).
- [ ] Retention periods are the same in the services, the privacy policy, the record and the store forms (step 17.13).
- [ ] External links (YouTube Music, Spotify, radiogruppe.de, laut.fm, iTunes, `cdn.linefm.de`) are named in the privacy policy (step 17.2).
- [ ] The voluntary accessibility statement at `/accessibility/` (de and en) is reachable, and the lawyer has confirmed it (step 17.4, [W-06](../STORE-POLICIES.de.md#w-06)).

### E2. Accounts, costs and taxes

- [ ] A D-U-N-S number is available, and name and address match the legal notice (step 18.1).
- [ ] Organisation accounts ([D-02](../STORE-POLICIES.de.md#d-02)) of LineFM Studios at Google Play, Apple, Microsoft, Snapcraft, Flathub, plus Cloudflare, Sentry, Firebase, Umami host and registrar; for each account a second admin and two-factor sign-in (step 18.2).
- [ ] The snap name `linefm-radio` is registered with the LineFM Studios account ([S-03](../STORE-POLICIES.de.md#s-03)).
- [ ] Google developer verification for the APK outside Play is done (step 6.12).
- [ ] Agreements in Play Console and Partner Center are accepted, with no open notices (step 18.3, Apple later).
- [ ] The tax treatment of the account costs is clarified with the tax advisor (step 18.4).

### E3. Technology and operations

- [ ] Domain with automatic renewal and transfer lock, expiry date in the calendar (step 19.1).
- [ ] TLS is valid, and renewal is automatic (step 19.2).
- [ ] All signing keys are backed up twice, and restoration has been tested once; the updater key `UPDATER_ED25519_PRIVATE_KEY` is only in the protected environment `release`, owned by LineFM Studios, and key replacement on suspicion is regulated (step 19.3).
- [ ] The updater is absent from all store builds, and the CI check for this is green.
- [ ] All secrets and variables in use from appendix A are entered, and the release run reports nothing missing (step 19.4).
- [ ] The release process has been run through once completely, with approval in each store by hand (step 19.5).
- [ ] The uptime monitor is active, ticket notification is on; an external monitor (UptimeRobot Free) with email alarm to two people, and the test alarm arrived (step 19.6).
- [ ] Reporting routes are entered in `docs/operations/INCIDENT.md` (step 19.7).
- [ ] Responsibility for Dependabot and security reports is regulated (step 19.8).
- [ ] Going live: Flathub domain file, Brotli, telemetry addresses in the CSP, log truncation (step 19.9, [F-04](../STORE-POLICIES.de.md#f-04), [W-01](../STORE-POLICIES.de.md#w-01)).

### E4. Support and maintenance

- [ ] `support@linefm.de` is created, `/support/` (de and en) is reachable, both are in every support field of every store, and a test email arrives (step 20.1).
- [ ] Responsibility for reviews is regulated (step 20.2).
- [ ] Security reports reach someone, and `security.txt` is valid (step 20.3).
- [ ] The monthly policy check is running, and tickets with the label `store-policy` are read within five working days (step 20.4).
- [ ] The handling of rejections is known (step 20.6).
- [ ] The deadline calendar is set up (step 20.5).

## D. Final step

- [ ] All items above are ticked off or deliberately justified as "open".
- [ ] Reply to Tim Hauke: "Approval granted" with date, or the list of open items.
- [ ] Only then release.
