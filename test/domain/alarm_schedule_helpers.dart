import 'package:linefm_radio/domain/alarm/alarm_rule.dart';

/// The daylight-saving tests with fixed times apply to time zones with the
/// EU rule (Europe/Berlin). In other time zones (e.g. UTC in CI) they run
/// the zone-independent property tests further below instead.
final bool isEuropeanZone =
    DateTime(2027, 3, 27, 12).timeZoneOffset == const Duration(hours: 1) &&
    DateTime(2027, 3, 28, 12).timeZoneOffset == const Duration(hours: 2) &&
    DateTime(2026, 10, 24, 12).timeZoneOffset == const Duration(hours: 2) &&
    DateTime(2026, 10, 25, 12).timeZoneOffset == const Duration(hours: 1);

AlarmRule rule({
  int hour = 7,
  int minute = 0,
  Set<int> weekdays = const <int>{},
  bool enabled = true,
}) => AlarmRule(
  id: 'r1',
  hour: hour,
  minute: minute,
  stationSlug: 'linefm',
  weekdays: weekdays,
  enabled: enabled,
);
