# Datenschutzangaben für die Stores

Ausfüllhilfe für zwei Formulare: **Datensicherheit** (Data safety) in der Google Play Console und **App-Datenschutz** (App Privacy) in App Store Connect. Jede Zeile nennt die Frage, die Antwort und den Grund. LineFM Studios kann die Antworten übernehmen. Die Antworten gelten für den Stand des Quellcodes vom 21.11.2026 und müssen bei jeder Änderung an Telemetrie, Fremddiensten oder Berechtigungen nachgezogen werden (Gegenstücke: [telemetry.md](telemetry.md), `ios/Runner/PrivacyInfo.xcprivacy`, `android/app/src/main/AndroidManifest.xml`).

**Vor Abgabe anwaltlich prüfen.** Die Einordnung, was als "Erfassung", "Weitergabe" und "verknüpft" gilt, ist eine Rechtsfrage. Dieses Dokument ist eine technische Vorprüfung und kein Rechtsrat. Stellen, an denen eine Entscheidung offen ist, tragen die Marke **[Anwalt]**. Was wir nicht belegen konnten, steht als **[nicht belegt]**.

Quellen (abgerufen am 21.11.2026):

- Google Play, Data safety: <https://support.google.com/googleplay/android-developer/answer/10787469>
- Apple, App Privacy Details: <https://developer.apple.com/app-store/app-privacy-details/>

## 1. Datenflüsse der App

| Fluss | Was geht raus | Wann | Verantwortlich |
|---|---|---|---|
| Stream | Abruf der Audio-Adresse, damit technisch IP-Adresse und Geräteangaben (User-Agent) | bei jeder Wiedergabe | laut.fm (`stream.laut.fm`) |
| Titel- und Sendedaten | Anfrage nach Sender, aktuellem Titel, Verlauf, Hörerzahl, Sendeplan | im Hintergrund, solange ein Sender angezeigt wird | laut.fm (`api.laut.fm`) |
| Cover-Suche | Künstler und Titel als Suchbegriff, dazu IP-Adresse | je neuem Titel, abschaltbar ("Cover laden") | Apple (`itunes.apple.com`) |
| Senderlogos | Abruf einer Bilddatei | Web-Version | Betreiber (`cdn.linefm.de`) |
| Statistik | Bildschirmaufrufe, Ereignisse (Sender gestartet, gestoppt, Favorit), Sprache, Bildschirmgröße, Betriebssystem, App-Version | nur mit Einwilligung und nur, wenn der Build Umami konfiguriert hat | Umami-Instanz des Betreibers |
| Absturzberichte | Fehler, Stack, App-Version, Systemversion. Ohne Gerätename, Nutzer und IP im Bericht (`sendDefaultPii: false`, kein Tracing, keine Screenshots) | nur mit Einwilligung und nur, wenn der Build einen DSN konfiguriert hat | GlitchTip oder Sentry |
| Firebase (optional) | Analytics und Crashlytics | nur, wenn der Build mit `tool/enable_firebase.dart` umgestellt wurde. Der Standard-Build enthält Firebase nicht. | Google |
| Google Analytics 4 | Seitenaufrufe, Browser- und Gerätedaten | **nur Web-Version**, nur mit eigener Einwilligung. Kommt in den Store-Apps nicht vor. | Google |
| Cast | Stream-Adresse, Sender- und Titelname an das gewählte Gerät. Das Google-Cast-SDK sendet laut Google eigene Nutzungsdaten. | erst nach Tipp auf den Cast-Knopf. Auf Android kann das SDK schon beim Beenden der App starten. | Google |
| Links zu Spotify, YouTube Music, Apple Music | Künstler und Titel als Suchbegriff | erst nach Tipp, im Browser oder der Fremd-App | jeweiliger Anbieter |
| Lokaler Speicher | Favoriten, Verlauf, Einstellungen, Cover-Cache, Entscheidung zur Einwilligung | bleibt auf dem Gerät | niemand außerhalb |

Es gibt kein Konto, keine Werbung, keine Werbe-ID (`AD_ID` ist im Android-Manifest entfernt), keine Standortabfrage, keinen Zugriff auf Kontakte, Fotos oder Mikrofon.

## 2. Zwei Fälle

Ob die Store-Version Daten sendet, entscheidet die Build-Konfiguration (`config/app.json`, siehe [telemetry.md](telemetry.md)). Das ist eine Entscheidung des Betreibers, die noch nicht gefallen ist.

