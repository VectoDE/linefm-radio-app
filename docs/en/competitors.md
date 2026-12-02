# Competitor comparison

German original: [COMPETITORS.md](../COMPETITORS.md).

A factual comparison of LINEFM Radio with five existing radio apps and web players. It serves planning. No comparison appears in store texts, on the website or in the README (rule in [store listings](store-listings.md)).

All sources were retrieved on **21 Nov 2026**. The basis is the store listings in the German Apple App Store, queried through the official iTunes Search API, and the public page of the previous web app. Numbers such as ratings and versions change daily.

## What was checked and what was not

- Checked: the App Store listings in Germany (description, price, rating, version) and the page app.linecast.de.
- Not checked: the Google Play listings. Those pages load their content by script and could not be read when retrieved. This page makes no statements about Android.
- Not checked: how the apps actually behave. We did not install or use any of the apps. The feature data comes from the providers' descriptions and is their own claim.
- The responses of the interface were evaluated with a tool that summarizes text. Numbers and names were copied over. If you decide something based on this table, check it against the original (links in the source list).

## Comparison

The data on the competitors is what their store description says. "Not mentioned" means the description does not mention it. It does not mean the app cannot do it.

| | LINEFM Radio (code state) | radio.de | TuneIn Radio | laut.fm (app by LAUT AG) | Simple Radio | app.linecast.de (previous web app) |
|---|---|---|---|---|---|---|
| Provider | LineFM Studios (operator), development VectoDE | radio.de GmbH | TuneIn | LAUT AG | Streema, Inc. | RadioGruppe Deutschland, "Made by Tim Hauke" |
| Scope | 6 stations (4 LINEFM, 2 partner) | over 60,000 stations, over 2.2 million podcasts | over 100,000 stations from 197 countries, sports, news, podcasts | over 10,000 stations, millions of songs, create your own shows and host live | about 90,000 stations | stations of the RadioGruppe |
| Price | free, no ads, no account (goal according to the store text) | free, Prime (one-time 39.99 EUR) removes video and banner ads | free, optional premium subscription | free | free with in-app purchases, no ads according to the description | free, ads not verified |
| Sleep timer | yes (15/30/45/60 min) | mentioned | not mentioned | mentioned | not mentioned | yes (15/30/45/60 min) |
| Alarm | yes (Android, desktop). On iOS only as a hint (decision 36) | not mentioned | not mentioned | not mentioned | not mentioned | not verified |
| Favorites | yes (songs and stations, export and import) | not mentioned | not mentioned | mentioned | mentioned | yes (songs and stations) |
| History | yes (recently played tracks) | not mentioned | not mentioned | not mentioned | not mentioned | yes |
| Car | Android Auto (CarPlay in progress, Apple not yet published) | CarPlay mentioned | not mentioned | CarPlay mentioned | not mentioned | no (web) |
| Streaming to devices | Chromecast (Android), AirPlay in the code (untested on iOS) | AirPlay and Chromecast mentioned | not mentioned | not mentioned | not mentioned | no |
| Watch | not available | not mentioned | not mentioned | not mentioned | Apple Watch mentioned | no |
| Other features | home screen widget (Android), tray and mini window (desktop), German and English | offline downloads for podcasts | live sports | location search, hosting from the phone | plain interface | scrolling text, remembers volume |
| Platforms | Android, web, Windows, Linux, macOS, iOS (release for Android, web, desktop first) | iOS (Android not checked) | iOS (Android not checked) | iOS (Android not checked) | iOS (Android not checked) | web |
| Rating in the German App Store | not published yet | 4.6 from 373,635 ratings | 4.67 from 100,985 ratings | 4.19 from 37 ratings | 4.62 from 15,926 ratings | not applicable |
| Latest version in the App Store | | 5.11.19 of 17 Nov 2026 | 42.9.0 of 16 Nov 2026 | 2.0.7 of 13 Nov 2025 | 12.2.1 of 30 Oct 2026 | |

The LINEFM Radio column shows the state of the code, not the state of a store. The app is not published in any store.

## Assessment

- The large providers (radio.de, TuneIn, Simple Radio) sell volume: tens of thousands of stations, podcasts, sports. LINEFM Radio does not compete on volume. It offers the LINEFM stations with features for everyday listening (sleep timer, alarm, favorites, history).
- The laut.fm app by LAUT AG has only 37 ratings in the German App Store. It is built for all laut.fm stations and for its own shows, not for LINEFM. Anyone who searches for LINEFM specifically finds no dedicated presence there. This is an observation, not a market analysis.
- The previous web app covers stations, history, favorites and sleep timer. LINEFM Radio adds background playback with lock screen controls, alarm, Cast, Android Auto, desktop features, and German and English.

## Gaps and opportunities (list of proposals)

These are proposals for planning and decision by LineFM Studios. No tickets were created for them.

| No. | Proposal | Evidence | Effort | Note |
|---|---|---|---|---|
| 1 | **Close the car and home gap on Apple devices:** publish CarPlay and AirPlay as soon as the Apple account exists. | radio.de and laut.fm mention CarPlay, radio.de mentions AirPlay. The code exists, the release is postponed (decision 21). | M, waits for the account and the CarPlay entitlement | Advertise only after testing on real devices ([release checklist](release-checklist.md)). |
| 2 | **Findability through "LINEFM" in the stores:** align name, subtitle and keywords (see [store listings](store-listings.md)) with the search terms of listeners, and use screenshots with the four stations. | The laut.fm app has 37 ratings in the German App Store and does not carry LINEFM in its name. | S | Do not use third-party trademarks in keywords. |
| 3 | **Check watch support (Apple Watch, Wear OS):** start and stop stations, show the track. | Simple Radio mentions Apple Watch. | L | Clarify the benefit before the effort, for example through feedback from the closed test. |
| 4 | **Show the schedule or host information** if the laut.fm interface delivers the data (endpoint `/schedule` according to earlier research, not used in the code). | laut.fm offers live hosting as a core feature. Listeners today see only the current track. | M | First check whether the interface reliably returns data for the LINEFM stations. |
| 5 | **Use "ad-free and no account" as a supported claim:** radio.de sells ad-freedom as Prime for 39.99 EUR. LINEFM Radio has no ads and no account. | Descriptions of radio.de and TuneIn (premium subscription). | S | Name only our own property, without comparison (rule of the store texts). Check legally before use (UWG, the German unfair competition act). |

## Sources (retrieved 21 Nov 2026)

- radio.de: <https://apps.apple.com/de/app/radio-de-radio-und-podcast/id311762416>, Prime: <https://apps.apple.com/de/app/radio-de-prime/id526364858>
- TuneIn: <https://apps.apple.com/de/app/tunein-radio-fm-musik-sport/id418987775>
- laut.fm: <https://apps.apple.com/de/app/laut-fm/id1595567340>
- Simple Radio: <https://apps.apple.com/de/app/simple-radio-fm-am-radiosender/id891132290>
- Data query: iTunes Search API, `https://itunes.apple.com/search?term=<Name>&entity=software&country=de` (official Apple interface)
- Previous web app: <https://app.linecast.de/>
