import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/services/telemetry/firebase_hook.dart';

void main() {
  test('the default hook registers no Firebase sinks', () {
    final sinks = registerFirebase(const AppConfig());
    expect(sinks.analytics, isNull);
    expect(sinks.crash, isNull);
  });
}
