import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/domain/favorites/favorites_import.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// File type filter for the dialog: own export as CSV or text.
const XTypeGroup favoritesImportTypes = XTypeGroup(
  label: 'LINEFM',
  extensions: <String>['csv', 'txt'],
  mimeTypes: <String>['text/csv', 'text/plain', 'text/comma-separated-values'],
  uniformTypeIdentifiers: <String>[
    'public.comma-separated-values-text',
    'public.plain-text',
  ],
);

/// Opens the system file dialog. Replaceable for tests.
typedef FavoritesFilePicker = Future<XFile?> Function();

Future<XFile?> _systemPicker() =>
    openFile(acceptedTypeGroups: const <XTypeGroup>[favoritesImportTypes]);

/// Import entry: pick a file (CSV or text from the own
/// export), read it, merge it with the existing favorites, result
/// as a SnackBar. Web: `<input type=file>` via file_selector_web; Android,
/// iOS, macOS, Windows, Linux: system file dialog.
Future<void> startFavoritesImport(
  BuildContext context,
  WidgetRef ref, {
  FavoritesFilePicker picker = _systemPicker,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  // Replace the previous message (e.g. from the last import) immediately instead of queueing.
  void show(String text) => messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  final XFile? file;
  try {
    file = await picker();
  } on Object catch (e) {
    logError('File dialog for the import not opened', e);
    show(l10n.favoritesImportFailed);
    return;
  }
  if (file == null) return;

  final FavoritesImportResult result;
  try {
    if (await file.length() > FavoritesImport.maxBytes) {
      throw const FormatException('File too large');
    }
    final bytes = await file.readAsBytes();
    result = FavoritesImport.parse(utf8.decode(bytes, allowMalformed: true));
  } on Object catch (e) {
    logError('Favorites import: file not readable', e);
    show(l10n.favoritesImportFailed);
    return;
  }

  final added = ref
      .read(favoritesProvider.notifier)
      .importFavorites(result.favorites);
  final message = result.skipped == 0
      ? l10n.favoritesImportDone(added)
      : '${l10n.favoritesImportDone(added)} '
            '${l10n.favoritesImportSkipped(result.skipped)}';
  show(message);
}
