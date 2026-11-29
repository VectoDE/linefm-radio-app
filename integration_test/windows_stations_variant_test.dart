// Windows integration test: the station list in config/stations.yaml decides
// what the built app shows.
//
// The CI job "Stations variant" first copies test/fixtures/stations/
// stations_variant.yaml over config/stations.yaml in its own workspace
// (tool/ci/apply_station_variant.sh): "fobfm" removed, "teststation" added.
// This test does NOT install a fixed list. It loads the list the way main()
// does, from the asset bundle of the app that was built for this test, and
// proves that the station list on screen follows the file. Removed stations
// that are still stored (favorite, alarm, deep link) must not cause an error.
//
// Run (only meaningful with the variant applied):
//   bash tool/ci/apply_station_variant.sh
//   flutter test integration_test/windows_stations_variant_test.dart -d windows
// Images go to --dart-define=ITEST_OUT=<folder>.
// ignore_for_file: deprecated_member_use

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:linefm_radio/app/app.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/data/api/laut_api.dart';
import 'package:linefm_radio/data/config/stations_source.dart';
import 'package:linefm_radio/domain/alarm/alarm_rule.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/domain/schedule_slot.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/features/loader/app_loader.dart';
import 'package:linefm_radio/features/stations/station_card.dart';
import 'package:linefm_radio/platform/deep_links.dart';
import 'package:linefm_radio/platform/desktop/desktop_init.dart';

import '../test/support/in_memory_prefs_store.dart';
import '../test/support/service_doubles.dart';

const String _outDefine = String.fromEnvironment('ITEST_OUT');

/// Order of the variant file, see test/fixtures/stations/stations_variant.yaml.
const List<String> _expectedSlugs = <String>[
  'linefm',
  'linefmrap',
  'linefmgaming',
  'linefmlofi',
  'radio3fm',
  'teststation',
];
const String _addedSlug = 'teststation';
const String _addedName = 'Variant Test FM';
const String _removedSlug = 'fobfm';

