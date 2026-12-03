// The browser side of the Trustpilot bridge: TrustpilotDom in the web
// version, none on all other platforms.
export 'trustpilot_dom_stub.dart'
    if (dart.library.js_interop) 'trustpilot_dom_web.dart';
