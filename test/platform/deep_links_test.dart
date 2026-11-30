import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/platform/deep_links.dart';

void main() {
  setUp(DeepLinks.resetForTest);

  group('stationFromUri', () {
    test('App-Link linefm://play?station=', () {
      for (final s in stationsCatalog) {
        expect(
          DeepLinks.stationFromUri(
            Uri.parse('linefm://play?station=${s.slug}'),
          ),
          s,
        );
      }
    });

    test('Web-Link https://app.linefm.de/?station=', () {
      expect(
        DeepLinks.stationFromUri(
          Uri.parse('https://app.linefm.de/?station=linefmrap'),
        ),
        stationBySlug('linefmrap'),
      );
      // Named route plus station.
      expect(
        DeepLinks.stationFromUri(
          Uri.parse('https://app.linefm.de/history?station=linefm&lang=en'),
        ),
        stationBySlug('linefm'),
      );
    });

    test('web: the site\'s own host counts (preview)', () {
      expect(
        DeepLinks.stationFromUri(
          Uri.parse('http://localhost:8080/?station=linefmrap'),
          ownHost: 'localhost',
        ),
        stationBySlug('linefmrap'),
      );
    });

    test('unbekannt, leer, falsches Ziel, fremdes Schema', () {
      for (final bad in <String>[
        'linefm://play?station=gibtsnicht',
        'linefm://play',
        'linefm://play?station=',
        'linefm://settings?station=linefm',
        'javascript:alert(1)?station=linefm',
        'file:///x?station=linefm',
        'https://app.linefm.de/',
        // S6: foreign hosts open no station.
        'https://boese.example/?station=linefm',
        'http://app.linefm.de.boese.example/?station=linefm',
      ]) {
        expect(DeepLinks.stationFromUri(Uri.parse(bad)), isNull, reason: bad);
      }
    });
  });

  group('dispatch', () {
    test(
      'cold start: link before the first listener is delivered later',
      () async {
        DeepLinks.dispatch(Uri.parse('linefm://play?station=linefmlofi'));
        final received = <Uri>[];
        final sub = DeepLinks.stream.listen(received.add);
        await Future<void>.delayed(Duration.zero);
        expect(received.map((u) => u.queryParameters['station']), <String>[
          'linefmlofi',
        ]);
        await sub.cancel();
      },
    );

    test('warm: link arrives directly', () async {
      final received = <Uri>[];
      final sub = DeepLinks.stream.listen(received.add);
      DeepLinks.dispatch(Uri.parse('linefm://play?station=linefmrap'));
      await Future<void>.delayed(Duration.zero);
      expect(received, hasLength(1));
      await sub.cancel();
    });

    test('invalid links are discarded', () async {
      final received = <Uri>[];
      final sub = DeepLinks.stream.listen(received.add);
      DeepLinks.dispatch(Uri.parse('linefm://play?station=nix'));
      DeepLinks.dispatch(Uri.parse('https://example.org/'));
      await Future<void>.delayed(Duration.zero);
      expect(received, isEmpty);
      await sub.cancel();
    });

    test('the same link twice in quick succession counts once', () async {
      final received = <Uri>[];
      final sub = DeepLinks.stream.listen(received.add);
      final uri = Uri.parse('linefm://play?station=linefm');
      final t = DateTime(2026, 11, 19, 12);
      DeepLinks.dispatch(uri, now: t);
      DeepLinks.dispatch(uri, now: t.add(const Duration(milliseconds: 300)));
      DeepLinks.dispatch(uri, now: t.add(const Duration(seconds: 5)));
      await Future<void>.delayed(Duration.zero);
      expect(received, hasLength(2));
      await sub.cancel();
    });

    test('start arguments (Windows/Linux)', () async {
      final received = <Uri>[];
      final sub = DeepLinks.stream.listen(received.add);
      DeepLinks.dispatchFromArguments(<String>[
        '--flag',
        'linefm://play?station=radio3fm',
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(received.single.queryParameters['station'], 'radio3fm');
      await sub.cancel();
    });
  });

  test('route information from the system becomes a deep link', () async {
    final observer = DeepLinkObserver();
    final received = <Uri>[];
    final sub = DeepLinks.stream.listen(received.add);

    final handled = await observer.didPushRouteInformation(
      RouteInformation(uri: Uri.parse('linefm://play?station=linefmgaming')),
    );
    final ignored = await observer.didPushRouteInformation(
      RouteInformation(uri: Uri.parse('/settings')),
    );
    await Future<void>.delayed(Duration.zero);

    expect(handled, isTrue);
    expect(ignored, isFalse);
    expect(received.single.queryParameters['station'], 'linefmgaming');
    await sub.cancel();
  });
}
