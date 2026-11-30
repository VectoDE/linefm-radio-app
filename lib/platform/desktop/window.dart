/// Window behaviour: title, remembering size/position, mini window, always on
/// top, close to tray. The implementation using window_manager lives in
/// `window_impl.dart` (desktop only); this interface is platform-neutral, so
/// web and mobile know it without native packages.
abstract interface class DesktopWindow {
  Future<void> show();

  Future<void> hide();

  Future<void> setAlwaysOnTop({required bool value});

  /// Switches to the mini window (360x120, frameless).
  Future<void> enterMini({required bool alwaysOnTop});

  /// Back to the remembered size and position of the normal window.
  Future<void> exitMini({required bool alwaysOnTop});

  /// Without a tray icon the window must not disappear; close-to-tray then
  /// stays off, whatever the setting says.
  set trayAvailable(bool value);

  /// true: closing hides the window, the app keeps running in the tray.
  Future<void> setCloseToTray({required bool value});

  /// Quits the app for good, even with close-to-tray active.
  Future<void> quit();
}

class NoopDesktopWindow implements DesktopWindow {
  const NoopDesktopWindow();

  @override
  set trayAvailable(bool value) {}

  @override
  Future<void> show() async {}

  @override
  Future<void> hide() async {}

  @override
  Future<void> setAlwaysOnTop({required bool value}) async {}

  @override
  Future<void> enterMini({required bool alwaysOnTop}) async {}

  @override
  Future<void> exitMini({required bool alwaysOnTop}) async {}

  @override
  Future<void> setCloseToTray({required bool value}) async {}

  @override
  Future<void> quit() async {}
}
