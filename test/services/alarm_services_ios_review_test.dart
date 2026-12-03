import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/alarm/alarm_schedule.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/alarm/alarm_ios.dart';
import 'package:linefm_radio/services/alarm/alarm_texts.dart';

import '../support/test_doubles.dart';
import 'alarm_services_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Wednesday, 18.11.2026, 06:00.
  final t0 = DateTime(2026, 11, 18, 6);

  group('IosAlarmPlatform', () {
    const channel = MethodChannel(IosAlarmPlatform.channelName);
    final calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return call.method == 'requestPermission' ? true : null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('schedule sends time, weekdays, texts and deep link', () async {
      final p = IosAlarmPlatform(texts: AlarmTexts.german);
      await p.schedule(rule(weekdays: <int>{5, 1}, hour: 6, minute: 45));
      expect(calls.map((c) => c.method), <String>[
        'requestPermission',
        'schedule',
      ]);
      final args = calls.last.arguments as Map<Object?, Object?>;
      expect(args['hour'], 6);
      expect(args['minute'], 45);
      expect(args['weekdays'], <int>[1, 5]);
      expect(
        args['url'],
        'linefm://play?station=${stationsCatalog.first.slug}',
      );
      expect(args['title'], 'LINEFM Wecker');
      expect(args['buttonText'], 'Radio');
    });

    test('usesAlarmKit asks the native side', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (call) async => call.method == 'usesAlarmKit',
          );
      expect(await IosAlarmPlatform().usesAlarmKit(), isTrue);
    });

    test('usesAlarmKit is false without an answer or channel', () async {
      expect(await IosAlarmPlatform().usesAlarmKit(), isFalse);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (call) async => throw PlatformException(code: 'x'),
          );
      expect(await IosAlarmPlatform().usesAlarmKit(), isFalse);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      expect(await IosAlarmPlatform().usesAlarmKit(), isFalse);
    });

    test('disabled rule and cancel remove the notifications', () async {
      final p = IosAlarmPlatform();
      await p.schedule(rule(enabled: false));
      expect(calls.single.method, 'cancel');
      expect((calls.single.arguments as Map)['id'], '1700000000000000');
    });

    test('missing native channel does not throw', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      final p = IosAlarmPlatform();
      await p.schedule(rule());
      await p.cancel('x');
    });
  });

  group('review findings', () {
    late FakePlatform platform;
    late FakeClock clock;
    late List<AlarmRule> ruleList;
    late List<AlarmRule> fired;

    setUp(() {
      platform = FakePlatform();
      clock = FakeClock(t0);
      ruleList = <AlarmRule>[rule()];
      fired = <AlarmRule>[];
    });

    int beeps = 0;

    DefaultAlarmCoordinator build(
      Playback playback, {
      Duration streamTimeout = const Duration(milliseconds: 30),
      Duration bannerTimeout = const Duration(minutes: 3),
      Future<void> Function(Station station)? startStation,
    }) => DefaultAlarmCoordinator(
      platform: platform,
      clock: clock,
      playback: playback,
      startStation: startStation ?? playback.playStation,
      rules: () => ruleList,
      onRuleFired: (u) async => fired.add(u),
      rampDuration: Duration.zero,
      streamTimeout: streamTimeout,
      bannerTimeout: bannerTimeout,
      beep: () async => beeps++,
    );

    test('2: deleted rule is unregistered together with snooze', () async {
      final c = build(Playback());
      await c.rescheduleAll(<AlarmRule>[rule(id: 'a'), rule(id: 'b')]);
      platform.cancelled.clear();
      await c.rescheduleAll(<AlarmRule>[rule(id: 'a')]);
      expect(platform.cancelled, <String>['b', 'b$snoozeSuffix']);
      expect(platform.orphanCalls.last, <String>{'a'});
      await c.dispose();
    });

    test('2: clear storage (empty list) unregisters everything', () async {
      final c = build(Playback());
      await c.rescheduleAll(<AlarmRule>[rule(id: 'a')]);
      platform.cancelled.clear();
      await c.rescheduleAll(const <AlarmRule>[]);
      expect(platform.cancelled, contains('a'));
      expect(platform.orphanCalls.last, isEmpty);
      await c.dispose();
    });

    test('3: offline the tone keeps ringing, no cancel', () async {
      final c = build(Playback(autoPlay: false));
      await c.handleRing(AlarmRing(ruleId: ruleList.first.id, handle: 1));
      expect(platform.silenced, isEmpty);
      expect(platform.cancelled, isEmpty);
      expect(fired.single.enabled, isFalse);
      await c.dispose();
    });

    test('4: missed one-off alarm is disabled instead of postponed', () async {
      final missed = rule().copyWith(firesAt: DateTime(2026, 11, 18, 5));
      final c = build(Playback());
      await c.rescheduleAll(<AlarmRule>[missed]);
      expect(fired.single.enabled, isFalse);
      expect(platform.scheduled, isEmpty);
      expect(AlarmSchedule.nextOccurrence(missed, t0), isNull);
      await c.dispose();
    });

    test('4: firesAt is set when switching on, anew on change', () {
      final created = AlarmSchedule.withFiresAt(
        <AlarmRule>[rule()],
        const <AlarmRule>[],
        t0,
      );
      expect(created.single.firesAt, DateTime(2026, 11, 18, 7));
      // Unchanged: stays, even if the time has moved on.
      final later = AlarmSchedule.withFiresAt(
        created,
        created,
        DateTime(2026, 11, 18, 8),
      );
      expect(later.single.firesAt, DateTime(2026, 11, 18, 7));
      // New time: new appointment.
      final moved = AlarmSchedule.withFiresAt(
        <AlarmRule>[created.single.copyWith(hour: 9)],
        created,
        t0,
      );
      expect(moved.single.firesAt, DateTime(2026, 11, 18, 9));
      // Recurring: no fixed appointment.
      final repeating = AlarmSchedule.withFiresAt(
        <AlarmRule>[
          created.single.copyWith(weekdays: <int>{1}),
        ],
        created,
        t0,
      );
      expect(repeating.single.firesAt, isNull);
      expect(
        AlarmRule.tryFromJson(created.single.toJson())!.firesAt,
        created.single.firesAt,
      );
    });

    test('5: another running station does not count as start', () async {
      final playback = Playback(autoPlay: false);
      await playback.playingOther();
      final c = build(playback);
      await c.handleRing(AlarmRing(ruleId: ruleList.first.id, handle: 1));
      expect(
        platform.silenced,
        isEmpty,
        reason: 'target station is not playing',
      );
      await c.dispose();
    });

    test('6: natively snoozed: radio off, appointment stays', () async {
      platform.state = AlarmRingState.snoozed;
      final playback = Playback();
      final c = build(playback, streamTimeout: const Duration(seconds: 5));
      await c.handleRing(AlarmRing(ruleId: ruleList.first.id, handle: 1));
      expect(platform.silenced, isEmpty);
      expect(playback.state.status, PlayerStatus.idle);
      expect(c.ringing.value, isNull);
      await c.dispose();
    });

    test('6: ringing shows the banner, off clears it', () async {
      final c = build(Playback());
      await c.handleRing(AlarmRing(ruleId: ruleList.first.id, handle: 1));
      expect(c.ringing.value?.ruleId, ruleList.first.id);
      await c.dismiss(ruleList.first.id);
      expect(c.ringing.value, isNull);
      await c.dispose();
    });

    test('B: snoozing during the station start stops the radio', () async {
      final playback = Playback();
      final gate = Completer<void>();
      final c = build(
        playback,
        startStation: (s) async {
          await gate.future;
          await playback.playStation(s);
        },
      );
      final ring = AlarmRing(ruleId: ruleList.first.id, handle: 1);
      final pending = c.handleRing(ring);
      await Future<void>.delayed(Duration.zero);
      await c.snooze(ruleList.first.id);
      gate.complete();
      await pending;
      expect(playback.state.status, PlayerStatus.idle);
      expect(
        playback.volumes.every((v) => v <= 0.2),
        isTrue,
        reason: 'no ramp after snoozing',
      );
      expect(
        platform.scheduled.any((r) => r.id.endsWith(snoozeSuffix)),
        isTrue,
      );
      await c.dispose();
    });

    test('B: snoozing while waiting: no beep (desktop)', () async {
      platform.itself = false;
      final c = build(Playback(autoPlay: false));
      final pending = c.handleRing(
        AlarmRing(ruleId: ruleList.first.id, handle: 1),
      );
      await Future<void>.delayed(Duration.zero);
      await c.snooze(ruleList.first.id);
      await pending;
      expect(beeps, 0);
      expect(c.ringing.value, isNull);
      await c.dispose();
    });

    test('B: off while waiting: no beep, banner gone', () async {
      platform.itself = false;
      final c = build(Playback(autoPlay: false));
      final pending = c.handleRing(
        AlarmRing(ruleId: ruleList.first.id, handle: 1),
      );
      await Future<void>.delayed(Duration.zero);
      await c.dismiss(ruleList.first.id);
      await pending;
      expect(beeps, 0);
      expect(c.ringing.value, isNull);
      await c.dispose();
    });

    test('C: after restart the snooze appointment stays on off', () async {
      final c1 = build(Playback());
      await c1.rescheduleAll(<AlarmRule>[rule()]);
      await c1.dispose();
      platform.cancelled.clear();
      // Process restart: new coordinator without prior state.
      final c2 = build(Playback());
      await c2.rescheduleAll(<AlarmRule>[rule(enabled: false)]);
      expect(platform.cancelled, isEmpty);
      await c2.dispose();
    });

    test('C: user switches off: snooze appointment is dropped', () async {
      final c = build(Playback());
      await c.rescheduleAll(<AlarmRule>[rule()]);
      await c.rescheduleAll(<AlarmRule>[rule(enabled: false)]);
      expect(platform.cancelled, <String>['${rule().id}$snoozeSuffix']);
      await c.dispose();
    });

    test(
      'D: without a stream banner and beep stay beyond the timeout',
      () async {
        platform.itself = false;
        final c = build(
          Playback(autoPlay: false),
          bannerTimeout: const Duration(milliseconds: 40),
        );
        await c.handleRing(AlarmRing(ruleId: ruleList.first.id, handle: 1));
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(c.ringing.value, isNotNull);
        expect(beeps, greaterThan(0));
        await c.dismiss(ruleList.first.id);
        expect(c.ringing.value, isNull);
        await c.dispose();
      },
    );

    test('D: when the stream runs, the banner hides', () async {
      final c = build(
        Playback(),
        bannerTimeout: const Duration(milliseconds: 40),
      );
      await c.handleRing(AlarmRing(ruleId: ruleList.first.id, handle: 1));
      expect(c.ringing.value, isNotNull);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(c.ringing.value, isNull);
      await c.dispose();
    });

    test('13: dispose of the coordinator disposes the platform', () async {
      final c = build(Playback());
      await c.dispose();
      expect(platform.disposed, isTrue);
    });
  });
}
