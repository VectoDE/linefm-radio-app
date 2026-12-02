import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/services/audio/radio_player.dart';

void main() {
  test('regular builds clamp the level to 0..1', () {
    expect(playerVolume(0.4), 0.4);
    expect(playerVolume(1.7), 1.0);
    expect(playerVolume(-1), 0.0);
  });

  test('screenshot builds always hand 0 to the player', () {
    expect(playerVolume(0.4, muted: true), 0.0);
    expect(playerVolume(1, muted: true), 0.0);
  });
}