late final Directory _shotDir;
int _shotNumber = 0;
final GlobalKey _shotKey = GlobalKey();

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  setUpAll(() async {
    final out = _outDefine.isNotEmpty
        ? _outDefine
        : '${Directory.systemTemp.path}${Platform.pathSeparator}'
              'windows-stations-variant';
    _shotDir = Directory(out)..createSync(recursive: true);
    // ignore: avoid_print
    print('Screenshot folder: ${_shotDir.path}');
    await initDesktop();
    // The real start path: the list comes from the bundled asset only.
    await loadBundledStations();
  });

  test('bundled asset and catalog follow the variant file', () async {
    final asset = await rootBundle.loadString(stationsAssetPath, cache: false);
    expect(asset, contains('kuerzel: $_addedSlug'));
    expect(asset, isNot(contains('kuerzel: $_removedSlug')));

    expect(
      stationsCatalog.map((s) => s.slug).toList(),
      _expectedSlugs,
      reason: 'count and order of the built list',
    );
    expect(stationsCatalog, hasLength(6));
    expect(stationBySlug(_removedSlug), isNull);
    final added = stationBySlug(_addedSlug);
    expect(added, isNotNull);
    expect(added!.displayName, _addedName);
    expect(added.color.toARGB32(), 0xFF7B3FE4);
    expect(added.logoAsset, isNull, reason: 'the test station has no logo');
    // ignore: avoid_print
    print('Catalog: ${stationsCatalog.map((s) => s.slug).join(', ')}');
  });

  testWidgets('station list shows the added station and no card for the '
      'removed one', (tester) async {
    final prefs = InMemoryPrefsStore();
    await prefs.writeSettings(
      const AppSettings(autoplay: false, marquee: false, loadArtwork: false),
    );
    await prefs.setStorageConsent(value: true);
    // Stored data that refers to the removed station.
    await prefs.writeFavoriteStations(<String>{_removedSlug, _addedSlug});
    await prefs.writeAlarms(<AlarmRule>[
      const AlarmRule(
        id: 'variant-alarm',
        hour: 7,
        minute: 30,
        stationSlug: _removedSlug,
      ),
    ]);
    await prefs.writeLastStation(_removedSlug);
    final container = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        playbackServiceProvider.overrideWithValue(NoopPlaybackService()),
        ...noopServiceOverrides(playback: false),
        lautApiProvider.overrideWithValue(_IdleApi()),
        telemetryConsentProvider.overrideWith(_ConsentGiven.new),
      ],
    );
    addTearDown(container.dispose);

    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);

    loaderShownThisProcess = true;
    await tester.pumpWidget(
      RepaintBoundary(
        key: _shotKey,
        child: UncontrolledProviderScope(
          container: container,
          child: const LinefmApp(),
        ),
      ),
    );
    await _pumpFor(tester, const Duration(seconds: 2));

    // One card per station of the variant, none for the removed one.
    await _pumpUntil(
      tester,
      () => _slugsOnScreen().contains(_addedSlug),
      'card of $_addedSlug',
    );
    final onScreen = _slugsOnScreen();
    expect(
      onScreen.toSet(),
      _expectedSlugs.toSet(),
      reason: 'cards on screen (a favorite may show a second card)',
    );
    expect(onScreen, isNot(contains(_removedSlug)));
    expect(find.text(_addedName), findsWidgets);
    expect(find.text('FobFM'), findsNothing);
    await _shot(tester, 'stations-variant-list');

    // The stored alarm of the removed station falls back to the first station.
    expect(alarmStationFor(_removedSlug).slug, _expectedSlugs.first);
    // A stored last station that no longer exists is not in the list.
    expect(stationBySlug(prefs.readLastStation() ?? ''), isNull);

    // Deep link to the removed station: a notice, no playback.
    final played = <Uri>[];
    final unavailable = <String>[];
    final a = DeepLinks.stream.listen(played.add);
    final b = DeepLinks.unavailable.listen(unavailable.add);
    DeepLinks.dispatch(Uri.parse('linefm://play?station=$_removedSlug'));
    await _pumpFor(tester, const Duration(milliseconds: 600));
    await _shot(tester, 'stations-variant-deep-link-removed');
    await a.cancel();
    await b.cancel();
    expect(played, isEmpty);
    expect(unavailable, <String>[_removedSlug]);

    // Deep link to the added station is accepted.
    final accepted = <Uri>[];
    final c = DeepLinks.stream.listen(accepted.add);
    DeepLinks.dispatch(Uri.parse('linefm://play?station=$_addedSlug'));
    await _pumpFor(tester, const Duration(milliseconds: 300));
    await c.cancel();
    expect(accepted, hasLength(1));

    expect(
      errors.map((e) => e.exceptionAsString()).toList(),
      isEmpty,
      reason: 'no framework error with stored data of the removed station',
    );
  });
}

List<String> _slugsOnScreen() => <String>[
  for (final e in find.byType(StationCard).evaluate())
    (e.widget as StationCard).station.slug,
];

/// laut.fm fake without data: the list itself is under test.
class _IdleApi implements LautApi {
  @override
  Future<Track?> currentSong(String slug) async => null;

  @override
  Future<List<Track>> lastSongs(String slug) async => const <Track>[];

  @override
  Future<int?> listeners(String slug) async => null;

  @override
  Future<List<ScheduleSlot>> schedule(String slug) async =>
      const <ScheduleSlot>[];

  @override
  Future<String?> streamUrl(String slug) async => null;
}

class _ConsentGiven extends TelemetryConsentNotifier {
  @override
  bool? build() => true;
}

Future<void> _pumpFor(WidgetTester tester, Duration duration) async {
  final end = DateTime.now().add(duration);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition,
  String what, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(end)) fail('Timeout while waiting for: $what');
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 100));
  final context = _shotKey.currentContext;
  expect(context, isNotNull, reason: 'screenshot: view missing');
  final boundary = context!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  expect(data, isNotNull);
  final id = '${(++_shotNumber).toString().padLeft(2, '0')}-$name';
  File('${_shotDir.path}${Platform.pathSeparator}$id.png')
      .writeAsBytesSync(data!.buffer.asUint8List());
  image.dispose();
}
