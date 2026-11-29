import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/services/telemetry/telemetry.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

typedef SentryInitFn = Future<void> Function(
  FlutterOptionsConfiguration configuration,
);
typedef SentryCaptureFn = Future<void> Function(Object error, StackTrace stack);
typedef SentryCloseFn = Future<void> Function();

/// GlitchTip oder Sentry ueber sentry_flutter (Spec 2.3, gleiches Protokoll,
/// ein DSN).
///
/// Das SDK wird erst nach Einwilligung gestartet (`setEnabled(true)`) und
/// bei Widerruf wieder beendet. Ohne Einwilligung passiert nichts.
class SentrySink implements CrashSink {
  SentrySink(
    this.config, {
    SentryInitFn? initSdk,
    SentryCaptureFn? capture,
    SentryCloseFn? close,
  }) : _initSdk = initSdk ?? SentryFlutter.init,
       _capture = capture ?? _defaultCapture,
       _close = close ?? Sentry.close;

  final AppConfig config;
  final SentryInitFn _initSdk;
  final SentryCaptureFn _capture;
  final SentryCloseFn _close;

  bool _enabled = false;
  bool _sdkReady = false;

  static Future<void> _defaultCapture(Object error, StackTrace stack) async {
    await Sentry.captureException(error, stackTrace: stack);
  }

  /// Startet das SDK. Wird nur nach Einwilligung aufgerufen; idempotent.
  @override
  Future<void> init() async {
    if (_sdkReady) return;
    await _initSdk(configureOptions);
    _sdkReady = true;
  }

  /// Datenschutz-Optionen (oeffentlich fuer Tests).
  void configureOptions(SentryFlutterOptions options) {
    options
      ..dsn = config.sentryDsn
      ..environment = config.sentryEnvironment.isNotEmpty
          ? config.sentryEnvironment
          : config.appEnv
      ..release = 'linefm-radio@${config.versionLabel}'
      ..sendDefaultPii = false
      ..tracesSampleRate = 0
      ..attachScreenshot = false
      ..attachViewHierarchy = false
      ..reportPackages = false
      ..enableUserInteractionBreadcrumbs = false
      ..beforeSend = scrubEvent;
  }

  /// Removes device name, server name and user data, and scrubs URLs and
  /// local paths from breadcrumbs, messages, exceptions and the request:
  /// query strings and fragments (iTunes search terms) and home folders
  /// (user names) never leave the device.
  static FutureOr<SentryEvent?> scrubEvent(SentryEvent event, Hint hint) {
    event
      ..serverName = null
      ..user = null;
    event.contexts.device?.name = null;
    final message = event.message;
    if (message != null) message.formatted = scrubText(message.formatted);
    for (final exception in event.exceptions ?? const <SentryException>[]) {
      final value = exception.value;
      if (value != null) exception.value = scrubText(value);
    }
    for (final crumb in event.breadcrumbs ?? const <Breadcrumb>[]) {
      final text = crumb.message;
      if (text != null) crumb.message = scrubText(text);
      final data = crumb.data;
      if (data != null) {
        crumb.data = <String, dynamic>{
          for (final entry in data.entries)
            if (_safeBreadcrumbKeys.contains(entry.key))
              entry.key: entry.value is String
                  ? scrubText(entry.value as String)
                  : entry.value,
        };
      }
    }
    final request = event.request;
    if (request != null) {
      // Keep only method and the scrubbed URL (no query, body, cookies).
      final url = request.url;
      event.request = SentryRequest(
        url: url == null ? null : scrubText(url).split('?').first,
        method: request.method,
      );
    }
    return event;
  }

  /// Breadcrumb data that carries no personal content.
  static const Set<String> _safeBreadcrumbKeys = <String>{
    'url',
    'method',
    'status_code',
    'reason',
    'duration',
    'state',
    'from',
    'to',
  };

  static final RegExp _urlQuery = RegExp(r'(https?://[^\s?#]+)[?#][^\s]*');
  static final RegExp _homePath = RegExp(
    r'(?:[A-Za-z]:\\Users\\|/Users/|/home/)[^\\/\s]+',
    caseSensitive: false,
  );

  /// [text] without URL query strings/fragments and with home folders
  /// replaced by `~`.
  @visibleForTesting
  static String scrubText(String text) => text
      .replaceAllMapped(_urlQuery, (m) => '${m[1]}?<redacted>')
      .replaceAll(_homePath, '~');

  @override
  Future<void> setEnabled({required bool enabled}) async {
    if (enabled == _enabled) return;
    _enabled = enabled;
    if (enabled) {
      await init();
    } else if (_sdkReady) {
      _sdkReady = false;
      await _close();
    }
  }

  @override
  Future<void> record(
    Object error,
    StackTrace stack, {
    bool fatal = false,
  }) async {
    if (!_enabled || !_sdkReady) {
      logInfo('Fehler (lokal, keine Einwilligung): $error');
      return;
    }
    await _capture(error, stack);
  }
}
