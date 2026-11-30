import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/data/storage/prefs_store.dart';
import 'package:linefm_radio/services/telemetry/firebase_hook.dart';
import 'package:linefm_radio/services/telemetry/sentry_sink.dart';
import 'package:linefm_radio/services/telemetry/telemetry.dart';
import 'package:linefm_radio/services/telemetry/umami_sink.dart';

/// Distributes events to all active sinks and checks the consent.
/// If nothing is configured or no consent is given, nothing happens.
///
/// Sinks are initialized only on the first consent; before that there
/// is no network call to telemetry hosts. Errors in sinks are
/// swallowed, telemetry must never disturb the app.
class TelemetryHub {
  TelemetryHub({
    required this.config,
    this.analytics = const <AnalyticsSink>[],
    this.crash = const <CrashSink>[],
    bool consent = false,
    // ignore: prefer_initializing_formals
  }) : _consent = consent;

  /// Hub without effect (nothing configured).
  factory TelemetryHub.noop(AppConfig config) => TelemetryHub(config: config);

  final AppConfig config;
  final List<AnalyticsSink> analytics;
  final List<CrashSink> crash;
  bool _consent;

  /// Sends only if something is configured AND consent was given.
  bool get active => config.telemetryConfigured && _consent;

  /// Only if true may the consent dialog appear.
  bool get consentRequired => config.telemetryConfigured;

  Future<void> setConsent({required bool value}) async {
    _consent = value;
    final enable = active;
    for (final s in analytics) {
      await _guard(() async {
        if (enable) await s.init();
        await s.setEnabled(enabled: enable);
      });
    }
    for (final s in crash) {
      await _guard(() async {
        if (enable) await s.init();
        await s.setEnabled(enabled: enable);
      });
    }
  }

  Future<void> screen(String name) async {
    if (!active) return;
    for (final s in analytics) {
      await _guard(() => s.screen(name));
    }
  }

  Future<void> event(
    String name, [
    Map<String, Object> props = const {},
  ]) async {
    if (!active) return;
    for (final s in analytics) {
      await _guard(() => s.event(name, props));
    }
  }

  Future<void> record(
    Object error,
    StackTrace stack, {
    bool fatal = false,
  }) async {
    if (!active) {
      // Without consent only log locally (spec 2.3).
      logInfo('Error (local): $error\n$stack');
      return;
    }
    for (final s in crash) {
      await _guard(() => s.record(error, stack, fatal: fatal));
    }
  }

  /// Binds Flutter and platform errors to [record]. Called in main.dart
  /// (integration P28) after the hub exists.
  void installCrashHandlers() {
    final previousFlutter = FlutterError.onError;
    FlutterError.onError = (details) {
      previousFlutter?.call(details);
      unawaited(record(details.exception, details.stack ?? StackTrace.empty));
    };
    final previousPlatform = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      unawaited(record(error, stack, fatal: true));
      return previousPlatform?.call(error, stack) ?? true;
    };
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (e) {
      logInfo('Telemetry sink error: $e');
    }
  }
}

/// Builds the hub from the configuration. Only sinks whose provider
/// is configured are created. Without configuration: no-op hub. The saved
/// consent is adopted; without consent everything stays inactive.
Future<TelemetryHub> initTelemetry({
  required AppConfig config,
  required PrefsStore prefs,
  http.Client? client,
  ({AnalyticsSink? analytics, CrashSink? crash}) Function(AppConfig config)
      firebase =
      registerFirebase,
}) async {
  if (!config.telemetryConfigured) return TelemetryHub.noop(config);

  final analytics = <AnalyticsSink>[];
  final crash = <CrashSink>[];
  if (config.umamiConfigured) {
    analytics.add(UmamiSink(config, client: client));
  }
  if (config.sentryConfigured) crash.add(SentrySink(config));
  if (config.firebaseConfigured) {
    final fb = firebase(config);
    if (fb.analytics != null) analytics.add(fb.analytics!);
    if (fb.crash != null) crash.add(fb.crash!);
  }

  final hub = TelemetryHub(config: config, analytics: analytics, crash: crash);
  if (prefs.readTelemetryConsent() ?? false) {
    await hub.setConsent(value: true);
    await hub.event('app_start');
  }
  return hub;
}
