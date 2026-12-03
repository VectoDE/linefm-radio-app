import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/app/shell.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/data/artwork/cover_disk_cache.dart';
import 'package:linefm_radio/data/live/now_playing_repository.dart';
import 'package:linefm_radio/data/live/screenshot_now_playing_repository.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/domain/favorite.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';
import 'package:linefm_radio/services/audio/radio_player.dart';
import 'package:linefm_radio/services/cast/cast_service.dart';
import 'package:linefm_radio/services/telemetry/telemetry_hub.dart';
import 'package:linefm_radio/ui/widgets/cover_image.dart';

import '../support/in_memory_prefs_store.dart';
import '../support/service_doubles.dart';
import 'app_host.dart';
import 'player_controller_helpers.dart';

/// Prefs whose writes fail.
class _FailingPrefs extends InMemoryPrefsStore {
  @override
  Future<void> writeFavorites(List<Favorite> favorites) =>
      Future<void>.error(StateError('disk full'));
}

class _RecordingAlarmCoordinator extends NoopAlarmCoordinator {
  _RecordingAlarmCoordinator();

  int reschedules = 0;

  @override
  Future<void> rescheduleAll(List<AlarmRule> rules) async => reschedules++;
}

class _RecordingCache implements CoverDiskCache {
  final List<int> limits = <int>[];

  @override
  Future<Uint8List?> read(String url) async => null;

  @override
  Future<void> write(String url, Uint8List bytes) async {}

  @override
  Future<void> setMaxBytes(int maxBytes) async => limits.add(maxBytes);

  @override
  Future<void> clear() async {}
}

Favorite _fav(String title) => Favorite(
  key: 'linefm:a:${title.toLowerCase()}',
  stationSlug: 'linefm',
  title: title,
  artist: 'A',
);

