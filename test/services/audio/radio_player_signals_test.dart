import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:linefm_radio/services/audio/radio_player.dart';

/// Stand-in for the platform player: the streams are driven by the test.
class _Player extends Fake implements AudioPlayer {
  final state = StreamController<PlayerState>.broadcast(sync: true);
  final events = StreamController<PlaybackEvent>.broadcast(sync: true);
  final icy = StreamController<IcyMetadata?>.broadcast(sync: true);
  final positions = StreamController<Duration>.broadcast(sync: true);

  final List<String> calls = <String>[];
  final List<double> volumes = <double>[];
  Completer<void> playDone = Completer<void>();

  @override
  Stream<PlayerState> get playerStateStream => state.stream;
  @override
  Stream<PlaybackEvent> get playbackEventStream => events.stream;
  @override
  Stream<IcyMetadata?> get icyMetadataStream => icy.stream;
  @override
  Stream<Duration> get positionStream => positions.stream;

  @override
  Future<Duration?> setAudioSource(
    AudioSource source, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
  }) async {
    calls.add('source:${(source as UriAudioSource).uri}');
    return null;
  }

  @override
  Future<void> play() {
    calls.add('play');
    return playDone.future;
  }

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<void> setVolume(double volume) async => volumes.add(volume);

  @override
  Future<void> dispose() async => calls.add('dispose');
}

PlayerState _s(ProcessingState p, {required bool playing}) =>
    PlayerState(playing, p);

void main() {
  late _Player backend;
  late JustAudioRadioPlayer radio;
  late List<RadioSignal> signals;

  setUp(() {
    backend = _Player();
    radio = JustAudioRadioPlayer(player: backend);
    signals = <RadioSignal>[];
    radio.signals.listen(signals.add);
  });

  tearDown(() => radio.dispose());

  group('state mapping', () {
    test('idle', () async {
      backend.state.add(_s(ProcessingState.idle, playing: false));
      await pumpEventQueue();
      expect(signals, <RadioSignal>[RadioSignal.idle]);
    });

    test('loading and buffering only count while playing', () async {
      backend.state
        ..add(_s(ProcessingState.loading, playing: false))
        ..add(_s(ProcessingState.buffering, playing: false))
        ..add(_s(ProcessingState.loading, playing: true))
        ..add(_s(ProcessingState.buffering, playing: true));
      await pumpEventQueue();
      expect(signals, <RadioSignal>[RadioSignal.buffering]);
    });

    test('ready is playing, or idle while paused', () async {
      backend.state
        ..add(_s(ProcessingState.ready, playing: true))
        ..add(_s(ProcessingState.ready, playing: false));
      await pumpEventQueue();
      expect(signals, <RadioSignal>[RadioSignal.playing, RadioSignal.idle]);
    });

    test('completed means the stream ended', () async {
      backend.state.add(_s(ProcessingState.completed, playing: true));
      await pumpEventQueue();
      expect(signals, <RadioSignal>[RadioSignal.ended]);
    });

    test('a repeated signal is reported once', () async {
      backend.state
        ..add(_s(ProcessingState.ready, playing: true))
        ..add(_s(ProcessingState.ready, playing: true));
      await pumpEventQueue();
      expect(signals, <RadioSignal>[RadioSignal.playing]);
    });
  });

  group('errors', () {
    test('an error on the state stream is always reported', () async {
      backend.state
        ..addError(StateError('one'))
        ..addError(StateError('two'));
      await pumpEventQueue();
      expect(signals, <RadioSignal>[RadioSignal.error, RadioSignal.error]);
    });

    test('an error on the playback event stream is reported', () async {
      backend.events.addError(StateError('lost'));
      await pumpEventQueue();
      expect(signals, <RadioSignal>[RadioSignal.error]);
    });

    test('a failing play reports an error', () async {
      await radio.play();
      backend.playDone.completeError(StateError('cannot play'));
      await pumpEventQueue();
      expect(signals, <RadioSignal>[RadioSignal.error]);
    });
  });

  test('a track title in the stream metadata changes nothing', () async {
    backend.icy
      ..add(IcyMetadata(info: IcyInfo(title: 'Song', url: null), headers: null))
      ..add(IcyMetadata(info: IcyInfo(title: null, url: null), headers: null))
      ..add(null);
    await pumpEventQueue();
    expect(signals, isEmpty);
  });

  group('commands', () {
    test('load sets the source and forgets the last signal', () async {
      backend.state.add(_s(ProcessingState.ready, playing: true));
      await pumpEventQueue();

      await radio.load(Uri.parse('https://stream.example/live'));
      expect(backend.calls, <String>['source:https://stream.example/live']);

      backend.state.add(_s(ProcessingState.ready, playing: true));
      await pumpEventQueue();
      expect(signals, <RadioSignal>[RadioSignal.playing, RadioSignal.playing]);
    });

    test('play does not wait for the end of playback', () async {
      await radio.play();
      expect(backend.calls, <String>['play']);
      expect(backend.volumes, isEmpty);
    });

    test('stop stops the player', () async {
      await radio.stop();
      expect(backend.calls, <String>['stop']);
    });

    test('the volume is clamped to the player range', () async {
      await radio.setVolume(1.5);
      await radio.setVolume(0.25);
      expect(backend.volumes, <double>[1, 0.25]);
    });
  });

  group('screenshot builds', () {
    test('stay silent from the first frame', () async {
      final muted = _Player();
      final silent = JustAudioRadioPlayer(player: muted, muted: true);
      addTearDown(silent.dispose);

      await silent.play();
      await silent.setVolume(0.8);

      expect(muted.volumes, <double>[0, 0]);
      expect(muted.calls, <String>['play']);
    });
  });

  test('a late play error after dispose is ignored', () async {
    final lateBackend = _Player();
    final player = JustAudioRadioPlayer(player: lateBackend);
    await player.play();
    await player.dispose();
    expect(lateBackend.calls, contains('dispose'));

    lateBackend.playDone.completeError(StateError('too late'));
    await pumpEventQueue();
  });

  test('a moving position ticks the progress stream', () async {
    final ticks = <void>[];
    radio.progress.listen(ticks.add);
    backend.positions.add(const Duration(seconds: 1));
    await pumpEventQueue();
    expect(ticks, hasLength(1));
  });

  test('without a given player it builds its own', () async {
    final own = JustAudioRadioPlayer();
    expect(own.signals, isNotNull);
    await own.dispose();
  });
}
