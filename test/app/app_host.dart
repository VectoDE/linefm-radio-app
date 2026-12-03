import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/app.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/data/live/now_playing_repository.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/domain/history_entry.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/features/loader/app_loader.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/services/telemetry/telemetry.dart';
import 'package:linefm_radio/services/telemetry/telemetry_hub.dart';
import 'package:material_ui/material_ui.dart';

import '../support/in_memory_prefs_store.dart';
import '../support/service_doubles.dart';
import '../support/test_doubles.dart';

const Track trackMain = Track(artist: 'James Hype', title: "I Was Lovin' You");
const Track trackRap = Track(
  artist: 'Kontra K',
  title: 'Erfolg ist kein Glück',
);

/// Collects telemetry events as text (`play {station: linefm}`).
class RecordingSink implements AnalyticsSink {
  final List<String> events = <String>[];

  List<String> get names =>
      events.map((e) => e.split(' ').first).toList(growable: false);

  @override
  Future<void> init() async {}

  @override
  Future<void> screen(String name) async => events.add('screen:$name');

  @override
  Future<void> event(
    String name, [
    Map<String, Object> props = const {},
  ]) async {
    events.add(props.isEmpty ? name : '$name $props');
  }

  @override
  Future<void> setEnabled({required bool enabled}) async {}
}

/// Live data without network and with a controllable online state.
class TestRepository extends FakeNowPlayingRepository {
  TestRepository({this.online = true})
    : super(
        tracks: const <String, Track>{
          'linefm': trackMain,
          'linefmrap': trackRap,
        },
        history: const <HistoryEntry>[
          HistoryEntry(track: trackMain, isLive: true),
        ],
        listeners: 42,
      );

  final bool online;
  final List<String> calls = <String>[];

  @override
  Stream<bool> watchOnline() => Stream<bool>.value(online);

  @override
  void setActiveStation(Station station) => calls.add('active:${station.slug}');

  @override
  void setForeground({required bool value}) => calls.add('foreground:$value');

  @override
  void setPlaying({required bool value}) => calls.add('playing:$value');
}

/// Complete app with stubs (no network, no audio).
class AppHost {
  AppHost({
    InMemoryPrefsStore? prefs,
    AppSettings? settings,
    this.repository,
    this.extra = const <Override>[],
    this.platform,
    this.nowPlaying,
    this.alarm,
    NoopPlaybackService? playback,
    bool storageConfirmed = true,
  }) : prefs = prefs ?? InMemoryPrefsStore(),
       playback = playback ?? NoopPlaybackService() {
    if (settings != null) this.prefs.writeSettings(settings).ignore();
    // Storage notice acknowledged: app and desktop would show a popup otherwise.
    if (storageConfirmed) this.prefs.setStorageConsent(value: true).ignore();
  }

  final InMemoryPrefsStore prefs;
  final NoopPlaybackService playback;
  final RecordingSink sink = RecordingSink();
  TestRepository? repository;
  final List<Override> extra;
  final PlatformInfo? platform;

  /// Replaces the silent alarm coordinator.
  final AlarmCoordinator? alarm;

  /// Replaces the stub repository (screenshot capture uses the demo data).
  final NowPlayingRepository Function(Ref ref)? nowPlaying;

  late final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      ...noopServiceOverrides(playback: false, alarm: alarm == null),
      if (alarm != null) alarmCoordinatorProvider.overrideWithValue(alarm!),
      prefsProvider.overrideWithValue(prefs),
      playbackServiceProvider.overrideWithValue(playback),
      nowPlayingRepositoryProvider.overrideWith(
        nowPlaying ??
            (ref) {
              final repo = repository ??= TestRepository();
              bindNowPlayingRepository(ref, repo);
              return repo;
            },
      ),
      telemetryProvider.overrideWithValue(
        TelemetryHub(
          config: const AppConfig(
            umamiUrl: 'https://u.example',
            umamiWebsiteId: 'x',
          ),
          analytics: <AnalyticsSink>[sink],
          consent: true,
        ),
      ),
      // Consent already given: no dialog in the test.
      telemetryConsentProvider.overrideWith(_ConsentGiven.new),
      if (platform != null) platformInfoProvider.overrideWithValue(platform!),
      ...extra,
    ],
  );

  Widget app({Uri? launchUri}) => UncontrolledProviderScope(
    container: container,
    child: LinefmApp(launchUri: launchUri),
  );

  Station get active => container.read(activeStationProvider);
}

class _ConsentGiven extends TelemetryConsentNotifier {
  @override
  bool? build() => true;
}

/// Window size in logical pixels.
void useSize(WidgetTester tester, double width, double height) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Starts the app without a loading screen and waits for the first data.
Future<void> pumpApp(WidgetTester tester, AppHost host, {Uri? uri}) async {
  loaderShownThisProcess = true;
  // German unless specified (the test environment reports en_US).
  await tester.pumpWidget(
    host.app(launchUri: uri ?? Uri.parse('https://app.linefm.de/?lang=de')),
  );
  await settleApp(tester);
}

/// Like `pumpAndSettle`, without waiting for endless animations (marquee).
Future<void> settleApp(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

/// Tears the app down so timers and subscriptions end.
Future<void> disposeApp(WidgetTester tester, AppHost host) async {
  await tester.pumpWidget(const SizedBox.shrink());
  host.container.dispose();
}

/// First station that is not [s].
Station otherThan(Station s) => stationsCatalog.firstWhere((x) => x != s);