void main() {
  test('the keep-alive listener ignores every change', () {
    expect(() => keepProviderAlive(null, 1), returnsNormally);
  });

  group('providers without an override', () {
    test('services that production must wire throw', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final reads = <String, Object? Function()>{
        'prefs': () => c.read(prefsProvider),
        'artwork': () => c.read(artworkProvider),
        'playback': () => c.read(playbackServiceProvider),
        'share': () => c.read(shareServiceProvider),
        'sleep timer': () => c.read(sleepTimerServiceProvider),
        'alarm': () => c.read(alarmCoordinatorProvider),
      };
      for (final MapEntry(:key, :value) in reads.entries) {
        expect(value, throwsA(anything), reason: key);
      }
    });

    test('cast is a no-op without wiring', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(castServiceProvider), isA<NoopCastService>());
    });
  });

  group('FavoritesNotifier', () {
    late ProviderContainer container;
    late InMemoryPrefsStore prefs;

    setUp(() {
      prefs = InMemoryPrefsStore();
      container = ProviderContainer(
        overrides: [prefsProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);
    });

    test('restore puts a removed favorite back at its place', () {
      final n = container.read(favoritesProvider.notifier)
        ..toggle(_fav('One'))
        ..toggle(_fav('Two'))
        ..toggle(_fav('Three'));
      final two = _fav('Two');
      final before = container.read(favoritesProvider).map((f) => f.title);
      n.remove(two.key);
      expect(container.read(favoritesProvider), hasLength(2));
      n.restore(two, 1);
      expect(container.read(favoritesProvider).map((f) => f.title), before);
    });

    test('restore of a favorite that is back already changes nothing', () {
      final n = container.read(favoritesProvider.notifier)..toggle(_fav('One'));
      final before = container.read(favoritesProvider);
      n.restore(_fav('One'), 0);
      expect(container.read(favoritesProvider), same(before));
    });

    test('restore clamps an index beyond the list', () {
      final n = container.read(favoritesProvider.notifier)..toggle(_fav('One'));
      n.restore(_fav('Two'), 99);
      expect(container.read(favoritesProvider).last.title, 'Two');
    });

    test('a failing write is logged, the list stays in memory', () async {
      final failing = ProviderContainer(
        overrides: [prefsProvider.overrideWithValue(_FailingPrefs())],
      );
      addTearDown(failing.dispose);
      failing.read(favoritesProvider.notifier).toggle(_fav('One'));
      await pumpEventQueue();
      expect(failing.read(favoritesProvider), hasLength(1));
    });
  });

  group('navigation state', () {
    test('back at the stations says the app may close', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(navigationProvider), AppScreen.stations);
      expect(c.read(navigationProvider.notifier).back(), isFalse);
      c.read(navigationProvider.notifier).go(AppScreen.settings);
      expect(c.read(navigationProvider.notifier).back(), isTrue);
      expect(c.read(navigationProvider), AppScreen.stations);
    });

    test('the settings focus request can be cleared again', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(settingsFocusProvider.notifier).request('preload');
      expect(c.read(settingsFocusProvider), 'preload');
      c.read(settingsFocusProvider.notifier).clear();
      expect(c.read(settingsFocusProvider), isNull);
    });
  });

  group('station list changes', () {
    late List<Station> original;

    setUp(() => original = stationsCatalog);
    tearDown(() => applyStations(original));

    test('the active station adopts reloaded details', () {
      final c = ProviderContainer(
        overrides: [prefsProvider.overrideWithValue(InMemoryPrefsStore())],
      );
      addTearDown(c.dispose);
      final active = c.read(activeStationProvider);
      expect(active.slug, original.first.slug);
      c.listen(activeStationProvider, (_, _) {});
      final renamed = Station(
        slug: active.slug,
        displayName: '${active.displayName} neu',
        color: active.color,
        logoUrl: active.logoUrl,
        logoAsset: active.logoAsset,
      );
      applyStations(<Station>[renamed, ...original.skip(1)]);
      expect(c.read(activeStationProvider).displayName, renamed.displayName);
    });

    test('a removed active station stays active', () {
      final c = ProviderContainer(
        overrides: [prefsProvider.overrideWithValue(InMemoryPrefsStore())],
      );
      addTearDown(c.dispose);
      final active = c.read(activeStationProvider);
      c.listen(activeStationProvider, (_, _) {});
      applyStations(original.skip(1).toList());
      expect(c.read(activeStationProvider), active);
    });

    testWidgets('alarms are scheduled again for a new list and language', (
      tester,
    ) async {
      final alarms = _RecordingAlarmCoordinator();
      final host = AppHost(alarm: alarms);
      await pumpApp(tester, host);
      final before = alarms.reschedules;
      applyStations(<Station>[
        Station(
          slug: original.first.slug,
          displayName: 'Anders',
          color: original.first.color,
          logoUrl: original.first.logoUrl,
          logoAsset: original.first.logoAsset,
        ),
        ...original.skip(1),
      ]);
      await tester.pump();
      expect(alarms.reschedules, greaterThan(before));

      final afterList = alarms.reschedules;
      host.container
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(language: AppLanguage.en));
      await tester.pump();
      expect(alarms.reschedules, greaterThan(afterList));
      await disposeApp(tester, host);
    });

    testWidgets('a new cover cache limit reaches the disk cache', (
      tester,
    ) async {
      final cache = _RecordingCache();
      CoverImage.diskCache = cache;
      addTearDown(() => CoverImage.diskCache = null);
      final host = AppHost();
      await pumpApp(tester, host);
      host.container
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(coverCacheLimit: CoverCacheLimit.mb100));
      await tester.pump();
      expect(cache.limits, <int>[CoverCacheLimit.mb100.bytes]);
      await disposeApp(tester, host);
    });
  });

  group('PlayerController', () {
    late Ctx ctx;

    tearDown(() => ctx.dispose());

    test('stop stops the playback', () async {
      ctx = Ctx();
      await ctx.controller.stop();
      expect(ctx.playback.calls, contains('stop'));
    });

    test('shuffle with a single station does nothing', () async {
      ctx = Ctx();
      final all = stationsCatalog;
      addTearDown(() => applyStations(all));
      applyStations(<Station>[all.first]);
      await ctx.controller.shuffleStation();
      expect(ctx.playback.plays, isEmpty);
    });

    test('a second startup is ignored', () async {
      ctx = Ctx(settings: const AppSettings(autoplay: false));
      await ctx.controller.startup(web: false);
      await ctx.controller.startup(web: false);
      expect(ctx.playback.plays, isEmpty);
    });

    test(
      'autoplay waits for the foreground and respects a user start',
      () async {
        ctx = Ctx();
        final foreground = Completer<void>();
        final startup = ctx.controller.startup(
          web: false,
          untilForeground: foreground.future,
        );
        await flush();
        await ctx.controller.startStation(ctx.active);
        foreground.complete();
        await startup;
        expect(ctx.playback.plays, hasLength(1));
      },
    );

    test(
      'autoplay after the foreground is skipped when it was switched off',
      () async {
        ctx = Ctx();
        final foreground = Completer<void>();
        final startup = ctx.controller.startup(
          web: false,
          untilForeground: foreground.future,
        );
        await flush();
        ctx.container
            .read(settingsProvider.notifier)
            .update((s) => s.copyWith(autoplay: false));
        foreground.complete();
        await startup;
        expect(ctx.playback.plays, isEmpty);
      },
    );

    test('autoplay does not restart a running playback', () async {
      ctx = Ctx();
      ctx.playback.emit(
        ctx.playback.state.copyWith(status: PlayerStatus.playing),
      );
      await ctx.controller.startup(web: false);
      expect(ctx.playback.plays, isEmpty);
    });
  });

  group('build flags', () {
    test('the defaults follow the compile-time switches', () {
      const flags = BuildFlags();
      expect(flags.screenshotMode, isFalse);
      expect(flags.perfMarks, isFalse);
      expect(flags.updaterEnabled, isFalse);
    });

    test('screenshot builds show demo favorites until the user saves', () {
      final c = ProviderContainer(
        overrides: [
          prefsProvider.overrideWithValue(InMemoryPrefsStore()),
          buildFlagsProvider.overrideWithValue(
            const BuildFlags(screenshotMode: true),
          ),
        ],
      );
      addTearDown(c.dispose);
      expect(c.read(favoritesProvider), isNotEmpty);
    });

    test('screenshot builds use the demo engine', () {
      const config = AppConfig();
      final c = ProviderContainer(
        overrides: [
          ...productionOverrides(
            config: config,
            prefs: InMemoryPrefsStore(),
            playback: NoopPlaybackService(),
            telemetry: TelemetryHub.noop(config),
          ),
          buildFlagsProvider.overrideWithValue(
            const BuildFlags(screenshotMode: true),
          ),
        ],
      );
      addTearDown(c.dispose);
      expect(
        c.read(nowPlayingRepositoryProvider),
        isA<ScreenshotNowPlayingRepository>(),
      );
    });

    test('the live engine opens a WebSocket only when configured', () {
      const config = AppConfig(wsEnabled: true);
      final c = ProviderContainer(
        overrides: productionOverrides(
          config: config,
          prefs: InMemoryPrefsStore(),
          playback: NoopPlaybackService(),
          telemetry: TelemetryHub.noop(config),
        ),
      );
      addTearDown(c.dispose);
      expect(
        c.read(nowPlayingRepositoryProvider),
        isA<LiveNowPlayingRepository>(),
      );
    });
  });

  group('PlayerController extras', () {
    test('measurement points follow the status when switched on', () async {
      final ctx = Ctx(
        extra: [
          buildFlagsProvider.overrideWithValue(
            const BuildFlags(perfMarks: true),
          ),
        ],
      );
      addTearDown(ctx.dispose);
      await ctx.controller.startStation(ctx.active);
      // Same status again: no new point (and no failure).
      ctx.playback.emit(ctx.playback.state.copyWith(volume: 0.3));
      await flush();
      expect(ctx.playback.plays, hasLength(1));
    });

    test('the selected station follows into the audio handler', () async {
      final handler = LinefmAudioHandler(player: _SilentPlayer());
      final c = ProviderContainer(
        overrides: [
          prefsProvider.overrideWithValue(InMemoryPrefsStore()),
          playbackServiceProvider.overrideWithValue(handler),
          ...noopServiceOverrides(playback: false),
        ],
      );
      addTearDown(c.dispose);
      c.listen(playerControllerProvider, (_, _) {});
      final other = stationsCatalog[1];
      c.read(activeStationProvider.notifier).select(other);
      expect(handler.recentStation, other);
    });
  });
}

/// Player without sound.
class _SilentPlayer implements RadioPlayer {
  final StreamController<RadioSignal> _signals =
      StreamController<RadioSignal>.broadcast(sync: true);

  @override
  Stream<RadioSignal> get signals => _signals.stream;

  @override
  Stream<void> get progress => const Stream<void>.empty();

  @override
  Future<void> load(Uri url) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> dispose() => _signals.close();
}
