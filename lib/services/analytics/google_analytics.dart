// Bridge to web/analytics.js (reach measurement with Google, web only).
// Has no effect on all other platforms.
export 'google_analytics_stub.dart'
    if (dart.library.js_interop) 'google_analytics_web.dart';
