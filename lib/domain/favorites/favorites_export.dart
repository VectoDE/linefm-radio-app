import 'dart:ui' show Locale;

import 'package:linefm_radio/domain/favorite.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';

enum ExportFormat { csv, text }

/// Column headers of the CSV export per language.
class FavoritesExportLabels {
  const FavoritesExportLabels({
    required this.title,
    required this.artist,
    required this.station,
    required this.savedAt,
  });

  /// Column headers from the ARB files.
  factory FavoritesExportLabels.fromLocalizations(AppLocalizations l10n) =>
      FavoritesExportLabels(
        title: l10n.exportColumnTitle,
        artist: l10n.exportColumnArtist,
        station: l10n.exportColumnStation,
        savedAt: l10n.exportColumnSavedAt,
      );

  static final FavoritesExportLabels de =
      FavoritesExportLabels.fromLocalizations(
        lookupAppLocalizations(const Locale('de')),
      );

  static final FavoritesExportLabels en =
      FavoritesExportLabels.fromLocalizations(
        lookupAppLocalizations(const Locale('en')),
      );

  final String title;
  final String artist;
  final String station;
  final String savedAt;
}

/// Export of the favorites: CSV (UTF-8 with BOM, semicolon, CRLF; opens
/// correctly in German Excel right away) or a text list.
class FavoritesExport {
  const FavoritesExport._();

  /// Byte order mark so that Excel recognizes UTF-8.
  static const String bom = '﻿';

  static String build(
    List<Favorite> favorites,
    ExportFormat format, {
    FavoritesExportLabels? labels,
  }) => switch (format) {
    ExportFormat.csv => _csv(favorites, labels ?? FavoritesExportLabels.de),
    ExportFormat.text => _text(favorites),
  };

  static String stationName(Favorite f) =>
      stationBySlug(f.stationSlug)?.displayName ?? f.stationSlug;

  static String _csv(List<Favorite> favorites, FavoritesExportLabels labels) {
    final rows = <List<String>>[
      <String>[labels.title, labels.artist, labels.station, labels.savedAt],
      for (final f in favorites)
        <String>[f.title, f.artist, stationName(f), formatDate(f.savedAt)],
    ];
    return bom + rows.map((r) => r.map(escapeCsv).join(';')).join('\r\n');
  }

  static String _text(List<Favorite> favorites) => favorites
      .map((f) {
        final who = f.artist.isEmpty ? f.title : '${f.artist} - ${f.title}';
        return '$who (${stationName(f)})';
      })
      .join('\n');

  /// Field escaping per RFC 4180 (double the quotes, wrap the field when it
  /// contains the separator, quotes or a line break) plus protection against
  /// formula injection in spreadsheets: fields starting with `=`, `+`, `-`,
  /// `@`, tab or CR get a leading `'`.
  static String escapeCsv(String value) {
    var v = value;
    if (v.isNotEmpty && '=+-@\t\r'.contains(v[0])) v = "'$v";
    if (v.contains(';') ||
        v.contains('"') ||
        v.contains('\n') ||
        v.contains('\r')) {
      return '"${v.replaceAll('"', '""')}"';
    }
    return v;
  }

  /// `yyyy-MM-dd HH:mm` in local time; empty without a date.
  static String formatDate(DateTime? date) {
    if (date == null) return '';
    final d = date.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)} '
        '${two(d.hour)}:${two(d.minute)}';
  }
}
