// Integration test on Windows: the real app in
// a real window, with network fakes for laut.fm (as in
// test/data/live/now_playing_repository_engine_test.dart) and without audio.
//
// Runs only in CI (workflow itest-windows.yml):
//   flutter test integration_test/windows_app_test.dart -d windows
//
// The window functions (window_manager) are the real ones; tray and
// keyboard shortcuts take part. Not checked here: dragging, docking and
// snap layouts (see the change report).
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:integration_test/integration_test.dart';
import 'package:linefm_radio/app/app.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/data/api/laut_api.dart';
import 'package:linefm_radio/data/live/now_playing_repository.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/domain/schedule_slot.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/stations_config.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/features/loader/app_loader.dart';
import 'package:linefm_radio/features/player/player_screen.dart';
import 'package:linefm_radio/features/settings/settings_screen.dart';
import 'package:linefm_radio/features/stations/station_card.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/platform/desktop/desktop_init.dart';
import 'package:linefm_radio/platform/desktop/title_bar.dart';
import 'package:linefm_radio/platform/desktop/window_caption.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tray_manager/legacy.dart' show TrayListener;
import 'package:window_manager/legacy.dart' show DragToMoveArea, WindowManager;

import '../test/support/in_memory_prefs_store.dart';
import '../test/support/service_doubles.dart';
import '../test/support/test_doubles.dart';

/// Target folder of the images (CI: `--dart-define=ITEST_OUT=...`).
const String _outDefine = String.fromEnvironment('ITEST_OUT');

final WindowManager _wm = WindowManager.instance;

