import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/platform/desktop/hotkeys.dart';
import 'package:linefm_radio/platform/desktop/tray.dart';
import 'package:linefm_radio/platform/desktop/window.dart';
import 'package:linefm_radio/platform/desktop/window_caption.dart';

/// What the tray, shortcuts and mini window need from the app. The
/// Riverpod-based implementation lives in `desktop_host.dart`.
abstract interface class DesktopActions {
  /// Playing or connecting right now (the menu then shows "Stop").
  bool get isPlaying;

  Station get activeStation;

  Track? get currentTrack;

  /// Volume 0.1 to 1.0.
  double get volume;

  Future<void> togglePlayback();

  Future<void> startStation(Station station);

  /// Next (+1) or previous (-1) station, wrapping around.
  Future<void> stepStation(int delta);

  Future<void> changeVolume(double delta);
}

/// Central hub of the desktop extras (singleton). `initDesktop()` installs
/// the native implementations, `DesktopHost` binds the app actions. On web
/// and mobile the no-op defaults stay in place.
class DesktopController {
  DesktopController._();

  static final DesktopController instance = DesktopController._();

  DesktopWindow window = const NoopDesktopWindow();
  TrayController tray = const NoopTrayController();
  DesktopHotkeys hotkeys = const NoopDesktopHotkeys();

  /// Custom title bar. Stays [CaptionStyle.none] as long as the system bar
  /// is shown (web, mobile, failure while hiding it).
  WindowCaptionControls caption = NoopWindowCaptionControls();

  /// Turns a widget into a window drag area (the mini window is frameless).
  Widget Function(Widget child) dragArea = (child) => child;

  /// true once the desktop implementation is running.
  bool active = false;

  /// Mini window (360x120) active.
  final ValueNotifier<bool> miniMode = ValueNotifier<bool>(false);

  /// Window hidden in the tray. While true the app paints no frames and
  /// runs no tickers, so a hidden window costs no GPU time.
  final ValueNotifier<bool> windowHidden = ValueNotifier<bool>(false);

  /// Window minimized. Tickers stop (no animation frames), but the last
  /// picture stays painted for the taskbar preview. Losing focus alone does
  /// not count: a visible window next to another app still shows the playing
  /// state and the scrolling title, and the OS gives no occlusion event.
  final ValueNotifier<bool> windowMinimized = ValueNotifier<bool>(false);

  /// Window visible but fully covered (Windows only, see
  /// `window_occlusion.dart`). Tickers stop as when minimized.
  final ValueNotifier<bool> windowOccluded = ValueNotifier<bool>(false);

  /// "Always on top" (on by default in the mini window).
  final ValueNotifier<bool> alwaysOnTop = ValueNotifier<bool>(false);

  /// Calls from a second program start (Windows): the command-line
  /// arguments, e.g. `linefm://play?station=rap`. Deep link handling
  /// evaluates them.
  final StreamController<List<String>> _secondInstance =
      StreamController<List<String>>.broadcast();

  Stream<List<String>> get secondInstanceArgs => _secondInstance.stream;

  DesktopActions? _actions;

  DesktopActions? get actions => _actions;

  bool _miniOnTop = true;
  bool _onTopBeforeMini = false;

  /// Set by `DesktopHost`; null on teardown.
  void bindActions(DesktopActions? actions) {
    _actions = actions;
    unawaited(tray.refresh());
  }

  /// Presets the remembered mini window setting (at startup only).
  // ignore: use_setters_to_change_properties
  void restoreMiniOnTop({required bool value}) => _miniOnTop = value;

  void notifySecondInstance(List<String> args) {
    if (!_secondInstance.isClosed) _secondInstance.add(args);
  }

  Future<void> showWindow() async {
    await window.show();
  }

  Future<void> togglePlayback() async => _actions?.togglePlayback();

  Future<void> startStation(Station station) async =>
      _actions?.startStation(station);

  Future<void> stepStation(int delta) async => _actions?.stepStation(delta);

  Future<void> changeVolume(double delta) async =>
      _actions?.changeVolume(delta);

  Future<void> setAlwaysOnTop({required bool value}) async {
    alwaysOnTop.value = value;
    if (miniMode.value) _miniOnTop = value;
    await window.setAlwaysOnTop(value: value);
    await tray.refresh();
  }

  Future<void> toggleAlwaysOnTop() => setAlwaysOnTop(value: !alwaysOnTop.value);

  Future<void> enterMini() async {
    if (miniMode.value) return;
    _onTopBeforeMini = alwaysOnTop.value;
    miniMode.value = true;
    alwaysOnTop.value = _miniOnTop;
    await window.enterMini(alwaysOnTop: _miniOnTop);
    await tray.refresh();
  }

  Future<void> exitMini() async {
    if (!miniMode.value) return;
    miniMode.value = false;
    alwaysOnTop.value = _onTopBeforeMini;
    await window.exitMini(alwaysOnTop: _onTopBeforeMini);
    await tray.refresh();
  }

  Future<void> toggleMini() => miniMode.value ? exitMini() : enterMini();

  /// Quits the app: tear down shortcuts and tray, then destroy the window.
  Future<void> quit() async {
    await hotkeys.unregisterAll();
    await tray.dispose();
    await window.quit();
  }
}
