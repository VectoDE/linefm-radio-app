# Store listings

German original: [STORE-LISTINGS.md](../STORE-LISTINGS.md).

This page explains how the store texts for LINEFM Radio are organized and holds the texts that no tool reads. The store texts for Google Play and the App Store exist in German and English. They are not repeated here, see the note below.

The texts name only what the app can do today. Apple (iOS, macOS store, CarPlay, AirPlay) is not published yet. For that reason Apple does not appear in the texts for Google Play, Microsoft Store and Snap. The App Store section in the German file is a draft for later.

## Where the texts live

The German file is the source of truth for Google Play and the App Store. The machine-readable files under `fastlane/metadata/` are generated from it (`dart tool/store_metadata.dart --write`) and are never edited by hand. A test (`test/tool/store_metadata_test.dart`) and the CI check the character limits, completeness in both languages and that both sides match. To change a text, change it in the German file and run the command. The limits are listed at the top of `tool/store_metadata.dart` with source and date. Fields in blocks that start with `>` are taken over. The test also checks the number in brackets after each label.

The tool reads only the German file. To keep one source, this page does not repeat the Google Play and App Store text blocks. They are in these sections of the [German file](../STORE-LISTINGS.md), each in German and English:

- Google Play: minimum Android 8.0 (API 26); Google Play reads it from the app bundle and shows it itself, so the texts do not repeat it. Title (12 of 30 characters), short description (70 of 80), description (German 1275, English 1227 of 4000), what's new (14 of 500).
- App Store (Apple, draft, not published): name (12 of 30), subtitle (German 28, English 29 of 30), description (German 1053, English 1005 of 4000), keywords (at most 100 bytes), what's new (14 of 4000), privacy URL, support URL, marketing URL. The draft contains only features that run on iOS and are already described for Android. Android Auto, Chromecast and the Android widget are missing for that reason. CarPlay, AirPlay, widget and alarm are also missing until their effect on iOS has been checked on a real device (see the [release checklist](release-checklist.md)). The keywords are our own suggestion and do not come from the Play texts. They do not repeat the app name and name no third-party brands. The support URL points to the support page of the web app (`/support/`, English `/support/en/`). The contact address is support@linefm.de.

Before pasting a text, tick the approval in the [release checklist](release-checklist.md), section C. The character counts in the German file are in brackets and were counted with a script (spaces and line breaks count).

## Rules the texts follow

- No statement like "official app of the RadioGruppe". The line "LINEFM is an offering of RadioGruppe Deutschland on behalf of the LINEFM Group" matches the legal notice (Impressum).
- Radio3FM and FobFM are called partner stations because they are not LINEFM stations.
- No comparison with competitors, no superlatives, no numbers without a source.
- Chromecast only for Android, Android Auto only for Android, the widget only for Android.

---

## Microsoft Store

### German

**Produktname** (12 characters)

> LINEFM Radio

**Kurzbeschreibung** (kept short so it fits every view)

> LINEFM live hören, mit Favoriten, Sleeptimer, Wecker, Tray-Symbol und Mini-Fenster.

**Beschreibung**

> Hör LINEFM +MAIN, +RAP, +GAMING und +LOFI live, dazu die Partnersender Radio3FM und FobFM. Ohne Konto, ohne Werbung, kostenlos.
>
> Am Computer gibt es zusätzlich ein Symbol im Infobereich der Taskleiste (Tray), ein kleines Mini-Fenster, das im Vordergrund bleiben kann, Tastenkürzel und die Medientasten der Tastatur.
>
> Favoriten speichern und exportieren, Verlauf der zuletzt gespielten Titel, Sleeptimer (15, 30, 45 oder 60 Minuten) und Radiowecker mit Sender. Deutsch und Englisch, heller und dunkler Modus.
>
> Favoriten, Verlauf und Einstellungen bleiben auf deinem Gerät. Statistik und Absturzberichte gehen nur raus, wenn du zustimmst.
>
> LINEFM ist ein Angebot der RadioGruppe Deutschland im Auftrag der LINEFM Gruppe. LineFM Studios gehört Julian Gebauer. Entwickelt von Tim Hauke (VectoDE).

