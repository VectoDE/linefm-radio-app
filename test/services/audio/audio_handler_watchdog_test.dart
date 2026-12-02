import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/audio/radio_player.dart';

import 'audio_handler_helpers.dart';

/// Stream drops and stalls around a track change: the status says playing,
/// but no sound arrives. The watchdog has to reconnect on its own.
/// Advances the fake clock of the test zone. Real delays made these tests
/// depend on machine load: a late stall timer let the wait end before the
/// reconnect it scheduled had run.
Future<void> wait(WidgetTester tester, [int ms = 20]) =>
    tester.pump(Duration(milliseconds: ms));

void main() {
  final main = stationsCatalog.first;
  final rap = stationsCatalog[1];
  const stall = Duration(milliseconds: 60);

  testWidgets('buffering that never ends is reconnected', (tester) async {
    final player = FakeRadioPlayer();
    final h = handler(player, stall: stall);
    final states = <PlayerStatus>[];
    h.stateStream.listen((s) => states.add(s.status));
    await h.playStation(main);
    await wait(tester);

    // Track change: the server cuts the stream, the backend keeps buffering.
    player.emit(RadioSignal.buffering);
    await wait(tester, 120);

    expect(player.opened, hasLength(2));
    expect(states, contains(PlayerStatus.reconnecting));
    expect(h.state.status, PlayerStatus.playing);
    expect(h.state.station, main);
  });

  testWidgets('a short rebuffer does not reconnect', (tester) async {
    final player = FakeRadioPlayer();
    final h = handler(player, stall: stall);
    await h.playStation(main);
    await wait(tester);

    player
      ..emit(RadioSignal.buffering)
      ..emit(RadioSignal.playing);
    await wait(tester, 120);

    expect(player.opened, hasLength(1));
    expect(h.state.status, PlayerStatus.playing);
  });

  testWidgets('backend dropping to idle while playing reconnects', (
    tester,
  ) async {
    final player = FakeRadioPlayer();
    final h = handler(player, stall: stall);
    await h.playStation(main);
    await wait(tester);

    player.emit(RadioSignal.idle);
    await wait(tester);

    expect(player.opened, hasLength(2));
    expect(h.state.status, PlayerStatus.playing);
  });

  testWidgets('audio data that stops arriving is reconnected', (tester) async {
    final player = FakeRadioPlayer();
    final h = handler(player, stall: stall);
    await h.playStation(main);
    player.tick();
    await wait(tester, 30);
    player.tick();
    await wait(tester, 30);
    player.tick();
    await wait(tester, 30);
    expect(player.opened, hasLength(1));

    // No more data, the state still says playing.
    await wait(tester, 120);
    expect(player.opened, hasLength(2));
    expect(h.state.status, PlayerStatus.playing);
  });

  testWidgets(
    'backend without data ticks is never reconnected by the watchdog',
    (tester) async {
      final player = FakeRadioPlayer();
      final h = handler(player, stall: stall);
      await h.playStation(main);
      await wait(tester, 200);
      expect(player.opened, hasLength(1));
      expect(h.state.status, PlayerStatus.playing);
    },
  );

  testWidgets('user stop during a stall wins over the watchdog', (
    tester,
  ) async {
    final player = FakeRadioPlayer();
    final h = handler(player, stall: stall);
    await h.playStation(main);
    await wait(tester);
    player.emit(RadioSignal.buffering);
    await h.stopPlayback();
    await wait(tester, 150);

    expect(player.opened, hasLength(1));
    expect(h.state.status, PlayerStatus.idle);
  });

  testWidgets('station switch during a stall cancels the old watchdog', (
    tester,
  ) async {
    final player = FakeRadioPlayer();
    final h = handler(player, stall: stall);
    await h.playStation(main);
    player.tick();
    await wait(tester);
    player.emit(RadioSignal.buffering);
    await h.playStation(rap);
    await wait(tester, 150);

    expect(player.opened, hasLength(2));
    expect(player.opened.last.toString(), rap.fallbackStreamUrl);
    expect(h.state.station, rap);
    expect(h.state.status, PlayerStatus.playing);
  });

  testWidgets('repeated stalls give up after the reconnect policy', (
    tester,
  ) async {
    final player = FakeRadioPlayer()..autoPlay = false;
    final h = handler(player, stall: stall);
    await h.playStation(main);
    player.emit(RadioSignal.playing);
    await wait(tester);
    player.emit(RadioSignal.buffering);
    // Every reconnect loads but never plays again.
    await wait(tester, 1500);

    expect(h.state.status, PlayerStatus.error);
    expect(player.opened, hasLength(6));
  });

  group('single source of truth', () {
    testWidgets('every surface reads the same handler state', (tester) async {
      final player = FakeRadioPlayer();
      final h = handler(player);
      final ui = <PlayerStatus>[];
      final system = <bool>[];
      h.stateStream.listen((s) => ui.add(s.status));
      h.playbackState.listen((s) => system.add(s.playing));

      // Car / lock screen: skip; notification: pause.
      await h.playStation(main);
      await h.skipToNext();
      await wait(tester);
      expect(h.state.station, rap);
      expect(h.mediaItem.value?.id, rap.slug);
      expect(h.playbackState.value.playing, isTrue);

      await h.pause();
      expect(ui.last, PlayerStatus.idle);
      expect(system.last, isFalse);
      expect(h.state.status, PlayerStatus.idle);
    });
  });
}
