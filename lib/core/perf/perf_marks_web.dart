import 'package:web/web.dart' as web;

/// `performance.mark('linefm:<name>')`; swallow errors (old browsers)
/// silently, the measurement must never disturb the app.
void writeMark(String name) {
  try {
    web.window.performance.mark('linefm:$name');
  } on Object {
    // Without the User Timing API there is no measurement.
  }
}
