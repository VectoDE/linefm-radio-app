// The fromEnvironment arguments restate constructor defaults on purpose: they
// document the full --dart-define surface.
// ignore_for_file: avoid_redundant_argument_values

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, kReleaseMode;

/// Build value UPDATER_ENABLED as a compile-time constant. Every reference
/// to updater code sits behind `if (kUpdaterEnabled)`, so builds without it
/// (all store builds) drop the updater libraries in tree shaking.
const bool kUpdaterEnabled = bool.fromEnvironment('UPDATER_ENABLED');

/// Build value SCREENSHOT_MODE as a compile-time constant: fixed demo titles
/// and logo-only artwork instead of laut.fm, for store and preview captures
/// only. Every reference sits behind `if (kScreenshotMode)`, so normal builds
/// drop the demo data in tree shaking. Release builds never carry it, even
/// with the define set; tool/check_screenshot_mode.py fails a release
/// artifact that still contains it.
const bool kScreenshotMode =
    bool.fromEnvironment('SCREENSHOT_MODE') && !kReleaseMode;

/// Build configuration. Values come via
/// --dart-define-from-file=config/app.json; missing values stay empty.
class AppConfig {
  const AppConfig({
    this.appEnv = 'dev',
    this.appVersion = '',
    this.appCommit = '',
    this.webBaseUrl = 'https://app.linefm.de',
    this.umamiUrl = '',
    this.umamiWebsiteId = '',
    this.sentryDsn = '',
    this.sentryEnvironment = '',
    this.firebaseEnabled = false,
    this.wsEnabled = false,
    this.gscVerification = '',
    this.gtmId = '',
    this.ga4MeasurementId = '',
    this.trustGridinsoftUrl = '',
    this.trustTrustpilotUrl = '',
    this.trustpilotBusinessUnitId = '',
    this.trustpilotTemplateId = '',
    this.stationsUrl = '',
    this.showListenerCount = false,
    this.updaterEnabled = false,
    this.updaterChannel = 'auto',
    this.isWeb = kIsWeb,
  });

  /// Reads the values set via --dart-define.
  factory AppConfig.fromEnvironment() => const AppConfig(
    appEnv: String.fromEnvironment('APP_ENV', defaultValue: 'dev'),
    appVersion: String.fromEnvironment('APP_VERSION'),
    appCommit: String.fromEnvironment('APP_COMMIT'),
    webBaseUrl: String.fromEnvironment(
      'WEB_BASE_URL',
      defaultValue: 'https://app.linefm.de',
    ),
    umamiUrl: String.fromEnvironment('UMAMI_URL'),
    umamiWebsiteId: String.fromEnvironment('UMAMI_WEBSITE_ID'),
    sentryDsn: String.fromEnvironment('SENTRY_DSN'),
    sentryEnvironment: String.fromEnvironment('SENTRY_ENVIRONMENT'),
    firebaseEnabled: bool.fromEnvironment('FIREBASE_ENABLED'),
    wsEnabled: bool.fromEnvironment('WS_ENABLED'),
    gscVerification: String.fromEnvironment('GSC_VERIFICATION'),
    gtmId: String.fromEnvironment('GTM_ID'),
    ga4MeasurementId: String.fromEnvironment('GA4_MEASUREMENT_ID'),
    trustGridinsoftUrl: String.fromEnvironment('TRUST_GRIDINSOFT_URL'),
    trustTrustpilotUrl: String.fromEnvironment('TRUST_TRUSTPILOT_URL'),
    trustpilotBusinessUnitId: String.fromEnvironment(
      'TRUSTPILOT_BUSINESS_UNIT_ID',
    ),
    trustpilotTemplateId: String.fromEnvironment('TRUSTPILOT_TEMPLATE_ID'),
    stationsUrl: String.fromEnvironment('STATIONS_URL'),
    showListenerCount: bool.fromEnvironment('showListenerCount'),
    updaterEnabled: kUpdaterEnabled,
    updaterChannel: String.fromEnvironment(
      'UPDATER_CHANNEL',
      defaultValue: 'auto',
    ),
  );

