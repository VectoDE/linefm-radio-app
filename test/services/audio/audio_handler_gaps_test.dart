import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/audio/browse_tree.dart';

import 'audio_handler_helpers.dart';

/// A player whose stop() can be made to fail.
class _StopFailsPlayer extends FakeRadioPlayer {
  bool failStop = false;

  @override
  Future<void> stop() async {
    if (failStop) throw StateError('stop refused');
    await super.stop();
  }
}

Station _station(String slug) => Station(
  slug: slug,
  displayName: slug.toUpperCase(),
  color: const Color(0xFF123456),
  logoUrl: 'https://cdn.example/$slug.png',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The native side of audio_session: every call is accepted.
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('com.ryanheise.audio_session'),
        (call) async => null,
      );

  final main = stationsCatalog.first;
  final rap = stationsCatalog[1];

  group('recent station', () {
    test('is reported back and fills an empty media item', () {
      final h = handler(FakeRadioPlayer());
      addTearDown(h.dispose);
      expect(h.recentStation, isNull);

      h.recentStation = main;

      expect(h.recentStation, main);
      expect(h.mediaItem.value?.id, main.slug);
    });

    test('keeps the media item that is already shown', () {
      final h = handler(FakeRadioPlayer());
      addTearDown(h.dispose);
      h
        ..recentStation = main
        ..recentStation = rap;

      expect(h.recentStation, rap);
      expect(h.mediaItem.value?.id, main.slug);
    });

    test('ignores null', () {
      final h = handler(FakeRadioPlayer());
      addTearDown(h.dispose);
      h
        ..recentStation = main
        ..recentStation = null;

      expect(h.recentStation, main);
    });
  });

  group('favorite stations in the car menu', () {
    final a = _station('station-a');
    final b = _station('station-b');
    final original = stationsCatalog;

    tearDown(() => setStationsForTest(original));

    test('are listed in station list order', () {
      setStationsForTest(<Station>[a, b]);
      final h = handler(FakeRadioPlayer());
      addTearDown(h.dispose);
      expect(h.favoriteStations, isEmpty);

      h.favoriteStationSlugs = <String>{b.slug, a.slug};

      expect(h.favoriteStations, <Station>[a, b]);
    });

    test('a changed list that drops a favorite updates the menu', () {
      setStationsForTest(<Station>[a, b]);
      final h = handler(FakeRadioPlayer())
        ..favoriteStationSlugs = <String>{a.slug, b.slug};
      addTearDown(h.dispose);

      setStationsForTest(<Station>[a]);

      expect(h.favoriteStations, <Station>[a]);
    });

    test('a reordered list updates the menu too', () {
      setStationsForTest(<Station>[a, b]);
      final h = handler(FakeRadioPlayer())
        ..favoriteStationSlugs = <String>{a.slug, b.slug};
      addTearDown(h.dispose);

      setStationsForTest(<Station>[b, a]);

      expect(h.favoriteStations, <Station>[b, a]);
    });

    test('an unchanged list leaves the menu alone', () {
      setStationsForTest(<Station>[a, b]);
      final h = handler(FakeRadioPlayer())
        ..favoriteStationSlugs = <String>{a.slug};
      addTearDown(h.dispose);

      h.stationsChanged();

      expect(h.favoriteStations, <Station>[a]);
    });
  });

  group('errors of the player', () {
    test('lastError keeps the reason of the last failure', () async {
      final player = FakeRadioPlayer()..failOpen = true;
      final h = handler(player);
      addTearDown(h.dispose);
      expect(h.lastError, isNull);

      await h.playStation(main);
      await settle();

      expect(h.lastError, isNotNull);
      expect(h.state.status, PlayerStatus.error);
    });

    test('a player that cannot stop does not block the next station', () async {
      final player = _StopFailsPlayer();
      final h = handler(player);
      addTearDown(h.dispose);
      await h.playStation(main);
      await settle();

      player.failStop = true;
      await h.playStation(rap);
      await settle();

      expect(h.lastError, contains('stop refused'));
      expect(h.state.station, rap);
      expect(h.state.status, PlayerStatus.playing);
    });

    test('a player that cannot stop still ends the playback state', () async {
      final player = _StopFailsPlayer();
      final h = handler(player);
      addTearDown(h.dispose);
      await h.playStation(main);
      await settle();

      player.failStop = true;
      await h.stopPlayback();

      expect(h.lastError, contains('stop refused'));
      expect(h.state.status, PlayerStatus.idle);
    });
  });

  group('audio session', () {
    test('listens for interruptions and unplugged headphones', () async {
      final player = FakeRadioPlayer();
      final h = handler(player);
      await h.initSession();
      await h.playStation(main);
      await settle();
      expect(h.state.status, PlayerStatus.playing);

      h.debugBecomingNoisy();
      await settle();

      expect(h.state.status, PlayerStatus.idle);
      await h.dispose();
    });

    test('an unknown interruption stops, and does not resume itself', () async {
      final player = FakeRadioPlayer();
      final h = handler(player);
      addTearDown(h.dispose);
      await h.playStation(main);
      await settle();

      h.debugInterrupt(begin: true, type: AudioInterruptionType.unknown);
      await settle();
      expect(h.state.status, PlayerStatus.idle);

      h.debugInterrupt(begin: false, type: AudioInterruptionType.unknown);
      await settle();
      expect(h.state.status, PlayerStatus.idle);
      expect(player.opened, hasLength(1));
    });
  });

  group('car menu art', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('other platforms use the network logo', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final h = handler(FakeRadioPlayer());
      addTearDown(h.dispose);

      final items = await h.getChildren(BrowseTree.stationsId);
      final searched = await h.search(main.displayName);

      expect(
        items.first.artUri.toString(),
        isNot(startsWith('android.resource')),
      );
      expect(searched.first.artUri, items.first.artUri);
    });

    test('Android uses the bundled logo resource', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final h = handler(FakeRadioPlayer());
      addTearDown(h.dispose);

      final items = await h.getChildren(BrowseTree.stationsId);

      expect(items.first.artUri.toString(), startsWith('android.resource'));
    });
  });
}
