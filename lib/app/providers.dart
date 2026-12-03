import 'dart:async';

import 'package:flutter/widgets.dart' show WidgetsBinding, immutable;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:http/http.dart' as http;
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/player_controller.dart';
import 'package:linefm_radio/app/stations_provider.dart';
import 'package:linefm_radio/app/user_activation.dart';
import 'package:linefm_radio/core/clock.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/core/perf/perf_marks.dart';
import 'package:linefm_radio/data/api/http_cache.dart';
import 'package:linefm_radio/data/api/laut_api.dart';
import 'package:linefm_radio/data/api/song_change_socket.dart';
import 'package:linefm_radio/data/artwork/itunes_artwork.dart';
import 'package:linefm_radio/data/live/now_playing_repository.dart';
import 'package:linefm_radio/data/live/screenshot_now_playing_repository.dart';
import 'package:linefm_radio/data/storage/prefs_store.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/alarm/alarm_schedule.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/domain/favorite.dart';
import 'package:linefm_radio/domain/favorites/favorites_import.dart';
import 'package:linefm_radio/domain/favorites/favorites_logic.dart';
import 'package:linefm_radio/domain/history_entry.dart';
import 'package:linefm_radio/domain/now_playing.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/schedule_slot.dart';
import 'package:linefm_radio/domain/sleep_timer/sleep_timer_logic.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/alarm/alarm_wiring.dart';
import 'package:linefm_radio/services/audio/playback_service.dart';
import 'package:linefm_radio/services/cast/cast_backend.dart';
import 'package:linefm_radio/services/cast/cast_handoff.dart';
import 'package:linefm_radio/services/cast/cast_service.dart';
import 'package:linefm_radio/services/cast/chrome_cast_service.dart';
import 'package:linefm_radio/services/share/share_service.dart';
import 'package:linefm_radio/services/share/system_share_service.dart';
import 'package:linefm_radio/services/sleep_timer/sleep_timer_service.dart';
import 'package:linefm_radio/services/telemetry/telemetry_hub.dart';
import 'package:linefm_radio/services/widgets/home_widget_sync.dart';

part 'providers_screenshot.dart';
part 'providers_state.dart';

// Central provider definitions.
//
// Services without a safe built-in fallback throw until overridden; main()
// sets the real ones via [productionOverrides], tests via test/support.

// ---------------------------------------------------------------- Config/core

/// Compile-time switches (`--dart-define`) as values, so tests can run both
/// sides of every switch in one build.
@immutable
class BuildFlags {
  const BuildFlags({
    this.screenshotMode = kScreenshotMode,
    this.perfMarks = kPerfMarks,
    this.updaterEnabled = kUpdaterEnabled,
  });

  /// Store screenshot build with demo data.
  final bool screenshotMode;

  /// Startup measurement points are written.
  final bool perfMarks;

  /// Desktop build with the in-app updater.
  final bool updaterEnabled;
}

final buildFlagsProvider = Provider<BuildFlags>((ref) => const BuildFlags());

final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);

final clockProvider = Provider<Clock>((ref) => const SystemClock());

/// Set via override in main().
final prefsProvider = Provider<PrefsStore>(
  (ref) => throw UnimplementedError('prefsProvider must be overridden'),
);

final telemetryProvider = Provider<TelemetryHub>(
  (ref) => TelemetryHub.noop(ref.watch(appConfigProvider)),
);

// ------------------------------------------------------------------- Dienste

/// Set by productionOverrides(); tests use their own doubles.
final lautApiProvider = Provider<LautApi>(
  (ref) => throw UnimplementedError('lautApiProvider must be overridden'),
);

/// Schedule of a station (slug); empty without a schedule. Errors surface as
/// an error state so the view can offer a retry.
final stationScheduleProvider =
    FutureProvider.family<List<ScheduleSlot>, String>(
      (ref, slug) => ref.watch(lautApiProvider).schedule(slug),
    );

/// Set by productionOverrides(); tests use their own doubles.
final artworkProvider = Provider<ArtworkService>(
  (ref) => throw UnimplementedError('artworkProvider must be overridden'),
);

/// Set by productionOverrides(); tests use their own doubles.
final nowPlayingRepositoryProvider = Provider<NowPlayingRepository>(
  (ref) => throw UnimplementedError(
    'nowPlayingRepositoryProvider must be overridden',
  ),
);

/// Binds the live data engine to the app: the selected station and current
/// playback drive timers and fetches; `dispose` ends timers and the
/// WebSocket. The shell reports the foreground state (`setForeground`).
void bindNowPlayingRepository(Ref ref, NowPlayingRepository repo) {
  ref
    ..listen<Station>(
      activeStationProvider,
      (_, next) => repo.setActiveStation(next),
    )
    ..listen<AsyncValue<PlayerUiState>>(playerStateProvider, (_, next) {
      final state = next.value;
      if (state != null) {
        repo.setPlaying(value: state.isPlaying || state.isBusy);
      }
    })
    ..onDispose(repo.dispose);
}

