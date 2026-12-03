import 'package:flutter/services.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';

/// Channel of the Windows runner (windows/runner/flutter_window.cpp): it
/// reports with `occluded(bool)` whether the visible window is fully covered
/// (the foreground window lies over all of it, or the window is cloaked on
/// another virtual desktop).
///
/// macOS needs no channel: the engine already reports
/// `AppLifecycleState.hidden` when the app is occluded, and
/// `LifecycleTickerMode` stops the tickers. Linux has no reliable signal
/// (GTK visibility events are not delivered under compositing window
/// managers or on Wayland), so there the window counts as visible.
const MethodChannel windowOcclusionChannel = MethodChannel(
  'de.linefm.app/window_occlusion',
);

/// Applies one call of [windowOcclusionChannel] to [desktop].
Future<void> handleWindowOcclusionCall(
  MethodCall call,
  DesktopController desktop,
) async {
  if (call.method != 'occluded') return;
  desktop.windowOccluded.value = call.arguments == true;
}
