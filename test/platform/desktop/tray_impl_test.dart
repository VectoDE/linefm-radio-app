// The legacy tray_manager API is the one the app builds on.
// ignore_for_file: deprecated_member_use

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/platform/desktop/desktop_strings.dart';
import 'package:linefm_radio/platform/desktop/tray.dart';
import 'package:linefm_radio/platform/desktop/tray_impl.dart';
import 'package:linefm_radio/platform/desktop/window.dart';
import 'package:tray_manager/legacy.dart';

import 'native_fakes.dart';
import 'title_bar_helpers.dart';

class _Actions implements DesktopActions {
  final List<String> calls = <String>[];
  bool playing = false;
  Track? track;
  Station station = stationsCatalog.first;

  @override
  bool get isPlaying => playing;

  @override
  Station get activeStation => station;

  @override
  Track? get currentTrack => track;

  @override
  double get volume => 0.5;

  @override
  Future<void> togglePlayback() async => calls.add('toggle');

  @override
  Future<void> startStation(Station station) async =>
      calls.add('start:${station.slug}');

  @override
  Future<void> stepStation(int delta) async {}

  @override
  Future<void> changeVolume(double delta) async {}
}

class _Tray extends NoopTrayController {
  bool disposed = false;

  @override
  Future<void> dispose() async => disposed = true;
}

List<MenuItem> _items(FakeTrayManager tray) => tray.menu!.items!;

MenuItem _byLabel(List<MenuItem> items, String label) =>
    items.firstWhere((i) => i.label == label);

