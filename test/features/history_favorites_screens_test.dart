import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/favorite.dart';
import 'package:linefm_radio/domain/favorites/favorites_export.dart';
import 'package:linefm_radio/domain/history_entry.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/features/favorites/favorites_screen.dart';
import 'package:linefm_radio/features/history/history_format.dart';
import 'package:linefm_radio/features/history/history_screen.dart';
import 'package:linefm_radio/features/history/icon_action.dart';
import 'package:material_ui/material_ui.dart';

import 'history_favorites_helpers.dart';

void main() {
  group('formatClock', () {
    const en = DefaultMaterialLocalizations();
    test('24-hour setting: HH:mm with leading zero', () {
      String f(DateTime t) => formatClock(t, en, alwaysUse24HourFormat: true);
      expect(f(DateTime(2026, 11, 18, 8, 7)), '08:07');
      expect(f(DateTime(2026, 11, 18, 21, 40)), '21:40');
      expect(f(DateTime(2026, 11, 18)), '00:00');
    });
    test('English without 24-hour setting: 12 hours', () {
      expect(formatClock(DateTime(2026, 11, 18, 21, 40), en), '9:40 PM');
    });
  });

  group('HistoryScreen', () {
    testWidgets('shows LIVE on top and time HH:mm per entry', (tester) async {
      final ctx = await pumpScreen(tester, const HistoryScreen());
      expect(find.text('ZULETZT GESPIELT'), findsOneWidget);
      expect(find.text("I Was Lovin' You"), findsOneWidget);
      expect(find.text('LIVE'), findsOneWidget);
      expect(find.text('21:02'), findsOneWidget);
      expect(find.text('08:07'), findsOneWidget);
      expect(ctx.telemetry.screens, <String>['history']);
    });

    testWidgets('empty state', (tester) async {
      await pumpScreen(
        tester,
        const HistoryScreen(),
        history: <HistoryEntry>[],
      );
      expect(find.text('Noch keine Titel im Verlauf.'), findsOneWidget);
    });

    testWidgets('heart saves song, reports event and takes it back', (
      tester,
    ) async {
      final ctx = await pumpScreen(tester, const HistoryScreen());
      final add = find.byType(IconAction);
      expect(add, findsNWidgets(3));

      await tester.tap(add.at(1));
      await settle(tester);
      final favorites = ctx.container.read(favoritesProvider);
      expect(favorites, hasLength(1));
      expect(favorites.single.title, 'Waterfall');
      expect(favorites.single.stationSlug, stationsCatalog.first.slug);
      expect(favorites.single.savedAt, t);
      expect(ctx.telemetry.events, <String>['favorite_add']);
      expect(
        tester.widget<IconAction>(add.at(1)).label,
        'Aus Favoriten entfernen',
      );

      await tester.tap(add.at(1));
      await settle(tester);
      expect(ctx.container.read(favoritesProvider), isEmpty);
      expect(ctx.telemetry.events, <String>['favorite_add', 'favorite_remove']);
    });

    testWidgets('screen reader label summarizes the row', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(tester, const HistoryScreen());
      expect(
        find.bySemanticsLabel('Waterfall, Michael Calfan & Ofenbach, 21:02'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel("I Was Lovin' You, James Hype, LIVE"),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('screen reader tap on "Remember song" toggles', (tester) async {
      final handle = tester.ensureSemantics();
      final ctx = await pumpScreen(tester, const HistoryScreen());
      final heart = find.semantics.byLabel('Song merken').first;
      tester.semantics.tap(heart);
      await settle(tester);
      expect(ctx.container.read(favoritesProvider), hasLength(1));
      expect(ctx.telemetry.events, <String>['favorite_add']);

      tester.semantics.tap(
        find.semantics.byLabel('Aus Favoriten entfernen').first,
      );
      await settle(tester);
      expect(ctx.container.read(favoritesProvider), isEmpty);
      handle.dispose();
    });

    testWidgets('pull-to-refresh reloads', (tester) async {
      final ctx = await pumpScreen(tester, const HistoryScreen());
      await tester.fling(
        find.text("I Was Lovin' You"),
        const Offset(0, 400),
        1000,
      );
      await settle(tester);
      expect(ctx.repo.refreshes, 1);
    });

    testWidgets('text scaling 200 % without layout errors', (tester) async {
      await pumpScreen(tester, const HistoryScreen(), textScale: 2);
      expect(tester.takeException(), isNull);
      expect(find.text('21:02'), findsOneWidget);
    });

    testWidgets('without animations rows appear immediately', (tester) async {
      await pumpScreen(tester, const HistoryScreen(), disableAnimations: true);
      expect(find.text('Waterfall'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('FavoritesScreen', () {
    testWidgets('empty state wording, no export button', (tester) async {
      final ctx = await pumpScreen(tester, const FavoritesScreen());
      expect(find.text('Noch keine Favoriten gespeichert.'), findsOneWidget);
      expect(action('Favoriten exportieren'), findsNothing);
      expect(ctx.telemetry.screens, <String>['favorites']);
    });

    testWidgets('empty state leads to the stations via "Discover stations"', (
      tester,
    ) async {
      final ctx = await pumpScreen(tester, const FavoritesScreen());
      final action = find.widgetWithText(OutlinedButton, 'Sender entdecken');
      expect(action, findsOneWidget);
      await tester.tap(action);
      await settle(tester);
      expect(ctx.container.read(navigationProvider), AppScreen.stations);
    });

    testWidgets('list, removing with trash can, event', (tester) async {
      final ctx = await pumpScreen(
        tester,
        const FavoritesScreen(),
        favorites: <Favorite>[
          fav('Waterfall', 'Michael Calfan'),
          fav('Last Night', 'Bruno Mars', station: 'linefmrap'),
        ],
      );
      expect(find.text('Waterfall'), findsOneWidget);
      expect(find.text('Last Night'), findsOneWidget);

      await tester.tap(action('Waterfall aus Favoriten entfernen'));
      await settle(tester);
      expect(find.text('Waterfall'), findsNothing);
      expect(
        ctx.container.read(favoritesProvider).map((f) => f.title),
        <String>['Last Night'],
      );
      expect(ctx.prefs.readFavorites().map((f) => f.title), <String>[
        'Last Night',
      ]);
      expect(ctx.telemetry.events, <String>['favorite_remove']);

      await tester.tap(action('Last Night aus Favoriten entfernen'));
      await settle(tester);
      expect(find.text('Noch keine Favoriten gespeichert.'), findsOneWidget);
    });

    testWidgets('export: choosing CSV calls share service and reports event', (
      tester,
    ) async {
      final ctx = await pumpScreen(
        tester,
        const FavoritesScreen(),
        favorites: <Favorite>[fav('Waterfall', 'Michael Calfan')],
      );
      await tester.tap(action('Favoriten exportieren'));
      await settle(tester);
      expect(find.text('Als CSV-Datei'), findsOneWidget);
      expect(find.text('Als Text'), findsOneWidget);

      await tester.tap(find.text('Als CSV-Datei'));
      await settle(tester);
      expect(ctx.share.exports, hasLength(1));
      expect(ctx.share.exports.single.$2, ExportFormat.csv);
      expect(ctx.share.exports.single.$1.single.title, 'Waterfall');
      expect(ctx.telemetry.events, <String>['export_favorites{format: csv}']);
    });

    testWidgets('export fails: notice, no event', (tester) async {
      final ctx = await pumpScreen(
        tester,
        const FavoritesScreen(),
        favorites: <Favorite>[fav('Waterfall', 'Michael Calfan')],
        shareFails: true,
      );
      await tester.tap(action('Favoriten exportieren'));
      await settle(tester);
      await tester.tap(find.text('Als Text'));
      await settle(tester);
      expect(
        find.text('Der Export hat nicht geklappt. Versuche es noch einmal.'),
        findsOneWidget,
      );
      expect(ctx.telemetry.events, isEmpty);
    });

    testWidgets('cancelling the export sheet does nothing', (tester) async {
      final ctx = await pumpScreen(
        tester,
        const FavoritesScreen(),
        favorites: <Favorite>[fav('Waterfall', 'Michael Calfan')],
      );
      await tester.tap(action('Favoriten exportieren'));
      await settle(tester);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);
      expect(ctx.share.exports, isEmpty);
    });
  });
}
