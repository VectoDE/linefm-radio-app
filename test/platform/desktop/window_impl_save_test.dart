import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/data/storage/prefs_keys.dart';
import 'package:linefm_radio/platform/desktop/window_impl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'native_fakes.dart';

Future<SharedPreferences> _prefs(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

const Map<String, Object> _consent = <String, Object>{
  PrefsKeys.storageConsent: true,
};

void main() {
  late FakeWindowManager wm;

  setUp(() => wm = FakeWindowManager());

  group('saving the geometry', () {
    testWidgets('moves are debounced and saved with consent', (tester) async {
      final prefs = await _prefs(<String, Object>{..._consent});
      final window = WindowManagerDesktopWindow(prefs, windowManager: wm)
        ..onWindowMoved()
        ..onWindowResized();
      await tester.pump(const Duration(milliseconds: 500));
      expect(prefs.getString(PrefsKeys.desktopWindow), isNull);
      await tester.pump(const Duration(milliseconds: 200));
      expect(prefs.getString(PrefsKeys.desktopWindow), '10;20;800;600;0');

      // Maximised: the last normal geometry stays, only the flag changes.
      wm
        ..maximized = true
        ..bounds = const Rect.fromLTWH(0, 0, 1920, 1080);
      window.onWindowMaximize();
      await tester.pump(const Duration(milliseconds: 700));
      expect(prefs.getString(PrefsKeys.desktopWindow), '10;20;800;600;1');

      wm.maximized = false;
      window.onWindowUnmaximize();
      await tester.pump(const Duration(milliseconds: 700));
      expect(prefs.getString(PrefsKeys.desktopWindow), '0;0;1920;1080;0');
    });

    testWidgets('maximised without a known normal geometry', (tester) async {
      final prefs = await _prefs(<String, Object>{..._consent});
      wm.maximized = true;
      WindowManagerDesktopWindow(prefs, windowManager: wm).onWindowMoved();
      await tester.pump(const Duration(milliseconds: 700));
      expect(prefs.getString(PrefsKeys.desktopWindow), '10;20;800;600;1');
    });

    testWidgets('in the mini window only the mini position is saved', (
      tester,
    ) async {
      final prefs = await _prefs(<String, Object>{..._consent});
      final window = WindowManagerDesktopWindow(prefs, windowManager: wm);
      await window.enterMini(alwaysOnTop: true);
      await prefs.remove(PrefsKeys.desktopWindow);
      wm.position = const Offset(7, 8);
      window.onWindowMoved();
      await tester.pump(const Duration(milliseconds: 700));
      expect(prefs.getString(PrefsKeys.desktopMini), '7;8;0');
      expect(prefs.getString(PrefsKeys.desktopWindow), isNull);
    });

    testWidgets('nothing is stored without consent or prefs', (tester) async {
      final prefs = await _prefs(<String, Object>{});
      final window = WindowManagerDesktopWindow(prefs, windowManager: wm);
      await window.enterMini(alwaysOnTop: true);
      window.onWindowMoved();
      await tester.pump(const Duration(milliseconds: 700));
      expect(prefs.getKeys(), isEmpty);

      WindowManagerDesktopWindow(null, windowManager: wm).onWindowMoved();
      await tester.pump(const Duration(milliseconds: 700));
      expect(wm.named('getBounds'), isNotEmpty);
    });

    testWidgets('a failing read is logged, not thrown', (tester) async {
      wm.failing.add('getBounds');
      final prefs = await _prefs(<String, Object>{..._consent});
      WindowManagerDesktopWindow(prefs, windowManager: wm).onWindowMoved();
      await tester.pump(const Duration(milliseconds: 700));
      expect(prefs.getString(PrefsKeys.desktopWindow), isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('quit cancels a pending save', (tester) async {
      final prefs = await _prefs(<String, Object>{..._consent});
      final window = WindowManagerDesktopWindow(prefs, windowManager: wm)
        ..onWindowMoved();
      await window.quit();
      await tester.pump(const Duration(milliseconds: 700));
      expect(prefs.getString(PrefsKeys.desktopWindow), isNull);
    });
  });
}
