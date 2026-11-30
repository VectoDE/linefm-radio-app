import 'package:material_ui/material_ui.dart';

/// Time of day in the history in local time, rendered per language and device setting:
/// German `08:07`, English `8:07 AM`, with the device 24-hour
/// setting `08:07`. Same rule as the alarm time.
String formatClock(
  DateTime time,
  MaterialLocalizations localizations, {
  bool alwaysUse24HourFormat = false,
}) => localizations.formatTimeOfDay(
  TimeOfDay.fromDateTime(time.toLocal()),
  alwaysUse24HourFormat: alwaysUse24HourFormat,
);

/// [formatClock] with language and setting from [context].
String formatClockFor(BuildContext context, DateTime time) => formatClock(
  time,
  MaterialLocalizations.of(context),
  alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
);
