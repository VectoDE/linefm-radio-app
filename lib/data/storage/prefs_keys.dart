/// Speicherschluessel. Die ersten sechs entsprechen den Schluesseln der
/// Web-App (nur Namen, die Werte sind hier typisiert), `shared_preferences`
/// stellt auf Web/Native ein eigenes Praefix (`flutter.`) davor.
abstract final class PrefsKeys {
  static const String favorites = 'linefm-favorites';
  static const String volume = 'linefm-volume';
  static const String storageConsent = 'linefm-storage-notice-dismissed';
  static const String marquee = 'linefm-setting-marquee';
  static const String rememberVolume = 'linefm-setting-remember-volume';
  static const String lastStation = 'linefm-last-station';

  static const String autoplay = 'linefm-setting-autoplay';
  static const String closeToTray = 'linefm-setting-close-to-tray';
  static const String themeMode = 'linefm-setting-theme';

  /// Cover von Apple laden und Ein-Zeichen-Kuerzel. Gibt es
  /// in der Web-App nicht.
  static const String loadArtwork = 'linefm-setting-artwork';
  static const String keyboardShortcuts = 'linefm-setting-shortcuts';

  /// App language and cover cache limit. Not in the web app.
  static const String language = 'linefm-setting-language';
  static const String coverCacheLimit = 'linefm-setting-cover-cache-limit';

  /// Opt-in "preload streams" (web). Stored as a decision even without the
  /// storage notice; only "on" is stored, "off" removes the entry.
  static const String preloadStreams = 'linefm-setting-preload-streams';

  /// Update channel of the desktop updater. Not in the web app.
  static const String updateChannel = 'linefm-setting-update-channel';

  /// Release version the user skipped in the desktop updater.
  static const String skippedUpdate = 'linefm-setting-update-skipped';

  static const String alarms = 'linefm-alarms';
  static const String telemetryConsent = 'linefm-telemetry-consent';
  static const String coverCache = 'linefm-cover-cache';

  /// Zuletzt gueltig nachgeladene Senderliste.
  static const String stationsCache = 'linefm-stations-cache';

  /// Last track and history per station (offline display).
  static const String liveCache = 'linefm-live-cache';

  /// Favoriten-Sender. Gibt es in der Web-App nicht.
  static const String favoriteStations = 'linefm-favorite-stations';

  /// Fenstergroesse/-position und Mini-Fenster (Desktop).
  static const String desktopWindow = 'linefm-desktop-window';
  static const String desktopMini = 'linefm-desktop-mini';

  /// Datenschutz-Praeferenzen, die auch ohne Speicher-Bestaetigung bleiben
  /// (technisch notwendig): "Cover laden: aus" muss beim naechsten
  /// Start gelten, sonst ginge wieder eine Anfrage an Apple raus. Gespeichert
  /// wird nur das "aus"; "an" ist der Standard und entfernt den Eintrag.
  static const List<String> privacyPreferences = <String>[loadArtwork];

  /// Explicit user choice that is stored right away, even without the
  /// storage notice: the app language. Only a non-default value is stored;
  /// the system language removes the entry. Survives [SharedPrefsStore.open]
  /// and a revoked confirmation, but not "clear storage".
  static const List<String> explicitChoices = <String>[
    language,
    preloadStreams,
  ];

  /// Alle Daten-Schluessel, also alles ausser der Speicher-Bestaetigung.
  static const List<String> data = <String>[
    favorites,
    favoriteStations,
    volume,
    marquee,
    rememberVolume,
    lastStation,
    autoplay,
    closeToTray,
    themeMode,
    loadArtwork,
    keyboardShortcuts,
    language,
    coverCacheLimit,
    preloadStreams,
    updateChannel,
    skippedUpdate,
    alarms,
    telemetryConsent,
    coverCache,
    stationsCache,
    liveCache,
    desktopWindow,
    desktopMini,
  ];
}
