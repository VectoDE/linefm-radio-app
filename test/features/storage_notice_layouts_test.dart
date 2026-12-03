import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/features/legal/legal_screen.dart';
import 'package:linefm_radio/features/settings/settings_screen.dart';
import 'package:linefm_radio/features/storage_notice/storage_notice.dart';

import 'consent_storage_helpers.dart';
import 'feature_host.dart';

const String _doc =
    '{"title":"T","updated":"","blocks":[{"type":"p","text":"body"}]}';

/// The notice picks one of three layouts by width and links to the privacy
/// policy from each of them.
void main() {
  for (final (width, label) in <(double, String)>[
    (450, 'side buttons'),
    (800, 'single row'),
  ]) {
    testWidgets('$width dp: $label layout, buttons stay reachable', (
      tester,
    ) async {
      useSize(tester, width, 640);
      final host = FeatureHost(platform: web, legalLoader: (_) async => _doc);
      await tester.pumpWidget(host.app(const StorageNotice()));
      await tester.pumpAndSettle();
      expect(find.text('Verstanden'), findsOneWidget);
      expect(find.text('Datenschutz'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Datenschutz'));
      await tester.pumpAndSettle();
      expect(find.byType(LegalScreen), findsOneWidget);
    });
  }

  testWidgets('segments stack when there is no room for a share', (
    tester,
  ) async {
    useSize(tester, 170, 4000);
    await tester.pumpWidget(FeatureHost().app(const SettingsScreen()));
    await tester.pump();
    expect(find.text('Hell'), findsOneWidget);
  });
}
