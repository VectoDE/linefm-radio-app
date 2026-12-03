import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/features/settings/settings_screen.dart';
import 'package:linefm_radio/features/update/update_section.dart';

import 'feature_host.dart';

/// Builds without UPDATER_ENABLED (all store builds) never place the
/// updater section in the settings: the reference sits behind a constant,
/// so tree shaking removes the updater code from the binary.
///
/// The switch is fixed at compile time, so each branch has its own test.
/// The `define-updater` test only runs with
/// `--dart-define=UPDATER_ENABLED=true --tags define-updater`.
void main() {
  Future<void> pumpSettings(WidgetTester tester) async {
    useSize(tester, 600, 4000);
    await tester.pumpWidget(FeatureHost().app(const SettingsScreen()));
    await tester.pump();
    expect(tester.takeException(), isNull);
  }

  testWidgets('settings without the updater show no update section', (
    tester,
  ) async {
    await pumpSettings(tester);
    expect(find.byType(UpdateSection, skipOffstage: false), findsNothing);
  }, skip: kUpdaterEnabled);

  testWidgets(
    'settings with the updater show the update section',
    (tester) async {
      await pumpSettings(tester);
      expect(find.byType(UpdateSection, skipOffstage: false), findsOneWidget);
    },
    tags: <String>['define-updater'],
    skip: !kUpdaterEnabled,
  );
}
