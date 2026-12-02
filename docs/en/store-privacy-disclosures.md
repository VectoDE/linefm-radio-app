# Store privacy disclosures

German original: [STORE-PRIVACY-DISCLOSURES.md](../STORE-PRIVACY-DISCLOSURES.md).

A fill-in aid for two forms: **Data safety** in the Google Play Console and **App Privacy** in App Store Connect. Each row gives the question, the answer and the reason. LineFM Studios can take over the answers. The answers apply to the state of the source code on 21 Nov 2026. They must be updated with every change to telemetry, third-party services or permissions (counterparts: [telemetry.md](telemetry.md), `ios/Runner/PrivacyInfo.xcprivacy`, `android/app/src/main/AndroidManifest.xml`).

**Have a lawyer check this before submission.** Whether something counts as "collected", "shared" or "linked" is a legal question. This document is a technical pre-check and not legal advice. Places where a decision is open carry the mark **[lawyer]**. What we could not verify is marked **[not verified]**.

Sources (retrieved 21 Nov 2026):

- Google Play, Data safety: <https://support.google.com/googleplay/android-developer/answer/10787469>
- Apple, App Privacy Details: <https://developer.apple.com/app-store/app-privacy-details/>

## 1. Data flows of the app

| Flow | What goes out | When | Responsible |
|---|---|---|---|
| Stream | Request for the audio address, so technically the IP address and device details (user agent) | on every playback | laut.fm (`stream.laut.fm`) |
| Track and broadcast data | Request for station, current track, history, listener count, schedule | in the background while a station is shown | laut.fm (`api.laut.fm`) |
| Cover search | Artist and title as search term, plus IP address | for each new track, can be switched off ("Load covers") | Apple (`itunes.apple.com`) |
| Station logos | Request for an image file | web version | operator (`cdn.linefm.de`) |
| Statistics | Screen views, events (station started, stopped, favorite), language, screen size, operating system, app version | only with consent and only if the build has Umami configured | operator's Umami instance |
| Crash reports | Error, stack, app version, system version. No device name, user or IP in the report (`sendDefaultPii: false`, no tracing, no screenshots) | only with consent and only if the build has a DSN configured | GlitchTip or Sentry |
| Firebase (optional) | Analytics and Crashlytics | only if the build was switched with `tool/enable_firebase.dart`. The default build does not contain Firebase. | Google |
| Google Analytics 4 | Page views, browser and device data | **web version only**, only with its own consent. Does not occur in the store apps. | Google |
| Cast | Stream address, station and track name to the chosen device. According to Google, the Google Cast SDK sends its own usage data. | only after tapping the Cast button. On Android the SDK may start already when the app is closed. | Google |
| Links to Spotify, YouTube Music, Apple Music | Artist and title as search term | only after a tap, in the browser or the third-party app | the respective provider |
| Local storage | Favorites, history, settings, cover cache, consent decision | stays on the device | nobody outside |

There is no account, no advertising, no advertising ID (`AD_ID` is removed in the Android manifest), no location query, and no access to contacts, photos or microphone.

## 2. Two cases

The build configuration (`config/app.json`, see [telemetry.md](telemetry.md)) decides whether the store version sends data. This is a decision of the operator that has not been made yet.

| Case | Build configuration | Google Play | App Store |
|---|---|---|---|
| A | no telemetry values | Android: only the Cast entry from 3.5 (mandatory, cannot be switched off). Without the Cast SDK: "No data collected or shared" (see 3.1) | "Data Not Collected" (see 4.1), provided the Cast SDK collects nothing on iOS (see 4.4) |
| B | Umami and/or GlitchTip/Sentry configured | Tables 3.2 to 3.4 | Tables 4.2 to 4.3 |

The cases differ only in statistics and crash reports. The third-party services from the table above (laut.fm, Apple search, Cast) apply in both cases and are classified in 3.5 and 4.4.

## 3. Google Play: Data safety

