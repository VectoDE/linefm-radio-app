import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:just_audio/just_audio.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/logging.dart';

/// Simplified view of the player state for live radio.
enum RadioSignal {
  /// No stream loaded (after stop).
  idle,

  /// Connecting or buffering.
  buffering,

  /// Sound is playing.
  playing,

  /// Stream was ended by the server (for live radio = connection lost).
  ended,

  /// Error while loading or during playback.
  error,
}

/// Thin wrapper around the actual player so that the audio handler
/// stays testable without platform channels.
abstract interface class RadioPlayer {
  Stream<RadioSignal> get signals;

  /// Ticks whenever audio is actually played out (the playback position
  /// moves forward). Backends that cannot report this never tick; the stall
  /// watchdog then relies on [signals] alone.
  Stream<void> get progress;

  /// Loads [url] without starting playback. Throws on load errors.
  ///
  /// Loading and starting are separate so the handler can check,
  /// after the (possibly slow) load, that this station is still the one the
  /// user wants before any sound starts.
  Future<void> load(Uri url);

  /// Starts playback of the loaded stream. Returns without waiting for the
  /// end of playback.
  Future<void> play();

  /// Releases the stream (live radio: stop instead of pause).
  Future<void> stop();

  /// 0.0 to 1.0 at player level.
  Future<void> setVolume(double volume);

  Future<void> dispose();
}

/// [RadioPlayer] based on just_audio. On Windows/Linux
/// just_audio_media_kit takes over automatically (see audio_backend.dart).
/// Level handed to the player: 0 to 1, and always 0 while [muted] (on in
/// screenshot builds, so captures never play the stream out loud).
@visibleForTesting
double playerVolume(double volume, {bool muted = kScreenshotMode}) =>
    muted ? 0 : volume.clamp(0.0, 1.0);

class JustAudioRadioPlayer implements RadioPlayer {
  /// [muted] keeps the player silent (screenshot builds); the tests set it.
  JustAudioRadioPlayer({AudioPlayer? player, this._muted = kScreenshotMode})
    : _player =
          player ??
          AudioPlayer(
            // Interruptions (calls, announcements) are handled by the handler itself,
            // because live radio has to reconnect after a pause.
            handleInterruptions: false,
          ) {
    _stateSub = _player.playerStateStream.listen(
      _onState,
      onError: (Object _) => _emit(RadioSignal.error),
    );
    _eventSub = _player.playbackEventStream.listen(
      (_) {},
      onError: (Object e) {
        logInfo('Player error: $e');
        _emit(RadioSignal.error);
      },
    );
    // Track changes in the log, to line them up with drops and stalls.
    _icySub = _player.icyMetadataStream.listen((m) {
      final title = m?.info?.title;
      if (title != null) logInfo('Stream track change');
    });
    _positionSub = _player.positionStream.listen(_onPosition);
  }

  final AudioPlayer _player;
  final bool _muted;
  final StreamController<RadioSignal> _signals =
      StreamController<RadioSignal>.broadcast();
  late final StreamSubscription<PlayerState> _stateSub;
  late final StreamSubscription<PlaybackEvent> _eventSub;
  late final StreamSubscription<Duration> _positionSub;
  late final StreamSubscription<IcyMetadata?> _icySub;
  final StreamController<void> _progress = StreamController<void>.broadcast();
  RadioSignal? _last;
  Duration _lastPosition = Duration.zero;

  @override
  Stream<RadioSignal> get signals => _signals.stream;

  @override
  Stream<void> get progress => _progress.stream;

  void _onPosition(Duration position) {
    final advanced = position > _lastPosition;
    // Backends reset the position at a stream discontinuity (media_kit sets
    // it to zero on every completed event). Take it as the new baseline,
    // otherwise no tick would come until the old maximum is passed again.
    _lastPosition = position;
    if (advanced) _tick();
  }

  void _tick() {
    if (!_progress.isClosed) _progress.add(null);
  }

  void _emit(RadioSignal signal) {
    // Always report errors, otherwise only changes.
    if (signal == _last && signal != RadioSignal.error) return;
    _last = signal;
    logInfo('Player signal: ${signal.name}');
    if (!_signals.isClosed) _signals.add(signal);
  }

  void _onState(PlayerState state) {
    switch (state.processingState) {
      case ProcessingState.idle:
        _emit(RadioSignal.idle);
      case ProcessingState.loading:
      case ProcessingState.buffering:
        if (state.playing) _emit(RadioSignal.buffering);
      case ProcessingState.ready:
        _emit(state.playing ? RadioSignal.playing : RadioSignal.idle);
      case ProcessingState.completed:
        _emit(RadioSignal.ended);
    }
  }

  @override
  Future<void> load(Uri url) async {
    _last = null;
    _lastPosition = Duration.zero;
    await _player.setAudioSource(AudioSource.uri(url));
  }

  @override
  Future<void> play() async {
    // Screenshot builds stay silent from the first frame of audio.
    if (_muted) await _player.setVolume(0);
    // play() completes only on the next stop/pause, so do not await it.
    unawaited(
      _player.play().catchError((Object _) => _emit(RadioSignal.error)),
    );
  }

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> setVolume(double volume) =>
      _player.setVolume(playerVolume(volume, muted: _muted));

  @override
  Future<void> dispose() async {
    await _stateSub.cancel();
    await _eventSub.cancel();
    await _positionSub.cancel();
    await _icySub.cancel();
    await _signals.close();
    await _progress.close();
    await _player.dispose();
  }
}
