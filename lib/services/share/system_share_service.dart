import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Locale;

import 'package:file_selector/file_selector.dart' show getSaveLocation;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/core/net/external_url_policy.dart';
import 'package:linefm_radio/domain/favorite.dart';
import 'package:linefm_radio/domain/favorites/favorites_export.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/l10n/system_l10n.dart';
import 'package:linefm_radio/services/share/file_delivery.dart' as delivery;
import 'package:linefm_radio/services/share/share_feedback.dart';
import 'package:linefm_radio/services/share/share_links.dart';
import 'package:linefm_radio/services/share/share_service.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Result of a share attempt.
enum ShareStatus {
  /// The share menu was used (or the result is unknown).
  shared,

  /// User cancelled.
  dismissed,

  /// There is no sharing on this device/browser.
  unavailable,
}

/// Platform accesses of the share service; replaceable in tests.
abstract interface class ShareBackend {
  bool get isWeb;
  TargetPlatform get platform;

  Future<ShareStatus> shareText(String text);

  Future<ShareStatus> shareFile(Uint8List bytes, String name, String mime);

  Future<void> copyToClipboard(String text);

  /// Browser download (web only).
  void download(String name, Uint8List bytes, String mime);

  /// Write the file to the downloads folder, returns the path.
  Future<String> saveToDownloads(String name, Uint8List bytes);

  /// Ask for the target with the system save dialog and write the file
  /// there. Returns the path, or `null` if the user cancelled. Used on macOS,
  /// where the App Sandbox only allows writing to a place the user chose.
  Future<String?> saveWithDialog(String name, Uint8List bytes);

  Future<bool> launch(Uri uri);
}

/// Real platform accesses: share_plus, clipboard, url_launcher.
class PluginShareBackend implements ShareBackend {
  /// [saveFile] writes into the downloads folder; tests replace it.
  const PluginShareBackend({this.saveFile = delivery.saveToDownloadFolder});

  final Future<String> Function(String name, Uint8List bytes) saveFile;

  @override
  bool get isWeb => kIsWeb;

  @override
  TargetPlatform get platform => defaultTargetPlatform;

  static ShareStatus _map(ShareResult result) => switch (result.status) {
    ShareResultStatus.success => ShareStatus.shared,
    ShareResultStatus.dismissed => ShareStatus.dismissed,
    ShareResultStatus.unavailable => ShareStatus.shared,
  };

  @override
  Future<ShareStatus> shareText(String text) async {
    try {
      // No mailto substitute: without the Web Share API we copy instead.
      return _map(
        await SharePlus.instance.share(
          ShareParams(text: text, mailToFallbackEnabled: false),
        ),
      );
    } on Object catch (e) {
      logError('Sharing unavailable', e);
      return ShareStatus.unavailable;
    }
  }

  @override
  Future<ShareStatus> shareFile(
    Uint8List bytes,
    String name,
    String mime,
  ) async {
    try {
      return _map(
        await SharePlus.instance.share(
          ShareParams(
            files: <XFile>[XFile.fromData(bytes, mimeType: mime, name: name)],
            fileNameOverrides: <String>[name],
            downloadFallbackEnabled: false,
          ),
        ),
      );
    } on Object catch (e) {
      logError('File sharing unavailable', e);
      return ShareStatus.unavailable;
    }
  }

  @override
  Future<void> copyToClipboard(String text) =>
      Clipboard.setData(ClipboardData(text: text));

  @override
  void download(String name, Uint8List bytes, String mime) =>
      delivery.triggerBrowserDownload(name, bytes, mime);

  @override
  Future<String> saveToDownloads(String name, Uint8List bytes) =>
      saveFile(name, bytes);

  @override
  Future<String?> saveWithDialog(String name, Uint8List bytes) async {
    final location = await getSaveLocation(suggestedName: name);
    if (location == null) return null;
    await XFile.fromData(bytes, name: name).saveTo(location.path);
    return location.path;
  }

