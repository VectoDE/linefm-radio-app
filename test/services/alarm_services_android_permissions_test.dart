import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/services/alarm/alarm_android.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/alarm/alarm_permissions.dart';
import 'package:linefm_radio/services/alarm/alarm_texts.dart';

import '../support/test_doubles.dart';
import 'alarm_services_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Wednesday, 18.11.2026, 06:00.
  final t0 = DateTime(2026, 11, 18, 6);

  group('AndroidAlarmPlatform (Review)', () {
    late FakeAlarmApi api;
    late AndroidAlarmPlatform platform;

    setUp(() {
      api = FakeAlarmApi();
      platform = AndroidAlarmPlatform(
        clock: FakeClock(t0),
        api: api,
        texts: AlarmTexts.german,
      );
    });

    test('A: occupied ID costs no appointment, next free number', () async {
      final daily = rule(weekdays: <int>{1, 2, 3, 4, 5, 6, 7});
      await platform.schedule(daily);
      final today = DateTime(2026, 11, 18, 7);
      final first = AndroidAlarmPlatform.idFor(daily.id, 0);
      expect(api.alarms[first]?.dateTime, today);
      final before = api.alarms.length;
      api.ringingIds.add(first); // ringing or snoozed: ID occupied
      await platform.schedule(daily);
      final atToday = api.alarms.values.where((a) => a.dateTime == today);
      expect(atToday.length, 2, reason: 'appointment today keeps a free ID');
      expect(
        api.alarms.values.any((a) => a.dateTime == DateTime(2026, 11, 19, 7)),
        isTrue,
        reason: 'following day does not drop out',
      );
      expect(api.alarms.length, before + 1);
    });

    test('2: orphaned alarms without a rule are stopped', () async {
      await platform.schedule(rule(id: 'keep'));
      await platform.schedule(rule(id: 'weg'));
      await platform.schedule(rule(id: 'x$snoozeSuffix'));
      await platform.removeOrphans(<String>{'keep', 'x'});
      expect(api.alarms.values.map((a) => a.payload).toSet(), <String?>{
        'keep',
        'x$snoozeSuffix',
      });
    });

    test('3: disabled rule does not stop a ringing alarm', () async {
      await platform.schedule(rule(weekdays: <int>{3}));
      final ringingId = api.alarms.keys.first;
      api.ringingIds.add(ringingId);
      await platform.schedule(rule(weekdays: <int>{3}, enabled: false));
      expect(api.alarms.keys, <int>[ringingId]);
    });

    test('6: natively snoozed appointment stays on rescheduling', () async {
      await platform.init();
      await platform.schedule(rule());
      final id = api.alarms.keys.single;
      api.snoozedController.add((id, DateTime(2026, 11, 18, 7, 9)));
      await Future<void>.delayed(Duration.zero);
      await platform.schedule(rule(enabled: false));
      expect(api.alarms.keys, <int>[id]);
    });

    test('6: silence stops only while it rings', () async {
      await platform.schedule(rule());
      final id = api.alarms.keys.single;
      final ring = AlarmRing(ruleId: rule().id, handle: id);
      await platform.silence(ring); // not ringing: delete nothing
      expect(api.alarms, isNotEmpty);
      api.ringingIds.add(id);
      await platform.silence(ring);
      expect(api.alarms, isEmpty);
    });

    test('6: ringState distinguishes ringing, snoozed, ended', () async {
      await platform.schedule(rule());
      final id = api.alarms.keys.single;
      final ring = AlarmRing(ruleId: rule().id, handle: id);
      expect(await platform.ringState(ring), AlarmRingState.snoozed);
      api.ringingIds.add(id);
      expect(await platform.ringState(ring), AlarmRingState.ringing);
      api.ringingIds.clear();
      api.alarms.clear();
      expect(await platform.ringState(ring), AlarmRingState.ended);
    });
  });

  group('permissions', () {
    test('non-Android: always allowed, no prompt', () async {
      final g = Gateway(exact: false);
      expect(await alarmPermissionCheck(g, isAndroid: false), isTrue);
      expect(g.notificationRequests, 0);
    });

    test(
      'Android without permission: false, notifications are requested',
      () async {
        final g = Gateway(exact: false);
        expect(await alarmPermissionCheck(g, isAndroid: true), isFalse);
        expect(g.notificationRequests, 1);
      },
    );

    test('Android with permission: true', () async {
      expect(
        await alarmPermissionCheck(Gateway(exact: true), isAndroid: true),
        isTrue,
      );
    });

    test('system setting opens only on Android', () async {
      final g = Gateway(exact: false);
      await alarmOpenSystemSettings(g, isAndroid: false);
      expect(g.opened, 0);
      await alarmOpenSystemSettings(g, isAndroid: true);
      expect(g.opened, 1);
    });
  });
}
