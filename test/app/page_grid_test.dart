import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/features/stations/station_card.dart';
import 'package:linefm_radio/features/stations/stations_screen.dart';
import 'package:linefm_radio/l10n/gen/app_localizations_en.dart';
import 'package:linefm_radio/ui/theme/page_insets.dart';
import 'package:linefm_radio/ui/widgets/section_heading.dart';
import 'package:material_ui/material_ui.dart';

import 'app_host.dart';

const _noAutoplay = AppSettings(autoplay: false);

/// Left edge of the first heading's text and top of the heading row.
Offset _heading(WidgetTester tester) {
  final heading = find.byType(SectionHeading).first;
  final text = tester.getRect(
    find.descendant(of: heading, matching: find.byType(Text)).first,
  );
  return Offset(text.left, tester.getRect(heading).top);
}

double _wordmarkLeft(WidgetTester tester) =>
    tester.getRect(find.text('LINEFM').first).left;

void main() {
  group('Header and pages share one grid', () {
    for (final (width, gutter) in <(double, double)>[
      (390, PageInsets.compact),
      (1280, PageInsets.expanded),
    ]) {
      testWidgets('$width dp: wordmark and headings on one left edge', (
        tester,
      ) async {
        useSize(tester, width, 1000);
        final host = AppHost(settings: _noAutoplay);
        await pumpApp(tester, host);

        final wordmark = _wordmarkLeft(tester);
        final positions = <AppScreen, Offset>{};
        for (final screen in <AppScreen>[
          AppScreen.stations,
          AppScreen.history,
          AppScreen.favorites,
        ]) {
          host.container.read(navigationProvider.notifier).go(screen);
          await settleApp(tester);
          positions[screen] = _heading(tester);
        }

        final stations = positions[AppScreen.stations]!;
        // Compact: header and content both start at the window edge.
        if (width < 840) expect(wordmark, gutter);
        expect(stations.dx, wordmark);
        // Lists are centred on wide windows; on a phone they share the edge,
        // and the heading row starts at the same height on every page.
        for (final p in positions.values) {
          if (width < 840) expect(p.dx, stations.dx);
          expect(p.dy, stations.dy, reason: '$positions');
        }
        expect(tester.takeException(), isNull);
        await disposeApp(tester, host);
      });
    }
  });

  testWidgets('1920 dp: every page starts at the word mark, one max width', (
    tester,
  ) async {
    useSize(tester, 1920, 1080);
    final host = AppHost(settings: _noAutoplay);
    await pumpApp(tester, host);
    final wordmark = _wordmarkLeft(tester);

    for (final screen in <AppScreen>[
      AppScreen.stations,
      AppScreen.history,
      AppScreen.favorites,
      AppScreen.settings,
    ]) {
      host.container.read(navigationProvider.notifier).go(screen);
      await settleApp(tester);
      expect(_heading(tester).dx, wordmark, reason: '$screen');
    }

    host.container.read(navigationProvider.notifier).go(AppScreen.stations);
    await settleApp(tester);
    final cards = find.byType(StationCard);
    var right = 0.0;
    for (final e in cards.evaluate()) {
      final rect = tester.getRect(find.byWidget(e.widget));
      expect(rect.width, lessThanOrEqualTo(StationsScreen.maxCardWidth));
      if (rect.right > right) right = rect.right;
    }
    expect(right - wordmark, lessThanOrEqualTo(PageInsets.maxContentWidth));
    expect(tester.takeException(), isNull);
    await disposeApp(tester, host);
  });

  testWidgets('settings: section labels and switch rows share one edge', (
    tester,
  ) async {
    useSize(tester, 1280, 1000);
    final host = AppHost(settings: _noAutoplay);
    await pumpApp(
      tester,
      host,
      uri: Uri.parse('https://app.linefm.de/?lang=en'),
    );
    host.container.read(navigationProvider.notifier).go(AppScreen.settings);
    await settleApp(tester);
    final l10n = AppLocalizationsEn();
    final label = tester.getRect(find.text(l10n.settingThemeTitle)).left;
    final row = tester.getRect(find.text(l10n.settingMarqueeTitle)).left;
    expect(row, label);
    expect(label, _heading(tester).dx);
    await disposeApp(tester, host);
  });
}
