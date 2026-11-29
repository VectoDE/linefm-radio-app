import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/features/storage_notice/storage_notice.dart';
import 'package:material_ui/material_ui.dart';

import 'consent_storage_helpers.dart';
import 'feature_host.dart';

void main() {
  group('storage notice: preload streams opt-in', () {
    testWidgets('own No/Yes choice, No by default, Got it does not opt in', (
      tester,
    ) async {
      final host = FeatureHost(platform: web);
      await tester.pumpWidget(host.app(const StorageNotice()));
      await tester.pumpAndSettle();
      final choice = tester.widget<SegmentedButton<bool>>(
        find.byType(SegmentedButton<bool>),
      );
      expect(choice.selected, <bool>{false});
      expect(find.text('Streams vorladen'), findsOneWidget);
      expect(find.text('Ja'), findsOneWidget);
      expect(find.text('Nein'), findsOneWidget);
      // Equal weight: both segments in one control, same size.
      expect(
        tester.getSize(find.text('Ja')).height,
        tester.getSize(find.text('Nein')).height,
      );
      expect(
        tester.getSize(find.byType(SegmentedButton<bool>)).height,
        greaterThanOrEqualTo(44),
      );

      await tester.tap(find.text('Verstanden'));
      await tester.pumpAndSettle();
      expect(host.prefs.readSettings().preloadStreams, isFalse);
    });

    testWidgets('Yes turns the opt-in on', (tester) async {
      final host = FeatureHost(platform: web);
      await tester.pumpWidget(host.app(const StorageNotice()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ja'));
      await tester.pump();
      expect(host.prefs.readSettings().preloadStreams, isTrue);
    });
  });
}
