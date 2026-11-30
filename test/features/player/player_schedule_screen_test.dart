import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/schedule_slot.dart';
import 'package:linefm_radio/features/player/player_screen.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/ui/theme/theme.dart';
import 'package:material_ui/material_ui.dart';

import '../../golden_support.dart' show ignoreDelegateWarning;
import '../../support/in_memory_prefs_store.dart';
import '../../support/service_doubles.dart';
import '../../support/test_doubles.dart';

/// Schedule API that fails a set number of times before it answers.
class _ScheduleApi extends StubLautApi {
  _ScheduleApi({this.failures = 0});

  int failures;
  final List<String> requested = <String>[];

  @override
  Future<List<ScheduleSlot>> schedule(String slug) async {
    requested.add(slug);
    if (failures > 0) {
      failures--;
      throw StateError('offline');
    }
    return const <ScheduleSlot>[
      ScheduleSlot(
        name: 'Evening Show',
        day: ScheduleDay.wed,
        startHour: 18,
        endHour: 20,
      ),
    ];
  }
}

Future<void> _pump(WidgetTester tester, _ScheduleApi api) async {
  ignoreDelegateWarning();
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      ...noopServiceOverrides(),
      prefsProvider.overrideWithValue(InMemoryPrefsStore()),
      nowPlayingRepositoryProvider.overrideWithValue(
        FakeNowPlayingRepository(),
      ),
      lautApiProvider.overrideWithValue(api),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildLinefmTheme(Brightness.dark),
        locale: const Locale('de'),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: PlayerScreen()),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('loads the schedule of the active station into the player', (
    tester,
  ) async {
    final api = _ScheduleApi();
    await _pump(tester, api);
    expect(api.requested, hasLength(1));
    await tester.scrollUntilVisible(
      find.text('Evening Show'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sendeplan'), findsOneWidget);
    expect(find.text('Evening Show'), findsOneWidget);
    expect(find.textContaining('Europe/Berlin'), findsOneWidget);
  });

  testWidgets('an error shows the error state and retry reloads', (
    tester,
  ) async {
    final api = _ScheduleApi(failures: 1);
    await _pump(tester, api);
    await tester.scrollUntilVisible(
      find.text('Erneut laden'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text('Der Sendeplan konnte nicht geladen werden.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Erneut laden'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.requested, hasLength(2));
    await tester.scrollUntilVisible(
      find.text('Evening Show'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Evening Show'), findsOneWidget);
  });
}
