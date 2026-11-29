/// Platform part of the updater: where downloads go and how the installer
/// is started. Desktop uses dart:io; web and mobile get a stub (the web app
/// updates through its service worker, mobile through the stores).
library;

export 'update_platform_stub.dart'
    if (dart.library.io) 'update_platform_io.dart';
