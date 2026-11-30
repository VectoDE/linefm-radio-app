import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/services/share/share_links.dart';
import 'package:linefm_radio/ui/theme/breakpoints.dart';
import 'package:material_ui/material_ui.dart';

/// Shares text via the `ShareService` (share menu, otherwise clipboard).
/// Overridable for tests.
final stationShareFnProvider = Provider<Future<void> Function(String text)>(
  (ref) =>
      (text) => ref.read(shareServiceProvider).shareText(text),
);

/// Link to a station (web app or deep link, spec 2.2).
String stationShareUrl(String webBaseUrl, Station station) {
  return ShareLinks.stationUrl(webBaseUrl, station);
}

/// Actions of the station list and the mini player.
extension StationActions on WidgetRef {
  /// Card tapped: select station, open player, play. If the
  /// station is already playing (or connecting), only the player is opened.
  /// In the wide layout the player is always visible, so there is no
  /// navigation.
  Future<void> openStation(BuildContext context, Station station) async {
    final state = read(playerStateProvider).value ?? const PlayerUiState();
    final alreadyPlaying =
        read(activeStationProvider) == station &&
        (state.isPlaying || state.isBusy);
    if (WindowClass.of(context) != WindowClass.expanded) {
      read(navigationProvider.notifier).go(AppScreen.player);
    }
    if (alreadyPlaying) return;
    // The PlayerController reports play/stop telemetry (one place).
    await read(playerControllerProvider).startStation(station);
  }

  /// Play/stop in the mini player.
  Future<void> toggleActiveStation() =>
      read(playerControllerProvider).togglePlayback();
}
