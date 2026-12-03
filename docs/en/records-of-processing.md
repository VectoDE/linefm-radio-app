# Record of processing activities (template)

German original: [RECORDS-OF-PROCESSING.md](../RECORDS-OF-PROCESSING.md).

Completed template under Art. 30(1) GDPR (DSGVO) for LINEFM Radio. It describes every data flow of the app and the web version. LineFM Studios adopts it as its own record of processing activities (Verzeichnis von Verarbeitungstätigkeiten), reviews it and keeps it current. The maintained version lives with the controller (Verantwortlicher), not in the repository. Instructions: [SETUP.md](setup-guide.md), step 17.11.

This is a technical pre-check, not legal advice. Agree legal bases and deadlines with a lawyer. The legal bases follow the draft privacy policy (`assets/legal/de/privacy.json`, as of 2026-11-19).

Template date: 2026-11-26. Last review by the controller: ____________

## General information

| Field | Entry |
|---|---|
| Controller | LineFM Studios, address as in the legal notice (Impressum) |
| Representation | as stated in the legal notice |
| Data protection officer | appointed: yes / no (as in the privacy policy) |
| Contact for data protection requests | email from the legal notice |
| Competent supervisory authority | state data protection authority at the registered office |
| Technical and organisational measures (general) | TLS for all connections, HSTS, no accounts in the app, telemetry only after consent, access with two-factor authentication, secrets only in GitHub and the password manager, server logs shortened and time-limited, see [operations/THREAT-MODEL.md](threat-model.md) |

## Processing activities

Columns: purpose, data subjects and data, legal basis, recipients, third country, retention, active yes/no. The controller ticks "active" depending on the configuration.

### 1. Radio stream

- Purpose: playing the stations.
- Data subjects and data: listeners. IP address, time, requested address, device and software details.
- Legal basis: Art. 6(1)(b) GDPR, alternatively (f).
- Recipients: LAUT AG (laut.fm), independent controller. For Radio3FM and FobFM, the respective streaming providers (to be checked).
- Third country: no (to be checked).
- Retention: at laut.fm according to their privacy policy. We store nothing.
- Active: yes

### 2. laut.fm interface (title, listener count, schedule)

- Purpose: showing title, artist and listener count.
- Data subjects and data: listeners. IP address, time, device and software details.
- Legal basis: Art. 6(1)(b) GDPR, alternatively (f).
- Recipients: LAUT AG (`api.laut.fm`), independent controller.
- Third country: no (to be checked).
- Retention: according to laut.fm. We store nothing except the local cache on the device.
- Active: yes

### 3. Album covers (Apple iTunes search)

