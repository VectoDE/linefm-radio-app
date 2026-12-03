import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';
import 'package:linefm_radio/services/audio/radio_player.dart';
import 'package:linefm_radio/services/audio/reconnect_policy.dart';

import 'audio_handler_helpers.dart';

/// A player whose stop() and setVolume() can be made to fail or to wait.
class _EdgePlayer extends FakeRadioPlayer {
  bool failStop = false;
  bool failVolume = false;
  Completer<void>? volumeGate;

  @override
  Future<void> stop() async {
    if (failStop) throw StateError('stop refused');
    await super.stop();
  }

  @override
  Future<void> setVolume(double v) async {
    if (failVolume) throw StateError('volume refused');
    final gate = volumeGate;
    if (gate != null) await gate.future;
    await super.setVolume(v);
  }
}

/// Handler with a reconnect delay that is long enough to act inside it.
LinefmAudioHandler _slow(
  FakeRadioPlayer player, {
  Duration minConnect = Duration.zero,
  Duration stall = const Duration(seconds: 15),
}) => LinefmAudioHandler(
  player: player,
  minConnectDuration: minConnect,
  stallTimeout: stall,
  connectTimeout: const Duration(seconds: 30),
  reconnectPolicy: const ReconnectPolicy(
    delays: <Duration>[Duration(seconds: 5), Duration(seconds: 5)],
  ),
);

