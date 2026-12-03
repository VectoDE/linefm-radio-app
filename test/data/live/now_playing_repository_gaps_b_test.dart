import 'dart:async';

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
