// DragToMoveArea comes from the legacy window_manager API.
// ignore_for_file: deprecated_member_use

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/data/storage/prefs_keys.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/platform/desktop/desktop_init.dart';
import 'package:linefm_radio/platform/desktop/desktop_runtime_io.dart';
import 'package:linefm_radio/platform/desktop/desktop_runtime_stub.dart'
    as stub;
import 'package:linefm_radio/platform/desktop/hotkeys.dart';
import 'package:linefm_radio/platform/desktop/tray.dart';
import 'package:linefm_radio/platform/desktop/tray_impl.dart';
import 'package:linefm_radio/platform/desktop/window.dart';
import 'package:linefm_radio/platform/desktop/window_caption.dart';
import 'package:linefm_radio/platform/desktop/window_impl.dart';
import 'package:linefm_radio/platform/desktop/window_occlusion.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/legacy.dart' show DragToMoveArea;

class _FakeWindow implements WindowManagerDesktopWindow {
  _FakeWindow({this.custom = true, this.failInit});

  final bool custom;
  final bool maximized = true;
  final Error? failInit;
  bool? closeToTray;
  bool? tray;
  bool failMaximized = false;
  int shown = 0;

  @override
  Future<void> init({required bool closeToTray}) async {
    final error = failInit;
    if (error != null) throw error;
    this.closeToTray = closeToTray;
  }

  @override
  bool get customTitleBar => custom;

  @override
  Future<bool> isMaximized() async {
    if (failMaximized) throw StateError('no state');
    return maximized;
  }

  @override
  set trayAvailable(bool value) => tray = value;

  @override
  Future<void> show() async => shown++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTray implements TrayManagerTrayController {
  _FakeTray({this.available = true, this.failInit = false});

  final bool available;
  final bool failInit;
  int inits = 0;

  @override
  Future<void> init() async {
    inits++;
    if (failInit) throw StateError('no tray');
  }

  @override
  bool get isAvailable => available;

  @override
  Future<void> refresh() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHotkeys implements DesktopHotkeys {
  int registered = 0;

  @override
  Future<void> register() async => registered++;

  @override
  Future<void> unregisterAll() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final desktop = DesktopController.instance;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void reset() {
    desktop
      ..active = false
      ..window = const NoopDesktopWindow()
      ..tray = const NoopTrayController()
      ..hotkeys = const NoopDesktopHotkeys()
      ..caption = NoopWindowCaptionControls()
      ..dragArea = ((child) => child)
      ..windowOccluded.value = false;
    singleInstanceChannel.setMethodCallHandler(null);
    windowOcclusionChannel.setMethodCallHandler(null);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    reset();
  });
  tearDown(reset);

  Future<void> sendCall(MethodChannel channel, MethodCall call) async {
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(call),
      (_) {},
    );
  }

  testWidgets('outside the desktop nothing is installed', (tester) async {
    await initDesktopRuntime(desktop: false);
    await initDesktop(desktop: false);
    expect(desktop.active, isFalse);
  });

  testWidgets('the web variant is a no-op', (tester) async {
    await stub.initDesktopRuntime(desktop: true);
    expect(desktop.active, isFalse);
  });