void main() {
  final main = stationsCatalog.first;
  final rap = stationsCatalog[1];

  test('a data tick while nothing should play is ignored', () {
    fakeAsync((async) {
      final player = FakeRadioPlayer();
      final h = handler(player);

      player.tick();
      async.flushMicrotasks();

      expect(h.state.status, PlayerStatus.idle);
      unawaited(h.dispose());
      async.flushMicrotasks();
    });
  });

  test('a stall timer that fires before playing is ignored', () {
    fakeAsync((async) {
      final gate = Completer<void>();
      final player = FakeRadioPlayer()
        ..loadGates[Uri.parse(main.fallbackStreamUrl)] = gate;
      final h = _slow(
        player,
        minConnect: const Duration(seconds: 20),
        stall: const Duration(seconds: 1),
      );

      unawaited(h.playStation(main));
      async.elapse(const Duration(milliseconds: 100));
      // Data arrives while the connection is still being set up.
      player.tick();
      gate.complete();
      async.elapse(const Duration(seconds: 5));
      expect(h.state.status, PlayerStatus.connecting);
      expect(player.opened, hasLength(1));

      async.elapse(const Duration(seconds: 20));
      expect(h.state.status, PlayerStatus.playing);
      unawaited(h.dispose());
      async.flushMicrotasks();
    });
  });

  test('a second drop report during a pending reconnect is ignored', () {
    fakeAsync((async) {
      final player = FakeRadioPlayer();
      final h = _slow(player);
      unawaited(h.playStation(main));
      async.flushMicrotasks();
      expect(h.state.status, PlayerStatus.playing);

      player
        ..emit(RadioSignal.ended)
        ..emit(RadioSignal.error);
      async.flushMicrotasks();
      expect(h.state.status, PlayerStatus.reconnecting);

      async.elapse(const Duration(seconds: 6));
      expect(player.opened, hasLength(2));
      expect(h.state.status, PlayerStatus.playing);
      unawaited(h.dispose());
      async.flushMicrotasks();
    });
  });

  test('a player that cannot stop does not break a reconnect', () {
    fakeAsync((async) {
      final player = _EdgePlayer();
      final h = _slow(player);
      unawaited(h.playStation(main));
      async.flushMicrotasks();

      player.failStop = true;
      player.emit(RadioSignal.ended);
      async.flushMicrotasks();
      expect(h.state.status, PlayerStatus.reconnecting);

      player.failStop = false;
      async.elapse(const Duration(seconds: 6));
      expect(h.state.status, PlayerStatus.playing);
      unawaited(h.dispose());
      async.flushMicrotasks();
    });
  });

  test('a player that cannot stop does not break the error state', () {
    fakeAsync((async) {
      final player = _EdgePlayer()..failOpen = true;
      final h = _slow(player);

      player.failStop = true;
      unawaited(h.playStation(main));
      async.flushMicrotasks();

      expect(h.state.status, PlayerStatus.error);
      unawaited(h.dispose());
      async.flushMicrotasks();
    });
  });

  test('a volume the player refuses is remembered, not thrown', () {
    fakeAsync((async) {
      final player = _EdgePlayer()..failVolume = true;
      final h = _slow(player);

      unawaited(h.setVolume(0.5));
      async.flushMicrotasks();

      expect(h.state.volume, 0.5);
      expect(h.lastError, contains('volume refused'));
      unawaited(h.dispose());
      async.flushMicrotasks();
    });
  });

  test('switching while the duck is lifted starts only the last', () {
    fakeAsync((async) {
      final player = _EdgePlayer();
      final h = _slow(player);
      h.debugInterrupt(begin: true, duck: true);
      async.flushMicrotasks();

      // The first connect waits in the volume reset, the user already
      // switched.
      player.volumeGate = Completer<void>();
      unawaited(h.playStation(main));
      async.flushMicrotasks();
      unawaited(h.playStation(rap));
      async.flushMicrotasks();
      player.volumeGate!.complete();
      async.flushMicrotasks();

      expect(player.played.map((u) => u.toString()), <String>[
        rap.fallbackStreamUrl,
      ]);
      expect(h.state.station, rap);
      unawaited(h.dispose());
      async.flushMicrotasks();
    });
  });

  // The connection guards: every place that ends a connection cancels its
  // timers and bumps the generation, so nothing of an old connection can act.
  test('signals and data after a stop are ignored', () {
    fakeAsync((async) {
      final player = FakeRadioPlayer();
      final h = _slow(player, stall: const Duration(seconds: 1));
      unawaited(h.playStation(main));
      async.flushMicrotasks();
      player.tick();
      player.emit(RadioSignal.buffering);
      unawaited(h.stopPlayback());
      async.flushMicrotasks();

      for (final signal in RadioSignal.values) {
        player.emit(signal);
      }
      player.tick();
      async.elapse(const Duration(seconds: 60));

      expect(h.state.status, PlayerStatus.idle);
      expect(player.opened, hasLength(1));
      unawaited(h.dispose());
      async.flushMicrotasks();
    });
  });

  test('a stall report cannot follow the final error', () {
    fakeAsync((async) {
      final player = FakeRadioPlayer()..failOpen = true;
      final h = _slow(player, stall: const Duration(seconds: 1));
      unawaited(h.playStation(main));
      async.flushMicrotasks();
      expect(h.state.status, PlayerStatus.error);

      player.tick();
      player.emit(RadioSignal.buffering);
      async.elapse(const Duration(seconds: 60));

      expect(h.state.status, PlayerStatus.error);
      expect(player.opened, hasLength(1));
      unawaited(h.dispose());
      async.flushMicrotasks();
    });
  });

  test('a stall timer does not outlive a station switch', () {
    fakeAsync((async) {
      final player = FakeRadioPlayer();
      final h = _slow(player, stall: const Duration(seconds: 1));
      unawaited(h.playStation(main));
      async.flushMicrotasks();
      player.tick();
      player.emit(RadioSignal.buffering);
      unawaited(h.playStation(rap));
      async.flushMicrotasks();

      async.elapse(const Duration(seconds: 60));

      expect(player.opened, hasLength(2), reason: 'no reconnect of main');
      expect(h.state.station, rap);
      expect(h.state.status, PlayerStatus.playing);
      expect(h.lastError, isNull);
      unawaited(h.dispose());
      async.flushMicrotasks();
    });
  });

  test('a stop while the stream address is resolved ends quietly', () {
    fakeAsync((async) {
      final resolver = Completer<Uri>();
      final player = FakeRadioPlayer();
      final h = _slow(player)..streamUrlResolver = (_) => resolver.future;
      unawaited(h.playStation(main));
      async.flushMicrotasks();
      unawaited(h.stopPlayback());
      async.flushMicrotasks();

      // The resolver fails late and the connect timeout runs out.
      resolver.completeError(StateError('lookup failed'));
      async.elapse(const Duration(seconds: 60));

      expect(h.state.status, PlayerStatus.idle);
      expect(player.opened, isEmpty);
      unawaited(h.dispose());
      async.flushMicrotasks();
    });
  });

  test('an error signal after a stop is ignored', () {
    fakeAsync((async) {
      final player = FakeRadioPlayer();
      final h = _slow(player);
      unawaited(h.playStation(main));
      async.flushMicrotasks();
      unawaited(h.stopPlayback());
      async.flushMicrotasks();

      player.emit(RadioSignal.error);
      async.elapse(const Duration(seconds: 60));

      expect(h.state.status, PlayerStatus.idle);
      expect(h.lastError, isNull);
      unawaited(h.dispose());
      async.flushMicrotasks();
    });
  });
}
