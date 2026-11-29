import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';

void main() {
  group('live radio publishes no progress', () {
    test('Android reports an unknown position and speed 0 in every status', () {
      for (final status in PlayerStatus.values) {
        final st = LinefmAudioHandler.playbackStateFor(status, android: true);
        expect(st.updatePosition, kUnknownPlaybackPosition, reason: '$status');
        expect(st.bufferedPosition, Duration.zero, reason: '$status');
        expect(st.speed, 0, reason: '$status');
        expect(st.systemActions.contains(MediaAction.seek), isFalse);
      }
    });

    test('other platforms report position zero and speed 0', () {
      for (final status in PlayerStatus.values) {
        final st = LinefmAudioHandler.playbackStateFor(status, android: false);
        expect(st.updatePosition, Duration.zero, reason: '$status');
        expect(st.speed, 0, reason: '$status');
      }
    });

    test('playing, buffering, paused and error keep their state', () {
      final playing = LinefmAudioHandler.playbackStateFor(
        PlayerStatus.playing,
        android: true,
      );
      expect(playing.playing, isTrue);
      expect(playing.processingState, AudioProcessingState.ready);

      final buffering = LinefmAudioHandler.playbackStateFor(
        PlayerStatus.reconnecting,
        android: true,
      );
      expect(buffering.playing, isTrue);
      expect(buffering.processingState, AudioProcessingState.buffering);

      final paused = LinefmAudioHandler.playbackStateFor(
        PlayerStatus.idle,
        android: true,
      );
      expect(paused.playing, isFalse);
      expect(paused.processingState, AudioProcessingState.idle);

      final error = LinefmAudioHandler.playbackStateFor(
        PlayerStatus.error,
        errorMessage: 'x',
        android: true,
      );
      expect(error.processingState, AudioProcessingState.error);
      expect(error.errorMessage, 'x');
    });
  });
}