  final String appEnv;

  /// Version from the release; the release workflow sets APP_VERSION.
  /// Empty for local builds: the app then shows "Entwicklungsversion".
  final String appVersion;

  /// Short commit ID of local builds (APP_COMMIT, from tool/build.*).
  final String appCommit;

  /// Not a release build: no version set.
  bool get isDevBuild => appVersion.isEmpty;

  /// Version for telemetry and user agent; `0.0.0-dev` locally.
  String get versionLabel => isDevBuild ? '0.0.0-dev' : appVersion;
  final String webBaseUrl;
  final String umamiUrl;
  final String umamiWebsiteId;
  final String sentryDsn;
  final String sentryEnvironment;
  final bool firebaseEnabled;

  /// laut.fm WebSocket for track changes. Off by default (measured at about
  /// 130 MB/h, mostly other stations' traffic); then ends_at timers plus
  /// polling are used.
  final bool wsEnabled;
  final String gscVerification;

  /// Google Tag Manager (`GTM-...`) or GA4 (`G-...`), web only. Loaded only
  /// after separate consent "Reichweitenmessung mit Google"
  /// (web/analytics.js, Consent Mode v2). Without a valid ID everything is
  /// off.
  final String gtmId;
  final String ga4MeasurementId;
  final String trustGridinsoftUrl;

  /// Trustpilot profile from config/trustpilot.yaml (`profileUrl`). Empty =
  /// Trustpilot is off everywhere (settings entry, TrustBox, consent texts).
  final String trustTrustpilotUrl;

  /// Business unit and template of the TrustBox widget (web only, after
  /// consent). Without both only the plain profile link is offered.
  final String trustpilotBusinessUnitId;
  final String trustpilotTemplateId;

  /// Fixed address of the reloadable station list, e.g.
  /// `https://app.linefm.de/stations.yaml`. Empty = bundled list only, no
  /// network fetch. https only (see StationsUpdater.parseUrl).
  final String stationsUrl;

  /// Show the listener count in the player (config/features.yaml,
  /// `showListenerCount`). Off by default; without the file it is not fetched.
  final bool showListenerCount;

  /// Desktop updater on/off (config/updater.yaml `enabled`). Off by
  /// default until the checksum file carries an independent signature.
  final bool updaterEnabled;

  /// Default update channel (config/updater.yaml `channel`): auto, stable,
  /// rc, beta or alpha. The choice in the settings wins.
  final String updaterChannel;

  /// Running in a browser. Only tests set it; builds take the compile-time
  /// platform.
  final bool isWeb;

  bool get umamiConfigured => umamiUrl.isNotEmpty && umamiWebsiteId.isNotEmpty;
  bool get sentryConfigured => sentryDsn.isNotEmpty;

  static final RegExp _trustpilotIdPattern = RegExp(r'^[0-9a-f]{24}$');

  /// A Trustpilot profile is configured (the on/off switch for every
  /// Trustpilot element).
  bool get trustpilotConfigured => trustTrustpilotUrl.isNotEmpty;

  /// The consent-gated TrustBox widget: web only, profile plus valid IDs.
  /// Independent of the plain link, which needs no consent.
  bool get trustpilotWidgetConfigured =>
      isWeb &&
      trustpilotConfigured &&
      _trustpilotIdPattern.hasMatch(trustpilotBusinessUnitId) &&
      _trustpilotIdPattern.hasMatch(trustpilotTemplateId);

  static final RegExp _gtmPattern = RegExp(r'^GTM-[A-Z0-9]{4,12}$');
  static final RegExp _ga4Pattern = RegExp(r'^G-[A-Z0-9]{4,16}$');

  /// Valid GTM ID or empty (same pattern as web/analytics.js and
  /// tool/web_postbuild.dart).
  String get validGtmId => _gtmPattern.hasMatch(gtmId) ? gtmId : '';
  String get validGa4Id =>
      _ga4Pattern.hasMatch(ga4MeasurementId) ? ga4MeasurementId : '';

