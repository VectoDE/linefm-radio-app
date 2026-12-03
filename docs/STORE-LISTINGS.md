# Store-Texte

Fertige Texte für die Store-Einträge von LINEFM Radio, jeweils Deutsch und Englisch. Sie nennen nur, was die App heute kann. Apple (iOS, macOS-Store, CarPlay, AirPlay) ist noch nicht veröffentlicht und kommt deshalb in den Texten für Google Play, Microsoft Store und Snap nicht vor. Der Abschnitt "App Store (Apple)" ist ein Entwurf für später.

**Diese Datei ist die Quelle der Wahrheit** für Google Play und den App Store. Die maschinenlesbaren Dateien unter `fastlane/metadata/` werden daraus erzeugt (`dart tool/store_metadata.dart --write`) und nie von Hand bearbeitet. Ein Test (`test/tool/store_metadata_test.dart`) und die CI prüfen Zeichenlimits, Vollständigkeit in beiden Sprachen und dass beide Seiten übereinstimmen. Wer einen Text ändert, ändert ihn hier und führt den Befehl aus. Die Limits stehen im Kopf von `tool/store_metadata.dart` mit Quelle und Abrufdatum. Felder in Textblöcken mit `>` werden übernommen, die Zahl in Klammern hinter der Bezeichnung prüft der Test mit.

Vor dem Einfügen: Die Freigabe in [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md), Abschnitt C, abhaken. Die Zeichenzahlen stehen in Klammern und wurden mit einem Skript gezählt (Leerzeichen und Zeilenumbrüche zählen mit).

Regeln, an die sich die Texte halten:

- Keine Aussage wie "offizielle App der RadioGruppe". Der Hinweis "LINEFM ist ein Angebot der RadioGruppe Deutschland im Auftrag der LINEFM Gruppe" entspricht dem Impressum.
- Radio3FM und FobFM heißen Partnersender, weil sie keine LINEFM-Sender sind.
- Kein Wettbewerbsvergleich, keine Superlative, keine Zahlen ohne Beleg.
- Chromecast nur für Android, Android Auto nur für Android, das Widget nur für Android.

---

## Google Play

Mindestversion: Android 8.0 (API 26). Google Play liest sie aus dem App-Paket und zeigt sie selbst an, die Texte unten nennen sie deshalb nicht.

### Deutsch

**Titel** (12 von 30 Zeichen)

> LINEFM Radio

**Kurzbeschreibung** (70 von 80 Zeichen)

> LINEFM live hören, mit Favoriten, Verlauf, Sleeptimer und Radiowecker.

**Beschreibung** (1275 von 4000 Zeichen)

> Hör LINEFM +MAIN, +RAP, +GAMING und +LOFI live, dazu die Partnersender Radio3FM und FobFM. Ohne Konto, ohne Werbung, kostenlos.
>
> Was die App kann:
>
> • Live-Radio mit Sendername, aktuellem Titel und Cover. Die Wiedergabe läuft im Hintergrund weiter, auch bei gesperrtem Bildschirm.
> • Medientasten, Kopfhörertaste und Sperrbildschirm steuern die Wiedergabe.
> • Favoriten: Songs und Sender merken, teilen und exportieren.
> • Verlauf der zuletzt gespielten Titel.
> • Sleeptimer mit 15, 30, 45 oder 60 Minuten.
> • Radiowecker: Du wachst mit deinem Sender auf. Klingt der Stream nicht, spielt das Handy den normalen Alarmton.
> • Homescreen-Widget mit Sender und Titel.
> • Android Auto und Chromecast.
> • Deutsch und Englisch, heller und dunkler Modus, für Handy und Tablet.
>
> Datenschutz in Kürze: Favoriten, Verlauf und Einstellungen bleiben auf deinem Gerät. Die App braucht kein Konto. Statistik und Absturzberichte werden nur gesendet, wenn du ausdrücklich zustimmst.
>
> Hinweis: Das Programm kommt von laut.fm. Je nach Sender können Lieder Kraftausdrücke enthalten. Die Namen und Logos der Sender gehören den jeweiligen Betreibern.
>
> LINEFM ist ein Angebot der RadioGruppe Deutschland im Auftrag der LINEFM Gruppe. LineFM Studios gehört Julian Gebauer. Entwickelt von Tim Hauke (VectoDE).

