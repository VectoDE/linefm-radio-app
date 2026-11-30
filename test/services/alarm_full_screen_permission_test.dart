import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/services/alarm/alarm_android.dart';
import 'package:linefm_radio/services/alarm/alarm_permissions.dart';
import 'package:linefm_radio/services/alarm/alarm_texts.dart';

import '../support/test_doubles.dart';
import 'alarm_services_helpers.dart';

const MethodChannel _channel = MethodChannel('de.linefm.app/alarm_android');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<String> calls;

  void answer(Object? Function(MethodCall call) reply) {
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call.method);
      return reply(call);
    });
  }

  setUp(() => calls = <String>[]);
  tearDown(() => messenger.setMockMethodCallHandler(_channel, null));

  group('full-screen intent (Android 14+)', () {
    const gateway = SystemAlarmPermissionGateway();

    test('denied: status reports it, exact alarms stay independent', () async {
      answer(
        (call) => switch (call.method) {
          'canUseFullScreenIntent' => false,
          'canScheduleExactAlarms' => true,
          _ => null,
        },
      );
      final status = await alarmPermissionStatus(gateway, isAndroid: true);
      expect(status.fullScreenOk, isFalse);
      expect(status.exactOk, isTrue);
    });

    test('granted: status is fine', () async {
      answer((_) => true);
      final status = await alarmPermissionStatus(gateway, isAndroid: true);
      expect(status.fullScreenOk, isTrue);
    });

    test('native error counts as allowed, no crash', () async {
      answer((_) => throw PlatformException(code: 'boom'));
      expect(await gateway.canUseFullScreenIntent(), isTrue);
    });

    test('settings intent is opened only on Android', () async {
      answer((_) => null);
      await alarmOpenFullScreenSettings(gateway, isAndroid: false);
      expect(calls, isEmpty);
      await alarmOpenFullScreenSettings(gateway, isAndroid: true);
      expect(calls, <String>['openFullScreenIntentSettings']);
    });

    test('opening the settings survives a native error', () async {
      answer((_) => throw PlatformException(code: 'no-activity'));
      await alarmOpenFullScreenSettings(gateway, isAndroid: true);
      expect(calls, <String>['openFullScreenIntentSettings']);
    });

    test('denial does not stop the alarm from being scheduled', () async {
      answer((call) => call.method != 'canUseFullScreenIntent');
      expect(await gateway.canUseFullScreenIntent(), isFalse);
      final api = FakeAlarmApi();
      final platform = AndroidAlarmPlatform(
        clock: FakeClock(DateTime(2026, 11, 18, 6)),
        api: api,
        texts: AlarmTexts.german,
      );
      await platform.schedule(rule());
      // The package falls back to a high-priority notification by itself
      // when the system refuses the full-screen intent.
      expect(api.alarms, hasLength(1));
      expect(api.alarms.values.single.androidFullScreenIntent, isTrue);
    });
  });
}