  testWidgets('installs window, caption, tray and shortcuts', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      PrefsKeys.storageConsent: true,
      PrefsKeys.closeToTray: false,
    });
    final window = _FakeWindow();
    final tray = _FakeTray(available: false);
    final hotkeys = _FakeHotkeys();
    ({CaptionStyle style, bool maximized})? captionArgs;
    await initDesktopRuntime(
      desktop: true,
      createWindow: (prefs) {
        expect(prefs, isNotNull);
        return window;
      },
      createCaption: ({required style, required maximized}) {
        captionArgs = (style: style, maximized: maximized);
        return NoopWindowCaptionControls();
      },
      createTray: (_) => tray,
      createHotkeys: (_) => hotkeys,
      firstFrame: () async {},
    );

    expect(window.closeToTray, isFalse);
    expect(captionArgs?.maximized, isTrue);
    expect(desktop.active, isTrue);
    expect(desktop.window, same(window));
    expect(desktop.tray, same(tray));
    expect(desktop.hotkeys, same(hotkeys));
    expect(desktop.dragArea(const SizedBox()), isA<DragToMoveArea>());

    // Tray and shortcuts start after the first frame.
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tray.inits, 1);
    expect(window.tray, isFalse);
    expect(hotkeys.registered, 1);

    // Occlusion reports from the Windows runner.
    await sendCall(windowOcclusionChannel, const MethodCall('occluded', true));
    expect(desktop.windowOccluded.value, isTrue);

    // Second program start: arguments go on, the window comes back.
    final args = desktop.secondInstanceArgs.first;
    await sendCall(
      singleInstanceChannel,
      const MethodCall('secondInstance', <Object?>['linefm://play', 3]),
    );
    expect(await args, <String>['linefm://play']);
    expect(window.shown, 1);
    // Without arguments and with foreign methods.
    final empty = desktop.secondInstanceArgs.first;
    await sendCall(singleInstanceChannel, const MethodCall('secondInstance'));
    expect(await empty, isEmpty);
    await sendCall(singleInstanceChannel, const MethodCall('other'));
    expect(window.shown, 2);
  });

  testWidgets('system title bar: no caption; unreadable state is tolerated', (
    tester,
  ) async {
    var captions = 0;
    final window = _FakeWindow(custom: false);
    await initDesktopRuntime(
      desktop: true,
      loadPrefs: () async => throw StateError('locked'),
      createWindow: (prefs) {
        expect(prefs, isNull);
        return window;
      },
      createCaption: ({required style, required maximized}) {
        captions++;
        return NoopWindowCaptionControls();
      },
      createTray: (_) => _FakeTray(),
      createHotkeys: (_) => _FakeHotkeys(),
    );
    expect(captions, 0);
    // Without storage the window keeps running in the tray.
    expect(window.closeToTray, isTrue);
    expect(desktop.active, isTrue);

    reset();
    final broken = _FakeWindow()..failMaximized = true;
    bool? maximizedArg;
    await initDesktopRuntime(
      desktop: true,
      createWindow: (_) => broken,
      createCaption: ({required style, required maximized}) {
        maximizedArg = maximized;
        return NoopWindowCaptionControls();
      },
      createTray: (_) => _FakeTray(),
      createHotkeys: (_) => _FakeHotkeys(),
    );
    // An unreadable state starts the bar as "not maximised".
    expect(maximizedArg, isFalse);
    expect(desktop.active, isTrue);
  });

  testWidgets('a failing tray does not stop the app', (tester) async {
    final window = _FakeWindow();
    final hotkeys = _FakeHotkeys();
    await initDesktopRuntime(
      desktop: true,
      createWindow: (_) => window,
      createCaption: ({required style, required maximized}) =>
          NoopWindowCaptionControls(),
      createTray: (_) => _FakeTray(failInit: true),
      createHotkeys: (_) => hotkeys,
      firstFrame: () async {},
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(hotkeys.registered, 0);
    expect(window.tray, isNull);
  });

  testWidgets('a failing window leaves the desktop extras off', (tester) async {
    await initDesktopRuntime(
      desktop: true,
      createWindow: (_) => _FakeWindow(failInit: StateError('no window')),
    );
    expect(desktop.active, isFalse);
  });

  testWidgets('without a parameter the running platform decides', (
    tester,
  ) async {
    // Test hosts are desktop systems: the start goes on and stops at the
    // failing window, before anything native is touched.
    await initDesktopRuntime(
      loadPrefs: () async => throw StateError('no storage'),
      createWindow: (_) => _FakeWindow(failInit: StateError('no window')),
    );
    expect(desktop.active, isFalse);
  });
}
