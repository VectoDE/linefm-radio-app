import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/web_postbuild.dart';

void main() {
  final html = File('web/index.html').readAsStringSync();
  final bootstrap = File('web/flutter_bootstrap.js').readAsStringSync();

  group('static shell language', () {
    test('start button and footer exist in German and English', () {
      for (final text in <String>[
        'Radio starten',
        'Start radio',
        '>Impressum<',
        '>Imprint<',
        '>Datenschutz<',
        '>Privacy<',
        'LineFM ist ein Angebot der',
        'LineFM is a service of',
      ]) {
        expect(html, contains(text), reason: text);
      }
    });

    test('the switch is CSS plus the external bootstrap, no inline script', () {
      // An inline script would need its own CSP hash; script-src stays 'self'.
      // JSON-LD is data, not executed.
      final inline = RegExp(r'<script(?![^>]*\ssrc=)([^>]*)>')
          .allMatches(html)
          .where((m) => !m.group(1)!.contains('application/ld+json'));
      expect(inline, isEmpty);
      expect(html, contains('html.lang-en #static-shell [data-l="de"]'));
      expect(bootstrap, contains("classList.add('lang-en')"));
      expect(bootstrap, contains(r'/^de(-|$)/i'));
    });

    test('the language rule is covered by the style hashes', () {
      final hashes = inlineStyleHashes(html);
      expect(hashes, isNotEmpty);
      final styled = inlineStyleHashes(
        html.replaceFirst('html.lang-en', 'html.lang-xx'),
      );
      expect(styled, isNot(equals(hashes)));
    });
  });
}
