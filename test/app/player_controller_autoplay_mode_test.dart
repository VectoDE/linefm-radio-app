import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/player_controller.dart';
import 'package:linefm_radio/domain/app_settings.dart';

void main() {
  test('autoplay follows the setting in regular builds', () {
    expect(PlayerController.autoplayAllowed(const AppSettings()), isTrue);
    expect(
      PlayerController.autoplayAllowed(const AppSettings(autoplay: false)),
      isFalse,
    );
  });

  test('screenshot builds never autoplay, whatever the setting', () {
    expect(
      PlayerController.autoplayAllowed(
        const AppSettings(),
        screenshotMode: true,
      ),
      isFalse,
    );
  });
}