**Neuerungen** (14 von 500 Zeichen)

> Erste Version.

### English

**Title** (12 of 30 characters)

> LINEFM Radio

**Short description** (70 of 80 characters)

> Listen to LINEFM live, with favorites, history, sleep timer and alarm.

**Description** (1227 of 4000 characters)

> Listen to LINEFM +MAIN, +RAP, +GAMING and +LOFI live, plus the partner stations Radio3FM and FobFM. No account, no ads, free.
>
> What the app does:
>
> • Live radio with station name, current track and cover art. Playback continues in the background, also with the screen locked.
> • Media keys, headset button and lock screen control playback.
> • Favorites: save songs and stations, share and export them.
> • History of recently played tracks.
> • Sleep timer with 15, 30, 45 or 60 minutes.
> • Radio alarm: wake up to your station. If the stream is not reachable, the phone plays its normal alarm sound.
> • Home screen widget with station and track.
> • Android Auto and Chromecast.
> • German and English, light and dark mode, for phone and tablet.
>
> Privacy in short: favorites, history and settings stay on your device. The app needs no account. Usage statistics and crash reports are only sent if you explicitly agree.
>
> Note: The programme comes from laut.fm. Depending on the station, songs may contain strong language. Station names and logos belong to their respective operators.
>
> LINEFM is an offering of RadioGruppe Deutschland on behalf of the LINEFM Group. LineFM Studios is owned by Julian Gebauer. Developed by Tim Hauke (VectoDE).

**What's new** (14 of 500 characters)

> First release.

---

## App Store (Apple, Entwurf, noch nicht veröffentlicht)

Entwurf für die spätere Veröffentlichung. Er enthält nur Funktionen, die auf iOS laufen und die oben schon für Android beschrieben sind. Android Auto, Chromecast und das Android-Widget fehlen deshalb. CarPlay, AirPlay, Widget und Wecker fehlen ebenfalls, bis ihre Wirkung auf iOS auf einem echten Gerät geprüft ist (siehe [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md)). Die Schlüsselwörter sind ein Vorschlag von uns und kommen nicht aus den Play-Texten: Sie wiederholen den App-Namen nicht und nennen keine fremden Marken. Die Support-URL zeigt auf die Support-Seite der Web-App (`/support/`, englisch `/support/en/`), die Kontaktadresse ist support@linefm.de.

Wecker-Zeile für später (erst nach der Geräteprüfung in die Beschreibung übernehmen, sie verspricht unter iOS 26.1 keinen echten Wecker). Deutsch: „Radiowecker: Ab iOS 26.1 klingelt er wie der Wecker der Uhr-App, ein Tipp auf „Radio“ startet deinen Sender. Auf älteren iOS-Versionen weckt dich eine Mitteilung, die Stummschaltung und Fokus folgt.“ Englisch: "Radio alarm: on iOS 26.1 and later it rings like the Clock app alarm, and a tap on "Radio" starts your station. On older iOS versions a notification wakes you; it follows silent mode and Focus."

### Deutsch

**Name** (12 von 30 Zeichen)

> LINEFM Radio

**Untertitel** (28 von 30 Zeichen)

> Live-Radio der LINEFM-Sender

**Beschreibung** (1053 von 4000 Zeichen)

