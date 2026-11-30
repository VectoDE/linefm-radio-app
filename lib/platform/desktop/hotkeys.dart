/// Global keyboard shortcuts. The implementation using hotkey_manager lives
/// in `hotkeys_impl.dart` (desktop only).
///
/// Default (Ctrl or Cmd + Alt): P = play/stop, arrow right/left =
/// next/previous station, arrow up/down = volume, M = mini player. Media
/// keys are handled by the system (SMTC on Windows, MPRIS on Linux,
/// MediaRemote on macOS); only when the Windows SMTC bridge is not running
/// do they take over as global shortcuts.
abstract interface class DesktopHotkeys {
  Future<void> register();

  Future<void> unregisterAll();
}

class NoopDesktopHotkeys implements DesktopHotkeys {
  const NoopDesktopHotkeys();

  @override
  Future<void> register() async {}

  @override
  Future<void> unregisterAll() async {}
}