  @override
  Future<bool> launch(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Share, export and links via the system functions (spec 2.2, footnote 10).
///
/// - Share song/station: share menu (`share_plus`; web: Web Share API).
///   If there is no sharing (Linux, browser without Web Share API), the text lands
///   in the clipboard and the app reports "Copied to the
///   clipboard.".
/// - Export favorites: CSV (UTF-8 with BOM, semicolon, opens in Excel
///   with correct umlauts) or text list as a FILE. Android/iOS/macOS:
///   share menu. macOS without sharing: save dialog (App Sandbox, no
///   downloads entitlement). Windows: share menu, otherwise downloads
///   folder. Linux: downloads folder with a hint of the path. Web: browser
///   download.
/// - Links: external app or new browser tab; failure throws an
///   exception so that the caller can show
///   "The link could not be opened.".
class SystemShareService implements ShareService {
  SystemShareService({
    required this.webBaseUrl,
    Locale? Function()? locale,
    this._backend = const PluginShareBackend(),
    void Function(ShareFeedback feedback)? feedback,
  }) : _locale = locale ?? effectiveSystemLocale,
       _feedback = feedback ?? ShareFeedbackBus.emit;

  final String webBaseUrl;
  final Locale? Function() _locale;
  final ShareBackend _backend;
  final void Function(ShareFeedback feedback) _feedback;

  bool get _de => _locale()?.languageCode == 'de';

  AppLocalizations get _l10n =>
      lookupAppLocalizations(Locale(_de ? 'de' : 'en'));

  /// Link to the station (same format as "Share station").
  String stationUrl(Station station) =>
      ShareLinks.stationUrl(webBaseUrl, station);

  @override
  Future<void> shareSong(Station station, Track track) async {
    try {
      await shareText(
        _l10n.shareSongText(
          track.artist,
          station.displayName,
          track.title,
          stationUrl(station),
        ),
      );
    } on Object catch (e) {
      logError('Share song', e);
      _feedback(const ShareFeedback(ShareFeedbackKind.failed));
    }
  }

  @override
  Future<void> shareText(String text) async {
    final status = _backend.platform == TargetPlatform.linux && !_backend.isWeb
        ? ShareStatus.unavailable
        : await _backend.shareText(text);
    if (status != ShareStatus.unavailable) return;
    await _backend.copyToClipboard(text);
    _feedback(const ShareFeedback(ShareFeedbackKind.copied));
  }

  @override
  Future<void> exportFavorites(
    List<Favorite> favorites,
    ExportFormat format,
  ) async {
    final content = FavoritesExport.build(
      favorites,
      format,
      labels: _de ? FavoritesExportLabels.de : FavoritesExportLabels.en,
    );
    final isCsv = format == ExportFormat.csv;
    final name = exportFileName(format, de: _de);
    final mime = isCsv ? 'text/csv' : 'text/plain';
    final bytes = Uint8List.fromList(
      utf8.encode(isCsv ? content : '$content\n'),
    );

    if (_backend.isWeb) {
      _backend.download(name, bytes, '$mime;charset=utf-8');
      return;
    }
    final desktop = switch (_backend.platform) {
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.macOS => true,
      _ => false,
    };
    if (_backend.platform != TargetPlatform.linux) {
      final status = await _backend.shareFile(bytes, name, mime);
      if (status != ShareStatus.unavailable) return;
      if (!desktop) throw StateError('Sharing files unavailable');
    }
    if (_backend.platform == TargetPlatform.macOS) {
      final chosen = await _backend.saveWithDialog(name, bytes);
      if (chosen != null) {
        _feedback(ShareFeedback(ShareFeedbackKind.savedTo, path: chosen));
      }
      return;
    }
    final path = await _backend.saveToDownloads(name, bytes);
    _feedback(ShareFeedback(ShareFeedbackKind.savedTo, path: path));
  }

  /// `linefm-favoriten.csv` or `linefm-favorites.txt`.
  static String exportFileName(ExportFormat format, {required bool de}) {
    final base = de ? 'linefm-favoriten' : 'linefm-favorites';
    return format == ExportFormat.csv ? '$base.csv' : '$base.txt';
  }

  @override
  Future<void> openUrl(Uri uri) async {
    if (!isAllowedExternalUri(uri)) {
      throw StateError('Link not allowed: ${uri.scheme}://${uri.host}');
    }
    final ok = await _backend.launch(uri);
    if (!ok) throw StateError('Link could not be opened: $uri');
  }
}
