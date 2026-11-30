import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/favorite.dart';
import 'package:linefm_radio/domain/favorites/favorites_logic.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/track.dart';

/// Builds the favorite for a title of a station (timestamp from the
/// injected clock, cover fallback to the station logo like the web app).
Favorite favoriteForTrack(WidgetRef ref, Station station, Track track) =>
    FavoritesLogic.fromTrack(
      stationSlug: station.slug,
      track: track,
      savedAt: ref.read(clockProvider).now(),
      stationLogoUrl: station.logoUrl,
    );

/// Remembers the title or removes it again (heart) and reports
/// `favorite_add` or `favorite_remove` (spec 2.3, no personal data).
void toggleFavoriteWithTelemetry(WidgetRef ref, Favorite favorite) {
  final wasFavorite = FavoritesLogic.contains(
    ref.read(favoritesProvider),
    favorite.key,
  );
  ref.read(favoritesProvider.notifier).toggle(favorite);
  unawaited(
    ref
        .read(telemetryProvider)
        .event(wasFavorite ? 'favorite_remove' : 'favorite_add'),
  );
}

/// Removes a favorite (trash can) and reports `favorite_remove`.
void removeFavoriteWithTelemetry(WidgetRef ref, Favorite favorite) {
  ref.read(favoritesProvider.notifier).remove(favorite.key);
  unawaited(ref.read(telemetryProvider).event('favorite_remove'));
}
