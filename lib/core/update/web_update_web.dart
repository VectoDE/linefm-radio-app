import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Fires once when a new service worker took control of a page that
/// already had one (a new build was deployed). The worker of the first
/// visit does not count. Asks the browser hourly whether sw.js changed.
Stream<void> webUpdateAvailable() {
  // Missing outside secure contexts (http) and in some private modes.
  if (!(web.window.navigator as JSObject).has('serviceWorker')) {
    return const Stream<void>.empty();
  }
  final container = web.window.navigator.serviceWorker;
  final controller = StreamController<void>();
  var hadController = container.controller != null;
  Timer? poll;
  void onChange(web.Event _) {
    if (hadController && !controller.isClosed) controller.add(null);
    hadController = true;
  }

  final listener = onChange.toJS;
  container.addEventListener('controllerchange', listener);
  poll = Timer.periodic(const Duration(hours: 1), (_) {
    container.getRegistration().toDart.then((reg) {
      if (reg != null) {
        unawaited(reg.update().toDart.then((_) {}, onError: (_) {}));
      }
    }, onError: (_) {});
  });
  controller.onCancel = () {
    poll?.cancel();
    container.removeEventListener('controllerchange', listener);
  };
  return controller.stream;
}

/// Reloads the page. [location] is only for tests: reloading the real page
/// would restart the test run itself, so they pass the location of a frame.
void reloadWebApp([web.Location? location]) =>
    (location ?? web.window.location).reload();
