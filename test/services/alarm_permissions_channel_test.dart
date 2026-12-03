import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/features/alarm/alarm_hooks.dart';
import 'package:linefm_radio/services/alarm/alarm_permissions.dart';

import 'alarm_services_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('de.linefm.app/alarm_android');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const gateway = SystemAlarmPermissionGateway();
  final calls = <String>[];

  void answer(Future<Object?> Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, (call) {
      calls.add(call.method);
      return handler(call);
    });
  }

  setUp(calls.clear);
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  group('questions with a yes/no answer', () {
    test('the native answer is passed on', () async {
      answer((call) async => call.method == 'canScheduleExactAlarms');

      expect(await gateway.canScheduleExactAlarms(), isTrue);
      expect(await gateway.canUseFullScreenIntent(), isFalse);
      expect(calls, <String>[
        'canScheduleExactAlarms',
        'canUseFullScreenIntent',
      ]);
    });

    test('no answer counts as allowed', () async {
      answer((call) async => null);
      expect(await gateway.canScheduleExactAlarms(), isTrue);
    });

    test('a missing native side counts as allowed', () async {
      expect(await gateway.canScheduleExactAlarms(), isTrue);
    });

    test('a native error counts as allowed', () async {
      answer((call) async => throw PlatformException(code: 'denied'));
      expect(await gateway.canUseFullScreenIntent(), isTrue);
    });
  });

  group('commands', () {
    test('each one reaches the native side', () async {
      answer((call) async => null);

      await gateway.openExactAlarmSettings();
      await gateway.openFullScreenIntentSettings();
      await gateway.requestNotifications();

      expect(calls, <String>[
        'openExactAlarmSettings',
        'openFullScreenIntentSettings',
        'requestNotifications',
      ]);
    });

    test('a missing native side is silent', () async {
      await expectLater(gateway.openExactAlarmSettings(), completes);
      await expectLater(gateway.requestNotifications(), completes);
    });

    test('a native error is swallowed', () async {
      answer((call) async => throw PlatformException(code: 'failed'));
      await expectLater(gateway.openFullScreenIntentSettings(), completes);
    });
  });

  group('time or time zone changed', () {
    test('reads the marker', () async {
      answer((call) async => true);
      expect(await gateway.consumeRescheduleFlag(), isTrue);
    });

    test('no answer means nothing changed', () async {
      answer((call) async => null);
      expect(await gateway.consumeRescheduleFlag(), isFalse);
    });

    test('a missing native side means nothing changed', () async {
      expect(await gateway.consumeRescheduleFlag(), isFalse);
    });

    test('a native error means nothing changed', () async {
      answer((call) async => throw PlatformException(code: 'failed'));
      expect(await gateway.consumeRescheduleFlag(), isFalse);
    });
  });

  group('the running platform decides without an override', () {
    test('Android asks the native side', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final fake = Gateway(exact: false);

      expect(await alarmPermissionCheck(fake), isFalse);
      expect(fake.notificationRequests, 1);
      await alarmOpenSystemSettings(fake);
      expect(fake.opened, 1);
      expect(
        await alarmPermissionStatus(fake),
        const AlarmPermissionStatus(exactOk: false),
      );
      expect(await alarmConsumeRescheduleFlag(fake), isFalse);
      await alarmOpenFullScreenSettings(fake);
    });

    test('other platforms never ask and never open anything', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final fake = Gateway(exact: false);

      expect(await alarmPermissionCheck(fake), isTrue);
      expect(fake.notificationRequests, 0);
      await alarmOpenSystemSettings(fake);
      expect(fake.opened, 0);
      expect(await alarmPermissionStatus(fake), const AlarmPermissionStatus());
      expect(await alarmConsumeRescheduleFlag(fake), isFalse);
      await alarmOpenFullScreenSettings(fake);
    });
  });
}