/// Chromecast: real service if [castBackend] (initCast) exists, otherwise
/// [NoopCastService]. Binds the handoff from local to cast, track metadata
/// and volume to playback. Created on first read (cast button in the
/// player); the shell may read it earlier for sessions from earlier runs.
CastService createCastService(Ref ref) {
  final backend = castBackend;
  if (backend == null) return const NoopCastService();
  final lautApi = ref.read(lautApiProvider);
  final service = ChromeCastService(
    backend: backend,
    resolveStreamUrl: (station) => resolveCastStreamUrl(lautApi, station),
  );
  final playback = ref.read(playbackServiceProvider);
  final handoff = CastHandoff(
    service: service,
    stopLocal: playback.stopPlayback,
    activeStation: () => ref.read(activeStationProvider),
    currentTrack: () => ref.read(currentTrackProvider).value,
    initialVolume: playback.state.volume,
  );
  final subs = <StreamSubscription<Object?>>[
    service.states.listen((state) {
      handoff.onCastState(state);
      // Player display: if a station plays on the device, the player shows "Stop".
      ref.read(castPlaybackProvider.notifier).set(state);
    }),
    playback.stateStream.listen(handoff.onLocalState),
  ];
  ref
    ..listen<AsyncValue<Track?>>(
      currentTrackProvider,
      (_, next) => handoff.onTrack(next.value),
    )
    ..onDispose(() {
      for (final sub in subs) {
        unawaited(sub.cancel());
      }
      unawaited(service.dispose());
    });
  return service;
}

/// Last state of the cast session for the player display. Only
/// [createCastService] writes it; it has no dependencies of its own, so
/// [playerStateProvider] can read it without forming a cycle through the live
/// data engine.
class CastPlaybackNotifier extends Notifier<CastState> {
  @override
  CastState build() => const CastState();

  // ignore: use_setters_to_change_properties
  void set(CastState next) => state = next;
}

final castPlaybackProvider = NotifierProvider<CastPlaybackNotifier, CastState>(
  CastPlaybackNotifier.new,
);

/// State for the display: local playback; while cast playback is running
/// (silent locally) the cast station counts as "playing".
PlayerUiState mergeCastPlayback(PlayerUiState local, CastState cast) {
  if (!cast.isPlayingMedia || local.isPlaying || local.isBusy) return local;
  return local.copyWith(status: PlayerStatus.playing, station: cast.station);
}

/// Web: has the user already interacted with the page? Without interaction
/// browsers block audio (autoplay block). Always `true` outside the web.
/// Tests override the check.
final userActivationProvider = Provider<bool Function()>(
  (ref) => hasUserActivation,
);

/// Web: a start was held back by the autoplay block (autoplay at startup,
/// alarm, link). The shell then shows the "Radio starten" button.
class AutoplayBlockedNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  // ignore: use_setters_to_change_properties
  void set({required bool value}) => state = value;
}

final autoplayBlockedProvider = NotifierProvider<AutoplayBlockedNotifier, bool>(
  AutoplayBlockedNotifier.new,
);

/// Set by productionOverrides(); tests use their own doubles.
final playbackServiceProvider = Provider<PlaybackService>(
  (ref) =>
      throw UnimplementedError('playbackServiceProvider must be overridden'),
);

final castServiceProvider = Provider<CastService>(
  (ref) => const NoopCastService(),
);

/// Set by productionOverrides(); tests use their own doubles.
final shareServiceProvider = Provider<ShareService>(
  (ref) => throw UnimplementedError('shareServiceProvider must be overridden'),
);

final homeWidgetSyncProvider = Provider<HomeWidgetSync>(
  (ref) => const NoopHomeWidgetSync(),
);

/// Set by productionOverrides(); tests use their own doubles.
final sleepTimerServiceProvider = Provider<SleepTimerService>(
  (ref) =>
      throw UnimplementedError('sleepTimerServiceProvider must be overridden'),
);

/// Set by productionOverrides(); tests use their own doubles.
final alarmCoordinatorProvider = Provider<AlarmCoordinator>(
  (ref) =>
      throw UnimplementedError('alarmCoordinatorProvider must be overridden'),
);

final playerControllerProvider = Provider<PlayerController>(
  PlayerController.new,
);

// ------------------------------------------------------------ Live state

final stationsProvider = StreamProvider<List<StationLive>>(
  (ref) => ref.watch(nowPlayingRepositoryProvider).watchStations(),
);

class ActiveStationNotifier extends Notifier<Station> {
  @override
  Station build() {
    // Reloaded station list: adopt changed details of the active station
    // (name, color, logo). If it was removed, it stays active until the user
    // switches; running playback is not interrupted.
    ref.listen(stationsCatalogProvider, (_, next) {
      final updated = stationBySlug(state.slug);
      if (updated != null && !updated.sameAs(state)) state = updated;
    });
    final slug = ref.read(prefsProvider).readLastStation();
    return (slug == null ? null : stationBySlug(slug)) ?? stationsCatalog.first;
  }

