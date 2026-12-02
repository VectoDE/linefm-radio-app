// In window_manager 0.7, the state events (focus, maximise, full screen) come
// only from the deprecated `legacy.dart`, which `window_impl.dart` also
// builds on.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/platform/desktop/window_caption.dart';
import 'package:window_manager/legacy.dart'
    show DragToMoveArea, DragToResizeArea, WindowListener, WindowManager;
import 'package:window_manager/window_manager.dart' show MaximizeButtonArea;

/// Width of the resize handles on Linux (logical pixels). The frameless GTK
/// window under X11 has none of its own; under Wayland GTK's handles lie
/// outside the content area and do not interfere with these.
const double linuxResizeEdge = 6;

/// [WindowCaptionControls] using window_manager (Windows, Linux, macOS).
class WindowManagerCaptionControls
    with WindowListener
    implements WindowCaptionControls {
  /// [windowManager] and [isLinux] are seams for tests; by default the
  /// shared instance and the running platform are used.
  WindowManagerCaptionControls({
    required this.style,
    bool maximized = false,
    WindowManager? windowManager,
    bool? isLinux,
  }) : _wm = windowManager ?? WindowManager.instance,
       _isLinux = isLinux ?? Platform.isLinux,
       _state = ValueNotifier<WindowFrameState>(
         WindowFrameState(maximized: maximized),
       ) {
    _wm.addListener(this);
  }

  /// Style matching the running platform.
  /// [isMacOS] overrides the running platform (tests).
  static CaptionStyle platformStyle({bool? isMacOS}) =>
      (isMacOS ?? Platform.isMacOS) ? CaptionStyle.macos : CaptionStyle.buttons;

  final WindowManager _wm;
  final bool _isLinux;
  final ValueNotifier<WindowFrameState> _state;

  @override
  final CaptionStyle style;

  @override
  ValueListenable<WindowFrameState> get frameState => _state;

  void _update(WindowFrameState Function(WindowFrameState s) change) {
    _state.value = change(_state.value);
  }

  Future<void> _syncMaximized() async {
    try {
      final maximized = await _wm.isMaximized();
      _update((s) => s.copyWith(maximized: maximized));
    } on Object catch (e) {
      logInfo('Window state not readable: $e');
    }
  }

  @override
  Future<void> minimize() => _wm.minimize();

  @override
  Future<void> toggleMaximize() async {
    if (await _wm.isMaximized()) {
      await _wm.unmaximize();
    } else {
      await _wm.maximize();
    }
  }

  // Same path as the system's close button: the close request goes to
  // `WindowManagerDesktopWindow.onWindowClose`, which hides to the tray or
  // quits depending on the setting.
  @override
  Future<void> close() => _wm.close();

  @override
  Widget dragArea(Widget child) => DragToMoveArea(child: child);

  @override
  Widget maximizeButtonArea(Widget child) => MaximizeButtonArea(child: child);

  @override
  Widget resizeArea(Widget child, {required bool enabled}) => _isLinux
      ? DragToResizeArea(
          resizeEdgeSize: linuxResizeEdge,
          enableResizeEdges: enabled ? null : const [],
          child: child,
        )
      : child;

  // ---------------------------------------------------------- Listener

  @override
  void onWindowFocus() => _update((s) => s.copyWith(active: true));

  @override
  void onWindowBlur() => _update((s) => s.copyWith(active: false));

  @override
  void onWindowMaximize() => _update((s) => s.copyWith(maximized: true));

  @override
  void onWindowUnmaximize() => _update((s) => s.copyWith(maximized: false));

  // Restoring after minimising can end up maximised or normal.
  @override
  void onWindowRestore() => unawaited(_syncMaximized());

  @override
  void onWindowEnterFullScreen() =>
      _update((s) => s.copyWith(fullScreen: true));

  @override
  void onWindowLeaveFullScreen() {
    _update((s) => s.copyWith(fullScreen: false));
    unawaited(_syncMaximized());
  }
}