> Hör LINEFM +MAIN, +RAP, +GAMING und +LOFI live, dazu die Partnersender Radio3FM und FobFM. Ohne Konto, ohne Werbung, kostenlos.
>
> Was die App kann:
>
> • Live-Radio mit Sendername, aktuellem Titel und Cover. Die Wiedergabe läuft im Hintergrund weiter, auch bei gesperrtem Bildschirm.
> • Sperrbildschirm und Kopfhörertaste steuern die Wiedergabe.
> • Favoriten: Songs und Sender merken, teilen und exportieren.
> • Verlauf der zuletzt gespielten Titel.
> • Sleeptimer mit 15, 30, 45 oder 60 Minuten.
> • Deutsch und Englisch, heller und dunkler Modus.
>
> Datenschutz in Kürze: Favoriten, Verlauf und Einstellungen bleiben auf deinem Gerät. Die App braucht kein Konto. Statistik und Absturzberichte werden nur gesendet, wenn du ausdrücklich zustimmst.
>
> Hinweis: Das Programm kommt von laut.fm. Je nach Sender können Lieder Kraftausdrücke enthalten. Die Namen und Logos der Sender gehören den jeweiligen Betreibern.
>
> LINEFM ist ein Angebot der RadioGruppe Deutschland im Auftrag der LINEFM Gruppe. LineFM Studios gehört Julian Gebauer. Entwickelt von Tim Hauke (VectoDE).

**Schlüsselwörter** (Bytes, höchstens 100)

> Radio,Webradio,Livestream,Sleeptimer,Favoriten,Rap,Lofi,Gaming,Musik

**Neu in dieser Version** (14 von 4000 Zeichen)

> Erste Version.

**Datenschutz-URL**

> https://app.linefm.de/privacy/

**Support-URL**

> https://app.linefm.de/support/

**Marketing-URL**

> https://app.linefm.de/

### English

**Name** (12 of 30 characters)

> LINEFM Radio

**Subtitle** (29 of 30 characters)

> Live radio of LINEFM stations

**Description** (1005 of 4000 characters)

> Listen to LINEFM +MAIN, +RAP, +GAMING and +LOFI live, plus the partner stations Radio3FM and FobFM. No account, no ads, free.
>
> What the app does:
>
> • Live radio with station name, current track and cover art. Playback continues in the background, also with the screen locked.
> • Lock screen and headset button control playback.
> • Favorites: save songs and stations, share and export them.
> • History of recently played tracks.
> • Sleep timer with 15, 30, 45 or 60 minutes.
> • German and English, light and dark mode.
>
> Privacy in short: favorites, history and settings stay on your device. The app needs no account. Usage statistics and crash reports are only sent if you explicitly agree.
>
> Note: The programme comes from laut.fm. Depending on the station, songs may contain strong language. Station names and logos belong to their respective operators.
>
> LINEFM is an offering of RadioGruppe Deutschland on behalf of the LINEFM Group. LineFM Studios is owned by Julian Gebauer. Developed by Tim Hauke (VectoDE).

**Keywords** (bytes, at most 100)

> Radio,Webradio,Livestream,Sleeptimer,Favoriten,Rap,Lofi,Gaming,Musik

**What's new** (14 of 4000 characters)

> First release.

**Privacy URL**

> https://app.linefm.de/privacy/en/

**Support URL**

> https://app.linefm.de/support/en/

**Marketing URL**

> https://app.linefm.de/

---

## App Store Prüfung (Apple)

Gilt für die ganze App, nicht je Sprache. `dart tool/store_metadata.dart --write` erzeugt daraus `fastlane/metadata/copyright.txt` und `fastlane/metadata/review_information/notes.txt`; fastlane deliver lädt beides mit hoch. Die Kontaktdaten für die Prüfung (Vorname, Nachname, Telefon, E-Mail) liefert der Kunde; bis dahin fehlen die Dateien absichtlich und deliver lässt die Werte in App Store Connect unverändert. Ein Demo-Konto gibt es nicht, die App hat keine Anmeldung. `{{firstYear}}` setzt das Werkzeug aus `firstYear` in `config/copyright.yaml` ein (ohne die Datei aus `config/copyright.example.yaml`), dem Jahr der ersten Veröffentlichung wie in allen Builds; der Inhaber der Rechte ist derselbe wie in den App-Informationen der Builds.

