import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:http/http.dart' as http;
import 'package:linefm_radio/app/app.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/core/perf/perf_marks.dart';
import 'package:linefm_radio/core/update/update_service.dart';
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
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/audio/audio_backend.dart';
import 'package:linefm_radio/services/telemetry/telemetry_hub.dart';
import 'package:linefm_radio/services/widgets/home_widget_sync.dart';
import 'package:linefm_radio/ui/theme/font_licenses.dart';
import 'package:linefm_radio/ui/theme/native_licenses.dart';
import 'package:linefm_radio/ui/widgets/cover_image.dart';

/// Bootstrap, unabhaengige Schritte parallel:
/// Bindings, Schrift-Lizenzen, Konfiguration, Senderliste, Audio, CarPlay,
/// Desktop, Speicher, Telemetrie (samt Absturz-Handlern), Wecker, Widget,
/// Deep Links, runApp mit den echten Diensten. Die Senderliste aus dem Netz
/// kommt erst nach dem ersten Bild und haelt den Start nicht auf.
///
/// [args]: Startargumente unter Windows und Linux, z. B.
/// `linefm://play?station=linefmrap` (Protokoll-Aktivierung, Startmenue).
Future<void> main(List<String> args) async {
  // Messpunkte nur mit --dart-define=LINEFM_PERF_MARKS=true, sonst entfernt.
  perfMark('main');
  WidgetsFlutterBinding.ensureInitialized();
  // Before anything opens SharedPreferences (data folder renamed).
  await migrateLegacyDataDir();
  CoverImage.diskCache = await openCoverDiskCache();
  registerFontLicenses();
  registerNativeLicenses();
  final appConfig = AppConfig.fromEnvironment();
  // Mitgelieferte Senderliste (wenige KB aus dem App-Paket) laeuft parallel
  // zum Oeffnen des Speichers; Audio und CarPlay brauchen sie fuers Menue.
  final stationsReady = loadBundledStations();
  // Unabhaengige Schritte parallel: Speicher oeffnen und Web-App-
  // Daten uebernehmen laeuft, waehrend Audio und CarPlay starten.
  final prefsReady = () async {
    final store = await createPrefsStore();
    await migrateWebappData(store);
    perfMark('prefs-ready');
    return store;
  }();
  await stationsReady;
  final playback = await initAudio();
  perfMark('audio-ready');
  // CarPlay direkt nach dem Audio: Start nur ueber CarPlay hat sofort Menue.
  await initCarPlay(playback);
  await initDesktop();
  perfMark('desktop-ready');
  // Links eines zweiten Programmstarts (Windows-Single-Instance).
  DesktopController.instance.secondInstanceArgs.listen(
    DeepLinks.dispatchFromArguments,
  );
  final prefs = await prefsReady;
  // Zuletzt gueltig nachgeladene Senderliste (nur mit Speicher-Bestaetigung
  // gespeichert), synchron vor Wecker, Deep Links und erstem Bild.
  final stationsUpdater = StationsUpdater(
    url: StationsUpdater.parseUrl(appConfig.stationsUrl),
    prefs: prefs,
    appVersion: appConfig.appVersion,
  )..applyCached();
  // Gewaehlte Sprache fuer Texte ohne BuildContext (Wecker, Tray, Auto-Menue).
  appLanguageOverride = prefs.readSettings().language.code;
  await CoverImage.diskCache?.setMaxBytes(
    prefs.readSettings().coverCacheLimit.bytes,
  );
  final telemetry = await initTelemetry(config: appConfig, prefs: prefs);
  telemetry.installCrashHandlers();
  perfMark('telemetry-ready');
  await Future.wait(<Future<void>>[initAlarm(), initHomeWidget()]);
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
        // Desktop updater (GitHub releases of this repository only). Store
        // builds compile with UPDATER_ENABLED=false: no client, no request.
        if (appConfig.updaterEnabled)
          updateServiceProvider.overrideWith((ref) {
            final client = http.Client();
            ref.onDispose(client.close);
            return UpdateService(client);
          }),
      ],
      child: const LinefmApp(),
    ),
  );
  // Aktuelle Senderliste erst nach dem ersten Bild holen (der Start
  // wartet nicht aufs Netz); ohne STATIONS_URL passiert nichts.
  unawaited(
    WidgetsBinding.instance.waitUntilFirstFrameRasterized.then(
      (_) => stationsUpdater.refresh(),
    ),
  );
}