| Fall | Build-Konfiguration | Google Play | App Store |
|---|---|---|---|
| A | keine Telemetrie-Werte | Android: nur die Cast-Angabe aus 3.5 (Pflicht, nicht abschaltbar). Ohne das Cast-SDK: "Keine Daten erhoben oder weitergegeben" (siehe 3.1) | "Data Not Collected" (siehe 4.1), sofern das Cast-SDK auf iOS nichts erhebt (siehe 4.4) |
| B | Umami und/oder GlitchTip/Sentry konfiguriert | Tabellen 3.2 bis 3.4 | Tabellen 4.2 bis 4.3 |

Die Fälle unterscheiden sich nur bei Statistik und Absturzberichten. Die Fremddienste aus der Tabelle oben (laut.fm, Apple-Suche, Cast) gelten in beiden Fällen und sind in 3.5 und 4.4 eingeordnet.

## 3. Google Play: Datensicherheit

Pfad: Play Console > App-Inhalte > Datensicherheit.

### 3.1 Einstiegsfragen

| Frage | Antwort | Grund |
|---|---|---|
| Erhebt oder teilt die App Nutzerdaten der vorgegebenen Typen? | Fall A und B: **Ja** (wegen des Cast-SDK, siehe 3.5). | Das Cast-SDK von Google Play Services erhebt App-Aktivität, ohne dass Nutzer oder Entwickler das abschalten können. Statistik und Absturzberichte kommen in Fall B dazu. |
| Sind alle erhobenen Daten bei der Übertragung verschlüsselt? | **Ja** | Alle Verbindungen laufen über HTTPS (laut.fm, Apple, Telemetrie). Die Telemetrie-Adressen müssen `https://` verwenden, sonst wäre die Antwort falsch. Zum Cast-Gerät im lokalen Netz überträgt die App keine Nutzerdaten an einen Server. |
| Können Nutzer die Löschung ihrer Daten beantragen? | **Nein** vorgeschlagen **[Anwalt]** | Es gibt kein Konto. Statistik und Berichte enthalten keinen Namen und keine Kennung, die einen Nutzer auffindbar machen würde. Der Nutzer kann die Einwilligung jederzeit widerrufen, ab dann sendet die App nichts mehr. Ob ein Antrag per E-Mail an den Betreiber als Verfahren genügt, ist eine Rechtsfrage (Art. 17 DSGVO, steht in der Datenschutzerklärung). |

### 3.2 Datentypen (nur Fall B)

| Datentyp (Google) | Erhoben | Weitergegeben | Optional | Zweck | Grund |
|---|---|---|---|---|---|
| App-Aktivität > App-Interaktionen | Ja | Nein | **Optional** (Nutzer kann ablehnen) | Analyse | Umami-Ereignisse: Bildschirmaufrufe, Sender gestartet oder gestoppt, Favorit, Teilen, Export |
| App-Informationen und Leistung > Absturzprotokolle | Ja | Nein | **Optional** | Analyse (alternativ App-Funktionalität) | GlitchTip oder Sentry. Die iOS-Datei `PrivacyInfo.xcprivacy` nennt "App-Funktionalität". Beide Formulare sollten denselben Zweck tragen, deshalb für beide Stores gemeinsam entscheiden. |
| App-Informationen und Leistung > Diagnose | Nein | | | | Das Sentry-SDK sendet kein Tracing und keine Leistungsdaten (`tracesSampleRate = 0`). |
| Geräte- oder andere IDs | **Nein** im Standard-Build | | | | Umami bildet die Besucher-Kennung serverseitig aus IP und Browserkennung, die App selbst legt keine ID an und liest keine Werbe-ID. **Bei aktivem Firebase: Ja** (Firebase-Installations-ID), Zweck Analyse, optional. |

### 3.3 Weitergabe (Sharing)

Antwort: **Nein** für beide Dienste. Begründung: Die Telemetrie-Dienste verarbeiten im Auftrag des Betreibers (Auftragsverarbeitung, Umami und GlitchTip selbst gehostet oder mit Vertrag). Google nimmt solche Dienstleister von der Weitergabe aus. **[Anwalt]** Das gilt nur mit Auftragsverarbeitungsvertrag. Bei Sentry Cloud oder Firebase muss er abgeschlossen sein.

### 3.4 Einwilligung als "optional"

