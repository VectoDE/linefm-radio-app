import 'package:linefm_radio/data/storage/shared_prefs_store.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/domain/favorite.dart';

/// Local persistence with consent logic like the web app: nothing is written
/// without storage consent. Implemented on top of shared_preferences:
/// [SharedPrefsStore].
abstract interface class PrefsStore {
  bool get storageConsent;
  Future<void> setStorageConsent({required bool value});

  List<Favorite> readFavorites();
  Future<void> writeFavorites(List<Favorite> favorites);

  /// Favorite stations (slugs), separate from the song favorites.
  Set<String> readFavoriteStations();
  Future<void> writeFavoriteStations(Set<String> slugs);

  double? readVolume();
  Future<void> writeVolume(double volume);

  AppSettings readSettings();
  Future<void> writeSettings(AppSettings settings);

  String? readLastStation();
  Future<void> writeLastStation(String slug);

  List<AlarmRule> readAlarms();
  Future<void> writeAlarms(List<AlarmRule> alarms);

  /// null = not decided yet.
  bool? readTelemetryConsent();
  Future<void> writeTelemetryConsent({required bool? value});

  /// Cover cache as JSON text.
  String? readCoverCache();
  Future<void> writeCoverCache(String json);

  /// Last validly reloaded station list including its ETag, as JSON text.
  /// Same rule as the cover cache: only with consent.
  String? readStationsCache();
  Future<void> writeStationsCache(String json);

  /// Last known track and history per station as JSON text, so covers and
  /// history show offline after a restart. Same consent rule as above.
  String? readLiveCache();
  Future<void> writeLiveCache(String json);

  /// Clear storage: resets everything including the consent, except
  /// "load covers: off" (privacy preference).
  Future<void> clearAll();
}

/// Factory for main(): shared_preferences storage (web: localStorage).
Future<PrefsStore> createPrefsStore() => SharedPrefsStore.open();
