import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:linefm_radio/platform/desktop/desktop_runtime_io.dart'
    if (dart.library.js_interop) 'package:linefm_radio/platform/desktop/desktop_runtime_stub.dart';

/// Initialises window, tray and shortcuts (window_manager, tray_manager,
/// hotkey_manager). No-op on mobile and web.
///
/// Runs before `runApp`: title, remembered size/position and minimum size are
/// set before the window appears with the first frame. `DesktopHost` binds
/// the playback actions afterwards (see there).
///
/// [desktop] replaces the platform check in tests.
Future<void> initDesktop({@visibleForTesting bool? desktop}) =>
    initDesktopRuntime(desktop: desktop);
