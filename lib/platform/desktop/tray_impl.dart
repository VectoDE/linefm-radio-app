// tray_manager 0.9 only offers the previous API via `legacy.dart`
// (marked as deprecated).
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io' show Platform;

import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/platform/desktop/desktop_strings.dart';
import 'package:linefm_radio/platform/desktop/tray.dart';
import 'package:linefm_radio/platform/desktop/tray_icon_data.dart';
import 'package:tray_manager/legacy.dart';

/// Tray icon with menu: current track (disabled), play/stop, station
/// submenu, mini player, always on top, show window, quit. Left click shows
/// the window.
class TrayManagerTrayController with TrayListener implements TrayController {
  /// [trayManager] and [isLinux] are seams for tests; by default the shared
  /// instance and the running platform are used.
  TrayManagerTrayController(
    this._desktop, {
    TrayManager? trayManager,
    bool? isLinux,
  }) : _tray = trayManager ?? TrayManager.instance,
       _isLinux = isLinux ?? Platform.isLinux;

  final DesktopController _desktop;
  final TrayManager _tray;
  final bool _isLinux;
  bool _available = false;
  String _signature = '';
  String _tooltip = '';

  @override
  bool get isAvailable => _available;

  @override
  Future<void> init() async {
    try {
      if (!_tray.isSupported) {
        logInfo('Tray not supported by the system.');
        return;
      }
      _tray.addListener(this);
      await _tray.setIcon(trayIconDataUri);
      _available = true;
      // Station list loaded later: rebuild the submenu.
      stationsCatalogListenable.addListener(() => unawaited(refresh()));
      await refresh();
    } on Object catch (e) {
      // No tray (e.g. GNOME without AppIndicator): the app keeps running
      // without it.
      _available = false;
      logInfo('Tray not available: $e');
    }
  }

  @override
  Future<void> setTooltip(String text) async {
    if (!_available || text == _tooltip) return;
    _tooltip = text;
    try {
      await _tray.setToolTip(text);
    } on Object catch (e) {
      logInfo('Tray tooltip not set: $e');
    }
  }

  @override
  Future<void> refresh() async {
    if (!_available) return;
    final strings = DesktopStrings.system();
    final l10n = strings.l10n;
    final actions = _desktop.actions;
    final station = actions?.activeStation;
    final track = actions?.currentTrack;
    final playing = actions?.isPlaying ?? false;
    final mini = _desktop.miniMode.value;
    final onTop = _desktop.alwaysOnTop.value;

    final nowPlaying = track == null
        ? (station?.displayName ?? l10n.appTitle)
        : '${track.artist} - ${track.title}';
    final signature = <Object?>[
      l10n.localeName,
      nowPlaying,
      station?.slug,
      playing,
      mini,
      onTop,
      actions != null,
      for (final s in stationsCatalog) '${s.slug}=${s.displayName}',
    ].join('|');
    if (signature == _signature) return;
    _signature = signature;

    final menu = Menu(
      items: <MenuItem>[
        MenuItem(label: nowPlaying, disabled: true),
        MenuItem.separator(),
        MenuItem(
          label: playing ? l10n.trayStop : l10n.trayPlay,
          disabled: actions == null,
          onClick: (_) => unawaited(_desktop.togglePlayback()),
        ),
        MenuItem.submenu(
          label: l10n.trayStations,
          submenu: Menu(
            items: <MenuItem>[
              for (final s in stationsCatalog)
                MenuItem.checkbox(
                  label: s.displayName,
                  checked: s == station,
                  disabled: actions == null,
                  onClick: (_) => unawaited(_desktop.startStation(s)),
                ),
            ],
          ),
        ),
        MenuItem.separator(),
        MenuItem.checkbox(
          label: l10n.trayMiniPlayer,
          checked: mini,
          onClick: (_) => unawaited(_desktop.toggleMini()),
        ),
        MenuItem.checkbox(
          label: strings.alwaysOnTop,
          checked: onTop,
          onClick: (_) => unawaited(_desktop.toggleAlwaysOnTop()),
        ),
        MenuItem.separator(),
        MenuItem(
          label: l10n.trayShowWindow,
          onClick: (_) => unawaited(_showWindow()),
        ),
        MenuItem(
          label: l10n.trayQuit,
          onClick: (_) => unawaited(_desktop.quit()),
        ),
      ],
    );
    try {
      await _tray.setContextMenu(menu);
      final tip = playing ? '${l10n.appTitle}: $nowPlaying' : l10n.appTitle;
      // Windows truncates tooltips at 127 characters.
      await setTooltip(tip.length > 120 ? '${tip.substring(0, 117)}...' : tip);
    } on Object catch (e) {
      logInfo('Tray menu not set: $e');
    }
  }

  Future<void> _showWindow() async {
    if (_desktop.miniMode.value) {
      await _desktop.exitMini();
    } else {
      await _desktop.showWindow();
    }
  }

  @override
  void onTrayIconMouseUp() => unawaited(_showWindow());

  @override
  void onTrayIconRightMouseUp() {
    // Linux: the panel shows the exported menu itself.
    if (_isLinux) return;
    unawaited(_tray.popUpContextMenu());
  }

  @override
  Future<void> dispose() async {
    _tray.removeListener(this);
    _available = false;
    try {
      await _tray.destroy();
    } on Object catch (e) {
      logInfo('Tray not torn down cleanly: $e');
    }
  }
}
