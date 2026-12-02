/// Optionale Firebase-Anbindung fuer LINEFM Radio.
///
/// Das Paket kennt die App nicht (keine Rueckwaerts-Abhaengigkeit). Die
/// Sinks der App (`AnalyticsSink`/`CrashSink`) entstehen in der Vorlage
/// `tool/templates/firebase_hook.dart.tpl`, die `tool/enable_firebase.dart`
/// nach `lib/services/telemetry/firebase_hook.dart` kopiert.
///
/// Es wird keine `google-services.json` und keine `GoogleService-Info.plist`
/// benoetigt: die Optionen kommen aus `--dart-define` (config/app.json).
library;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Build-time and platform inputs of [LinefmFirebase].
///
/// [FirebaseEnvironment.build] reads the real values (`--dart-define` and the
/// current platform). The constructor exists so tests can pass every
/// combination, because `String.fromEnvironment` is fixed per test run.
@visibleForTesting
class FirebaseEnvironment {
  const FirebaseEnvironment({
    required this.isWeb,
    required this.platform,
    this.apiKey = '',
    this.projectId = '',
    this.senderId = '',
    this.appIdAndroid = '',
    this.appIdIos = '',
    this.appIdMacos = '',
    this.appIdWeb = '',
  });

  factory FirebaseEnvironment.build() => FirebaseEnvironment(
    isWeb: kIsWeb,
    platform: defaultTargetPlatform,
    apiKey: const String.fromEnvironment('FIREBASE_API_KEY'),
    projectId: const String.fromEnvironment('FIREBASE_PROJECT_ID'),
    senderId: const String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
    appIdAndroid: const String.fromEnvironment('FIREBASE_APP_ID_ANDROID'),
    appIdIos: const String.fromEnvironment('FIREBASE_APP_ID_IOS'),
    appIdMacos: const String.fromEnvironment('FIREBASE_APP_ID_MACOS'),
    appIdWeb: const String.fromEnvironment('FIREBASE_APP_ID_WEB'),
  );

  final bool isWeb;
  final TargetPlatform platform;
  final String apiKey;
  final String projectId;
  final String senderId;
  final String appIdAndroid;
  final String appIdIos;
  final String appIdMacos;
  final String appIdWeb;

  bool get supported =>
      isWeb ||
      platform == TargetPlatform.android ||
      platform == TargetPlatform.iOS ||
      platform == TargetPlatform.macOS;

  String get appId {
    if (isWeb) return appIdWeb;
    return switch (platform) {
      TargetPlatform.android => appIdAndroid,
      TargetPlatform.iOS => appIdIos,
      TargetPlatform.macOS => appIdMacos,
      _ => '',
    };
  }

  bool get configured =>
      apiKey.isNotEmpty &&
      projectId.isNotEmpty &&
      senderId.isNotEmpty &&
      appId.isNotEmpty;
}

class LinefmFirebase {
  LinefmFirebase({FirebaseEnvironment? environment})
    : _env = environment ?? FirebaseEnvironment.build();

  final FirebaseEnvironment _env;
  bool _ready = false;

  /// Firebase wird nur auf Android, iOS, macOS und Web unterstuetzt.
  static bool get supported => FirebaseEnvironment.build().supported;

  /// Gesamte Konfiguration vorhanden?
  static bool get configured => FirebaseEnvironment.build().configured;

  /// Initialisiert Firebase (idempotent). Nur nach Einwilligung aufrufen.
  Future<void> init() async {
    if (_ready || !_env.supported || !_env.configured) return;
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: _env.apiKey,
        appId: _env.appId,
        messagingSenderId: _env.senderId,
        projectId: _env.projectId,
      ),
    );
    _ready = true;
  }

  Future<void> setEnabled({required bool enabled}) async {
    if (!_ready) return;
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(enabled);
    if (!_env.isWeb) {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
        enabled,
      );
    }
  }

  Future<void> logScreen(String name) async {
    if (!_ready) return;
    await FirebaseAnalytics.instance.logScreenView(screenName: name);
  }

  Future<void> logEvent(String name, Map<String, Object> props) async {
    if (!_ready) return;
    await FirebaseAnalytics.instance.logEvent(
      name: name,
      parameters: props.isEmpty ? null : props,
    );
  }

  Future<void> recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
  }) async {
    if (!_ready || _env.isWeb) return;
    await FirebaseCrashlytics.instance.recordError(error, stack, fatal: fatal);
  }
}
