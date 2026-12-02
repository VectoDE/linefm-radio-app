import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';

import '../support/test_doubles.dart';
import 'alarm_services_helpers.dart';
import 'audio/audio_handler_helpers.dart';

/// The alarm starts its station through the real audio handler while the
/// native alarm tone holds the audio focus.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final alarmStation = stationsCatalog.first;
  final other = stationsCatalog.last;

  late FakeRadioPlayer player;
  late LinefmAudioHandler audio;
  late FakePlatform platform;
  late DefaultAlarmCoordinator coordinator;

  setUp(() {
    player = FakeRadioPlayer();
    audio = handler(player);
    platform = FakePlatform();
    coordinator = DefaultAlarmCoordinator(
      platform: platform,
      clock: FakeClock(DateTime(2026, 11, 18, 7)),
      playback: audio,
      startStation: audio.playStation,
      rules: () => <AlarmRule>[rule()],
      rampDuration: Duration.zero,
      streamTimeout: const Duration(seconds: 2),
    );
  });

  tearDown(() => coordinator.dispose());

  AlarmRing ring() =>
      AlarmRing(ruleId: rule().id, handle: 1, at: DateTime(2026, 11, 18, 7));

  // Android: the alarm tone asks for transient focus that may duck, so a
  // playing radio first gets a duck event.
  Future<void> alarmToneTakesFocus() async {
    audio.debugInterrupt(begin: true, duck: true);
    await settle();
  }

  test(
    'radio already playing: alarm station plays at full alarm volume',
    () async {
      await audio.playStation(other);
      await settle();
      await alarmToneTakesFocus();
      expect(player.volume, closeTo(0.3, 1e-9));

      await coordinator.handleRing(ring());
      await settle();

      expect(audio.state.status, PlayerStatus.playing);
      expect(audio.state.station, alarmStation);
      expect(platform.silenced, hasLength(1), reason: 'tone ends on play');
      // Taking the focus again never sends the end of the duck. The stream
      // must not stay at 30 % of the alarm volume.
      expect(player.volume, closeTo(rule().volume, 1e-9));
    },
  );

  test('same station already playing: restarted at full volume', () async {
    await audio.playStation(alarmStation);
    await settle();
    await alarmToneTakesFocus();

    await coordinator.handleRing(ring());
    await settle();

    expect(player.played, hasLength(2), reason: 'stream restarted');
    expect(audio.state.station, alarmStation);
    expect(audio.state.isPlaying, isTrue);
    expect(player.volume, closeTo(rule().volume, 1e-9));
  });

  test('nothing playing: alarm station starts, tone ends', () async {
    await coordinator.handleRing(ring());
    await settle();

    expect(audio.state.station, alarmStation);
    expect(audio.state.isPlaying, isTrue);
    expect(platform.silenced, hasLength(1));
    expect(player.volume, closeTo(rule().volume, 1e-9));
  });

  test('stream fails: tone keeps ringing', () async {
    player.failOpen = true;
    await coordinator.handleRing(ring());
    await settle();

    expect(audio.state.status, PlayerStatus.error);
    expect(platform.silenced, isEmpty, reason: 'no silent oversleeping');
  });

  test('a duck that ends normally still restores the volume', () async {
    await audio.playStation(other);
    await settle();
    await alarmToneTakesFocus();
    audio.debugInterrupt(begin: false, duck: true);
    await settle();
    expect(player.volume, 1.0);
  });
}
