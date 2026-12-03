import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/data/storage/screenshot_prefs_dir_io.dart' as io;
import 'package:linefm_radio/data/storage/screenshot_prefs_dir_stub.dart'
    as stub;
import 'package:linefm_radio/data/storage/shared_prefs_store.dart';
import 'package:linefm_radio/data/storage/webapp_migration_stub.dart'
    as migration_stub;
import 'package:linefm_radio/data/storage/webapp_migration_web.dart'
    as migration_web;
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'shared_prefs_store_helpers.dart';

/// Store whose writes fail.
class _FailingStore extends InMemorySharedPreferencesStore {
  _FailingStore() : super.empty();

  @override
  Future<bool> setValue(String valueType, String key, Object value) =>
      Future<bool>.error(StateError('disk full'));

  @override
  Future<bool> remove(String key) =>
      Future<bool>.error(StateError('disk full'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const paths = MethodChannel('plugins.flutter.io/path_provider');

  group('screenshot storage folder', () {
    late Directory support;
    late SharedPreferencesStorePlatform original;

    setUp(() async {
      original = SharedPreferencesStorePlatform.instance;
      support = await Directory.systemTemp.createTemp('linefm_support');
      messenger.setMockMethodCallHandler(paths, (call) async => support.path);
    });

    tearDown(() async {
      SharedPreferencesStorePlatform.instance = original;
      messenger.setMockMethodCallHandler(paths, null);
      await support.delete(recursive: true);
    });

    test('a desktop gets its own file below screenshot-mode', () async {
      await io.useScreenshotPrefsDirectory(desktop: true);
      final store = SharedPreferencesStorePlatform.instance;
      expect(store, isA<io.FileSharedPreferencesStore>());
      await store.setValue('String', 'flutter.x', 'y');
      expect(
        File(
          [
            support.path,
            io.screenshotDataFolder,
            'shared_preferences.json',
          ].join(Platform.pathSeparator),
        ).existsSync(),
        isTrue,
      );
    });

    test('other platforms keep the regular store', () async {
      await io.useScreenshotPrefsDirectory(desktop: false);
      expect(SharedPreferencesStorePlatform.instance, same(original));
    });

    test('the running system decides by default', () async {
      await io.useScreenshotPrefsDirectory();
      final desktop =
          Platform.isWindows || Platform.isLinux || Platform.isMacOS;
      expect(
        SharedPreferencesStorePlatform.instance
            is io.FileSharedPreferencesStore,
        desktop,
      );
    });

    test('the store opens in its own folder in screenshot builds', () async {
      SharedPreferences.resetStatic();
      final store = await SharedPrefsStore.open(screenshotMode: true);
      await store.setStorageConsent(value: true);
      expect(
        Directory(
          '${support.path}${Platform.pathSeparator}${io.screenshotDataFolder}',
        ).existsSync(),
        isTrue,
      );
      SharedPreferences.resetStatic();
    });

    test('the web and plain variants do nothing', () async {
      await stub.useScreenshotPrefsDirectory();
      expect(SharedPreferencesStorePlatform.instance, same(original));
    });
  });

  test('the old web app data is not migrated anywhere', () async {
    final store = await open();
    await migration_stub.migrateWebappData(store);
    await migration_web.migrateWebappData(store);
    expect(store.readFavorites(), isEmpty);
  });

  group('SharedPrefsStore', () {
    test('without consent the caches are empty and stay unwritten', () async {
      final s = await open();
      await s.writeStationsCache('x');
      await s.writeLiveCache('y');
      expect(s.readStationsCache(), isNull);
      expect(s.readLiveCache(), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), isEmpty);
    });

    test('with consent they are kept', () async {
      final s = await openConsented();
      await s.writeStationsCache('x');
      await s.writeLiveCache('y');
      expect(s.readStationsCache(), 'x');
      expect(s.readLiveCache(), 'y');
    });

    test('the volume is read from numbers and texts only', () async {
      final s = await openConsented();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('linefm-volume', '0.25');
      expect(s.readVolume(), 0.25);
      await prefs.setString('linefm-volume', 'loud');
      expect(s.readVolume(), isNull);
      await prefs.setString('linefm-volume', 'NaN');
      expect(s.readVolume(), isNull);
      await prefs.setBool('linefm-volume', true);
      expect(s.readVolume(), isNull);
      await prefs.setDouble('linefm-volume', 7);
      expect(s.readVolume(), 1.0);
    });

    test('alarms of the wrong shape give an empty list', () async {
      final s = await openConsented();
      final prefs = await SharedPreferences.getInstance();
      for (final json in <String>['', '{"a":1}', 'broken[', '[5,"x"]']) {
        await prefs.setString('linefm-alarms', json);
        expect(s.readAlarms(), isEmpty, reason: json);
      }
      await s.writeAlarms(<AlarmRule>[
        const AlarmRule(id: 'a', hour: 7, minute: 0, stationSlug: 'linefm'),
      ]);
      expect(s.readAlarms().single.id, 'a');
    });

    test('a failing storage is logged, the app keeps running', () async {
      SharedPreferences.resetStatic();
      SharedPreferencesStorePlatform.instance = _FailingStore();
      final s = await SharedPrefsStore.open();
      await s.setStorageConsent(value: true);
      await s.writeVolume(0.5);
      await s.writeLastStation('linefm');
      await s.clearAll();
      expect(s.storageConsent, isFalse);
      SharedPreferences.resetStatic();
    });
  });
}
