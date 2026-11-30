import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/local_schedule.dart';
import 'package:linefm_radio/domain/schedule_slot.dart';

DateTime Function(DateTime) _fixed(int hours) =>
    (utc) => utc.add(Duration(hours: hours));

void main() {
  const wed18 = ScheduleSlot(
    name: 'Show',
    day: ScheduleDay.wed,
    startHour: 18,
    endHour: 20,
  );

  group('LocalSchedule.week', () {
    test('winter: Berlin 18:00 is 17:00 UTC', () {
      final result = LocalSchedule.week(
        const <ScheduleSlot>[wed18],
        DateTime.utc(2026, 1, 14, 12),
        toLocal: _fixed(0),
      );
      expect(result.single.start, DateTime.utc(2026, 1, 14, 17));
      expect(result.single.end, DateTime.utc(2026, 1, 14, 19));
      expect(result.single.weekday, DateTime.wednesday);
    });

    test('summer: Berlin 18:00 is 16:00 UTC', () {
      final result = LocalSchedule.week(
        const <ScheduleSlot>[wed18],
        DateTime.utc(2026, 7, 15, 12),
        toLocal: _fixed(0),
      );
      expect(result.single.start, DateTime.utc(2026, 7, 15, 16));
    });

    test('a zone far east moves the block to the next local day', () {
      const lateSun = ScheduleSlot(
        name: 'Late',
        day: ScheduleDay.sun,
        startHour: 20,
      );
      // Berlin winter 20:00 = 19:00 UTC = 04:00 next day at UTC+9.
      final result = LocalSchedule.week(
        const <ScheduleSlot>[lateSun],
        DateTime.utc(2026, 1, 14, 12),
        toLocal: _fixed(9),
      );
      expect(result.single.weekday, DateTime.monday);
      expect(result.single.start.hour, 4);
      expect(result.single.end, isNull);
    });

    test('a zone far west moves the block to the previous local day', () {
      const earlyMon = ScheduleSlot(
        name: 'Early',
        day: ScheduleDay.mon,
        startHour: 1,
        endHour: 3,
      );
      final result = LocalSchedule.week(
        const <ScheduleSlot>[earlyMon],
        DateTime.utc(2026, 1, 14, 12),
        toLocal: _fixed(-5),
      );
      // 01:00 CET = 00:00 UTC = 19:00 on Sunday at UTC-5.
      expect(result.single.weekday, DateTime.sunday);
      expect(result.single.start.hour, 19);
    });

    test('spring-forward week: blocks use the offset of their own day', () {
      const sat = ScheduleSlot(
        name: 'Sat',
        day: ScheduleDay.sat,
        startHour: 18,
      );
      const sun = ScheduleSlot(
        name: 'Sun',
        day: ScheduleDay.sun,
        startHour: 18,
      );
      const skipped = ScheduleSlot(
        name: 'Skipped',
        day: ScheduleDay.sun,
        startHour: 2,
      );
      // Switch on Sunday 29 March 2026, 01:00 UTC.
      final result = LocalSchedule.week(
        const <ScheduleSlot>[sun, sat, skipped],
        DateTime.utc(2026, 3, 25, 12),
        toLocal: _fixed(0),
      );
      expect(result.map((e) => e.name), <String>['Sat', 'Skipped', 'Sun']);
      expect(result[0].start, DateTime.utc(2026, 3, 28, 17));
      expect(result[1].start, DateTime.utc(2026, 3, 29, 1));
      expect(result[2].start, DateTime.utc(2026, 3, 29, 16));
    });

    test('fall-back week: the repeated hour resolves to its first pass', () {
      const night = ScheduleSlot(
        name: 'Night',
        day: ScheduleDay.sun,
        startHour: 2,
        endHour: 4,
      );
      final result = LocalSchedule.week(
        const <ScheduleSlot>[night],
        DateTime.utc(2026, 10, 21, 12),
        toLocal: _fixed(0),
      );
      // 25 October 2026: 02:00 CEST = 00:00 UTC; 04:00 CET = 03:00 UTC.
      expect(result.single.start, DateTime.utc(2026, 10, 25));
      expect(result.single.end, DateTime.utc(2026, 10, 25, 3));
    });

    test('sorts by local weekday and time, ties by name', () {
      const a = ScheduleSlot(name: 'B', day: ScheduleDay.tue, startHour: 9);
      const b = ScheduleSlot(name: 'A', day: ScheduleDay.tue, startHour: 9);
      const c = ScheduleSlot(name: 'C', day: ScheduleDay.mon, startHour: 23);
      final result = LocalSchedule.week(
        const <ScheduleSlot>[a, b, c],
        DateTime.utc(2026, 1, 14, 12),
        toLocal: _fixed(0),
      );
      expect(result.map((e) => e.name), <String>['C', 'A', 'B']);
    });

    test('empty list stays empty', () {
      expect(
        LocalSchedule.week(const <ScheduleSlot>[], DateTime.utc(2026)),
        isEmpty,
      );
    });
  });
}
