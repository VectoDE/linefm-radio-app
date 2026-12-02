// Car quality rules for the media session (Android Auto, voice control):
// browsing never starts playback, the session offers the voice actions, and
// a voice request starts the station that was asked for.
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/audio/browse_tree.dart';

import 'audio_handler_helpers.dart';

void main() {
  final main = stationsCatalog.first;
  final other = stationsCatalog[1];

  group('no autoplay on connect', () {
    test('a fresh handler is idle and silent', () async {
      final player = FakeRadioPlayer();
      final h = handler(player);
      await settle();
      expect(h.state.status, PlayerStatus.idle);
      expect(h.playbackState.value.playing, isFalse);
      expect(player.opened, isEmpty);
      expect(player.played, isEmpty);
    });

    test(
      'restoring state and browsing the tree do not start playback',
      () async {
        final player = FakeRadioPlayer();
        final h = handler(player);
        h
          ..recentStation = main
          ..favoriteStationSlugs = <String>{main.slug}
          ..stationsChanged();
        for (final id in <String>[
          AudioService.browsableRootId,
          BrowseTree.stationsId,
          BrowseTree.favoriteStationsId,
        ]) {
          await h.getChildren(id);
        }
        await h.getMediaItem(main.slug);
        await h.search('line');
        await settle();

        expect(h.state.status, PlayerStatus.idle);
        expect(h.playbackState.value.playing, isFalse);
        expect(player.opened, isEmpty);
        expect(player.played, isEmpty);
      },
    );
    test('preparing the session for the car does not start playback', () async {
      final player = FakeRadioPlayer();
      final h = handler(player);
      await h.prepare();
      await h.getChildren(AudioService.browsableRootId);
      await settle();
      expect(player.opened, isEmpty);
      expect(h.state.status, PlayerStatus.idle);
    });
  });

  group('voice control', () {
    test('the session announces the voice and transport actions', () async {
      final h = handler(FakeRadioPlayer());
      expect(
        h.playbackState.value.systemActions,
        containsAll(<MediaAction>[
          MediaAction.playFromMediaId,
          MediaAction.playFromSearch,
          MediaAction.playPause,
          MediaAction.stop,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
        ]),
      );
      await h.playStation(main);
      await settle();
      expect(h.playbackState.value.systemActions, contains(MediaAction.stop));
    });

    test('play from search starts the station that was named', () async {
      final player = FakeRadioPlayer();
      final h = handler(player);
      await h.playFromSearch(other.displayName);
      await settle();
      expect(h.state.station, other);
      expect(h.state.status, PlayerStatus.playing);
    });

    test('an empty query plays the last station', () async {
      final player = FakeRadioPlayer();
      final h = handler(player)..recentStation = other;
      await h.playFromSearch('');
      await settle();
      expect(h.state.station, other);
    });

    test('an unknown query falls back to the last station', () async {
      final player = FakeRadioPlayer();
      final h = handler(player)..recentStation = other;
      await h.playFromSearch('no such station anywhere');
      await settle();
      expect(h.state.station, other);
    });

    test('without a last station an empty query plays the first one', () async {
      final h = handler(FakeRadioPlayer());
      await h.playFromSearch('   ');
      await settle();
      expect(h.state.station, main);
    });

    test('play from media id starts the matching station', () async {
      final h = handler(FakeRadioPlayer());
      await h.playFromMediaId(other.slug);
      await settle();
      expect(h.state.station, other);
    });

    test('the play control is offered while idle', () async {
      final h = handler(FakeRadioPlayer());
      await h.playStation(main);
      await settle();
      await h.stop();
      await settle();
      expect(h.playbackState.value.controls, contains(MediaControl.play));
      expect(h.playbackState.value.playing, isFalse);
    });
  });
}
