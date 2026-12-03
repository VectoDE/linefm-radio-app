import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/favorite.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/features/favorites/favorites_export_sheet.dart';
import 'package:linefm_radio/features/favorites/favorites_header_button.dart';
import 'package:linefm_radio/features/favorites/favorites_import_action.dart';
import 'package:linefm_radio/features/favorites/favorites_screen.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'feature_host.dart';
import 'history_favorites_helpers.dart';

void main() {
  final de = lookupAppLocalizations(const Locale('de'));

  group('FavoritesScreen', () {
    testWidgets('removing offers undo which restores the favorite', (
      tester,
    ) async {
      final ctx = await pumpScreen(
        tester,
        const FavoritesScreen(),
        favorites: <Favorite>[fav('Song', 'Band')],
      );
      await tester.tap(action(de.favoritesRemove('Song')));
      await tester.pump();
      // A second tap while the row is leaving is ignored.
      await tester.tap(action(de.favoritesRemove('Song')), warnIfMissed: false);
      await tester.pump(const Duration(seconds: 1));
      expect(ctx.container.read(favoritesProvider), isEmpty);
      tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed();
      await settle(tester);
      expect(ctx.container.read(favoritesProvider), hasLength(1));
    });

    testWidgets('without animations the row goes at once', (tester) async {
      final ctx = await pumpScreen(
        tester,
        const FavoritesScreen(),
        favorites: <Favorite>[fav('Song', 'Band')],
        disableAnimations: true,
      );
      await tester.tap(action(de.favoritesRemove('Song')));
      await settle(tester);
      expect(ctx.container.read(favoritesProvider), isEmpty);
    });

    testWidgets('unknown station and missing artist still render', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const FavoritesScreen(),
        favorites: <Favorite>[fav('Only title', '', station: 'gone-station')],
      );
      expect(find.text('Only title'), findsOneWidget);
    });

    testWidgets('the import button opens the system picker (cancelled)', (
      tester,
    ) async {
      const channel = MethodChannel('plugins.flutter.io/file_selector');
      var calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls++;
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      await pumpScreen(tester, const FavoritesScreen());
      await tester.tap(action(de.favoritesImport));
      await settle(tester);
      expect(calls, 1);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('the empty state leads to the stations', (tester) async {
      final ctx = await pumpScreen(tester, const FavoritesScreen());
      await tester.tap(find.text(de.favoritesDiscover));
      await settle(tester);
      expect(ctx.container.read(navigationProvider), AppScreen.stations);
    });
  });

  group('import result message', () {
    testWidgets('skipped entries are reported next to the count', (
      tester,
    ) async {
      final host = FeatureHost();
      final name = stationsCatalog.first.displayName;
      final text = 'Band - Song ($name)\nBand - Other (No Such Station)\n';
      await tester.pumpWidget(
        host.app(
          Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => startFavoritesImport(
                context,
                ref,
                picker: () async => XFile.fromData(
                  Uint8List.fromList(utf8.encode(text)),
                  name: 'f.txt',
                ),
              ),
              child: const Text('Import'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Import'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          '${de.favoritesImportDone(1)} ${de.favoritesImportSkipped(1)}',
        ),
        findsOneWidget,
      );
    });
  });

  group('export', () {
    testWidgets('nothing to export shows the hint', (tester) async {
      final host = FeatureHost();
      await tester.pumpWidget(
        host.app(
          Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => startFavoritesExport(context, ref),
              child: const Text('Export'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Export'));
      await tester.pump();
      expect(find.text(de.favoritesExportEmpty), findsOneWidget);
    });
  });

  group('FavoritesHeaderButton', () {
    Future<List<int>> pump(
      WidgetTester tester, {
      VoidCallback? onPressed,
    }) async {
      final host = FeatureHost();
      await tester.pumpWidget(
        host.app(FavoritesHeaderButton(key: UniqueKey(), onPressed: onPressed)),
      );
      return <int>[];
    }

    testWidgets('an own handler replaces the navigation', (tester) async {
      var pressed = 0;
      await pump(tester, onPressed: () => pressed++);
      await tester.tap(find.byType(InkResponse));
      expect(pressed, 1);
    });

    testWidgets('the screen reader action navigates to the favorites', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pump(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FavoritesHeaderButton)),
      );
      tester.semantics.tap(find.semantics.byLabel(de.favoritesButton));
      await tester.pump();
      expect(container.read(navigationProvider), AppScreen.favorites);
      handle.dispose();
    });
  });
}
