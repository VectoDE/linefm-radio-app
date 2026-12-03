import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/data/storage/prefs_keys.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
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
  final desktop = DesktopController.instance;

  setUp(() {
    wm = FakeWindowManager();
    desktop
      ..windowHidden.value = false
      ..windowMinimized.value = false;
  });

  group('remembered settings', () {
    test('close to tray defaults to on without prefs or consent', () async {
      expect(WindowManagerDesktopWindow.readCloseToTray(null), isTrue);
      final noConsent = await _prefs(<String, Object>{
        PrefsKeys.closeToTray: false,
      });
      expect(WindowManagerDesktopWindow.readCloseToTray(noConsent), isTrue);
    });

    test('close to tray is read with consent', () async {
      expect(
        WindowManagerDesktopWindow.readCloseToTray(
          await _prefs(<String, Object>{..._consent}),
        ),
        isTrue,
      );
      expect(
        WindowManagerDesktopWindow.readCloseToTray(
          await _prefs(<String, Object>{
            ..._consent,
            PrefsKeys.closeToTray: false,
          }),
        ),
        isFalse,
      );
    });

    test(
      'mini on top falls back to true for missing or broken values',
      () async {
        expect(WindowManagerDesktopWindow.readMiniOnTop(null), isTrue);
        for (final value in <String>[
          '1;2',
          'x;2;0',
          '1;y;0',
          '20001;2;0',
          '1;-20001;0',
        ]) {
          final prefs = await _prefs(<String, Object>{
            ..._consent,
            PrefsKeys.desktopMini: value,
          });
          expect(
            WindowManagerDesktopWindow.readMiniOnTop(prefs),
            isTrue,
            reason: value,
          );
        }
        expect(
          WindowManagerDesktopWindow.readMiniOnTop(
            await _prefs(<String, Object>{..._consent}),
          ),
          isTrue,
        );
      },
    );

    test('mini on top is read from a valid value', () async {
      final prefs = await _prefs(<String, Object>{
        ..._consent,
        PrefsKeys.desktopMini: '5;6;0',
      });
      expect(WindowManagerDesktopWindow.readMiniOnTop(prefs), isFalse);
    });
  });

  group('init', () {
    test('without remembered bounds: default size, centred', () async {
      final window = WindowManagerDesktopWindow(
        null,
        windowManager: wm,
        isLinux: false,
      );
      await window.init(closeToTray: true);
      expect(wm.added, <Object>[window]);
      expect(wm.calls, <String>[
        'ensureInitialized',
        'setPreventClose(true)',
        'setTitle($desktopWindowTitle)',
        'setMinimumSize($normalWindowMinimum)',
        'setTitleBarStyle(TitleBarStyle.hidden, windowButtonVisibility=true)',
        'setSize(${const Size(1280, 720)})',
        'center',
      ]);
      expect(window.customTitleBar, isTrue);
    });

    test('Linux hides the window buttons of the system', () async {
      final window = WindowManagerDesktopWindow(
        null,
        windowManager: wm,
        isLinux: true,
      );
      await window.init(closeToTray: false);
      expect(wm.named('setTitleBarStyle'), <String>[
        'setTitleBarStyle(TitleBarStyle.hidden, windowButtonVisibility=false)',
      ]);
      expect(wm.named('setPreventClose'), <String>['setPreventClose(false)']);
    });

    test('failing title bar keeps the system bar', () async {
      wm.failing.add('setTitleBarStyle');
      final window = WindowManagerDesktopWindow(null, windowManager: wm);
      await window.init(closeToTray: true);
      expect(window.customTitleBar, isFalse);
    });

    test('restores remembered and maximised bounds with consent', () async {
      final prefs = await _prefs(<String, Object>{
        ..._consent,
        PrefsKeys.desktopWindow: '100;50;900;700;1',
      });
      final window = WindowManagerDesktopWindow(prefs, windowManager: wm);
      await window.init(closeToTray: true);
      expect(wm.named('setBounds'), <String>[
        'setBounds(${const Rect.fromLTWH(100, 50, 900, 700)})',
      ]);
      expect(wm.named('maximize'), <String>['maximize']);
      expect(wm.named('center'), isEmpty);
    });

    test('restores non-maximised bounds without maximising', () async {
      final prefs = await _prefs(<String, Object>{
        ..._consent,
        PrefsKeys.desktopWindow: '100;50;900;700;0',
      });
      final window = WindowManagerDesktopWindow(prefs, windowManager: wm);
      await window.init(closeToTray: true);
      expect(wm.named('setBounds'), hasLength(1));
      expect(wm.named('maximize'), isEmpty);
    });

    test('ignores remembered bounds without consent', () async {
      final prefs = await _prefs(<String, Object>{
        PrefsKeys.desktopWindow: '100;50;900;700;0',
      });
      final window = WindowManagerDesktopWindow(prefs, windowManager: wm);
      await window.init(closeToTray: true);
      expect(wm.named('setBounds'), isEmpty);
      expect(wm.named('center'), <String>['center']);
    });
  });

  group('show, hide and settings', () {
    test('show restores a minimised window and resumes frames', () async {
      wm.minimized = true;
      desktop
        ..windowHidden.value = true
        ..windowMinimized.value = true;
      final window = WindowManagerDesktopWindow(null, windowManager: wm);
      await window.show();
      expect(wm.calls, <String>['isMinimized', 'restore', 'show', 'focus']);
      expect(desktop.windowHidden.value, isFalse);
      expect(desktop.windowMinimized.value, isFalse);
    });

    test('show skips restore when not minimised', () async {
      final window = WindowManagerDesktopWindow(null, windowManager: wm);
      await window.show();
      expect(wm.calls, <String>['isMinimized', 'show', 'focus']);
      wm.maximized = true;
      expect(await window.isMaximized(), isTrue);
    });

    test('hide stops frames', () async {
      final window = WindowManagerDesktopWindow(null, windowManager: wm);
      await window.hide();
      expect(wm.calls, <String>['hide']);
      expect(desktop.windowHidden.value, isTrue);
    });

    test('always on top outside the mini window saves nothing', () async {
      final prefs = await _prefs(<String, Object>{..._consent});
      final window = WindowManagerDesktopWindow(prefs, windowManager: wm);
      await window.setAlwaysOnTop(value: true);
      expect(wm.calls, <String>['setAlwaysOnTop(true)']);
      expect(prefs.getString(PrefsKeys.desktopMini), isNull);
    });

    test('without tray, close to tray is forced off', () async {
      final window = WindowManagerDesktopWindow(null, windowManager: wm)
        ..trayAvailable = true;
      await window.setCloseToTray(value: true);
      expect(wm.calls.last, 'setPreventClose(true)');
      window.trayAvailable = false;
      await Future<void>.delayed(Duration.zero);
      expect(wm.calls.last, 'setPreventClose(false)');
      await window.setCloseToTray(value: true);
      expect(wm.calls.last, 'setPreventClose(false)');
    });

    test('quit lifts the close guard and destroys the window', () async {
      final window = WindowManagerDesktopWindow(null, windowManager: wm);
      await window.quit();
      expect(wm.calls, <String>['setPreventClose(false)', 'destroy']);
    });

    test('closing hides to the tray or quits', () async {
      final window = WindowManagerDesktopWindow(null, windowManager: wm)
        ..onWindowClose();
      await Future<void>.delayed(Duration.zero);
      expect(wm.calls, <String>['hide']);
      await window.setCloseToTray(value: false);
      wm.calls.clear();
      window.onWindowClose();
      await Future<void>.delayed(Duration.zero);
      expect(wm.calls, <String>['setPreventClose(false)', 'destroy']);
    });

    test('minimise, restore and focus update the controller', () {
      final window = WindowManagerDesktopWindow(null, windowManager: wm)
        ..onWindowMinimize();
      expect(desktop.windowMinimized.value, isTrue);
      window.onWindowRestore();
      expect(desktop.windowMinimized.value, isFalse);
      window.onWindowMinimize();
      window.onWindowFocus();
      expect(desktop.windowMinimized.value, isFalse);
    });
  });

  group('mini window', () {
    test(
      'enter remembers the normal window and uses the saved position',
      () async {
        wm.maximized = true;
        final prefs = await _prefs(<String, Object>{
          ..._consent,
          PrefsKeys.desktopMini: '300;400;1',
        });
        final window = WindowManagerDesktopWindow(prefs, windowManager: wm);
        await window.enterMini(alwaysOnTop: true);
        expect(prefs.getString(PrefsKeys.desktopWindow), '10;20;800;600;1');
        expect(wm.named('unmaximize'), <String>['unmaximize']);
        expect(wm.named('setResizable'), <String>['setResizable(false)']);
        expect(wm.named('setAsFrameless'), <String>['setAsFrameless']);
        expect(wm.named('setBounds'), <String>[
          'setBounds(${const Rect.fromLTWH(300, 400, 360, 120)})',
        ]);
        expect(wm.named('setAlwaysOnTop'), <String>['setAlwaysOnTop(true)']);
        expect(wm.calls.last, 'focus');

        // A second call changes nothing.
        final count = wm.calls.length;
        await window.enterMini(alwaysOnTop: true);
        expect(wm.calls, hasLength(count));

        // Always on top inside the mini window is remembered.
        await window.setAlwaysOnTop(value: false);
        expect(prefs.getString(PrefsKeys.desktopMini), '42;43;0');
      },
    );

    test('enter without saved position uses the window corner', () async {
      final window = WindowManagerDesktopWindow(null, windowManager: wm);
      await window.enterMini(alwaysOnTop: false);
      expect(wm.named('unmaximize'), isEmpty);
      expect(wm.named('setBounds'), <String>[
        'setBounds(${const Rect.fromLTWH(10, 20, 360, 120)})',
      ]);
    });

    test('exit restores the custom bar and maximised bounds', () async {
      final prefs = await _prefs(<String, Object>{..._consent});
      final window = WindowManagerDesktopWindow(
        prefs,
        windowManager: wm,
        isLinux: false,
      );
      await window.init(closeToTray: true);
      // Normal window was maximised before entering the mini window.
      wm.maximized = true;
      await window.enterMini(alwaysOnTop: true);
      wm
        ..onTop = true
        ..calls.clear();
      await window.exitMini(alwaysOnTop: false);
      expect(prefs.getString(PrefsKeys.desktopMini), '42;43;1');
      expect(wm.calls, <String>[
        'isAlwaysOnTop',
        'getPosition',
        'setAlwaysOnTop(false)',
        'setTitleBarStyle(TitleBarStyle.hidden, windowButtonVisibility=true)',
        'setResizable(true)',
        'setMinimumSize($normalWindowMinimum)',
        'setBounds(${const Rect.fromLTWH(10, 20, 800, 600)})',
        'maximize',
        'isMinimized',
        'show',
        'focus',
      ]);

      // Leaving twice changes nothing.
      wm.calls.clear();
      await window.exitMini(alwaysOnTop: false);
      expect(wm.calls, isEmpty);
    });

    test('exit without custom bar restores the normal style', () async {
      wm.failing.add('setTitleBarStyle');
      final window = WindowManagerDesktopWindow(null, windowManager: wm);
      await window.init(closeToTray: true);
      wm.failing.clear();
      await window.enterMini(alwaysOnTop: true);
      wm.calls.clear();
      await window.exitMini(alwaysOnTop: true);
      expect(wm.named('setTitleBarStyle'), <String>[
        'setTitleBarStyle(TitleBarStyle.normal, windowButtonVisibility=true)',
      ]);
      expect(wm.named('maximize'), isEmpty);
      expect(wm.named('setBounds'), hasLength(1));
    });
  });

  test('default seams use the shared instance', () {
    expect(WindowManagerDesktopWindow(null).customTitleBar, isFalse);
  });
}
