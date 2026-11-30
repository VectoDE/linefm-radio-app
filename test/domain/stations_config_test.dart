import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/stations_config.dart';

/// Check of the station list: the real file, adding,
/// removing, reordering and typical typos.
void main() {
  Map<String, Object?> stationEntry(
    String slug, {
    Map<String, Object?>? extra,
  }) => <String, Object?>{
    'kuerzel': slug,
    'name': 'Sender $slug',
    'farbe': '#112233',
    'logo': 'https://cdn.linefm.de/images/icons/$slug.png',
    ...?extra,
  };

  String file(List<Map<String, Object?>> list, {Object? version = 1}) =>
      const JsonEncoder.withIndent(
        '  ',
      ).convert(<String, Object?>{'schemaVersion': ?version, 'sender': list});

  StationsConfigResult parse(String text) => parseStationsConfig(text);

  List<String> slugs(StationsConfigResult r) => <String>[
    for (final e in r.active) e.slug,
  ];

  group('real files', () {
    test('config/stations.yaml is valid', () {
      final r = parseStationsConfigBytes(
        File('config/stations.yaml').readAsBytesSync(),
      );
      expect(r.errors, isEmpty);
      expect(r.active, isNotEmpty);
      for (final e in r.entries) {
        if (e.logoAsset != null) {
          expect(File(e.logoAsset!).existsSync(), isTrue, reason: e.logoAsset);
        }
      }
    });

    test('test version contains the six stations', () {
      final r = parse(
        File('test/fixtures/stations/stations_6.json').readAsStringSync(),
      );
      expect(r.ok, isTrue);
      expect(slugs(r), <String>[
        'linefm',
        'linefmrap',
        'linefmgaming',
        'linefmlofi',
        'radio3fm',
        'fobfm',
      ]);
    });
  });

  group('maintaining the list', () {
    final base = <Map<String, Object?>>[
      stationEntry('a'),
      stationEntry('b'),
      stationEntry('c'),
    ];

    test('adding appends the station', () {
      final r = parse(
        file(<Map<String, Object?>>[...base, stationEntry('neu')]),
      );
      expect(r.ok, isTrue);
      expect(slugs(r), <String>['a', 'b', 'c', 'neu']);
      expect(r.active.last.logoAsset, isNull);
    });

    test('removing takes the station out', () {
      final r = parse(file(<Map<String, Object?>>[base[0], base[2]]));
      expect(slugs(r), <String>['a', 'c']);
    });

    test('reordering adopts the file order', () {
      final r = parse(file(<Map<String, Object?>>[base[2], base[0], base[1]]));
      expect(slugs(r), <String>['c', 'a', 'b']);
    });

    test('hidden stations do not appear in the display', () {
      final r = parse(
        file(<Map<String, Object?>>[
          base[0],
          stationEntry('b', extra: <String, Object?>{'aktiv': false}),
        ]),
      );
      expect(r.ok, isTrue);
      expect(r.entries.length, 2);
      expect(slugs(r), <String>['a']);
    });

    test('color is read as an opaque ARGB value', () {
      final r = parse(file(<Map<String, Object?>>[stationEntry('a')]));
      expect(r.active.single.color, 0xFF112233);
    });
  });

  group('errors are reported clearly', () {
    void expectError(String text) {
      final r = parse(text);
      expect(r.ok, isFalse);
      expect(r.errors, isNotEmpty);
    }

    test('broken JSON names the line', () {
      final r = parse(
        '{\n  "schemaVersion": 1,\n  "sender": [\n    {,\n  ]\n}',
      );
      expect(r.ok, isFalse);
      expect(r.errors.first.line, isNotNull);
    });

    test('missing or wrong schemaVersion', () {
      expectError(
        file(<Map<String, Object?>>[stationEntry('a')], version: null),
      );
      expectError(file(<Map<String, Object?>>[stationEntry('a')], version: 2));
    });

    test('empty list and only hidden stations', () {
      expectError(file(<Map<String, Object?>>[]));
      expectError(
        file(<Map<String, Object?>>[
          stationEntry('a', extra: <String, Object?>{'aktiv': false}),
        ]),
      );
    });

    test('invalid or duplicate abbreviation', () {
      expectError(file(<Map<String, Object?>>[stationEntry('Gross')]));
      expectError(file(<Map<String, Object?>>[stationEntry('a/../b')]));
      expectError(
        file(<Map<String, Object?>>[stationEntry('a'), stationEntry('a')]),
      );
    });

    test('color in the wrong format', () {
      expectError(
        file(<Map<String, Object?>>[
          stationEntry('a', extra: <String, Object?>{'farbe': 'rot'}),
        ]),
      );
    });

    test('logo only via https from allowed hosts', () {
      for (final url in <String>[
        'http://cdn.linefm.de/x.png',
        'https://evil.example/x.png',
        'https://user@cdn.linefm.de/x.png',
        'https://cdn.linefm.de.evil.example/x.png',
        'javascript:alert(1)',
      ]) {
        final r = parse(
          file(<Map<String, Object?>>[
            stationEntry('a', extra: <String, Object?>{'logo': url}),
          ]),
        );
        expect(r.ok, isFalse, reason: url);
      }
      expect(logoUrlProblem('https://assets.laut.fm/x.png'), isNull);
    });

    test('logoFile only under assets/images/stations/', () {
      expectError(
        file(<Map<String, Object?>>[
          stationEntry(
            'a',
            extra: <String, Object?>{'logoDatei': '../../etc/passwd'},
          ),
        ]),
      );
    });

    test('control characters are removed, empty names reported', () {
      final r = parse(
        file(<Map<String, Object?>>[
          stationEntry(
            'a',
            extra: <String, Object?>{'name': 'A\u202Eb\u0007c'},
          ),
        ]),
      );
      expect(r.ok, isTrue);
      expect(r.active.single.name, 'A b c');
      expectError(
        file(<Map<String, Object?>>[
          stationEntry('a', extra: <String, Object?>{'name': '  '}),
        ]),
      );
    });

    test('unknown field (typo) is reported', () {
      final r = parse(
        file(<Map<String, Object?>>[
          stationEntry('a', extra: <String, Object?>{'nmae': 'x'}),
        ]),
      );
      expect(r.ok, isFalse);
      expect(r.errors.join(' '), contains('Did you mean "name"?'));
      expectError(
        file(<Map<String, Object?>>[stationEntry('a')])
            .replaceFirst('"schemaVersion"', '"streams": [], "schemaVersion"'),
      );
    });

    test('file over the size limit', () {
      final big = List<int>.filled(stationsConfigMaxBytes + 1, 0x20);
      expect(parseStationsConfigBytes(big).ok, isFalse);
    });

    test('not UTF-8', () {
      expect(parseStationsConfigBytes(<int>[0xFF, 0xFE, 0x00]).ok, isFalse);
    });

    test('too many stations', () {
      expectError(
        file(<Map<String, Object?>>[
          for (var i = 0; i <= stationsConfigMaxStations; i++)
            stationEntry('s$i'),
        ]),
      );
    });
  });

  test('reloaded version: unknown logoFile drops out', () {
    final r = parseStationsConfig(
      file(<Map<String, Object?>>[
        stationEntry(
          'a',
          extra: <String, Object?>{
            'logoDatei': 'assets/images/stations/neu.png',
          },
        ),
      ]),
      knownLogoAssets: const <String>{},
    );
    expect(r.ok, isTrue);
    expect(r.active.single.logoAsset, isNull);
  });

  group('YAML', () {
    test('comments and quotation marks', () {
      final r = parseStationsConfig(
        [
          '# Kopf',
          'schemaVersion: 1 # Fassung',
          'sender:',
          '  # erster Sender',
          '  - kuerzel: abc',
          '    name: "A B"',
          '    farbe: "#AABBCC"',
          '    logo: https://cdn.linefm.de/x.png',
          '    aktiv: true',
        ].join(String.fromCharCode(10)),
      );
      expect(r.errors, isEmpty);
      expect(r.active.single.name, 'A B');
    });

    test('color without quotation marks becomes a comment and is reported', () {
      final r = parseStationsConfig(
        [
          'schemaVersion: 1',
          'sender:',
          '  - kuerzel: abc',
          '    name: A',
          '    farbe: #AABBCC',
          '    logo: https://cdn.linefm.de/x.png',
        ].join(String.fromCharCode(10)),
      );
      expect(r.ok, isFalse);
      expect(r.errors.first.line, 5);
    });

    test('tabs or broken indentation name a line', () {
      final r = parseStationsConfig(
        <String>[
          'schemaVersion: 1',
          'sender:',
          '${String.fromCharCode(9)}- kuerzel: a',
        ].join(String.fromCharCode(10)),
      );
      expect(r.ok, isFalse);
      expect(r.errors.first.line, isNotNull);
    });

    test('inflated aliases are rejected', () {
      final b = StringBuffer('a: &a ["x","x","x","x","x","x","x","x","x"]');
      final nl = String.fromCharCode(10);
      for (var i = 0; i < 8; i++) {
        final prev = String.fromCharCode(97 + i);
        final next = String.fromCharCode(98 + i);
        b.write('$nl$next: &$next [*$prev,*$prev,*$prev,*$prev,*$prev,*$prev]');
      }
      b.write('${nl}schemaVersion: 1${nl}sender: *i');
      final r = parseStationsConfig(b.toString());
      expect(r.ok, isFalse);
    });
  });
}
