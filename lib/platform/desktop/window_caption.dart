import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Which title bar the app draws itself.
enum CaptionStyle {
  /// No custom bar: web, mobile, tests without a desktop implementation, or
  /// desktop when hiding the system bar failed. The operating system's bar
  /// then stays.
  none,

  /// Windows and Linux: logo, name and custom minimise, maximise/restore and
  /// close buttons on the right.
  buttons,

  /// macOS: logo and name; the traffic-light buttons on the left stay
  /// native.
  macos,
}

/// Window state shown by the title bar.
@immutable
class WindowFrameState {
  const WindowFrameState({
    this.maximized = false,
    this.active = true,
    this.fullScreen = false,
  });

  final bool maximized;

  /// The window has system focus (otherwise the bar is dimmed).
  final bool active;

  /// Full screen: no bar, as with native windows.
  final bool fullScreen;

  WindowFrameState copyWith({
    bool? maximized,
    bool? active,
    bool? fullScreen,
  }) => WindowFrameState(
    maximized: maximized ?? this.maximized,
    active: active ?? this.active,
    fullScreen: fullScreen ?? this.fullScreen,
  );

  @override
  bool operator ==(Object other) =>
      other is WindowFrameState &&
      other.maximized == maximized &&
      other.active == active &&
      other.fullScreen == fullScreen;

  @override
  int get hashCode => Object.hash(maximized, active, fullScreen);

  @override
  String toString() =>
      'WindowFrameState(maximized: $maximized, active: $active, '
      'fullScreen: $fullScreen)';
}

/// What the custom title bar needs from the window. The implementation using
/// window_manager lives in `window_caption_impl.dart` (desktop only); this
/// interface is platform-neutral so tests can work with fakes.
abstract interface class WindowCaptionControls {
  CaptionStyle get style;

  ValueListenable<WindowFrameState> get frameState;

  Future<void> minimize();

  /// Maximises or restores the previous size.
  Future<void> toggleMaximize();

  /// Like the system's close button: depending on the setting, the window
  /// disappears into the tray or the app ends
  /// (`WindowManagerDesktopWindow.onWindowClose`).
  Future<void> close();

  /// Drag area: dragging moves the window (snapping included), double-click
  /// as in the system bar, right-click opens the system menu (Windows,
  /// Linux).
  Widget dragArea(Widget child);

  /// Reports the custom maximise button to the system (Windows 11: snap
  /// layouts on hover).
  Widget maximizeButtonArea(Widget child);

  /// Resize handles on edges and corners, where the system does not provide
  /// them itself without a frame (Linux). [enabled] false (maximised, full
  /// screen, mini window) turns them off without changing the tree.
  Widget resizeArea(Widget child, {required bool enabled});
}

/// Default outside the desktop: no custom bar.
class NoopWindowCaptionControls implements WindowCaptionControls {
  NoopWindowCaptionControls();

  final ValueNotifier<WindowFrameState> _state = ValueNotifier(
    const WindowFrameState(),
  );

  @override
  CaptionStyle get style => CaptionStyle.none;

  @override
  ValueListenable<WindowFrameState> get frameState => _state;

  @override
  Future<void> minimize() async {}

  @override
  Future<void> toggleMaximize() async {}

  @override
  Future<void> close() async {}

  @override
  Widget dragArea(Widget child) => child;

  @override
  Widget maximizeButtonArea(Widget child) => child;

  @override
  Widget resizeArea(Widget child, {required bool enabled}) => child;
}