**Neu in dieser Version**

> Erste Version.

### English

**Product name**

> LINEFM Radio

**Short description** (kept short so it fits every view)

> Listen to LINEFM live, with favorites, sleep timer, alarm, tray icon and mini window.

**Description**

> Listen to LINEFM +MAIN, +RAP, +GAMING and +LOFI live, plus the partner stations Radio3FM and FobFM. No account, no ads, free.
>
> On the desktop you also get a tray icon, a small mini window that can stay on top, keyboard shortcuts and your keyboard's media keys.
>
> Save and export favorites, see the history of recently played tracks, use the sleep timer (15, 30, 45 or 60 minutes) and a radio alarm with your station. German and English, light and dark mode.
>
> Favorites, history and settings stay on your device. Usage statistics and crash reports are only sent if you agree.
>
> LINEFM is an offering of RadioGruppe Deutschland on behalf of the LINEFM Group. LineFM Studios is owned by Julian Gebauer. Developed by Tim Hauke (VectoDE).

**What's new**

> First release.

---

## Snap Store

Fields in `packaging/snap/snapcraft.yaml`: `summary` (at most 78 characters) and `description`. The Snap Store shows only one language, so the text is English with one German line.

**summary** (59 characters)

> Live radio of the LINEFM stations, with favorites and alarm

**description**

> Listen to LINEFM +MAIN, +RAP, +GAMING and +LOFI live, plus the partner stations Radio3FM and FobFM. Favorites, history, sleep timer, radio alarm, tray icon, mini window and media keys. No account, no ads.
>
> Deutsch: LINEFM live hören, mit Favoriten, Verlauf, Sleeptimer und Radiowecker. Ohne Konto, ohne Werbung.
>
> LINEFM is an offering of RadioGruppe Deutschland on behalf of the LINEFM Group. LineFM Studios is owned by Julian Gebauer. Developed by Tim Hauke (VectoDE).

---

## Flathub (AppStream)

Fields in `linux/de.linefm.app.metainfo.xml`. Flathub recommends a summary of at most 35 characters, without a period at the end and without the app name.

**summary** (EN, 33 characters)

> Live radio of the LINEFM stations

**summary** (DE, 28 characters)

> Live-Radio der LINEFM-Sender

The description is already in the metainfo file (English and German). If the features change, update it there and here together.

---

## Age rating and target audience (answers for all stores)

Decision of the owner: age rating 13+ everywhere, target audience 13+, no children's audience. Reason: the stations play unfiltered music, and some songs (mainly +RAP) contain strong language. The owner enters the answers in the consoles. The stores calculate the result themselves.

| Store | Where | Answer |
|---|---|---|
| Google Play | Play Console > Target audience and content | Target audience "13 and older" only, no children |
| Google Play | Play Console > Content rating (IARC) | Category music/streaming app. Violence, sexuality, gambling, drugs: no. Strong language: yes, unfiltered music with strong language. User interaction, purchases, location: no. Expected result 12+/13+ depending on region |
| App Store | App Store Connect > App Information > Age Rating | Answer the questions of the current system honestly (strong language occasionally), target 13+ |
| Microsoft Store | Partner Center > Age ratings (IARC) | Same answers as for Google Play, target 13+ |
| Flathub | `linux/de.linefm.app.metainfo.xml` | OARS 1.1, `language-profanity` = `moderate`, all other attributes empty |
| Snap Store | – | The Snap Store has no age rating |

