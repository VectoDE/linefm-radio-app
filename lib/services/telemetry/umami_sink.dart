import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/services/telemetry/telemetry.dart';

/// Umami (self-hosted or cloud) via `POST {UMAMI_URL}/api/send`
/// (spec 2.3).
///
/// Data-minimal: no cookies, no device or user IDs. Events
/// land in a queue (max. 50) and are sent bundled every 30 s.
/// If sending fails (offline), the rest is discarded.
/// Without consent ([setEnabled] with `true`) nothing is stored and
/// nothing is sent.
class UmamiSink implements AnalyticsSink {
  UmamiSink(
    this.config, {
    http.Client? client,
    this.flushInterval = const Duration(seconds: 30),
    this.maxQueue = 50,
    this.hostname = 'app.linefm',
    String Function()? screenSize,
    String Function()? language,
    String? userAgent,
  }) : _client = client ?? http.Client(),
       _screenSize = screenSize ?? _defaultScreenSize,
       _language = language ?? _defaultLanguage,
       // ignore: prefer_initializing_formals
       _userAgent = userAgent;

  final AppConfig config;
  final Duration flushInterval;
  final int maxQueue;
  final String hostname;
  final http.Client _client;
  final String Function() _screenSize;
  final String Function() _language;
  final String? _userAgent;

  final List<Map<String, Object?>> _queue = <Map<String, Object?>>[];
  Timer? _timer;
  bool _enabled = false;
  String _currentUrl = '/';

  /// Number of waiting events (for tests).
  @visibleForTesting
  int get pending => _queue.length;

  Uri get _endpoint {
    final base = config.umamiUrl.replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$base/api/send');
  }

  @override
  Future<void> init() async {}

  @override
  Future<void> setEnabled({required bool enabled}) async {
    if (enabled == _enabled) return;
    _enabled = enabled;
    if (enabled) {
      _timer = Timer.periodic(flushInterval, (_) => unawaited(flush()));
    } else {
      _timer?.cancel();
      _timer = null;
      _queue.clear();
    }
  }

  @override
  Future<void> screen(String name) async {
    if (!_enabled) return;
    _currentUrl = '/screen/$name';
    _enqueue(<String, Object?>{'url': _currentUrl});
  }

  @override
  Future<void> event(
    String name, [
    Map<String, Object> props = const {},
  ]) async {
    if (!_enabled) return;
    _enqueue(<String, Object?>{
      'url': _currentUrl,
      'name': name,
      if (props.isNotEmpty) 'data': props,
    });
  }

  void _enqueue(Map<String, Object?> part) {
    if (_queue.length >= maxQueue) _queue.removeAt(0);
    _queue.add(<String, Object?>{
      'website': config.umamiWebsiteId,
      'hostname': hostname,
      'language': _language(),
      'screen': _screenSize(),
      ...part,
    });
  }

  /// Sends the queue. Errors discard the rest (offline).
  Future<void> flush() async {
    if (!_enabled || _queue.isEmpty) return;
    final batch = List<Map<String, Object?>>.of(_queue);
    _queue.clear();
    final headers = <String, String>{'Content-Type': 'application/json'};
    final agent = _userAgent ?? _defaultUserAgent(config);
    // Browsers forbid setting the User-Agent header.
    if (!kIsWeb) headers['User-Agent'] = agent;
    for (final payload in batch) {
      try {
        final response = await _client
            .post(
              _endpoint,
              headers: headers,
              body: jsonEncode(<String, Object?>{
                'type': 'event',
                'payload': payload,
              }),
            )
            .timeout(const Duration(seconds: 10));
        if (response.statusCode >= 400) {
          logInfo('Umami: HTTP ${response.statusCode}, rest discarded');
          return;
        }
      } on Object catch (e) {
        logInfo('Umami: send failed ($e), rest discarded');
        return;
      }
    }
  }

  static String _defaultUserAgent(AppConfig config) =>
      'LINEFM-Radio/${config.versionLabel} (${defaultTargetPlatform.name})';

  static String _defaultScreenSize() =>
      screenSizeOf(ui.PlatformDispatcher.instance.views);

  /// Logical size of the first of [views] as `WIDTHxHEIGHT`, `0x0` without
  /// a view.
  @visibleForTesting
  static String screenSizeOf(Iterable<ui.FlutterView> views) {
    if (views.isEmpty) return '0x0';
    final size = views.first.physicalSize / views.first.devicePixelRatio;
    return '${size.width.round()}x${size.height.round()}';
  }

  static String _defaultLanguage() =>
      ui.PlatformDispatcher.instance.locale.toLanguageTag();
}
