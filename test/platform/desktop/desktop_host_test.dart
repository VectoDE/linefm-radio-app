import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/app_settings.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/platform/desktop/desktop_host.dart';
import 'package:linefm_radio/platform/desktop/tray.dart';
import 'package:linefm_radio/platform/desktop/window.dart';
import 'package:linefm_radio/platform/desktop/window_caption.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_host.dart';
import 'title_bar_helpers.dart';

class _CountingTray implements TrayController {
  int refreshes = 0;

  @override
  Future<void> init() async {}

  @override
  bool get isAvailable => true;

  @override
  Future<void> setTooltip(String text) async {}

  @override
  Future<void> refresh() async => refreshes++;

  @override
  Future<void> dispose() async {}
}

void main() {
  final desktop = DesktopController.instance;
  late _CountingTray tray;

  setUp(() {
    tray = _CountingTray();
    desktop
      ..caption = NoopWindowCaptionControls()
      ..window = FakeWindow()
      ..tray = tray
      ..active = true;
  });

  tearDown(() {
    desktop
      ..window = const NoopDesktopWindow()
      ..tray = const NoopTrayController()
      ..active = false
      ..miniMode.value = false;
  });

  testWidgets('tray and shortcuts drive the app through the providers', (
    tester,
  ) async {
    useSize(tester, 1280, 720);
    final host = AppHost(settings: noAutoplay);
    await pumpApp(tester, host);
    final actions = desktop.actions!;
    expect(actions, isA<ProviderDesktopActions>());

    expect(actions.activeStation, host.active);
    expect(actions.isPlaying, isFalse);
    expect(actions.currentTrack, trackMain);
    expect(actions.volume, host.playback.state.volume);

    // Not playing: stepping only selects.
    final first = host.active;
    final index = stationsCatalog.indexOf(first);
    await actions.stepStation(1);
    expect(host.active, stationsCatalog[(index + 1) % stationsCatalog.length]);
    expect(actions.isPlaying, isFalse);
    await actions.stepStation(-1);
    expect(host.active, first);

    // Playing: stepping starts the next station.
    await actions.togglePlayback();
    expect(actions.isPlaying, isTrue);
    await actions.stepStation(1);
    expect(host.playback.state.station, host.active);
    expect(host.active, isNot(first));

    await actions.startStation(first);
    expect(host.playback.state.station, first);

    await actions.changeVolume(-0.2);
    expect(host.playback.state.volume, closeTo(0.8, 1e-9));
    await actions.changeVolume(-5);
    expect(host.playback.state.volume, 0.1);
    await actions.changeVolume(5);
    expect(host.playback.state.volume, 1.0);
    await settleApp(tester);
    await disposeApp(tester, host);
    expect(desktop.actions, isNull);
  });

  testWidgets('a station outside the list steps from the start', (
    tester,
  ) async {
    useSize(tester, 1280, 720);
    final host = AppHost(settings: noAutoplay);
    await pumpApp(tester, host);
    host.container
        .read(activeStationProvider.notifier)
        .select(
          const Station(
            slug: 'gone',
            displayName: 'Gone',
            color: Color(0xFF000000),
            logoUrl: 'https://example.invalid/gone.png',
          ),
        );
    await desktop.actions!.stepStation(1);
    expect(host.active, stationsCatalog[1 % stationsCatalog.length]);
    await settleApp(tester);
    await disposeApp(tester, host);
  });

  testWidgets('language and station changes refresh the tray', (tester) async {
    useSize(tester, 1280, 720);
    final host = AppHost(settings: noAutoplay);
    await pumpApp(tester, host);
    final before = tray.refreshes;
    host.container
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(language: AppLanguage.en));
    await tester.pump();
    expect(tray.refreshes, greaterThan(before));
    final afterLanguage = tray.refreshes;
    host.container
        .read(activeStationProvider.notifier)
        .select(otherThan(host.active));
    await tester.pump();
    expect(tray.refreshes, greaterThan(afterLanguage));
    await settleApp(tester);
    await disposeApp(tester, host);
  });

  testWidgets('inactive desktop: the child passes through unchanged', (
    tester,
  ) async {
    desktop.active = false;
    useSize(tester, 1280, 720);
    final host = AppHost(settings: noAutoplay);
    await pumpApp(tester, host);
    expect(desktop.actions, isNull);
    expect(find.byType(ListenableBuilder), findsWidgets);
    await disposeApp(tester, host);
  });
}
