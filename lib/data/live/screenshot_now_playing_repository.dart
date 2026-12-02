import 'dart:async';

import 'package:linefm_radio/core/clock.dart';
import 'package:linefm_radio/data/live/now_playing_repository.dart';
import 'package:linefm_radio/domain/favorite.dart';
import 'package:linefm_radio/domain/history_entry.dart';
import 'package:linefm_radio/domain/now_playing.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';

/// Demo title number [n] (1-based) in [languageCode] ("de" or anything else
/// for English).
String demoTitle(String languageCode, int n) =>
    languageCode == 'de' ? 'Demotitel $n' : 'Demo Track $n';

/// Demo artist in [languageCode].
String demoArtist(String languageCode) =>
    languageCode == 'de' ? 'Demo-Interpret' : 'Demo Artist';

/// Number of past songs per station in the demo history.
const int demoHistoryLength = 8;

/// Fixed favourites for screenshots: three demo tracks on the first stations,
/// saved this morning. Artwork stays empty, so the station logo shows.
List<Favorite> screenshotFavorites(
  String languageCode, {
  List<Station>? stations,
  Clock clock = const SystemClock(),
}) {
  final list = stations ?? stationsCatalog;
  final now = clock.now();
  final artist = demoArtist(languageCode);
  return <Favorite>[
    for (var i = 0; i < 3 && i < list.length; i++)
      Favorite(
        key:
            '${list[i].slug}:${artist.toLowerCase()}:'
            '${demoTitle(languageCode, 11 + i).toLowerCase()}',
        stationSlug: list[i].slug,
        title: demoTitle(languageCode, 11 + i),
        artist: artist,
        stationLogoUrl: list[i].logoUrl,
        savedAt: DateTime(now.year, now.month, now.day, 9 + i, 15),
      ),
  ];
}

/// Situation the demo data source plays, for the states the screenshots show.
enum ScreenshotScenario {
  /// Titles and history as usual.
  normal,

  /// Nothing arrives: lists and player stay in their loading state.
  loading,

  /// Every stream fails and the source reports "offline".
  error,

  /// Titles arrive, the history of every station is empty.
  emptyHistory,
}

/// Fixed demo data instead of laut.fm, only for builds with
/// `--dart-define=SCREENSHOT_MODE=true`. Store and preview images then show
/// neutral titles ("Demotitel N / Demo-Interpret", "Demo Track N / Demo
/// Artist") and the station logo instead of third-party covers.
///
/// Deterministic: station number i plays demo title i + 1; the history of
/// every station lists [demoHistoryLength] earlier titles at fixed times
/// shortly before 12:00 today (matching the demo status bar clock). No
/// network, no timers.
class ScreenshotNowPlayingRepository implements NowPlayingRepository {
  ScreenshotNowPlayingRepository({
    required this.languageCode,
    this.scenario = ScreenshotScenario.normal,
    List<Station>? stations,
    this._clock = const SystemClock(),
  }) : _fixedStations = stations;

  /// "de" for German demo titles, anything else for English.
  final String languageCode;

  /// What the streams deliver, see [ScreenshotScenario].
  final ScreenshotScenario scenario;
  final List<Station>? _fixedStations;
  final Clock _clock;
  final List<StreamController<dynamic>> _controllers =
      <StreamController<dynamic>>[];

  List<Station> get _stations => _fixedStations ?? stationsCatalog;

  int _indexOf(Station station) {
    final i = _stations.indexWhere((s) => s.slug == station.slug);
    return i < 0 ? 0 : i;
  }

  /// Current demo track of [station]: started a minute ago, ends in a few
  /// minutes, no artwork.
  Track trackOf(Station station) {
    final now = _clock.now();
    final start = now.subtract(const Duration(seconds: 70));
    return Track(
      artist: demoArtist(languageCode),
      title: demoTitle(languageCode, _indexOf(station) + 1),
      startedAt: start,
      endsAt: start.add(const Duration(minutes: 4)),
    );
  }

  /// LIVE entry plus [demoHistoryLength] earlier demo titles at fixed times
  /// (11:56, 11:52, ...).
  List<HistoryEntry> historyOf(Station station) {
    final now = _clock.now();
    final noon = DateTime(now.year, now.month, now.day, 12);
    final first = _indexOf(station) + 1;
    return <HistoryEntry>[
      HistoryEntry(track: trackOf(station), isLive: true),
      for (var k = 1; k <= demoHistoryLength; k++)
        HistoryEntry(
          track: Track(
            artist: demoArtist(languageCode),
            title: demoTitle(languageCode, first + k),
            startedAt: noon.subtract(Duration(minutes: 4 * k)),
            endsAt: noon.subtract(Duration(minutes: 4 * k - 4)),
          ),
        ),
    ];
  }

  Stream<T> _single<T>(T Function() read) {
    late final StreamController<T> controller;
    controller = StreamController<T>(
      onListen: () {
        switch (scenario) {
          case ScreenshotScenario.loading:
            break;
          case ScreenshotScenario.error:
            controller.addError(StateError('Demo error'));
          case ScreenshotScenario.normal:
          case ScreenshotScenario.emptyHistory:
            controller.add(read());
        }
      },
    );
    _controllers.add(controller);
    return controller.stream;
  }

  @override
  Stream<List<StationLive>> watchStations() => _single(
    () => <StationLive>[
      for (final s in _stations) StationLive(station: s, track: trackOf(s)),
    ],
  );

  @override
  Stream<Track?> watchTrack(Station station) =>
      _single<Track?>(() => trackOf(station));

  @override
  Stream<List<HistoryEntry>> watchHistory(Station station) => _single(
    () => scenario == ScreenshotScenario.emptyHistory
        ? const <HistoryEntry>[]
        : historyOf(station),
  );

  @override
  Stream<int?> watchListeners(Station station) => _single<int?>(() => null);

  @override
  Stream<bool> watchOnline() {
    // Offline in the error scenario; otherwise as usual.
    if (scenario != ScreenshotScenario.error) return _single(() => true);
    final controller = StreamController<bool>()..add(false);
    _controllers.add(controller);
    return controller.stream;
  }

  @override
  void setActiveStation(Station station) {}

  @override
  void setForeground({required bool value}) {}

  @override
  void setPlaying({required bool value}) {}

  @override
  Future<void> refresh() async {}

  @override
  void forgetRestored() {}

  @override
  void dispose() {
    for (final c in _controllers) {
      unawaited(c.close());
    }
    _controllers.clear();
  }
}
