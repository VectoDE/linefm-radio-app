import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/favorites/favorite_stations_logic.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';

void main() {
  final main = stationBySlug('linefm')!;
  final lofi = stationBySlug('linefmlofi')!;
  final fob = stationBySlug('fobfm')!;

  group('FavoriteStationsLogic', () {
    test('toggle remembers and removes', () {
      var slugs = const <String>{};
      slugs = FavoriteStationsLogic.toggle(slugs, lofi);
      expect(slugs, <String>{'linefmlofi'});
      expect(FavoriteStationsLogic.contains(slugs, lofi), isTrue);
      slugs = FavoriteStationsLogic.toggle(slugs, main);
      expect(slugs, <String>{'linefmlofi', 'linefm'});
      slugs = FavoriteStationsLogic.toggle(slugs, lofi);
      expect(slugs, <String>{'linefm'});
      expect(FavoriteStationsLogic.contains(slugs, lofi), isFalse);
    });

    test('toggle does not change the input', () {
      final before = <String>{'linefm'};
      FavoriteStationsLogic.toggle(before, fob);
      expect(before, <String>{'linefm'});
    });

    test('stations in station list order, no matter how remembered', () {
      final slugs = <String>{'fobfm', 'linefmlofi', 'linefm'};
      expect(FavoriteStationsLogic.stations(slugs), <Object>[main, lofi, fob]);
    });

    test('unknown slugs drop out', () {
      expect(
        FavoriteStationsLogic.stations(<String>{'gibtsnicht', 'fobfm'}),
        <Object>[fob],
      );
    });

    test('encode/decode: round trip in station list order', () {
      final json = FavoriteStationsLogic.encode(<String>{'fobfm', 'linefm'});
      expect(json, '["linefm","fobfm"]');
      expect(FavoriteStationsLogic.decode(json), <String>{'linefm', 'fobfm'});
    });

    test('decode is tolerant', () {
      expect(FavoriteStationsLogic.decode(null), isEmpty);
      expect(FavoriteStationsLogic.decode(''), isEmpty);
      expect(FavoriteStationsLogic.decode('{kaputt'), isEmpty);
      expect(FavoriteStationsLogic.decode('{"a":1}'), isEmpty);
      expect(
        FavoriteStationsLogic.decode('["linefm", 3, null, "weg", "../x"]'),
        // "weg" is a valid abbreviation and stays saved (the station
        // may only be hidden); invalid ones drop out.
        <String>{'linefm', 'weg'},
      );
    });

    test('separate from song favorites: own data type without song key', () {
      // Song favorites have the form station:artist:title, station favorites
      // are plain slugs. A song key is not read as a station.
      expect(
        FavoriteStationsLogic.decode('["linefm:daft punk:one more time"]'),
        isEmpty,
      );
    });
  });
}