  void select(Station station) {
    state = station;
    unawaited(
      ref
          .read(prefsProvider)
          .writeLastStation(station.slug)
          .catchError(_logPrefsError),
    );
  }
}

final activeStationProvider = NotifierProvider<ActiveStationNotifier, Station>(
  ActiveStationNotifier.new,
);

/// Player state for the display (local plus cast, see
/// [mergeCastPlayback]).
final playerStateProvider = StreamProvider<PlayerUiState>((ref) async* {
  final service = ref.watch(playbackServiceProvider);
  final cast = ref.watch(castPlaybackProvider);
  yield mergeCastPlayback(service.state, cast);
  yield* service.stateStream.map((s) => mergeCastPlayback(s, cast));
});

final currentTrackProvider = Provider<AsyncValue<Track?>>((ref) {
  final active = ref.watch(activeStationProvider);
  return ref
      .watch(stationsProvider)
      .whenData(
        (list) => list
            .where((s) => s.station == active)
            .map((s) => s.track)
            .firstOrNull,
      );
});

/// LIVE entry plus the latest songs of the selected station, updated live.
final historyProvider = StreamProvider<List<HistoryEntry>>((ref) {
  final station = ref.watch(activeStationProvider);
  return ref.watch(nowPlayingRepositoryProvider).watchHistory(station);
});

/// Listener count of the active station; null (and no fetch) as long as
/// `showListenerCount` in config/features.yaml is not true.
final listenersProvider = StreamProvider<int?>((ref) {
  if (!ref.watch(appConfigProvider).showListenerCount) {
    return Stream<int?>.value(null);
  }
  final station = ref.watch(activeStationProvider);
  return ref.watch(nowPlayingRepositoryProvider).watchListeners(station);
});

/// `false` while laut.fm is unreachable (offline bar).
final onlineProvider = StreamProvider<bool>(
  (ref) => ref.watch(nowPlayingRepositoryProvider).watchOnline(),
);

// --------------------------------------------------------------- Navigation

final navigationProvider = NotifierProvider<NavigationNotifier, AppScreen>(
  NavigationNotifier.new,
);

// ------------------------------------------------------------- Production

/// Real services for main(): laut.fm REST with cache, iTunes covers with a
/// persistent cache, live data engine (WebSocket only with
/// `WS_ENABLED=true`, off by default), system sharing. [httpClient] is for
/// tests only; without it every service creates its own client.
List<Override> productionOverrides({
  required AppConfig config,
  required PrefsStore prefs,
  required PlaybackService playback,
  required TelemetryHub telemetry,
  http.Client? httpClient,
}) => <Override>[
  appConfigProvider.overrideWithValue(config),
  prefsProvider.overrideWithValue(prefs),
  playbackServiceProvider.overrideWithValue(playback),
  telemetryProvider.overrideWithValue(telemetry),
  lautApiProvider.overrideWith((ref) {
    final api = HttpLautApi(cache: HttpCache(client: httpClient));
    if (httpClient == null) ref.onDispose(api.close);
    return api;
  }),
  artworkProvider.overrideWith((ref) {
    // "Load covers" switch off: no request to Apple, only covers from the
    // laut.fm API, otherwise the station logo.
    if (!ref.watch(settingsProvider.select((s) => s.loadArtwork))) {
      return const ApiCoverOnlyArtworkService();
    }
    final service = ItunesArtworkService(
      client: httpClient,
      clock: ref.watch(clockProvider),
      store: CoverCacheStore(
        read: prefs.readCoverCache,
        write: prefs.writeCoverCache,
      ),
    );
    ref.onDispose(() {
      unawaited(httpClient == null ? service.dispose() : service.flush());
    });
    return service;
  }),
  nowPlayingRepositoryProvider.overrideWith((ref) {
    if (ref.read(buildFlagsProvider).screenshotMode) {
      return screenshotNowPlayingRepository(ref);
    }
    final repo = LiveNowPlayingRepository(
      api: ref.watch(lautApiProvider),
      artwork: ref.watch(artworkProvider),
      clock: ref.watch(clockProvider),
      activeStation: ref.read(activeStationProvider),
      socket: config.wsEnabled ? WebSocketSongChangeSocket() : null,
      readSnapshot: ref.read(prefsProvider).readLiveCache,
      writeSnapshot: ref.read(prefsProvider).writeLiveCache,
    );
    ref.listen(stationsCatalogProvider, (_, _) => repo.stationsChanged());
    bindNowPlayingRepository(ref, repo);
    return repo;
  }),
  homeWidgetSyncProvider.overrideWithValue(createHomeWidgetSync()),
  shareServiceProvider.overrideWith(
    (ref) => SystemShareService(webBaseUrl: config.webBaseUrl),
  ),
  ...alarmAndSleepOverrides(),
  castServiceProvider.overrideWith(createCastService),
];

/// Do not swallow storage errors: log them; the data stays in memory of the
/// running app and is saved again on the next write.
void _logPrefsError(Object error, StackTrace stack) =>
    logError('Saving failed', error, stack);
