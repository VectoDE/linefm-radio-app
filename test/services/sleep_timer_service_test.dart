import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/sleep_timer/sleep_timer_logic.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/services/sleep_timer/sleep_timer_service.dart';

import '../support/service_doubles.dart';
import '../support/test_doubles.dart';

/// Remembers every volume and every stop.
class _Playback extends NoopPlaybackService {
  final List<double> volumes = <double>[];
  int stops = 0;

  @override
  Future<void> setVolume(double volume) async {
    volumes.add(volume);
    await super.setVolume(volume);
  }

  @override
  Future<void> stopPlayback() async {
    stops++;
    await super.stopPlayback();
  }
}

void main() {
  final t0 = DateTime(2026, 11, 18, 22);
  late FakeClock clock;
  late _Playback playback;
  late StreamController<Track?> tracks;
  late DefaultSleepTimerService service;

  setUp(() async {
    clock = FakeClock(t0);
    playback = _Playback();
    await playback.playStation(stationsCatalog.first);
    await playback.setVolume(0.8);
    playback.volumes.clear();
    tracks = StreamController<Track?>.broadcast();
    service = DefaultSleepTimerService(
      clock: clock,
      playback: playback,
      tracks: tracks.stream,
      tick: const Duration(days: 1), // timer never fires by itself in the test
    );
  });

  tearDown(() async {
    await service.dispose();
    await tracks.close();
  });

  Track track({required String title, DateTime? endsAt}) =>
      Track(artist: 'A', title: title, endsAt: endsAt);

  test('minutes: stops after expiry and restores the volume', () async {
    final seen = <SleepTimerState>[];
    final sub = service.states.listen(seen.add);
    await service.start(const SleepTimerMinutes(15));
    expect(service.state.endsAt, t0.add(const Duration(minutes: 15)));

    clock.advance(const Duration(minutes: 14));
    await service.tick();
    expect(playback.stops, 0);
    expect(playback.volumes, isEmpty, reason: 'no fade yet');

    clock.advance(const Duration(minutes: 1));
    await service.tick();
    expect(playback.stops, 1);
    expect(playback.state.status, PlayerStatus.idle);
    expect(playback.state.volume, 0.8, reason: 'restored');
    expect(SleepTimerLogic.isExpired(service.state, clock.now()), isTrue);
    await sub.cancel();
    expect(seen, isNotEmpty);
  });

  test('fades out linearly in the last 20 s', () async {
    await service.start(const SleepTimerMinutes(15));
    clock.setTo(t0.add(const Duration(minutes: 15, seconds: -10)));
    await service.tick();
    expect(playback.volumes.single, closeTo(0.4, 1e-9));

    clock.setTo(t0.add(const Duration(minutes: 15, seconds: -5)));
    await service.tick();
    expect(playback.volumes.last, closeTo(0.2, 1e-9));
  });

  test('cancelling during the fade restores the volume', () async {
    await service.start(const SleepTimerMinutes(15));
    clock.setTo(t0.add(const Duration(minutes: 15, seconds: -10)));
    await service.tick();
    await service.cancel();
    expect(playback.state.volume, 0.8);
    expect(service.state.isActive, isFalse);
    expect(playback.stops, 0);
  });

  test('off ends the running timer', () async {
    await service.start(const SleepTimerMinutes(15));
    await service.start(const SleepTimerOff());
    expect(service.state.isActive, isFalse);
    clock.advance(const Duration(hours: 1));
    await service.tick();
    expect(playback.stops, 0);
  });

  group('end of song', () {
    test('without a known song end (live) not possible', () async {
      expect(sleepTimerEndOfSongAvailable(track(title: 'x'), t0), isFalse);
      expect(sleepTimerEndOfSongAvailable(null, t0), isFalse);
      await service.start(
        const SleepTimerEndOfSong(),
        currentTrack: track(title: 'x'),
      );
      expect(service.state.isActive, isFalse);
    });

    test('song end in the past is not possible', () async {
      final past = track(
        title: 'x',
        endsAt: t0.subtract(const Duration(seconds: 1)),
      );
      expect(sleepTimerEndOfSongAvailable(past, t0), isFalse);
    });

    test('stops at the song end', () async {
      final song = track(
        title: 's',
        endsAt: t0.add(const Duration(minutes: 2)),
      );
      expect(sleepTimerEndOfSongAvailable(song, t0), isTrue);
      await service.start(const SleepTimerEndOfSong(), currentTrack: song);
      expect(service.state.endsAt, song.endsAt);
      clock.advance(const Duration(minutes: 2));
      await service.tick();
      expect(playback.stops, 1);
    });

    test(
      'title change ends immediately, even before the computed end',
      () async {
        final song = track(
          title: 's',
          endsAt: t0.add(const Duration(minutes: 2)),
        );
        await service.start(const SleepTimerEndOfSong(), currentTrack: song);
        clock.advance(const Duration(minutes: 1, seconds: 50));
        tracks.add(track(title: 'naechster'));
        await Future<void>.delayed(Duration.zero);
        expect(playback.stops, 1);
      },
    );

    test('same song with a corrected end shifts the end time', () async {
      final song = track(
        title: 's',
        endsAt: t0.add(const Duration(minutes: 2)),
      );
      await service.start(const SleepTimerEndOfSong(), currentTrack: song);
      final later = t0.add(const Duration(minutes: 3));
      tracks.add(song.copyWith(endsAt: later));
      await Future<void>.delayed(Duration.zero);
      expect(service.state.endsAt, later);
      expect(playback.stops, 0);
    });
  });

  test('7: after expiry a later title change does not stop again', () async {
    final song = track(title: 's', endsAt: t0.add(const Duration(minutes: 2)));
    await service.start(const SleepTimerEndOfSong(), currentTrack: song);
    clock.advance(const Duration(minutes: 2));
    await service.tick();
    expect(playback.stops, 1);
    // User restarts the radio, then the title changes.
    await playback.playStation(stationsCatalog.first);
    tracks.add(track(title: 'naechster'));
    await Future<void>.delayed(Duration.zero);
    expect(playback.stops, 1, reason: 'timer has expired, nothing more');
    expect(playback.state.status, PlayerStatus.playing);
  });

  test('expiry without running playback stops nothing', () async {
    await playback.stopPlayback();
    final before = playback.stops;
    await service.start(const SleepTimerMinutes(15));
    clock.advance(const Duration(minutes: 15));
    await service.tick();
    expect(playback.stops, before);
  });
}
