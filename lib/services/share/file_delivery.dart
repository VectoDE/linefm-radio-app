/// Deliver files that do not go through the share menu:
/// web = browser download, desktop = downloads folder.
///
/// One file per platform (selected via conditional export):
/// `file_delivery_web.dart`, `file_delivery_io.dart`, `file_delivery_stub.dart`.
library;

export 'file_delivery_stub.dart'
    if (dart.library.js_interop) 'file_delivery_web.dart'
    if (dart.library.io) 'file_delivery_io.dart';