Der Einwilligungsdialog erscheint beim ersten Start, wenn Telemetrie konfiguriert ist. Die App funktioniert bei Ablehnung unverändert. Deshalb "Optional: Nutzer können wählen, ob diese Daten erhoben werden".

### 3.5 Flüsse, die wir nicht als Erhebung angeben, und warum

| Fluss | Vorschlag | Grund und Risiko |
|---|---|---|
| Stream und Titeldaten von laut.fm | nicht angeben | Der Nutzer fordert den Stream selbst an. IP-Adresse ist kein eigener Datentyp in der Liste (Google: nach tatsächlicher Verwendung angeben, hier keine Standortbestimmung). **[Anwalt]** Ob laut.fm als Dritter gilt, an den "geteilt" wird. Wir geben keine Nutzerdaten an laut.fm, die App ruft nur öffentliche Daten ab. |
| Cover-Suche bei Apple | nicht angeben | Es geht nur Künstler und Titel (kein Nutzerinhalt) und die IP-Adresse an Apple. **[Anwalt]** Der Schalter "Cover laden" lässt sich abschalten. |
| Google Cast (Android) | **angeben**: App-Aktivität > App-Interaktionen, erhoben, **nicht optional**, nicht weitergegeben, Zweck Analyse (Google nennt: SDK-Nutzung messen, SDK verbessern, Softwarefehler erkennen). Verschlüsselt bei der Übertragung. Löschung: nicht möglich. | Beleg: Google, "Cast SDK Google Play Data Safety Section" (<https://developers.google.com/cast/docs/android_sender/data_disclosure>, abgerufen am 02.12.2026). Für `play-services-cast` und `play-services-cast-framework`: Interaktionen mit Cast-Geräten, Geräteangaben des Handys und Angaben zur Cast-App gehen an einen Google-Logserver, anonymisiert, kurz gespeichert, dann aggregiert. Nutzer und Entwickler können nicht abwählen und nicht löschen. Die Seite gilt nur für die neueste SDK-Version, ohne Versions- oder Datumsangabe. **[Anwalt]** Ob zusätzlich "Geräte- oder andere IDs" anzugeben ist (Google nennt "Geräteangaben", keine Kennung), vor Abgabe klären. Die Cast-Angabe gilt in Fall A und B, weil das SDK mit der App ausgeliefert wird. Datenschutzerklärung, Abschnitt Cast, nennt dieselbe Datennutzung. |
| Lokaler Speicher | nicht angeben | Verlässt das Gerät nicht (Google: Verarbeitung auf dem Gerät ist keine Erhebung). |
| Google Analytics 4 | nicht angeben | Gibt es nur in der Web-Version, nicht in den Store-Apps. |

### 3.6 Weitere Angaben in der Play Console, die dazu gehören

| Frage | Antwort | Grund |
|---|---|---|
| Werbe-ID verwendet? | **Nein** | Berechtigung `AD_ID` ist im Manifest entfernt. |
| Enthält die App Werbung? | **Nein** | |
| Datenschutzerklärung (URL) | `https://app.linefm.de/privacy/` | Die Seite muss erreichbar sein, bevor die App eingereicht wird. Sie ist noch ein Entwurf mit offenen Platzhaltern (siehe [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md)). |
| Zielgruppe | Kein Angebot für Kinder, Altersgruppe 18+ oder 13+ nach Wahl des Betreibers **[Anwalt]** | Lieder können Kraftausdrücke enthalten (Hinweis in den Store-Texten). Die Zielgruppen-Angabe löst bei unter 13 Jahren zusätzliche Pflichten (Families Policy) aus. |

## 4. App Store: App-Datenschutz

Pfad: App Store Connect > App > App-Datenschutz. Die Angaben müssen zu `ios/Runner/PrivacyInfo.xcprivacy` und zu den Manifesten der Fremd-SDKs passen. Xcode fasst sie beim Archivieren zusammen (Bericht: Product > Archive > Generate Privacy Report). Der Bericht ist die Prüfvorlage für die Formularantworten.

### 4.1 Einstiegsfrage

| Frage | Antwort | Grund |
|---|---|---|
| Erfassen Sie oder Ihre Drittanbieter-Partner Daten aus dieser App? | Fall A: **Nein** ("Data Not Collected"). Fall B: **Ja**. | Apple zählt Daten nur als erfasst, wenn sie das Gerät verlassen **und** länger als zur Bearbeitung der Anfrage nötig zugänglich bleiben. |
| Datenschutzerklärung (URL) | `https://app.linefm.de/privacy/` | Pflicht. |
| Datenschutzoptionen (URL) | leer lassen | Optional. Es gibt keine Konto-Seite. Der Widerruf steht in der App unter Einstellungen. |

### 4.2 Datentypen (nur Fall B)

| Datentyp (Apple) | Mit dem Nutzer verknüpft | Für Tracking | Zweck | Grund |
|---|---|---|---|---|
| Nutzungsdaten > Product Interaction | siehe 4.3 | **Nein** | Analytics | Umami-Ereignisse. Entspricht `NSPrivacyCollectedDataTypeProductInteraction` in der Datei. |
| Diagnose > Crash Data | siehe 4.3 | **Nein** | App Functionality (so in der Datei) | GlitchTip oder Sentry. Entspricht `NSPrivacyCollectedDataTypeCrashData`. |
| Diagnose > Performance Data | nicht angeben | | | Kein Tracing, keine Leistungsmessung. |
| Kennungen > Device ID | nicht angeben im Standard-Build | | | **Bei aktivem Firebase: angeben** (Installations-ID, Zweck Analytics). |

Tracking: **Nein**. Die App verknüpft keine Daten mit Fremddaten für Werbung, gibt nichts an Datenhändler und fragt keine App-Tracking-Berechtigung ab (`NSPrivacyTracking = false`, keine Tracking-Domains).

### 4.3 Offene Frage "Mit dem Nutzer verknüpft" **[Anwalt]**

`PrivacyInfo.xcprivacy` führt beide Datentypen mit `NSPrivacyCollectedDataTypeLinked = false`. Apple schreibt aber, dass Daten, die nach Datenschutzrecht personenbezogen sind, **immer als verknüpft gelten**. Die Datenschutzerklärung und [telemetry.md](telemetry.md) stufen Statistik und Absturzberichte als **pseudonym und damit personenbezogen** ein, weil die IP-Adresse technisch beim Server ankommt. Das passt nicht zusammen.

Vorschlag: Im Formular **"Verknüpft: Ja"** angeben und `NSPrivacyCollectedDataTypeLinked` in beiden Einträgen der Datei auf `true` setzen, sofern der Anwalt die Einordnung als personenbezogen bestätigt. Die Datei ist in diesem Schritt nicht geändert worden, weil iOS-Änderungen erst nach einem Xcode-Lauf in der CI als belegt gelten. Entscheidung und Änderung stehen aus.

### 4.4 Flüsse, die wir nicht als Erfassung angeben

| Fluss | Vorschlag | Grund und Risiko |
|---|---|---|
| Stream und Titeldaten von laut.fm | nicht angeben | laut.fm ist die Quelle des Inhalts, kein in die App eingebundenes SDK. **[Anwalt]** Wie lange laut.fm Anfragen speichert, wissen wir nicht. |
| Cover-Suche bei Apple | nicht angeben | Apple ist selbst der Empfänger. Es geht kein Nutzerinhalt, nur Künstler und Titel. |
| AirPlay, CarPlay | nicht angeben | Systemfunktionen von Apple, die App sendet nichts an eigene oder fremde Server. |
| Lokaler Speicher | nicht angeben | Bleibt auf dem Gerät. In `PrivacyInfo.xcprivacy` stehen dafür die Pflichtbegründungen für UserDefaults (`CA92.1`, `1C8F.1`) und Dateizeitstempel (`C617.1`). |
| Google Cast auf iOS | **[nicht belegt]** | Das Cast-SDK für iOS (Plugin `flutter_chrome_cast`) wird mitgeliefert. Google legt die Angaben je SDK-Version in der Datei `NutritionLabel/NutritionLabel.txt` im Framework ab (ab SDK 4.6.0, <https://developers.google.com/cast/docs/ios_sender/app_privacy>, abgerufen am 02.12.2026). Den Inhalt konnten wir ohne iOS-Build nicht lesen. Nach dem ersten Xcode-Lauf in der CI die Datei und den Xcode-Datenschutzbericht lesen und die Zeile ergänzen. Bis dahin Fall A auf iOS nicht als "Data Not Collected" einreichen. |

## 4a. Was Firebase und Sentry wirklich senden

Stand 02.12.2026, **aus der Herstellerdokumentation abgeleitet, nicht aus einem Laufzeitmitschnitt**. Der Mitschnitt (Emulator mit Proxy, Einwilligung erteilt) braucht ein Gerät und steht als Aufgabe beim Inhaber.

| Dienst | Was ausgeht | Beleg |
|---|---|---|
| Sentry (`sendDefaultPii = false`, kein Tracing, keine Screenshots, siehe `lib/services/telemetry/sentry_sink.dart`) | Fehler und Stack, Laufzeitangaben (Dart-Version, Plattform), App-Version. Nicht gesendet: IP-Adresse, Nutzerangaben, Gerätename, HTTP-Header, Dateipfade, Text aus Bedienelementen. Der Server sieht die IP-Adresse der Verbindung technisch trotzdem, nur der Bericht enthält sie nicht. | Sentry, Datenerhebung Flutter-SDK: <https://docs.sentry.io/platforms/dart/guides/flutter/data-management/data-collected/> |
| Firebase Crashlytics | Stack bei Absturz, Anwendungszustand und Geräteangaben zum Absturz, **Crashlytics-Installations-UUID** (Gerätekennung auf App-Ebene). Mit Analytics zusätzlich Breadcrumbs (Nutzeraktionen vor dem Absturz). | Firebase, Play-Datenangaben: <https://firebase.google.com/docs/android/play-data-disclosure> |
| Firebase Analytics (GA4) | Ereignisse, App-Instanz-ID (Firebase-Installations-ID), Geräte- und Systemangaben. Laut Google werden IP-Adressen in GA4 nicht protokolliert oder gespeichert. Wie der ungefähre Standort entsteht, nennt die gelesene Seite nicht. | Google Analytics Hilfe: <https://support.google.com/analytics/answer/2763052>. Die Aufstellung der Datentypen für Analytics steht auf der Firebase-Seite nicht und ist **[nicht belegt]**. |

Folge für die Formulare: Bei aktivem Firebase sind "Geräte- oder andere IDs" (Play) und "Device ID" (Apple) anzugeben, wie in 3.2 und 4.2 vorgesehen. Der Einwilligungstext sagt "ohne Namen und ohne Konto" und nennt die IP-Adresse. Das stimmt mit der Aufstellung überein.

## 4b. Einwilligungstext gegen die Store-Angaben

Geprüft: `consentIntro`, `consentRecipients`, `consentFirebaseTransfer`, `consentOutro` in `lib/l10n/app_de.arb` und `app_en.arb`, zusammengesetzt in `telemetryConsentText`.

| Aussage im Dialog | Store-Angabe | Ergebnis |
|---|---|---|
| Nutzungs- und Fehlerdaten, ohne Namen und Konto | Play: App-Interaktionen und Absturzprotokolle. Apple: Product Interaction und Crash Data, nicht für Tracking. | passt |
| Empfänger werden namentlich genannt, nur die tatsächlich konfigurierten | Play und Apple: dieselben drei Dienste, optional | passt |
| "Deine IP-Adresse wird dabei übertragen" | Weitergabe "Nein" nur mit Auftragsverarbeitung (3.3) | passt, Vertrag vor Abgabe nötig |
| Google darf Daten in die USA übertragen (nur bei Firebase) | Datenschutzerklärung, Drittlandübertragung | passt |
| "Freiwillig, ohne Zustimmung wird nichts gesendet" | Play und Apple: optional | passt für die drei Dienste. **Nicht** für das Cast-SDK auf Android: es sendet ohne Einwilligung und ist nicht abschaltbar (3.5). Der Dialog betrifft Cast nicht und darf es auch nicht versprechen. Der Hinweis steht in der Datenschutzerklärung, Abschnitt Cast. |

Google führt die Angaben als "optional". Apple zählt auch optionale Erfassung (Angabe bleibt Pflicht). Beides deckt sich mit dem Dialog. Offen bleibt allein die anwaltliche Prüfung **[Anwalt]**.

## 5. Wenn sich etwas ändert

| Änderung | Anpassen |
|---|---|
| neuer Telemetrie-Anbieter oder neues Ereignis | Abschnitt 1 bis 4, [telemetry.md](telemetry.md), Datenschutzerklärung, `PrivacyInfo.xcprivacy` |
| Firebase aktiviert | Google: Geräte-IDs. Apple: Device ID. Beide: Einwilligungstext und Datenschutzerklärung prüfen. |
| neue Android-Berechtigung | `AndroidManifest.xml` und diese Datei |
| Konto oder Cloud-Funktion | alle Antworten neu ableiten, insbesondere Löschanfrage und "verknüpft" |
