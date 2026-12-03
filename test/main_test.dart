import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/app.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/data/artwork/cover_disk_cache.dart';
import 'package:linefm_radio/data/storage/prefs_store.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/features/update/update_controller.dart';
import 'package:linefm_radio/l10n/system_l10n.dart';
import 'package:linefm_radio/main.dart' as entry;
import 'package:linefm_radio/platform/deep_links.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/services/audio/playback_service.dart';
import 'package:linefm_radio/services/telemetry/telemetry_hub.dart';
import 'package:linefm_radio/ui/widgets/cover_image.dart';
import 'package:material_ui/material_ui.dart';

import 'support/in_memory_prefs_store.dart';
import 'support/service_doubles.dart';

class _FakeCoverCache implements CoverDiskCache {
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

/// Records the order of the boot steps.
class _Recorder {
  final List<String> steps = <String>[];
  Widget? app;
  final Completer<void> firstFrame = Completer<void>();
  final InMemoryPrefsStore prefs = InMemoryPrefsStore();
  final NoopPlaybackService playback = NoopPlaybackService();
  PlaybackService? carPlayWith;
  List<Override> updater = const <Override>[];

  entry.BootSteps steps0({
    CoverDiskCache? cover,
    bool perfMarks = false,
    bool withUpdater = false,
  }) => entry.BootSteps(
    ensureBinding: () {
      steps.add('binding');
      return TestWidgetsFlutterBinding.instance;
    },
    migrateDataDir: () async => steps.add('legacy'),
    openCoverCache: () async => cover,
    registerFonts: () => steps.add('fonts'),
    registerNative: () => steps.add('native'),
    config: () => const AppConfig(),
    loadStations: () async => steps.add('stations'),
    openPrefs: () async {
      steps.add('prefs');
      return prefs;
    },
    migrateWebapp: (PrefsStore store) async {
      expect(store, same(prefs));
      steps.add('webapp');
    },
    audio: () async {
      steps.add('audio');
      return playback;
    },
    carPlay: (p) async {
      carPlayWith = p;
      steps.add('carplay');
      return null;
    },
    desktop: () async => steps.add('desktop'),
    telemetry: (config, store) async {
      expect(store, same(prefs));
      steps.add('telemetry');
      return TelemetryHub.noop(config);
    },
    alarm: () async => steps.add('alarm'),
    homeWidget: () async => steps.add('widget'),
    television: () async => steps.add('tv'),
    deepLinks: () async => steps.add('links'),
    revealWindow: () async => steps.add('reveal'),
    firstFrame: () => firstFrame.future,
    startApp: (app) {
      steps.add('runApp');
      this.app = app;
    },
    perfMarks: perfMarks,
    updater: withUpdater
        ? (config) {
            steps.add('updater');
            return updater = updaterOverrides(config);
          }
        : entry.noUpdaterOverrides,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FlutterExceptionHandler? flutterOnError;
  late bool Function(Object, StackTrace)? platformOnError;

  setUp(() {
    flutterOnError = FlutterError.onError;
    platformOnError = PlatformDispatcher.instance.onError;
    DeepLinks.resetForTest();
  });

  tearDown(() {
    // The crash handlers of the hub stay out of other tests.
    FlutterError.onError = flutterOnError;
    PlatformDispatcher.instance.onError = platformOnError;
    CoverImage.diskCache = null;
    appLanguageOverride = null;
    entry.bootSteps = const entry.BootSteps();
  });

  test('main runs every step in order and starts the app', () async {
    final r = _Recorder();
    await r.prefs.writeSettings(
      const AppSettings(
        language: AppLanguage.de,
        coverCacheLimit: CoverCacheLimit.mb20,
      ),
    );
    final cover = _FakeCoverCache();
    entry.bootSteps = r.steps0(cover: cover);
    final links = <Uri>[];
    final sub = DeepLinks.stream.listen(links.add);
    addTearDown(sub.cancel);

    await entry.main(<String>['linefm://play?station=linefmrap', 'ignored']);

    expect(r.steps.take(3), <String>['binding', 'legacy', 'fonts']);
    expect(
      r.steps,
      containsAllInOrder(<String>[
        'native',
        'stations',
        'audio',
        'carplay',
        'desktop',
        'telemetry',
        'links',
        'reveal',
        'runApp',
      ]),
    );
    expect(
      r.steps,
      containsAll(<String>['prefs', 'webapp', 'alarm', 'widget', 'tv']),
    );
    expect(r.carPlayWith, same(r.playback));
    expect(appLanguageOverride, 'de');
    expect(CoverImage.diskCache, same(cover));
    await pumpEventQueue();
    expect(cover.limits, <int>[CoverCacheLimit.mb20.bytes]);
    // Crash handlers are installed.
    expect(FlutterError.onError, isNot(same(flutterOnError)));

    final scope = r.app! as ProviderScope;
    expect(scope.child, isA<LinefmApp>());
    expect(scope.overrides, isNotEmpty);

    // Start argument as a deep link.
    await pumpEventQueue();
    expect(links.single.queryParameters['station'], 'linefmrap');

    // Second program start forwards its links.
    DesktopController.instance.notifySecondInstance(<String>[
      'linefm://play?station=linefm',
    ]);
    await pumpEventQueue();
    expect(links.last.queryParameters['station'], 'linefm');

    // The station list refresh waits for the first frame.
    r.firstFrame.complete();
    await pumpEventQueue();
  });

  test('without a cover cache, with perf marks and the updater', () async {
    final r = _Recorder();
    await entry.runLinefm(
      const <String>[],
      steps: r.steps0(perfMarks: true, withUpdater: true),
    );
    expect(CoverImage.diskCache, isNull);
    final scope = r.app! as ProviderScope;
    expect(r.steps, contains('updater'));
    expect(scope.overrides, containsAll(r.updater));
    r.firstFrame.complete();
    await pumpEventQueue();
  });

  test('a build without the updater adds no overrides', () {
    expect(entry.noUpdaterOverrides(const AppConfig()), isEmpty);
    expect(const entry.BootSteps().updater(const AppConfig()), isEmpty);
  });

  test('the default telemetry step builds a hub from the config', () async {
    final hub = await const entry.BootSteps().telemetry(
      const AppConfig(),
      InMemoryPrefsStore(),
    );
    expect(hub, isA<TelemetryHub>());
  });

  testWidgets('the default first-frame step waits for the binding', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox());
    // Same future as the binding's (never completes in the test binding).
    expect(const entry.BootSteps().firstFrame(), isA<Future<void>>());
  });
}
