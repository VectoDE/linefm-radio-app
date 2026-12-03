import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/alarm/alarm_ios.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(IosAlarmPlatform.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('the system rings, so the app reports no rings and plays no tone', () {
    final platform = IosAlarmPlatform();
    expect(platform.ringsItself, isFalse);
    expect(platform.rings, emitsDone);
  });

  test(
    'a ring is always reported as ringing, init and dispose are idle',
    () async {
      final platform = IosAlarmPlatform();
      const ring = AlarmRing(ruleId: 'x');

      await platform.init();
      await platform.silence(ring);
      expect(await platform.ringState(ring), AlarmRingState.ringing);
      await platform.dispose();

      expect(calls, isEmpty);
    },
  );

  test('orphans: only the known rule ids are retained', () async {
    await IosAlarmPlatform().removeOrphans(<String>{'a', 'b'});

    expect(calls.single.method, 'retain');
    expect((calls.single.arguments as Map<Object?, Object?>)['ids'], <String>[
      'a',
      'b',
    ]);
  });

  test('orphans: a missing native channel is not an error', () async {
    messenger.setMockMethodCallHandler(channel, null);

    await expectLater(
      IosAlarmPlatform().removeOrphans(<String>{'a'}),
      completes,
    );
  });
}
