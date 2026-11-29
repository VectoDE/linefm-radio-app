import 'dart:convert';

import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/data/storage/prefs_keys.dart';
import 'package:linefm_radio/data/storage/prefs_store.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/domain/favorite.dart';
import 'package:linefm_radio/domain/favorites/favorite_stations_logic.dart';
import 'package:linefm_radio/domain/favorites/favorites_logic.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'package:linefm_radio/data/storage/prefs_keys.dart';

/// [PrefsStore] auf Basis von `shared_preferences` (Web: localStorage).
///
/// Verhalten wie die Web-App (`readStoredValue`/`storeValue`/
/// `clearAppStorage`):
/// * Ohne Speicher-Bestaetigung wird nichts geschrieben, Lesen liefert die
///   Standardwerte. Beim Start ohne Bestaetigung werden Altdaten entfernt.
/// * [clearAll] loescht alle Daten samt Bestaetigung, behaelt aber
///   "Cover laden: aus", damit danach keine Anfrage an Apple startet.
/// * Die Telemetrie-Einwilligung zaehlt ebenfalls als Speicherung und folgt
///   derselben Regel; ohne Bestaetigung wird die Entscheidung nicht gemerkt.
/// * Ausnahme: "Cover laden: aus" wird auch ohne Bestaetigung gemerkt
///   ([PrefsKeys.privacyPreferences]) und uebersteht [clearAll]. Zurueck auf
///   "an" geht es nur ueber den Schalter selbst.
/// * Ausnahme: die gewaehlte App-Sprache wird sofort und auch ohne
///   Bestaetigung gespeichert ([PrefsKeys.explicitChoices]), ist aber mit
///   [clearAll] weg.
/// * Die Lautstaerke wird nur gelesen und geschrieben, solange
///   "Lautstaerke merken" aktiv ist.
///
/// Lesen ist synchron aus dem Cache von `SharedPreferences`; Schreibfehler
/// werden wie in der Web-App verschluckt (nur Debug-Log).
class SharedPrefsStore implements PrefsStore {
  SharedPrefsStore(this._prefs)
    : _consent = _readBool(_prefs, PrefsKeys.storageConsent) ?? false;

  /// Oeffnet den Speicher und raeumt ohne Bestaetigung Altdaten weg.
  static Future<SharedPrefsStore> open() async {
    final store = SharedPrefsStore(await SharedPreferences.getInstance());
    if (!store._consent) await store._removeData();
    return store;
  }

  final SharedPreferences _prefs;
  bool _consent;

  @override
  bool get storageConsent => _consent;

  @override
  Future<void> setStorageConsent({required bool value}) async {
    _consent = value;
    if (value) {
      await _write(() => _prefs.setBool(PrefsKeys.storageConsent, true));
    } else {
      await _removeData();
      await _write(() => _prefs.remove(PrefsKeys.storageConsent));
    }
  }

  @override
  List<Favorite> readFavorites() {
    if (!_consent) return <Favorite>[];
    return FavoritesLogic.decode(_readString(PrefsKeys.favorites));
  }

  @override
  Future<void> writeFavorites(List<Favorite> favorites) async {
    if (!_consent) return;
    await _write(
      () => _prefs.setString(
        PrefsKeys.favorites,
        FavoritesLogic.encode(favorites),
      ),
    );
  }

  @override
  Set<String> readFavoriteStations() {
    if (!_consent) return const <String>{};
    return FavoriteStationsLogic.decode(
      _readString(PrefsKeys.favoriteStations),
    );
  }

  @override
  Future<void> writeFavoriteStations(Set<String> slugs) async {
    if (!_consent) return;
    await _write(
      () => _prefs.setString(
        PrefsKeys.favoriteStations,
        FavoriteStationsLogic.encode(slugs),
      ),
    );
  }

