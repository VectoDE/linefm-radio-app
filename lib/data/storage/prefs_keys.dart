/// Storage keys. The first six match the keys of the web app (names only,
/// the values are typed here); `shared_preferences` puts its own prefix
/// (`flutter.`) in front on web and native.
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

  /// Load covers from Apple and single-character slug. Not in the web
  /// app.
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

  /// "Install updates automatically" of the desktop updater.
  static const String autoInstallUpdates = 'linefm-setting-update-auto-install';

  static const String alarms = 'linefm-alarms';
  static const String telemetryConsent = 'linefm-telemetry-consent';
  static const String coverCache = 'linefm-cover-cache';

  /// Last validly reloaded station list.
  static const String stationsCache = 'linefm-stations-cache';

  /// Last track and history per station (offline display).
  static const String liveCache = 'linefm-live-cache';

  /// Favorite stations. Not in the web app.
  static const String favoriteStations = 'linefm-favorite-stations';

  /// Window size/position and mini window (desktop).
  static const String desktopWindow = 'linefm-desktop-window';
  static const String desktopMini = 'linefm-desktop-mini';

  /// Privacy preferences that stay even without storage consent
  /// (technically necessary): "load covers: off" must apply at the next
  /// start, otherwise a request to Apple would go out again. Only "off" is
  /// stored; "on" is the default and removes the entry.
  /// "Install updates automatically: off" follows the same rule, so the
  /// updater never installs on its own again after the user said no.
  static const List<String> privacyPreferences = <String>[
    loadArtwork,
    autoInstallUpdates,
  ];

  /// Explicit user choice that is stored right away, even without the
  /// storage notice: the app language. Only a non-default value is stored;
  /// the system language removes the entry. Survives [SharedPrefsStore.open]
  /// and a revoked confirmation, but not "clear storage".
  static const List<String> explicitChoices = <String>[
    language,
    preloadStreams,
  ];

  /// All data keys, i.e. everything except the storage consent.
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
    autoInstallUpdates,
    alarms,
    telemetryConsent,
    coverCache,
    stationsCache,
    liveCache,
    desktopWindow,
    desktopMini,
  ];
}
