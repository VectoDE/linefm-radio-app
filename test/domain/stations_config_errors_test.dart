import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/stations_config.dart';

/// Error paths of the station list validator that the happy-path tests do
/// not reach.
void main() {
  String entry({String name = 'Sender', String extra = ''}) =>
      '  - kuerzel: abc\n'
      '    name: $name\n'
      '    farbe: "#112233"\n'
      '    logo: "https://cdn.linefm.de/images/icons/abc.png"\n'
      '$extra';

  String file(String body) => 'schemaVersion: 1\nsender:\n$body';

  List<String> messages(String text) => <String>[
    for (final e in parseStationsConfig(text).errors) e.message,
  ];

  test('"sender" that is not a list is rejected with its line', () {
    final r = parseStationsConfig('schemaVersion: 1\nsender: text\n');
    expect(r.ok, isFalse);
    expect(r.errors.single.message, contains('must be a list'));
    expect(r.entries, isEmpty);
  });

  test('missing "sender" list is reported', () {
    final r = parseStationsConfig('schemaVersion: 1\n');
    expect(r.errors.map((e) => e.message), contains(contains('missing')));
  });

  test('too many stations are rejected', () {
    final body = StringBuffer();
    for (var i = 0; i <= stationsConfigMaxStations; i++) {
      body.write(
        '  - kuerzel: s${String.fromCharCodes(<int>[97 + i % 26, 97 + i ~/ 26])}\n'
        '    name: N$i\n'
        '    farbe: "#112233"\n'
        '    logo: "https://cdn.linefm.de/images/icons/x.png"\n',
      );
    }
    final r = parseStationsConfig(file(body.toString()));
    expect(r.ok, isFalse);
    expect(
      r.errors.map((e) => e.message),
      contains(contains('at most $stationsConfigMaxStations')),
    );
  });

  test('empty name is reported', () {
    expect(
      messages(file(entry(name: '" "'))),
      contains(contains('"name" is empty')),
    );
  });

  test('too long name is reported', () {
    final long = 'a' * (stationNameMaxLength + 1);
    expect(messages(file(entry(name: long))), contains(contains('too long')));
  });

  test('logoDatei must be text', () {
    expect(
      messages(file(entry(extra: '    logoDatei: 5\n'))),
      contains(contains('"logoDatei" must be in quotation marks')),
    );
  });

  test('empty logoDatei means no bundled logo', () {
    final r = parseStationsConfig(file(entry(extra: '    logoDatei: ""\n')));
    expect(r.ok, isTrue);
    expect(r.entries.single.logoAsset, isNull);
  });

  test('aktiv must be a boolean', () {
    expect(
      messages(file(entry(extra: '    aktiv: "ja"\n'))),
      contains(contains('"aktiv" may only be true')),
    );
  });

  test('non-text field names are rejected', () {
    final r = parseStationsConfig('schemaVersion: 1\n5: x\nsender: []\n');
    expect(r.ok, isFalse);
    expect(r.errors.first.message, contains('Field names must be text'));
  });

  test('installBundledStations refuses an invalid result', () {
    final bad = parseStationsConfig('schemaVersion: 2\n');
    expect(() => installBundledStations(bad), throwsStateError);
  });

  test('stations are equal by slug and print their slug', () {
    const a = Station(
      slug: 'x',
      displayName: 'A',
      color: Color(0xFF000000),
      logoUrl: 'https://cdn.linefm.de/a.png',
    );
    const b = Station(
      slug: 'x',
      displayName: 'B',
      color: Color(0xFFFFFFFF),
      logoUrl: 'https://cdn.linefm.de/b.png',
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a.toString(), 'Station(x)');
    expect(a == Object(), isFalse);
  });
}
