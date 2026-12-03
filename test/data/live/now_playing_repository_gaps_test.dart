import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/data/api/laut_api.dart';
import 'package:linefm_radio/data/api/song_change_socket.dart';
import 'package:linefm_radio/data/artwork/itunes_artwork.dart';
import 'package:linefm_radio/data/live/now_playing_repository.dart';
import 'package:linefm_radio/domain/history_entry.dart';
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

/// Cover lookups that finish when the test says so.
class _GatedArtwork implements ArtworkService {
  final List<Completer<ArtworkResult?>> pending = <Completer<ArtworkResult?>>[];
  final List<String> titles = <String>[];

  @override
  Future<ArtworkResult?> lookup(Track track, {bool priority = false}) {
    titles.add(track.title);
    final c = Completer<ArtworkResult?>();
    pending.add(c);
    return c.future;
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

  group('track updates', () {
    test('a corrected end of the same song is taken, nothing else', () async {
      api.current['linefm'] = song('a');
      final r = repo();
      final ends = <DateTime?>[];
      final sub = r.watchTrack(main).listen((t) => ends.add(t?.endsAt));
      await settle();
      final base = ends.length;
      // Longer: corrected end.
      socket.controller.add(
        SongChange(stationSlug: 'linefm', track: song('a', lengthSec: 240)),
      );
      // No end given and same end: nothing changes.
      socket.controller.add(
        SongChange(stationSlug: 'linefm', track: song('a', lengthSec: null)),
      );
      socket.controller.add(
        SongChange(stationSlug: 'linefm', track: song('a', lengthSec: 240)),
      );
      await settle();
      expect(ends.length, base + 1);
      expect(ends.last, t0.add(const Duration(seconds: 240)));
      await sub.cancel();
      r.dispose();
    });

    test(
      'a cover that arrives after the song ended lands in the history',
      () async {
        final gated = _GatedArtwork();
        api.current['linefm'] = song('a');
        final r = repo(withArtwork: gated);
        final history = <List<HistoryEntry>>[];
        final sub = r.watchHistory(main).listen(history.add);
        await settle();
        expect(gated.titles, contains('a'));
        // The next song replaces "a" before its cover arrives.
        socket.controller.add(
          SongChange(stationSlug: 'linefm', track: song('b', startMin: 4)),
        );
        await settle();
        final coverOfA = gated.pending.first;
        coverOfA.complete(
          const ArtworkResult(artworkUrl: 'https://cover/a.jpg'),
        );
        await settle();
        final entryA = history.last.firstWhere((e) => e.track.title == 'a');
        expect(entryA.track.artworkUrl, 'https://cover/a.jpg');
        expect(
          history.last.first.track.artworkUrl,
          isNot('https://cover/a.jpg'),
        );
        await sub.cancel();
        r.dispose();
      },
    );

    test(
      'a cover for a song that is neither current nor in the history',
      () async {
        final gated = _GatedArtwork();
        api.current['linefm'] = song('a');
        final r = repo(withArtwork: gated);
        final tracks = <Track?>[];
        final sub = r.watchTrack(main).listen(tracks.add);
        await settle();
        // The station reports no song any more.
        api.current['linefm'] = null;
        await r.refresh();
        await settle();
        gated.pending.first.complete(
          const ArtworkResult(artworkUrl: 'https://cover/a.jpg'),
        );
        await settle();
        expect(tracks.last, isNull);
        await sub.cancel();
        r.dispose();
      },
    );

    test('a cover that arrives after dispose is dropped', () async {
      final gated = _GatedArtwork();
      final r = repo(withArtwork: gated);
      final sub = r.watchTrack(main).listen((_) {});
      await settle();
      r.dispose();
      for (final c in gated.pending) {
        c.complete(const ArtworkResult(artworkUrl: 'https://cover/x.jpg'));
      }
      await settle();
      await sub.cancel();
    });
  });

  group('lifecycle', () {
    test('a changed station list triggers a fetch once started', () async {
      final r = repo();
      r.stationsChanged(); // not started: nothing to fetch
      expect(api.calls, isEmpty);
      final sub = r.watchStations().listen((_) {});
      await settle();
      final calls = api.calls.length;
      clock.advance(const Duration(minutes: 5));
      r.stationsChanged();
      await settle();
      expect(api.calls.length, greaterThan(calls));
      await sub.cancel();
      r.dispose();
      r.stationsChanged(); // disposed: ignored
      await settle();
    });

    test(
      'dispose stops announced changes and works without a socket',
      () async {
        final r = repo();
        final sub = r.watchTrack(main).listen((_) {});
        await settle();
        socket.controller.add(
          SongChange(
            stationSlug: 'linefm',
            track: song(
              'later',
            ).copyWith(startedAt: clock.now().add(const Duration(seconds: 20))),
          ),
        );
        expect(
          sched.timers.where((t) => t.active && t.period == null),
          isNotEmpty,
        );
        r.dispose();
        expect(sched.active, 0);
        r.dispose();
        await sub.cancel();

        final plain = repo(useSocket: false);
        final sub2 = plain.watchTrack(main).listen((_) {});
        await settle();
        plain.dispose();
        await sub2.cancel();
      },
    );

    test('everything after dispose is ignored', () async {
      final r = repo();
      final sub = r.watchTrack(main).listen((_) {});
      await settle();
      r.dispose();
      r
        ..setActiveStation(stationsCatalog[1])
        ..setForeground(value: false)
        ..setPlaying(value: true)
        ..forgetRestored();
      await sub.cancel();
    });
  });
}
