import 'package:alarm/alarm.dart';
import 'package:alarm/service/alarm_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/services/alarm/alarm_android.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/alarm/alarm_inapp.dart';
import 'package:linefm_radio/services/alarm/alarm_ios.dart';
import 'package:linefm_radio/services/alarm/alarm_platform_io.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_doubles.dart';
import 'alarm_services_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const pigeon = StandardMessageCodec();
  const fgbg = MethodChannel('com.ajinasokan.flutter_fgbg/events');
  final nativeCalls = <String>[];
  var nativeRinging = false;

  const apiCalls = <String>[
    'setAlarm',
    'stopAlarm',
    'stopAll',
    'isRinging',
    'getAlarmState',
    'getPendingAlarmEvents',
    'acknowledgeAlarmEvent',
    'disableWarningNotificationOnKill',
    'setWarningNotificationOnKill',
  ];

  void mockNative() {
    for (final name in apiCalls) {
      messenger.setMockMessageHandler(
        'dev.flutter.pigeon.alarm.AlarmApi.$name',
        (message) async {
          nativeCalls.add(name);
          final Object? result = switch (name) {
            'isRinging' => nativeRinging,
            'getPendingAlarmEvents' => <Object?>[],
            'getAlarmState' => 0,
            'acknowledgeAlarmEvent' ||
            'disableWarningNotificationOnKill' ||
            'setWarningNotificationOnKill' ||
            'stopAll' => null,
            _ => true,
          };
          return pigeon.encodeMessage(<Object?>[result]);
        },
      );
    }
    messenger.setMockMethodCallHandler(fgbg, (call) async => null);
  }

  setUp(() async {
    nativeCalls.clear();
    nativeRinging = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AlarmStorage.resetForTesting();
    Alarm.resetForTesting();
    mockNative();
  });

  tearDown(() {
    for (final name in apiCalls) {
      messenger.setMockMessageHandler(
        'dev.flutter.pigeon.alarm.AlarmApi.$name',
        null,
      );
    }
    messenger.setMockMethodCallHandler(fgbg, null);
    debugDefaultTargetPlatformOverride = null;
    AlarmStorage.resetForTesting();
  });

  AlarmSettings settings(int id, {DateTime? at}) => AlarmSettings(
    id: id,
    dateTime: at ?? DateTime.now().add(const Duration(hours: 1)),
    assetAudioPath: '',
    volumeSettings: const VolumeSettings.fixed(),
    notificationSettings: const NotificationSettings(title: 't', body: 'b'),
    payload: 'rule',
  );

  group('PackageAlarmApi talks to the alarm package', () {
    const api = PackageAlarmApi();

    test('set, list and stop', () async {
      expect(await api.set(settings(10)), isTrue);
      expect((await api.getAlarms()).map((a) => a.id), <int>[10]);

      expect(await api.stop(10), isTrue);
      expect(await api.getAlarms(), isEmpty);
      expect(nativeCalls, containsAll(<String>['setAlarm', 'stopAlarm']));
    });

    test('isRinging asks the native side', () async {
      expect(await api.isRinging(10), isFalse);
      nativeRinging = true;
      expect(await api.isRinging(10), isTrue);
    });

    test('ringing alarms come as a list', () async {
      final first = api.ringing.firstWhere((list) => list.isNotEmpty);
      Alarm.alarmRang(settings(7));

      expect((await first).map((a) => a.id), <int>[7]);
    });

    test('only a native snooze counts as snoozed', () {
      final at = DateTime(2026, 11, 18, 7, 9);
      final recorded = DateTime(2026, 11, 18, 7);

      expect(
        PackageAlarmApi.snoozeOf(
          AlarmMoved(
            id: 3,
            cause: AlarmEventCause.snooze,
            recordedAt: recorded,
            nextRingAt: at,
          ),
        ),
        (3, at),
      );
      expect(
        PackageAlarmApi.snoozeOf(
          AlarmMoved(
            id: 3,
            cause: AlarmEventCause.platformRefusal,
            recordedAt: recorded,
            nextRingAt: at,
          ),
        ),
        isNull,
      );
      expect(
        PackageAlarmApi.snoozeOf(
          AlarmDropped(
            id: 3,
            cause: AlarmEventCause.snooze,
            recordedAt: recorded,
            scheduledFor: at,
          ),
        ),
        isNull,
      );
    });

    test('snoozes are picked out of the event stream', () async {
      final at = DateTime(2026, 11, 18, 7, 9);
      final recorded = DateTime(2026, 11, 18, 7);

      final snoozes = await PackageAlarmApi.snoozesOf(
        Stream<AlarmEvent>.fromIterable(<AlarmEvent>[
          AlarmDropped(
            id: 1,
            cause: AlarmEventCause.staleAtBoot,
            recordedAt: recorded,
            scheduledFor: at,
          ),
          AlarmMoved(
            id: 2,
            cause: AlarmEventCause.snooze,
            recordedAt: recorded,
            nextRingAt: at,
          ),
        ]),
      ).toList();

      expect(snoozes, <(int, DateTime)>[(2, at)]);
    });

    test('the snooze stream can be listened to', () async {
      final sub = api.snoozed.listen((_) {});
      await sub.cancel();
    });
  });

  group('alarm platform of this device', () {
    final clock = FakeClock(DateTime(2026, 11, 18, 6));

    test('Android uses the alarm package', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(createAlarmPlatform(clock: clock), isA<AndroidAlarmPlatform>());
    });

    test('iOS uses the system notification', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(createAlarmPlatform(clock: clock), isA<IosAlarmPlatform>());
    });

    test('everything else rings from inside the app', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      expect(createAlarmPlatform(clock: clock), isA<InAppAlarmPlatform>());
    });

    test('init does nothing off Android', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      await initAlarmPlatform();
      expect(nativeCalls, isEmpty);
    });

    test('init starts the package on Android', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await initAlarmPlatform();
      expect(nativeCalls, contains('getPendingAlarmEvents'));
    });
  });

  group('AndroidAlarmPlatform on the real package', () {
    test('rings reach the coordinator with the rule id', () async {
      final platform = AndroidAlarmPlatform(
        clock: FakeClock(DateTime(2026, 11, 18, 6)),
      );
      final rings = <AlarmRing>[];
      final sub = platform.rings.listen(rings.add);
      await platform.init();

      Alarm.alarmRang(settings(9));
      await Future<void>.delayed(Duration.zero);

      expect(rings.single.ruleId, 'rule');
      await sub.cancel();
      await platform.dispose();
    });
  });

  group('AndroidAlarmPlatform edge cases', () {
    final now = DateTime(2026, 11, 18, 6);

    AlarmSettings plain(int id, {String? payload}) => AlarmSettings(
      id: id,
      dateTime: now.add(const Duration(hours: 1)),
      assetAudioPath: '',
      volumeSettings: const VolumeSettings.fixed(),
      notificationSettings: const NotificationSettings(title: 't', body: 'b'),
      payload: payload,
    );

    test('a ringing alarm without a rule id is ignored', () async {
      final api = FakeAlarmApi();
      final platform = AndroidAlarmPlatform(clock: FakeClock(now), api: api);
      final rings = <AlarmRing>[];
      final sub = platform.rings.listen(rings.add);

      api.ringingController.add(<AlarmSettings>[
        plain(1),
        plain(2, payload: ''),
        plain(3, payload: 'rule'),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(rings.map((r) => r.handle), <int>[3]);
      await sub.cancel();
      await platform.dispose();
    });

    test('the platform plays its own tone', () {
      expect(
        AndroidAlarmPlatform(
          clock: FakeClock(now),
          api: FakeAlarmApi(),
        ).ringsItself,
        isTrue,
      );
    });

    test('a ring without an alarm id counts as ended', () async {
      final platform = AndroidAlarmPlatform(
        clock: FakeClock(now),
        api: FakeAlarmApi(),
      );

      expect(
        await platform.ringState(const AlarmRing(ruleId: 'x')),
        AlarmRingState.ended,
      );
    });

    test(
      'when every occurrence number is taken nothing more is planned',
      () async {
        final api = FakeAlarmApi();
        final r = rule(weekdays: <int>{1, 2, 3, 4, 5, 6, 7});
        for (var slot = 0; slot < 256; slot++) {
          final id = AndroidAlarmPlatform.idFor(r.id, slot);
          api.alarms[id] = plain(id, payload: r.id);
          api.ringingIds.add(id);
        }
        final platform = AndroidAlarmPlatform(clock: FakeClock(now), api: api);

        await platform.schedule(r);

        expect(api.alarms, hasLength(256), reason: 'nothing added or removed');
      },
    );

    test('an occurrence the package refuses is only logged', () async {
      final api = _RefusingApi();
      final platform = AndroidAlarmPlatform(clock: FakeClock(now), api: api);

      await platform.schedule(rule());

      expect(api.alarms, isEmpty);
    });
  });
}

class _RefusingApi extends FakeAlarmApi {
  @override
  Future<bool> set(AlarmSettings settings) async => false;
}
