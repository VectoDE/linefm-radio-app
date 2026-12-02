import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/features/alarm/alarm_hooks.dart';
import 'package:linefm_radio/features/alarm/alarm_screen.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/ui/widgets/volume_steps.dart';
import 'package:material_ui/material_ui.dart';

import 'feature_host.dart';

void main() {
  final de = lookupAppLocalizations(const Locale('de'));

  AlarmRule rule({
    bool enabled = true,
    String station = 'linefm',
    Set<int> weekdays = const <int>{},
  }) => AlarmRule(
    id: 'a',
    hour: 7,
    minute: 30,
    stationSlug: station,
    enabled: enabled,
    weekdays: weekdays,
  );

  Future<FeatureHost> pump(
    WidgetTester tester,
    List<AlarmRule> rules, {
    List<Override> extra = const <Override>[],
  }) async {
    useSize(tester, 420, 1600);
    final host = FeatureHost(extra: extra);
    await host.prefs.writeAlarms(rules);
    await tester.pumpWidget(host.app(const AlarmScreen(), scaffold: false));
    await tester.pump();
    return host;
  }

  testWidgets('tapping the time opens the picker and stores the choice', (
    tester,
  ) async {
    final host = await pump(tester, <AlarmRule>[rule()]);
    await tester.tap(find.text('07:30'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(host.prefs.readAlarms().single.hour, 7);
    expect(host.prefs.readAlarms().single.minute, 30);
  });

  testWidgets('the screen reader action on the time opens the picker', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester, <AlarmRule>[rule()]);
    tester.semantics.tap(find.semantics.byLabel('${de.alarmTime}: 07:30'));
    await tester.pumpAndSettle();
    expect(find.text('OK'), findsOneWidget);
    await tester.tap(find.text(de.actionCancel));
    await tester.pumpAndSettle();
    handle.dispose();
  });

  testWidgets('the switch turns the alarm on and off', (tester) async {
    final host = await pump(tester, <AlarmRule>[rule(enabled: false)]);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(host.prefs.readAlarms().single.enabled, isTrue);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(host.prefs.readAlarms().single.enabled, isFalse);
  });

  testWidgets('switching on without permission can be cancelled', (
    tester,
  ) async {
    var opened = 0;
    await pump(
      tester,
      <AlarmRule>[rule(enabled: false)],
      extra: <Override>[
        alarmPermissionCheckProvider.overrideWithValue(() async => false),
        alarmOpenSystemSettingsProvider.overrideWithValue(() async => opened++),
      ],
    );
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text(de.actionCancel));
    await tester.pumpAndSettle();
    expect(opened, 0);
  });

  testWidgets('station and volume changes are stored', (tester) async {
    final host = await pump(tester, <AlarmRule>[rule()]);
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    final other = stationsCatalog[1];
    await tester.tap(find.text(other.displayName).last);
    await tester.pumpAndSettle();
    expect(host.prefs.readAlarms().single.stationSlug, other.slug);
    // The dropdown never reports "no station".
    final dropdown = tester.widget<DropdownButton<String>>(
      find.byType(DropdownButton<String>),
    );
    dropdown.onChanged!(null);
    await tester.pump();
    expect(host.prefs.readAlarms().single.stationSlug, other.slug);

    await tester.tapAt(
      tester.getTopLeft(find.byType(VolumeSteps)) + const Offset(2, 10),
    );
    await tester.pumpAndSettle();
    expect(host.prefs.readAlarms().single.volume, lessThan(1));
  });

  testWidgets('a removed station shows the replacement notice', (tester) async {
    await pump(tester, <AlarmRule>[rule(station: 'removed-slug')]);
    expect(
      find.text(de.alarmStationUnavailable(stationsCatalog.first.displayName)),
      findsOneWidget,
    );
  });

  testWidgets('seven days read as every day', (tester) async {
    await pump(tester, <AlarmRule>[
      rule(weekdays: <int>{1, 2, 3, 4, 5, 6, 7}),
    ]);
    expect(find.text(de.alarmEveryDay), findsOneWidget);
  });

  testWidgets('a missing exact-alarm permission links to the settings', (
    tester,
  ) async {
    var opened = 0;
    await pump(
      tester,
      <AlarmRule>[],
      extra: <Override>[
        alarmStatusCheckProvider.overrideWithValue(
          () async => const AlarmPermissionStatus(exactOk: false),
        ),
        alarmOpenSystemSettingsProvider.overrideWithValue(() async => opened++),
      ],
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AlarmScreen)),
    );
    await container.read(alarmPermissionStatusProvider.notifier).refresh();
    await tester.pump();
    await tester.tap(find.text(de.alarmOpenSettings));
    await tester.pump();
    expect(opened, 1);
  });

  test('the time dialog is named after its input mode', () {
    const m = DefaultMaterialLocalizations();
    expect(
      timePickerLabel(m, TimePickerEntryMode.dial),
      m.timePickerDialHelpText,
    );
    expect(
      timePickerLabel(m, TimePickerEntryMode.inputOnly),
      m.timePickerInputHelpText,
    );
  });
}
