import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:linefm_radio/app/app.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/perf/perf_marks.dart';
import 'package:linefm_radio/data/artwork/cover_disk_cache.dart';
import 'package:linefm_radio/data/config/stations_source.dart';
import 'package:linefm_radio/data/storage/prefs_store.dart';
import 'package:linefm_radio/data/storage/webapp_migration.dart';
import 'package:linefm_radio/features/update/update_controller.dart';
import 'package:linefm_radio/l10n/system_l10n.dart';
import 'package:linefm_radio/platform/carplay_bridge.dart';
import 'package:linefm_radio/platform/deep_links.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/platform/desktop/desktop_init.dart';
import 'package:linefm_radio/platform/desktop/legacy_data_dir.dart';
import 'package:linefm_radio/platform/desktop/window_reveal.dart';
import 'package:linefm_radio/platform/television.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/audio/audio_backend.dart';
import 'package:linefm_radio/services/audio/playback_service.dart';
import 'package:linefm_radio/services/telemetry/telemetry_hub.dart';
import 'package:linefm_radio/services/widgets/home_widget_sync.dart';
import 'package:linefm_radio/ui/theme/font_licenses.dart';
import 'package:linefm_radio/ui/theme/native_licenses.dart';
import 'package:linefm_radio/ui/widgets/cover_image.dart';

/// Bootstrap, independent steps in parallel:
/// bindings, font licenses, configuration, station list, audio, CarPlay,
/// desktop, storage, telemetry (including crash handlers), alarm, widget,
/// deep links, runApp with the real services. The station list from the
/// network arrives only after the first frame and does not hold up startup.
///
/// [args]: launch arguments on Windows and Linux, e.g.
/// `linefm://play?station=linefmrap` (protocol activation, start menu).
Future<void> main(List<String> args) => runLinefm(args, steps: bootSteps);

/// Steps that [main] uses; tests replace them before calling [main].
///
/// A variable rather than a parameter because the entry point's signature is
/// fixed by the embedder (`main(List<String>)`). Only tests assign it
/// (`@visibleForTesting`, the analyzer flags any other write); the app always
/// runs with the real steps.
@visibleForTesting
BootSteps bootSteps = const BootSteps();

/// The platform steps of [runLinefm]. The defaults are the real services;
/// tests replace them.
@visibleForTesting
class BootSteps {
  const BootSteps({
    this.ensureBinding = WidgetsFlutterBinding.ensureInitialized,
    this.migrateDataDir = migrateLegacyDataDir,
    this.openCoverCache = openCoverDiskCache,
    this.registerFonts = registerFontLicenses,
    this.registerNative = registerNativeLicenses,
    this.config = AppConfig.fromEnvironment,
    this.loadStations = loadBundledStations,
    this.openPrefs = createPrefsStore,
    this.migrateWebapp = migrateWebappData,
    this.audio = initAudio,
    this.carPlay = initCarPlay,
    this.desktop = initDesktop,
    this.telemetry = _initTelemetry,
    this.alarm = initAlarm,
    this.homeWidget = initHomeWidget,
    this.television = detectTelevision,
    this.deepLinks = initDeepLinks,
    this.revealWindow = revealWindowWhenPresented,
    this.firstFrame = _firstFrameRasterized,
    this.startApp = runApp,
    this.perfMarks = kPerfMarks,
    // A constant choice: without the flag the updater code is not referenced
    // and stays out of the build.
    this.updater = kUpdaterEnabled ? updaterOverrides : noUpdaterOverrides,
  });

  final Object Function() ensureBinding;
  final Future<void> Function() migrateDataDir;
  final Future<CoverDiskCache?> Function() openCoverCache;
  final void Function() registerFonts;
  final void Function() registerNative;
  final AppConfig Function() config;
  final Future<void> Function() loadStations;
  final Future<PrefsStore> Function() openPrefs;
  final Future<void> Function(PrefsStore store) migrateWebapp;
  final Future<PlaybackService> Function() audio;
  final Future<Object?> Function(PlaybackService playback) carPlay;
  final Future<void> Function() desktop;
  final Future<TelemetryHub> Function(AppConfig config, PrefsStore prefs)
  telemetry;
  final Future<void> Function() alarm;
  final Future<void> Function() homeWidget;
  final Future<void> Function() television;
  final Future<void> Function() deepLinks;
  final Future<void> Function() revealWindow;
  final Future<void> Function() firstFrame;
  final void Function(Widget app) startApp;
  final bool perfMarks;
  final List<Override> Function(AppConfig config) updater;

