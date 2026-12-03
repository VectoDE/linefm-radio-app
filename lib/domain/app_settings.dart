/// Appearance mode.
enum AppThemeMode { system, light, dark }

/// App language: system language (fallback English) or fixed German or
/// English. The app has exactly these two languages (documented exception to
/// the 31-locales house standard, chosen by the owner).
enum AppLanguage {
  system(null),
  de('de'),
  en('en');

  const AppLanguage(this.code);

  /// Language code (`de`, `en`); `null` for [system].
  final String? code;
}

/// Size limit of the on-device cover cache (native platforms).
enum CoverCacheLimit {
  mb20(20),
  mb40(40),
  mb100(100);

  const CoverCacheLimit(this.megabytes);

  final int megabytes;

  int get bytes => megabytes * 1024 * 1024;
}

/// Persisted settings (settingsProvider).
class AppSettings {
  const AppSettings({
    this.marquee = true,
    this.rememberVolume = true,
    this.autoplay = true,
    this.closeToTray = true,
    this.themeMode = AppThemeMode.system,
    this.loadArtwork = true,
    this.keyboardShortcuts = true,
    this.language = AppLanguage.system,
    this.coverCacheLimit = CoverCacheLimit.mb40,
    this.preloadStreams = false,
    this.updateChannel = '',
    this.skippedUpdateVersion = '',
    this.autoInstallUpdates = true,
  });

  /// Tolerant: missing or wrongly typed fields get the default.
  factory AppSettings.fromJson(Object? json) {
    const defaults = AppSettings();
    if (json is! Map) return defaults;
    bool flag(String key, bool fallback) {
      final value = json[key];
      return value is bool ? value : fallback;
    }

    final theme = json['themeMode'];
    final language = json['language'];
    final cacheLimit = json['coverCacheLimit'];
    final channel = json['updateChannel'];
    final skipped = json['skippedUpdateVersion'];
    return AppSettings(
      marquee: flag('marquee', defaults.marquee),
      rememberVolume: flag('rememberVolume', defaults.rememberVolume),
      autoplay: flag('autoplay', defaults.autoplay),
      closeToTray: flag('closeToTray', defaults.closeToTray),
      themeMode: AppThemeMode.values.firstWhere(
        (m) => m.name == theme,
        orElse: () => defaults.themeMode,
      ),
      loadArtwork: flag('loadArtwork', defaults.loadArtwork),
      keyboardShortcuts: flag('keyboardShortcuts', defaults.keyboardShortcuts),
      language: AppLanguage.values.firstWhere(
        (l) => l.name == language,
        orElse: () => defaults.language,
      ),
      coverCacheLimit: CoverCacheLimit.values.firstWhere(
        (l) => l.name == cacheLimit,
        orElse: () => defaults.coverCacheLimit,
      ),
      preloadStreams: flag('preloadStreams', defaults.preloadStreams),
      updateChannel: channel is String ? channel : defaults.updateChannel,
      skippedUpdateVersion: skipped is String
          ? skipped
          : defaults.skippedUpdateVersion,
      autoInstallUpdates: flag(
        'autoInstallUpdates',
        defaults.autoInstallUpdates,
      ),
    );
  }

  /// Scrolling text for long titles.
  final bool marquee;

  /// Remember the volume.
  final bool rememberVolume;

  /// Autoplay at startup.
  final bool autoplay;

  /// Keep running in the tray on close (desktop only).
  final bool closeToTray;
  final AppThemeMode themeMode;

  /// Load covers through Apple's iTunes search. Off: no request to Apple,
  /// the player shows the station logo.
  final bool loadArtwork;

  /// Single-character keyboard shortcuts (F, S, 1-6) enabled (WCAG 2.1.4).
  final bool keyboardShortcuts;

  /// Chosen app language; [AppLanguage.system] follows the device.
  final AppLanguage language;

