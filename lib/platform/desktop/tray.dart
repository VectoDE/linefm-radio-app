/// Tray icon and menu. The implementation using tray_manager lives in
/// `tray_impl.dart` (desktop only).
abstract interface class TrayController {
  /// Creates the icon. Afterwards [isAvailable] shows whether the system
  /// displays one (GNOME without AppIndicator: no).
  Future<void> init();

  bool get isAvailable;

  Future<void> setTooltip(String text);

  /// Rebuilds the menu (title, play/stop, active station, checkmark).
  Future<void> refresh();

  Future<void> dispose();
}

class NoopTrayController implements TrayController {
  const NoopTrayController();

  @override
  Future<void> init() async {}

  @override
  bool get isAvailable => false;

  @override
  Future<void> setTooltip(String text) async {}

  @override
  Future<void> refresh() async {}

  @override
  Future<void> dispose() async {}
}
