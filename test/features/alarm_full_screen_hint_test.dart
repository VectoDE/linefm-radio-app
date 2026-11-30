import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/features/alarm/alarm_bootstrap.dart';
import 'package:linefm_radio/features/alarm/alarm_hooks.dart';
import 'package:linefm_radio/features/alarm/alarm_screen.dart';
import 'package:linefm_radio/l10n/gen/app_localizations_de.dart';
import 'package:material_ui/material_ui.dart';

import 'feature_host.dart';
import 'settings_alarm_helpers.dart';

void main() {
  final l10n = AppLocalizationsDe();

  testWidgets('full-screen hint opens the settings and clears on return', (
    tester,
  ) async {
    useSize(tester, 420, 2600);
    var fullScreen = false;
    var opened = 0;
    final host = FeatureHost(
      noopAlarm: false,
      extra: <Override>[
        alarmCoordinatorProvider.overrideWithValue(RecordingAlarms()),
        alarmStatusCheckProvider.overrideWithValue(
          () async => AlarmPermissionStatus(fullScreenOk: fullScreen),
        ),
        alarmOpenFullScreenSettingsProvider.overrideWithValue(
          () async => opened++,
        ),
      ],
    );
    await tester.pumpWidget(
      host.app(const AlarmBootstrap(child: AlarmScreen()), scaffold: false),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text(l10n.alarmFullScreenMissingNote), findsOneWidget);
    expect(find.text(l10n.alarmExactMissingNote), findsNothing);

    await tester.tap(find.text(l10n.alarmOpenFullScreenSettings));
    await tester.pump();
    expect(opened, 1);

    // Permission granted in the system settings while the app was away.
    fullScreen = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(find.text(l10n.alarmFullScreenMissingNote), findsNothing);
  });
}
