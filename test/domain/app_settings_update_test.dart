import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/app_settings.dart';

void main() {
  group('update settings', () {
    test('default: no channel chosen, nothing skipped', () {
      const s = AppSettings();
      expect(s.updateChannel, isEmpty);
      expect(s.skippedUpdateVersion, isEmpty);
    });

    test('survive a JSON round trip', () {
      final s = const AppSettings().copyWith(
        updateChannel: 'beta',
        skippedUpdateVersion: '0.3.0-rc.1',
      );
      final back = AppSettings.fromJson(s.toJson());
      expect(back.updateChannel, 'beta');
      expect(back.skippedUpdateVersion, '0.3.0-rc.1');
      expect(back, s);
      expect(back.hashCode, s.hashCode);
    });

    test('wrong types fall back to the defaults', () {
      final s = AppSettings.fromJson(<String, Object?>{
        'updateChannel': 3,
        'skippedUpdateVersion': <Object?>[],
      });
      expect(s.updateChannel, isEmpty);
      expect(s.skippedUpdateVersion, isEmpty);
    });

    test('each field takes part in equality', () {
      const base = AppSettings();
      expect(base.copyWith(updateChannel: 'rc') == base, isFalse);
      expect(base.copyWith(skippedUpdateVersion: '1.0.0') == base, isFalse);
      expect(base.copyWith() == base, isTrue);
    });

    test('copyWith keeps the other update field', () {
      final s = const AppSettings()
          .copyWith(updateChannel: 'rc')
          .copyWith(skippedUpdateVersion: '2.0.0');
      expect(s.updateChannel, 'rc');
      expect(s.skippedUpdateVersion, '2.0.0');
    });
  });
}
