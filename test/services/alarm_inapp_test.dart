import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/alarm/alarm_inapp.dart';

import '../support/test_doubles.dart';
import 'alarm_services_helpers.dart';

void main() {
  // Wednesday, 18.11.2026, 06:00.
  final t0 = DateTime(2026, 11, 18, 6);
  const interval = Duration(seconds: 15);

  late FakeClock clock;
  late InAppAlarmPlatform platform;
  late List<AlarmRing> rings;

  setUp(() {
    clock = FakeClock(t0);
    platform = InAppAlarmPlatform(clock: clock);
    rings = <AlarmRing>[];
    platform.rings.listen(rings.add);
  });

  test('the app rings itself: no platform tone, no init work', () async {
    expect(platform.ringsItself, isFalse);
    await platform.init();
    await platform.dispose();
  });

  test('a ring is always reported as still ringing', () async {
    const ring = AlarmRing(ruleId: 'x');
    expect(await platform.ringState(ring), AlarmRingState.ringing);
    await platform.silence(ring);
    await platform.dispose();
  });

  testWidgets('a daily alarm rings when its time comes, every day', (
    tester,
  ) async {
    await platform.schedule(rule(weekdays: <int>{1, 2, 3, 4, 5, 6, 7}));

    clock.setTo(DateTime(2026, 11, 18, 6, 59, 50));
    await tester.pump(interval);
    expect(rings, isEmpty);

    clock.setTo(DateTime(2026, 11, 18, 7, 0, 5));
    await tester.pump(interval);
    expect(rings.map((r) => r.ruleId), <String>['1700000000000000']);

    clock.setTo(DateTime(2026, 11, 19, 7, 0, 5));
    await tester.pump(interval);
    expect(rings, hasLength(2));

    await platform.dispose();
  });

  testWidgets('a one-time alarm rings once and then removes itself', (
    tester,
  ) async {
    await platform.schedule(rule());
    clock.setTo(DateTime(2026, 11, 18, 7, 0, 5));
    await tester.pump(interval);
    expect(rings, hasLength(1));

    clock.setTo(DateTime(2026, 11, 19, 7, 0, 5));
    await tester.pump(interval);
    expect(rings, hasLength(1));
    await platform.dispose();
  });

  testWidgets('a disabled rule is dropped and stops the timer', (tester) async {
    final daily = rule(weekdays: <int>{1, 2, 3, 4, 5, 6, 7});
    await platform.schedule(daily);
    await platform.schedule(daily.copyWith(enabled: false));

    clock.setTo(DateTime(2026, 11, 18, 7, 0, 5));
    await tester.pump(interval);

    expect(rings, isEmpty);
    await platform.dispose();
  });

  testWidgets('scheduling the same rule again keeps the last check', (
    tester,
  ) async {
    final daily = rule(weekdays: <int>{1, 2, 3, 4, 5, 6, 7});
    await platform.schedule(daily);
    // The clock jumps over the ring time (sleep mode): the next check catches
    // it, and re-scheduling the unchanged rule in between must not hide it.
    clock.setTo(DateTime(2026, 11, 18, 7, 0, 5));
    await platform.schedule(daily);
    await tester.pump(interval);

    expect(rings, hasLength(1));
    await platform.dispose();
  });

  testWidgets('a changed rule starts counting from now', (tester) async {
    await platform.schedule(rule(weekdays: <int>{1, 2, 3, 4, 5, 6, 7}));
    clock.setTo(DateTime(2026, 11, 18, 7, 0, 5));
    await platform.schedule(
      rule(hour: 8, weekdays: <int>{1, 2, 3, 4, 5, 6, 7}),
    );
    await tester.pump(interval);

    expect(rings, isEmpty);
    await platform.dispose();
  });

  testWidgets('removing orphans keeps known rules and snooze repeats', (
    tester,
  ) async {
    final keep = rule(id: 'keep', weekdays: <int>{1, 2, 3, 4, 5, 6, 7});
    final drop = rule(id: 'drop', weekdays: <int>{1, 2, 3, 4, 5, 6, 7});
    final snoozed = rule(
      id: 'keep$snoozeSuffix',
      weekdays: <int>{1, 2, 3, 4, 5, 6, 7},
    );
    await platform.schedule(keep);
    await platform.schedule(drop);
    await platform.schedule(snoozed);

    await platform.removeOrphans(<String>{'keep'});
    clock.setTo(DateTime(2026, 11, 18, 7, 0, 5));
    await tester.pump(interval);

    expect(rings.map((r) => r.ruleId).toSet(), <String>{
      'keep',
      'keep$snoozeSuffix',
    });
    await platform.dispose();
  });

  testWidgets('cancelling the last rule stops the timer', (tester) async {
    final daily = rule(weekdays: <int>{1, 2, 3, 4, 5, 6, 7});
    await platform.schedule(daily);
    await platform.cancel(daily.id);

    clock.setTo(DateTime(2026, 11, 18, 7, 0, 5));
    await tester.pump(interval);

    expect(rings, isEmpty);
    await platform.dispose();
  });
}
