import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:linefm_radio/core/logging.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

/// Name of the folder that holds everything a screenshot build stores on a
/// desktop, below the regular app support folder.
const String screenshotDataFolder = 'screenshot-mode';

/// Desktop screenshot builds: points shared_preferences at its own file in
/// `<app support folder>/screenshot-mode`, so demo settings, consent and
/// favourites never touch the regular app on the same account. Mobile
/// platforms keep the regular store (Android installs the screenshot build
/// under its own application id).
///
/// [desktop] replaces the platform check in tests.
Future<void> useScreenshotPrefsDirectory({bool? desktop}) async {
  if (!(desktop ??
      (Platform.isWindows || Platform.isLinux || Platform.isMacOS))) {
    return;
  }
  final base = await getApplicationSupportDirectory();
  SharedPreferencesStorePlatform.instance = FileSharedPreferencesStore(
    File(
      [
        base.path,
        screenshotDataFolder,
        'shared_preferences.json',
      ].join(Platform.pathSeparator),
    ),
  );
}

/// shared_preferences backend on top of one JSON file. Every change is
/// written through, so a crash never loses more than the last value.
class FileSharedPreferencesStore extends SharedPreferencesStorePlatform {
  FileSharedPreferencesStore(this.file);

  final File file;
  Map<String, Object>? _cache;

  static const String _defaultPrefix = 'flutter.';

  @visibleForTesting
  Future<Map<String, Object>> load() async {
    final cached = _cache;
    if (cached != null) return cached;
    final data = <String, Object>{};
    try {
      if (file.existsSync()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map<String, dynamic>) {
          decoded.forEach((key, value) {
            final v = value is List ? value.cast<String>() : value;
            if (v is Object) data[key] = v;
          });
        }
      }
    } on Object catch (e) {
      logInfo('Screenshot storage unreadable, starting empty: $e');
    }
    return _cache = data;
  }

  Future<bool> _save(Map<String, Object> data) async {
    try {
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(data), flush: true);
      return true;
    } on Object catch (e) {
      logInfo('Screenshot storage not written: $e');
      return false;
    }
  }

  static bool _matches(String key, PreferencesFilter filter) =>
      key.startsWith(filter.prefix) &&
      (filter.allowList == null || filter.allowList!.contains(key));

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    final data = await load();
    data[key] = value;
    return _save(data);
  }

  @override
  Future<bool> remove(String key) async {
    final data = await load();
    data.remove(key);
    return _save(data);
  }

  @override
  Future<bool> clear() => clearWithParameters(
    ClearParameters(filter: PreferencesFilter(prefix: _defaultPrefix)),
  );

  @override
  Future<bool> clearWithParameters(ClearParameters parameters) async {
    final data = await load();
    data.removeWhere((key, _) => _matches(key, parameters.filter));
    return _save(data);
  }

  @override
  Future<Map<String, Object>> getAll() => getAllWithParameters(
    GetAllParameters(filter: PreferencesFilter(prefix: _defaultPrefix)),
  );

  @override
  Future<Map<String, Object>> getAllWithParameters(
    GetAllParameters parameters,
  ) async {
    final data = await load();
    return <String, Object>{
      for (final e in data.entries)
        if (_matches(e.key, parameters.filter)) e.key: e.value,
    };
  }
}
