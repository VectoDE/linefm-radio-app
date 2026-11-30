import 'package:linefm_radio/domain/alarm/alarm_rule.dart';

/// Schedule calculation for alarms, platform-neutral.
///
/// Works in local time (`DateTime` without UTC). Calendar days are advanced
/// through the constructor `DateTime(y, m, d + n, h, min)` and never through
/// `+ Duration(days: n)`: only that keeps the time of day stable across the
/// clock change (Europe/Berlin, last Sunday in March/October). If the time
/// falls into the skipped hour (e.g. 02:30 on the March change day), Dart
/// moves it to the next valid time (03:30), so the alarm rings a little later
/// instead of not at all. In the repeated autumn hour the first pass counts.
class AlarmSchedule {
  const AlarmSchedule._();

  /// Snooze duration.
  static const Duration snooze = Duration(minutes: 9);

  /// Search window: one week plus one day of buffer.
  static const int _searchDays = 8;

  /// Next ring time strictly after [now]. `null` if the rule is disabled.
  ///
  /// Without weekdays (one-off): today if the time is still ahead, otherwise
  /// tomorrow. With weekdays: the next matching day (ISO 1 = Monday).
  static DateTime? nextOccurrence(AlarmRule rule, DateTime now) {
    if (!rule.enabled) return null;
    if (!rule.repeats && rule.firesAt != null) {
      // One-off with a fixed date: never move it to a later day.
      final at = rule.firesAt!;
      return at.isAfter(now) ? at : null;
    }
    for (var offset = 0; offset < _searchDays; offset++) {
      final candidate = DateTime(
        now.year,
        now.month,
        now.day + offset,
        rule.hour,
        rule.minute,
      );
      final dayMatches =
          rule.weekdays.isEmpty || rule.weekdays.contains(candidate.weekday);
      if (dayMatches && candidate.isAfter(now)) return candidate;
    }
    return null;
  }

  /// Earliest ring time of all rules, `null` without an active rule.
  static DateTime? nextOf(Iterable<AlarmRule> rules, DateTime now) {
    DateTime? best;
    for (final rule in rules) {
      final next = nextOccurrence(rule, now);
      if (next != null && (best == null || next.isBefore(best))) best = next;
    }
    return best;
  }

  /// Time after snoozing.
  static DateTime snoozeUntil(DateTime now) => now.add(snooze);

  /// Due check for desktop/web, where a timer polls the wall clock every
  /// ~15 s: was there a ring time between [previousCheck] (exclusive) and
  /// [now] (inclusive)? Covers sleep mode and clock jumps.
  static bool isDue(
    AlarmRule rule, {
    required DateTime previousCheck,
    required DateTime now,
  }) {
    final next = nextOccurrence(rule, previousCheck);
    return next != null && !next.isAfter(now);
  }

  /// Sets the fixed date ([AlarmRule.firesAt]) on one-off, enabled rules when
  /// it is missing or the time/switch changed compared to [previous]. All
  /// other rules stay unchanged; repeating rules lose an old date.
  static List<AlarmRule> withFiresAt(
    List<AlarmRule> next,
    List<AlarmRule> previous,
    DateTime now,
  ) {
    final before = <String, AlarmRule>{for (final r in previous) r.id: r};
    AlarmRule fix(AlarmRule r) {
      if (r.repeats || !r.enabled) {
        return r.firesAt == null ? r : r.copyWith(clearFiresAt: true);
      }
      final old = before[r.id];
      final unchanged =
          r.firesAt != null &&
          old != null &&
          old.enabled &&
          !old.repeats &&
          old.hour == r.hour &&
          old.minute == r.minute;
      if (unchanged) return r;
      final at = nextOccurrence(r.copyWith(clearFiresAt: true), now);
      return at == null
          ? r.copyWith(clearFiresAt: true)
          : r.copyWith(firesAt: at);
    }

    return <AlarmRule>[for (final r in next) fix(r)];
  }

  /// Rule after ringing: one-off alarms switch themselves off, repeating
  /// ones stay unchanged.
  static AlarmRule afterFired(AlarmRule rule) =>
      rule.repeats ? rule : rule.copyWith(enabled: false);
}
