import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/services/telemetry/sentry_sink.dart';
import 'package:linefm_radio/services/telemetry/telemetry.dart';
import 'package:linefm_radio/services/telemetry/telemetry_hub.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../support/in_memory_prefs_store.dart';

class _Analytics implements AnalyticsSink {
  _Analytics({this.failing = false});

  final bool failing;
  final List<String> events = <String>[];

  @override
  Future<void> init() async {}

  @override
  Future<void> setEnabled({required bool enabled}) async {}

  @override
  Future<void> screen(String name) async {
    if (failing) throw StateError('screen refused');
    events.add('screen:$name');
  }

  @override
  Future<void> event(
    String name, [
    Map<String, Object> props = const {},
  ]) async {
    if (failing) throw StateError('event refused');
    events.add(name);
  }
}

class _Crash implements CrashSink {
  final List<(Object, bool)> errors = <(Object, bool)>[];

  @override
  Future<void> init() async {}

  @override
  Future<void> setEnabled({required bool enabled}) async {}

  @override
  Future<void> record(
    Object error,
    StackTrace stack, {
    bool fatal = false,
  }) async => errors.add((error, fatal));
}

const AppConfig _firebaseOnly = AppConfig(firebaseEnabled: true);
const AppConfig _umami = AppConfig(
  umamiUrl: 'https://stats.example.org',
  umamiWebsiteId: 'site-1',
);

void main() {
  group('installCrashHandlers', () {
    late FlutterExceptionHandler? flutterBefore;
    late ErrorCallback? platformBefore;

    setUp(() {
      flutterBefore = FlutterError.onError;
      platformBefore = PlatformDispatcher.instance.onError;
    });

    tearDown(() {
      FlutterError.onError = flutterBefore;
      PlatformDispatcher.instance.onError = platformBefore;
    });

    test('forwards Flutter errors and keeps the previous handler', () async {
      final seen = <Object>[];
      FlutterError.onError = (details) => seen.add(details.exception);
      final crash = _Crash();
      final hub = TelemetryHub(
        config: _umami,
        crash: <CrashSink>[crash],
        consent: true,
      )..installCrashHandlers();

      final withStack = StateError('with stack');
      FlutterError.onError!(
        FlutterErrorDetails(exception: withStack, stack: StackTrace.current),
      );
      final withoutStack = StateError('without stack');
      FlutterError.onError!(FlutterErrorDetails(exception: withoutStack));
      await Future<void>.delayed(Duration.zero);

      expect(seen, <Object>[withStack, withoutStack]);
      expect(crash.errors, <(Object, bool)>[
        (withStack, false),
        (withoutStack, false),
      ]);
      expect(hub.active, isTrue);
    });

    test('works without a previous Flutter handler', () async {
      FlutterError.onError = null;
      final crash = _Crash();
      TelemetryHub(
        config: _umami,
        crash: <CrashSink>[crash],
        consent: true,
      ).installCrashHandlers();

      final error = StateError('alone');
      FlutterError.onError!(FlutterErrorDetails(exception: error));
      await Future<void>.delayed(Duration.zero);

      expect(crash.errors, <(Object, bool)>[(error, false)]);
    });

    test(
      'platform errors are fatal and defer to the previous handler',
      () async {
        PlatformDispatcher.instance.onError = (error, stack) => false;
        final crash = _Crash();
        TelemetryHub(
          config: _umami,
          crash: <CrashSink>[crash],
          consent: true,
        ).installCrashHandlers();

        final error = StateError('platform');
        final handled = PlatformDispatcher.instance.onError!(
          error,
          StackTrace.current,
        );
        await Future<void>.delayed(Duration.zero);

        expect(handled, isFalse);
        expect(crash.errors, <(Object, bool)>[(error, true)]);
      },
    );

    test(
      'platform errors count as handled without a previous handler',
      () async {
        PlatformDispatcher.instance.onError = null;
        TelemetryHub(
          config: _umami,
          crash: <CrashSink>[_Crash()],
          consent: true,
        ).installCrashHandlers();

        final handled = PlatformDispatcher.instance.onError!(
          StateError('platform'),
          StackTrace.current,
        );

        expect(handled, isTrue);
      },
    );
  });

  group('sinks never disturb the app', () {
    test('a failing analytics sink is swallowed', () async {
      final broken = _Analytics(failing: true);
      final working = _Analytics();
      final hub = TelemetryHub(
        config: _umami,
        analytics: <AnalyticsSink>[broken, working],
        consent: true,
      );

      await hub.screen('player');
      await hub.event('play');

      expect(working.events, <String>['screen:player', 'play']);
    });
  });

  group('initTelemetry with Sentry and Firebase', () {
    const sentryConfig = AppConfig(
      sentryDsn: 'https://key@errors.example.org/1',
    );

    // Firebase only counts on platforms the plugin supports.
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('Sentry alone adds only a crash sink', () async {
      final hub = await initTelemetry(
        config: sentryConfig,
        prefs: InMemoryPrefsStore(),
      );
      expect(hub.crash.single, isA<SentrySink>());
      expect(hub.analytics, isEmpty);
      expect(hub.active, isFalse);
    });

    test('Firebase sinks are taken over when the hook provides them', () async {
      final analytics = _Analytics();
      final crash = _Crash();
      final hub = await initTelemetry(
        config: _firebaseOnly,
        prefs: InMemoryPrefsStore(),
        firebase: (_) => (analytics: analytics, crash: crash),
      );
      expect(hub.analytics.single, same(analytics));
      expect(hub.crash.single, same(crash));
    });

    test('a hook with only an analytics sink adds just that', () async {
      final analytics = _Analytics();
      final hub = await initTelemetry(
        config: _firebaseOnly,
        prefs: InMemoryPrefsStore(),
        firebase: (_) => (analytics: analytics, crash: null),
      );
      expect(hub.analytics.single, same(analytics));
      expect(hub.crash, isEmpty);
    });

    test('a hook with only a crash sink adds just that', () async {
      final crash = _Crash();
      final hub = await initTelemetry(
        config: _firebaseOnly,
        prefs: InMemoryPrefsStore(),
        firebase: (_) => (analytics: null, crash: crash),
      );
      expect(hub.crash.single, same(crash));
      expect(hub.analytics, isEmpty);
    });

    test('the default hook contributes nothing', () async {
      final hub = await initTelemetry(
        config: _firebaseOnly,
        prefs: InMemoryPrefsStore(),
      );
      expect(hub.analytics, isEmpty);
      expect(hub.crash, isEmpty);
    });
  });
}
