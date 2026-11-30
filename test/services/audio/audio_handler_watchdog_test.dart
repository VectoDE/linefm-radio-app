import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/audio/radio_player.dart';

import 'audio_handler_helpers.dart';

/// Stream drops and stalls around a track change: the status says playing,
/// but no sound arrives. The watchdog has to reconnect on its own.
void main() {
  final main = stationsCatalog.first;
  final rap = stationsCatalog[1];
  const stall = Duration(milliseconds: 60);

  test('buffering that never ends is reconnected', () async {
    final player = FakeRadioPlayer();
    final h = handler(player, stall: stall);
    final states = <PlayerStatus>[];
    h.stateStream.listen((s) => states.add(s.status));
    await h.playStation(main);
    await settle();

    // Track change: the server cuts the stream, the backend keeps buffering.
    player.emit(RadioSignal.buffering);
    await settle(120);

    expect(player.opened, hasLength(2));
    expect(states, contains(PlayerStatus.reconnecting));
    expect(h.state.status, PlayerStatus.playing);
    expect(h.state.station, main);
  });

  test('a short rebuffer does not reconnect', () async {
    final player = FakeRadioPlayer();
    final h = handler(player, stall: stall);
    await h.playStation(main);
    await settle();

    player
      ..emit(RadioSignal.buffering)
      ..emit(RadioSignal.playing);
    await settle(120);

    expect(player.opened, hasLength(1));
    expect(h.state.status, PlayerStatus.playing);
  });

  test('backend dropping to idle while playing reconnects', () async {
    final player = FakeRadioPlayer();
    final h = handler(player, stall: stall);
    await h.playStation(main);
    await settle();

    player.emit(RadioSignal.idle);
    await settle();

    expect(player.opened, hasLength(2));
    expect(h.state.status, PlayerStatus.playing);
  });

  test('audio data that stops arriving is reconnected', () async {
    final player = FakeRadioPlayer();
    final h = handler(player, stall: stall);
    await h.playStation(main);
    player.tick();
    await settle(30);
    player.tick();
    await settle(30);
    player.tick();
    await settle(30);
    expect(player.opened, hasLength(1));

    // No more data, the state still says playing.
    await settle(120);
    expect(player.opened, hasLength(2));
    expect(h.state.status, PlayerStatus.playing);
  });

  test(
    'backend without data ticks is never reconnected by the watchdog',
    () async {
      final player = FakeRadioPlayer();
      final h = handler(player, stall: stall);
      await h.playStation(main);
      await settle(200);
      expect(player.opened, hasLength(1));
      expect(h.state.status, PlayerStatus.playing);
    },
  );

  test('user stop during a stall wins over the watchdog', () async {
    final player = FakeRadioPlayer();
    final h = handler(player, stall: stall);
    await h.playStation(main);
    await settle();
    player.emit(RadioSignal.buffering);
    await h.stopPlayback();
    await settle(150);

    expect(player.opened, hasLength(1));
    expect(h.state.status, PlayerStatus.idle);
  });

  test('station switch during a stall cancels the old watchdog', () async {
    final player = FakeRadioPlayer();
    final h = handler(player, stall: stall);
    await h.playStation(main);
    player.tick();
    await settle();
    player.emit(RadioSignal.buffering);
    await h.playStation(rap);
    await settle(150);

    expect(player.opened, hasLength(2));
    expect(player.opened.last.toString(), rap.fallbackStreamUrl);
    expect(h.state.station, rap);
    expect(h.state.status, PlayerStatus.playing);
  });

  test('repeated stalls give up after the reconnect policy', () async {
    final player = FakeRadioPlayer()..autoPlay = false;
    final h = handler(player, stall: stall);
    await h.playStation(main);
    player.emit(RadioSignal.playing);
    await settle();
    player.emit(RadioSignal.buffering);
    // Every reconnect loads but never plays again.
    await settle(1500);

    expect(h.state.status, PlayerStatus.error);
    expect(player.opened, hasLength(6));
  });

  group('single source of truth', () {
    test('every surface reads the same handler state', () async {
      final player = FakeRadioPlayer();
      final h = handler(player);
      final ui = <PlayerStatus>[];
      final system = <bool>[];
      h.stateStream.listen((s) => ui.add(s.status));
      h.playbackState.listen((s) => system.add(s.playing));

      // Car / lock screen: skip; notification: pause.
      await h.playStation(main);
      await h.skipToNext();
      await settle();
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
