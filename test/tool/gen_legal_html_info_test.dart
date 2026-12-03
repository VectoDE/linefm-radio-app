import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/gen_legal_html.dart';

Map<String, Object?> _infoDoc(String lang, String kind) =>
    jsonDecode(File(docPath(kind, lang)).readAsStringSync())
        as Map<String, Object?>;

void main() {
  group('info pages license and support', () {
    String render(String kind, String lang) => renderPage(
      _infoDoc(lang, kind),
      kind: kind,
      lang: lang,
      baseUrl: 'https://app.linefm.de',
      providers: <String>{},
      values: const <String, String>{},
    );

    test('de and en have the same structure', () {
      for (final String kind in infoKinds) {
        final List<Object?> de =
            _infoDoc('de', kind)['blocks']! as List<Object?>;
        final List<Object?> en =
            _infoDoc('en', kind)['blocks']! as List<Object?>;
        expect(en.length, de.length, reason: kind);
        for (int i = 0; i < de.length; i++) {
          final Map<String, Object?> a = de[i]! as Map<String, Object?>;
          final Map<String, Object?> b = en[i]! as Map<String, Object?>;
          expect(b['type'], a['type'], reason: '$kind #$i');
          if (a['type'] == 'ul') {
            expect(
              (b['items']! as List<Object?>).length,
              (a['items']! as List<Object?>).length,
              reason: '$kind #$i',
            );
          }
        }
      }
    });

    test('indexable, without placeholders, without draft comment', () {
      for (final String kind in infoKinds.where(
        (String k) => !draftInfoKinds.contains(k),
      )) {
        for (final String lang in <String>['de', 'en']) {
          final String html = render(kind, lang);
          expect(html, contains('index, follow'), reason: '$kind/$lang');
          expect(html, isNot(contains('{{')), reason: '$kind/$lang');
          expect(html, isNot(contains('ENTWURF')), reason: '$kind/$lang');
          expect(html, contains('hreflang="x-default"'));
          expect(html, contains('<meta name="description" content="'));
        }
      }
    });

    test('accessibility: draft, placeholders open, noindex, navigation', () {
      for (final String lang in <String>['de', 'en']) {
        final String html = render('accessibility', lang);
        expect(html, contains('ENTWURF'), reason: lang);
        expect(html, contains('noindex, nofollow'), reason: lang);
        expect(html, contains('<mark class="ph">{{BETREIBER_EMAIL}}</mark>'));
        expect(html, contains('hreflang="x-default"'));
        expect(html, contains('mlbf-barrierefrei.de'));
      }
      expect(
        render('accessibility', 'en'),
        contains(
          '<link rel="canonical" href="https://app.linefm.de/accessibility/en/">',
        ),
      );
      expect(render('license', 'de'), contains('href="/accessibility/"'));
    });

    test('sitemap draft pages ignore a trailing slash of the base', () {
      final String out = sitemapWithDraftPages(
        '<urlset>\n  <!-- c -->\n</urlset>\n',
        'https://app.linefm.de/',
        '2026-11-27',
        indexable: true,
      );
      expect(out, contains('https://app.linefm.de/accessibility/en/</loc>'));
      expect(out, isNot(contains('de//accessibility')));
    });

    test('sitemap lists draft pages only if indexable', () {
      const String base =
          '<urlset>\n  <url>\n    <loc>https://app.linefm.de/</loc>\n'
          '  </url>\n  <!-- c -->\n</urlset>\n';
      final String on = sitemapWithDraftPages(
        base,
        'https://app.linefm.de',
        '2026-11-27',
        indexable: true,
      );
      expect(on, contains('https://app.linefm.de/accessibility/en/</loc>'));
      expect(on.indexOf('/accessibility/'), lessThan(on.indexOf('<!--')));
      expect(
        sitemapWithDraftPages(
          on,
          'https://app.linefm.de',
          '2026-11-27',
          indexable: false,
        ),
        base,
      );
    });

    test('--strict: operator placeholders of the page are mandatory', () {
      final Set<String> open = openPlaceholders(
        _infoDoc('de', 'accessibility'),
        <String>{},
        const <String, String>{},
      );
      final Object? reg = jsonDecode(
        File('assets/legal/placeholders.json').readAsStringSync(),
      );
      final Map<String, Object?> required =
          (reg! as Map<String, Object?>)['placeholders']!
              as Map<String, Object?>;
      expect(
        requiredOpen(open, required, <String>{}),
        containsAll(<String>['BETREIBER_EMAIL', 'BETREIBER_NAME']),
      );
    });

    test('canonical address and JSON-LD come from the source', () {
      final String html = render('support', 'en');
      expect(
        html,
        contains(
          '<link rel="canonical" href="https://app.linefm.de/support/en/">',
        ),
      );
      final Match m = RegExp(
        r'<script type="application/ld\+json">(.*?)</script>',
      ).firstMatch(html)!;
      final Map<String, Object?> ld =
          jsonDecode(m.group(1)!) as Map<String, Object?>;
      expect(ld['@type'], 'ContactPage');
      expect(ld['inLanguage'], 'en');
      expect(ld['url'], 'https://app.linefm.de/support/en/');
    });

    test('JSON-LD cannot close the script element', () {
      final String ld = jsonLdFor(
        'WebPage',
        '</script><b>',
        'd',
        'https://x.test/',
        'de',
        'https://x.test',
        'S',
      );
      expect(ld, isNot(contains('<')));
      expect((jsonDecode(ld) as Map<String, Object?>)['name'], '</script><b>');
    });

    test('legal pages carry no JSON-LD, navigation leads to all', () {
      final String imprint = renderPage(
        _infoDoc('de', 'legal-notice'),
        kind: 'legal-notice',
        lang: 'de',
        baseUrl: 'https://app.linefm.de',
        providers: <String>{},
        values: const <String, String>{},
      );
      expect(imprint, isNot(contains('ld+json')));
      for (final String html in <String>[imprint, render('license', 'de')]) {
        expect(html, contains('href="/license/"'));
        expect(html, contains('href="/support/"'));
      }
      expect(render('license', 'en'), contains('href="/support/en/"'));
    });

    test('support names the contact address as mailto', () {
      for (final String lang in <String>['de', 'en']) {
        expect(
          render('support', lang),
          contains('<a href="mailto:support@linefm.de">'),
        );
      }
    });

    test('license page names libmpv, FFmpeg and LGPL', () {
      for (final String lang in <String>['de', 'en']) {
        final String html = render('license', lang);
        expect(html, contains('libmpv'));
        expect(html, contains('FFmpeg'));
        expect(html, contains('LGPL'));
      }
    });

    test('sitemap, footer and llms.txt point to the pages', () {
      final String sitemap = File('web/sitemap.xml').readAsStringSync();
      final String index = File('web/index.html').readAsStringSync();
      final String llms = File('web/llms.txt').readAsStringSync();
      for (final String kind in infoKinds) {
        // Draft pages appear only once the placeholders are filled.
        final Matcher listed = draftInfoKinds.contains(kind)
            ? isNot(contains('<loc>https://app.linefm.de/$kind/'))
            : contains('<loc>https://app.linefm.de/$kind/</loc>');
        expect(sitemap, listed);
        if (!draftInfoKinds.contains(kind)) {
          expect(
            sitemap,
            contains('<loc>https://app.linefm.de/$kind/en/</loc>'),
          );
        }
        expect(index, contains('<a href="$kind/">'));
        expect(llms, contains('https://app.linefm.de/$kind/'));
      }
    });
  });

  group('checked-in info pages', () {
    for (final String kind in infoKinds) {
      for (final String lang in <String>['de', 'en']) {
        test('$kind/$lang matches the generator output', () {
          final String dir = lang == 'de' ? 'web/$kind' : 'web/$kind/en';
          final String expected = renderPage(
            _infoDoc(lang, kind),
            kind: kind,
            lang: lang,
            baseUrl: 'https://app.linefm.de',
            providers: <String>{},
            values: <String, String>{},
          );
          expect(
            File('$dir/index.html').readAsStringSync(),
            expected,
            reason: 'run dart run tool/gen_legal_html.dart',
          );
        });
      }
      test('$kind/legal.css is up to date', () {
        expect(File('web/$kind/legal.css').readAsStringSync(), legalCss);
      });
    }
  });
}
