/// Darstellungsmodus (Spec 4.2 Nr. 11).
enum AppThemeMode { system, light, dark }

/// App-Sprache: Systemsprache (Rueckfall Englisch) oder fest Deutsch bzw.
/// Englisch. Die App hat genau diese zwei Sprachen (dokumentierte Ausnahme
/// vom 31-Locales-Hausstandard, Entscheidung des Inhabers).
enum AppLanguage {
  system(null),
  de('de'),
  en('en');

  const AppLanguage(this.code);

  /// Sprachcode (`de`, `en`); `null` bei [system].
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

/// Persistierte Einstellungen (Spec 3.4 settingsProvider).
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
  });

  /// Tolerant: fehlende oder falsch typisierte Felder erhalten den Standard.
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
    );
  }

  /// Lauftext fuer lange Titel.
  final bool marquee;

  /// Lautstaerke merken.
  final bool rememberVolume;

  /// Autoplay beim Start.
  final bool autoplay;

  /// Beim Schliessen im Tray weiterlaufen (nur Desktop).
  final bool closeToTray;
  final AppThemeMode themeMode;

  /// Cover ueber die iTunes-Suche von Apple laden. Aus: keine Anfrage
  /// an Apple, der Player zeigt das Senderlogo.
  final bool loadArtwork;

  /// Ein-Zeichen-Tastenkuerzel (F, S, 1-6) aktiv (WCAG 2.1.4).
  final bool keyboardShortcuts;

  /// Gewaehlte App-Sprache; [AppLanguage.system] folgt dem Geraet.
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
      other.skippedUpdateVersion == skippedUpdateVersion;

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
  );
}