  /// Reach measurement with Google: web only and only with a valid ID.
  /// Independent of [telemetryConfigured] (separate consent).
  bool get googleAnalyticsConfigured => isWeb && googleAnalyticsIdsSet;

  /// At least one valid ID set (without platform check).
  bool get googleAnalyticsIdsSet =>
      validGtmId.isNotEmpty || validGa4Id.isNotEmpty;

  /// Firebase only where `LinefmFirebase.supported` allows it (web, Android,
  /// iOS, macOS). Firebase does not start on Windows and Linux, so consent
  /// and privacy policy must not make Google or USA statements there either.
  /// Must stay identical to `packages/linefm_firebase` (test in
  /// app_config_test).
  static bool get firebasePlatformSupported =>
      firebaseSupportedOn(web: kIsWeb, platform: defaultTargetPlatform);

  /// [firebasePlatformSupported] for a given platform.
  static bool firebaseSupportedOn({
    required bool web,
    required TargetPlatform platform,
  }) =>
      web ||
      platform == TargetPlatform.android ||
      platform == TargetPlatform.iOS ||
      platform == TargetPlatform.macOS;

  bool get firebaseConfigured => firebaseEnabled && firebasePlatformSupported;

  /// If false: no consent dialog, no sinks, no-op hub.
  bool get telemetryConfigured =>
      umamiConfigured || sentryConfigured || firebaseConfigured;

  AppConfig copyWith({
    String? appEnv,
    String? appVersion,
    String? appCommit,
    String? webBaseUrl,
    String? umamiUrl,
    String? umamiWebsiteId,
    String? sentryDsn,
    String? sentryEnvironment,
    bool? firebaseEnabled,
    bool? wsEnabled,
    String? gscVerification,
    String? gtmId,
    String? ga4MeasurementId,
    String? trustGridinsoftUrl,
    String? trustTrustpilotUrl,
    String? trustpilotBusinessUnitId,
    String? trustpilotTemplateId,
    String? stationsUrl,
    bool? showListenerCount,
    bool? updaterEnabled,
    String? updaterChannel,
    bool? isWeb,
  }) => AppConfig(
    appEnv: appEnv ?? this.appEnv,
    appVersion: appVersion ?? this.appVersion,
    appCommit: appCommit ?? this.appCommit,
    webBaseUrl: webBaseUrl ?? this.webBaseUrl,
    umamiUrl: umamiUrl ?? this.umamiUrl,
    umamiWebsiteId: umamiWebsiteId ?? this.umamiWebsiteId,
    sentryDsn: sentryDsn ?? this.sentryDsn,
    sentryEnvironment: sentryEnvironment ?? this.sentryEnvironment,
    firebaseEnabled: firebaseEnabled ?? this.firebaseEnabled,
    wsEnabled: wsEnabled ?? this.wsEnabled,
    gscVerification: gscVerification ?? this.gscVerification,
    gtmId: gtmId ?? this.gtmId,
    ga4MeasurementId: ga4MeasurementId ?? this.ga4MeasurementId,
    trustGridinsoftUrl: trustGridinsoftUrl ?? this.trustGridinsoftUrl,
    trustTrustpilotUrl: trustTrustpilotUrl ?? this.trustTrustpilotUrl,
    trustpilotBusinessUnitId:
        trustpilotBusinessUnitId ?? this.trustpilotBusinessUnitId,
    trustpilotTemplateId: trustpilotTemplateId ?? this.trustpilotTemplateId,
    stationsUrl: stationsUrl ?? this.stationsUrl,
    showListenerCount: showListenerCount ?? this.showListenerCount,
    updaterEnabled: updaterEnabled ?? this.updaterEnabled,
    updaterChannel: updaterChannel ?? this.updaterChannel,
    isWeb: isWeb ?? this.isWeb,
  );
}
