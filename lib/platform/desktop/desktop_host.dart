import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/platform/desktop/desktop_controller.dart';
import 'package:linefm_radio/platform/desktop/mini_window.dart';
import 'package:linefm_radio/platform/desktop/title_bar.dart';
import 'package:linefm_radio/platform/desktop/window_caption.dart';

/// [DesktopActions] based on the Riverpod providers.
class ProviderDesktopActions implements DesktopActions {
  ProviderDesktopActions(this._ref);

  final WidgetRef _ref;

  @override
  bool get isPlaying {
    final state = _ref.read(playbackServiceProvider).state;
    return state.isPlaying || state.isBusy;
  }

  @override
  Station get activeStation => _ref.read(activeStationProvider);

  @override
  Track? get currentTrack => _ref.read(currentTrackProvider).value;

  @override
  double get volume => _ref.read(playbackServiceProvider).state.volume;

  @override
  Future<void> togglePlayback() =>
      _ref.read(playerControllerProvider).togglePlayback();

  @override
  Future<void> startStation(Station station) =>
      _ref.read(playerControllerProvider).startStation(station);

  @override
  Future<void> stepStation(int delta) async {
    final current = activeStation;
    final index = stationsCatalog.indexOf(current);
    final count = stationsCatalog.length;
    final next = stationsCatalog[((index < 0 ? 0 : index) + delta) % count];
    final controller = _ref.read(playerControllerProvider);
    if (isPlaying) {
      await controller.startStation(next);
    } else {
      await controller.selectStation(next);
    }
  }

  @override
  Future<void> changeVolume(double delta) {
    final next = (volume + delta).clamp(0.1, 1.0);
    return _ref.read(playerControllerProvider).setVolume(next);
  }
}

/// Binds the desktop extras to the app: playback actions for tray and
/// shortcuts, "keep running in the tray on close" from the settings, tray
/// menu refreshes and the mini window.
///
/// Usage: `MaterialApp(builder: (context, child) => DesktopHost(child:
/// child ?? const SizedBox.shrink()))`. On web and mobile the host passes
/// the child through unchanged.
class DesktopHost extends ConsumerStatefulWidget {
  const DesktopHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<DesktopHost> createState() => _DesktopHostState();
}

class _DesktopHostState extends ConsumerState<DesktopHost> {
  final DesktopController _desktop = DesktopController.instance;
  Size _normalSize = Size.zero;

  @override
  void initState() {
    super.initState();
    if (!_desktop.active) return;
    _desktop.bindActions(ProviderDesktopActions(ref));
    ref
      ..listenManual<bool>(
        settingsProvider.select((s) => s.closeToTray),
        (_, value) => unawaited(_desktop.window.setCloseToTray(value: value)),
        fireImmediately: true,
      )
      ..listenManual(
        settingsProvider.select((s) => s.language),
        (_, _) => unawaited(_desktop.tray.refresh()),
      )
      ..listenManual(
        playerStateProvider,
        (_, _) => unawaited(_desktop.tray.refresh()),
      )
      ..listenManual(
        activeStationProvider,
        (_, _) => unawaited(_desktop.tray.refresh()),
      )
      ..listenManual(
        currentTrackProvider,
        (_, _) => unawaited(_desktop.tray.refresh()),
      );
  }

  @override
  void dispose() {
    if (_desktop.active) _desktop.bindActions(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_desktop.active) return widget.child;
    // Hidden in the tray: no painting and no tickers, so the GPU stays idle
    // while playback continues. The tree stays mounted (state, navigation).
    // Minimized or fully covered: tickers off, the last picture stays painted
    // (taskbar preview).
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        _desktop.windowHidden,
        _desktop.windowMinimized,
        _desktop.windowOccluded,
      ]),
      builder: (context, content) {
        final hidden = _desktop.windowHidden.value;
        final animate =
            !hidden &&
            !_desktop.windowMinimized.value &&
            !_desktop.windowOccluded.value;
        return Offstage(
          offstage: hidden,
          child: TickerMode(enabled: animate, child: content!),
        );
      },
      child: _content(),
    );
  }

  Widget _content() {
    return ValueListenableBuilder<bool>(
      valueListenable: _desktop.miniMode,
      builder: (context, mini, _) {
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // The app is kept alive in mini mode (navigation, state) but not
            // painted, and it keeps its last normal size so the small window
            // does not force a layout.
            Offstage(
              offstage: mini,
              child: TickerMode(
                enabled: !mini,
                child: _framed(
                  mini: mini,
                  app: LayoutBuilder(
                    builder: (context, constraints) {
                      if (!mini) _normalSize = constraints.biggest;
                      final fixed = mini && !_normalSize.isEmpty;
                      return OverflowBox(
                        alignment: Alignment.topLeft,
                        minWidth: fixed ? _normalSize.width : null,
                        maxWidth: fixed ? _normalSize.width : null,
                        minHeight: fixed ? _normalSize.height : null,
                        maxHeight: fixed ? _normalSize.height : null,
                        child: widget.child,
                      );
                    },
                  ),
                ),
              ),
            ),
            if (mini) const MiniPlayerWindow(),
          ],
        );
      },
    );
  }

  /// Custom title bar above the app. The tree around [app] stays the same in
  /// every state (bar only shown/hidden, handles only disabled), so the
  /// navigator and app state are never recreated.
  ///
  /// Keyboard: as with native title bars, Tab stays in the content (the
  /// navigator keeps focus within its area), so the bar is never in front of
  /// the main content. Window actions by keyboard go through the system as
  /// before: Alt+Space (Windows, also Linux window managers), Win+Arrow,
  /// Alt+F4. Screen readers reach the buttons through their semantics.
  Widget _framed({required bool mini, required Widget app}) {
    final caption = _desktop.caption;
    if (caption.style == CaptionStyle.none) return app;
    return ValueListenableBuilder<WindowFrameState>(
      valueListenable: caption.frameState,
      builder: (context, state, _) {
        final normal = !state.maximized && !state.fullScreen && !mini;
        return caption.resizeArea(
          enabled: normal,
          // Own overlay for the bar's tooltips (it sits above the app's
          // navigator).
          Overlay.wrap(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                DesktopTitleBar(controls: caption, state: state),
                Expanded(child: app),
              ],
            ),
          ),
        );
      },
    );
  }
}
