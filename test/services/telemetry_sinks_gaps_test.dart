import 'dart:ui' show FlutterView;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/services/telemetry/sentry_sink.dart';
import 'package:linefm_radio/services/telemetry/umami_sink.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

const AppConfig _umami = AppConfig(
  umamiUrl: 'https://stats.example.org',
  umamiWebsiteId: 'site-1',
);

const AppConfig _sentry = AppConfig(
  sentryDsn: 'https://key@errors.example.org/1',
);

void main() {
  group('SentrySink', () {
    test('records through the SDK by default once it is running', () async {
      var inits = 0;
      final sink = SentrySink(
        _sentry,
        initSdk: (_) async => inits++,
        close: () async {},
      );

      await sink.setEnabled(enabled: true);
      await sink.record(StateError('goes to the SDK'), StackTrace.current);

      expect(inits, 1);
      await sink.setEnabled(enabled: false);
    });

    test('init is idempotent', () async {
      var inits = 0;
      final sink = SentrySink(_sentry, initSdk: (_) async => inits++);

      await sink.init();
      await sink.init();

      expect(inits, 1);
    });

    test('a configured environment wins over the app environment', () {
      final options = SentryFlutterOptions();
      SentrySink(_sentry.copyWith(sentryEnvironment: 'staging', appEnv: 'prod'))
          .configureOptions(options);
      expect(options.environment, 'staging');
    });

    test('without a configured environment the app environment is used', () {
      final options = SentryFlutterOptions();
      SentrySink(_sentry.copyWith(appEnv: 'prod')).configureOptions(options);
      expect(options.environment, 'prod');
    });

    test('scrubbing keeps safe breadcrumb data that is not text', () async {
      final event = SentryEvent(
        breadcrumbs: <Breadcrumb>[
          Breadcrumb(
            data: <String, dynamic>{
              'status_code': 404,
              'reason': 'https://x.example/a?secret=1',
            },
          ),
        ],
      );
      final result = (await SentrySink.scrubEvent(event, Hint()))!;
      final data = result.breadcrumbs!.single.data!;
      expect(data['status_code'], 404);
      expect(data['reason'], 'https://x.example/a?<redacted>');
    });

    test('scrubbing leaves an event without request or crumbs alone', () async {
      final result = (await SentrySink.scrubEvent(SentryEvent(), Hint()))!;
      expect(result.request, isNull);
      expect(result.breadcrumbs, isNull);
    });

    test('scrubbing keeps a request without a URL', () async {
      final event = SentryEvent(request: SentryRequest(method: 'POST'));
      final result = (await SentrySink.scrubEvent(event, Hint()))!;
      expect(result.request!.url, isNull);
      expect(result.request!.method, 'POST');
    });
  });

  group('UmamiSink', () {
    test('builds its own HTTP client when none is given', () async {
      final sink = UmamiSink(_umami);
      await sink.event('ignored while disabled');
      expect(sink.pending, 0);
    });

    test('an HTTP error discards the rest of the queue', () async {
      var calls = 0;
      final sink = UmamiSink(
        _umami,
        client: MockClient((_) async {
          calls++;
          return http.Response('nope', 500);
        }),
        screenSize: () => '1x1',
        language: () => 'en',
        flushInterval: const Duration(hours: 1),
      );
      await sink.setEnabled(enabled: true);
      await sink.event('a');
      await sink.event('b');

      await sink.flush();

      expect(calls, 1);
      expect(sink.pending, 0);
      await sink.setEnabled(enabled: false);
    });

    testWidgets('the timer flushes the queue on its own', (tester) async {
      final bodies = <String>[];
      final sink = UmamiSink(
        _umami,
        client: MockClient((request) async {
          bodies.add(request.body);
          return http.Response('', 200);
        }),
        screenSize: () => '1x1',
        language: () => 'en',
      );
      await sink.setEnabled(enabled: true);
      await sink.event('tick');
      expect(bodies, isEmpty);

      await tester.pump(const Duration(seconds: 31));

      expect(bodies, hasLength(1));
      expect(bodies.single, contains('tick'));
      await sink.setEnabled(enabled: false);
    });

    testWidgets('the screen size is the logical size of the first view', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(800, 600)
        ..devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      expect(UmamiSink.screenSizeOf(<FlutterView>[tester.view]), '400x300');
    });

    test('without a view the screen size is 0x0', () {
      expect(UmamiSink.screenSizeOf(const <FlutterView>[]), '0x0');
    });
  });
}
