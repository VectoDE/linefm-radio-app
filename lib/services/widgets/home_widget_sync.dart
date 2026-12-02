import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, visibleForTesting;
import 'package:home_widget/home_widget.dart';
import 'package:http/http.dart' as http;
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/core/net/capped_get.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/l10n/system_l10n.dart';

/// Writes widget data (home_widget). Android: P16, iOS: P17.
abstract interface class HomeWidgetSync {
  Future<void> update({Station? station, Track? track, required bool playing});
}

class NoopHomeWidgetSync implements HomeWidgetSync {
  const NoopHomeWidgetSync();

  @override
  Future<void> update({
    Station? station,
    Track? track,
    required bool playing,
  }) async {}
}

/// Keys in the widget storage (`HomeWidgetPreferences`). The Kotlin
/// provider `de.linefm.app.widget.LinefmWidgetProvider` reads the same
/// names (`WidgetKeys` there).
abstract final class HomeWidgetKeys {
  static const String stationSlug = 'station_slug';
  static const String stationName = 'station_name';
  static const String title = 'title';
  static const String artist = 'artist';
  static const String playing = 'playing';
  static const String coverPath = 'cover_path';
  static const String idleText = 'idle_text';
  static const String playLabel = 'play_label';
  static const String stopLabel = 'stop_label';
}

/// Fully qualified name of the Android widget provider.
const String androidWidgetProvider =
    'de.linefm.app.widget.LinefmWidgetProvider';

/// WidgetKit kind (`kind`) of the iOS widget (`ios/LinefmWidget`).
const String iosWidgetKind = 'LinefmWidget';

/// App group through which the app and the iOS widget share data (spec 2.2).
const String iosAppGroupId = 'group.de.linefm.app';

/// File key of the cover (home_widget stores it under
/// `<app-support>/home_widget/linefm_cover.jpg`).
const String _coverFileKey = 'linefm_cover';

/// Largest cover file that is loaded (iTunes 300x300 is about 30 KB).
const int _maxCoverBytes = 1024 * 1024;

/// Access to home_widget, replaceable for tests.
abstract interface class HomeWidgetBackend {
  Future<void> save(String key, Object? value);
  Future<void> saveCover(Uint8List bytes);
  Future<void> refresh();
}

class _PluginBackend implements HomeWidgetBackend {
  const _PluginBackend();

  @override
  Future<void> save(String key, Object? value) =>
      HomeWidget.saveWidgetData<Object>(key, value);

  @override
  Future<void> saveCover(Uint8List bytes) =>
      HomeWidget.saveFile(_coverFileKey, bytes, extension: 'jpg').then(
        (path) =>
            HomeWidget.saveWidgetData<String>(HomeWidgetKeys.coverPath, path),
      );

  @override
  Future<void> refresh() => HomeWidget.updateWidget(
    qualifiedAndroidName: androidWidgetProvider,
    iOSName: iosWidgetKind,
  );
}

/// Loads cover bytes; null on error.
typedef CoverFetcher = Future<Uint8List?> Function(Uri url);

/// Home screen widget on Android and iOS (spec 2.2): station, title, artist,
/// playback state and a locally stored cover (300x300). The
/// play/stop button in the widget decides based on `playing` whether it stops
/// playback via the media key or starts the app via
/// `linefm://play?station=<slug>`.
///
/// Writes only on changes; the cover is loaded only for a new
/// address. Errors are logged and never thrown.
class AndroidHomeWidgetSync implements HomeWidgetSync {
  AndroidHomeWidgetSync({
    HomeWidgetBackend? backend,
    CoverFetcher? fetchCover,
    Locale Function()? locale,
  }) : _backend = backend ?? const _PluginBackend(),
       _fetchCover = fetchCover ?? _httpFetchCover,
       _locale = locale ?? effectiveSystemLocale;

  final HomeWidgetBackend _backend;
  final CoverFetcher _fetchCover;
  final Locale Function() _locale;

  Map<String, Object?>? _written;
  Uri? _coverUrl;
  Future<void> _pending = Future<void>.value();

  @override
  Future<void> update({Station? station, Track? track, required bool playing}) {
    // One after another, so that a slow cover fetch does not overwrite a newer
    // state.
    // [_apply] catches every error itself, so the chain never fails.
    return _pending = _pending.then(
      (_) => _apply(station: station, track: track, playing: playing),
    );
  }