### Alle Sprachen

**Copyright**

> {{firstYear}} LineFM Studios

**Hinweise für die Prüfung**

> LINEFM Radio plays the LINEFM web radio stations (streams hosted by laut.fm). No login and no account: every feature works right after the first start, there are no in-app purchases and no ads.
>
> How to test:
> 1. Start the app and tap a station to play it. Playback continues in the background and on the lock screen.
> 2. Favorites: mark the current song or station with the star. The favorites list exports them as CSV or text.
> 3. Radio alarm: Alarm > Add alarm, pick a time a few minutes ahead. On iOS 26.1 and later it rings through AlarmKit (the app asks for permission); the "Radio" button in the alarm opens the app and starts the station. On older iOS versions a notification appears instead; tapping it starts the station.
> 4. Chromecast (iPhone and iPad only): needs a Cast device in the same network and local network access, which iOS asks for.
> 5. AirPlay: the AirPlay button opens the system picker.
>
> Mac app: the App Sandbox is on. Entitlements: network.client (streams) and files.user-selected.read-write (favorites import and export through the system open and save dialogs). No other file access.
>
> Content rights: the client holds an agreement with laut.fm for the streams and will provide it on request.

---

## Microsoft Store

### Deutsch

**Produktname** (12 Zeichen)

> LINEFM Radio

**Kurzbeschreibung** (kurz gehalten, damit sie in jeder Ansicht passt)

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

Felder in `packaging/snap/snapcraft.yaml`: `summary` (höchstens 78 Zeichen) und `description`. Der Snap-Store zeigt nur eine Sprache, deshalb Englisch mit deutscher Zeile.

**summary** (59 Zeichen)

> Live radio of the LINEFM stations, with favorites and alarm

**description**

> Listen to LINEFM +MAIN, +RAP, +GAMING and +LOFI live, plus the partner stations Radio3FM and FobFM. Favorites, history, sleep timer, radio alarm, tray icon, mini window and media keys. No account, no ads.
>
> Deutsch: LINEFM live hören, mit Favoriten, Verlauf, Sleeptimer und Radiowecker. Ohne Konto, ohne Werbung.
>
> LINEFM is an offering of RadioGruppe Deutschland on behalf of the LINEFM Group. LineFM Studios is owned by Julian Gebauer. Developed by Tim Hauke (VectoDE).

---

## Flathub (AppStream)

Felder in `linux/de.linefm.app.metainfo.xml`. Flathub empfiehlt eine Zusammenfassung von höchstens 35 Zeichen, ohne Punkt am Ende und ohne den App-Namen.

**summary** (EN, 33 Zeichen)

> Live radio of the LINEFM stations

**summary** (DE, 28 Zeichen)

> Live-Radio der LINEFM-Sender

Die Beschreibung steht bereits in der Metainfo (Englisch und Deutsch). Wenn sich die Funktionen ändern, dort und hier gemeinsam anpassen.

---

## Altersfreigabe und Zielgruppe (Antworten für alle Stores)

Entscheidung des Inhabers: Altersfreigabe 13+ überall, Zielgruppe 13+, keine Kinderzielgruppe. Grund: Die Sender spielen ungefilterte Musik, einzelne Lieder (vor allem +RAP) enthalten Kraftausdrücke. Die Antworten trägt der Inhaber in den Konsolen ein, die Stores berechnen das Ergebnis selbst.

