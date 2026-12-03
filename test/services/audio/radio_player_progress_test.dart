import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:linefm_radio/services/audio/radio_player.dart';

class _Player extends Fake implements AudioPlayer {
  final state = StreamController<PlayerState>.broadcast(sync: true);
  final events = StreamController<PlaybackEvent>.broadcast(sync: true);
  final bufferedC = StreamController<Duration>.broadcast(sync: true);
  final icy = StreamController<IcyMetadata?>.broadcast(sync: true);
  final positions = StreamController<Duration>.broadcast(sync: true);

  @override
  Stream<PlayerState> get playerStateStream => state.stream;
  @override
  Stream<PlaybackEvent> get playbackEventStream => events.stream;
  @override
  Stream<Duration> get bufferedPositionStream => bufferedC.stream;
  @override
  Stream<IcyMetadata?> get icyMetadataStream => icy.stream;
  @override
  Stream<Duration> get positionStream => positions.stream;
  @override
  Future<void> dispose() async {}
}

Duration s(int seconds) => Duration(seconds: seconds);

/// The stall watchdog may only count audio that is played out. Data that
/// keeps arriving while the output hangs (the silent "playing" state at a
/// track change) must not keep it quiet.
void main() {
  late _Player backend;
  late JustAudioRadioPlayer radio;
  late int ticks;

  setUp(() {
    backend = _Player();
    radio = JustAudioRadioPlayer(player: backend);
    ticks = 0;
    radio.progress.listen((_) => ticks++);
  });

  tearDown(() => radio.dispose());

  test('a moving position ticks', () async {
    backend.positions
      ..add(s(1))
      ..add(s(2));
    await pumpEventQueue();
    expect(ticks, 2);
  });

  test('a standing position does not tick', () async {
    backend.positions
      ..add(s(5))
      ..add(s(5))
      ..add(s(5));
    await pumpEventQueue();
    expect(ticks, 1);
  });

  test('growing buffer and new track titles alone do not tick', () async {
    backend.positions.add(s(5));
    await pumpEventQueue();
    backend.bufferedC
      ..add(s(10))
      ..add(s(20));
    backend.icy.add(
      IcyMetadata(info: IcyInfo(title: 'Next song', url: null), headers: null),
    );
    await pumpEventQueue();
    expect(ticks, 1);
  });

  test('a position reset becomes the new baseline', () async {
    backend.positions.add(s(300));
    await pumpEventQueue();
    // media_kit sets the position to zero at a discontinuity.
    backend.positions
      ..add(Duration.zero)
      ..add(s(1))
      ..add(s(2));
    await pumpEventQueue();
    expect(ticks, 3);
  });
}