  Future<void> _apply({
    Station? station,
    Track? track,
    required bool playing,
  }) async {
    try {
      final values = widgetValues(
        station: station,
        track: track,
        playing: playing,
        l10n: lookupAppLocalizations(_supported(_locale())),
      );
      final coverUrl = coverUrlFor(track);
      final coverChanged = coverUrl != _coverUrl;
      final previous = _written;
      if (!coverChanged && previous != null && _sameMap(previous, values)) {
        return;
      }
      for (final entry in values.entries) {
        if (previous == null || previous[entry.key] != entry.value) {
          await _backend.save(entry.key, entry.value);
        }
      }
      _written = values;
      if (coverChanged) {
        _coverUrl = coverUrl;
        final bytes = coverUrl == null ? null : await _fetchCover(coverUrl);
        if (bytes == null) {
          // Without a cover the widget shows the bundled station logo.
          await _backend.save(HomeWidgetKeys.coverPath, null);
        } else {
          await _backend.saveCover(bytes);
        }
      }
      await _backend.refresh();
    } on Object catch (e, st) {
      // logError must never throw: update() chains on this future and relies
      // on it never failing.
      logError('Home screen widget not updated', e, st);
    }
  }

  /// Values for the widget storage.
  @visibleForTesting
  static Map<String, Object?> widgetValues({
    required Station? station,
    required Track? track,
    required bool playing,
    required AppLocalizations l10n,
  }) {
    final hasTrack =
        track != null && (track.title.isNotEmpty || track.artist.isNotEmpty);
    return <String, Object?>{
      HomeWidgetKeys.stationSlug: station?.slug,
      HomeWidgetKeys.stationName: station?.displayName,
      HomeWidgetKeys.title: hasTrack ? track.title : null,
      HomeWidgetKeys.artist: hasTrack ? track.artist : null,
      HomeWidgetKeys.playing: playing,
      HomeWidgetKeys.idleText: l10n.widgetIdle,
      HomeWidgetKeys.playLabel: l10n.playerStart,
      HomeWidgetKeys.stopLabel: l10n.playerStop,
    };
  }

  /// Cover address for the widget: https only, iTunes images at 300x300.
  @visibleForTesting
  static Uri? coverUrlFor(Track? track) {
    final raw = track?.artworkUrl;
    if (raw == null || raw.isEmpty) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    final path = uri.path.replaceFirstMapped(
      RegExp(r'/(\d+)x(\d+)(bb)?\.(jpg|jpeg|png)$'),
      (m) => '/300x300${m[3] ?? ''}.${m[4]}',
    );
    return uri.replace(path: path);
  }

  static Locale _supported(Locale locale) =>
      AppLocalizations.supportedLocales.any(
        (l) => l.languageCode == locale.languageCode,
      )
      ? Locale(locale.languageCode)
      : const Locale('en');

  static bool _sameMap(Map<String, Object?> a, Map<String, Object?> b) {
    // Both maps always hold the same keys (see [widgetValues]).
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }
}

Future<Uint8List?> _httpFetchCover(Uri url) async {
  final client = http.Client();
  try {
    return await getCappedImage(
      client,
      url,
      maxBytes: _maxCoverBytes,
    ).timeout(const Duration(seconds: 8));
  } on Object catch (e) {
    logError('Widget cover not loaded', e);
    return null;
  } finally {
    client.close();
  }
}

bool get _isAndroid =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

bool get _isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// Matching implementation for the platform (Android and iOS: home_widget,
/// otherwise no-op). iOS reads the same keys from the app group
/// [iosAppGroupId] (`ios/LinefmWidget/LinefmWidget.swift`).
HomeWidgetSync createHomeWidgetSync() =>
    _isAndroid || _isIos ? AndroidHomeWidgetSync() : const NoopHomeWidgetSync();

/// Initializes the home screen widget: at start nothing is running yet,
/// so a possibly stale "playing" status (app closed during
/// playback) is reset. Afterwards the PlayerController writes
/// via [HomeWidgetSync.update].
Future<void> initHomeWidget() async {
  if (!_isAndroid && !_isIos) return;
  try {
    if (_isIos) await HomeWidget.setAppGroupId(iosAppGroupId);
    await HomeWidget.saveWidgetData<bool>(HomeWidgetKeys.playing, false);
    await HomeWidget.updateWidget(
      qualifiedAndroidName: androidWidgetProvider,
      iOSName: iosWidgetKind,
    );
  } on Object catch (e) {
    logError('Home screen widget not initialized', e);
  }
}