  @override
  double? readVolume() {
    if (!_consent || !readSettings().rememberVolume) return null;
    final value = _prefs.get(PrefsKeys.volume);
    final volume = switch (value) {
      final num n => n.toDouble(),
      final String s => double.tryParse(s),
      _ => null,
    };
    if (volume == null || !volume.isFinite) return null;
    return volume.clamp(0.0, 1.0);
  }

  @override
  Future<void> writeVolume(double volume) async {
    if (!_consent || !readSettings().rememberVolume || !volume.isFinite) return;
    await _write(
      () => _prefs.setDouble(PrefsKeys.volume, volume.clamp(0.0, 1.0)),
    );
  }

  @override
  AppSettings readSettings() {
    const defaults = AppSettings();
    if (!_consent) {
      final artwork = _readBool(_prefs, PrefsKeys.loadArtwork);
      return defaults.copyWith(
        loadArtwork: artwork ?? defaults.loadArtwork,
        language: _readLanguage(),
        preloadStreams: _readBool(_prefs, PrefsKeys.preloadStreams) ?? false,
      );
    }
    return AppSettings.fromJson(<String, Object?>{
      'marquee': _readBool(_prefs, PrefsKeys.marquee),
      'rememberVolume': _readBool(_prefs, PrefsKeys.rememberVolume),
      'autoplay': _readBool(_prefs, PrefsKeys.autoplay),
      'closeToTray': _readBool(_prefs, PrefsKeys.closeToTray),
      'themeMode': _readString(PrefsKeys.themeMode),
      'loadArtwork': _readBool(_prefs, PrefsKeys.loadArtwork),
      'keyboardShortcuts': _readBool(_prefs, PrefsKeys.keyboardShortcuts),
      'language': _readString(PrefsKeys.language),
      'coverCacheLimit': _readString(PrefsKeys.coverCacheLimit),
      'preloadStreams': _readBool(_prefs, PrefsKeys.preloadStreams),
      'updateChannel': _readString(PrefsKeys.updateChannel),
      'skippedUpdateVersion': _readString(PrefsKeys.skippedUpdate),
    });
  }

  @override
  Future<void> writeSettings(AppSettings settings) async {
    if (!_consent) {
      await _write(
        () => settings.loadArtwork
            ? _prefs.remove(PrefsKeys.loadArtwork)
            : _prefs.setBool(PrefsKeys.loadArtwork, false),
      );
      await _writeLanguage(settings.language);
      await _writePreloadStreams(settings.preloadStreams);
      return;
    }
    await _writePreloadStreams(settings.preloadStreams);
    await _write(() async {
      await _prefs.setBool(PrefsKeys.marquee, settings.marquee);
      await _prefs.setBool(PrefsKeys.rememberVolume, settings.rememberVolume);
      await _prefs.setBool(PrefsKeys.autoplay, settings.autoplay);
      await _prefs.setBool(PrefsKeys.closeToTray, settings.closeToTray);
      await _prefs.setString(PrefsKeys.themeMode, settings.themeMode.name);
      await _prefs.setBool(PrefsKeys.loadArtwork, settings.loadArtwork);
      await _prefs.setBool(
        PrefsKeys.keyboardShortcuts,
        settings.keyboardShortcuts,
      );
      await _prefs.setString(
        PrefsKeys.coverCacheLimit,
        settings.coverCacheLimit.name,
      );
      await _prefs.setString(PrefsKeys.updateChannel, settings.updateChannel);
      await _prefs.setString(
        PrefsKeys.skippedUpdate,
        settings.skippedUpdateVersion,
      );
      return true;
    });
    await _writeLanguage(settings.language);
  }

  AppLanguage _readLanguage() {
    final stored = _readString(PrefsKeys.language);
    return AppLanguage.values.firstWhere(
      (l) => l.name == stored,
      orElse: () => AppLanguage.system,
    );
  }

  Future<void> _writeLanguage(AppLanguage language) => _write(
    () => language == AppLanguage.system
        ? _prefs.remove(PrefsKeys.language)
        : _prefs.setString(PrefsKeys.language, language.name),
  );

