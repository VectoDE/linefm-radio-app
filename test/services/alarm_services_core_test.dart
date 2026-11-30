import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/alarm/alarm_android.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/alarm/alarm_inapp.dart';
import 'package:linefm_radio/services/alarm/alarm_texts.dart';

import '../support/test_doubles.dart';
import 'alarm_services_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Wednesday, 18.11.2026, 06:00.
  final t0 = DateTime(2026, 11, 18, 6);

  group('AndroidAlarmPlatform', () {
    late FakeAlarmApi api;
    late FakeClock clock;
    late AndroidAlarmPlatform platform;

    setUp(() {
      api = FakeAlarmApi();
      clock = FakeClock(t0);
      platform = AndroidAlarmPlatform(
        clock: clock,
        api: api,
        texts: AlarmTexts.german,
      );
    });

    test(
      'one-off alarm schedules exactly one appointment with system tone',
      () async {
        await platform.schedule(rule());
        expect(api.alarms, hasLength(1));
        final a = api.alarms.values.single;
        expect(a.dateTime, DateTime(2026, 11, 18, 7));
        expect(a.assetAudioPath, isNull, reason: 'decision 40: system tone');
        expect(a.payload, '1700000000000000');
        expect(a.androidSnoozeDuration, const Duration(minutes: 9));
        expect(a.androidFullScreenIntent, isTrue);
        expect(a.androidStopAlarmOnTermination, isFalse);
        expect(a.androidAlarmClock, isTrue);
      },
    );

    test(
      'reboot only re-arms: a missed occurrence does not ring at boot',
      () async {
        await platform.schedule(rule(weekdays: <int>{1, 5}));
        expect(api.alarms, isNotEmpty);
        for (final a in api.alarms.values) {
          expect(
            a.androidStaleAfter,
            AndroidAlarmPlatform.bootStaleAfter,
            reason: 'boot must not start the media service for a due alarm',
          );
        }
        expect(
          AndroidAlarmPlatform.bootStaleAfter,
          const Duration(seconds: 30),
        );
      },
    );

    test('weekdays: appointments of the next 21 days, unique IDs', () async {
      // Mon and Fri
      await platform.schedule(rule(weekdays: <int>{1, 5}));
      final times = api.alarms.values.map((a) => a.dateTime).toList()..sort();
      expect(times.first, DateTime(2026, 11, 20, 7)); // Freitag
      expect(times, hasLength(6)); // 20., 23., 27., 30.11., 4., 7.12.
      expect(times.every((t) => t.hour == 7 && t.minute == 0), isTrue);
      expect(api.alarms.keys.toSet(), hasLength(6));
      expect(api.alarms.keys.map(AndroidAlarmPlatform.keyOfId).toSet(), <int>{
        AndroidAlarmPlatform.keyOf('1700000000000000'),
      });
    });

    test('rescheduling replaces instead of duplicating', () async {
      await platform.schedule(rule(weekdays: <int>{1, 5}));
      await platform.schedule(rule(weekdays: <int>{1, 5}, hour: 8));
      expect(api.alarms, hasLength(6));
      expect(api.alarms.values.every((a) => a.dateTime.hour == 8), isTrue);
    });

    test('disabled rule schedules nothing and cleans up', () async {
      await platform.schedule(rule());
      await platform.schedule(rule(enabled: false));
      expect(api.alarms, isEmpty);
    });

    test('scheduling spares a ringing alarm of the rule', () async {
      await platform.schedule(rule(weekdays: <int>{3}));
      final ringingId = api.alarms.keys.first;
      api.ringingIds.add(ringingId);
      await platform.schedule(rule(weekdays: <int>{3}));
      expect(api.alarms.containsKey(ringingId), isTrue);
      // new appointments get different IDs
      expect(api.alarms.length, greaterThan(1));
    });

    test('cancel removes all appointments of the rule, others stay', () async {
      await platform.schedule(rule(weekdays: <int>{1, 5}));
      await platform.schedule(rule(id: '42'));
      await platform.cancel('1700000000000000');
      expect(api.alarms.values.map((a) => a.payload).toSet(), <String?>{'42'});
    });

    test('reports ringing alarms with rule ID from the payload', () async {
      final got = <AlarmRing>[];
      final sub = platform.rings.listen(got.add);
      await platform.schedule(rule());
      api.ringingController.add(api.alarms.values.toList());
      await Future<void>.delayed(Duration.zero);
      expect(got.single.ruleId, '1700000000000000');
      expect(got.single.handle, api.alarms.keys.single);
      await sub.cancel();
      api.ringingIds.add(got.single.handle!);
      await platform.silence(got.single);
      expect(api.alarms, isEmpty);
    });
  });

  group('InAppAlarmPlatform', () {
    late FakeClock clock;
    late InAppAlarmPlatform platform;
    late List<AlarmRing> rings;
    late StreamSubscription<AlarmRing> sub;

    setUp(() {
      clock = FakeClock(t0);
      platform = InAppAlarmPlatform(clock: clock);
      rings = <AlarmRing>[];
      sub = platform.rings.listen(rings.add);
    });

    tearDown(() async {
      await sub.cancel();
      await platform.dispose();
    });

    Future<void> pump() => Future<void>.delayed(Duration.zero);

    test('rings as soon as the time is reached, exactly once', () async {
      await platform.schedule(rule());
      clock.setTo(DateTime(2026, 11, 18, 6, 59, 50));
      platform.check();
      await pump();
      expect(rings, isEmpty);
      clock.setTo(DateTime(2026, 11, 18, 7, 0, 5));
      platform.check();
      await pump();
      expect(rings.single.ruleId, '1700000000000000');
      clock.setTo(DateTime(2026, 11, 18, 7, 0, 20));
      platform.check();
      await pump();
      expect(rings, hasLength(1), reason: 'one-off: no second ring');
    });

    test('catches a sleep state (appointment between two checks)', () async {
      await platform.schedule(rule(weekdays: <int>{3}));
      clock.setTo(DateTime(2026, 11, 18, 9)); // two hours later
      platform.check();
      await pump();
      expect(rings, hasLength(1));
    });

    test('newly set alarm does not ring for the past', () async {
      clock.setTo(DateTime(2026, 11, 18, 8)); // 07:00 has already passed
      await platform.schedule(rule());
      clock.setTo(DateTime(2026, 11, 18, 8, 0, 15));
      platform.check();
      await pump();
      expect(rings, isEmpty);
    });

    test('recurring rings again on the next matching day', () async {
      await platform.schedule(rule(weekdays: <int>{3, 4}));
      clock.setTo(DateTime(2026, 11, 18, 7, 0, 5));
      platform.check();
      clock.setTo(DateTime(2026, 11, 19, 7, 0, 5));
      platform.check();
      await pump();
      expect(rings, hasLength(2));
    });

    test('cancel stops the alarm', () async {
      await platform.schedule(rule());
      await platform.cancel('1700000000000000');
      clock.setTo(DateTime(2026, 11, 18, 7, 1));
      platform.check();
      await pump();
      expect(rings, isEmpty);
    });
  });

  group('DefaultAlarmCoordinator', () {
    late FakePlatform platform;
    late FakeClock clock;
    late List<AlarmRule> ruleList;
    late List<AlarmRule> fired;
    late List<Station> startedByApp;

    setUp(() {
      platform = FakePlatform();
      clock = FakeClock(t0);
      ruleList = <AlarmRule>[rule()];
      fired = <AlarmRule>[];
      startedByApp = <Station>[];
    });

    DefaultAlarmCoordinator build(
      Playback playback, {
      Duration streamTimeout = const Duration(seconds: 45),
    }) => DefaultAlarmCoordinator(
      platform: platform,
      clock: clock,
      playback: playback,
      startStation: (s) async {
        startedByApp.add(s);
        await playback.playStation(s);
      },
      rules: () => ruleList,
      onRuleFired: (u) async => fired.add(u),
      rampDuration: Duration.zero,
      streamTimeout: streamTimeout,
    );

    test(
      'ringing: station starts, tone ends only when the stream runs',
      () async {
        final playback = Playback();
        final c = build(playback);
        final ring = AlarmRing(ruleId: ruleList.first.id, handle: 5, at: t0);
        await c.handleRing(ring);
        expect(startedByApp.single, stationsCatalog.first);
        expect(platform.silenced.single, ring);
        expect(playback.volumes.first, 0.2, reason: 'ramp starts quietly');
        expect(
          playback.volumes.last,
          0.7,
          reason: 'ramp ends at the target value',
        );
        await c.dispose();
      },
    );

    test('one-off alarm switches itself off after ringing', () async {
      final c = build(Playback());
      await c.handleRing(AlarmRing(ruleId: ruleList.first.id, handle: 1));
      expect(fired.single.enabled, isFalse);
      expect(
        platform.cancelled,
        isEmpty,
        reason: 'no cancel: a ringing tone must not fall silent',
      );
      await c.dispose();
    });

    test('recurring alarm reschedules and stays active', () async {
      ruleList = <AlarmRule>[
        rule(weekdays: <int>{3}),
      ];
      final c = build(Playback());
      await c.handleRing(AlarmRing(ruleId: ruleList.first.id, handle: 1));
      expect(fired, isEmpty);
      expect(platform.scheduled.single, ruleList.first);
      await c.dispose();
    });

    test('stream does not start: alarm tone keeps ringing', () async {
      final c = build(
        Playback(autoPlay: false),
        streamTimeout: const Duration(milliseconds: 30),
      );
      await c.handleRing(AlarmRing(ruleId: ruleList.first.id, handle: 1));
      expect(platform.silenced, isEmpty, reason: 'no silent oversleeping');
      await c.dispose();
    });

    test('stream starts later: tone then ends', () async {
      final playback = Playback(autoPlay: false);
      final c = build(playback);
      final done = c.handleRing(
        AlarmRing(ruleId: ruleList.first.id, handle: 1),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(platform.silenced, isEmpty);
      await playback.playingNow();
      await done;
      expect(platform.silenced, hasLength(1));
      await c.dispose();
    });

    test('double-reported ringing is processed only once', () async {
      final c = build(Playback());
      final ring = AlarmRing(ruleId: ruleList.first.id, handle: 1, at: t0);
      await c.handleRing(ring);
      await c.handleRing(ring);
      expect(startedByApp, hasLength(1));
      await c.dispose();
    });

    test('rule deleted in the meantime: tone ends, no station', () async {
      ruleList = <AlarmRule>[];
      final c = build(Playback());
      await c.handleRing(const AlarmRing(ruleId: 'weg', handle: 9));
      expect(startedByApp, isEmpty);
      expect(platform.silenced, hasLength(1));
      await c.dispose();
    });

    test('rescheduleAll schedules active and removes disabled rules', () async {
      final c = build(Playback());
      await c.rescheduleAll(<AlarmRule>[
        rule(id: 'a'),
        rule(id: 'b', enabled: false),
      ]);
      expect(platform.scheduled.map((r) => r.id), <String>['a', 'b']);
      expect(platform.cancelled, isEmpty);
      await c.dispose();
    });

    test('snoozing: playback stops, repeat in 9 minutes', () async {
      clock.setTo(DateTime(2026, 11, 18, 7, 0, 20));
      ruleList = <AlarmRule>[rule(enabled: false)]; // one-off already fired
      final playback = Playback();
      await playback.playStation(stationsCatalog.first);
      final c = build(playback);
      await c.snooze(ruleList.first.id);
      expect(playback.state.status, PlayerStatus.idle);
      final snoozed = platform.scheduled.single;
      expect(snoozed.id, '${ruleList.first.id}$snoozeSuffix');
      expect(snoozed.enabled, isTrue);
      expect(snoozed.repeats, isFalse);
      // 07:00:20 + 9 min = 07:09:20, rounded up to the full minute.
      expect(snoozed.hour, 7);
      expect(snoozed.minute, 10);
      await c.dispose();
    });

    test('ringing of a snooze repeat uses the base rule', () async {
      final c = build(Playback());
      await c.handleRing(
        AlarmRing(ruleId: '${ruleList.first.id}$snoozeSuffix', handle: 3),
      );
      expect(startedByApp, hasLength(1));
      expect(fired, isEmpty, reason: 'base rule has already been handled');
      await c.dispose();
    });

    test('dismiss removes snooze and reschedules recurring ones', () async {
      ruleList = <AlarmRule>[
        rule(weekdays: <int>{3}),
      ];
      final c = build(Playback());
      await c.snooze(ruleList.first.id);
      platform.scheduled.clear();
      await c.dismiss(ruleList.first.id);
      expect(platform.cancelled, contains('${ruleList.first.id}$snoozeSuffix'));
      expect(platform.scheduled.single, ruleList.first);
      await c.dispose();
    });
  });
}
