import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/l10n/gen/app_localizations_de.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_host.dart';

void main() {
  for (final width in <double>[1280, 1920]) {
    testWidgets('$width dp: compact sleep timer sheet, picker under its text', (
      tester,
    ) async {
      useSize(tester, width, 1000);
      final host = AppHost(settings: const AppSettings(autoplay: false));
      await pumpApp(tester, host);
      await tester.tap(
        find.bySemanticsLabel(AppLocalizationsDe().playerSleepTimer).first,
      );
      await settleApp(tester);

      final sheet = tester.getRect(
        find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(sheet.width, lessThanOrEqualTo(560));
      expect(sheet.height, lessThan(300));
      final below = find.byKey(
        const ValueKey<String>('sleep-timer-picker-below'),
      );
      expect(below, findsOneWidget);
      final picker = tester.getRect(
        find.descendant(
          of: below,
          matching: find.byType(DropdownButtonHideUnderline),
        ),
      );
      // Attached to its label: the picker box starts at the text's left edge
      // (the dropdown sits 12 dp inside its box).
      expect(picker.left, closeTo(tester.getRect(below).left + 12, 1));
      expect(tester.takeException(), isNull);
      await disposeApp(tester, host);
    });
  }
}