  /// Size limit of the on-device cover cache; lowering it trims at once.
  final CoverCacheLimit coverCacheLimit;

  /// Web: open the connection to the laut.fm stream hosts ahead of the first
  /// click. Opt-in, off by default; no request to laut.fm before the click
  /// while it is off.
  final bool preloadStreams;

  /// Update channel chosen by the user (desktop updater): stable, rc, beta
  /// or alpha. Empty = the default from config/updater.yaml.
  final String updateChannel;

  /// Release the user chose to skip (desktop updater), e.g. `0.1.0-beta.3`.
  /// Automatic checks do not offer exactly this version again; a newer one
  /// is offered as usual. Empty = nothing skipped.
  final String skippedUpdateVersion;

  /// Desktop updater: download and install a release found by the
  /// background check on its own, after a short notice. Applies only to
  /// direct-download builds with the updater compiled in, and only to a
  /// release whose checksum file carries a valid Ed25519 signature. On by
  /// default; switching it off brings back "Download" and "Install" taps.
  final bool autoInstallUpdates;

  AppSettings copyWith({
    bool? marquee,
    bool? rememberVolume,
    bool? autoplay,
    bool? closeToTray,
    AppThemeMode? themeMode,
    bool? loadArtwork,
    bool? keyboardShortcuts,
    AppLanguage? language,
    CoverCacheLimit? coverCacheLimit,
    bool? preloadStreams,
    String? updateChannel,
    String? skippedUpdateVersion,
    bool? autoInstallUpdates,
  }) => AppSettings(
    marquee: marquee ?? this.marquee,
    rememberVolume: rememberVolume ?? this.rememberVolume,
    autoplay: autoplay ?? this.autoplay,
    closeToTray: closeToTray ?? this.closeToTray,
    themeMode: themeMode ?? this.themeMode,
    loadArtwork: loadArtwork ?? this.loadArtwork,
    keyboardShortcuts: keyboardShortcuts ?? this.keyboardShortcuts,
    language: language ?? this.language,
    coverCacheLimit: coverCacheLimit ?? this.coverCacheLimit,
    preloadStreams: preloadStreams ?? this.preloadStreams,
    updateChannel: updateChannel ?? this.updateChannel,
    skippedUpdateVersion: skippedUpdateVersion ?? this.skippedUpdateVersion,
    autoInstallUpdates: autoInstallUpdates ?? this.autoInstallUpdates,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'marquee': marquee,
    'rememberVolume': rememberVolume,
    'autoplay': autoplay,
    'closeToTray': closeToTray,
    'themeMode': themeMode.name,
    'loadArtwork': loadArtwork,
    'keyboardShortcuts': keyboardShortcuts,
    'language': language.name,
    'coverCacheLimit': coverCacheLimit.name,
    'preloadStreams': preloadStreams,
    'updateChannel': updateChannel,
    'skippedUpdateVersion': skippedUpdateVersion,
    'autoInstallUpdates': autoInstallUpdates,
  };

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.marquee == marquee &&
      other.rememberVolume == rememberVolume &&
      other.autoplay == autoplay &&
      other.closeToTray == closeToTray &&
      other.themeMode == themeMode &&
      other.loadArtwork == loadArtwork &&
      other.keyboardShortcuts == keyboardShortcuts &&
      other.language == language &&
      other.coverCacheLimit == coverCacheLimit &&
      other.preloadStreams == preloadStreams &&
      other.updateChannel == updateChannel &&
      other.skippedUpdateVersion == skippedUpdateVersion &&
      other.autoInstallUpdates == autoInstallUpdates;

  @override
  int get hashCode => Object.hash(
    marquee,
    rememberVolume,
    autoplay,
    closeToTray,
    themeMode,
    loadArtwork,
    keyboardShortcuts,
    language,
    coverCacheLimit,
    preloadStreams,
    updateChannel,
    skippedUpdateVersion,
    autoInstallUpdates,
  );
}
