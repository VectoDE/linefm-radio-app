import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, visibleForTesting;
import 'package:flutter/services.dart' show MethodCall, MethodChannel;
import 'package:flutter/widgets.dart';
import 'package:linefm_radio/core/logging.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/stations_catalog.dart';
import 'package:linefm_radio/domain/stations_config.dart';

/// Deep links `linefm://play?station=slug` (app) and
/// `https://app.linefm.de/?station=slug` (web).
///
/// Ways into the app:
/// - Web: the PlayerController reads the start address (`Uri.base`) on
///   startup.
/// - Android: the MainActivity's own channel `de.linefm.app/deep_links`
///   (`getInitialLink` on start, `onLink` while the app runs). Flutter's
///   route deep linking is off there (`shouldHandleDeeplinking`), so a link
///   does not arrive twice or as an unknown route. Sources include the home
///   screen widget.
/// - iOS: the framework reports URL schemes as route information. On a cold
///   start the link sits in `PlatformDispatcher.defaultRouteName`; while
///   running it arrives via `didPushRouteInformation` ([initDeepLinks]).
/// - Windows/Linux: link as a start argument or from the second instance
///   ([DeepLinks.dispatchFromArguments]; the desktop host calls it).
///
/// Links arrive via [stream]. If they arrive before anyone listens (cold
/// start), they are remembered and delivered to the first listener.
abstract final class DeepLinks {
  static final StreamController<Uri> _controller =
      StreamController<Uri>.broadcast(
        onListen: () => scheduleMicrotask(_flushPending),
      );
  static final List<Uri> _pending = <Uri>[];
  static Uri? _last;
  static DateTime? _lastAt;

  /// Time window in which the same link counts only once (a cold start
  /// sometimes reports it through two paths).
  static const Duration duplicateWindow = Duration(seconds: 2);

  /// Incoming links (cold-start link first, then running ones). Only links
  /// with a known station.
  static Stream<Uri> get stream => _controller.stream;

  static final StreamController<String> _unavailable =
      StreamController<String>.broadcast(
        onListen: () => scheduleMicrotask(_flushUnavailable),
      );
  static String? _pendingUnavailable;

  /// Own links to a station that is no longer in the station list (removed
  /// or hidden). The app shows a notice for it but plays nothing.
  static Stream<String> get unavailable => _unavailable.stream;

  /// For platform code and tests. Links without a known station are
  /// discarded; if it is an own link with a valid slug, the slug goes to
  /// [unavailable].
  static void dispatch(Uri uri, {DateTime? now}) {
    if (stationFromUri(uri) == null) {
      final slug = slugFromUri(uri);
      if (slug != null) {
        if (_unavailable.hasListener) {
          _unavailable.add(slug);
        } else {
          _pendingUnavailable = slug;
        }
      }
      return;
    }
    final at = now ?? DateTime.now();
    final last = _last;
    final lastAt = _lastAt;
    if (last == uri &&
        lastAt != null &&
        at.difference(lastAt) < duplicateWindow) {
      return;
    }
    _last = uri;
    _lastAt = at;
    if (_controller.hasListener) {
      _controller.add(uri);
    } else {
      _pending.add(uri);
    }
  }

  /// Start arguments of the desktop app or arguments of the second instance.
  static void dispatchFromArguments(Iterable<String> arguments) {
    for (final arg in arguments) {
      final uri = Uri.tryParse(arg);
      if (uri != null) dispatch(uri);
    }
  }

  /// Tests only: reset the state.
  static void resetForTest() {
    _pending.clear();
    _pendingUnavailable = null;
    _last = null;
    _lastAt = null;
  }

  static void _flushUnavailable() {
    final slug = _pendingUnavailable;
    if (slug == null || !_unavailable.hasListener) return;
    _pendingUnavailable = null;
    _unavailable.add(slug);
  }

  static void _flushPending() {
    if (!_controller.hasListener) return;
    final items = List<Uri>.of(_pending);
    _pending.clear();
    items.forEach(_controller.add);
  }

  /// Host of the web app; only its links open a station.
  static const String webHost = 'app.linefm.de';

