@TestOn('browser')
library;

import 'package:linefm_radio/services/preconnect/stream_preconnect_web.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

const _a = 'https://stream.example.test';
const _b = 'https://station.example.test';

List<String> _preconnectLinks() => <String>[
  for (final node
      in web.document.querySelectorAll('link[rel="preconnect"]').toList())
    (node as web.HTMLLinkElement).href,
];

extension on web.NodeList {
  List<web.Node> toList() => <web.Node>[
    for (var i = 0; i < length; i++) item(i)!,
  ];
}

void main() {
  final sink = createPreconnectSink();

  tearDown(() {
    for (final node
        in web.document.querySelectorAll('link[rel="preconnect"]').toList()) {
      (node as web.Element).remove();
    }
  });

  test('adds one preconnect link per origin to the head', () {
    sink.preconnect(<String>[_a, _b]);

    final links = web.document.head!.querySelectorAll('link[rel="preconnect"]');
    expect(links.length, 2);
    expect(_preconnectLinks().map(Uri.parse).map((u) => u.host), [
      'stream.example.test',
      'station.example.test',
    ]);
  });

  test('does not add an origin twice', () {
    sink.preconnect(<String>[_a]);
    sink.preconnect(<String>[_a, _b]);

    expect(web.document.querySelectorAll('link[rel="preconnect"]').length, 2);
  });

  test('remove takes the links out again and ignores unknown origins', () {
    sink.preconnect(<String>[_a, _b]);

    sink.remove(<String>[_a, 'https://unknown.example.test']);

    expect(_preconnectLinks().map(Uri.parse).map((u) => u.host), [
      'station.example.test',
    ]);
  });

  test('does nothing without a head element', () {
    final head = web.document.head!;
    final parent = head.parentNode!;
    final next = head.nextSibling;
    head.remove();
    try {
      expect(web.document.head, isNull);
      sink.preconnect(<String>[_a]);
      expect(web.document.querySelector('link[rel="preconnect"]'), isNull);
    } finally {
      parent.insertBefore(head, next);
    }
    expect(web.document.head, isNotNull);
  });
}
