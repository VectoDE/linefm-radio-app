// Web: has the user already interacted with the page (browser autoplay
// block)? Always `true` on all other platforms.
export 'user_activation_stub.dart'
    if (dart.library.js_interop) 'user_activation_web.dart';
