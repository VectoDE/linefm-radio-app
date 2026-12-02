# Documents for the legal review

German original: [LAWYER-BRIEFING.md](../LAWYER-BRIEFING.md).

As of 2026-11-27. This folder collects what a lawyer should review before LINEFM Radio is published (app stores, web version at app.linefm.de, Windows and Linux packages). It is a technical compilation by the developer and not legal advice.

## Parties involved

| Role | Who |
|---|---|
| Manufacturer (developer, author of the code) | Tim Hauke (VectoDE) |
| Publisher, store publisher, Windows CompanyName | LineFM Studios |
| Owner of LineFM Studios, legal notice details, person responsible under the German Interstate Media Treaty (Medienstaatsvertrag, MStV), accessibility contact | Julian Gebauer |
| Stations in the app | LINEFM, Radio3FM, FobFM (streams via laut.fm, LAUT AG) |
| Operator of LineFM according to the legal notice | RadioGruppe Deutschland on behalf of the LINEFM Gruppe |

According to LineFM Studios, written approvals exist (as of 2026-11-21) for: app icon and logos, publication of the source code, Radio3FM and FobFM including logos, radiogruppe.de, laut.fm/GEMA/GVL, legal notice and privacy text, store texts, rights and handover. The letters themselves are held by LineFM Studios, not in the repository.

## What the product does

The app plays the live streams of the three stations, shows title and cover art, and can cast to Chromecast, AirPlay, Android Auto and CarPlay. There is no backend and there are no user accounts. Telemetry (statistics, error reports) is optional, replaceable and runs only after consent. Technical overview: [DEVELOPMENT.md](development.md). Architecture decisions: [adr/](adr/README.md).

## Review points

Each point names the place where the current text or implementation lives.

### Legal notice and media law

1. Legal notice under § 5 DDG, with details under § 18(2) MStV and § 27a UStG. Texts: [assets/legal/de/legal_notice.json](../../assets/legal/de/legal_notice.json) (binding), [assets/legal/en/legal_notice.json](../../assets/legal/en/legal_notice.json), web: [web/legal-notice/index.html](../../web/legal-notice/index.html). LineFM Studios fills the placeholders through [assets/legal/placeholders.json](../../assets/legal/placeholders.json). Until the review is done, app and web show the banner "ENTWURF" (draft) at the top.
2. MStV: is the app a journalistic-editorial telemedium within the meaning of § 18(2) MStV, and who is responsible? Competent supervisory body (state media authority).
3. Wording on provider and developer in the "About this app" section (operator, RadioGruppe, LineFM Studios, developer Tim Hauke).

### Data protection (GDPR, TDDDG)

4. Privacy policy overall: [assets/legal/de/privacy.json](../../assets/legal/de/privacy.json), web: [web/privacy/index.html](../../web/privacy/index.html). Blocks with `requires` appear only if the respective service is configured (explained in the field `reviewNote` of the file).
5. Role of laut.fm: the app loads stream and title data directly from laut.fm. LAUT AG is responsible on its own account. Is it processing on behalf or joint controllership?
6. Google Cast on Android and iOS: the SDK starts only on the first tap on the Cast button. Exception on Android: the plugin may initialise the SDK when the app exits, even without use. Is disclosure enough, or does § 25 TDDDG require consent? Joint controllership with Google (Art. 26 GDPR)? Technology: [DEVELOPMENT.md](development.md), section Google Cast. Code: `lib/services/cast/`.
7. Google Cast on the web: the script from www.gstatic.com is loaded only after consent. The decision is kept in `localStorage` (`linefm.googleCast`). Withdrawal is in the settings, with a one-time reload. Code: [web/cast.js](../../web/cast.js). Text: privacy policy, section 7.
8. Storage without consent under § 25(2) no. 2 TDDDG: the chosen app language, the Cast decision and an opt-out (telemetry off, covers off). Does the justification "strictly necessary" hold?
9. Telemetry: Umami and GlitchTip (self-hosted), Firebase, Sentry, all optional. Consent texts, recipients, transfer to the USA (EU-US Data Privacy Framework) for Google and Sentry, data processing agreement (Auftragsverarbeitungsvertrag, AVV) for each service used. Technology: [telemetry.md](telemetry.md), [adr/0006-swappable-telemetry-with-consent.md](adr/0006-swappable-telemetry-with-consent.md).
10. GA4 in the web version with Consent Mode: data processing terms in the GA4 admin, consent text. Setup: [SETUP.md](setup-guide.md), steps 2.4 and 10.2. Code: [web/analytics.js](../../web/analytics.js).
10a. Trustpilot (only if `config/trustpilot.yaml` names a profile): link "Rate LINEFM on Trustpilot" (opens only on tap). In the web version the review widget loads only after consent (`localStorage` `linefm.trustpilot`, withdrawal with reload). To review: legal basis and consent text, the third-country statement (described only in general terms), role of Trustpilot A/S (processing on behalf or joint controllership), mandatory information in the text. Texts: `assets/legal/*/privacy.json` (blocks `trustpilot` and `trustpilot-widget`) and `lib/l10n` (`trustpilotConsent*`). Code: `lib/services/trustpilot/`.
11. Advertising ID (AD_ID) on Android, which Play services libraries (Cast, Firebase) may bring in. Comment in `android/app/src/main/AndroidManifest.xml`.
12. Store privacy disclosures (Google Play Data safety, Apple Privacy Nutrition Label, crash and usage data as "linked"): [STORE-PRIVACY-DISCLOSURES.md](store-privacy-disclosures.md).

