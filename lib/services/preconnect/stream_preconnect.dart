import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/services/preconnect/stream_preconnect_dom.dart';

/// Origins of the laut.fm streams. `stream.laut.fm` answers the first request
/// and redirects to the station host, so both are warmed up.
const List<String> lautStreamOrigins = <String>[
  'https://stream.laut.fm',
  'https://linefm.stream.laut.fm',
];

/// Adds `<link rel="preconnect">` elements to the page (web only).
abstract interface class PreconnectSink {
  void preconnect(List<String> origins);
}

/// Sink of the platform: DOM links in the browser, nothing elsewhere.
final preconnectSinkProvider = Provider<PreconnectSink>(
  (ref) => createPreconnectSink(),
);

/// Opens the connection to the stream hosts ahead of the first click, but
/// only after the storage and privacy notice is confirmed: no request to
/// laut.fm before that. Confirmed earlier (stored) counts too. Runs once.
final streamPreconnectProvider = Provider<void>((ref) {
  var done = false;
  void apply(bool confirmed) {
    if (done || !confirmed) return;
    done = true;
    ref.read(preconnectSinkProvider).preconnect(lautStreamOrigins);
  }

  ref.listen<bool>(
    storageConsentProvider,
    (_, confirmed) => apply(confirmed),
    fireImmediately: true,
  );
});
