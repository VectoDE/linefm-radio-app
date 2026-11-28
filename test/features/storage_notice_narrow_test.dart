import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/features/storage_notice/storage_notice.dart';
import 'package:material_ui/material_ui.dart';

import 'consent_storage_helpers.dart';
import 'feature_host.dart';

void main() {
  for (final width in <double>[320, 360]) {
    testWidgets('$width dp: full-width text, buttons in stacked below', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final host = FeatureHost(platform: web);
      await tester.pumpWidget(host.app(const StorageNotice()));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('storage-notice-stacked')),
        findsOneWidget,
      );
      final copy = find.textContaining('LINEFM Radio speichert');
      final ok = find.text('Verstanden');
      final privacy = find.text('Datenschutz');
      // The copy uses most of the width instead of a narrow side column.
      expect(tester.getSize(copy).width, greaterThan(width * 0.7));
      // Both buttons sit below the text (one row with real fonts; the wide
      // test font may wrap them, which the Wrap allows instead of clipping).
      expect(
        tester.getTopLeft(ok).dy,
        greaterThan(tester.getBottomLeft(copy).dy),
      );
      expect(
        tester.getTopLeft(privacy).dy,
        greaterThan(tester.getBottomLeft(copy).dy),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