/// Values available after the test: image counter, folder.
int _shotNumber = 0;
late final Directory _shotDir;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Fast frames even without input, so waiting times stay short.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  setUpAll(() async {
    // Fixed station list: the tests must not depend on the operator's
    // config/stations.yaml. Same content as test/fixtures/stations/stations_6.json.
    installBundledStations(parseStationsConfig(_stationsJson));
    final out = _outDefine.isNotEmpty
        ? _outDefine
        : (Platform.environment['ITEST_OUT'] ??
              '${Directory.systemTemp.path}${Platform.pathSeparator}'
                  'windows-itest-screens');
    _shotDir = Directory(out)..createSync(recursive: true);
    // ignore: avoid_print
    print('Image folder: ${_shotDir.path}');
    // Real desktop implementation: window (window_manager), tray, shortcuts.
    await initDesktop();
    final desktop = DesktopController.instance;
    expect(
      desktop.active,
      isTrue,
      reason: 'initDesktop() did not start the desktop implementation',
    );
    // ignore: avoid_print
    print(
      'Title bar: ${desktop.caption.style}, '
      'Tray available: ${desktop.tray.isAvailable}',
    );
  });

  // ---------------------------------------------------------------- Rapid station switching

  testWidgets('fast switching between three stations shows the title and '
      'Sender des zuletzt gewaehlten', (tester) async {
    await _setWindowSize(tester, const Size(1000, 680));
    final world = _World(settings: _settings(AppLanguage.de));
    await _pumpWorld(tester, world);
    final start = stationsCatalog.first;
    final rap = stationsCatalog[1];
    final gaming = stationsCatalog[2];
    final lofi = stationsCatalog[3];

    // Starting point: the title of the first station is in the player.
    await _pumpUntil(
      tester,
      () =>
          _inPlayer(find.text(_old(start).toUpperCase())).evaluate().isNotEmpty,
      'Titel von ${start.displayName} im Player',
    );
    await _shot(tester, '99-1-start-${start.slug}');

    // From now on all responses hang until the test releases them; the
    // repository clock keeps running for 20 minutes: the remembered titles
    // have expired and must not show up again.
    world.api.gated = true;
    world.clock.advance(const Duration(minutes: 20));

    await _tapStation(tester, rap);
    await tester.pump(const Duration(milliseconds: 40));
    await _tapStation(tester, gaming);
    await tester.pump(const Duration(milliseconds: 40));
    await _tapStation(tester, lofi);
    await _pumpFor(tester, const Duration(milliseconds: 600));

    expect(world.container.read(activeStationProvider), lofi);
    _expectPlayer(
      lofi,
      forbidden: <String>[for (final s in stationsCatalog) _old(s)],
    );
    expect(
      world.api.pending.keys,
      containsAll(<String>[
        'current:${rap.slug}',
        'current:${gaming.slug}',
        'current:${lofi.slug}',
      ]),
      reason: 'all three fetches hang (responses outstanding)',
    );
    await _shot(tester, '99-2-gewechselt-antworten-ausstehend');

    // The most recently chosen station answers first.
    world.api.release('current:${lofi.slug}', world.next(lofi));
    await _pumpUntil(
      tester,
      () =>
          _inPlayer(find.text(_new(lofi).toUpperCase())).evaluate().isNotEmpty,
      'neuer Titel von ${lofi.displayName} im Player',
    );
    await _shot(tester, '99-3-antwort-des-letzten-senders');

    // The late responses of the earlier chosen stations follow.
    world.api
      ..release('current:${gaming.slug}', world.next(gaming))
      ..release('current:${rap.slug}', world.next(rap));
    await _pumpFor(tester, const Duration(milliseconds: 800));
    _expectPlayer(
      lofi,
      title: _new(lofi),
      forbidden: <String>[_new(rap), _new(gaming)],
    );
    expect(world.container.read(activeStationProvider), lofi);
    await _shot(tester, '99-4-nach-verspaeteten-antworten');

    // Release the remaining responses (history, listeners); nothing changes.
    for (final key in world.api.pending.keys.toList()) {
      world.api.release(key, null);
    }
    await _pumpFor(tester, const Duration(milliseconds: 500));
    _expectPlayer(lofi, title: _new(lofi));

    // Back to one of the earlier stations: its own new title.
    world.api.gated = false;
    await _tapStation(tester, rap);
    await _pumpUntil(
      tester,
      () => _inPlayer(find.text(_new(rap).toUpperCase())).evaluate().isNotEmpty,
      'Titel von ${rap.displayName} nach Rueckwechsel',
    );
    _expectPlayer(rap, title: _new(rap), forbidden: <String>[_new(lofi)]);
    await _shot(tester, '99-5-rueckwechsel-${rap.slug}');

    await _disposeWorld(tester, world);
  }, timeout: const Timeout(Duration(minutes: 4)));

  // --------------------------------------------------------------- Language switch

  testWidgets('switch language de/en, rail width stays 104', (tester) async {
    expect(LinefmMetrics.railWidth, 104);
    for (final width in <double>[880, 1000]) {
      await _setWindowSize(tester, Size(width, 720));
      final world = _World(settings: _settings(AppLanguage.de));
      await _pumpWorld(tester, world);

      // Open settings via the gear in the header (not in the rail).
      final rail = find.byKey(const ValueKey<String>('shell-rail'));
      expect(rail, findsOneWidget);
      await tester.tap(find.byIcon(FontAwesomeIcons.gear.data));
      await _pumpFor(tester, const Duration(milliseconds: 600));
      await _reveal(tester, 'Sprache');
      expect(find.text('Sprache'), findsOneWidget);
      _expectRail104(tester, 'de, Fensterbreite $width');
      await _shot(tester, '101-de-${width.round()}');

      // German -> English: check the width on every frame of the switch.
      await _reveal(tester, 'English');
      await tester.tap(find.text('English'));
      final widths = <double>[];
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        widths.add(tester.getSize(rail).width);
      }
      await _reveal(tester, 'Language');
      expect(find.text('Language'), findsOneWidget);
      expect(
        find.descendant(of: rail, matching: find.text('HISTORY')),
        findsOneWidget,
      );
      expect(widths.toSet(), <double>{
        LinefmMetrics.railWidth,
      }, reason: 'width jumped during the switch: $widths');
      _expectRail104(tester, 'en, Fensterbreite $width');
      await _shot(tester, '101-en-${width.round()}');

      // And back.
      await _reveal(tester, 'Deutsch');
      await tester.tap(find.text('Deutsch'));
      await _pumpFor(tester, const Duration(milliseconds: 600));
      await _reveal(tester, 'Sprache');
      expect(find.text('Sprache'), findsOneWidget);
      _expectRail104(tester, 'de nach Rueckwechsel, Breite $width');
      expect(tester.takeException(), isNull);
      await _disposeWorld(tester, world);
    }
  }, timeout: const Timeout(Duration(minutes: 4)));

  // ---------------------------------------------------------------- Custom title bar

  testWidgets('title bar - maximize, double click, minimize, '
      'close to the tray, set size', (tester) async {
    final desktop = DesktopController.instance;
    expect(
      desktop.caption.style,
      CaptionStyle.buttons,
      reason: 'system bar could not be hidden',
    );
    // Without a tray icon, closing quits the app instead of hiding it:
    // the test would then destroy its own window.
    expect(
      desktop.tray.isAvailable,
      isTrue,
      reason: 'tray not available on the runner',
    );

    await _setWindowSize(tester, const Size(1000, 680));
    final world = _World(settings: _settings(AppLanguage.de));
    await _pumpWorld(tester, world);
    final l10n = AppLocalizations.of(tester.element(find.byType(PlayerScreen)));

    // Structure: one bar, 40 dp high, three buttons.
    expect(find.byType(DesktopTitleBar), findsOneWidget);
    expect(
      tester.getSize(find.byType(DesktopTitleBar)).height,
      TitleBarMetrics.height,
    );
    expect(find.byType(CaptionButton), findsNWidgets(3));
    expect(await _wm.isMaximized(), isFalse);
    expect(await _wm.isVisible(), isTrue);
    await _shot(tester, '87-01-normal-1000x680');

    // Set the size and reset it.
    await _setWindowSize(tester, const Size(880, 600));
    await _shot(tester, '87-02-groesse-880x600');
    await _setWindowSize(tester, const Size(1000, 680));
    final normalSize = await _wm.getSize();

    // Maximieren per Knopf.
    await tester.tap(_caption(CaptionButtonKind.maximize));
    await _waitWindow(() async => _wm.isMaximized(), 'Fenster maximiert');
    await _pumpUntil(
      tester,
      () => _caption(CaptionButtonKind.restore).evaluate().isNotEmpty,
      'Knopf wechselt auf "${l10n.windowRestore}"',
    );
    await _pumpFor(tester, const Duration(milliseconds: 500));
    await _shot(tester, '87-03-maximiert-per-knopf');

    // Restore via button: same size as before.
    await tester.tap(_caption(CaptionButtonKind.restore));
    await _waitWindow(
      () async => !await _wm.isMaximized(),
      'Fenster wiederhergestellt',
    );
    await _pumpUntil(
      tester,
      () => _caption(CaptionButtonKind.maximize).evaluate().isNotEmpty,
      'Knopf wechselt auf "${l10n.windowMaximize}"',
    );
    await _pumpFor(tester, const Duration(milliseconds: 500));
    _expectSizeClose(await _wm.getSize(), normalSize);
    await _shot(tester, '87-04-wiederhergestellt-per-knopf');

    // Double-click on the bar maximizes and restores.
    await _doubleTapTitleBar(tester);
    await _waitWindow(() async => _wm.isMaximized(), 'Doppelklick maximiert');
    await _pumpUntil(
      tester,
      () => _caption(CaptionButtonKind.restore).evaluate().isNotEmpty,
      'Knopf zeigt "${l10n.windowRestore}" nach Doppelklick',
    );
    await _pumpFor(tester, const Duration(milliseconds: 500));
    await _shot(tester, '87-05-maximiert-per-doppelklick');
    await _doubleTapTitleBar(tester);
    await _waitWindow(
      () async => !await _wm.isMaximized(),
      'Doppelklick stellt wieder her',
    );
    await _pumpUntil(
      tester,
      () => _caption(CaptionButtonKind.maximize).evaluate().isNotEmpty,
      'Knopf zeigt "${l10n.windowMaximize}" nach zweitem Doppelklick',
    );
    await _pumpFor(tester, const Duration(milliseconds: 500));
    _expectSizeClose(await _wm.getSize(), normalSize);
    await _shot(tester, '87-06-wiederhergestellt-per-doppelklick');

    // Minimize. While the window is minimized there are no
    // frames: wait only via window_manager.
    await tester.tap(_caption(CaptionButtonKind.minimize));
    await _waitWindow(() async => _wm.isMinimized(), 'Fenster minimiert');
    await _shot(tester, '87-07-minimiert', flutter: false);
    await desktop.showWindow();
    await _waitWindow(
      () async => !await _wm.isMinimized() && await _wm.isVisible(),
      'Fenster wieder da',
    );
    await _pumpFor(tester, const Duration(milliseconds: 600));
    await _shot(tester, '87-08-nach-minimieren');

    // Close: the window disappears, the app keeps running in the tray.
    expect(await _wm.isPreventClose(), isTrue);
    await tester.tap(_caption(CaptionButtonKind.close));
    await _waitWindow(() async => !await _wm.isVisible(), 'Fenster im Tray');
    await _shot(tester, '87-09-geschlossen-im-tray', flutter: false);
    expect(
      desktop.tray.isAvailable,
      isTrue,
      reason: 'tray icon missing after closing',
    );
    // Like "Show window" in the tray menu.
    await desktop.showWindow();
    await _waitWindow(() async => _wm.isVisible(), 'Fenster wieder sichtbar');
    await _pumpFor(tester, const Duration(milliseconds: 600));
    expect(find.byType(DesktopTitleBar), findsOneWidget);
    await _shot(tester, '87-10-aus-dem-tray-zurueck');

    expect(tester.takeException(), isNull);
    await _disposeWorld(tester, world);
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('keyboard - tab focus and shortcuts, mini window and back', (
    tester,
  ) async {
    final desktop = DesktopController.instance;
    await _setWindowSize(tester, const Size(1000, 680));
    final world = _World(settings: _settings(AppLanguage.de));
    await _pumpWorld(tester, world);

    // Tab moves the focus through the controls.
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(
      FocusManager.instance.primaryFocus,
      isNotNull,
      reason: 'after Tab no element has focus',
    );
    await _shot(tester, '60-01-tab-fokus');

    // Digit 2 starts the second station (single-character shortcut).
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await _pumpUntil(
      tester,
      () =>
          world.container.read(activeStationProvider).slug ==
          stationsCatalog[1].slug,
      'Sender 2 per Taste 2',
    );
    await _shot(tester, '60-02-taste-2-sender-2');

    // Mini window: 360 x 120, frameless, in the foreground by default.
    await desktop.enterMini();
    await _waitWindow(() async {
      final size = await _wm.getSize();
      return (size.width - 360).abs() <= 2 && (size.height - 120).abs() <= 2;
    }, 'Mini-Fenster 360 x 120');
    await _pumpFor(tester, const Duration(milliseconds: 600));
    expect(desktop.miniMode.value, isTrue);
    expect(await _wm.isAlwaysOnTop(), isTrue);
    await _shot(tester, '60-03-mini-fenster');

    await desktop.exitMini();
    await _waitWindow(() async {
      final size = await _wm.getSize();
      return size.width > 500 && size.height > 300;
    }, 'Normales Fenster nach Mini-Fenster');
    await _pumpFor(tester, const Duration(milliseconds: 600));
    expect(desktop.miniMode.value, isFalse);
    expect(await _wm.isAlwaysOnTop(), isFalse);
    expect(find.byType(DesktopTitleBar), findsOneWidget);
    await _shot(tester, '60-04-zurueck-aus-mini-fenster');

    expect(tester.takeException(), isNull);
    await _disposeWorld(tester, world);
  }, timeout: const Timeout(Duration(minutes: 3)));

  // Every tray menu entry calls one of these controller methods (see
  // TrayManagerTrayController.refresh); the left click is the real listener
  // callback. The native pop-up menu itself cannot be clicked from a test.
  testWidgets('tray menu actions and mini window', (tester) async {
    final desktop = DesktopController.instance;
    expect(
      desktop.tray.isAvailable,
      isTrue,
      reason: 'tray not available on the runner',
    );
    final listener = desktop.tray as TrayListener;
    await _setWindowSize(tester, const Size(1000, 680));
    final world = _World(settings: _settings(AppLanguage.en));
    await _pumpWorld(tester, world);

    // Play / Stop entry.
    expect(world.playback.state.isPlaying, isFalse);
    await desktop.togglePlayback();
    await _pumpUntil(
      tester,
      () => world.playback.state.isPlaying,
      'playback started from the tray',
    );
    await desktop.tray.refresh();
    await desktop.togglePlayback();
    await _pumpUntil(
      tester,
      () => !world.playback.state.isPlaying,
      'playback stopped from the tray',
    );

    // Stations submenu entry.
    final target = stationsCatalog[2];
    await desktop.startStation(target);
    await _pumpUntil(
      tester,
      () =>
          world.container.read(activeStationProvider) == target &&
          world.playback.state.isPlaying,
      'station ${target.slug} started from the tray',
    );
    await _shot(tester, '60-05-tray-station');

    // Always on top entry.
    expect(await _wm.isAlwaysOnTop(), isFalse);
    await desktop.toggleAlwaysOnTop();
    await _waitWindow(() async => _wm.isAlwaysOnTop(), 'always on top');
    expect(desktop.alwaysOnTop.value, isTrue);
    await desktop.toggleAlwaysOnTop();
    await _waitWindow(() async => !await _wm.isAlwaysOnTop(), 'normal layer');

    // Mini player entry: 360 x 120, then back with the left click.
    await desktop.toggleMini();
    await _waitWindow(() async {
      final size = await _wm.getSize();
      return (size.width - 360).abs() <= 2 && (size.height - 120).abs() <= 2;
    }, 'mini window 360 x 120');
    await _pumpFor(tester, const Duration(milliseconds: 600));
    expect(desktop.miniMode.value, isTrue);
    expect(world.playback.state.isPlaying, isTrue);
    await _shot(tester, '60-06-tray-mini-window');
    listener.onTrayIconMouseUp();
    await _waitWindow(() async {
      final size = await _wm.getSize();
      return size.width > 500 && size.height > 300;
    }, 'normal window after the tray click');
    await _pumpFor(tester, const Duration(milliseconds: 600));
    expect(desktop.miniMode.value, isFalse);

    // Show window entry after closing into the tray.
    await tester.tap(_caption(CaptionButtonKind.close));
    await _waitWindow(() async => !await _wm.isVisible(), 'window in the tray');
    expect(desktop.tray.isAvailable, isTrue);
    listener.onTrayIconMouseUp();
    await _waitWindow(() async => _wm.isVisible(), 'window shown by the tray');
    await _pumpFor(tester, const Duration(milliseconds: 600));
    expect(find.byType(DesktopTitleBar), findsOneWidget);
    await _shot(tester, '60-07-tray-window-shown');

    expect(tester.takeException(), isNull);
    await _disposeWorld(tester, world);
  }, timeout: const Timeout(Duration(minutes: 3)));
}

// ------------------------------------------------------------------ Welt

String _old(Station s) => 'Alt ${s.slug}';
String _new(Station s) => 'Neu ${s.slug}';

AppSettings _settings(AppLanguage language) => AppSettings(
  autoplay: false,
  marquee: false,
  loadArtwork: false,
  language: language,
);

/// laut.fm fake: responses arrive immediately or (gated) only when the test
/// releases them. Same shape as `_GatedApi` in the repository test.
class _GatedApi implements LautApi {
  final Map<String, Track?> current = <String, Track?>{};
  final Map<String, Completer<Object?>> pending =
      <String, Completer<Object?>>{};
  bool gated = false;

  Future<T> _call<T>(String key, T value) async {
    if (!gated) return value;
    final c = pending.putIfAbsent(key, Completer<Object?>.new);
    final result = await c.future;
    return result is T ? result : value;
  }

  void release(String key, Object? value) =>
      pending.remove(key)!.complete(value);

  @override
  Future<Track?> currentSong(String slug) =>
      _call('current:$slug', current[slug]);

  @override
  Future<List<Track>> lastSongs(String slug) =>
      _call('last:$slug', const <Track>[]);

  @override
  Future<int?> listeners(String slug) => _call('listeners:$slug', null);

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

/// App with live-data engine and fake API, without audio.
class _World {
  _World({required AppSettings settings}) {
    final base = DateTime.now();
    clock = FakeClock(base);
    for (final s in stationsCatalog) {
      api.current[s.slug] = Track(
        artist: 'Kuenstler ${s.slug}',
        title: _old(s),
        startedAt: base,
        endsAt: base.add(const Duration(minutes: 3)),
      );
    }
    prefs = InMemoryPrefsStore();
    prefs.writeSettings(settings).ignore();
    prefs.setStorageConsent(value: true).ignore();
    container = ProviderContainer(
      overrides: <Override>[
        prefsProvider.overrideWithValue(prefs),
        playbackServiceProvider.overrideWithValue(playback),
        ...noopServiceOverrides(playback: false),
        lautApiProvider.overrideWithValue(api),
        telemetryConsentProvider.overrideWith(_ConsentGiven.new),
        nowPlayingRepositoryProvider.overrideWith((ref) {
          final repo = LiveNowPlayingRepository(
            artwork: const NoopArtworkService(),
            api: api,
            clock: clock,
            activeStation: ref.read(activeStationProvider),
            // No timers during the test: fetches trigger only the
            // station switch.
            pollInterval: const Duration(hours: 1),
            maxEndsAtDelay: const Duration(hours: 1),
            unknownEndDelay: const Duration(hours: 1),
          );
          bindNowPlayingRepository(ref, repo);
          return repo;
        }),
      ],
    );
  }

  late final InMemoryPrefsStore prefs;
  final NoopPlaybackService playback = NoopPlaybackService();
  late final ProviderContainer container;

  final _GatedApi api = _GatedApi();
  late final FakeClock clock;
  final GlobalKey shotKey = GlobalKey();

  /// New title of a station, starting at the current time of the fake.
  Track next(Station s) => Track(
    artist: 'Kuenstler ${s.slug}',
    title: _new(s),
    startedAt: clock.now(),
    endsAt: clock.now().add(const Duration(minutes: 3)),
  );
}

_World? _current;

Future<void> _pumpWorld(WidgetTester tester, _World world) async {
  _current = world;
  loaderShownThisProcess = true;
  await tester.pumpWidget(
    RepaintBoundary(
      key: world.shotKey,
      child: UncontrolledProviderScope(
        container: world.container,
        child: const LinefmApp(),
      ),
    ),
  );
  await _pumpFor(tester, const Duration(milliseconds: 1500));
}

Future<void> _disposeWorld(WidgetTester tester, _World world) async {
  await tester.pumpWidget(const SizedBox.shrink());
  world.container.dispose();
  _current = null;
}

// ------------------------------------------------------------- Checks

Finder _inPlayer(Finder f) =>
    find.descendant(of: find.byType(PlayerScreen), matching: f);

/// Player shows station [s] and (if given) [title]; none of the
/// The [forbidden] title is in the player.
void _expectPlayer(
  Station s, {
  String? title,
  List<String> forbidden = const <String>[],
}) {
  expect(
    _inPlayer(find.text(s.displayName.toUpperCase())),
    findsWidgets,
    reason: 'Station ${s.displayName} missing in the player',
  );
  if (title != null) {
    expect(
      _inPlayer(find.text(title.toUpperCase())),
      findsWidgets,
      reason: 'Title "$title" missing in the player',
    );
  }
  for (final t in forbidden) {
    expect(
      _inPlayer(find.text(t.toUpperCase())),
      findsNothing,
      reason: 'Title "$t" must not be in the player',
    );
  }
}

void _expectRail104(WidgetTester tester, String context) {
  final rail = find.byKey(const ValueKey<String>('shell-rail'));
  expect(
    tester.getSize(rail).width,
    LinefmMetrics.railWidth,
    reason: 'Rail-Box ($context)',
  );
  expect(
    tester.getSize(find.byType(NavigationRail)).width,
    LinefmMetrics.railWidth,
    reason: 'NavigationRail ($context)',
  );
}

void _expectSizeClose(Size actual, Size expected, {double tolerance = 2}) {
  expect(
    (actual.width - expected.width).abs() <= tolerance &&
        (actual.height - expected.height).abs() <= tolerance,
    isTrue,
    reason: 'Window size $actual instead of $expected',
  );
}

Finder _caption(CaptionButtonKind kind) => find.byWidgetPredicate(
  (w) => w is CaptionButton && w.kind == kind,
  description: 'CaptionButton(${kind.name})',
);

/// Scrolls the settings until the text [label] is built and visible.
///
/// Already built entries (also above the viewport, for example after a
/// language switch made the rows above shorter) are scrolled into view
/// directly; otherwise the list is dragged towards its end until the entry
/// appears.
Future<void> _reveal(WidgetTester tester, String label) async {
  final built = find.text(label, skipOffstage: false);
  if (built.evaluate().isEmpty) {
    final scrollable = find
        .descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(built, 120, scrollable: scrollable);
  }
  await Scrollable.ensureVisible(tester.element(built), alignment: 0.5);
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _tapStation(WidgetTester tester, Station s) async {
  final card = find.byWidgetPredicate(
    (w) => w is StationCard && w.station.slug == s.slug,
    description: 'Senderkarte ${s.slug}',
  );
  expect(card, findsOneWidget);
  // Scroll to the middle: at the edge the header covers the card.
  await Scrollable.ensureVisible(tester.element(card), alignment: 0.5);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(card);
}

Future<void> _doubleTapTitleBar(WidgetTester tester) async {
  final area = find.descendant(
    of: find.byType(DesktopTitleBar),
    matching: find.byType(DragToMoveArea),
  );
  expect(area, findsOneWidget);
  // Middle of the drag area: empty, the wordmark is on the left.
  final center = tester.getCenter(area);
  await tester.tapAt(center);
  await tester.pump(const Duration(milliseconds: 60));
  await tester.tapAt(center);
  await tester.pump(const Duration(milliseconds: 100));
}

// ---------------------------------------------------------------- Warten

/// Pump real time (live binding: `pump(duration)` really waits).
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
    if (DateTime.now().isAfter(end)) {
      fail('Timeout while waiting for: $what');
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Waits for a window state without needing frames (when minimized or
/// hidden there are none).
Future<void> _waitWindow(
  Future<bool> Function() condition,
  String what, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final end = DateTime.now().add(timeout);
  while (!await condition()) {
    if (DateTime.now().isAfter(end)) {
      fail('Timeout while waiting for: $what');
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

/// Set the window size and wait until the app has it as its view.
Future<void> _setWindowSize(WidgetTester tester, Size size) async {
  if (await _wm.isMaximized()) await _wm.unmaximize();
  await _wm.setSize(size);
  Size now = await _wm.getSize();
  final until = DateTime.now().add(const Duration(seconds: 5));
  while ((now.width - size.width).abs() > 2 ||
      (now.height - size.height).abs() > 2) {
    if (DateTime.now().isAfter(until)) {
      fail('Window size $size not reached, currently $now');
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
    now = await _wm.getSize();
  }
  final view = tester.view;
  final end = DateTime.now().add(const Duration(seconds: 10));
  // The view is smaller than the window by the invisible frame.
  while ((view.physicalSize.width / view.devicePixelRatio - size.width).abs() >
      40) {
    if (DateTime.now().isAfter(end)) {
      fail(
        'View ${view.physicalSize / view.devicePixelRatio} does not match '
        'the window size $size',
      );
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(milliseconds: 100));
}

// ---------------------------------------------------------------- Bilder

/// Image of the Flutter view (`NN-name.png`) and, where possible, of the
/// whole screen including the window frame (`NN-name-bildschirm.png`).
Future<void> _shot(
  WidgetTester tester,
  String name, {
  bool flutter = true,
}) async {
  final id = '${(++_shotNumber).toString().padLeft(2, '0')}-$name';
  if (flutter) {
    await tester.pump(const Duration(milliseconds: 100));
    final context = _current?.shotKey.currentContext;
    expect(context, isNotNull, reason: 'screen capture: view missing');
    final boundary = context!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    expect(data, isNotNull);
    File('${_shotDir.path}${Platform.pathSeparator}$id.png')
        .writeAsBytesSync(data!.buffer.asUint8List());
    image.dispose();
  }
  await _desktopShot(
    '${_shotDir.path}${Platform.pathSeparator}$id-bildschirm.png',
  );
}

/// Screen capture with Windows PowerShell; if it fails, this is only
/// reported (the Flutter images remain the evidence).
Future<void> _desktopShot(String path) async {
  try {
    final script = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}linefm_itest_shot.ps1',
    );
    script.writeAsStringSync(r'''
param([string]$Out)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$b = [System.Windows.Forms.SystemInformation]::VirtualScreen
$bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($b.Left, $b.Top, 0, 0, $bmp.Size)
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose()
$bmp.Dispose()
''');
    final result = await Process.run('powershell', <String>[
      '-NoProfile',
      '-NonInteractive',
      '-ExecutionPolicy',
      'Bypass',
      '-File',
      script.path,
      path,
    ]).timeout(const Duration(seconds: 30));
    if (result.exitCode != 0) {
      // ignore: avoid_print
      print(
        'Screen capture failed (${result.exitCode}): '
        '${result.stderr}',
      );
    }
  } on Object catch (e) {
    // ignore: avoid_print
    print('Screen capture not possible: $e');
  }
}

const String _stationsJson =
    r'''{"hinweis": "Senderliste der App. Anleitung: docs/MANAGING-STATIONS.md", "schemaVersion": 1, "sender": [{"kuerzel": "linefm", "name": "LineFM +MAIN", "farbe": "#4B4B7D", "logo": "https://cdn.linefm.de/images/icons/main.png", "logoDatei": "assets/images/stations/main.png"}, {"kuerzel": "linefmrap", "name": "LineFM +RAP", "farbe": "#FF0084", "logo": "https://cdn.linefm.de/images/icons/rap.png", "logoDatei": "assets/images/stations/rap.png"}, {"kuerzel": "linefmgaming", "name": "LineFM +GAMING", "farbe": "#4BBD71", "logo": "https://cdn.linefm.de/images/icons/gaming.png", "logoDatei": "assets/images/stations/gaming.png"}, {"kuerzel": "linefmlofi", "name": "LineFM +LOFI", "farbe": "#546E7A", "logo": "https://cdn.linefm.de/images/icons/lofi.png", "logoDatei": "assets/images/stations/lofi.png"}, {"kuerzel": "radio3fm", "name": "Radio3FM", "farbe": "#177D29", "logo": "https://cdn.linefm.de/images/icons/radio3fm.png", "logoDatei": "assets/images/stations/radio3fm.png"}, {"kuerzel": "fobfm", "name": "FobFM", "farbe": "#04FFF7", "logo": "https://cdn.linefm.de/images/icons/fobfm.png", "logoDatei": "assets/images/stations/fobfm.png"}]}''';