  /// Reads the station from a link; null if unknown or not a LINEFM link.
  ///
  /// Valid: `linefm://play?station=slug` and
  /// `https://app.linefm.de/...?station=slug` (any path, so named web routes
  /// such as `/history?station=slug` work). Foreign hosts and schemes (e.g.
  /// `javascript:`) are rejected.
  /// In the browser the page's own host also counts ([ownHost], default
  /// `Uri.base.host`), so preview and test environments work.
  static Station? stationFromUri(Uri uri, {String? ownHost}) {
    final slug = slugFromUri(uri, ownHost: ownHost);
    return slug == null ? null : stationBySlug(slug);
  }

  /// Slug from an own link (scheme/host as in [stationFromUri]), only if it
  /// has the laut.fm format; whether the station is in the current list is
  /// checked by [stationFromUri]. This check applies on all platforms:
  /// Android (MainActivity.kt) passes through only scheme- and host-filtered
  /// links, iOS/macOS and desktop do no pre-filtering at all; the binding
  /// decision is always made here against the currently valid station list.
  static String? slugFromUri(Uri uri, {String? ownHost}) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'linefm') {
      final target = uri.host.isNotEmpty
          ? uri.host
          : uri.pathSegments.firstOrNull;
      if (target?.toLowerCase() != 'play') return null;
    } else if (scheme == 'http' || scheme == 'https') {
      final host = uri.host.toLowerCase();
      final own = (ownHost ?? (kIsWeb ? Uri.base.host : '')).toLowerCase();
      if (host != webHost && (own.isEmpty || host != own)) return null;
    } else {
      return null;
    }
    final String? slug;
    try {
      slug = uri.queryParameters['station'];
    } on FormatException {
      return null;
    }
    if (slug == null || !isValidStationSlug(slug)) return null;
    return slug;
  }
}

/// Forwards route information from the system (link intents, URL schemes) to
/// [DeepLinks] as long as it contains a LINEFM station slug; everything else
/// is left untouched.
class DeepLinkObserver with WidgetsBindingObserver {
  @override
  Future<bool> didPushRouteInformation(
    RouteInformation routeInformation,
  ) async {
    // Own link with a valid slug: accept it even if the station is no longer
    // in the list (then a notice instead of navigation).
    if (DeepLinks.slugFromUri(routeInformation.uri) == null) return false;
    DeepLinks.dispatch(routeInformation.uri);
    return true;
  }
}

DeepLinkObserver? _observer;

/// Channel of the Android MainActivity (see MainActivity.kt).
const MethodChannel androidDeepLinkChannel = MethodChannel(
  'de.linefm.app/deep_links',
);

MethodChannel? _boundChannel;

/// Binds the Android channel: fetch the start link and accept running links.
/// Both go through [DeepLinks.dispatch] (cold-start buffer, duplicate
/// filter).
@visibleForTesting
Future<void> bindAndroidDeepLinks([
  MethodChannel channel = androidDeepLinkChannel,
]) async {
  if (identical(_boundChannel, channel)) return;
  _boundChannel = channel;
  channel.setMethodCallHandler((MethodCall call) async {
    if (call.method == 'onLink') _dispatchString(call.arguments);
    return null;
  });
  try {
    _dispatchString(await channel.invokeMethod<String>('getInitialLink'));
  } on Object catch (e) {
    logError('Start link not read', e);
  }
}

/// Tests only: release the channel binding.
@visibleForTesting
void unbindAndroidDeepLinksForTest() {
  _boundChannel?.setMethodCallHandler(null);
  _boundChannel = null;
}

void _dispatchString(Object? value) {
  if (value is! String || value.isEmpty) return;
  final uri = Uri.tryParse(value);
  if (uri != null) DeepLinks.dispatch(uri);
}

/// Initialises deep link handling. Web: nothing to do (the PlayerController
/// reads the start address). [web] replaces the platform check in tests.
Future<void> initDeepLinks({@visibleForTesting bool web = kIsWeb}) async {
  if (web || _observer != null) return;
  final binding = WidgetsBinding.instance;
  _observer = DeepLinkObserver();
  binding.addObserver(_observer!);
  final initial = Uri.tryParse(PlatformDispatcher.instance.defaultRouteName);
  if (initial != null) DeepLinks.dispatch(initial);
  if (defaultTargetPlatform == TargetPlatform.android) {
    await bindAndroidDeepLinks();
  }
}

/// Tests only: remove the route observer so [initDeepLinks] runs again.
@visibleForTesting
void resetDeepLinkObserverForTest() {
  final observer = _observer;
  if (observer != null) WidgetsBinding.instance.removeObserver(observer);
  _observer = null;
}
