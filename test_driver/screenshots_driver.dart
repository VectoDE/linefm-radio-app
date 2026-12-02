// Host side of integration_test/screenshots_test.dart on Android and iOS:
//   flutter drive --driver=test_driver/screenshots_driver.dart \
//     --target=integration_test/screenshots_test.dart -d <device> \
//     --dart-define=SCREENSHOT_MODE=true
// Environment: SHOT_OUT (folder) and SHOT_PLATFORM (android, android-tablet, ...).
import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final out = Platform.environment['SHOT_OUT'];
  final platform = Platform.environment['SHOT_PLATFORM'];
  if (out == null || platform == null) {
    stderr.writeln('SHOT_OUT and SHOT_PLATFORM must be set');
    exit(2);
  }
  final dir = Directory('$out${Platform.pathSeparator}$platform')
    ..createSync(recursive: true);
  await integrationDriver(
    onScreenshot:
        (String name, List<int> bytes, [Map<String, Object?>? args]) async {
          File('${dir.path}${Platform.pathSeparator}$name.png')
              .writeAsBytesSync(bytes);
          return true;
        },
  );
}
