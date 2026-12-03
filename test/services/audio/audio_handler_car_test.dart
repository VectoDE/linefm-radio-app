import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';

import 'audio_handler_helpers.dart';

/// Android for Cars media quality: voice control through the assistant and
/// no playback that the driver did not ask for.
void main() {
  test('voice actions are offered to the assistant', () {
    final h = handler(FakeRadioPlayer());
    final actions = h.playbackState.value.systemActions;
    expect(actions, contains(MediaAction.playFromSearch));
    expect(actions, contains(MediaAction.playFromMediaId));
  });

  test('"play LINEFM" without a station name plays a station', () async {
    final player = FakeRadioPlayer();
    final h = handler(player);
    await h.playFromSearch('');
    await settle();
    expect(h.state.status, PlayerStatus.playing);
    expect(h.state.station, stationsCatalog.first);
  });

  test('connecting the car and browsing never starts playback', () async {
    final player = FakeRadioPlayer();
    final h = handler(player);
    await h.prepare();
    await h.getChildren(AudioService.browsableRootId);
    await h.getChildren('root');
    await settle();
    expect(player.opened, isEmpty);
    expect(h.state.status, PlayerStatus.idle);
  });
}
