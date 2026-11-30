import 'dart:convert';

import 'package:linefm_radio/domain/favorite.dart';
import 'package:linefm_radio/domain/track.dart';

/// Platform-neutral favorites logic. Behaviour of the web app: new favorites
/// go first (`unshift`), marking again removes the entry.
class FavoritesLogic {
  const FavoritesLogic._();

  static String keyFor({
    required String stationSlug,
    required String artist,
    required String title,
  }) => '$stationSlug:${artist.toLowerCase()}:${title.toLowerCase()}';

  /// Builds a favorite for the current track of a station.
  /// Cover fallback like the web app: track cover, otherwise station logo.
  static Favorite fromTrack({
    required String stationSlug,
    required Track track,
    required DateTime savedAt,
    String? stationLogoUrl,
  }) => Favorite(
    key: keyFor(
      stationSlug: stationSlug,
      artist: track.artist,
      title: track.title,
    ),
    stationSlug: stationSlug,
    title: track.title,
    artist: track.artist,
    artworkUrl: track.artworkUrl ?? stationLogoUrl,
    stationLogoUrl: stationLogoUrl,
    savedAt: savedAt,
  );

  static bool contains(List<Favorite> list, String key) =>
      list.any((f) => f.key == key);

  /// New favorites go first (like unshift in the web app).
  static List<Favorite> toggle(List<Favorite> list, Favorite item) {
    if (contains(list, item.key)) return remove(list, item.key);
    return <Favorite>[item, ...list];
  }

  static List<Favorite> remove(List<Favorite> list, String key) =>
      list.where((f) => f.key != key).toList();

  /// Serializes for storage (JSON list).
  static String encode(List<Favorite> list) =>
      jsonEncode(list.map((f) => f.toJson()).toList());

  /// Reads JSON from storage or from the web app (`linefm-favorites`).
  /// Broken JSON or foreign structures yield an empty list, single unreadable
  /// entries are skipped. Duplicate keys: the first (newest) one stays.
  static List<Favorite> decode(String? json) {
    if (json == null || json.trim().isEmpty) return <Favorite>[];
    final Object? data;
    try {
      data = jsonDecode(json);
    } on FormatException {
      return <Favorite>[];
    }
    if (data is! List) return <Favorite>[];
    final seen = <String>{};
    final result = <Favorite>[];
    for (final item in data) {
      final favorite = Favorite.tryFromJson(item);
      if (favorite != null && seen.add(favorite.key)) result.add(favorite);
    }
    return result;
  }
}