Path: Play Console > Policy and programs > App content > Data safety.

### 3.1 Opening questions

| Question | Answer | Reason |
|---|---|---|
| Does your app collect or share any of the required user data types? | Case A and B: **Yes** (because of the Cast SDK, see 3.5). | Only statistics and crash reports count as collection (case B). For the other flows see 3.5. |
| Is all of the user data collected by your app encrypted in transit? | **Yes** | All connections use HTTPS (laut.fm, Apple, telemetry). The telemetry addresses must use `https://`, otherwise the answer would be wrong. The app sends no user data to a server for the Cast device on the local network. |
| Do you provide a way for users to request that their data is deleted? | **No** (suggested) **[lawyer]** | There is no account. Statistics and reports contain no name and no identifier that would make a user findable. The user can withdraw consent at any time, and from then on the app sends nothing. Whether a request by email to the operator is enough as a procedure is a legal question (Art. 17 GDPR, stated in the privacy policy). |

### 3.2 Data types (case B only)

| Data type (Google) | Collected | Shared | Optional | Purpose | Reason |
|---|---|---|---|---|---|
| App activity > App interactions | Yes | No | **Optional** (user can decline) | Analytics | Umami events: screen views, station started or stopped, favorite, share, export |
| App info and performance > Crash logs | Yes | No | **Optional** | Analytics (alternatively App functionality) | GlitchTip or Sentry. The iOS file `PrivacyInfo.xcprivacy` names "App Functionality". Both forms should carry the same purpose, so decide for both stores together. |
| App info and performance > Diagnostics | No | | | | The Sentry SDK sends no tracing and no performance data (`tracesSampleRate = 0`). |
| Device or other IDs | **No** in the default build | | | | Umami forms the visitor identifier on the server from IP and browser identifier. The app itself creates no ID and reads no advertising ID. **With Firebase active: Yes** (Firebase installation ID), purpose Analytics, optional. |

### 3.3 Sharing

Answer: **No** for both services. Reason: the telemetry services process data on behalf of the operator (processing on behalf (Auftragsverarbeitung), Umami and GlitchTip self-hosted or under contract). Google excludes such service providers from sharing. **[lawyer]** This holds only with a data processing agreement (Auftragsverarbeitungsvertrag). For Sentry Cloud or Firebase it must be signed.

### 3.4 Consent as "optional"

The consent dialog appears on first start if telemetry is configured. The app works unchanged if the user declines. Therefore "Optional: Users can choose whether this data is collected".

### 3.5 Flows we do not declare as collection, and why

