import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/platform/web_history.dart';
import 'package:material_ui/material_ui.dart';

/// Named web routes: every area has a fixed address that can be shared and
/// reloaded (`/history`, `/favorites`, ...). The station list lives at `/`.
/// The hosting serves `index.html` for all paths without a file extension
/// (nginx `try_files`, Cloudflare `_redirects`).
abstract final class WebRoutes {
  static const Map<AppScreen, String> paths = <AppScreen, String>{
    AppScreen.stations: '/',
    AppScreen.player: '/player',
    AppScreen.history: '/history',
    AppScreen.favorites: '/favorites',
    AppScreen.settings: '/settings',
    AppScreen.alarm: '/alarm',
    AppScreen.legal: '/legal',
  };

  /// Path of an area (`/` for the station list).
  static String pathFor(AppScreen screen) => paths[screen]!;

  /// Area for a path, `null` for an unknown path. Letter case and a trailing
  /// slash do not matter.
  static AppScreen? screenFor(String path) {
    var p = path.toLowerCase();
    if (p.length > 1 && p.endsWith('/')) p = p.substring(0, p.length - 1);
    if (p.isEmpty) p = '/';
    for (final entry in paths.entries) {
      if (entry.value == p) return entry.key;
    }
    return null;
  }
}

/// Keeps the address bar and navigation in sync on the web: on start it
/// opens the area of the address, afterwards the address bar follows the
/// navigation. Outside the browser it just passes the child through.
///
/// The shell opens alarm and legal as a separate page and jumps straight back
/// to the previous area; the address then shows the area behind it. Area
/// changes create history entries via `pushState`, and the browser's back
/// button switches back accordingly.
class WebRouteSync extends ConsumerStatefulWidget {
  const WebRouteSync({
    super.key,
    required this.child,
    this.initialUri,
    this.enabled = kIsWeb,
    this.listenPop = listenBrowserPop,
    this.setPath = setBrowserPath,
  });

  final Widget child;

  /// Start address; defaults to the tab's address.
  final Uri? initialUri;

  /// Active on the web only (tests may enable it).
  final bool enabled;

  /// Back/forward listener of the browser (tests replace it).
  final void Function() Function(void Function(String path) onChange) listenPop;

  /// Writes the address bar (tests replace it).
  final void Function(String path, {String? query, bool push}) setPath;

  @override
  ConsumerState<WebRouteSync> createState() => _WebRouteSyncState();
}

class _WebRouteSyncState extends ConsumerState<WebRouteSync> {
  @override
  void initState() {
    super.initState();
    if (!widget.enabled) return;
    final uri = widget.initialUri ?? currentBrowserUri();
    final target = uri == null ? null : WebRoutes.screenFor(uri.path);
    if (target != null && target != AppScreen.stations) {
      // After the first frame, so the shell already observes its navigation
      // (it opens alarm/about/legal there as a page).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(navigationProvider.notifier).go(target);
      });
    }
    ref.listenManual<AppScreen>(navigationProvider, (previous, next) {
      if (!next.isShellScreen) return;
      final path = WebRoutes.pathFor(next);
      // Area change = new history entry (back button); the first entry after
      // start and jumps back only replace.
      final push = !_fromPop && previous != null && previous != next;
      _fromPop = false;
      widget.setPath(path, query: currentBrowserUri()?.query, push: push);
    });
    _unlisten = widget.listenPop((path) {
      final screen = WebRoutes.screenFor(path);
      if (screen == null || !mounted) return;
      if (ref.read(navigationProvider) == screen) return;
      _fromPop = true;
      ref.read(navigationProvider.notifier).go(screen);
    });
  }

  bool _fromPop = false;
  void Function()? _unlisten;

  @override
  void dispose() {
    _unlisten?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
