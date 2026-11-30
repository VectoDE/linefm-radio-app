// Picks the alarm implementation per platform. Web knows neither dart:io nor the package
// `alarm` and therefore gets its own file.
export 'package:linefm_radio/services/alarm/alarm_platform_io.dart'
    if (dart.library.js_interop) 'package:linefm_radio/services/alarm/alarm_platform_web.dart';
