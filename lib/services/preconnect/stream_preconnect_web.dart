import 'package:linefm_radio/services/preconnect/stream_preconnect.dart';
import 'package:web/web.dart' as web;

PreconnectSink createPreconnectSink() => const _DomSink();

class _DomSink implements PreconnectSink {
  const _DomSink();

  @override
  void preconnect(List<String> origins) {
    final head = web.document.head;
    if (head == null) return;
    for (final origin in origins) {
      if (web.document.querySelector(
            'link[rel="preconnect"][href="$origin"]',
          ) !=
          null) {
        continue;
      }
      final link = web.document.createElement('link') as web.HTMLLinkElement
        ..rel = 'preconnect'
        ..href = origin;
      head.append(link);
    }
  }

  @override
  void remove(List<String> origins) {
    for (final origin in origins) {
      web.document
          .querySelector('link[rel="preconnect"][href="$origin"]')
          ?.remove();
    }
  }
}
