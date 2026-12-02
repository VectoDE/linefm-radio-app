import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/features/alarm/alarm_screen.dart';
import 'package:linefm_radio/features/consent/consent_dialog.dart';
import 'package:linefm_radio/features/history/stagger_in.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'feature_host.dart';
import 'remove_before_first_frame.dart';

void main() {
  final de = lookupAppLocalizations(const Locale('de'));

  testWidgets(
    'a consent gate removed before its first frame callback is quiet',
    (tester) async {
      await tester.pumpWidget(
        FeatureHost().app(
          const RemoveBeforeFirstFrameCallback(
            child: TelemetryConsentGate(child: Text('App')),
          ),
          scaffold: false,
        ),
      );
      await tester.pump();
      expect(find.text('App'), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('StaggerIn starts once when its dependencies change later', (
    tester,
  ) async {
    final host = FeatureHost();
    await tester.pumpWidget(
      host.app(const StaggerIn(index: 0, child: Text('row'))),
    );
    await tester.pump(const Duration(seconds: 1));
    // Reduced motion arrives after the start: the dependency changes again.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('row'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('deleting one alarm keeps the others', (tester) async {
    useSize(tester, 420, 1600);
    final host = FeatureHost();
    await host.prefs.writeAlarms(<AlarmRule>[
      const AlarmRule(id: 'a', hour: 7, minute: 30, stationSlug: 'linefm'),
      const AlarmRule(id: 'b', hour: 8, minute: 45, stationSlug: 'linefm'),
    ]);
    await tester.pumpWidget(host.app(const AlarmScreen(), scaffold: false));
    await tester.pump();
    await tester.tap(find.byTooltip(de.alarmDeleteAt('07:30')));
    await tester.pumpAndSettle();
    final left = host.prefs.readAlarms();
    expect(left.map((r) => r.id), <String>['b']);
    expect(find.text('08:45'), findsOneWidget);
    expect(find.text('07:30'), findsNothing);
  });
}