  Future<void> _writePreloadStreams(bool on) => _write(
    () => on
        ? _prefs.setBool(PrefsKeys.preloadStreams, true)
        : _prefs.remove(PrefsKeys.preloadStreams),
  );

  @override
  String? readLastStation() =>
      _consent ? _readString(PrefsKeys.lastStation) : null;

  @override
  Future<void> writeLastStation(String slug) async {
    if (!_consent) return;
    await _write(() => _prefs.setString(PrefsKeys.lastStation, slug));
  }

  @override
  List<AlarmRule> readAlarms() {
    if (!_consent) return <AlarmRule>[];
    final json = _readString(PrefsKeys.alarms);
    if (json == null || json.isEmpty) return <AlarmRule>[];
    try {
      final data = jsonDecode(json);
      if (data is! List) return <AlarmRule>[];
      return <AlarmRule>[for (final item in data) ?AlarmRule.tryFromJson(item)];
    } on FormatException {
      return <AlarmRule>[];
    }
  }

  @override
  Future<void> writeAlarms(List<AlarmRule> alarms) async {
    if (!_consent) return;
    await _write(
      () => _prefs.setString(
        PrefsKeys.alarms,
        jsonEncode(alarms.map((a) => a.toJson()).toList()),
      ),
    );
  }

  @override
  bool? readTelemetryConsent() =>
      _consent ? _readBool(_prefs, PrefsKeys.telemetryConsent) : null;

  @override
  Future<void> writeTelemetryConsent({required bool? value}) async {
    if (!_consent) return;
    await _write(
      () => value == null
          ? _prefs.remove(PrefsKeys.telemetryConsent)
          : _prefs.setBool(PrefsKeys.telemetryConsent, value),
    );
  }

  @override
  String? readCoverCache() =>
      _consent ? _readString(PrefsKeys.coverCache) : null;

  @override
  Future<void> writeCoverCache(String json) async {
    if (!_consent) return;
    await _write(() => _prefs.setString(PrefsKeys.coverCache, json));
  }

  @override
  String? readStationsCache() =>
      _consent ? _readString(PrefsKeys.stationsCache) : null;

  @override
  Future<void> writeStationsCache(String json) async {
    if (!_consent) return;
    await _write(() => _prefs.setString(PrefsKeys.stationsCache, json));
  }

  @override
  String? readLiveCache() => _consent ? _readString(PrefsKeys.liveCache) : null;

  @override
  Future<void> writeLiveCache(String json) async {
    if (!_consent) return;
    await _write(() => _prefs.setString(PrefsKeys.liveCache, json));
  }

  @override
  Future<void> clearAll() async {
    _consent = false;
    await _removeData(keepChoices: false);
    await _write(() => _prefs.remove(PrefsKeys.storageConsent));
  }

  Future<void> _removeData({bool keepChoices = true}) async {
    for (final key in PrefsKeys.data) {
      if (PrefsKeys.privacyPreferences.contains(key) &&
          _readBool(_prefs, key) == false) {
        continue;
      }
      if (keepChoices && PrefsKeys.explicitChoices.contains(key)) continue;
      await _write(() => _prefs.remove(key));
    }
  }

  String? _readString(String key) {
    final value = _prefs.get(key);
    return value is String ? value : null;
  }

  Future<void> _write(Future<bool> Function() action) async {
    try {
      await action();
    } on Object catch (error, stack) {
      logError('Speichern fehlgeschlagen', error, stack);
    }
  }
}

/// Liest einen Wahrheitswert tolerant: `bool` oder die Texte "true"/"false"
/// (so schreibt die Web-App).
bool? _readBool(SharedPreferences prefs, String key) =>
    switch (prefs.get(key)) {
      final bool b => b,
      'true' => true,
      'false' => false,
      _ => null,
    };
