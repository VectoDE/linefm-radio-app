import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/gen_legal_html.dart';

Map<String, Object?> _infoDoc(String lang, String kind) =>
    jsonDecode(File(docPath(kind, lang)).readAsStringSync())
        as Map<String, Object?>;

void main() {
  group('Infoseiten Lizenz und Support', () {
    String render(String kind, String lang) => renderPage(
      _infoDoc(lang, kind),
      kind: kind,
      lang: lang,
      baseUrl: 'https://app.linefm.de',
      providers: <String>{},
      values: const <String, String>{},
    );

    test('de und en haben gleiche Struktur', () {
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

    test('indexierbar, ohne Platzhalter, ohne Entwurfskommentar', () {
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

    test(
      'Barrierefreiheit: Entwurf, Platzhalter offen, noindex, Navigation',
      () {
        for (final String lang in <String>['de', 'en']) {
          final String html = render('barrierefreiheit', lang);
          expect(html, contains('ENTWURF'), reason: lang);
          expect(html, contains('noindex, nofollow'), reason: lang);
          expect(html, contains('<mark class="ph">{{BETREIBER_EMAIL}}</mark>'));
          expect(html, contains('hreflang="x-default"'));
          expect(html, contains('mlbf-barrierefrei.de'));
        }
        expect(
          render('barrierefreiheit', 'en'),
          contains(
            '<link rel="canonical" href="https://app.linefm.de/barrierefreiheit/en/">',
          ),
        );
        expect(render('lizenz', 'de'), contains('href="/barrierefreiheit/"'));
      },
    );

    test('Sitemap fuehrt Entwurfsseiten nur wenn indexierbar', () {
      const String base =
          '<urlset>\n  <url>\n    <loc>https://app.linefm.de/</loc>\n'
          '  </url>\n  <!-- c -->\n</urlset>\n';
      final String on = sitemapWithDraftPages(
        base,
        'https://app.linefm.de',
        '2026-11-27',
        indexable: true,
      );
      expect(on, contains('https://app.linefm.de/barrierefreiheit/en/</loc>'));
      expect(on.indexOf('/barrierefreiheit/'), lessThan(on.indexOf('<!--')));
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

    test('--strict: Betreiber-Platzhalter der Seite sind Pflicht', () {
      final Set<String> open = openPlaceholders(
        _infoDoc('de', 'barrierefreiheit'),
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

    test('kanonische Adresse und JSON-LD stammen aus der Quelle', () {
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

    test('JSON-LD kann das Script-Element nicht schliessen', () {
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

    test('Rechtsseiten tragen kein JSON-LD, Navigation fuehrt zu allen', () {
      final String imprint = renderPage(
        _infoDoc('de', 'legal-notice'),
        kind: 'legal-notice',
        lang: 'de',
        baseUrl: 'https://app.linefm.de',
        providers: <String>{},
        values: const <String, String>{},
      );
      expect(imprint, isNot(contains('ld+json')));
      for (final String html in <String>[imprint, render('lizenz', 'de')]) {
        expect(html, contains('href="/lizenz/"'));
        expect(html, contains('href="/support/"'));
      }
      expect(render('lizenz', 'en'), contains('href="/support/en/"'));
    });

    test('Support nennt die Kontaktadresse als mailto', () {
      for (final String lang in <String>['de', 'en']) {
        expect(
          render('support', lang),
          contains('<a href="mailto:support@linefm.de">'),
        );
      }
    });

    test('Lizenzseite nennt libmpv, FFmpeg und LGPL', () {
      for (final String lang in <String>['de', 'en']) {
        final String html = render('lizenz', lang);
        expect(html, contains('libmpv'));
        expect(html, contains('FFmpeg'));
        expect(html, contains('LGPL'));
      }
    });

    test('Sitemap, Footer und llms.txt verweisen auf die Seiten', () {
      final String sitemap = File('web/sitemap.xml').readAsStringSync();
      final String index = File('web/index.html').readAsStringSync();
      final String llms = File('web/llms.txt').readAsStringSync();
      for (final String kind in infoKinds) {
        // Entwurfsseiten stehen erst nach Befuellung der Platzhalter drin.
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

  group('Eingecheckte Infoseiten', () {
    for (final String kind in infoKinds) {
      for (final String lang in <String>['de', 'en']) {
        test('$kind/$lang entspricht der Generator-Ausgabe', () {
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
            reason: 'dart run tool/gen_legal_html.dart ausfuehren',
          );
        });
      }
      test('$kind/legal.css ist aktuell', () {
        expect(File('web/$kind/legal.css').readAsStringSync(), legalCss);
      });
    }
  });
}
