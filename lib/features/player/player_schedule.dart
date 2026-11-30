import 'package:linefm_radio/domain/local_schedule.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/theme/typography.dart';
import 'package:linefm_radio/ui/widgets/semantic_focus.dart';
import 'package:material_ui/material_ui.dart';

/// Load state of the schedule section.
enum ScheduleStatus { loading, ready, error }

/// Display data of the schedule section: [entries] are already in local time
/// (see `LocalSchedule`). `ready` with no entries is the empty state.
@immutable
class ScheduleViewData {
  const ScheduleViewData({
    this.status = ScheduleStatus.loading,
    this.entries = const <LocalScheduleEntry>[],
  });

  final ScheduleStatus status;
  final List<LocalScheduleEntry> entries;
}

/// Texts of the schedule section (the widgets read no localization themselves).
class ScheduleStrings {
  const ScheduleStrings({
    required this.title,
    required this.hint,
    required this.loading,
    required this.empty,
    required this.error,
    required this.retry,
    required this.dayName,
    required this.range,
    required this.entryLabel,
  });

  factory ScheduleStrings.of(AppLocalizations l10n) => ScheduleStrings(
    title: l10n.scheduleTitle,
    hint: l10n.scheduleHint,
    loading: l10n.scheduleLoading,
    empty: l10n.scheduleEmpty,
    error: l10n.scheduleError,
    retry: l10n.scheduleRetry,
    dayName: (weekday) => switch (weekday) {
      DateTime.monday => l10n.scheduleDayMon,
      DateTime.tuesday => l10n.scheduleDayTue,
      DateTime.wednesday => l10n.scheduleDayWed,
      DateTime.thursday => l10n.scheduleDayThu,
      DateTime.friday => l10n.scheduleDayFri,
      DateTime.saturday => l10n.scheduleDaySat,
      _ => l10n.scheduleDaySun,
    },
    range: l10n.scheduleEntryFrom,
    entryLabel: l10n.scheduleEntryLabel,
  );

  final String title;

  /// Says that laut.fm times (Europe/Berlin) are converted to local time.
  final String hint;
  final String loading;
  final String empty;
  final String error;
  final String retry;

  /// Weekday 1 (Monday) to 7 (Sunday) to its full name.
  final String Function(int weekday) dayName;

  /// Spoken time range: "18:00 to 20:00".
  final String Function(String start, String end) range;

  /// Spoken entry: day, time and name.
  final String Function(String day, String time, String name) entryLabel;
}

/// Schedule section under the player controls: heading, hint on the time
/// zone conversion and the blocks grouped by local weekday.
class ScheduleSection extends StatelessWidget {
  const ScheduleSection({
    super.key,
    required this.data,
    required this.strings,
    required this.color,
    this.onRetry,
  });

  final ScheduleViewData data;
  final ScheduleStrings strings;
  final Color color;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final heading = LinefmText.sectionHeading.copyWith(color: color);
    final meta = LinefmText.listMeta.copyWith(
      color: color.withValues(alpha: 0.85),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(header: true, child: Text(strings.title, style: heading)),
          const SizedBox(height: LinefmSpace.sm),
          ..._body(context, meta),
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context, TextStyle meta) {
    switch (data.status) {
      case ScheduleStatus.loading:
        return <Widget>[
          Semantics(
            liveRegion: true,
            label: strings.loading,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: LinefmSpace.lg),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          ),
        ];
      case ScheduleStatus.error:
        return <Widget>[
          Semantics(
            liveRegion: true,
            container: true,
            child: Text(strings.error, style: meta),
          ),
          if (onRetry != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  foregroundColor: color,
                  minimumSize: const Size(
                    LinefmMetrics.minTarget,
                    LinefmMetrics.minTarget,
                  ),
                ),
                child: Text(strings.retry),
              ),
            ),
        ];
      case ScheduleStatus.ready:
        if (data.entries.isEmpty) {
          return <Widget>[
            Semantics(container: true, child: Text(strings.empty, style: meta)),
          ];
        }
        return <Widget>[
          Semantics(container: true, child: Text(strings.hint, style: meta)),
          ..._days(context, meta),
        ];
    }
  }

  List<Widget> _days(BuildContext context, TextStyle meta) {
    final localizations = MaterialLocalizations.of(context);
    final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
    String clock(DateTime t) => localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(t),
      alwaysUse24HourFormat: use24h,
    );

    final title = LinefmText.listTitle.copyWith(color: color);
    final widgets = <Widget>[];
    int? currentDay;
    for (final entry in data.entries) {
      if (entry.weekday != currentDay) {
        currentDay = entry.weekday;
        widgets
          ..add(const SizedBox(height: LinefmSpace.md))
          ..add(
            Semantics(
              header: true,
              child: Text(
                strings.dayName(entry.weekday),
                style: LinefmText.listTitleStrong.copyWith(color: color),
              ),
            ),
          );
      }
      final start = clock(entry.start);
      final end = entry.end == null ? null : clock(entry.end!);
      final time = end == null ? start : '$start – $end';
      final spokenTime = end == null ? start : strings.range(start, end);
      widgets.add(
        SemanticFocus(
          builder: (_, focused, onFocus, child) => Semantics(
            container: true,
            focusable: true,
            focused: focused,
            onFocus: onFocus,
            label: strings.entryLabel(
              strings.dayName(entry.weekday),
              spokenTime,
              entry.name,
            ),
            child: child,
          ),
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: LinefmSpace.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(width: 112, child: Text(time, style: meta)),
                  Expanded(child: Text(entry.name, style: title)),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return widgets;
  }
}
