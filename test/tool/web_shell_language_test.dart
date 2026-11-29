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

    test('the switch runs before the first paint and is hashed', () {
      // One inline script in the head, allowed by its sha256 (no
      // 'unsafe-inline'). JSON-LD is data, not executed.
      final inline = RegExp(r'<script(?![^>]*\ssrc=)([^>]*)>')
          .allMatches(html)
          .where((m) => !m.group(1)!.contains('application/ld+json'))
          .toList();
      expect(inline, hasLength(1));
      expect(
        html.indexOf(inline.single.group(0)!),
        lessThan(html.indexOf('<body')),
      );
      expect(inlineScriptHashes(html), hasLength(1));
      expect(html, contains('html.lang-en #static-shell [data-l="de"]'));
      expect(html, contains("classList.add('lang-en')"));
      expect(html, contains(r'/^de(-|$)/i'));
      // The language rule lives only in index.html; the bootstrap reads it.
      expect(bootstrap, isNot(contains(r'/^de(-|$)/i')));
      expect(bootstrap, contains("classList.contains('lang-en')"));
    });

    test('inlineScriptHashes skips src scripts and JSON-LD', () {
      const page =
          '<script src="a.js"></script>'
          '<script type="application/ld+json">{}</script>'
          '<script>x()</script>';
      expect(inlineScriptHashes(page), <String>[cspSha256('x()')]);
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
