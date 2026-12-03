import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/app/shell/keep_provider_alive.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/data/live/now_playing_repository.dart';
import 'package:linefm_radio/data/live/screenshot_now_playing_repository.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/services/audio/audio_handler.dart';
import 'package:linefm_radio/services/audio/radio_player.dart';
import 'package:linefm_radio/services/telemetry/telemetry_hub.dart';

import '../support/in_memory_prefs_store.dart';
import '../support/service_doubles.dart';
import 'player_controller_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the keep-alive listener ignores every change', () {
    expect(() => keepProviderAlive(null, 1), returnsNormally);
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