The detailed answers per store are in [STORE-POLICIES.de.md](../STORE-POLICIES.de.md#antworten-zur-altersfreigabe-alle-stores) (German). If content or features change (for example chat or purchases), the questionnaires must be submitted again.

---

## Play Console declarations

For apps that target Android 14 or higher, Google requires two explanations: one for the foreground service and one for `USE_FULL_SCREEN_INTENT`. The texts below are meant to be pasted in by LineFM Studios. The developer does not enter anything in the console.

### Sources (retrieved 19 Nov 2026)

- Google Play Help, "Understanding foreground service and full-screen intent requirements": <https://support.google.com/googleplay/android-developer/answer/13392821>
- Android Developers, Foreground service types (type `mediaPlayback`, permission `FOREGROUND_SERVICE_MEDIA_PLAYBACK`): <https://developer.android.com/develop/background-work/services/fgs/service-types>
- Android Developers, behavior changes in Android 14: <https://developer.android.com/about/versions/14/behavior-changes-all>

What the help page says (in substance, as of the retrieval):

- For each foreground service type, Google asks in the console (Policy > App content) for a **description of the functionality**, the **impact on the user** if the task does not start right away (deferred) or is interrupted (paused or restarted), a **link to a video** that shows the feature, and a **use case** from a list or as free text.
- For `mediaPlayback`, the video should show how the user starts playback. Playback must be started by the user.
- For `USE_FULL_SCREEN_INTENT`, the console needs a statement whether the core function of the app allows the permission. Since Android 14 it is granted automatically only to apps whose core function is calls or alarms. Other apps may use it if the user grants it. An app that does not give the statement, or does not get it approved, must ask on new installs and must keep working without full screen if the user declines.
- The page does not say which **link type** applies to the video (unlisted, public, Drive). **To check:** when you fill in the console, read what the field accepts. An unlisted YouTube link that plays without sign-in is the usual choice.
- According to the page, core function means the main purpose of the app, without which it would be broken or unusable. For LINEFM Radio the main purpose is live radio. The radio alarm is an important function, but not the only one. **Risk:** Google may reject the statement for that reason (see the [setup guide](setup-guide.md), step 6.6). The text below describes the function honestly and does not claim a different core function.

Have the developer check beforehand: in the finished manifest, `mediaPlayback` appears only where the app needs it, and the alarm service of the `alarm` package has a fitting type. This is not verified yet.

### 1. Declaration USE_FULL_SCREEN_INTENT

#### German

**Beschreibung der Funktion**

> LINEFM Radio enthält einen Radiowecker. Der Nutzer stellt den Wecker selbst in der App: Uhrzeit, Wochentage und Sender. Zur eingestellten Zeit startet die App den gewählten Sender und zeigt bei gesperrtem Bildschirm einen Vollbild-Weckbildschirm mit den Knöpfen "Schlummern" und "Ausschalten". Dafür braucht die App die Berechtigung USE_FULL_SCREEN_INTENT. Ohne sie erscheint der Wecker nur als kleine Benachrichtigung, und ein Nutzer, der schläft, sieht und hört ihn womöglich nicht. Die Vollbild-Anzeige dient nur dem vom Nutzer gestellten Wecker, nie Werbung oder anderen Inhalten.

**Auswirkung, wenn die Berechtigung fehlt**

> Der Wecker klingelt weiter (Ton und Benachrichtigung), zeigt aber keinen Vollbildschirm. Abschalten geht dann nur über die Benachrichtigung. Die App fragt bei Bedarf nach der Erlaubnis und läuft ohne sie weiter.

#### English

**Description of the functionality**

> LINEFM Radio includes a radio alarm clock. The user sets the alarm in the app: time, weekdays and station. At the set time the app starts the chosen station and, while the screen is locked, shows a full-screen alarm screen with "Snooze" and "Turn off" buttons. The app needs the USE_FULL_SCREEN_INTENT permission for this. Without it the alarm only appears as a small notification, and a sleeping user may not see or hear it. The full-screen display serves only the alarm the user has set, never advertising or other content.

**Impact if the permission is missing**

> The alarm still sounds (audio and notification) but shows no full-screen screen. Turning it off is then only possible from the notification. The app asks the user for the permission when needed and keeps working without it.

### 2. Foreground service type mediaPlayback

Permission: `FOREGROUND_SERVICE_MEDIA_PLAYBACK`. Manifest: `android:foregroundServiceType="mediaPlayback"`. Use case: Media playback from the list. If the list does not offer it, use the free text: "Live radio playback in the background".

#### German

**Beschreibung der Funktion**

> LINEFM Radio spielt Live-Radio-Streams ab. Der Vordergrunddienst hält die Wiedergabe am Laufen, wenn der Nutzer die App verlässt oder den Bildschirm sperrt. Er zeigt eine laufende Benachrichtigung mit Sendername, aktuellem Titel und Medientasten. Der Dienst startet nur, wenn der Nutzer in der App auf Wiedergabe tippt oder ein vom Nutzer gestellter Radiowecker auslöst. Er endet, wenn der Nutzer stoppt, der Sleeptimer abläuft oder die Benachrichtigung beendet wird. Ohne Nutzeraktion läuft keine Wiedergabe, die App spielt keine Hintergrundmusik von sich aus.

**Auswirkung, wenn das System die Aufgabe verzögert oder unterbricht**

> Bei einer Verzögerung startet die Wiedergabe später oder gar nicht, der Nutzer hört kein Radio, obwohl er Wiedergabe gewählt hat. Bei einer Unterbrechung bricht der Ton ab, sobald die App im Hintergrund ist oder der Bildschirm sperrt. Beim Wecker heißt das: Der Nutzer wird nicht geweckt. Er muss die App dann von Hand öffnen und die Wiedergabe neu starten.

#### English

**Description of the functionality**

> LINEFM Radio plays live radio streams. The foreground service keeps playback running when the user leaves the app or locks the screen. It shows an ongoing notification with the station name, current track and media controls. The service only starts when the user taps play in the app or when a radio alarm set by the user fires. It ends when the user stops playback, the sleep timer expires or the notification is dismissed. Nothing plays without a user action, and the app does not play background music on its own.

**Impact if the system defers or interrupts the task**

> If the service is deferred, playback starts late or not at all, and the user hears no radio although they chose to play. If it is interrupted, the audio stops as soon as the app is in the background or the screen locks. For the alarm this means the user is not woken. The user then has to reopen the app and restart playback by hand.

### 3. Video script (30 seconds at most)

One video for both explanations. Portrait, 1080 x 1920. Short text overlay per scene, preferably in English for the Google reviewers.

| Scene | Seconds | On screen | Overlay |
|---|---|---|---|
| 1 | 0 to 3 | App starts, station list | "Open LINEFM Radio" |
| 2 | 3 to 7 | User taps a station, playback starts, player shows the track | "User taps play" |
| 3 | 7 to 11 | User goes to the home screen, app in the background, sound keeps playing | "Playback continues in background" |
| 4 | 11 to 15 | Pull down the notification: station name, track, media buttons. User stops, the notification disappears | "Ongoing notification with media controls, ends on stop" |
| 5 | 15 to 19 | Open the app, alarm page, set the alarm to the next minute, choose a station | "User sets a radio alarm" |
| 6 | 19 to 22 | Lock the device (side button), screen dark | "Screen locked" |
| 7 | 22 to 27 | Alarm rings: full screen on the lock screen with "Snooze" and "Turn off" (German UI: "Schlummern" and "Ausschalten"), sound plays | "Alarm shows full screen on lock screen" |
| 8 | 27 to 30 | User taps "Turn off" (German UI: "Ausschalten"), sound ends | "User turns alarm off" |

Recording notes:

- Screen recording on a real Android device with Android 14 or newer: quick setting "Screen record" or `adb shell screenrecord`. Cut out the waiting time (for example until the alarm fires), for instance with DaVinci Resolve or ffmpeg.
- No private data in the picture: switch on Do Not Disturb so that no notifications from other apps appear, no names, no contacts, no real calendar.
- Show only stations with an approved logo, no third-party covers in large view.
- Upload as an **unlisted** YouTube link (plays without sign-in but is not publicly listed). Alternatively use a link that opens without sign-in. Check which link type the console accepts before you enter it.
- Enter the link in both declarations (full screen and foreground service). Do not put the video in the repository.

---

## Invitation to the closed test (Google Play)

A private developer account needs at least 12 testers who take part in the test for 14 days before the first release. The invitation goes out by email or messenger. The link to the test comes from the Play Console (Testing and release > Closed testing > Testers > Copy link).

### German

**Betreff:** Hilfst du beim Test von LINEFM Radio? (14 Tage)

> Hallo {{NAME}},
>
> wir bringen die LINEFM-Radio-App für Android heraus. Google verlangt vorher einen Test mit mindestens 12 Personen über 14 Tage. Du kannst dabei sein, ohne dich um etwas zu kümmern.
>
> So geht es:
>
> 1. Öffne diesen Link auf deinem Android-Handy und melde dich mit dem Google-Konto an, das du bei uns angegeben hast: {{TEST_LINK}}
> 2. Tippe auf "Tester werden" und installiere die App über den Play Store.
> 3. Lass die App bis zum {{TESTENDE}} installiert. Starte sie ab und zu und hör kurz rein. Mehr ist nicht nötig. Wenn du magst, probiere Favoriten, Sleeptimer und Wecker aus.
>
> Wenn etwas hakt, schreib mir ein paar Zeilen mit Handy-Modell und was passiert ist: {{KONTAKT}}.
>
> Danke dir!
> {{ABSENDER}}

### English

**Subject:** Can you help test LINEFM Radio? (14 days)

> Hi {{NAME}},
>
> we are about to release the LINEFM Radio app for Android. Google requires a test with at least 12 people over 14 days first. You can join without much effort.
>
> How it works:
>
> 1. Open this link on your Android phone and sign in with the Google account you gave us: {{TEST_LINK}}
> 2. Tap "Become a tester" and install the app from the Play Store.
> 3. Keep the app installed until {{TESTENDE}}. Open it now and then and listen for a moment. That is all we need. If you like, try favorites, sleep timer and alarm.
>
> If something goes wrong, send me a few lines with your phone model and what happened: {{KONTAKT}}.
>
> Thank you!
> {{ABSENDER}}

You fill in the placeholders in curly brackets yourself. No real names or addresses are stored.

---

## Tester list (template)

Create the list with the testers' Google accounts in the Play Console as an email list (Testing and release > Closed testing > Testers > Create email list). Google accepts the accounts one by one or as a CSV file with one address per line. It also helps to keep a separate table that only you have, to track the 14 days.

| No. | Name | Google account (email) | Invited on | Accepted | Installed on | Still in on day 14 | Note |
|---|---|---|---|---|---|---|---|
| 1 | {{NAME}} | {{EMAIL}} | | | | | |
| 2 | | | | | | | |
| 3 | | | | | | | |
| 4 | | | | | | | |
| 5 | | | | | | | |
| 6 | | | | | | | |
| 7 | | | | | | | |
| 8 | | | | | | | |
| 9 | | | | | | | |
| 10 | | | | | | | |
| 11 | | | | | | | |
| 12 | | | | | | | |
| 13 (reserve) | | | | | | | |
| 14 (reserve) | | | | | | | |

Notes:

- Invite more than 12 people. Anyone who drops out before day 14 no longer counts, and Google counts the testers who stay in the whole time.
- Testers need a Google account and an Android device. Testers must not pass the list on to each other. The link works only for the accounts on the list.
- Tester email addresses are personal data. Keep them only while the test runs, and do not put the table in the repository.
- State of the Google rule: November 2026. Google changes the requirement (12 testers, 14 days) from time to time. Check the Play Console before you start.