- Purpose: cover art for the current track.
- Data subjects and data: listeners. Artist and title as search term, IP address, device and software details.
- Legal basis: Art. 6(1)(f) GDPR. Can be switched off in the settings ("Load covers").
- Recipients: Apple (`itunes.apple.com`, images from `*.mzstatic.com`).
- Third country: USA. Basis: check the DPF certification (<https://www.dataprivacyframework.gov/list>).
- Retention: at Apple according to their statements. Locally in the device cache.
- Active: yes

### 4. Station logos (`cdn.linefm.de`)

- Purpose: showing the station logos.
- Data subjects and data: listeners. IP address, time, requested file (server log).
- Legal basis: Art. 6(1)(f) GDPR.
- Recipients: operator of `cdn.linefm.de` (processor, data processing agreement (Auftragsverarbeitungsvertrag, AVV) needed): ____________
- Third country: ____________
- Retention: like server logs, suggestion 7 days.
- Active: yes

### 5. RadioGruppe logo (not applicable)

The logo is bundled unchanged in the app. There is no request to radiogruppe.de and therefore no processing of personal data. The link to radiogruppe.de only opens after the user taps it.

### 6. Crash reports (Sentry or GlitchTip)

- Purpose: finding and fixing errors.
- Data subjects and data: users who consented. Error message, stack trace, app version, operating system, device model. Technically also the IP address.
- Legal basis: consent, Art. 6(1)(a) GDPR and § 25(1) TDDDG.
- Recipients: Sentry (Functional Software) or the operator of the GlitchTip instance, processor, AVV needed.
- Third country: Sentry: USA possible, check DPF or standard contractual clauses. GlitchTip on an own server in the EU: no.
- Retention: suggestion 90 days (`{{TELEMETRIE_AUFBEWAHRUNG}}`).
- Active: yes / no

### 7. Firebase (statistics and crash reports)

- Purpose: measuring usage and stability of the app.
- Data subjects and data: users who consented. App events, device and app identifiers from Firebase, crash data, IP address.
- Legal basis: consent, Art. 6(1)(a) GDPR and § 25(1) TDDDG.
- Recipients: Google Ireland or Google LLC, processor (Data Processing Terms in the Firebase console).
- Third country: USA possible. Check DPF.
- Retention: suggestion 90 days, set in Firebase.
- Active: yes / no

### 8. Umami (statistics)

- Purpose: measuring reach and used features.
- Data subjects and data: users who consented. Visited areas, events, device type, language. Technically also the IP address (according to the vendor Umami does not store it, to be checked).
- Legal basis: consent, Art. 6(1)(a) GDPR and § 25(1) TDDDG.
- Recipients: operator of the Umami instance or host (processor, AVV needed): ____________
- Third country: depends on the host.
- Retention: suggestion 90 days.
- Active: yes / no

### 9. Google Analytics 4 and Tag Manager (web only)

- Purpose: measuring reach of the web version.
- Data subjects and data: visitors who consented. Page views, events, cookie identifiers `_ga` and `_ga_<ID>`, device and browser details, shortened IP address.
- Legal basis: consent, Art. 6(1)(a) GDPR and § 25(1) TDDDG. Storing the decision itself: § 25(2) no. 2 TDDDG.
- Recipients: Google Ireland, processor (accept the data processing terms in GA4).
- Third country: USA possible. Check DPF.
- Retention: 2 months in GA4 (`{{GA4_AUFBEWAHRUNG}}`). Cookies up to 2 years according to Google.
- Active: yes / no

### 10. Google Cast (Chromecast)

- Purpose: playback on Cast devices.
- Data subjects and data: users who use Cast. On Android possibly all users, because the plugin may start the SDK when the app exits. Usage data and identifiers according to Google.
- Legal basis: Art. 6(1)(f) GDPR. Lawyer: check joint controllership with Google.
- Recipients: Google.
- Third country: USA possible. Check DPF.
- Retention: according to Google.
- Active: yes (Android, iOS)

### 11. Hosting of the web app (server logs)

- Purpose: delivery, security, troubleshooting.
- Data subjects and data: visitors of the web app. IP address (shortened), time, URL, status code, browser details.
- Legal basis: Art. 6(1)(f) GDPR.
- Recipients: host (`{{HOSTING_ANBIETER}}`), with Cloudflare also CDN and DNS. Processor, AVV needed.
- Third country: Cloudflare: USA possible, check DPF. Own server in the EU: no.
- Retention: suggestion 7 days (`{{LOG_AUFBEWAHRUNG}}`).
- Active: yes

### 12. Support requests (`support@linefm.de`)

- Purpose: answering requests from users.
- Data subjects and data: senders. Email address, name, content of the message.
- Legal basis: Art. 6(1)(b) or (f) GDPR.
- Recipients: email provider of LineFM Studios (processor, AVV needed): ____________
- Third country: depends on the provider.
- Retention: until the request is resolved, then statutory retention if it applies.
- Active: yes

### 13. Local storage on the device

- Purpose: favourites, settings, last station, cache.
- Data subjects and data: users. Data stays on the device, we do not receive it.
- Legal basis: § 25(2) no. 2 TDDDG. Where personal data is involved, Art. 6(1)(b) and (f) GDPR.
- Recipients: none.
- Third country: no. Exception: a backup the user creates themselves at Apple (iCloud).
- Retention: until the user deletes it or uninstalls the app.
- Active: yes

## Change log

| Date | Change | By |
|---|---|---|
| 2026-11-26 | Template created | Developer |
| | | |
