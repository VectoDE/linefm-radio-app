import 'dart:async';

import 'package:linefm_radio/core/clock.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/sleep_timer/sleep_timer_logic.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/services/audio/playback_service.dart';

/// Sleep timer with fade-out and "End of song" (spec 4.2 no. 9).
abstract interface class SleepTimerService {
  SleepTimerState get state;

  Stream<SleepTimerState> get states;

  Future<void> start(SleepTimerMode mode, {Track? currentTrack});

  Future<void> cancel();

  Future<void> dispose();
}

/// Is "End of song" possible? Only if the current title has a known
/// end in the future. For live broadcasts (`live: true`) laut.fm does not know
/// the length; the parser discards the placeholder `ends_at` there, the
/// title then has no end and the option stays locked.
bool sleepTimerEndOfSongAvailable(Track? track, DateTime now) {
  final end = track?.endsAt;
  return end != null && end.isAfter(now);
}

/// Real sleep timer: counts against the [Clock], fades the volume out linearly in
/// the last [SleepTimerLogic.fadeLead], stops the playback
/// and then restores the volume so that the next start
/// is not silent. After expiry the state "expired" stays
/// (end time in the past) until the user chooses again or cancels.
///
/// "End of song": [tracks] reports title changes. If the title changes, the
/// song is over (even if `ends_at` differed slightly), and playback stops;
/// if it is the same song with a new `ends_at`, the end time is corrected.
class DefaultSleepTimerService implements SleepTimerService {
  DefaultSleepTimerService({
    required this._clock,
    required this._playback,
    Stream<Track?>? tracks,
    this._tick = const Duration(seconds: 1),
  }) {
    _trackSub = tracks?.listen(_onTrack);
  }

  final Clock _clock;
  final PlaybackService _playback;
  final Duration _tick;
  final StreamController<SleepTimerState> _controller =
      StreamController<SleepTimerState>.broadcast();
  StreamSubscription<Track?>? _trackSub;

  SleepTimerState _state = SleepTimerLogic.off;
  Timer? _timer;
  Track? _startTrack;

  /// Volume before the fade-out; `null` as long as no fade is running.
  double? _baseVolume;
  bool _disposed = false;

  @override
  SleepTimerState get state => _state;

  @override
  Stream<SleepTimerState> get states => _controller.stream;

  @override
  Future<void> start(SleepTimerMode mode, {Track? currentTrack}) async {
    await _restoreVolume();
    final now = _clock.now();
    if (mode is SleepTimerEndOfSong &&
        !sleepTimerEndOfSongAvailable(currentTrack, now)) {
      // Live broadcast or song end unknown: not possible, no timer.
      _stopTicking();
      _startTrack = null;
      _emit(SleepTimerLogic.off);
      return;
    }
    _startTrack = mode is SleepTimerEndOfSong ? currentTrack : null;
    final next = SleepTimerLogic.start(mode, now, currentTrack: currentTrack);
    _emit(next);
    if (next.isActive) {
      _startTicking();
    } else {
      _stopTicking();
    }
  }

  @override
  Future<void> cancel() async {
    _stopTicking();
    _startTrack = null;
    await _restoreVolume();
    _emit(SleepTimerLogic.cancel());
  }

  /// One time step: check expiry, otherwise fade out. Public so that
  /// tests can trigger single steps without a real clock.
  Future<void> tick() async {
    if (_disposed || !_state.isActive) return;
    final now = _clock.now();
    if (_state.endsAt == null) return;
    if (SleepTimerLogic.isExpired(_state, now)) {
      await _expire();
      return;
    }
    final factor = SleepTimerLogic.fadeFactor(_state, now);
    if (factor < 1) {
      final base = _baseVolume ??= _playback.state.volume;
      await _playback.setVolume(base * factor);
    }
  }

  Future<void> _expire() async {
    _stopTicking();
    _startTrack = null;
    final status = _playback.state.status;
    if (status != PlayerStatus.idle) {
      await _playback.stopPlayback();
    }
    await _restoreVolume();
    // State stays "expired" (end time reached), the UI shows that.
    _emit(_state);
  }

  void _onTrack(Track? track) {
    // Only with a running timer: after expiry or cancel the title change
    // is meaningless (otherwise a later start would wrongly stop again).
    if (_disposed || _timer == null || _state.mode is! SleepTimerEndOfSong) {
      return;
    }
    final started = _startTrack;
    if (started == null || track == null) return;
    final sameSong =
        track.artist == started.artist && track.title == started.title;
    if (!sameSong) {
      // Title change: the song is over.
      _state = _state.copyWith(endsAt: _clock.now());
      unawaited(tick());
      return;
    }
    final end = track.endsAt;
    if (end != null && end != _state.endsAt && end.isAfter(_clock.now())) {
      _emit(_state.copyWith(endsAt: end));
    }
  }

  void _startTicking() {
    _timer?.cancel();
    _timer = Timer.periodic(_tick, (_) => unawaited(tick()));
  }

  void _stopTicking() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _restoreVolume() async {
    final base = _baseVolume;
    if (base == null) return;
    _baseVolume = null;
    await _playback.setVolume(base);
  }

  void _emit(SleepTimerState next) {
    _state = next;
    if (!_controller.isClosed) _controller.add(next);
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _stopTicking();
    await _trackSub?.cancel();
    await _controller.close();
  }
}
