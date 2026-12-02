import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/platform/carplay_bridge.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';

import 'audio_handler_helpers.dart';

/// One hand-off per test: a command arrives on one surface, every other
/// surface must show the same station and the same playing flag.
///
/// Surfaces and what they read:
/// - app UI: [LinefmAudioHandler.stateStream]
/// - media notification, lock screen, Android Auto, headset buttons:
///   [LinefmAudioHandler.playbackState] and [LinefmAudioHandler.mediaItem]
/// - CarPlay: [AudioHandlerCarPlayHost.nowPlaying]
void main() {
  final main = stationsCatalog.first;
  final rap = stationsCatalog[1];

  late FakeRadioPlayer player;
  late LinefmAudioHandler h;
  late List<PlayerUiState> app;
  late List<PlaybackState> system;
  late List<CarPlayNowPlaying> car;
  late List<StreamSubscription<Object?>> subs;

  setUp(() {
    player = FakeRadioPlayer();
    h = handler(player);
    app = <PlayerUiState>[];
    system = <PlaybackState>[];
    car = <CarPlayNowPlaying>[];
    subs = <StreamSubscription<Object?>>[
      h.stateStream.listen(app.add),
      h.playbackState.listen(system.add),
      AudioHandlerCarPlayHost(h).nowPlaying.listen(car.add),
    ];
  });

  tearDown(() async {
    for (final s in subs) {
      await s.cancel();
    }
  });

  void expectEverywhere({required bool playing, String? slug}) {
    expect(
      h.state.status,
      playing ? PlayerStatus.playing : PlayerStatus.idle,
      reason: 'app',
    );
    expect(system.last.playing, playing, reason: 'notification/lock screen');
    expect(car.last.playing, playing, reason: 'CarPlay');
    if (slug != null) {
      expect(h.state.station?.slug, slug, reason: 'app');
      expect(h.mediaItem.value?.id, slug, reason: 'notification/Auto');
      expect(car.last.slug, slug, reason: 'CarPlay');
    }
  }

  test('stop in the notification stops app and car', () async {
    await h.playStation(main);
    await settle();
    expectEverywhere(playing: true, slug: main.slug);

    await h.pause();
    await settle();
    expectEverywhere(playing: false);
  });

  test(
    'play from the lock screen starts the last station everywhere',
    () async {
      await h.playStation(rap);
      await h.stop();
      await settle();

      await h.play();
      await settle();
      expectEverywhere(playing: true, slug: rap.slug);
    },
  );

  test('station picked in Android Auto shows in app and CarPlay', () async {
    await h.playStation(main);
    await h.playFromMediaId(rap.slug);
    await settle();
    expectEverywhere(playing: true, slug: rap.slug);
  });

  test('station picked in CarPlay shows in app and notification', () async {
    await AudioHandlerCarPlayHost(h).play(rap);
    await settle();
    expectEverywhere(playing: true, slug: rap.slug);
  });

  test('skip on headset or car steps the station everywhere', () async {
    await h.playStation(main);
    await h.skipToNext();
    await settle();
    expectEverywhere(playing: true, slug: rap.slug);

    await h.skipToPrevious();
    await settle();
    expectEverywhere(playing: true, slug: main.slug);
  });

  test('station change in the app reaches notification and car', () async {
    await h.playStation(main);
    await h.playStation(rap);
    await settle();
    expectEverywhere(playing: true, slug: rap.slug);
  });

  test('stop in the app reaches notification and car', () async {
    await h.playStation(main);
    await h.stopPlayback();
    await settle();
    expectEverywhere(playing: false);
  });

  test('swiping the app away stops every surface', () async {
    await h.playStation(main);
    await h.onTaskRemoved();
    await settle();
    expectEverywhere(playing: false);
  });
}
