import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/features/settings/settings_screen.dart';
import 'package:linefm_radio/features/update/update_section.dart';

import 'feature_host.dart';

/// Builds without UPDATER_ENABLED (all store builds) never place the
/// updater section in the settings: the reference sits behind a constant,
/// so tree shaking removes the updater code from the binary.
void main() {
  testWidgets('settings follow the UPDATER_ENABLED constant', (tester) async {
    useSize(tester, 600, 4000);
    await tester.pumpWidget(FeatureHost().app(const SettingsScreen()));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(
      find.byType(UpdateSection, skipOffstage: false),
      kUpdaterEnabled ? findsOneWidget : findsNothing,
    );
  });
}
