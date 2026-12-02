import 'dart:ui' show Locale;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/data/live/now_playing_repository.dart';
import 'package:linefm_radio/data/live/screenshot_now_playing_repository.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/services/telemetry/telemetry_hub.dart';

import '../support/in_memory_prefs_store.dart';
import '../support/service_doubles.dart';

/// Wiring of the screenshot mode. The switch itself is a compile-time
/// constant and off in tests, so the demo engine is built directly.
void main() {
  final demoProvider = Provider<NowPlayingRepository>(
    screenshotNowPlayingRepository,
  );

  ProviderContainer build() {
    const config = AppConfig();
    final container = ProviderContainer(
      overrides: productionOverrides(
        config: config,
        prefs: InMemoryPrefsStore(),
        playback: NoopPlaybackService(),
        telemetry: TelemetryHub.noop(config),
      ),
    );
    addTearDown(container.dispose);
    return container;
  }

  test('off by default', () {
    expect(kScreenshotMode, isFalse);
  });

  test('without the mode the app never builds the demo engine', () {
    final c = build();
    expect(
      c.read(nowPlayingRepositoryProvider),
      isNot(isA<ScreenshotNowPlayingRepository>()),
    );
  });

  test('every scenario factory builds a demo engine with that scenario', () {
    final c = build();
    for (final scenario in ScreenshotScenario.values) {
      final p = Provider<NowPlayingRepository>(
        screenshotRepositoryFor(scenario),
      );
      final repo = c.read(p) as ScreenshotNowPlayingRepository;
      expect(repo.scenario, scenario);
    }
  });

  test('demo engine follows the chosen app language', () {
    final c = build();
    c
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(language: AppLanguage.de));
    final de = c.read(demoProvider);
    expect(de, isA<ScreenshotNowPlayingRepository>());
    expect((de as ScreenshotNowPlayingRepository).languageCode, 'de');
    c
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(language: AppLanguage.en));
    final en = c.read(demoProvider) as ScreenshotNowPlayingRepository;
    expect(en.languageCode, 'en');
  });

  testWidgets('system language: German stays German, else English', (
    tester,
  ) async {
    final c = build();
    tester.platformDispatcher.localeTestValue = const Locale('de', 'DE');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    expect(
      (c.read(demoProvider) as ScreenshotNowPlayingRepository).languageCode,
      'de',
    );
    c.invalidate(demoProvider);
    tester.platformDispatcher.localeTestValue = const Locale('fr', 'FR');
    expect(
      (c.read(demoProvider) as ScreenshotNowPlayingRepository).languageCode,
      'en',
    );
  });
}
