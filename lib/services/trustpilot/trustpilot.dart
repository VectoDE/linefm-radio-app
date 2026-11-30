// Bridge to the Trustpilot TrustBox widget (web only). Has no effect on all
// other platforms.
export 'trustpilot_stub.dart'
    if (dart.library.js_interop) 'trustpilot_web.dart';
