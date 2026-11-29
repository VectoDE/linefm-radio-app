import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

import 'app_host.dart';

void main() {
  for (final width in <double>[390, 1280]) {
    testWidgets('$width dp, 200 % text: the word mark fits the header', (
      tester,
    ) async {
      useSize(tester, width, 900);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final host = AppHost(settings: const AppSettings(autoplay: false));
      await pumpApp(tester, host);

      final mark = find.byKey(const ValueKey<String>('header-wordmark'));
      expect(mark, findsOneWidget);
      // Logo: system text scaling does not apply to the word mark.
      expect(
        MediaQuery.textScalerOf(tester.element(mark)),
        TextScaler.noScaling,
      );
      final text = tester.widget<Text>(mark);
      expect(text.style!.fontSize, LinefmType.display);
      expect(
        tester.getSize(mark).height,
        lessThanOrEqualTo(LinefmMetrics.headerHeight),
      );
      expect(tester.takeException(), isNull);
      await disposeApp(tester, host);
    });
  }

  for (final width in <double>[390, 1280]) {
    testWidgets('$width dp: active settings button uses the nav pill', (
      tester,
    ) async {
      useSize(tester, width, 900);
      final host = AppHost(settings: const AppSettings(autoplay: false));
      await pumpApp(tester, host);
      final pill = find.byKey(const ValueKey<String>('header-settings-pill'));
      expect(pill, findsNothing);

      host.container.read(navigationProvider.notifier).go(AppScreen.settings);
      await settleApp(tester);
      expect(pill, findsOneWidget);
      expect(
        tester.getSize(pill),
        const Size(
          LinefmMetrics.navIndicatorWidth,
          LinefmMetrics.navIndicatorHeight,
        ),
      );
      expect(tester.takeException(), isNull);
      await disposeApp(tester, host);
    });
  }
}
