import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';
import 'package:linefm_radio/services/audio/browse_tree.dart';
import 'package:linefm_radio/services/audio/radio_player.dart';
import 'package:linefm_radio/services/audio/reconnect_policy.dart';

import 'audio_handler_helpers.dart';

void main() {
  final main = stationsCatalog.first;
  final rap = stationsCatalog[1];

  test('playStation connects and reports playing', () async {
    final player = FakeRadioPlayer();
    final h = handler(player);
    final states = <PlayerStatus>[];
    h.stateStream.listen((s) => states.add(s.status));

    await h.playStation(main);
    await settle();

    expect(player.opened.single.toString(), main.fallbackStreamUrl);
    expect(states, <PlayerStatus>[
      PlayerStatus.connecting,
      PlayerStatus.playing,
    ]);
    expect(h.state.station, main);
    expect(h.playbackState.value.playing, isTrue);
    expect(h.playbackState.value.processingState, AudioProcessingState.ready);
    expect(h.mediaItem.value?.id, main.slug);
  });

  test('connecting takes at least minConnectDuration', () async {
    final player = FakeRadioPlayer();
    final h = handler(player, minConnect: const Duration(milliseconds: 150));
    await h.playStation(main);
    await settle(50);
    expect(h.state.status, PlayerStatus.connecting);
    await settle(200);
    expect(h.state.status, PlayerStatus.playing);
  });

  test('default handler reports playing without an artificial delay', () async {
    final player = FakeRadioPlayer();
    final h = LinefmAudioHandler(player: player);
    expect(h.minConnectDuration, Duration.zero);
    await h.playStation(main);
    await settle(10);
    expect(h.state.status, PlayerStatus.playing);
  });

  test('first connection error leads directly to error', () async {
    final player = FakeRadioPlayer()..failOpen = true;
    final h = handler(player);
    await h.playStation(main);
    await settle();
    expect(h.state.status, PlayerStatus.error);
    expect(h.playbackState.value.processingState, AudioProcessingState.error);
    expect(player.opened, hasLength(1));
  });

  test('timeout while connecting leads to error', () async {
    final player = FakeRadioPlayer()..autoPlay = false;
    final h = handler(player);
    await h.playStation(main);
    await settle(300);
    expect(h.state.status, PlayerStatus.error);
  });

  test('network drop: reconnect and back to playing', () async {
    final player = FakeRadioPlayer();
    final h = handler(player);
    await h.playStation(main);
    await settle();
    player.emit(RadioSignal.error);
    expect(h.state.status, PlayerStatus.reconnecting);
    expect(h.playbackState.value.playing, isTrue);
    await settle();
    expect(player.opened, hasLength(2));
    expect(h.state.status, PlayerStatus.playing);
  });

  test('after 5 failed reconnects: error', () async {
    final player = FakeRadioPlayer();
    final h = handler(player);
    await h.playStation(main);
    await settle();
    player.failOpen = true;
    player.emit(RadioSignal.ended);
    await settle(100);
    expect(player.opened, hasLength(1 + 5));
    expect(h.state.status, PlayerStatus.error);
  });

  test('stop releases the stream and prevents reconnecting', () async {
    final player = FakeRadioPlayer();
    final h = handler(player);
    await h.playStation(main);
    await settle();
    await h.stop();
    player.emit(RadioSignal.error);
    await settle();
    expect(h.state.status, PlayerStatus.idle);
    expect(player.opened, hasLength(1));
    expect(h.playbackState.value.playing, isFalse);
    expect(h.playbackState.value.processingState, AudioProcessingState.idle);
  });

  test('pause (headphones/notification) stops live radio', () async {
    final player = FakeRadioPlayer();
    final h = handler(player);
    await h.playStation(main);
    await settle();
    await h.pause();
    expect(h.state.status, PlayerStatus.idle);
    expect(player.stops, greaterThan(0));
  });

  test('play without a selection uses the last reported station', () async {
    final player = FakeRadioPlayer();
    final h = handler(player)..recentStation = rap;
    await h.play();
    await settle();
    expect(h.state.station, rap);
  });

  test('volume is limited and lowered while ducking', () async {
    final player = FakeRadioPlayer();
    final h = handler(player);
    await h.setVolume(1.5);
    expect(h.state.volume, 1.0);
    await h.setVolume(0.5);
    expect(player.volume, 0.5);
    h.debugInterrupt(begin: true, duck: true);
    await settle();
    expect(player.volume, closeTo(0.15, 1e-9));
    h.debugInterrupt(begin: false, duck: true);
    await settle();
    expect(player.volume, 0.5);
  });

  test('interruption (call) stops and resumes afterwards', () async {
    final player = FakeRadioPlayer();
    final h = handler(player);
    await h.playStation(rap);
    await settle();
    h.debugInterrupt(begin: true);
    await settle();
    expect(h.state.status, PlayerStatus.idle);
    h.debugInterrupt(begin: false);
    await settle();
    expect(h.state.status, PlayerStatus.playing);
    expect(h.state.station, rap);
    expect(player.opened, hasLength(2));
  });

  test('skipToNext/Previous cycle through the stations', () async {
    final player = FakeRadioPlayer();
    final h = handler(player);
    await h.playStation(stationsCatalog.last);
    await h.skipToNext();
    expect(h.state.station, stationsCatalog.first);
    await h.skipToPrevious();
    expect(h.state.station, stationsCatalog.last);
  });

  test('Android Auto: Browse-Tree, playFromMediaId, Suche', () async {
    final player = FakeRadioPlayer();
    final h = handler(player);

    // Always three folders, without data two of them are empty.
    final root = await h.getChildren(AudioService.browsableRootId);
    expect(root.map((e) => e.id), <String>[
      BrowseTree.favoriteStationsId,
      BrowseTree.stationsId,
      BrowseTree.recentId,
    ]);
    expect(root.every((e) => e.playable == false), isTrue);
    expect(await h.getChildren(BrowseTree.favoriteStationsId), isEmpty);
    expect(await h.getChildren(BrowseTree.recentId), isEmpty);

    final stations = await h.getChildren(BrowseTree.stationsId);
    expect(stations, hasLength(6));
    expect(stations.every((e) => e.playable ?? false), isTrue);

    await h.playFromMediaId('linefmlofi');
    await settle();
    expect(h.state.station?.slug, 'linefmlofi');

    final recent = await h.getChildren(BrowseTree.recentId);
    expect(recent.single.id, 'linefmlofi');

    final hits = await h.search('gaming');
    expect(hits.single.id, 'linefmgaming');

    await h.playFromSearch('LineFM Rap');
    await settle();
    expect(h.state.station?.slug, 'linefmrap');
  });

  test(
    'updateNowPlaying updates the MediaItem of the active station',
    () async {
      final player = FakeRadioPlayer();
      final h = handler(player);
      await h.playStation(main);
      await h.updateNowPlaying(
        main,
        const Track(
          artist: 'Artist',
          title: 'Song',
          artworkUrl: 'https://example.org/a.jpg',
        ),
      );
      expect(h.mediaItem.value?.title, 'Song');
      expect(h.mediaItem.value?.artist, 'Artist');
      expect(h.mediaItem.value?.album, main.displayName);
      expect(h.mediaItem.value?.artUri.toString(), 'https://example.org/a.jpg');

      // Title of another station does not change the MediaItem.
      await h.updateNowPlaying(rap, const Track(artist: 'X', title: 'Y'));
      expect(h.mediaItem.value?.title, 'Song');
    },
  );

  test('MPRIS volume (dbusVolume) sets the volume', () async {
    final player = FakeRadioPlayer();
    final h = handler(player);
    await h.customAction('dbusVolume', <String, dynamic>{'value': 0.3});
    expect(h.state.volume, 0.3);
  });

  test('ReconnectPolicy: 2/4/8/16/30 s, then null', () {
    const p = ReconnectPolicy();
    expect(
      <int?>[for (var i = 0; i < 6; i++) p.delayFor(i)?.inSeconds],
      <int?>[2, 4, 8, 16, 30, null],
    );
  });
}
