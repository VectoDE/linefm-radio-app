/// New web app version: the service worker (web/sw.js) installs a new
/// build and takes over; the app then offers a reload. No-op elsewhere.
library;

export 'web_update_stub.dart'
    if (dart.library.js_interop) 'web_update_web.dart';
