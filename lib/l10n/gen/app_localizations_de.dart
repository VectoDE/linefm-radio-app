// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'LINEFM | Radio';

  @override
  String get brandName => 'LINEFM';

  @override
  String get navStations => 'Sender';

  @override
  String get navPlayer => 'Player';

  @override
  String get navHistory => 'Verlauf';

  @override
  String get navFavorites => 'Favoriten';

  @override
  String get navSettings => 'Einstellungen';

  @override
  String get navMain => 'Hauptnavigation';

  @override
  String get regionHeader => 'Kopfbereich';

  @override
  String get regionNotices => 'Hinweise';

  @override
  String get loaderSemantics => 'LINEFM wird geladen';

  @override
  String get creditsMadeBy => 'Made by Tim Hauke with ♥';

  @override
  String get creditsMadeByLead => 'Made by ';

  @override
  String get creditsMadeByAuthor => 'Tim Hauke';

  @override
  String get creditsMadeByTail => ' with ♥';

  @override
  String get creditsOfferedBy => 'Ein Angebot von';

  @override
  String get creditsDevelopedBy =>
      'Entwickelt von Tim Hauke für LineFM Studios';

  @override
  String get creditsOwnership => 'LINEFM und die App gehören LineFM Studios.';

  @override
  String get creditsDeveloperOpen => 'Tim Hauke auf GitHub öffnen';

  @override
  String get radioGruppeName => 'RadioGruppe Deutschland';

  @override
  String get radioGruppeOpen => 'RadioGruppe Deutschland öffnen';

  @override
  String get storageNoticeBodyWeb =>
      'LINEFM Radio speichert Einstellungen, Favoriten, den zuletzt gehörten Sender sowie zuletzt gespielte Titel in diesem Browser, damit die App sie beim nächsten Start kennt. Eine selbst gewählte Sprache bleibt immer gespeichert.';

  @override
  String get storageNoticeBodyDevice =>
      'LINEFM Radio speichert Einstellungen, Favoriten, den zuletzt gehörten Sender sowie zuletzt gespielte Titel auf diesem Gerät, damit die App sie beim nächsten Start kennt. Eine selbst gewählte Sprache bleibt immer gespeichert.';

  @override
  String get storageNoticePrivacy => 'Datenschutz';

  @override
  String get storageNoticeDismiss => 'Verstanden';

  @override
  String get storageNoticeTitle => 'Speicher auf diesem Gerät';

  @override
  String get favoritesButton => 'Favoriten';

  @override
  String favoritesButtonCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Songs',
      one: '1 Song',
    );
    return 'Favoriten, $_temp0';
  }

  @override
  String get settingsButton => 'Einstellungen';

  @override
  String get stationsTitle => 'Alle Sender';

  @override
  String get stationsListLabel => 'Alle Sender';

  @override
  String stationCardLabel(String station, String track) {
    return '$station, läuft: $track';
  }

  @override
  String stationCardLabelIdle(String station) {
    return '$station';
  }

  @override
  String get stationLongPressShare => 'Sender teilen';

  @override
  String stationShareText(String station, String url) {
    return 'Hör mal rein: $station bei LINEFM. $url';
  }

  @override
  String stationFavoriteAdd(String station) {
    return '$station als Favoriten-Sender merken';
  }

  @override
  String stationFavoriteRemove(String station) {
    return '$station aus den Favoriten-Sendern entfernen';
  }

  @override
  String get stationFavoriteBadge => 'Favoriten-Sender';

  @override
  String get playerCoverAlt => 'Albumcover';

  @override
  String get playerShuffle => 'Zufälligen Sender abspielen';

  @override
  String get playerStart => 'Stream starten';

  @override
  String get playerConnecting => 'Stream wird verbunden';

  @override
  String get playerStop => 'Stream stoppen';

  @override
  String get playerFavoriteAdd => 'Song merken';

  @override
  String get playerFavoriteRemove => 'Aus Favoriten entfernen';

  @override
  String get playerNext => 'Nächster Sender';

  @override
  String get playerPrevious => 'Vorheriger Sender';

  @override
  String get playerClose => 'Player schließen';

  @override
  String playerListeners(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hören gerade zu',
      one: '1 Person hört gerade zu',
      zero: 'Gerade hört niemand zu',
    );
    return '$_temp0';
  }

  @override
  String get playerReconnecting => 'Verbindung wird wiederhergestellt …';

  @override
  String get playerStreamError => 'Stream konnte nicht gestartet werden.';

  @override
  String get playerRetry => 'Erneut versuchen';

  @override
  String get playerLive => 'LIVE';

  @override
  String get trackUnknownTitle => 'Unbekannter Titel';

  @override
  String get trackLoading => 'Titel wird geladen …';

  @override
  String get playerOpenSongIn => 'Song öffnen';

  @override
  String get playerShareSong => 'Song teilen';

  @override
  String get musicAppleMusic => 'Apple Music';

  @override
  String get musicSpotify => 'Spotify';

  @override
  String get musicYouTubeMusic => 'YouTube Music';

  @override
  String shareSongText(
    String artist,
    String station,
    String title,
    String url,
  ) {
    return 'Ich höre gerade „$title“ von $artist auf $station. $url';
  }

  @override
  String get linkOpenError => 'Der Link konnte nicht geöffnet werden.';

  @override
  String get historyTitle => 'Zuletzt gespielt';

  @override
  String get trackLastSeen => 'Zuletzt gesehen';

  @override
  String get historyEmpty => 'Noch keine Titel im Verlauf.';

  @override
  String get historyLoadFailed => 'Verlauf konnte nicht geladen werden.';

  @override
  String get favoritesTitle => 'Favoriten';

  @override
  String get favoritesEmpty => 'Noch keine Favoriten gespeichert.';

  @override
  String get favoritesDiscover => 'Sender entdecken';

  @override
  String favoritesRemove(String title) {
    return '$title aus Favoriten entfernen';
  }

  @override
  String get favoritesExport => 'Favoriten exportieren';

  @override
  String get favoritesExportCsv => 'Als CSV-Datei';

  @override
  String get favoritesExportText => 'Als Text';

  @override
  String get favoritesExportEmpty => 'Es gibt noch nichts zu exportieren.';

  @override
  String favoritesExportSavedTo(String path) {
    return 'Gespeichert unter $path';
  }

  @override
  String get favoritesExportFailed =>
      'Der Export hat nicht geklappt. Versuche es noch einmal.';

  @override
  String get favoritesImport => 'Favoriten importieren';

  @override
  String favoritesImportDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Favoriten importiert.',
      one: '1 Favorit importiert.',
      zero: 'Keine neuen Favoriten in der Datei.',
    );
    return '$_temp0';
  }

  @override
  String favoritesImportSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Einträge übersprungen (unbekannter Sender oder unlesbar).',
      one: '1 Eintrag übersprungen (unbekannter Sender oder unlesbar).',
    );
    return '$_temp0';
  }

  @override
  String get favoritesImportFailed =>
      'Die Datei ließ sich nicht lesen. Wähle einen Export aus LINEFM Radio (CSV oder Text).';

  @override
  String get autoplayBlockedStart => 'Radio starten';

  @override
  String autoplayBlockedHint(String station) {
    return 'Dein Browser erlaubt Ton erst nach einem Klick. Klicke, um $station zu starten.';
  }

  @override
  String get shareCopied => 'In die Zwischenablage kopiert.';

  @override
  String get shareFailed => 'Teilen hat nicht geklappt.';

  @override
  String get miniOpenPlayer => 'Player öffnen';

  @override
  String get volumeOpen => 'Lautstärke öffnen';

  @override
  String get volumeClose => 'Lautstärke schließen';

  @override
  String get volumeLabel => 'Lautstärke';

  @override
  String volumePercent(int percent) {
    return 'Lautstärke $percent Prozent';
  }

  @override
  String sleepRemainingShort(int minutes) {
    return 'Noch $minutes Min.';
  }

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get settingMarqueeTitle => 'Lauftext für lange Titel';

  @override
  String get settingMarqueeBody => 'Lange Songtitel als Band anzeigen.';

  @override
  String get settingVolumeTitle => 'Lautstärke merken';

  @override
  String get settingVolumeBodyWeb =>
      'Die gewählte Lautstärke in diesem Browser behalten.';

  @override
  String get settingVolumeBodyDevice =>
      'Die gewählte Lautstärke auf diesem Gerät behalten.';

  @override
  String get settingThemeTitle => 'Darstellung';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get settingLanguageTitle => 'Sprache';

  @override
  String get settingLanguageBody =>
      'Systemsprache oder fest Deutsch bzw. Englisch. Die Änderung gilt sofort.';

  @override
  String get languageSystem => 'Systemsprache';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageEnglish => 'English';

  @override
  String get exportColumnTitle => 'Titel';

  @override
  String get exportColumnArtist => 'Künstler';

  @override
  String get exportColumnStation => 'Sender';

  @override
  String get exportColumnSavedAt => 'Gemerkt am';

  @override
  String get settingAutoplayTitle => 'Beim Start abspielen';

  @override
  String get settingAutoplayBody =>
      'Der zuletzt gehörte Sender startet automatisch.';

  @override
  String get settingAutoplayBodyWeb =>
      'Der zuletzt gehörte Sender startet nach deinem ersten Tippen oder Klick.';

  @override
  String get settingTrayTitle => 'Beim Schließen im Tray weiterlaufen';

  @override
  String get settingTrayBody =>
      'Das Fenster verschwindet, die Wiedergabe läuft weiter.';

  @override
  String get settingAlarmTitle => 'Wecker';

  @override
  String get settingAlarmBodyOff => 'Kein Wecker gestellt.';

  @override
  String get settingAboutTitle => 'Über LINEFM Radio';

  @override
  String get sleepTimerTitle => 'Sleeptimer';

  @override
  String get sleepTimerOff => 'Aus';

  @override
  String sleepTimerMinutes(int minutes) {
    return '$minutes Min.';
  }

  @override
  String get sleepTimerEndOfSong => 'Ende des Songs';

  @override
  String get sleepTimerEndOfSongUnavailable =>
      '„Ende des Songs“ ist bei Live-Sendungen nicht möglich.';

  @override
  String get sleepTimerStatusNone => 'Kein Sleeptimer aktiv.';

  @override
  String sleepTimerStatusRunning(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Wiedergabe stoppt in $minutes Minuten.',
      one: 'Wiedergabe stoppt in 1 Minute.',
    );
    return '$_temp0';
  }

  @override
  String get sleepTimerStatusEndOfSong =>
      'Wiedergabe stoppt am Ende des Songs.';

  @override
  String get sleepTimerExpired => 'Sleeptimer abgelaufen.';

  @override
  String get settingCoverCacheTitle => 'Cover-Speicher';

  @override
  String get settingCoverCacheBody =>
      'So viel Platz dürfen zwischengespeicherte Cover auf diesem Gerät belegen. Ein kleinerer Wert räumt sofort auf.';

  @override
  String coverCacheSizeMb(int size) {
    return '$size MB';
  }

  @override
  String get settingStorageTitle => 'Speicher';

  @override
  String get settingStorageBody =>
      'Lokal gespeichert werden: zuletzt gehörter Sender, zuletzt gespielte Titel samt Verlauf, Lautstärke, Favoriten, Favoriten-Sender, Wecker, Einstellungen, zwischengespeicherte Cover und am Computer die Fensterposition.';

  @override
  String get settingStorageClear => 'Speicher löschen';

  @override
  String get clearStorageConfirmTitle => 'Speicher löschen?';

  @override
  String get clearStorageConfirmBody =>
      'Zuletzt gehörter Sender, zuletzt gespielte Titel samt Verlauf, Lautstärke, Favoriten, Favoriten-Sender, Wecker, Einstellungen und zwischengespeicherte Cover werden entfernt. Das lässt sich nicht rückgängig machen. Nur „Cover laden: aus“ bleibt gespeichert, damit danach keine Anfragen an Apple gehen.';

  @override
  String get clearStorageDone => 'Speicher gelöscht.';

  @override
  String get actionCancel => 'Abbrechen';

  @override
  String get actionDelete => 'Löschen';

  @override
  String get footerWebsite => 'Website';

  @override
  String get footerImprint => 'Impressum';

  @override
  String get footerPrivacy => 'Datenschutz';

  @override
  String get footerSupport => 'Hilfe und Support';

  @override
  String get footerAccessibility => 'Barrierefreiheit';

  @override
  String get footerLinksLabel => 'LINEFM Links';

  @override
  String get settingTelemetryTitle => 'Statistik und Fehlerberichte';

  @override
  String get settingTelemetryBodyOn =>
      'Erlaubt. Du kannst das jederzeit widerrufen.';

  @override
  String get settingTelemetryBodyOff =>
      'Nicht erlaubt. Es wird nichts gesendet.';

  @override
  String get consentTitle => 'Statistik und Fehlerberichte';

  @override
  String get consentIntro =>
      'Damit wir sehen, was gut läuft und wo die App hakt, würden wir gern Angaben zur Nutzung und zu Fehlern auswerten, ohne Namen und ohne Konto.';

  @override
  String consentRecipients(String services) {
    return 'Die Daten gehen an: $services. Dabei wird technisch deine IP-Adresse übertragen.';
  }

  @override
  String get consentServiceUmami => 'Umami (Nutzungsstatistik)';

  @override
  String get consentServiceSentry => 'GlitchTip bzw. Sentry (Fehlerberichte)';

  @override
  String get consentServiceFirebase =>
      'Google (Firebase Analytics und Crashlytics)';

  @override
  String get consentFirebaseTransfer =>
      'Google kann die Daten in die USA übermitteln. Grundlage ist das EU-US Data Privacy Framework, für das die EU-Kommission ein angemessenes Datenschutzniveau festgestellt hat.';

  @override
  String get consentOutro =>
      'Das ist freiwillig. Ohne deine Zustimmung wird nichts gesendet. Du kannst die Einwilligung jederzeit in den Einstellungen mit Wirkung für die Zukunft widerrufen.';

  @override
  String get consentAllow => 'Erlauben';

  @override
  String get consentDecline => 'Ablehnen';

  @override
  String get consentPrivacyLink => 'Mehr in der Datenschutzerklärung';

  @override
  String get settingGoogleTitle => 'Reichweitenmessung mit Google';

  @override
  String get settingGoogleBodyOn =>
      'Erlaubt. Google Analytics läuft in der Web-Version. Du kannst das jederzeit widerrufen; die Seite lädt dann einmal neu.';

  @override
  String get settingGoogleBodyOff =>
      'Nicht erlaubt. Die Seite lädt nichts von Google.';

  @override
  String get googleConsentTitle => 'Reichweitenmessung mit Google';

  @override
  String get googleConsentIntro =>
      'Wir würden gern zählen, wie viele Menschen die Web-Version nutzen und welche Bereiche sie aufrufen. Dafür setzen wir Google Analytics ein, eingebunden über das Google-Tag.';

  @override
  String get googleConsentRecipient =>
      'Anbieter ist Google Ireland Limited (Dublin, Irland). Google erhält dabei deine IP-Adresse, Angaben zu Browser und Gerät, die aufgerufenen Bereiche und eine zufällige Kennung, die in Cookies gespeichert wird. Werbefunktionen bleiben ausgeschaltet.';

  @override
  String get googleConsentTransfer =>
      'Google kann die Daten an Google LLC in den USA übermitteln. Grundlage ist das EU-US Data Privacy Framework, für das die EU-Kommission ein angemessenes Datenschutzniveau festgestellt hat.';

  @override
  String get googleConsentOutro =>
      'Diese Frage ist getrennt von Statistik und Fehlerberichten und freiwillig. Ohne deine Zustimmung lädt die Seite nichts von Google. Du kannst die Einwilligung jederzeit in den Einstellungen mit Wirkung für die Zukunft widerrufen.';

  @override
  String get legalImprintTitle => 'Impressum';

  @override
  String get legalPrivacyTitle => 'Datenschutz';

  @override
  String get legalOpenInBrowser => 'Im Browser öffnen';

  @override
  String legalUpdated(String date) {
    return 'Stand: $date';
  }

  @override
  String get legalLoadError => 'Der Text konnte nicht geladen werden.';

  @override
  String aboutVersion(String build, String version) {
    return 'Version $version ($build)';
  }

  @override
  String aboutDevVersion(String commit) {
    return 'Entwicklungsversion ($commit)';
  }

  @override
  String get aboutLicenses => 'Open-Source-Lizenzen';

  @override
  String get settingTrustpilotTitle => 'Bewertungen von Trustpilot anzeigen';

  @override
  String get settingTrustpilotBodyOn =>
      'Erlaubt. Die Web-Version zeigt das Bewertungs-Widget von Trustpilot. Du kannst das jederzeit widerrufen; die Seite lädt dann einmal neu.';

  @override
  String get settingTrustpilotBodyOff =>
      'Nicht erlaubt. Die Seite lädt nichts von Trustpilot. Der Link zum Profil funktioniert trotzdem.';

  @override
  String get trustpilotConsentTitle => 'Bewertungen von Trustpilot';

  @override
  String get trustpilotConsentIntro =>
      'Wir würden dir gern unsere Bewertungen bei Trustpilot direkt in der Web-Version zeigen. Dafür binden wir das Bewertungs-Widget (TrustBox) von Trustpilot ein.';

  @override
  String get trustpilotConsentRecipient =>
      'Anbieter ist Trustpilot A/S (Kopenhagen, Dänemark). Beim Laden des Widgets erhält Trustpilot deine IP-Adresse und Angaben zu Browser und Gerät.';

  @override
  String get trustpilotConsentTransfer =>
      'Trustpilot kann Daten auch in Ländern außerhalb der EU verarbeiten. Einzelheiten stehen in der Datenschutzerklärung von Trustpilot.';

  @override
  String get trustpilotConsentOutro =>
      'Diese Frage ist freiwillig und getrennt von den anderen. Ohne deine Zustimmung lädt die Seite nichts von Trustpilot; ein einfacher Link zum Profil bleibt. Du kannst die Einwilligung jederzeit in den Einstellungen mit Wirkung für die Zukunft widerrufen.';

  @override
  String get trustGridinsoft => 'Website-Prüfung bei Gridinsoft';

  @override
  String get trustTrustpilot => 'LINEFM bei Trustpilot bewerten';

  @override
  String get alarmTitle => 'Wecker';

  @override
  String get alarmTime => 'Uhrzeit';

  @override
  String get alarmDays => 'Wochentage';

  @override
  String get alarmOnce => 'Einmalig';

  @override
  String get alarmEveryDay => 'Jeden Tag';

  @override
  String get alarmStation => 'Sender';

  @override
  String get alarmVolume => 'Lautstärke';

  @override
  String get alarmSnooze => 'Schlummern';

  @override
  String alarmSnoozeMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes Minuten',
      one: '1 Minute',
    );
    return '$_temp0';
  }

  @override
  String alarmNext(String when) {
    return 'Nächster Wecker: $when';
  }

  @override
  String get alarmNone => 'Kein Wecker gestellt.';

  @override
  String get alarmAdd => 'Wecker hinzufügen';

  @override
  String get alarmNoteIos =>
      'Auf dieser iOS-Version weckt dich eine Mitteilung, kein echter Wecker: Sie folgt Stummschaltung und Fokus, der Ton endet nach wenigen Sekunden. Tippe darauf, um das Radio zu starten.';

  @override
  String get alarmNoteIosAlarmKit =>
      'Dein Wecker klingelt wie der Wecker der Uhr-App, auch im Stummmodus. Tippe im Wecker auf Radio, um deinen Sender zu starten.';

  @override
  String get alarmRadioButton => 'Radio';

  @override
  String get alarmNoteDesktop =>
      'Der Wecker klingelt nur, solange LINEFM Radio läuft, auch wenn es im Tray liegt.';

  @override
  String get alarmNoteWeb =>
      'Der Wecker klingelt nur, solange dieser Tab geöffnet ist.';

  @override
  String get alarmNoteAndroid =>
      'Dein Radio startet zur eingestellten Zeit, auch wenn die App geschlossen ist. Klappt der Stream nicht, klingelt ein Weckton.';

  @override
  String get alarmPermissionTitle => 'Wecker braucht eine Freigabe';

  @override
  String get alarmPermissionBody =>
      'Damit der Wecker pünktlich klingelt, muss Android genaue Alarme erlauben. Das stellst du in den Systemeinstellungen ein.';

  @override
  String get alarmOpenSettings => 'Einstellungen öffnen';

  @override
  String alarmRingingBody(String station) {
    return '$station läuft gleich los.';
  }

  @override
  String get alarmExactMissingNote =>
      'Ohne die Freigabe „Alarme und Erinnerungen“ klingelt der Wecker nicht pünktlich. Erlaube sie in den Systemeinstellungen.';

  @override
  String get alarmFullScreenMissingNote =>
      'Ohne die Freigabe „Vollbild-Benachrichtigungen“ erscheint der Wecker nur als Mitteilung, nicht als Vollbild.';

  @override
  String get alarmOpenFullScreenSettings => 'Vollbild erlauben';

  @override
  String get alarmDismiss => 'Ausschalten';

  @override
  String get alarmNotificationTitle => 'LINEFM Wecker';

  @override
  String alarmNotificationBody(String station) {
    return '$station startet jetzt.';
  }

  @override
  String get weekdayShort1 => 'Mo';

  @override
  String get weekdayShort2 => 'Di';

  @override
  String get weekdayShort3 => 'Mi';

  @override
  String get weekdayShort4 => 'Do';

  @override
  String get weekdayShort5 => 'Fr';

  @override
  String get weekdayShort6 => 'Sa';

  @override
  String get weekdayShort7 => 'So';

  @override
  String get offlineBanner => 'Keine Verbindung. LINEFM versucht es weiter.';

  @override
  String get actionRetry => 'Erneut versuchen';

  @override
  String get loading => 'Wird geladen …';

  @override
  String get stationsOffline => 'Die Titelinfos sind gerade nicht erreichbar.';

  @override
  String get castButton => 'Auf Gerät übertragen';

  @override
  String get castSearching => 'Suche nach Geräten …';

  @override
  String get castNoDevices => 'Keine Geräte gefunden.';

  @override
  String castConnectedTo(String device) {
    return 'Verbunden mit $device';
  }

  @override
  String get castDisconnect => 'Übertragung beenden';

  @override
  String get castUnavailable =>
      'Google Cast ist auf diesem Gerät nicht verfügbar. Auf Android braucht es dafür die Google-Play-Dienste.';

  @override
  String get castChooseDevice => 'Gerät auswählen';

  @override
  String get castConsentTitle => 'Übertragen mit Google Cast';

  @override
  String get castConsentIntro =>
      'Damit du das Radio auf einen Chromecast oder einen Lautsprecher mit Google Cast schicken kannst, braucht die Seite ein Skript von Google. Es lädt erst, wenn du hier zustimmst.';

  @override
  String get castConsentRecipient =>
      'Anbieter ist Google Ireland Limited (Dublin, Irland). Beim Laden erhält Google deine IP-Adresse und Angaben zu Browser und Gerät. Beim Übertragen bekommt das Cast-Gerät Stream-Adresse, Titel, Künstler und Cover und spielt den Stream direkt von laut.fm ab.';

  @override
  String get castConsentTransfer =>
      'Google kann die Daten an Google LLC in den USA übermitteln. Grundlage ist das EU-US Data Privacy Framework, für das die EU-Kommission ein angemessenes Datenschutzniveau festgestellt hat.';

  @override
  String get castConsentOutro =>
      'Die Einwilligung ist freiwillig und getrennt von der Reichweitenmessung. Du kannst sie jederzeit in den Einstellungen widerrufen. War Cast schon geladen, lädt die Seite dann einmal neu.';

  @override
  String get settingCastTitle => 'Google Cast (Chromecast)';

  @override
  String get settingCastBodyOn =>
      'Erlaubt. Die Seite darf das Cast-Skript von Google laden. Widerrufen geht jederzeit; die Seite lädt dann einmal neu.';

  @override
  String get settingCastBodyOff =>
      'Nicht erlaubt. Für Cast lädt die Seite nichts von Google.';

  @override
  String get airplayButton => 'AirPlay';

  @override
  String get notificationChannelName => 'Wiedergabe';

  @override
  String get browseFavoriteStations => 'Favoriten-Sender';

  @override
  String get browseStations => 'Sender';

  @override
  String get browseRecent => 'Zuletzt gehört';

  @override
  String get widgetIdle => 'Zum Abspielen tippen';

  @override
  String get trayShowWindow => 'Fenster zeigen';

  @override
  String get trayPlay => 'Abspielen';

  @override
  String get trayStop => 'Stoppen';

  @override
  String get trayStations => 'Sender';

  @override
  String get trayMiniPlayer => 'Mini-Player';

  @override
  String get trayQuit => 'Beenden';

  @override
  String get trayAlwaysOnTop => 'Immer im Vordergrund';

  @override
  String get actionUndo => 'Rückgängig';

  @override
  String favoritesRemoved(String title) {
    return '„$title“ entfernt.';
  }

  @override
  String get stationsYours => 'Deine Sender';

  @override
  String get stationsYoursListLabel => 'Deine Favoriten-Sender';

  @override
  String get settingArtworkTitle => 'Cover laden';

  @override
  String get settingArtworkBody =>
      'Sucht zum laufenden Titel das Albumcover bei Apple. Aus: keine Anfragen an Apple, die App zeigt das Cover von laut.fm oder das Senderlogo. Diese Einstellung bleibt auch ohne bestätigten Speicher-Hinweis und nach „Speicher löschen“ gespeichert.';

  @override
  String get settingShortcutsTitle => 'Tastenkürzel mit einer Taste';

  @override
  String get settingShortcutsBody =>
      'F merkt den Song, S spielt einen zufälligen Sender, 1 bis 6 wählen die ersten sechs Sender der Liste.';

  @override
  String get playerSleepTimer => 'Sleeptimer einstellen';

  @override
  String alarmEnabledAt(String time) {
    return 'Wecker $time aktiv';
  }

  @override
  String alarmDeleteAt(String time) {
    return 'Wecker $time löschen';
  }

  @override
  String get stationUnavailable =>
      'Dieser Sender ist in der App nicht mehr verfügbar.';

  @override
  String alarmStationUnavailable(String station) {
    return 'Der gewählte Sender ist nicht mehr verfügbar. Der Wecker spielt $station.';
  }

  @override
  String get windowTitleProduct => 'Radio';

  @override
  String get windowMinimize => 'Minimieren';

  @override
  String get windowMaximize => 'Maximieren';

  @override
  String get windowRestore => 'Wiederherstellen';

  @override
  String get windowClose => 'Schließen';

  @override
  String get preloadStreamsTitle => 'Streams vorladen';

  @override
  String get preloadStreamsBody =>
      'Die Seite verbindet sich schon vor dem Abspielen mit laut.fm (LAUT AG, stream.laut.fm und linefm.stream.laut.fm), damit der Ton schneller startet. Dabei erhält laut.fm deine IP-Adresse. Jederzeit hier widerrufbar.';

  @override
  String get preloadStreamsLink => 'Streams vorladen…';

  @override
  String get updateTitle => 'Updates';

  @override
  String get updateBody =>
      'Die App fragt bei GitHub nach neuen Versionen. Laden und installieren passiert erst, wenn du zustimmst, und nur mit passender Prüfsumme.';

  @override
  String get updateChannelLabel => 'Kanal';

  @override
  String get updateChannelStable => 'Stabil';

  @override
  String get updateChannelRc => 'Release Candidate';

  @override
  String get updateChannelBeta => 'Beta';

  @override
  String get updateCheckNow => 'Jetzt suchen';

  @override
  String get updateDownload => 'Herunterladen';

  @override
  String get updateSkip => 'Diese Version überspringen';

  @override
  String get updateInstall => 'Installieren';

  @override
  String get updateStatusIdle => 'Noch nicht gesucht.';

  @override
  String get updateStatusChecking => 'Suche nach neuen Versionen …';

  @override
  String get updateStatusUpToDate => 'Du hast die neueste Version.';

  @override
  String updateStatusAvailable(String version) {
    return 'Version $version ist verfügbar.';
  }

  @override
  String updateStatusDownloading(String version, int percent) {
    return 'Version $version wird geladen ($percent %).';
  }

  @override
  String updateStatusReady(String version) {
    return 'Version $version ist geladen und geprüft.';
  }

  @override
  String updateStatusInstalling(String version) {
    return 'Der Installer für Version $version läuft.';
  }

  @override
  String get updateFailedNetwork =>
      'GitHub ist gerade nicht erreichbar. Die App versucht es später noch einmal.';

  @override
  String get updateFailedWrongHost =>
      'Abgebrochen: Der Download kam von einer unerwarteten Adresse.';

  @override
  String get updateFailedTooLarge =>
      'Abgebrochen: Die Datei ist größer als erlaubt.';

  @override
  String get updateFailedBadResponse =>
      'Die Antwort von GitHub war nicht lesbar.';

  @override
  String get updateFailedNoAsset =>
      'Die neue Version hat keinen Installer für dieses System.';

  @override
  String get updateFailedSignature =>
      'Die Signatur der Prüfsummen fehlt oder stimmt nicht. Es wurde nichts installiert.';

  @override
  String get updateFailedChecksumMissing =>
      'Für den Installer fehlt die Prüfsumme. Es wurde nichts installiert.';

  @override
  String get updateFailedChecksumMismatch =>
      'Die Prüfsumme stimmt nicht. Die Datei ist gelöscht, es wurde nichts installiert.';

  @override
  String get updateFailedLaunch => 'Der Installer ließ sich nicht starten.';

  @override
  String updateConfirmTitle(String version) {
    return 'Version $version installieren?';
  }

  @override
  String get updateConfirmBody =>
      'Der Installer startet und schließt dafür LINEFM Radio. Einstellungen und Favoriten bleiben erhalten. Bricht die Installation ab, bleibt die bisherige Version installiert.';

  @override
  String get updateConfirmLater => 'Später';

  @override
  String updateAvailableNotice(String version) {
    return 'LINEFM Radio $version ist verfügbar.';
  }

  @override
  String updateReadyNotice(String version) {
    return 'Version $version ist bereit zur Installation.';
  }

  @override
  String get webUpdateNotice => 'Eine neue Version der App ist da.';

  @override
  String get webUpdateReload => 'Neu laden';

  @override
  String get updateManualBody =>
      'Automatische Updates sind in dieser Version aus. Neue Versionen findest du auf der Release-Seite bei GitHub. Lade dort den Installer für dein System und starte ihn.';

  @override
  String get updateOpenReleases => 'Releases auf GitHub öffnen';

  @override
  String get updateAutoInstallTitle => 'Updates automatisch installieren';

  @override
  String get updateAutoInstallBody =>
      'Neue Versionen werden im Hintergrund geladen und geprüft. Nach einem kurzen Hinweis startet der Installer. Ohne gültige Signatur wird nichts installiert.';

  @override
  String updateAutoInstallNotice(String version) {
    return 'LINEFM Radio $version wird gleich installiert. Die App schließt dafür kurz.';
  }

  @override
  String get updateAutoInstallCancel => 'Nicht jetzt';

  @override
  String get scheduleTitle => 'Sendeplan';

  @override
  String get scheduleHint =>
      'Die Zeiten kommen von laut.fm in der Zeit Europe/Berlin und sind auf deine Ortszeit umgerechnet.';

  @override
  String get scheduleLoading => 'Sendeplan wird geladen';

  @override
  String get scheduleEmpty => 'Für diesen Sender gibt es keinen Sendeplan.';

  @override
  String get scheduleError => 'Der Sendeplan konnte nicht geladen werden.';

  @override
  String get scheduleRetry => 'Erneut laden';

  @override
  String get scheduleDayMon => 'Montag';

  @override
  String get scheduleDayTue => 'Dienstag';

  @override
  String get scheduleDayWed => 'Mittwoch';

  @override
  String get scheduleDayThu => 'Donnerstag';

  @override
  String get scheduleDayFri => 'Freitag';

  @override
  String get scheduleDaySat => 'Samstag';

  @override
  String get scheduleDaySun => 'Sonntag';

  @override
  String scheduleEntryFrom(String start, String end) {
    return '$start bis $end';
  }

  @override
  String scheduleEntryLabel(String day, String time, String name) {
    return '$day, $time, $name';
  }
}
