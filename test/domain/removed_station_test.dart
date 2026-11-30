import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/favorites/favorite_stations_logic.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/platform/deep_links.dart';

/// Removed stations: favorites, alarms and deep links pointing to a
/// station that is no longer in the list cause no error.
void main() {
  late List<Station> original;

  setUp(() {
    original = List.of(stationsCatalog);
    // Take "fobfm" out of the list, as if the operator had removed it.
    setStationsForTest(<Station>[
      for (final s in stationsCatalog)
        if (s.slug != 'fobfm') s,
    ]);
    DeepLinks.resetForTest();
  });

  tearDown(() => setStationsForTest(original));

  test('favorite stays saved but is not shown', () {
    final slugs = FavoriteStationsLogic.decode('["linefm","fobfm"]');
    expect(slugs, containsAll(<String>['linefm', 'fobfm']));
    expect(FavoriteStationsLogic.stations(slugs).map((s) => s.slug), <String>[
      'linefm',
    ]);
    expect(FavoriteStationsLogic.encode(slugs), '["linefm","fobfm"]');
  });

  test('broken entries in storage drop out', () {
    expect(FavoriteStationsLogic.decode('["../x", 3, "linefm"]'), <String>{
      'linefm',
    });
    expect(FavoriteStationsLogic.decode('kein json'), isEmpty);
  });

  test('alarm on a removed station wakes with the first station', () {
    expect(alarmStationFor('fobfm').slug, stationsCatalog.first.slug);
    expect(alarmStationFor('linefmrap').slug, 'linefmrap');
  });

  test('deep link to a removed station: notice instead of playback', () async {
    final played = <Uri>[];
    final unavailable = <String>[];
    final a = DeepLinks.stream.listen(played.add);
    final b = DeepLinks.unavailable.listen(unavailable.add);
    DeepLinks.dispatch(Uri.parse('linefm://play?station=fobfm'));
    DeepLinks.dispatch(Uri.parse('linefm://play?station=..%2Fetc'));
    await Future<void>.delayed(Duration.zero);
    expect(played, isEmpty);
    expect(unavailable, <String>['fobfm']);
    await a.cancel();
    await b.cancel();
  });

  test('placeholder for saved songs of a removed station', () {
    final s = unknownStation('fobfm');
    expect(s.displayName, 'fobfm');
    expect(stationBySlug('fobfm'), isNull);
  });
}
