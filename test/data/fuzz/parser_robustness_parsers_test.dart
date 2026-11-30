// Random-based robustness tests (property-based) for the
// parsers of the laut.fm API and the iTunes search.
//
// Property: any input, even broken, never leads to an
// exception. The only allowed exception is the defined error type
// LautApiException of HttpLautApi. The values come from a dedicated
// generator (random_input.dart) with a fixed seed; a failure names seed,
// iteration and input and can therefore be reproduced locally.
//
// Note: OpenSSF Scorecard detects no fuzzing integration for Dart.
// These tests do not count as fuzzing there, but cover the same class
// of errors (see SECURITY.md).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:linefm_radio/data/api/laut_parsers.dart';
import 'package:linefm_radio/data/artwork/itunes_artwork.dart';
import 'package:linefm_radio/domain/track.dart';

import '../../support/test_doubles.dart';
import 'parser_robustness_helpers.dart';
import 'random_input.dart';

void main() {
  group('LautParsers with arbitrary values', () {
    test('parseSongDetail, parseSong, parseSongList never throw', () {
      final gen = RandomInput(seed, keys: lautKeys);
      for (var run = 0; run < runs; run++) {
        final input = gen.chance(0.3)
            ? <Object?>[for (var i = gen.nextInt(12); i > 0; i--) gen.map()]
            : (gen.chance(0.8) ? gen.map() : gen.value());
        final song = noThrow(
          'parseSongDetail',
          run,
          input,
          () => LautParsers.parseSongDetail(input),
        );
        if (song != null) {
          final t = song.track;
          expect(t.artist.isNotEmpty || t.title.isNotEmpty, isTrue);
          final art = t.artworkUrl;
          if (art != null) expect(isHttpUrl(art), isTrue, reason: art);
        }
        noThrow('parseSong', run, input, () => LautParsers.parseSong(input));
        noThrow(
          'parseSongList',
          run,
          input,
          () => LautParsers.parseSongList(input),
        );
      }
    });

    test('parseTime never throws', () {
      final gen = RandomInput(seed + 1);
      for (var run = 0; run < runs; run++) {
        final Object? input = gen.chance(0.9) ? gen.string() : gen.value();
        noThrow('parseTime', run, input, () => LautParsers.parseTime(input));
      }
    });

    test('parseListeners: null or >= 0, never throws', () {
      final gen = RandomInput(seed + 2);
      for (var run = 0; run < runs; run++) {
        final input = gen.chance(0.5) ? gen.number() : gen.value();
        final n = noThrow(
          'parseListeners',
          run,
          input,
          () => LautParsers.parseListeners(input),
        );
        if (n != null) expect(n, greaterThanOrEqualTo(0));
      }
    });

    test('parseStreamUrl: null or http(s), never throws', () {
      final gen = RandomInput(seed + 3, keys: lautKeys);
      for (var run = 0; run < runs; run++) {
        final input = gen.chance(0.8) ? gen.map() : gen.value();
        final url = noThrow(
          'parseStreamUrl',
          run,
          input,
          () => LautParsers.parseStreamUrl(input),
        );
        if (url != null) expect(isHttpUrl(url), isTrue, reason: url);
      }
    });

    test('parseSchedule never throws and returns valid blocks', () {
      final gen = RandomInput(seed + 40, keys: lautKeys);
      for (var run = 0; run < runs; run++) {
        final input = gen.chance(0.7)
            ? <Object?>[for (var i = gen.nextInt(8); i > 0; i--) gen.map()]
            : gen.value();
        final slots = noThrow('parseSchedule', run, input, () {
          return LautParsers.parseSchedule(input);
        });
        for (final slot in slots) {
          expect(slot.name, isNotEmpty);
          expect(slot.startHour, inInclusiveRange(0, 23));
          final end = slot.endHour;
          if (end != null) expect(end, inInclusiveRange(0, 24));
        }
      }
    });

    test('numbers from jsonDecode (1e999 = infinity) never throw', () {
      // jsonDecode('1e999') returns double.infinity; toInt() on it throws.
      for (final text in <String>[
        '1e999',
        '-1e999',
        '{"artist":"A","title":"T","length":1e999}',
        '{"artist":"A","title":"T","length":-1e999}',
        '{"artist":1e999,"title":1e999}',
      ]) {
        final json = jsonDecode(text);
        noThrow('parseListeners', 0, text, () {
          expect(LautParsers.parseListeners(json), isNull);
        });
        noThrow('parseSongDetail', 0, text, () {
          LautParsers.parseSongDetail(json);
        });
      }
    });

    test('Track.tryFromJson never throws', () {
      final gen = RandomInput(
        seed + 4,
        keys: const <String>[
          'artist',
          'title',
          'album',
          'artworkUrl',
          'startedAt',
          'endsAt',
        ],
      );
      for (var run = 0; run < runs; run++) {
        final input = gen.chance(0.8) ? gen.map() : gen.value();
        noThrow('Track.tryFromJson', run, input, () {
          Track.tryFromJson(input);
        });
      }
    });
  });

  group('LautParsers with arbitrary texts', () {
    test('parseSongChangeFrame never throws and filters by station', () {
      final gen = RandomInput(seed + 10, keys: <String>[...lautKeys, ...slugs]);
      final seeds = fixtures('test/fixtures/laut');
      for (var run = 0; run < runs; run++) {
        final lines = <String>[
          for (var i = 1 + gen.nextInt(6); i > 0; i--)
            switch (gen.nextInt(3)) {
              0 => gen.jsonText(),
              1 => gen.mutate(
                jsonEncode(<String, Object?>{
                  ...gen.map(finite: true),
                  'station': <String, Object?>{'name': gen.pick(slugs)},
                }),
              ),
              _ => gen.mutate(gen.pick(seeds).replaceAll('\n', ' ')),
            },
        ];
        final frame = lines.join(gen.chance(0.2) ? '\r\n' : '\n');
        final wanted = <String>{gen.pick(slugs), if (gen.chance(0.3)) 'x"'};
        final songs = noThrow(
          'parseSongChangeFrame',
          run,
          frame,
          () => LautParsers.parseSongChangeFrame(frame, wanted),
        );
        for (final s in songs) {
          expect(wanted, contains(s.stationSlug));
        }
      }
    });
  });

  group('iTunes with arbitrary inputs', () {
    test('parseSearch never throws, links only https', () {
      final gen = RandomInput(seed + 20, keys: itunesKeys);
      final seeds = fixtures('test/fixtures/itunes');
      for (var run = 0; run < runs; run++) {
        final String body = switch (gen.nextInt(4)) {
          0 => gen.jsonText(),
          1 => gen.mutate(gen.pick(seeds)),
          2 => jsonEncode(<String, Object?>{
            'resultCount': gen.nextInt(10),
            'results': <Object?>[
              for (var i = gen.nextInt(6); i > 0; i--) gen.map(finite: true),
            ],
          }),
          _ => gen.string(),
        };
        final track = gen.chance(0.2)
            ? null
            : Track(artist: gen.string(), title: gen.string());
        final r = noThrow(
          'parseSearch',
          run,
          body,
          () => ItunesArtworkService.parseSearch(body, track: track),
        );
        if (r != null) {
          final a = r.artworkUrl;
          final v = r.trackViewUrl;
          expect(a != null || v != null, isTrue);
          if (a != null) expect(a, startsWith('https://'));
          if (v != null) expect(v, startsWith('https://'));
        }
      }
    });

    test('normalize and matchesTrack never throw', () {
      final gen = RandomInput(seed + 21);
      for (var run = 0; run < runs; run++) {
        final a = gen.string();
        final t = gen.string();
        final ia = gen.string();
        final it = gen.string();
        noThrow('normalize', run, a, () => ItunesArtworkService.normalize(a));
        noThrow('matchesTrack', run, '$a | $t | $ia | $it', () {
          ItunesArtworkService.matchesTrack(
            Track(artist: a, title: t),
            artist: ia,
            title: it,
          );
        });
      }
    });

    test('ArtworkResult.fromJson never throws', () {
      final gen = RandomInput(seed + 22, keys: const <String>['a', 'v']);
      for (var run = 0; run < runs; run++) {
        final input = gen.chance(0.8) ? gen.map() : gen.value();
        noThrow('ArtworkResult.fromJson', run, input, () {
          ArtworkResult.fromJson(input);
        });
      }
    });

    test('broken in-memory cover cache never throws on load', () async {
      final gen = RandomInput(
        seed + 23,
        keys: const <String>['v', 'e', 'x', 'r', 'a', 'v'],
      );
      final clock = FakeClock(DateTime.utc(2026, 11, 18, 20));
      final client = MockClient((_) async => http.Response('{}', 200));
      for (var run = 0; run < runs ~/ 4; run++) {
        final String text = switch (gen.nextInt(4)) {
          0 => gen.jsonText(),
          1 => jsonEncode(<String, Object?>{
            'v': 2,
            'e': <String, Object?>{
              for (var i = gen.nextInt(4); i > 0; i--)
                gen.string(): <String, Object?>{
                  'x': gen.chance(0.5)
                      ? gen.pick(<int>[
                          8640000000000001,
                          -8640000000000001,
                          9223372036854775807,
                          DateTime.utc(2027).millisecondsSinceEpoch,
                        ])
                      : gen.value(finite: true),
                  'r': gen.value(finite: true),
                },
            },
          }),
          2 => '{"v":2,"e":{"k":{"x":1e999}}}',
          _ => gen.string(),
        };
        final service = noThrow(
          'ItunesArtworkService(store)',
          run,
          text,
          () => ItunesArtworkService(
            client: client,
            clock: clock,
            sleep: (_) async {},
            store: CoverCacheStore(read: () => text, write: (_) async {}),
          ),
        );
        await service.flush();
      }
    });
  });
}
