// Random-based robustness tests for the parsers that sit on trust
// boundaries outside the laut.fm API: deep links from other apps, the
// station file (bundled or reloaded), favorites import files and stored
// favorites, the checksum file and the version tags of the desktop updater.
//
// Property: any input, even broken, never leads to an exception, and every
// accepted value satisfies the invariant the callers rely on. The values
// come from random_input.dart with a fixed seed; a failure names seed,
// iteration and input and can therefore be reproduced locally.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/update/app_version.dart';
import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/domain/favorites/favorites_import.dart';
import 'package:linefm_radio/domain/favorites/favorites_logic.dart';
import 'package:linefm_radio/domain/stations_config.dart';
import 'package:linefm_radio/platform/deep_links.dart';

import 'parser_robustness_helpers.dart';
import 'random_input.dart';

const List<String> _linkPrefixes = <String>[
  'linefm://play?station=',
  'linefm:play?station=',
  'linefm://PLAY/?station=',
  'https://app.linefm.de/?station=',
  'http://app.linefm.de/x?station=',
  'https://evil.example/?station=',
  'javascript:alert(1)//?station=',
  'file:///etc/passwd?station=',
  'intent://play#Intent;scheme=linefm;end?station=',
  '',
];

final RegExp _hex64 = RegExp(r'^[0-9a-f]{64}$');

void main() {
  group('DeepLinks.slugFromUri with arbitrary links', () {
    test('never throws and only returns valid slugs from own links', () {
      final gen = RandomInput(seed, keys: slugs);
      for (var run = 0; run < runs; run++) {
        final raw =
            gen.pick(_linkPrefixes) +
            (gen.chance(0.5) ? gen.string() : gen.mutate(gen.pick(slugs)));
        final uri = Uri.tryParse(raw);
        if (uri == null) continue;
        final slug = noThrow(
          'slugFromUri',
          run,
          raw,
          () => DeepLinks.slugFromUri(uri, ownHost: 'app.linefm.de'),
        );
        if (slug == null) continue;
        expect(isValidStationSlug(slug), isTrue, reason: raw);
        final scheme = uri.scheme.toLowerCase();
        if (scheme == 'http' || scheme == 'https') {
          expect(uri.host.toLowerCase(), 'app.linefm.de', reason: raw);
        } else {
          expect(scheme, 'linefm', reason: raw);
        }
      }
    });
  });

  group('parseStationsConfig with arbitrary files', () {
    final original = File('config/stations.yaml').readAsStringSync();

    test('mutated station files never throw; accepted entries are valid', () {
      final gen = RandomInput(seed);
      for (var run = 0; run < runs; run++) {
        final text = gen.chance(0.7) ? gen.mutate(original) : gen.string();
        final result = noThrow(
          'parseStationsConfig',
          run,
          text,
          () => quietly(() => parseStationsConfig(text)),
        );
        if (result.errors.isNotEmpty) continue;
        for (final e in result.entries) {
          expect(isValidStationSlug(e.slug), isTrue, reason: text);
        }
      }
    });

    test('arbitrary bytes never throw', () {
      final gen = RandomInput(seed);
      for (var run = 0; run < runs; run++) {
        final bytes = gen.chance(0.5)
            ? utf8.encode(gen.mutate(original))
            : <int>[for (var i = gen.nextInt(64); i > 0; i--) gen.nextInt(256)];
        noThrow(
          'parseStationsConfigBytes',
          run,
          bytes,
          () => quietly(() => parseStationsConfigBytes(bytes)),
        );
      }
    });
  });

  group('Favorites files with arbitrary content', () {
    const csv = 'Station;Artist;Title;Saved\nlinefm;Artist;Song;2026-11-01\n';
    const stored =
        '[{"key":"linefm|a|b","stationSlug":"linefm","title":"b","artist":"a"}]';

    test('FavoritesImport.parse only throws FormatException', () {
      final gen = RandomInput(seed + 31);
      for (var run = 0; run < runs; run++) {
        final text = gen.chance(0.7) ? gen.mutate(csv) : gen.string();
        try {
          FavoritesImport.parse(text);
        } on FormatException {
          // Defined rejection of a foreign file.
        } on Object catch (e) {
          fail(
            'FavoritesImport.parse threw ${e.runtimeType} '
            '(seed $seed, run $run): $e\ninput: ${describe(text)}',
          );
        }
      }
    });

    test('FavoritesLogic.decode never throws and keeps keys unique', () {
      final gen = RandomInput(seed + 32);
      for (var run = 0; run < runs; run++) {
        final text = gen.chance(0.7) ? gen.mutate(stored) : gen.string();
        final list = noThrow(
          'FavoritesLogic.decode',
          run,
          text,
          () => FavoritesLogic.decode(text),
        );
        expect(list.map((f) => f.key).toSet().length, list.length);
      }
    });
  });

  group('Updater parsers with arbitrary input', () {
    test('parseChecksums never throws and only yields lowercase hashes', () {
      final gen = RandomInput(seed);
      const line =
          '0123456789abcdef0123456789ABCDEF0123456789abcdef0123456789abcdef'
          '  linefm-radio-1.0.0-windows-setup.exe';
      for (var run = 0; run < runs; run++) {
        final text = gen.chance(0.6)
            ? <String>[
                for (var i = 1 + gen.nextInt(4); i > 0; i--)
                  gen.chance(0.5) ? gen.mutate(line) : line,
              ].join(gen.chance(0.5) ? '\n' : '\r\n')
            : gen.string();
        final sums = noThrow(
          'parseChecksums',
          run,
          text,
          () => parseChecksums(text),
        );
        for (final MapEntry(:key, :value) in sums.entries) {
          expect(_hex64.hasMatch(value), isTrue, reason: text);
          expect(key, isNotEmpty, reason: text);
        }
      }
    });

    test('SemVer.tryParse never throws and round-trips what it accepts', () {
      final gen = RandomInput(seed);
      const tags = <String>['v1.2.3', '0.9.12', '1.0.0-rc.1', 'v2.0.0-beta'];
      for (var run = 0; run < runs; run++) {
        final tag = gen.chance(0.6) ? gen.mutate(gen.pick(tags)) : gen.string();
        final v = noThrow(
          'SemVer.tryParse',
          run,
          tag,
          () => SemVer.tryParse(tag),
        );
        if (v == null) continue;
        final again = SemVer.tryParse(v.toString());
        expect(again, isNotNull, reason: tag);
        expect(again!.compareTo(v), 0, reason: tag);
      }
    });
  });
}