  static Future<TelemetryHub> _initTelemetry(
    AppConfig config,
    PrefsStore prefs,
  ) => initTelemetry(config: config, prefs: prefs);

  static Future<void> _firstFrameRasterized() =>
      WidgetsBinding.instance.waitUntilFirstFrameRasterized;
}

/// Overrides of a build without the desktop updater: none.
@visibleForTesting
List<Override> noUpdaterOverrides(AppConfig config) => const <Override>[];

/// Body of [main] with replaceable platform steps ([steps]).
@visibleForTesting
Future<void> runLinefm(
  List<String> args, {
  BootSteps steps = const BootSteps(),
}) async {
  // Measurement points only with --dart-define=LINEFM_PERF_MARKS=true,
  // otherwise removed.
  perfMark('main');
  steps.ensureBinding();
  // Before anything opens SharedPreferences (data folder renamed).
  await steps.migrateDataDir();
  // The cover cache folder (a platform channel call) opens in parallel to
  // the steps below; it is only needed after the first frame.
  final coverCacheReady = steps.openCoverCache();
  steps
    ..registerFonts()
    ..registerNative();
  final appConfig = steps.config();
  // The bundled station list (a few KB from the app package) loads in
  // parallel to opening storage; audio and CarPlay need it for the menu.
  final stationsReady = steps.loadStations();
  // Independent steps in parallel: opening storage and taking over web app
  // data run while audio and CarPlay start.
  final prefsReady = () async {
    final store = await steps.openPrefs();
    await steps.migrateWebapp(store);
    perfMark('prefs-ready');
    return store;
  }();
  await stationsReady;
  final playback = await steps.audio();
  perfMark('audio-ready');
  // CarPlay right after audio: a launch via CarPlay alone has a menu at once.
  await steps.carPlay(playback);
  await steps.desktop();
  perfMark('desktop-ready');
  // Links from a second program launch (Windows single instance).
  DesktopController.instance.secondInstanceArgs.listen(
    DeepLinks.dispatchFromArguments,
  );
  final prefs = await prefsReady;
  // Last valid reloaded station list (saved only with storage confirmation),
  // applied synchronously before alarms, deep links and the first frame.
  final stationsUpdater = StationsUpdater(
    url: StationsUpdater.parseUrl(appConfig.stationsUrl),
    prefs: prefs,
    appVersion: appConfig.appVersion,
  )..applyCached();
  // Chosen language for texts without a BuildContext (alarm, tray, car menu).
  appLanguageOverride = prefs.readSettings().language.code;
  CoverImage.diskCache = await coverCacheReady;
  // Trimming to a lower limit touches files; it runs next to the start
  // instead of before the first frame.
  unawaited(
    CoverImage.diskCache?.setMaxBytes(
      prefs.readSettings().coverCacheLimit.bytes,
    ),
  );
  final telemetry = await steps.telemetry(appConfig, prefs);
  telemetry.installCrashHandlers();
  perfMark('telemetry-ready');
  await Future.wait(<Future<void>>[
    steps.alarm(),
    steps.homeWidget(),
    steps.television(),
  ]);
  await steps.deepLinks();
  DeepLinks.dispatchFromArguments(args);
  perfMark('run-app');
  unawaited(steps.revealWindow());
  if (steps.perfMarks) {
    steps.firstFrame().then((_) => perfMark('first-frame')).ignore();
  }
  steps.startApp(
    ProviderScope(
      overrides: <Override>[
        ...productionOverrides(
          config: appConfig,
          prefs: prefs,
          playback: playback,
          telemetry: telemetry,
        ),
        // Desktop updater (GitHub releases of this repository only).
        ...steps.updater(appConfig),
      ],
      child: const LinefmApp(),
    ),
  );
  // Fetch the current station list only after the first frame (startup does
  // not wait for the network); without STATIONS_URL nothing happens.
  unawaited(steps.firstFrame().then((_) => stationsUpdater.refresh()));
}