void main() {
  final desktop = DesktopController.instance;
  final strings = DesktopStrings.system();
  final l10n = strings.l10n;
  late FakeTrayManager tray;
  late FakeWindow window;

  setUp(() {
    tray = FakeTrayManager();
    window = FakeWindow();
    desktop
      ..window = window
      ..tray = const NoopTrayController()
      ..miniMode.value = false
      ..alwaysOnTop.value = false
      ..bindActions(null);
  });

  test('unsupported system: no icon, nothing happens', () async {
    tray.supported = false;
    final controller = TrayManagerTrayController(desktop, trayManager: tray);
    await controller.init();
    expect(controller.isAvailable, isFalse);
    await controller.refresh();
    await controller.setTooltip('x');
    expect(tray.calls, isEmpty);
  });

  test('failing icon leaves the tray unavailable', () async {
    tray.failing.add('setIcon');
    final controller = TrayManagerTrayController(desktop, trayManager: tray);
    await controller.init();
    expect(controller.isAvailable, isFalse);
  });

  test('menu without bound actions disables playback entries', () async {
    final controller = TrayManagerTrayController(desktop, trayManager: tray);
    await controller.init();
    expect(controller.isAvailable, isTrue);
    expect(tray.listeners, <Object>[controller]);
    final items = _items(tray);
    expect(items.first.label, l10n.appTitle);
    expect(items.first.disabled, isTrue);
    final play = _byLabel(items, l10n.trayPlay);
    expect(play.disabled, isTrue);
    final stations = _byLabel(items, l10n.trayStations).submenu!.items!;
    expect(stations, hasLength(stationsCatalog.length));
    expect(stations.every((s) => s.disabled), isTrue);
    expect(tray.tooltip, l10n.appTitle);

    // Same state: the menu is not rebuilt.
    tray.calls.clear();
    await controller.refresh();
    expect(tray.calls, isEmpty);
  });

  test('menu reflects the playing state and runs the actions', () async {
    final actions = _Actions()
      ..playing = true
      ..track = const Track(artist: 'Artist', title: 'Song');
    desktop.bindActions(actions);
    final controller = TrayManagerTrayController(desktop, trayManager: tray);
    await controller.init();
    final items = _items(tray);
    expect(items.first.label, 'Artist - Song');
    expect(tray.tooltip, '${l10n.appTitle}: Artist - Song');

    final stop = _byLabel(items, l10n.trayStop);
    expect(stop.disabled, isFalse);
    stop.onClick!(stop);

    final stations = _byLabel(items, l10n.trayStations).submenu!.items!;
    expect(stations.first.checked, isTrue);
    expect(stations.skip(1).every((s) => s.checked == false), isTrue);
    stations.last.onClick!(stations.last);

    final mini = _byLabel(items, l10n.trayMiniPlayer);
    expect(mini.checked, isFalse);
    mini.onClick!(mini);
    await Future<void>.delayed(Duration.zero);
    expect(desktop.miniMode.value, isTrue);
    expect(window.calls, contains('enterMini'));

    // Show window while in the mini window leaves it.
    final show = _byLabel(items, l10n.trayShowWindow);
    show.onClick!(show);
    await Future<void>.delayed(Duration.zero);
    expect(desktop.miniMode.value, isFalse);
    expect(window.calls.last, 'exitMini');

    // Otherwise it just shows the window.
    show.onClick!(show);
    await Future<void>.delayed(Duration.zero);
    expect(window.calls.last, 'show');

    final onTop = _byLabel(items, strings.alwaysOnTop);
    expect(onTop.checked, isFalse);
    onTop.onClick!(onTop);
    await Future<void>.delayed(Duration.zero);
    expect(desktop.alwaysOnTop.value, isTrue);

    final noopTray = _Tray();
    desktop.tray = noopTray;
    final quit = _byLabel(items, l10n.trayQuit);
    quit.onClick!(quit);
    await Future<void>.delayed(Duration.zero);
    expect(noopTray.disposed, isTrue);
    expect(window.calls.last, 'quit');

    expect(actions.calls, <String>[
      'toggle',
      'start:${stationsCatalog.last.slug}',
    ]);
  });

  test('station without track names the station; long tips are cut', () async {
    final actions = _Actions()..playing = true;
    desktop.bindActions(actions);
    final controller = TrayManagerTrayController(desktop, trayManager: tray);
    await controller.init();
    expect(_items(tray).first.label, actions.station.displayName);

    actions.track = Track(artist: 'A' * 80, title: 'B' * 80);
    await controller.refresh();
    expect(tray.tooltip, hasLength(120));
    expect(tray.tooltip, endsWith('...'));
  });

  test('the station list reloading rebuilds the menu', () async {
    final controller = TrayManagerTrayController(desktop, trayManager: tray);
    await controller.init();
    final before = stationsCatalog;
    tray.calls.clear();
    setStationsForTest(before.reversed.toList());
    await Future<void>.delayed(Duration.zero);
    expect(tray.calls, contains('setContextMenu'));
    setStationsForTest(before);
    expect(controller.isAvailable, isTrue);
  });

  test('menu and tooltip errors are logged, not thrown', () async {
    tray.failing.addAll(<String>{'setContextMenu'});
    final controller = TrayManagerTrayController(desktop, trayManager: tray);
    await controller.init();
    expect(controller.isAvailable, isTrue);
    expect(tray.tooltip, isNull);

    tray.failing
      ..clear()
      ..add('setToolTip');
    await controller.setTooltip('tip');
    expect(tray.calls.last, 'setToolTip');
    // The same text is not sent again.
    tray.calls.clear();
    await controller.setTooltip('tip');
    expect(tray.calls, isEmpty);
  });

  test('icon clicks show the window or open the menu', () async {
    final controller = TrayManagerTrayController(
      desktop,
      trayManager: tray,
      isLinux: false,
    )..onTrayIconMouseUp();
    await Future<void>.delayed(Duration.zero);
    expect(window.calls, <String>['show']);
    controller.onTrayIconRightMouseUp();
    expect(tray.calls, <String>['popUpContextMenu']);

    tray.calls.clear();
    TrayManagerTrayController(
      desktop,
      trayManager: tray,
      isLinux: true,
    ).onTrayIconRightMouseUp();
    expect(tray.calls, isEmpty);
  });

  test('dispose removes the listener and destroys the icon', () async {
    final controller = TrayManagerTrayController(desktop, trayManager: tray);
    await controller.init();
    await controller.dispose();
    expect(controller.isAvailable, isFalse);
    expect(tray.listeners, isEmpty);
    expect(tray.calls.last, 'destroy');

    tray.failing.add('destroy');
    await controller.dispose();
    expect(tray.calls.last, 'destroy');
  });

  test('default seams use the shared instance', () {
    expect(TrayManagerTrayController(desktop).isAvailable, isFalse);
  });

  test('no-op tray and window do nothing', () async {
    const noopTray = NoopTrayController();
    await noopTray.init();
    await noopTray.setTooltip('x');
    await noopTray.refresh();
    await noopTray.dispose();
    expect(noopTray.isAvailable, isFalse);

    final noopWindow = const NoopDesktopWindow()..trayAvailable = true;
    await noopWindow.show();
    await noopWindow.hide();
    await noopWindow.setAlwaysOnTop(value: true);
    await noopWindow.enterMini(alwaysOnTop: true);
    await noopWindow.exitMini(alwaysOnTop: true);
    await noopWindow.setCloseToTray(value: true);
    await noopWindow.quit();
    expect(noopWindow, isA<DesktopWindow>());
  });
}