### Copyright, trademarks, licences

13. Proprietary licence with public source code: [LICENSE](../../LICENSE), reasoning in [adr/0005-proprietary-licence-with-public-code.md](adr/0005-proprietary-licence-with-public-code.md). By decision of LineFM Studios on 2026-11-27, the rights holder is LineFM Studios in both languages. The wording is provisional until the review.
14. Draft of the attribution clause in the file [NOTICE](../../NOTICE) (the `LICENSE` stays unchanged so licence detection is not affected): use only with attribution to Tim Hauke (VectoDE) and a link, manufacturer and publisher LineFM Studios, developer and author Tim Hauke. To review: effectiveness, relation of the `NOTICE` to the sentence "no licence is granted" in the `LICENSE`, wording.
15. Code usage rights agreement between developer and LineFM Studios: copyright stays with the developer, usage rights are transferable. Draft: [usage-rights-agreement-draft.de.md](../legal/usage-rights-agreement-draft.de.md) (German) (English reading aid: [usage-rights-agreement-draft.en.md](../legal/usage-rights-agreement-draft.en.md)).
16. libmpv and FFmpeg (LGPL) in the Windows and Linux packages: the Windows build is verifiably LGPL 3, the Flatpak is LGPL 2.1 according to the manifest, the Snap now builds mpv and FFmpeg itself as LGPL (proof only through the CI check, the Snap build has not run yet). Licence texts and a source code offer are included (`assets/licenses/NATIVE-LIBRARIES.txt`): check the wording and the term of the offer. Duties under LGPL 3, in particular whether the `LICENSE` allows the reverse engineering for debugging that LGPL 3 section 4 requires. Evidence and status: [THIRD-PARTY-LICENSES.md](third-party-licenses.md).
17. Album covers from the iTunes Search API (Apple): may the app display them and pass them on to Cast devices? Note in the legal notice under "Rights to names, logos and covers".
18. Third-party station names and logos (Radio3FM, FobFM, radiogruppe.de, laut.fm): approvals exist. Check the wording in the legal notice and in the `LICENSE`.

### Accessibility

19. BFSG (German Barrier-Free Accessibility Act, Barrierefreiheitsstärkungsgesetz): does the app fall under it, and is the statement sufficient? Status and statement: [ACCESSIBILITY.md](accessibility.md).

### Stores

20. Store policies and store texts (advertising claims under UWG, developer details): [STORE-POLICIES.de.md](../STORE-POLICIES.de.md) (German), [STORE-LISTINGS.md](store-listings.md).

## More documents

- Release checklist with the hard blockers before publication: [RELEASE-CHECKLIST.md](release-checklist.md)
- Threat model and incident handling: [operations/THREAT-MODEL.md](threat-model.md), [operations/INCIDENT.md](incident.md)
- Hosting of the web version: [hosting-overview.md](hosting-overview.md)

## Sending results back

Please give a short answer per review point: fine, change (with wording) or open question for LineFM Studios. After the review, development removes the draft notices in the legal notice and in `NOTICE`.
