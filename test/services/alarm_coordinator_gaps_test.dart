import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';

import '../support/test_doubles.dart';
import 'alarm_services_helpers.dart';

/// Result of [future] once every pending microtask has run.
T _settled<T>(FakeAsync async, Future<T> future) {
  late T value;
  var done = false;
  unawaited(
    future.then((v) {
      value = v;
      done = true;
    }),
  );
  async.flushMicrotasks();
  expect(done, isTrue, reason: 'future did not complete');
  return value;
}

/// Keeps its state when the volume changes, so no state event follows.
class _QuietVolumePlayback extends Playback {
  _QuietVolumePlayback() : super(autoPlay: false);

  @override
  Future<void> setVolume(double volume) async => volumes.add(volume);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Wednesday, 18.11.2026, 06:00.
  final t0 = DateTime(2026, 11, 18, 6);

  late FakePlatform platform;
  late FakeClock clock;
  late List<AlarmRule> ruleList;

  setUp(() {
    platform = FakePlatform();
    clock = FakeClock(t0);
    ruleList = <AlarmRule>[rule()];
  });

  DefaultAlarmCoordinator build(
    Playback playback, {
    Future<void> Function()? bringToFront,
    Future<void> Function()? beep,
    Duration rampDuration = Duration.zero,
    bool startFails = false,
  }) => DefaultAlarmCoordinator(
    platform: platform,
    clock: clock,
    playback: playback,
    startStation: (s) async {
      if (startFails) throw StateError('no network');
      await playback.playStation(s);
    },
    rules: () => ruleList,
    bringToFront: bringToFront,
    beep: beep ?? (() async {}),
    rampDuration: rampDuration,
    streamTimeout: const Duration(seconds: 10),
  );

  AlarmRing ring() => AlarmRing(ruleId: ruleList.first.id, handle: 1);

  test('init of the platform side never throws', () async {
    // The plugin is missing in the test environment: the error is logged.
    await expectLater(initAlarm(), completes);
  });

  test('a ring that arrives on the platform stream is handled', () {
    fakeAsync((async) {
      final playback = Playback();
      final c = build(playback);

      platform.controller.add(ring());
      async.flushMicrotasks();

      expect(playback.started, <Object>[stationsCatalog.first]);
      unawaited(c.dispose());
      async.flushMicrotasks();
    });
  });

  test('the default beep plays the system alert sound', () {
    final sounds = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
            sounds.add(call);
            return null;
          });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    fakeAsync((async) {
      platform.itself = false;
      final c = DefaultAlarmCoordinator(
        platform: platform,
        clock: clock,
        playback: Playback(autoPlay: false),
        startStation: (_) async {},
        rules: () => ruleList,
        streamTimeout: const Duration(seconds: 1),
      );

      unawaited(c.handleRing(ring()));
      async.elapse(const Duration(seconds: 8));

      expect(
        sounds.where((c) => c.method == 'SystemSound.play'),
        hasLength(3),
        reason: 'at 1 s, 4 s and 7 s',
      );
      _settled(async, c.dismiss(ruleList.first.id));
      unawaited(c.dispose());
      async.flushMicrotasks();
    });
  });

  test('without a stream the tone is replaced by a repeated beep', () {
    fakeAsync((async) {
      platform.itself = false;
      var beeps = 0;
      final c = build(Playback(autoPlay: false), beep: () async => beeps++);

      unawaited(c.handleRing(ring()));
      async.elapse(const Duration(seconds: 10));
      expect(beeps, 1, reason: 'first beep when the stream timeout expires');
      async.elapse(const Duration(seconds: 3));
      expect(beeps, 2);

      _settled(async, c.dismiss(ruleList.first.id));
      async.elapse(const Duration(seconds: 30));
      expect(beeps, 2, reason: 'dismissing ends the beep');
      unawaited(c.dispose());
      async.flushMicrotasks();
    });
  });

  test('a station that cannot be started leaves the tone ringing', () {
    fakeAsync((async) {
      final c = build(Playback(autoPlay: false), startFails: true);

      unawaited(c.handleRing(ring()));
      async.elapse(const Duration(seconds: 11));

      expect(platform.silenced, isEmpty);
      unawaited(c.dispose());
      async.flushMicrotasks();
    });
  });

  test('a window that cannot come to the front is not an error', () {
    fakeAsync((async) {
      final playback = Playback();
      final c = build(
        playback,
        bringToFront: () async => throw StateError('no window'),
      );

      unawaited(c.handleRing(ring()));
      async.flushMicrotasks();

      expect(playback.started, isNotEmpty);
      unawaited(c.dispose());
      async.flushMicrotasks();
    });
  });

  test('the station is already running: tone ends without a restart', () {
    fakeAsync((async) {
      final playback = _QuietVolumePlayback();
      _settled(async, playback.playingNow());
      final c = build(playback);

      unawaited(c.handleRing(ring()));
      async.flushMicrotasks();

      expect(platform.silenced, hasLength(1));
      unawaited(c.dispose());
      async.flushMicrotasks();
    });
  });

  test('the volume rises step by step up to the target', () {
    fakeAsync((async) {
      final playback = Playback();
      final c = build(playback, rampDuration: const Duration(seconds: 4));

      unawaited(c.handleRing(ring()));
      async.flushMicrotasks();
      for (var i = 0; i < 5; i++) {
        clock.advance(const Duration(seconds: 1));
        async.elapse(const Duration(seconds: 1));
      }

      expect(playback.volumes.first, 0.2);
      expect(playback.volumes.last, 0.7);
      expect(
        playback.volumes.where((v) => v > 0.2 && v < 0.7),
        isNotEmpty,
        reason: 'intermediate steps',
      );
      unawaited(c.dispose());
      async.flushMicrotasks();
    });
  });

  test('a tone that has ended meanwhile still gets the ramp', () {
    fakeAsync((async) {
      platform.state = AlarmRingState.ended;
      final playback = Playback();
      final c = build(playback);

      unawaited(c.handleRing(ring()));
      async.flushMicrotasks();

      expect(playback.volumes.last, 0.7);
      expect(platform.silenced, isEmpty, reason: 'nothing left to silence');
      unawaited(c.dispose());
      async.flushMicrotasks();
    });
  });

  test('a notification snooze ends the radio and the banner', () {
    fakeAsync((async) {
      platform.state = AlarmRingState.snoozed;
      final c = build(Playback());

      unawaited(c.handleRing(ring()));
      async.flushMicrotasks();

      expect(c.ringing.value, isNull);
      unawaited(c.dispose());
      async.flushMicrotasks();
    });
  });

  test('snoozing a rule that no longer exists changes nothing', () {
    fakeAsync((async) {
      final c = build(Playback());

      _settled(async, c.snooze('unknown'));

      expect(platform.scheduled, isEmpty);
      unawaited(c.dispose());
      async.flushMicrotasks();
    });
  });
}
