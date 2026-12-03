import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/l10n/system_l10n.dart';
import 'package:linefm_radio/platform/desktop/desktop_strings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => appLanguageOverride = null);

  test('German stays German, everything else becomes English', () {
    final de = DesktopStrings.forLocale(const Locale('de', 'AT'));
    expect(de.german, isTrue);
    expect(de.l10n.localeName, 'de');
    final fr = DesktopStrings.forLocale(const Locale('fr'));
    expect(fr.german, isFalse);
    expect(fr.l10n.localeName, 'en');
    expect(fr.alwaysOnTop, fr.l10n.trayAlwaysOnTop);
  });

  test('system follows the language chosen in the app', () {
    appLanguageOverride = 'de';
    expect(DesktopStrings.system().german, isTrue);
    appLanguageOverride = 'en';
    expect(DesktopStrings.system().german, isFalse);
  });
}
