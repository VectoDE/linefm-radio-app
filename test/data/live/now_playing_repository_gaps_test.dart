import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/data/api/laut_api.dart';
import 'package:linefm_radio/data/api/song_change_socket.dart';
import 'package:linefm_radio/data/artwork/itunes_artwork.dart';
import 'package:linefm_radio/data/live/now_playing_repository.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';

import '../../support/test_doubles.dart';
import 'now_playing_repository_helpers.dart';

/// API that answers like the real one with an HTTP error.
class _HttpErrorApi extends FakeApi {
  bool httpError = false;

  Never _fail() => throw LautApiException(
    Uri.parse('https://api.laut.fm/x'),
    'HTTP 500',
    statusCode: 500,
  );

  @override
  Future<Track?> currentSong(String slug) async {
    if (httpError) _fail();
    return super.currentSong(slug);
  }

  @override
  Future<List<Track>> lastSongs(String slug) async {
    if (httpError) _fail();
    return super.lastSongs(slug);
  }

  @override
  Future<int?> listeners(String slug) async {
    if (httpError) _fail();
    return super.listeners(slug);
  }
}

String _snapshot(Map<String, Object?> stations) =>
    jsonEncode(<String, Object?>{'v': 1, 'stations': stations});

void main() {
  final main = stationsCatalog.first;

  late FakeApi api;
  late FakeSocket socket;
  late FakeArtwork artwork;
  late FakeClock clock;
  late Scheduler sched;

  setUp(() {
    api = FakeApi();
    socket = FakeSocket();
    artwork = FakeArtwork();
    clock = FakeClock(t0.add(const Duration(seconds: 30)));
    sched = Scheduler(clock);
    for (final s in stationsCatalog) {
      api.current[s.slug] = song('${s.slug}-1');
    }
  });

  LiveNowPlayingRepository repo({
    LautApi? withApi,
    ArtworkService? withArtwork,
    SongChangeSocket? withSocket,
    String? snapshot,
    Future<void> Function(String json)? write,
    bool useSocket = true,
    bool foreground = true,
  }) => LiveNowPlayingRepository(
    api: withApi ?? api,
    socket: useSocket ? (withSocket ?? socket) : null,
    artwork: withArtwork ?? artwork,
    clock: clock,
    foreground: foreground,
    playing: !foreground,
    timer: sched.one,
    periodicTimer: sched.periodic,
    readSnapshot: snapshot == null ? null : () => snapshot,
    writeSnapshot: write,
  );

  Future<List<T>> collect<T>(
    Stream<T> stream,
    Future<void> Function() act,
  ) async {
    final seen = <T>[];
    final sub = stream.listen(seen.add);
    await settle();
    await act();
    await settle();
    await sub.cancel();
    return seen;
  }

  group('errors', () {
    test('an HTTP error answer keeps the app online', () async {
      final http = _HttpErrorApi()..current.addAll(api.current);
      final r = repo(withApi: http);
      http.offline = true;
      final online = await collect(r.watchOnline(), () async {
        await r.refresh();
        http
          ..offline = false
          ..httpError = true;
        await r.refresh();
      });
      expect(online, <bool>[true, false, true]);
      r.dispose();
    });
  });

  group('restored data', () {
    final stored = Track(
      artist: 'Artist',
      title: 'Old',
      startedAt: t0,
      endsAt: t0.add(const Duration(minutes: 3)),
      artworkUrl: 'https://cover/old.jpg',
    );
    final before = Track(
      artist: 'Artist',
      title: 'Before',
      startedAt: t0.subtract(const Duration(minutes: 4)),
    );

    test('the same song keeps the restored cover', () async {
      api.current['linefm'] = song('Old'); // same song, no cover
      final r = repo(
        snapshot: _snapshot(<String, Object?>{
          'linefm': <String, Object?>{
            'current': stored.toJson(),
            'last': <Object?>[before.toJson()],
          },
        }),
      );
      final tracks = await collect(r.watchTrack(main), () async {});
      expect(tracks.first!.lastSeen, isTrue);
      expect(tracks.last!.title, 'Old');
      expect(tracks.last!.lastSeen, isFalse);
      expect(tracks.last!.artworkUrl, 'https://cover/old.jpg');
      r.dispose();
    });

    test('a new song pushes the restored one into the history once', () async {
      api.current['linefm'] = song('New', startMin: 5);
      final r = repo(
        snapshot: _snapshot(<String, Object?>{
          'linefm': <String, Object?>{
            'current': stored.toJson(),
            'last': <Object?>[before.toJson()],
          },
        }),
        foreground: false,
      );
      final history = await collect(r.watchHistory(main), () async {});
      expect(history.last.map((e) => e.track.title), <String>[
        'New',
        'Old',
        'Before',
      ]);
      expect(history.last.first.isLive, isTrue);
      r.dispose();

      // The restored song is first in the history already: not doubled.
      api.current['linefm'] = song('New', startMin: 5);
      final again = repo(
        snapshot: _snapshot(<String, Object?>{
          'linefm': <String, Object?>{
            'current': stored.toJson(),
            'last': <Object?>[stored.toJson()],
          },
        }),
        foreground: false,
      );
      final h2 = await collect(again.watchHistory(main), () async {});
      expect(h2.last.where((e) => e.track.title == 'Old'), hasLength(1));
      again.dispose();
    });

    test('snapshots of the wrong shape are ignored', () async {
      for (final json in <String>[
        '',
        '[]',
        '{"stations":5}',
        '{"stations":{"linefm":5}}',
        '{"stations":{"linefm":{"current":5,"last":"x"}}}',
        'broken{',
      ]) {
        final r = repo(snapshot: json);
        final tracks = await collect(r.watchTrack(main), () async {});
        expect(tracks.first, isNull, reason: json);
        r.dispose();
      }
    });

    test('stations without any data are left out of the snapshot', () async {
      api.current.clear();
      final writes = <String>[];
      final r = repo(
        write: (json) async {
          writes.add(json);
        },
      );
      await collect(r.watchTrack(main), () async {});
      expect(writes, isNotEmpty);
      for (final json in writes) {
        expect(jsonDecode(json), <String, Object?>{
          'v': 1,
          'stations': <String, Object?>{},
        });
      }
      r.dispose();
    });

    test('a failing write of the snapshot is only logged', () async {
      final writes = <String>[];
      final r = repo(
        write: (json) {
          writes.add(json);
          return Future<void>.error(StateError('disk full'));
        },
      );
      await collect(r.watchTrack(main), () async {});
      expect(writes, isNotEmpty);
      r.dispose();
    });
  });
}
