import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Current address of the tab.
Uri? currentBrowserUri() => Uri.base;

/// Sets path and query of the address bar without reloading. With [push] as
/// a new history entry (back button), otherwise replacing. The fragment
/// (`#...`) of Flutter's hash strategy is kept.
void setBrowserPath(String path, {String? query, bool push = false}) {
  final location = web.window.location;
  final search = (query == null || query.isEmpty) ? '' : '?$query';
  final next = '$path$search${location.hash}';
  if (next == '${location.pathname}${location.search}${location.hash}') return;
  if (push) {
    web.window.history.pushState(null, '', next);
  } else {
    web.window.history.replaceState(null, '', next);
  }
}

/// Back/forward in the browser (popstate).
void Function() listenBrowserPop(void Function(String path) onChange) {
  final handler = ((web.Event _) => onChange(
    web.window.location.pathname,
  )).toJS;
  web.window.addEventListener('popstate', handler);
  return () => web.window.removeEventListener('popstate', handler);
}
