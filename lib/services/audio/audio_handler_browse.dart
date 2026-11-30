part of 'audio_handler.dart';

/// Browse tree notifications and recent-station bookkeeping.
extension _AudioHandlerBrowse on LinefmAudioHandler {
  /// Remembered title of the station, but only as long as it is still
  /// running according to `endsAt`. An expired title (e.g. switch via media key to a
  /// station not chosen for a long time) is not shown; the app reports the
  /// current one afterwards.
  Track? _knownTrack(Station station) {
    final track = _tracks[station.slug];
    final endsAt = track?.endsAt;
    if (endsAt != null && endsAt.isBefore(DateTime.now())) return null;
    return track;
  }

  void _setRecent(Station station) {
    if (_recent == station) return;
    _recent = station;
    _notifyBrowseChanged(BrowseTree.recentId);
  }

  /// Tells Android Auto via [subscribeToChildren] that a folder
  /// has changed; audio_service then calls `notifyChildrenChanged`.
  void _notifyBrowseChanged(String parentMediaId) {
    final subject = _childrenSubjects[parentMediaId];
    if (subject != null && !subject.isClosed) {
      subject.add(const <String, dynamic>{});
    }
  }
}

/// PlaybackStateCompat.PLAYBACK_POSITION_UNKNOWN (-1 ms).
const Duration kUnknownPlaybackPosition = Duration(milliseconds: -1);

/// Mapping onto the audio_service state (notification, lock screen,
/// Android Auto, media session, MPRIS).
///
/// Live radio has no duration and no progress. The speed is 0 everywhere, so
/// no platform extrapolates an elapsed time. On Android the position is
/// reported as unknown ([kUnknownPlaybackPosition]), which hides the time bar
/// in the notification, the lock screen and Android Auto. Other platforms get
/// a zero position, because a negative one is not valid there.
PlaybackState _playbackStateFor(
  PlayerStatus status, {
  String? errorMessage,
  bool? android,
}) {
  final onAndroid =
      android ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);
  final active =
      status == PlayerStatus.playing ||
      status == PlayerStatus.connecting ||
      status == PlayerStatus.reconnecting;
  final processing = switch (status) {
    PlayerStatus.idle => AudioProcessingState.idle,
    PlayerStatus.connecting => AudioProcessingState.loading,
    PlayerStatus.reconnecting => AudioProcessingState.buffering,
    PlayerStatus.playing => AudioProcessingState.ready,
    PlayerStatus.error => AudioProcessingState.error,
  };
  return PlaybackState(
    controls: <MediaControl>[
      MediaControl.skipToPrevious,
      if (active) MediaControl.stop else MediaControl.play,
      MediaControl.skipToNext,
    ],
    systemActions: const <MediaAction>{
      MediaAction.playFromMediaId,
      MediaAction.playFromSearch,
      MediaAction.skipToNext,
      MediaAction.skipToPrevious,
      MediaAction.stop,
      MediaAction.playPause,
    },
    androidCompactActionIndices: const <int>[0, 1, 2],
    processingState: processing,
    playing: active,
    updatePosition: onAndroid ? kUnknownPlaybackPosition : Duration.zero,
    speed: 0,
    errorMessage: status == PlayerStatus.error ? errorMessage : null,
  );
}

bool _sameStations(List<Station> a, List<Station> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
