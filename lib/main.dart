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
Future<void> main(List<String> args) async {
  // Measurement points only with --dart-define=LINEFM_PERF_MARKS=true,
  // otherwise removed.
  perfMark('main');
  WidgetsFlutterBinding.ensureInitialized();
  // Before anything opens SharedPreferences (data folder renamed).
  await migrateLegacyDataDir();
  // The cover cache folder (a platform channel call) opens in parallel to
  // the steps below; it is only needed after the first frame.
  final coverCacheReady = openCoverDiskCache();
  registerFontLicenses();
  registerNativeLicenses();
  final appConfig = AppConfig.fromEnvironment();
  // The bundled station list (a few KB from the app package) loads in
  // parallel to opening storage; audio and CarPlay need it for the menu.
  final stationsReady = loadBundledStations();
  // Independent steps in parallel: opening storage and taking over web app
  // data run while audio and CarPlay start.
  final prefsReady = () async {
    final store = await createPrefsStore();
    await migrateWebappData(store);
    perfMark('prefs-ready');
    return store;
  }();
  await stationsReady;
  final playback = await initAudio();
  perfMark('audio-ready');
  // CarPlay right after audio: a launch via CarPlay alone has a menu at once.
  await initCarPlay(playback);
  await initDesktop();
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
  final telemetry = await initTelemetry(config: appConfig, prefs: prefs);
  telemetry.installCrashHandlers();
  perfMark('telemetry-ready');
  await Future.wait(<Future<void>>[
    initAlarm(),
    initHomeWidget(),
    detectTelevision(),
  ]);
  await initDeepLinks();
  DeepLinks.dispatchFromArguments(args);
  perfMark('run-app');
  unawaited(revealWindowWhenPresented());
  if (kPerfMarks) {
    WidgetsBinding.instance.waitUntilFirstFrameRasterized
        .then((_) => perfMark('first-frame'))
        .ignore();
  }
  runApp(
    ProviderScope(
      overrides: <Override>[
        ...productionOverrides(
          config: appConfig,
          prefs: prefs,
          playback: playback,
          telemetry: telemetry,
        ),
        // Desktop updater (GitHub releases of this repository only). The
        // constant keeps the updater code out of builds without the flag.
        if (kUpdaterEnabled) ...updaterOverrides(appConfig),
      ],
      child: const LinefmApp(),
    ),
  );
  // Fetch the current station list only after the first frame (startup does
  // not wait for the network); without STATIONS_URL nothing happens.
  unawaited(
    WidgetsBinding.instance.waitUntilFirstFrameRasterized.then(
      (_) => stationsUpdater.refresh(),
    ),
  );
}
