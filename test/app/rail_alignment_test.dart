import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

import 'app_host.dart';

/// The navigation rail starts at the top: the first destination sits on the
/// centre line of the header, the word mark stays in the header.
void main() {
  final rail = find.byKey(const ValueKey<String>('shell-rail'));

  for (final size in const <Size>[Size(1280, 800), Size(900, 700)]) {
    testWidgets('first rail icon on the header centre line at ${size.width}', (
      tester,
    ) async {
      useSize(tester, size.width, size.height);
      final host = AppHost(settings: const AppSettings(autoplay: false));
      await pumpApp(tester, host);

      final icons = find.descendant(of: rail, matching: find.byType(FaIcon));
      expect(icons, findsWidgets);
      final railTop = tester.getTopLeft(rail).dy;
      final firstIcon = tester.getCenter(icons.first).dy - railTop;
      expect(
        (firstIcon - LinefmMetrics.headerHeight / 2).abs(),
        lessThanOrEqualTo(2),
        reason: 'icon centre $firstIcon',
      );
      // Destinations follow directly; the rail is not centred vertically.
      final last = tester.getCenter(icons.last).dy - railTop;
      expect(last, lessThan(size.height / 2));

      await disposeApp(tester, host);
    });
  }
}
