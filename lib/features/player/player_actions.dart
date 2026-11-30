import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/favorites/favorites_logic.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';

// Listening duration classes belong to the telemetry in the PlayerController.
export 'package:linefm_radio/app/player_controller.dart' show secondsBucket;

/// The station before or after [current] in the catalogue, wrapping around (swipe gesture and
/// keyboard in the player).
Station neighborStation(Station current, int delta) {
  final index = stationsCatalog.indexOf(current);
  // Dart never returns a negative modulo for a positive divisor.
  return stationsCatalog[((index < 0 ? 0 : index) + delta) %
      stationsCatalog.length];
}

/// Actions of the player screen: calls the [PlayerController] and the services
/// and reports the telemetry events from spec 2.3 (`shuffle`,
/// `favorite_add`, `favorite_remove`, `share_song`). `play`, `stop` and
/// `error_stream` are reported by the PlayerController in one place.
///
/// The events carry only the station id and coarse classes, never title,
/// artist or device data. Without consent the hub discards them.
class PlayerActions {
  PlayerActions(this._ref);

  final Ref _ref;

  void _event(String name, [Map<String, Object> props = const {}]) {
    _ref.read(telemetryProvider).event(name, props).ignore();
  }

  /// Play/stop button.
  Future<void> togglePlayback() =>
      _ref.read(playerControllerProvider).togglePlayback();

  /// Play a random other station (web app behaviour).
  Future<void> shuffle() async {
    _event('shuffle');
    await _ref.read(playerControllerProvider).shuffleStation();
  }

  /// Next (+1) or previous (-1) station. If playback is running or
  /// currently connecting, the new station is played, otherwise it is only
  /// selected.
  Future<void> stepStation(int delta) async {
    final controller = _ref.read(playerControllerProvider);
    final next = neighborStation(_ref.read(activeStationProvider), delta);
    final state = _ref.read(playbackServiceProvider).state;
    if (state.isPlaying || state.isBusy) {
      await controller.startStation(next);
    } else {
      await controller.selectStation(next);
    }
  }

  /// Repeats the start after an error.
  Future<void> retry() => _ref
      .read(playerControllerProvider)
      .startStation(_ref.read(activeStationProvider));

  /// Heart: save the song or remove it again.
  void toggleFavorite(Station station, Track track) {
    final favorite = FavoritesLogic.fromTrack(
      stationSlug: station.slug,
      track: track,
      savedAt: _ref.read(clockProvider).now(),
      stationLogoUrl: station.logoUrl,
    );
    final saved = FavoritesLogic.contains(
      _ref.read(favoritesProvider),
      favorite.key,
    );
    _ref.read(favoritesProvider.notifier).toggle(favorite);
    _event(saved ? 'favorite_remove' : 'favorite_add');
  }

  Future<void> shareSong(Station station, Track track) {
    _event('share_song');
    return _ref.read(shareServiceProvider).shareSong(station, track);
  }

  Future<void> openUrl(Uri uri) => _ref.read(shareServiceProvider).openUrl(uri);

  /// Apple Music link of the current title (from the iTunes hit), otherwise
  /// `null`.
  Future<Uri?> appleMusicUri(Track track) async {
    final result = await _ref
        .read(artworkProvider)
        .lookup(track, priority: true);
    final url = result?.trackViewUrl;
    return url == null ? null : Uri.tryParse(url);
  }
}

final playerActionsProvider = Provider<PlayerActions>(PlayerActions.new);
