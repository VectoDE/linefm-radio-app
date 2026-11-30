@Tags(<String>['golden'])
library;

// Goldens of the schedule section in the player: list, empty and error state,
// each in dark and light. Reference images are created on the CI runner only,
// see docs/DEVELOPMENT.md ("Goldens aktualisieren").
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/local_schedule.dart';
import 'package:linefm_radio/domain/schedule_slot.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/features/player/player_schedule.dart';
import 'package:linefm_radio/features/player/player_strings.dart';
import 'package:linefm_radio/features/player/player_view.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../golden_support.dart';

LocalScheduleEntry _entry(
  String name,
  ScheduleDay day,
  DateTime start, [
  DateTime? end,
]) => LocalScheduleEntry(
  slot: ScheduleSlot(name: name, day: day, startHour: start.hour),
  start: start,
  end: end,
);

// 2026-11-16 is a Monday.
final List<LocalScheduleEntry> _entries = <LocalScheduleEntry>[
  _entry(
    'Morning Mix',
    ScheduleDay.mon,
    DateTime(2026, 11, 16, 6),
    DateTime(2026, 11, 16, 10),
  ),
  _entry(
    'Afternoon Drive',
    ScheduleDay.mon,
    DateTime(2026, 11, 16, 16),
    DateTime(2026, 11, 16, 19, 30),
  ),
  _entry(
    'Evening Show with a rather long name',
    ScheduleDay.wed,
    DateTime(2026, 11, 18, 18),
    DateTime(2026, 11, 18, 20),
  ),
  _entry('Night Loop', ScheduleDay.fri, DateTime(2026, 11, 20, 23)),
];

Future<void> _pump(
  WidgetTester tester,
  ScheduleViewData data,
  Brightness brightness,
) async {
  ignoreDelegateWarning();
  useGoldenSize(tester, const Size(390, 760));
  await tester.pumpWidget(
    goldenApp(
      brightness: brightness,
      child: Builder(
        builder: (context) => PlayerView(
          data: PlayerViewData(
            station: stationsCatalog.first,
            marquee: false,
            schedule: data,
          ),
          strings: PlayerStrings.of(AppLocalizations.of(context)),
          onTogglePlayback: () {},
          onShuffle: () {},
          onToggleFavorite: () {},
          onShare: () {},
          onOpenMusicLinks: () {},
          onNextStation: () {},
          onPreviousStation: () {},
          onRetrySchedule: () {},
          embedded: true,
        ),
      ),
    ),
  );
  await tester.pump();
  // Scroll the section into view: the golden shows the schedule, not the cover.
  await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _matches(String name, Brightness brightness) => expectLater(
  find.byType(MaterialApp),
  matchesGoldenFile('goldens/${name}_${variant(brightness)}.png'),
);

void main() {
  setUpAll(prepareGoldens);

  for (final brightness in Brightness.values) {
    group('Golden schedule ${variant(brightness)}', () {
      testWidgets('list phone 390', (tester) async {
        await _pump(
          tester,
          ScheduleViewData(status: ScheduleStatus.ready, entries: _entries),
          brightness,
        );
        await _matches('schedule_list_390', brightness);
      });

      testWidgets('empty phone 390', (tester) async {
        await _pump(
          tester,
          const ScheduleViewData(status: ScheduleStatus.ready),
          brightness,
        );
        await _matches('schedule_empty_390', brightness);
      });

      testWidgets('error phone 390', (tester) async {
        await _pump(
          tester,
          const ScheduleViewData(status: ScheduleStatus.error),
          brightness,
        );
        await _matches('schedule_error_390', brightness);
      });
    });
  }
}
