import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/app/stations_provider.dart';
import 'package:linefm_radio/domain/favorites/favorite_stations_logic.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';

/// Favorite stations: stations remembered via the star on the station card,
/// separate from the song favorites ([favoritesProvider]).
///
/// - Saved via the [PrefsStore] under its own key and
///   thus under the storage notice rule: without confirmation the
///   selection stays only until the app is closed, "Clear storage" empties it.
/// - Every change goes to the audio service so that Android Auto always shows
///   the "Favorite stations" folder up to date.
class FavoriteStationsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    final slugs = ref.read(prefsProvider).readFavoriteStations();
    _publish(slugs);
    return slugs;
  }

  bool isFavorite(Station station) =>
      FavoriteStationsLogic.contains(state, station);

  /// Remembers [station] or removes it again.
  void toggle(Station station) {
    state = FavoriteStationsLogic.toggle(state, station);
    _publish(state);
    ref.read(prefsProvider).writeFavoriteStations(state).ignore();
  }

  void _publish(Set<String> slugs) {
    final service = ref.read(playbackServiceProvider);
    if (service is LinefmAudioHandler) service.favoriteStationSlugs = slugs;
  }
}

final favoriteStationsProvider =
    NotifierProvider<FavoriteStationsNotifier, Set<String>>(
      FavoriteStationsNotifier.new,
    );

/// Remembered stations in the order of the station list.
final favoriteStationListProvider = Provider<List<Station>>(
  (ref) => FavoriteStationsLogic.stations(
    ref.watch(favoriteStationsProvider),
    catalog: ref.watch(stationsCatalogProvider),
  ),
);
