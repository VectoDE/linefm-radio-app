import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/favorite.dart';
import 'package:linefm_radio/domain/favorites/favorites_export.dart';
import 'package:linefm_radio/domain/favorites/favorites_import.dart';
import 'package:linefm_radio/domain/favorites/favorites_logic.dart';
import 'package:linefm_radio/features/favorites/favorites_import_action.dart';
import 'package:material_ui/material_ui.dart';

import 'feature_host.dart';

const _failed =
    'Die Datei ließ sich nicht lesen. Wähle einen Export aus LINEFM Radio '
    '(CSV oder Text).';

Favorite _fav(String slug, String artist, String title) => Favorite(
  key: FavoritesLogic.keyFor(stationSlug: slug, artist: artist, title: title),
  stationSlug: slug,
  title: title,
  artist: artist,
);

/// Import flow around the (well-tested) parser: dialog errors,
/// size limit, broken UTF-8, cancel and result message.
void main() {
  Future<FeatureHost> run(
    WidgetTester tester,
    FavoritesFilePicker picker,
  ) async {
    final host = FeatureHost();
    await tester.pumpWidget(
      host.app(
        Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () => startFavoritesImport(context, ref, picker: picker),
            child: const Text('Import'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    return host;
  }

  XFile file(List<int> bytes) =>
      XFile.fromData(Uint8List.fromList(bytes), name: 'favoriten.csv');

  testWidgets('CSV export is imported, message with count', (tester) async {
    final csv = FavoritesExport.build(<Favorite>[
      _fav('linefm', 'Band', 'Song'),
    ], ExportFormat.csv);
    final host = await run(tester, () async => file(utf8.encode(csv)));
    expect(find.text('1 Favorit importiert.'), findsOneWidget);
    expect(host.prefs.readFavorites().single.title, 'Song');
  });

  testWidgets('cancel in the dialog: no message', (tester) async {
    await run(tester, () async => null);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('dialog throws: error message', (tester) async {
    await run(tester, () async => throw StateError('no dialog'));
    expect(find.text(_failed), findsOneWidget);
  });

  testWidgets('larger than 2 MiB: error message, nothing imported', (
    tester,
  ) async {
    final host = await run(
      tester,
      () async => file(List<int>.filled(FavoritesImport.maxBytes + 1, 65)),
    );
    expect(find.text(_failed), findsOneWidget);
    expect(host.prefs.readFavorites(), isEmpty);
  });

  testWidgets('broken UTF-8 and foreign content: error message', (
    tester,
  ) async {
    await run(tester, () async => file(<int>[0xff, 0xfe, 0x00, 0x41]));
    expect(find.text(_failed), findsOneWidget);
  });
}
