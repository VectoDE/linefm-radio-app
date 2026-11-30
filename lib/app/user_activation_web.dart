import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// `navigator.userActivation.hasBeenActive`: `false` as long as the user has
/// not clicked, tapped or pressed a key. Browsers block audio then. Without
/// the API (older browsers) the start is attempted.
bool hasUserActivation() {
  final navigator = web.window.navigator;
  if (!(navigator as JSObject).has('userActivation')) return true;
  return navigator.userActivation.hasBeenActive;
}
