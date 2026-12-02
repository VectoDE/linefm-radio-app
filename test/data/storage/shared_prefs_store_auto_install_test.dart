import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/data/storage/prefs_keys.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/in_memory_prefs_store.dart';
import 'shared_prefs_store_helpers.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('"install updates automatically"', () {
    test('defaults to on without anything stored', () async {
      expect((await open()).readSettings().autoInstallUpdates, isTrue);
    });

    test('"off" is kept without storage consent and after restart', () async {
      final store = await open();
      expect(store.storageConsent, isFalse);
      await store.writeSettings(const AppSettings(autoInstallUpdates: false));
      expect((await reopen()).readSettings().autoInstallUpdates, isFalse);

      await store.writeSettings(const AppSettings());
      expect(
        (await SharedPreferences.getInstance()).containsKey(
          PrefsKeys.autoInstallUpdates,
        ),
        isFalse,
      );
    });

    test(
      'with consent it is stored, and clearing storage keeps "off"',
      () async {
        final s = await openConsented();
        await s.writeSettings(const AppSettings(autoInstallUpdates: false));
        expect((await reopen()).readSettings().autoInstallUpdates, isFalse);
        await s.clearAll();
        final again = await reopen();
        expect(again.storageConsent, isFalse);
        expect(again.readSettings().autoInstallUpdates, isFalse);
      },
    );

    test('InMemoryPrefsStore keeps "off" on clear', () async {
      final m = InMemoryPrefsStore();
      await m.setStorageConsent(value: true);
      await m.writeSettings(
        const AppSettings(autoInstallUpdates: false, marquee: false),
      );
      await m.clearAll();
      expect(m.readSettings(), const AppSettings(autoInstallUpdates: false));
    });
  });
}
