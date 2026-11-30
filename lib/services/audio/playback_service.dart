import 'dart:async';

import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/track.dart';

/// Contract between app logic and audio service. LinefmAudioHandler
/// implements it; tests use a double from test/support.
abstract interface class PlaybackService {
  PlayerUiState get state;

  Stream<PlayerUiState> get stateStream;

  /// Sets the source, connects and plays.
  Future<void> playStation(Station station);

  /// Live radio: stop instead of pause, releases the stream.
  Future<void> stopPlayback();

  /// 0.1 to 1.0 (player level).
  Future<void> setVolume(double volume);

  /// Updates notification, lock screen, Android Auto.
  Future<void> updateNowPlaying(Station station, Track? track);

  Future<void> dispose();
}