| Flow | Suggestion | Reason and risk |
|---|---|---|
| Stream and track data from laut.fm | do not declare | The user requests the stream themselves. The IP address is not a data type of its own in the list (Google: declare according to actual use, here there is no location determination). **[lawyer]** Whether laut.fm counts as a third party that data is "shared" with. We give no user data to laut.fm. The app only retrieves public data. |
| Cover search at Apple | do not declare | Only artist and title (no user content) and the IP address go to Apple. **[lawyer]** The "Load covers" switch can be turned off. |
| Google Cast (Android) | **declare**: App activity > App interactions, collected, **not optional**, not shared, purpose analytics (Google names: measure SDK adoption, improve the SDK, detect software defects). Encrypted in transit. Deletion: not possible. | Source: Google, "Cast SDK Google Play Data Safety Section" (<https://developers.google.com/cast/docs/android_sender/data_disclosure>, retrieved 2 Dec 2026). For `play-services-cast` and `play-services-cast-framework`: interactions with Cast devices, device information of the phone and information about the Cast app go to a Google log server, anonymised, kept briefly, then aggregated. Users and developers cannot opt out or delete. The page applies to the latest SDK version only, with no version or date. **[lawyer]** Whether "Device or other IDs" must also be declared (Google says "device information", not an identifier) must be settled before submission. The Cast entry applies in case A and B because the SDK ships with the app. The privacy policy, section Cast, names the same data use. |
| Local storage | do not declare | Does not leave the device (Google: on-device processing is not collection). |
| Google Analytics 4 | do not declare | Exists only in the web version, not in the store apps. |

### 3.6 Further Play Console entries that belong here

| Question | Answer | Reason |
|---|---|---|
| Advertising ID used? | **No** | Permission `AD_ID` is removed in the manifest. |
| Does the app contain ads? | **No** | |
| Privacy policy (URL) | `https://app.linefm.de/privacy/` | The page must be reachable before the app is submitted. It is still a draft with open placeholders (see the [release checklist](release-checklist.md)). |
| Target audience | Not offered to children, age group 18+ or 13+ as the operator chooses **[lawyer]** | Songs can contain strong language (note in the store texts). The target audience entry triggers extra duties (Families Policy) for under 13. |

## 4. App Store: App Privacy

Path: App Store Connect > App > App Privacy. The entries must match `ios/Runner/PrivacyInfo.xcprivacy` and the manifests of the third-party SDKs. Xcode combines them when archiving (report: Product > Archive > Generate Privacy Report). The report is the check template for the form answers.

### 4.1 Opening question

| Question | Answer | Reason |
|---|---|---|
| Do you or your third-party partners collect data from this app? | Case A: **No** ("Data Not Collected"). Case B: **Yes**. | Apple counts data as collected only if it leaves the device **and** stays accessible for longer than needed to process the request. |
| Privacy Policy URL | `https://app.linefm.de/privacy/` | Required. |
| Privacy Choices URL | leave empty | Optional. There is no account page. Withdrawing consent is in the app under Settings. |

### 4.2 Data types (case B only)

| Data type (Apple) | Linked to the user (Data Linked to You) | Used for tracking (Data Used to Track You) | Purpose | Reason |
|---|---|---|---|---|
| Usage Data > Product Interaction | see 4.3 | **No** | Analytics | Umami events. Matches `NSPrivacyCollectedDataTypeProductInteraction` in the file. |
| Diagnostics > Crash Data | see 4.3 | **No** | App Functionality (as in the file) | GlitchTip or Sentry. Matches `NSPrivacyCollectedDataTypeCrashData`. |
| Diagnostics > Performance Data | do not declare | | | No tracing, no performance measurement. |
| Identifiers > Device ID | do not declare in the default build | | | **With Firebase active: declare** (installation ID, purpose Analytics). |

Tracking: **No**. The app does not link data with third-party data for advertising, gives nothing to data brokers and does not ask for the App Tracking permission (`NSPrivacyTracking = false`, no tracking domains).

### 4.3 Open question "Linked to the user" **[lawyer]**

`PrivacyInfo.xcprivacy` lists both data types with `NSPrivacyCollectedDataTypeLinked = false`. Apple states, however, that data which is personal under data protection law **always counts as linked**. The privacy policy and [telemetry.md](telemetry.md) classify statistics and crash reports as **pseudonymous and therefore personal data**, because the IP address technically reaches the server. These do not fit together.

Suggestion: enter **"Linked: Yes"** in the form and set `NSPrivacyCollectedDataTypeLinked` to `true` in both entries of the file, provided the lawyer confirms the classification as personal data. The file was not changed in this step, because iOS changes count as verified only after an Xcode run in the CI. Decision and change are pending.

### 4.4 Flows we do not declare as collection

| Flow | Suggestion | Reason and risk |
|---|---|---|
| Stream and track data from laut.fm | do not declare | laut.fm is the source of the content, not an SDK built into the app. **[lawyer]** We do not know how long laut.fm stores requests. |
| Cover search at Apple | do not declare | Apple is itself the recipient. No user content goes out, only artist and title. |
| AirPlay, CarPlay | do not declare | System functions of Apple. The app sends nothing to its own or third-party servers. |
| Local storage | do not declare | Stays on the device. `PrivacyInfo.xcprivacy` holds the required reasons for UserDefaults (`CA92.1`, `1C8F.1`) and file timestamps (`C617.1`). |
| Google Cast on iOS | **[not verified]** | The Cast SDK for iOS (plugin `flutter_chrome_cast`) ships with the app. Google puts the details per SDK version into the file `NutritionLabel/NutritionLabel.txt` inside the framework (from SDK 4.6.0, <https://developers.google.com/cast/docs/ios_sender/app_privacy>, retrieved 2 Dec 2026). We could not read its content without an iOS build. After the first Xcode run in CI, read the file and the Xcode privacy report and complete this row. Until then, do not submit case A on iOS as "Data Not Collected". |

## 4a. What Firebase and Sentry really send

State of 2 Dec 2026, **derived from the vendor documentation, not from a runtime capture**. The capture (emulator with proxy, consent given) needs a device and is a task for the owner.

| Service | What goes out | Source |
|---|---|---|
| Sentry (`sendDefaultPii = false`, no tracing, no screenshots, see `lib/services/telemetry/sentry_sink.dart`) | Error and stack, runtime details (Dart version, platform), app version. Not sent: IP address, user details, device name, HTTP headers, file paths, text of UI elements. The server still sees the IP address of the connection technically, only the report does not contain it. | Sentry, Flutter SDK data collection: <https://docs.sentry.io/platforms/dart/guides/flutter/data-management/data-collected/> |
| Firebase Crashlytics | Stack at a crash, application state and device details at the crash, **Crashlytics installation UUID** (app-level device identifier). With Analytics also breadcrumbs (user actions before the crash). | Firebase, Play data disclosure: <https://firebase.google.com/docs/android/play-data-disclosure> |
| Firebase Analytics (GA4) | Events, app instance ID (Firebase installation ID), device and system details. According to Google, GA4 does not log or store IP addresses. How the approximate location arises is not stated on the page we read. | Google Analytics Help: <https://support.google.com/analytics/answer/2763052>. The list of Analytics data types is not on the Firebase page and is **[not verified]**. |

Consequence for the forms: with Firebase active, "Device or other IDs" (Play) and "Device ID" (Apple) must be declared, as planned in 3.2 and 4.2. The consent text says "no name and no account" and names the IP address. That matches this list.

## 4b. Consent text against the store declarations

Checked: `consentIntro`, `consentRecipients`, `consentFirebaseTransfer`, `consentOutro` in `lib/l10n/app_de.arb` and `app_en.arb`, assembled in `telemetryConsentText`.

| Statement in the dialog | Store declaration | Result |
|---|---|---|
| Usage and error data, no name and no account | Play: app interactions and crash logs. Apple: Product Interaction and Crash Data, not for tracking. | matches |
| Recipients are named, only those actually configured | Play and Apple: the same three services, optional | matches |
| "Your IP address is transmitted" | Sharing "No" only with a data processing agreement (3.3) | matches, contract needed before submission |
| Google may transfer data to the USA (Firebase only) | Privacy policy, third-country transfer | matches |
| "Optional, nothing is sent unless you agree" | Play and Apple: optional | matches for the three services. **Not** for the Cast SDK on Android: it sends without consent and cannot be switched off (3.5). The dialog does not cover Cast and must not promise it. The note is in the privacy policy, section Cast. |

Google lists the data as "optional". Apple counts optional collection too (the declaration stays mandatory). Both match the dialog. Only the legal review remains open **[lawyer]**.

## 5. When something changes

| Change | Update |
|---|---|
| new telemetry provider or new event | sections 1 to 4, [telemetry.md](telemetry.md), privacy policy, `PrivacyInfo.xcprivacy` |
| Firebase enabled | Google: Device or other IDs. Apple: Device ID. Both: check consent text and privacy policy. |
| new Android permission | `AndroidManifest.xml` and this file |
| account or cloud function | derive all answers again, especially the deletion request and "linked" |
