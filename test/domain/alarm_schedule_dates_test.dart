import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/alarm/alarm_schedule.dart';

import 'alarm_schedule_helpers.dart';

void main() {
  // 18.11.2026 is a Wednesday.
  final wed = DateTime(2026, 11, 18, 12);

  test('test date is a Wednesday', () {
    expect(wed.weekday, DateTime.wednesday);
  });

  group('one-off (without weekdays)', () {
    test('today, if the time is still ahead', () {
      expect(
        AlarmSchedule.nextOccurrence(rule(hour: 18), wed),
        DateTime(2026, 11, 18, 18),
      );
    });

    test('tomorrow, if the time has passed', () {
      expect(
        AlarmSchedule.nextOccurrence(rule(), wed),
        DateTime(2026, 11, 19, 7),
      );
    });

    test('exactly now counts as passed (strictly after now)', () {
      expect(
        AlarmSchedule.nextOccurrence(rule(hour: 12), wed),
        DateTime(2026, 11, 19, 12),
      );
      expect(
        AlarmSchedule.nextOccurrence(
          rule(hour: 12),
          wed.subtract(const Duration(seconds: 1)),
        ),
        wed,
      );
    });

    test('disabled yields null', () {
      expect(AlarmSchedule.nextOccurrence(rule(enabled: false), wed), isNull);
    });
  });

  group('weekdays', () {
    test('Monday to Friday: Friday evening jumps to Monday', () {
      final fri = DateTime(2026, 11, 20, 20);
      expect(fri.weekday, DateTime.friday);
      final next = AlarmSchedule.nextOccurrence(
        rule(weekdays: <int>{1, 2, 3, 4, 5}),
        fri,
      )!;
      expect(next, DateTime(2026, 11, 23, 7));
      expect(next.weekday, DateTime.monday);
    });

    test('Wednesday rule on Wednesday after the time: in 7 days', () {
      expect(
        AlarmSchedule.nextOccurrence(rule(weekdays: <int>{3}), wed),
        DateTime(2026, 11, 25, 7),
      );
    });

    test('Wednesday rule on Wednesday before the time: today', () {
      expect(
        AlarmSchedule.nextOccurrence(rule(hour: 18, weekdays: <int>{3}), wed),
        DateTime(2026, 11, 18, 18),
      );
    });

    test('Sunday (7) and weekend', () {
      final next = AlarmSchedule.nextOccurrence(
        rule(weekdays: <int>{6, 7}),
        wed,
      )!;
      expect(next, DateTime(2026, 11, 21, 7));
      expect(next.weekday, DateTime.saturday);
      expect(
        AlarmSchedule.nextOccurrence(rule(weekdays: <int>{7}), wed)!.weekday,
        DateTime.sunday,
      );
    });

    test('weekdays outside 1..7 never match', () {
      expect(
        AlarmSchedule.nextOccurrence(rule(weekdays: <int>{0, 8}), wed),
        isNull,
      );
    });
  });

  group('midnight and calendar boundaries', () {
    test('00:00 from 23:59: next day', () {
      expect(
        AlarmSchedule.nextOccurrence(
          rule(hour: 0),
          DateTime(2026, 11, 18, 23, 59),
        ),
        DateTime(2026, 11, 19),
      );
    });

    test('00:00 exactly at 00:00: only on the following day', () {
      expect(
        AlarmSchedule.nextOccurrence(rule(hour: 0), DateTime(2026, 11, 19)),
        DateTime(2026, 11, 20),
      );
    });

    test('23:59 alarm at 23:58', () {
      expect(
        AlarmSchedule.nextOccurrence(
          rule(hour: 23, minute: 59),
          DateTime(2026, 11, 18, 23, 58),
        ),
        DateTime(2026, 11, 18, 23, 59),
      );
    });

    test('year and month change', () {
      expect(
        AlarmSchedule.nextOccurrence(rule(), DateTime(2026, 12, 31, 23)),
        DateTime(2027, 1, 1, 7),
      );
      expect(
        AlarmSchedule.nextOccurrence(rule(), DateTime(2027, 2, 28, 8)),
        DateTime(2027, 3, 1, 7),
      );
      expect(
        AlarmSchedule.nextOccurrence(rule(), DateTime(2028, 2, 28, 8)),
        DateTime(2028, 2, 29, 7),
      );
    });
  });

  group('clock change (zone-independent properties)', () {
    test(
      'daily 07:00 always hits 07:00 local time around both clock changes',
      () {
        final starts = <DateTime>[
          for (var d = 20; d <= 31; d++) DateTime(2027, 3, d, 12),
          for (var d = 1; d <= 5; d++) DateTime(2027, 4, d, 12),
          for (var d = 20; d <= 31; d++) DateTime(2027, 10, d, 12),
          for (var d = 1; d <= 5; d++) DateTime(2027, 11, d, 12),
        ];
        for (final from in starts) {
          final next = AlarmSchedule.nextOccurrence(rule(), from)!;
          expect(next.hour, 7, reason: 'from $from');
          expect(next.minute, 0, reason: 'from $from');
          expect(next.isAfter(from), isTrue);
          final gap = next.difference(from);
          // 19 h to the next 07:00, +/- 1 h daylight saving change.
          expect(gap, greaterThanOrEqualTo(const Duration(hours: 18)));
          expect(gap, lessThanOrEqualTo(const Duration(hours: 20)));
        }
      },
    );

    test('weekly alarm keeps its time across the clock change', () {
      var cursor = DateTime(2027, 3);
      final r = rule(hour: 6, minute: 45, weekdays: <int>{1});
      for (var i = 0; i < 6; i++) {
        final next = AlarmSchedule.nextOccurrence(r, cursor)!;
        expect(next.weekday, DateTime.monday);
        expect(next.hour, 6);
        expect(next.minute, 45);
        cursor = next;
      }
    });
  });

  group(
    'clock change Europe/Berlin',
    skip: isEuropeanZone ? false : 'time zone of the machine has no EU rule',
    () {
      test('March: 07:00 is 22 hours after 08:00 the day before', () {
        final next = AlarmSchedule.nextOccurrence(
          rule(),
          DateTime(2027, 3, 27, 8),
        )!;
        expect(next, DateTime(2027, 3, 28, 7));
        expect(
          next.difference(DateTime(2027, 3, 27, 8)),
          const Duration(hours: 22),
        );
      });

      test('October: 07:00 is 24 hours after 08:00 the day before', () {
        final next = AlarmSchedule.nextOccurrence(
          rule(),
          DateTime(2026, 10, 24, 8),
        )!;
        expect(next, DateTime(2026, 10, 25, 7));
        expect(
          next.difference(DateTime(2026, 10, 24, 8)),
          const Duration(hours: 24),
        );
      });

      test('March: 02:30 does not exist and rings at 03:30', () {
        final next = AlarmSchedule.nextOccurrence(
          rule(hour: 2, minute: 30),
          DateTime(2027, 3, 27, 23),
        )!;
        expect(next.day, 28);
        expect(next.hour, 3);
        expect(next.minute, 30);
      });

      test('March: alarm on the following day is back at 02:30', () {
        final next = AlarmSchedule.nextOccurrence(
          rule(hour: 2, minute: 30),
          DateTime(2027, 3, 28, 12),
        )!;
        expect(next, DateTime(2027, 3, 29, 2, 30));
      });

      test('October: 02:30 in the doubled hour rings exactly once', () {
        var cursor = DateTime(2026, 10, 24, 23);
        final r = rule(hour: 2, minute: 30);
        final first = AlarmSchedule.nextOccurrence(r, cursor)!;
        expect(first.day, 25);
        expect(first.hour, 2);
        cursor = first;
        final second = AlarmSchedule.nextOccurrence(r, cursor)!;
        expect(second.day, 26);
        expect(second.hour, 2);
      });
    },
  );
}
