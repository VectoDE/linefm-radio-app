import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/audio/radio_player.dart';

import 'audio_handler_helpers.dart';

/// What can happen to a live stream when the next song starts.
enum TrackChange {
  /// Seamless, sound keeps coming.
  clean,

  /// The server keeps sending (metadata, buffer), but no sound is played
  /// out any more. The status still says playing.
  silentOutput,

  /// The backend rebuffers and never comes back.
  endlessBuffering,

  /// The server closes the connection.
  serverEnd,

  /// The backend releases the stream on its own.
  idleDrop,
}

/// Fake stream server for the handler: plays out sound in small steps and
/// applies a scripted mishap at every track change.
class FakeStreamServer {
  FakeStreamServer(this.player);

  final FakeRadioPlayer player;
  bool _silent = false;
  int _connection = 0;

  /// One played-out chunk of audio, unless the output hangs.
  void playOut() {
    if (_silent) return;
    player.tick();
  }

  void trackChange(TrackChange change) {
    switch (change) {
      case TrackChange.clean:
        break;
      case TrackChange.silentOutput:
        _silent = true;
      case TrackChange.endlessBuffering:
        _silent = true;
        player.emit(RadioSignal.buffering);
      case TrackChange.serverEnd:
        player.emit(RadioSignal.ended);
      case TrackChange.idleDrop:
        player.emit(RadioSignal.idle);
    }
  }

  /// A new connection plays again.
  void onConnect() {
    _connection++;
    _silent = false;
  }

  int get connections => _connection;
}

void main() {
  const stall = Duration(milliseconds: 40);
  const chunk = Duration(milliseconds: 5);

  test('soak: 80 track changes with mishaps, sound always returns', () async {
    final player = FakeRadioPlayer();
    final server = FakeStreamServer(player);
    final h = handler(player, stall: stall);
    var opened = 0;
    final random = Random(7);
    final counts = <TrackChange, int>{};

    await h.playStation(stationsCatalog.first);
    for (var track = 0; track < 80; track++) {
      if (player.opened.length != opened) {
        opened = player.opened.length;
        server.onConnect();
      }
      // A few seconds of a song, compressed.
      for (var i = 0; i < 6; i++) {
        server.playOut();
        await Future<void>.delayed(chunk);
      }
      final change =
          TrackChange.values[random.nextInt(TrackChange.values.length)];
      counts[change] = (counts[change] ?? 0) + 1;
      final before = player.opened.length;
      server.trackChange(change);

      // Give the watchdog its time plus the reconnect delay.
      final deadline = DateTime.now().add(stall * 4);
      while (DateTime.now().isBefore(deadline)) {
        if (player.opened.length != opened) {
          opened = player.opened.length;
          server.onConnect();
        }
        server.playOut();
        await Future<void>.delayed(chunk);
      }

      expect(
        h.state.status,
        PlayerStatus.playing,
        reason: 'track $track ($change) did not recover',
      );
      if (change == TrackChange.clean) {
        expect(player.opened.length, before, reason: 'no needless reconnect');
      } else {
        expect(player.opened.length, greaterThan(before));
      }
    }
    expect(h.state.station, stationsCatalog.first);
    expect(counts.keys, containsAll(TrackChange.values));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
