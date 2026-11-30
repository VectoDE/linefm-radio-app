import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/local_schedule.dart';
import 'package:linefm_radio/domain/schedule_slot.dart';
import 'package:linefm_radio/features/player/player_schedule.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:material_ui/material_ui.dart';

import '../../golden_support.dart' show ignoreDelegateWarning;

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

// 2026-11-18 is a Wednesday.
final List<LocalScheduleEntry> _entries = <LocalScheduleEntry>[
  _entry(
    'Morning Mix',
    ScheduleDay.wed,
    DateTime(2026, 11, 18, 8),
    DateTime(2026, 11, 18, 10),
  ),
  _entry(
    'Evening Show',
    ScheduleDay.wed,
    DateTime(2026, 11, 18, 18),
    DateTime(2026, 11, 18, 20, 30),
  ),
  _entry('Night Loop', ScheduleDay.fri, DateTime(2026, 11, 20, 23)),
];

Future<void> _pump(
  WidgetTester tester,
  ScheduleViewData data, {
  Locale locale = const Locale('de'),
  VoidCallback? onRetry,
}) async {
  ignoreDelegateWarning();
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildLinefmTheme(Brightness.dark),
      locale: locale,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ScheduleSection(
              data: data,
              strings: ScheduleStrings.of(AppLocalizations.of(context)),
              color: Colors.white,
              onRetry: onRetry,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('shows title, time zone hint, days and local times (de)', (
    tester,
  ) async {
    await _pump(
      tester,
      ScheduleViewData(status: ScheduleStatus.ready, entries: _entries),
    );
    expect(find.text('Sendeplan'), findsOneWidget);
    expect(find.textContaining('Europe/Berlin'), findsOneWidget);
    expect(find.textContaining('Ortszeit'), findsOneWidget);
    expect(find.text('Mittwoch'), findsOneWidget);
    expect(find.text('Freitag'), findsOneWidget);
    expect(find.text('08:00 – 10:00'), findsOneWidget);
    expect(find.text('18:00 – 20:30'), findsOneWidget);
    // Without an end hour only the start is shown.
    expect(find.text('23:00'), findsOneWidget);
    expect(find.text('Evening Show'), findsOneWidget);
  });

  testWidgets('English texts and 12-hour clock', (tester) async {
    await _pump(
      tester,
      ScheduleViewData(status: ScheduleStatus.ready, entries: _entries),
      locale: const Locale('en'),
    );
    expect(find.text('Schedule'), findsOneWidget);
    expect(find.textContaining('converted to your local time'), findsOneWidget);
    expect(find.text('Wednesday'), findsOneWidget);
    expect(find.textContaining('6:00 PM'), findsOneWidget);
  });

  testWidgets('empty state names the missing schedule, no hint', (
    tester,
  ) async {
    await _pump(tester, const ScheduleViewData(status: ScheduleStatus.ready));
    expect(
      find.text('Für diesen Sender gibt es keinen Sendeplan.'),
      findsOneWidget,
    );
    expect(find.textContaining('Europe/Berlin'), findsNothing);
  });

  testWidgets('error state offers a retry', (tester) async {
    var retries = 0;
    await _pump(
      tester,
      const ScheduleViewData(status: ScheduleStatus.error),
      onRetry: () => retries++,
    );
    expect(
      find.text('Der Sendeplan konnte nicht geladen werden.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Erneut laden'));
    expect(retries, 1);
  });

  testWidgets('loading state shows a labelled progress indicator', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const ScheduleViewData());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.bySemanticsLabel('Sendeplan wird geladen'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('semantics: headings, one focusable node per entry, in order', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      ScheduleViewData(status: ScheduleStatus.ready, entries: _entries),
    );
    SemanticsNode node(String label) =>
        tester.getSemantics(find.bySemanticsLabel(label));

    expect(
      node('Sendeplan').getSemanticsData().flagsCollection.isHeader,
      isTrue,
    );
    expect(
      node('Mittwoch').getSemanticsData().flagsCollection.isHeader,
      isTrue,
    );
    final evening = node('Mittwoch, 18:00 bis 20:30, Evening Show');
    expect(evening, isSemantics(isFocusable: true));
    // Reading order follows the visual order: morning before evening.
    expect(
      find.bySemanticsLabel('Mittwoch, 08:00 bis 10:00, Morning Mix'),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(find.text('Morning Mix')).dy,
      lessThan(tester.getTopLeft(find.text('Evening Show')).dy),
    );
    // A block without an end is spoken with its start only.
    expect(find.bySemanticsLabel('Freitag, 23:00, Night Loop'), findsOneWidget);
    handle.dispose();
  });
}
