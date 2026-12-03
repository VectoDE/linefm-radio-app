import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linefm_radio/data/artwork/itunes_artwork.dart';
import 'package:linefm_radio/domain/track.dart';

import '../../support/test_doubles.dart';

final _hit = File('test/fixtures/itunes/search_hit.json').readAsStringSync();

Track _t(String artist, String title) => Track(artist: artist, title: title);

final _missy = _t('Missy Elliott', 'Get Ur Freak On');

void main() {
  late FakeClock clock;

  setUp(() => clock = FakeClock(DateTime.utc(2026, 11, 18, 20)));

  group('queue', () {
    test('the real sleep spaces two requests', () async {
      final starts = <DateTime>[];
      final s = ItunesArtworkService(
        client: MockClient((r) async {
          starts.add(DateTime.now());
          return http.Response(_hit, 200);
        }),
        minGap: const Duration(milliseconds: 60),
        persistDelay: Duration.zero,
      );
      await Future.wait(<Future<ArtworkResult?>>[
        s.lookup(_t('A', '1')),
        s.lookup(_t('B', '2')),
      ]);
      expect(starts, hasLength(2));
      expect(
        starts[1].difference(starts[0]),
        greaterThanOrEqualTo(const Duration(milliseconds: 40)),
      );
      await s.dispose();
    });

    test('a track without artist and title is not looked up', () async {
      var calls = 0;
      final s = ItunesArtworkService(
        client: MockClient((r) async {
          calls++;
          return http.Response(_hit, 200);
        }),
        clock: clock,
        sleep: (d) async => clock.advance(d),
      );
      expect(await s.lookup(_t('', ' ')), isNull);
      expect(calls, 0);
    });

    test('a priority request moves a waiting job forward', () async {
      final gate = Completer<http.Response>();
      final order = <String>[];
      final s = ItunesArtworkService(
        client: MockClient((r) async {
          order.add(r.url.queryParameters['term']!);
          if (order.length == 1) return gate.future;
          return http.Response(_hit, 200);
        }),
        clock: clock,
        sleep: (d) async => clock.advance(d),
        maxParallel: 1,
      );
      final first = s.lookup(_t('A', '1'));
      await pumpEventQueue();
      final b = s.lookup(_t('B', '2'));
      final c = s.lookup(_t('C', '3'));
      // C is promoted although it waits behind B.
      final cAgain = s.lookup(_t('C', '3'), priority: true);
      // A runs already: nothing to promote.
      final aAgain = s.lookup(_t('A', '1'), priority: true);
      expect(identical(cAgain, c), isTrue);
      expect(identical(aAgain, first), isTrue);
      gate.complete(http.Response(_hit, 200));
      await Future.wait(<Future<ArtworkResult?>>[first, b, c]);
      expect(order, <String>['A 1', 'C 3', 'B 2']);
    });
  });

  group('responses', () {
    test('a status other than 200 is a miss and not cached', () async {
      var status = 500;
      final s = ItunesArtworkService(
        client: MockClient((r) async => http.Response(_hit, status)),
        clock: clock,
        sleep: (d) async => clock.advance(d),
      );
      expect(await s.lookup(_missy), isNull);
      status = 200;
      expect(await s.lookup(_missy), isNotNull);
      expect(s.networkRequests, 2);
    });

    test('a failing save of the cache is only logged', () async {
      final s = ItunesArtworkService(
        client: MockClient((r) async => http.Response(_hit, 200)),
        clock: clock,
        sleep: (d) async => clock.advance(d),
        store: CoverCacheStore(
          read: () => null,
          write: (_) => Future<void>.error(const FileSystemException('full')),
        ),
        persistDelay: Duration.zero,
      );
      expect(await s.lookup(_missy), isNotNull);
      await s.flush();
    });

    test('flush without a store does nothing', () async {
      final s = ItunesArtworkService(
        client: MockClient((r) async => http.Response(_hit, 200)),
        clock: clock,
        sleep: (d) async => clock.advance(d),
      );
      await s.lookup(_missy);
      await s.flush();
    });
  });

  group('stored cache', () {
    ItunesArtworkService load(String? json, {int maxEntries = 300}) =>
        ItunesArtworkService(
          client: MockClient((r) async => http.Response('{}', 200)),
          clock: clock,
          sleep: (d) async => clock.advance(d),
          maxEntries: maxEntries,
          store: CoverCacheStore(read: () => json, write: (_) async {}),
        );

    Map<String, Object?> hit(String url) => <String, Object?>{
      'x': clock.now().add(const Duration(days: 3)).millisecondsSinceEpoch,
      'r': <String, Object?>{'a': url},
    };

    test('nothing, empty and foreign content is ignored', () async {
      for (final json in <String?>[
        null,
        '',
        '{"v":1,"e":{}}',
        '{"v":2,"e":[]}',
        '{"v":2}',
        '[]',
        'not json',
      ]) {
        final s = load(json);
        expect(await s.lookup(_missy), isNull, reason: '$json');
        expect(s.networkRequests, 1, reason: '$json');
      }
    });

    test('entries of the wrong shape are skipped', () async {
      final json = jsonEncode(<String, Object?>{
        'v': 2,
        'e': <String, Object?>{
          'not a map': 5,
          'no expiry': <String, Object?>{},
          'text expiry': <String, Object?>{'x': 'soon'},
          'far future': <String, Object?>{'x': 9000000000000000},
          'far past': <String, Object?>{'x': -9000000000000000},
          'expired': <String, Object?>{'x': 1},
        },
      });
      final s = load(json);
      for (final key in <String>[
        'not a map',
        'no expiry',
        'text expiry',
        'far future',
        'far past',
        'expired',
      ]) {
        expect(await s.lookup(_t(key, '')), isNull, reason: key);
      }
      expect(s.networkRequests, 6);
    });

    test('only the newest entries up to the limit are kept', () async {
      final json = jsonEncode(<String, Object?>{
        'v': 2,
        'e': <String, Object?>{
          'a 1': hit('https://x/a.jpg'),
          'b 2': hit('https://x/b.jpg'),
        },
      });
      final s = load(json, maxEntries: 1);
      expect(await s.lookup(_t('B', '2')), isNotNull);
      expect(s.networkRequests, 0);
      expect(await s.lookup(_t('A', '1')), isNull);
      expect(s.networkRequests, 1);
    });
  });
}
