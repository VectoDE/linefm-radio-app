import 'package:linefm_radio/domain/schedule_slot.dart';

/// One schedule block shifted to the device's local time.
class LocalScheduleEntry {
  const LocalScheduleEntry({
    required this.slot,
    required this.start,
    required this.end,
  });

  final ScheduleSlot slot;

  /// Local start of the block in the Berlin week of the reference instant.
  final DateTime start;

  /// Local end; `null` when laut.fm sends no end hour.
  final DateTime? end;

  String get name => slot.name;
  String? get description => slot.description;

  /// Local weekday, Monday = 1 ... Sunday = 7. It can differ from the Berlin
  /// weekday of the slot when the device is in another time zone.
  int get weekday => start.weekday;

  int get _weekMinute =>
      (start.weekday - 1) * 1440 + start.hour * 60 + start.minute;
}

/// Lays the laut.fm schedule (Europe/Berlin wall-clock hours) out in the
/// device's local week.
///
/// The conversion goes through UTC instants and the fixed EU summer-time rule
/// in `BerlinTime`, so blocks around the switch dates land on the right local
/// hour. The week is the Berlin week containing [reference]; across a switch
/// the offset of each block is the one valid on its own day.
class LocalSchedule {
  const LocalSchedule._();

  /// Entries sorted by local weekday and time. [toLocal] converts a UTC
  /// instant to local wall-clock time (default: `DateTime.toLocal`; tests
  /// inject a fixed zone).
  static List<LocalScheduleEntry> week(
    List<ScheduleSlot> slots,
    DateTime reference, {
    DateTime Function(DateTime utc)? toLocal,
  }) {
    final convert = toLocal ?? (utc) => utc.toLocal();
    final entries = <LocalScheduleEntry>[
      for (final slot in slots)
        _entry(slot, slot.startInWeekOf(reference), convert),
    ];
    entries.sort((a, b) {
      final byTime = a._weekMinute.compareTo(b._weekMinute);
      return byTime != 0 ? byTime : a.name.compareTo(b.name);
    });
    return entries;
  }

  static LocalScheduleEntry _entry(
    ScheduleSlot slot,
    DateTime startUtc,
    DateTime Function(DateTime utc) convert,
  ) {
    final endUtc = slot.endFor(startUtc);
    return LocalScheduleEntry(
      slot: slot,
      start: convert(startUtc),
      end: endUtc == null ? null : convert(endUtc),
    );
  }
}
