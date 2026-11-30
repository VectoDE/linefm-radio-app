import 'dart:convert';

import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/stations_config.dart';

/// Favorite stations: stations marked with a star on the station card.
/// Separate from the song favorites ([FavoritesLogic]) and stored under its
/// own storage key.
///
/// Only the list of slugs is stored. Stations are shown in the order of the
/// station list, so positions in the car menu and in the app stay stable
/// regardless of the order in which they were marked.
class FavoriteStationsLogic {
  const FavoriteStationsLogic._();

  /// Marks [station] or removes it if it is already marked.
  static Set<String> toggle(Set<String> slugs, Station station) {
    final next = <String>{...slugs};
    if (!next.remove(station.slug)) next.add(station.slug);
    return Set<String>.unmodifiable(next);
  }

  static bool contains(Set<String> slugs, Station station) =>
      slugs.contains(station.slug);

  /// Marked stations in the order of [catalog] (default: current station
  /// list). Slugs without a station in the list (removed or hidden) are not
  /// shown.
  static List<Station> stations(Set<String> slugs, {List<Station>? catalog}) =>
      <Station>[
        for (final s in catalog ?? stationsCatalog)
          if (slugs.contains(s.slug)) s,
      ];

  /// JSON list of slugs, known ones in station list order, then the rest.
  /// Slugs of currently hidden stations stay stored, so the star is back when
  /// the station returns.
  static String encode(Set<String> slugs) {
    final known = <String>[for (final s in stations(slugs)) s.slug];
    final rest = slugs.where((s) => !known.contains(s)).toList()..sort();
    return jsonEncode(<String>[...known, ...rest]);
  }

  /// Reads the stored value. Broken JSON, foreign structures and entries
  /// that are not a valid laut.fm slug yield no entries instead of an error.
  /// Valid slugs are kept even if the station is not in the list right now.
  static Set<String> decode(String? json) {
    if (json == null || json.trim().isEmpty) return const <String>{};
    final Object? data;
    try {
      data = jsonDecode(json);
    } on FormatException {
      return const <String>{};
    }
    if (data is! List) return const <String>{};
    return Set<String>.unmodifiable(<String>{
      for (final item in data)
        if (item is String && isValidStationSlug(item)) item,
    });
  }
}