| Store | Wo | Antwort |
|---|---|---|
| Google Play | Play Console > Zielgruppe und Inhalte | Zielgruppe nur "13 und älter", keine Kinder |
| Google Play | Play Console > Einstufung des Inhalts (IARC) | Kategorie Musik-/Streaming-App. Gewalt, Sexualität, Glücksspiel, Drogen: nein. Kraftausdrücke: ja, ungefilterte Musik mit Kraftausdrücken. Nutzerinteraktion, Käufe, Standort: nein. Erwartetes Ergebnis 12+/13+ je Region |
| App Store | App Store Connect > App-Informationen > Altersfreigabe | Antworten je Frage in der Tabelle unten, Ziel 13+ |
| Microsoft Store | Partner Center > Altersfreigaben (IARC) | Gleiche Antworten wie bei Google Play, Ziel 13+ |
| Flathub | `linux/de.linefm.app.metainfo.xml` | OARS 1.1, `language-profanity` = `moderate`, alle anderen Attribute leer |
| Snap Store | – | Der Snap Store kennt keine Altersangabe |

### Apple: Antworten je Frage (Stand 02.12.2026)

Apple fragt seit dem neuen Altersfreigabesystem (Stufen 4+, 9+, 13+, 16+, 18+) zuerst nach Funktionen der App, dann nach Inhalten mit den Stufen „Keine“, „Selten/leicht“ und „Häufig/stark“. Quelle: [Altersfreigabe festlegen](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating) und [Referenz der Altersfreigaben](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions), abgerufen 02.12.2026. Die genaue Fragenliste zeigt App Store Connect erst im Konto des Kunden; weicht sie ab, gilt der Grundsatz: ehrlich nach dem ungefilterten Programm antworten. Die rechtliche Bewertung bleibt beim Anwalt des Kunden.

| Frage | Antwort | Grund |
|---|---|---|
| Elterliche Kontrollen in der App | Nein | Keine Kinderschutzfunktion |
| Altersprüfung in der App | Nein | Kein Konto, keine Altersabfrage |
| Uneingeschränkter Webzugang | Nein | Nur feste Links (Datenschutz, Support, Musikdienste), kein Browser |
| Von Nutzern erstellte Inhalte | Nein | Keine Uploads, keine Kommentare |
| Nachrichten und Chat | Nein | Kein Chat |
| Werbung | Nein | Keine Werbung in der App; Moderationen im Programm sind Radioinhalt |
| Kraftausdrücke oder derber Humor | Selten/leicht | Ungefilterte Musik, einzelne Lieder vor allem auf +RAP |
| Anspielungen auf Alkohol, Tabak, Drogen | Selten/leicht | Liedtexte, nicht steuerbar |
| Reife oder anzügliche Themen | Selten/leicht | Liedtexte, nicht steuerbar |
| Horror- oder Angstthemen | Keine | |
| Sexuelle Inhalte oder Nacktheit, explizite sexuelle Inhalte | Keine | Keine Bilder außer Covern der Plattenfirmen |
| Gewalt (Cartoon, realistisch, anhaltend), Waffen | Keine | |
| Medizinische oder Gesundheitsthemen | Keine | |
| Glücksspiel, simuliertes Glücksspiel, Gewinnspiele, Lootboxen | Nein | |

Erwartetes Ergebnis: 13+. Kommt in App Store Connect ein anderes Ergebnis heraus, nicht die Antworten verbiegen, sondern dem Entwickler Bescheid geben. Eintragen macht der Inhaber im Konto des Kunden.

