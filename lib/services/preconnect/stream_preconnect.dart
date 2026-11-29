import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/services/preconnect/stream_preconnect_dom.dart';

/// Origins of the laut.fm streams. `stream.laut.fm` answers the first request
/// and redirects to the station host, so both are warmed up.
const List<String> lautStreamOrigins = <String>[
  'https://stream.laut.fm',
  'https://linefm.stream.laut.fm',
];

/// Adds and removes `<link rel="preconnect">` elements (web only).
abstract interface class PreconnectSink {
  void preconnect(List<String> origins);

  void remove(List<String> origins);
}

/// Sink of the platform: DOM links in the browser, nothing elsewhere.
final preconnectSinkProvider = Provider<PreconnectSink>(
  (ref) => createPreconnectSink(),
);

/// Opens the connection to the stream hosts ahead of the first click, only
/// while the opt-in "preload streams" is on (off by default). Acknowledging
/// the storage notice alone is not consent. Turning it off removes the links
/// and stops further ones.
final streamPreconnectProvider = Provider<void>((ref) {
  var active = false;
  void apply(bool on) {
    if (on == active) return;
    active = on;
    final sink = ref.read(preconnectSinkProvider);
    on ? sink.preconnect(lautStreamOrigins) : sink.remove(lautStreamOrigins);
  }

  ref.listen<bool>(
    settingsProvider.select((s) => s.preloadStreams),
    (_, on) => apply(on),
    fireImmediately: true,
  );
});
