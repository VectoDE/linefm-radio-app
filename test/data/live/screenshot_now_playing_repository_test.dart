import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/clock.dart';
import 'package:linefm_radio/data/live/screenshot_now_playing_repository.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';

class _FixedClock implements Clock {
  const _FixedClock(this.value);
  final DateTime value;
  @override
  DateTime now() => value;
}

void main() {
  final clock = _FixedClock(DateTime(2026, 11, 30, 21, 5));
  final first = stationsCatalog.first;
  final second = stationsCatalog[1];

  test('German demo titles and artist', () {
    expect(demoTitle('de', 3), 'Demotitel 3');
    expect(demoArtist('de'), 'Demo-Interpret');
  });

  test('English for every other language', () {
    expect(demoTitle('en', 3), 'Demo Track 3');
    expect(demoTitle('fr', 1), 'Demo Track 1');
    expect(demoArtist('en'), 'Demo Artist');
  });

  test('every station plays its own demo title without artwork', () async {
    final repo = ScreenshotNowPlayingRepository(
      languageCode: 'en',
      clock: clock,
    );
    final live = await repo.watchStations().first;
    expect(live, hasLength(stationsCatalog.length));
    for (final (i, s) in live.indexed) {
      expect(s.track!.title, 'Demo Track ${i + 1}');
      expect(s.track!.artist, 'Demo Artist');
      expect(s.track!.artworkUrl, isNull);
    }
    final track = await repo.watchTrack(second).first;
    expect(track!.title, 'Demo Track 2');
    expect(track.startedAt!.isBefore(clock.value), isTrue);
    expect(track.endsAt!.isAfter(clock.value), isTrue);
    repo.dispose();
  });

  test('history is fixed: live entry, then titles before 12:00', () async {
    final repo = ScreenshotNowPlayingRepository(
      languageCode: 'de',
      clock: clock,
    );
    final history = await repo.watchHistory(first).first;
    expect(history, hasLength(demoHistoryLength + 1));
    expect(history.first.isLive, isTrue);
    expect(history.first.track.title, 'Demotitel 1');
    expect(history[1].isLive, isFalse);
    expect(history[1].track.title, 'Demotitel 2');
    expect(history[1].track.startedAt, DateTime(2026, 11, 30, 11, 56));
    expect(history.last.track.startedAt, DateTime(2026, 11, 30, 11, 28));
    expect(history.every((e) => e.track.artworkUrl == null), isTrue);
    // Same input, same output.
    expect(await repo.watchHistory(first).first, history);
    repo.dispose();
  });

  test('online, no listener count, controls are no-ops', () async {
    final repo =
        ScreenshotNowPlayingRepository(languageCode: 'en', clock: clock)
          ..setActiveStation(second)
          ..setForeground(value: false)
          ..setPlaying(value: true)
          ..forgetRestored();
    await repo.refresh();
    expect(await repo.watchOnline().first, isTrue);
    expect(await repo.watchListeners(first).first, isNull);
    expect((await repo.watchTrack(first).first)!.title, 'Demo Track 1');
    repo.dispose();
  });

  test('dispose closes open streams', () async {
    final repo = ScreenshotNowPlayingRepository(
      languageCode: 'en',
      clock: clock,
    );
    final done = repo.watchOnline().drain<void>();
    repo.dispose();
    await done;
  });

  test('favourites seed is fixed and uses the station logo', () {
    final de = screenshotFavorites('de', clock: clock);
    expect(de, hasLength(3));
    expect(de.first.title, 'Demotitel 11');
    expect(de.first.artist, 'Demo-Interpret');
    expect(de.first.stationSlug, first.slug);
    expect(de.first.key, '${first.slug}:demo-interpret:demotitel 11');
    expect(de.first.artworkUrl, isNull);
    expect(de.first.stationLogoUrl, first.logoUrl);
    expect(de.first.savedAt, DateTime(2026, 11, 30, 9, 15));
    final en = screenshotFavorites('en', clock: clock);
    expect(en.map((f) => f.title), <String>[
      'Demo Track 11',
      'Demo Track 12',
      'Demo Track 13',
    ]);
    expect(
      screenshotFavorites('en', stations: [first], clock: clock),
      hasLength(1),
    );
  });

  group('scenarios', () {
    ScreenshotNowPlayingRepository repo(ScreenshotScenario scenario) =>
        ScreenshotNowPlayingRepository(
          languageCode: 'en',
          scenario: scenario,
          clock: clock,
        );

    test('normal is the default', () {
      expect(
        ScreenshotNowPlayingRepository(languageCode: 'en').scenario,
        ScreenshotScenario.normal,
      );
    });

    test('loading never delivers anything', () async {
      final r = repo(ScreenshotScenario.loading);
      final got = <Object>[];
      final sub = r.watchHistory(first).listen(got.add, onError: got.add);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();
      expect(got, isEmpty);
    });

    test('error fails every stream and reports offline', () async {
      final r = repo(ScreenshotScenario.error);
      await expectLater(r.watchStations().first, throwsStateError);
      await expectLater(r.watchHistory(first).first, throwsStateError);
      expect(await r.watchOnline().first, isFalse);
    });

    test('empty history keeps the titles', () async {
      final r = repo(ScreenshotScenario.emptyHistory);
      expect(await r.watchHistory(first).first, isEmpty);
      expect(await r.watchTrack(first).first, isNotNull);
      expect(await r.watchOnline().first, isTrue);
    });
  });
}