Die ausführlichen Antworten je Store stehen in [STORE-POLICIES.de.md](STORE-POLICIES.de.md#antworten-zur-altersfreigabe-alle-stores). Ändern sich Inhalte oder Funktionen (zum Beispiel Chat oder Käufe), müssen Fragebögen neu eingereicht werden.

---

## Play-Console-Deklarationen

Google verlangt für Apps mit Zielversion Android 14 oder höher zwei Erklärungen: für den Vordergrunddienst (Foreground Service) und für `USE_FULL_SCREEN_INTENT`. Die Texte unten sind für LineFM Studios zum Einfügen gedacht. Der Entwickler trägt nichts in die Console ein.

### Quellen (abgerufen am 19.11.2026)

- Google Play Hilfe, "Understanding foreground service and full-screen intent requirements": <https://support.google.com/googleplay/android-developer/answer/13392821>
- Android Developers, Foreground service types (Typ `mediaPlayback`, Berechtigung `FOREGROUND_SERVICE_MEDIA_PLAYBACK`): <https://developer.android.com/develop/background-work/services/fgs/service-types>
- Android Developers, Verhaltensänderungen Android 14: <https://developer.android.com/about/versions/14/behavior-changes-all>

Was die Hilfeseite sagt (sinngemäß, Stand der Abfrage):

- Je Vordergrunddienst-Typ verlangt Google in der Console (Richtlinie > App-Inhalte): eine **Beschreibung der Funktion**, die **Auswirkung für den Nutzer**, wenn die Aufgabe nicht sofort startet (verzögert) oder unterbrochen wird (pausiert oder neu gestartet), einen **Link zu einem Video**, das die Funktion zeigt, und einen **Anwendungsfall** aus einer Liste oder als eigener Text.
- Für `mediaPlayback` soll das Video zeigen, wie der Nutzer die Wiedergabe startet. Die Wiedergabe muss vom Nutzer ausgehen.
- Für `USE_FULL_SCREEN_INTENT` ist eine Erklärung in der Console nötig, ob die Kernfunktion der App die Berechtigung erlaubt. Seit Android 14 wird sie nur Apps mit Anruf- oder Wecker-Kernfunktion automatisch gewährt. Andere Apps dürfen sie nutzen, wenn der Nutzer sie erteilt. Wer die Erklärung nicht abgibt oder nicht genehmigt bekommt, muss auf Neuinstallationen nachfragen und bei Ablehnung ohne Vollbild weiterlaufen.
- Welche **Linkart** für das Video gilt (nicht gelistet, öffentlich, Drive), nennt die Seite nicht. **Prüfen:** Beim Eintragen in der Console nachlesen, was das Feld akzeptiert. Üblich ist ein nicht gelisteter YouTube-Link, der ohne Anmeldung abspielt.
- Kernfunktion heißt laut Seite: der Hauptzweck der App, ohne den sie kaputt oder unbrauchbar wäre. Bei LINEFM Radio ist der Hauptzweck Live-Radio, der Radiowecker eine wichtige, aber nicht die einzige Funktion. **Risiko:** Google kann die Erklärung deshalb ablehnen (siehe [SETUP.md](SETUP.md), Schritt 6.6). Der Text unten beschreibt die Funktion ehrlich und behauptet keine andere Kernfunktion.

Vorher vom Entwickler prüfen lassen: Im fertigen Manifest steht `mediaPlayback` nur dort, wo die App es braucht, und der Wecker-Dienst des Pakets `alarm` hat einen passenden Typ. Das ist noch nicht belegt.

### 1. Deklaration USE_FULL_SCREEN_INTENT

#### Deutsch

**Beschreibung der Funktion**

> LINEFM Radio enthält einen Radiowecker. Der Nutzer stellt den Wecker selbst in der App: Uhrzeit, Wochentage und Sender. Zur eingestellten Zeit startet die App den gewählten Sender und zeigt bei gesperrtem Bildschirm einen Vollbild-Weckbildschirm mit den Knöpfen "Schlummern" und "Ausschalten". Dafür braucht die App die Berechtigung USE_FULL_SCREEN_INTENT. Ohne sie erscheint der Wecker nur als kleine Benachrichtigung, und ein Nutzer, der schläft, sieht und hört ihn womöglich nicht. Die Vollbild-Anzeige dient nur dem vom Nutzer gestellten Wecker, nie Werbung oder anderen Inhalten.

**Auswirkung, wenn die Berechtigung fehlt**

> Der Wecker klingelt weiter (Ton und Benachrichtigung), zeigt aber keinen Vollbildschirm. Abschalten geht dann nur über die Benachrichtigung. Die App fragt bei Bedarf nach der Erlaubnis und läuft ohne sie weiter.

#### English

**Description of the functionality**

> LINEFM Radio includes a radio alarm clock. The user sets the alarm in the app: time, weekdays and station. At the set time the app starts the chosen station and, while the screen is locked, shows a full-screen alarm screen with "Snooze" and "Turn off" buttons. The app needs the USE_FULL_SCREEN_INTENT permission for this. Without it the alarm only appears as a small notification, and a sleeping user may not see or hear it. The full-screen display serves only the alarm the user has set, never advertising or other content.

**Impact if the permission is missing**

> The alarm still sounds (audio and notification) but shows no full-screen screen. Turning it off is then only possible from the notification. The app asks the user for the permission when needed and keeps working without it.

### 2. Vordergrunddienst-Typ mediaPlayback

Permission: `FOREGROUND_SERVICE_MEDIA_PLAYBACK`. Manifest: `android:foregroundServiceType="mediaPlayback"`. Anwendungsfall: Medienwiedergabe (Media playback) aus der Liste. Bietet die Liste das nicht an, eigener Text: "Live radio playback in the background".

#### Deutsch

**Beschreibung der Funktion**

> LINEFM Radio spielt Live-Radio-Streams ab. Der Vordergrunddienst hält die Wiedergabe am Laufen, wenn der Nutzer die App verlässt oder den Bildschirm sperrt. Er zeigt eine laufende Benachrichtigung mit Sendername, aktuellem Titel und Medientasten. Der Dienst startet nur, wenn der Nutzer in der App auf Wiedergabe tippt oder ein vom Nutzer gestellter Radiowecker auslöst. Er endet, wenn der Nutzer stoppt, der Sleeptimer abläuft oder die Benachrichtigung beendet wird. Ohne Nutzeraktion läuft keine Wiedergabe, die App spielt keine Hintergrundmusik von sich aus.

**Auswirkung, wenn das System die Aufgabe verzögert oder unterbricht**

> Bei einer Verzögerung startet die Wiedergabe später oder gar nicht, der Nutzer hört kein Radio, obwohl er Wiedergabe gewählt hat. Bei einer Unterbrechung bricht der Ton ab, sobald die App im Hintergrund ist oder der Bildschirm sperrt. Beim Wecker heißt das: Der Nutzer wird nicht geweckt. Er muss die App dann von Hand öffnen und die Wiedergabe neu starten.

#### English

**Description of the functionality**

> LINEFM Radio plays live radio streams. The foreground service keeps playback running when the user leaves the app or locks the screen. It shows an ongoing notification with the station name, current track and media controls. The service only starts when the user taps play in the app or when a radio alarm set by the user fires. It ends when the user stops playback, the sleep timer expires or the notification is dismissed. Nothing plays without a user action, and the app does not play background music on its own.

**Impact if the system defers or interrupts the task**

> If the service is deferred, playback starts late or not at all, and the user hears no radio although they chose to play. If it is interrupted, the audio stops as soon as the app is in the background or the screen locks. For the alarm this means the user is not woken. The user then has to reopen the app and restart playback by hand.

### 3. Video-Skript (höchstens 30 Sekunden)

Ein Video für beide Erklärungen. Hochformat, 1080 x 1920. Kurze Texteinblendung je Szene, am besten Englisch für die Prüfer von Google.

| Szene | Sekunden | Zu sehen | Einblendung |
|---|---|---|---|
| 1 | 0 bis 3 | App startet, Senderliste | "Open LINEFM Radio" |
| 2 | 3 bis 7 | Nutzer tippt auf einen Sender, Wiedergabe beginnt, Player zeigt den Titel | "User taps play" |
| 3 | 7 bis 11 | Nutzer wechselt zum Startbildschirm, App im Hintergrund, Ton läuft weiter | "Playback continues in background" |
| 4 | 11 bis 15 | Benachrichtigung aufziehen: Sendername, Titel, Medientasten. Nutzer stoppt, die Benachrichtigung verschwindet | "Ongoing notification with media controls, ends on stop" |
| 5 | 15 bis 19 | App öffnen, Wecker-Seite, Wecker auf die nächste Minute stellen, Sender wählen | "User sets a radio alarm" |
| 6 | 19 bis 22 | Gerät sperren (Seitentaste), Bildschirm dunkel | "Screen locked" |
| 7 | 22 bis 27 | Wecker klingelt: Vollbild auf dem Sperrbildschirm mit "Schlummern" und "Ausschalten", Ton läuft | "Alarm shows full screen on lock screen" |
| 8 | 27 bis 30 | Nutzer tippt auf "Ausschalten", Ton endet | "User turns alarm off" |

Aufnahmehinweise:

- Bildschirmaufnahme am echten Android-Gerät mit Android 14 oder neuer: Schnelleinstellung "Bildschirmaufnahme" oder `adb shell screenrecord`. Wartezeiten (zum Beispiel bis der Wecker auslöst) schneidest du heraus, etwa mit DaVinci Resolve oder ffmpeg.
- Keine privaten Daten im Bild: Nicht stören einschalten, damit keine Benachrichtigungen anderer Apps erscheinen, keine Namen, keine Kontakte, kein echter Kalender.
- Nur Sender mit freigegebenem Logo zeigen, keine fremden Cover in Großansicht.
- Hochladen als **nicht gelisteter** YouTube-Link (ohne Anmeldung abspielbar, aber nicht öffentlich gelistet). Alternativ ein Link, der ohne Anmeldung öffnet. Welche Linkart die Console annimmt, vor dem Eintragen prüfen.
- Den Link in beide Deklarationen eintragen (Vollbild und Vordergrunddienst). Das Video nicht ins Repository legen.

---

## Einladung zum geschlossenen Test (Google Play)

Ein privates Entwicklerkonto braucht für die Erstveröffentlichung mindestens 12 Tester, die den Test 14 Tage lang mitmachen. Die Einladung geht per E-Mail oder Messenger. Der Link zum Test kommt aus der Play Console (Test und Veröffentlichung > Geschlossener Test > Tester > Link kopieren).

### Deutsch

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

Die Platzhalter in geschweiften Klammern setzt du selbst ein. Es sind keine echten Namen oder Adressen hinterlegt.

---

## Testerliste (Vorlage)

Die Liste mit den Google-Konten der Tester wird in der Play Console als E-Mail-Liste angelegt (Test und Veröffentlichung > Geschlossener Test > Tester > E-Mail-Liste erstellen). Google akzeptiert die Konten einzeln oder als CSV-Datei mit einer Adresse pro Zeile. Zusätzlich lohnt sich eine eigene Tabelle, die nur du hast, um die 14 Tage im Blick zu behalten.

| Nr. | Name | Google-Konto (E-Mail) | Eingeladen am | Zugesagt | Installiert am | Noch dabei am Tag 14 | Anmerkung |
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
| 13 (Reserve) | | | | | | | |
| 14 (Reserve) | | | | | | | |

Hinweise:

- Mehr als 12 einladen. Wer vor Tag 14 aussteigt, zählt nicht mehr, und Google rechnet mit den Testern, die durchgehend dabei sind.
- Die Tester brauchen ein Google-Konto und ein Android-Gerät. Tester dürfen die Liste nicht untereinander weitergeben, der Link gilt nur für die eingetragenen Konten.
- E-Mail-Adressen von Testern sind personenbezogene Daten. Nur speichern, solange der Test läuft, und die Tabelle nicht ins Repository legen.
- Stand der Google-Regel: November 2026. Die Vorgabe (12 Tester, 14 Tage) ändert Google gelegentlich. Vor dem Start in der Play Console nachsehen.
