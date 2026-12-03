// Parts of window_manager (DragToMoveArea) are only available via `legacy.dart`.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/platform/desktop/hotkeys.dart';
import 'package:linefm_radio/platform/desktop/hotkeys_impl.dart';
import 'package:linefm_radio/platform/desktop/tray_impl.dart';
import 'package:linefm_radio/platform/desktop/window_caption.dart';
import 'package:linefm_radio/platform/desktop/window_caption_impl.dart';
import 'package:linefm_radio/platform/desktop/window_impl.dart';
import 'package:linefm_radio/platform/desktop/window_occlusion.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/legacy.dart' show DragToMoveArea;

/// Channel of the Windows runner: a second program start forwards its command
/// line here (single instance, `windows/runner/`).
const MethodChannel singleInstanceChannel = MethodChannel(
  'de.linefm.app/single_instance',
);

/// Desktop implementation of `initDesktop()`: Windows, Linux, macOS.
///
/// The parameters replace the platform check, storage and the native parts
/// (window_manager, tray_manager, hotkey_manager) in tests.
Future<void> initDesktopRuntime({
  bool? desktop,
  @visibleForTesting Future<SharedPreferences> Function()? loadPrefs,
  @visibleForTesting
  WindowManagerDesktopWindow Function(SharedPreferences? prefs)? createWindow,
  @visibleForTesting
  WindowCaptionControls Function({
    required CaptionStyle style,
    required bool maximized,
  })?
  createCaption,
  @visibleForTesting
  TrayManagerTrayController Function(DesktopController desktop)? createTray,
  @visibleForTesting
  DesktopHotkeys Function(DesktopController desktop)? createHotkeys,
  @visibleForTesting Future<void> Function()? firstFrame,
}) async {
  if (!(desktop ??
      (Platform.isWindows || Platform.isLinux || Platform.isMacOS))) {
    return;
  }
  final controller = DesktopController.instance;
  try {
    SharedPreferences? prefs;
    try {
      prefs = await (loadPrefs ?? SharedPreferences.getInstance)();
    } on Object catch (e) {
      logInfo('Storage for window values not readable: $e');
    }

    final window = (createWindow ?? WindowManagerDesktopWindow.new)(prefs);
    await window.init(
      closeToTray: WindowManagerDesktopWindow.readCloseToTray(prefs),
    );
    // The system bar is hidden: the custom bar must be in place now,
    // otherwise the window could be neither dragged nor closed.
    if (window.customTitleBar) {
      var maximized = false;
      try {
        maximized = await window.isMaximized();
      } on Object catch (e) {
        logInfo('Window state not readable: $e');
      }
      controller.caption = (createCaption ?? WindowManagerCaptionControls.new)(
        style: WindowManagerCaptionControls.platformStyle(),
        maximized: maximized,
      );
    }
    controller
      ..window = window
      ..dragArea = ((child) => DragToMoveArea(child: child))
      ..restoreMiniOnTop(value: WindowManagerDesktopWindow.readMiniOnTop(prefs))
      ..active = true;

    final tray = (createTray ?? TrayManagerTrayController.new)(controller);
    controller
      ..tray = tray
      ..hotkeys = (createHotkeys ?? HotkeyManagerDesktopHotkeys.new)(
        controller,
      );
    // Tray icon and global hotkeys are not needed for the first frame:
    // start them once it is on screen, so their native setup does not
    // delay the window.
    unawaited(
      (firstFrame?.call() ??
              WidgetsBinding.instance.waitUntilFirstFrameRasterized)
          .then((_) => _startTrayAndHotkeys(window, tray, controller.hotkeys)),
    );

    windowOcclusionChannel.setMethodCallHandler(
      (call) => handleWindowOcclusionCall(call, controller),
    );
    singleInstanceChannel.setMethodCallHandler((call) async {
      if (call.method != 'secondInstance') return;
      final args = (call.arguments as List<Object?>? ?? const <Object?>[])
          .whereType<String>()
          .toList();
      controller.notifySecondInstance(args);
      // The runner brings the window to the front itself; here we only make
      // sure it is not stuck in the mini or tray state.
      await controller.showWindow();
    });
  } on Object catch (e) {
    // The desktop extras are optional: the app must start without them.
    logInfo('Desktop extras not started: $e');
  }
}

Future<void> _startTrayAndHotkeys(
  WindowManagerDesktopWindow window,
  TrayManagerTrayController tray,
  DesktopHotkeys hotkeys,
) async {
  try {
    await tray.init();
    // Without a tray icon, closing must not hide the window.
    window.trayAvailable = tray.isAvailable;
    await hotkeys.register();
  } on Object catch (e) {
    logInfo('Desktop extras not started: $e');
  }
}
