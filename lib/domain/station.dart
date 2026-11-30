import 'dart:ui' show Color;

/// A station. The list comes from config/stations.yaml,
/// see `stationsCatalog`.
class Station {
  const Station({
    required this.slug,
    required this.displayName,
    required this.color,
    required this.logoUrl,
    this.logoAsset,
  });

  /// Slug at laut.fm and at the same time the stable identifier: favorites,
  /// alarms, "last listened", deep links and the car menu store only the
  /// slug.
  final String slug;
  final String displayName;
  final Color color;

  /// Logo on the network (car menu, cast, notification, station list for
  /// stations without a bundled logo).
  final String logoUrl;

  /// Bundled logo; null for stations that were only loaded later.
  final String? logoAsset;

  /// Stable identifier, equal to the slug. Earlier versions carried running
  /// numbers, but only the slug was ever stored.
  String get id => slug;

  /// Stream address derived from the slug (not freely configurable).
  String get fallbackStreamUrl => 'https://stream.laut.fm/$slug';

  /// Same details (for comparing two station lists).
  bool sameAs(Station other) =>
      other.slug == slug &&
      other.displayName == displayName &&
      other.color == color &&
      other.logoUrl == logoUrl &&
      other.logoAsset == logoAsset;

  /// Stations are equal when the slug matches, even if a reloaded list
  /// changed the name or color.
  @override
  bool operator ==(Object other) => other is Station && other.slug == slug;

  @override
  int get hashCode => slug.hashCode;

  @override
  String toString() => 'Station($slug)';
}
