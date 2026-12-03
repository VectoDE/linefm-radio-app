import 'dart:async';
import 'dart:io' show Platform;

import 'package:audio_service/audio_service.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:smtc_windows/smtc_windows.dart';

/// Windows/Linux: just_audio via media_kit (libmpv). Must run before the first
/// AudioPlayer. Android/iOS/macOS stay on the native backends.
///
/// [windows], [linux] and [ensureMediaKit] are seams for tests: the platform
/// defaults to the running one, the media_kit start to the real library
/// (which needs libmpv).
void initNativeAudioBackend({
  bool? windows,
  bool? linux,
  void Function() ensureMediaKit = JustAudioMediaKit.ensureInitialized,
}) {
  if ((windows ?? Platform.isWindows) || (linux ?? Platform.isLinux)) {
    ensureMediaKit();
    JustAudioMediaKit.title = 'LINEFM Radio';
  }
}

/// Windows: System Media Transport Controls (media flyout, media keys,
/// lock screen). audio_service has no backend on Windows.
/// Linux needs nothing: audio_service_mpris registers itself.
///
/// [windows], [initialize] and [create] are seams for tests (platform, native
/// library start, SMTC instance); they default to the real ones.
Future<Object?> attachDesktopMediaControls(
  AudioHandler handler, {
  bool? windows,
  Future<void> Function() initialize = SMTCWindows.initialize,
  SmtcFactory create = SMTCWindows.new,
}) async {
  if (!(windows ?? Platform.isWindows)) return null;
  try {
    await initialize();
    final bridge = WindowsSmtcBridge(handler, create: create);
    await bridge.start();
    return bridge;
  } on Object catch (e) {
    // If the native library is missing (build without Rust), the app keeps running without
    // the media flyout.
    logInfo('SMTC unavailable: $e');
    return null;
  }
}

/// Creates the SMTC instance (the real constructor by default).
typedef SmtcFactory = SMTCWindows Function({
  SMTCConfig? config,
  PlaybackStatus? status,
});

/// Mirrors the audio_service state into the Windows SMTC and forwards
/// key presses to the handler.
class WindowsSmtcBridge {
  WindowsSmtcBridge(this._handler, {this._create = SMTCWindows.new});

  final AudioHandler _handler;
  final SmtcFactory _create;
  late final SMTCWindows _smtc;
  final List<StreamSubscription<Object?>> _subs =
      <StreamSubscription<Object?>>[];

  Future<void> start() async {
    _smtc = _create(
      config: const SMTCConfig(
        playEnabled: true,
        pauseEnabled: true,
        stopEnabled: true,
        nextEnabled: true,
        prevEnabled: true,
        fastForwardEnabled: false,
        rewindEnabled: false,
      ),
      status: PlaybackStatus.stopped,
    );
    _subs
      ..add(_smtc.buttonPressStream.listen(_onButton))
      ..add(_handler.playbackState.listen(_onState))
      ..add(_handler.mediaItem.listen(_onItem));
  }

  void _onButton(PressedButton button) {
    switch (button) {
      case PressedButton.play:
        unawaited(_handler.play());
      case PressedButton.pause:
      case PressedButton.stop:
        unawaited(_handler.stop());
      case PressedButton.next:
      case PressedButton.channelUp:
        unawaited(_handler.skipToNext());
      case PressedButton.previous:
      case PressedButton.channelDown:
        unawaited(_handler.skipToPrevious());
      case PressedButton.fastForward:
      case PressedButton.rewind:
      case PressedButton.record:
        break;
    }
  }

  void _onState(PlaybackState state) {
    final status = switch (state.processingState) {
      AudioProcessingState.loading ||
      AudioProcessingState.buffering => PlaybackStatus.changing,
      AudioProcessingState.ready =>
        state.playing ? PlaybackStatus.playing : PlaybackStatus.paused,
      AudioProcessingState.idle ||
      AudioProcessingState.completed ||
      AudioProcessingState.error => PlaybackStatus.stopped,
    };
    unawaited(_safe(() => _smtc.setPlaybackStatus(status)));
  }

  void _onItem(MediaItem? item) {
    if (item == null) return;
    final art = item.artUri;
    unawaited(
      _safe(
        () => _smtc.updateMetadata(
          MusicMetadata(
            title: item.title,
            artist: item.artist ?? item.album,
            album: item.album,
            albumArtist: item.album,
            thumbnail: art != null && art.scheme.startsWith('http')
                ? art.toString()
                : null,
          ),
        ),
      ),
    );
  }

  Future<void> _safe(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (e) {
      logInfo('SMTC update failed: $e');
    }
  }

  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
    await _smtc.dispose();
  }
}
