import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';

/// No desktop updater on this platform.
DesktopTarget? currentDesktopTarget() => null;

DownloadSink createDownloadSink(String fileName) =>
    throw UnsupportedError('no desktop updater on this platform');

Future<void> launchInstaller(String path, DesktopTarget target) =>
    throw UnsupportedError('no desktop updater on this platform');
