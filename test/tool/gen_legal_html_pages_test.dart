import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/gen_legal_html.dart';
import 'gen_legal_html_helpers.dart';

void main() {
  group('requirementMet', () {
    test('without requires always visible', () {
      expect(requirementMet(null, <String>{}), isTrue);
    });
    test('single provider', () {
      expect(requirementMet('umami', <String>{'umami'}), isTrue);
      expect(requirementMet('umami', <String>{'sentry'}), isFalse);
    });
    test('telemetry = at least one provider', () {
      expect(requirementMet('telemetry', <String>{}), isFalse);
      expect(requirementMet('telemetry', <String>{'firebase'}), isTrue);
      expect(requirementMet('!telemetry', <String>{}), isTrue);
      expect(requirementMet('!telemetry', <String>{'sentry'}), isFalse);
    });
    test('list = AND', () {
      expect(
        requirementMet(<String>['umami', 'sentry'], <String>{'umami'}),
        isFalse,
      );
    });
  });

  group('placeholders', () {
    test('substitute replaces known ones, leaves unknown ones', () {
      expect(
        substitute('{{A}} und {{B}}', <String, String>{'A': 'x'}),
        'x und {{B}}',
      );
    });
    test('substituteJsonText escapes values', () {
      expect(
        substituteJsonText('"{{A}}"', <String, String>{'A': 'a"b\nc'}),
        r'"a\"b\nc"',
      );
    });
    test('inlineHtml escapes, marks open placeholders, sets br', () {
      final String html = inlineHtml('<b>{{A}}\n{{B}}', <String, String>{
        'A': 'x&y',
      });
      expect(html, contains('&lt;b&gt;x&amp;y<br>'));
      expect(html, contains('<mark class="ph">{{B}}</mark>'));
    });
  });

  group('legal texts', () {
    test('de and en have the same structure and valid block types', () {
      for (final String kind in <String>['legal-notice', 'privacy']) {
        final List<Object?> de =
            legalDoc('de', kind)['blocks']! as List<Object?>;
        final List<Object?> en =
            legalDoc('en', kind)['blocks']! as List<Object?>;
        expect(en.length, de.length, reason: kind);
        for (int i = 0; i < de.length; i++) {
          final Map<String, Object?> a = de[i]! as Map<String, Object?>;
          final Map<String, Object?> b = en[i]! as Map<String, Object?>;
          expect(b['type'], a['type'], reason: '$kind #$i');
          expect(b['requires'], a['requires'], reason: '$kind #$i');
          expect(
            findPlaceholders('${b['text']}${b['items']}'),
            findPlaceholders('${a['text']}${a['items']}'),
            reason: '$kind #$i placeholder',
          );
          expect(<String>[
            'h1',
            'h2',
            'p',
            'ul',
            'link',
            'mail',
          ], contains(a['type']));
        }
      }
    });

    test('all placeholders are described in placeholders.json', () {
      final Map<String, Object?> meta = jsonDecode(
        File('assets/legal/placeholders.json').readAsStringSync(),
      ) as Map<String, Object?>;
      final Set<String> known = (meta['placeholders']! as Map<String, Object?>)
          .keys
          .toSet();
      final Set<String> used = <String>{};
      for (final String lang in <String>['de', 'en']) {
        for (final String kind in <String>['legal-notice', 'privacy']) {
          used.addAll(
            findPlaceholders(
              File('assets/legal/$lang/${legalAssetName(kind)}.json')
                  .readAsStringSync(),
            ),
          );
        }
      }
      expect(used.difference(known), isEmpty);
      expect(known.difference(used), isEmpty);
    });

    test('privacy shows telemetry per provider and hides it', () {
      final Map<String, Object?> doc = legalDoc('de', 'privacy');
      String render(Set<String> p) => renderPage(
        doc,
        kind: 'privacy',
        lang: 'de',
        baseUrl: 'https://app.linefm.de',
        providers: p,
        values: const <String, String>{},
      );
      final String none = render(<String>{});
      expect(none, isNot(contains('Umami')));
      expect(none, isNot(contains('Crashlytics')));
      expect(none, contains('sendet keine Statistik'));
      final String umami = render(<String>{'umami'});
      expect(umami, contains('Umami (Nutzungsstatistik)'));
      expect(umami, isNot(contains('Crashlytics')));
      expect(umami, isNot(contains('sendet keine Statistik')));
      expect(render(<String>{'firebase'}), contains('Crashlytics'));
    });

    test('privacy with ga4: own variants, also without telemetry', () {
      for (final String lang in <String>['de', 'en']) {
        final Map<String, Object?> doc = legalDoc(lang, 'privacy');
        String render(Set<String> p) => renderPage(
          doc,
          kind: 'privacy',
          lang: lang,
          baseUrl: 'https://app.linefm.de',
          providers: p,
          values: const <String, String>{},
        );
        final String none = render(<String>{});
        final String ga = render(<String>{'ga4'});
        final String noStats = lang == 'de'
            ? 'sendet keine Statistik- und keine Fehlerdaten'
            : 'sends no usage statistics and no error data';
        expect(none, contains(noStats));
        expect(ga, isNot(contains(noStats)));
        for (final String s in <String>[
          'linefm.googleAnalytics',
          'GA4_AUFBEWAHRUNG',
          'Google Ireland Limited (Google Analytics)',
          'support.google.com/analytics/answer/11397207',
        ]) {
          expect(ga, contains(s), reason: '$lang: $s');
          expect(none, isNot(contains(s)), reason: '$lang: $s');
        }
      }
      // Block lists are evaluated as AND.
      expect(
        requirementMet(<String>['!telemetry', 'ga4'], <String>{'ga4'}),
        isTrue,
      );
      expect(
        requirementMet(<String>['!telemetry', '!ga4'], <String>{'ga4'}),
        isFalse,
      );
    });

    test('page: basic skeleton, hreflang, noindex with open placeholders', () {
      final String html = renderPage(
        legalDoc('en', 'legal-notice'),
        kind: 'legal-notice',
        lang: 'en',
        baseUrl: 'https://app.linefm.de/',
        providers: <String>{},
        values: const <String, String>{},
      );
      expect(html, startsWith('<!doctype html>\n<html lang="en">'));
      expect(html, contains('<meta charset="utf-8">'));
      expect(html, contains('noindex, nofollow'));
      expect(
        html,
        contains(
          '<link rel="canonical" href="https://app.linefm.de/legal-notice/en/">',
        ),
      );
      expect(html, contains('hreflang="x-default"'));
      expect(html, contains('href="../legal.css"'));
      expect(html, contains('href="../../favicon.png"'));
      expect(html, endsWith('</html>\n'));
    });

    test('fully filled: index, mailto, no placeholders', () {
      final Map<String, Object?> meta = jsonDecode(
        File('assets/legal/placeholders.json').readAsStringSync(),
      ) as Map<String, Object?>;
      final Map<String, String> values = <String, String>{
        for (final String k
            in (meta['placeholders']! as Map<String, Object?>).keys)
          k: k == 'BETREIBER_EMAIL' ? 'kontakt@example.org' : 'X',
      };
      final String html = renderPage(
        legalDoc('de', 'legal-notice'),
        kind: 'legal-notice',
        lang: 'de',
        baseUrl: 'https://app.linefm.de',
        providers: <String>{},
        values: values,
      );
      expect(html, contains('index, follow'));
      expect(html, contains('href="mailto:kontakt@example.org"'));
      expect(html, isNot(contains('{{')));
    });

    test('tags are balanced', () {
      for (final String kind in <String>['legal-notice', 'privacy']) {
        for (final String lang in <String>['de', 'en']) {
          final String html = renderPage(
            legalDoc(lang, kind),
            kind: kind,
            lang: lang,
            baseUrl: 'https://app.linefm.de',
            providers: <String>{'umami', 'sentry', 'firebase'},
            values: const <String, String>{},
          );
          for (final String tag in <String>[
            'p',
            'ul',
            'li',
            'a',
            'h2',
            'main',
          ]) {
            final int open = RegExp('<$tag[ >]').allMatches(html).length;
            final int close = '</$tag>'.allMatches(html).length;
            expect(open, close, reason: '$kind/$lang <$tag>');
          }
        }
      }
    });
  });

  group('checked-in pages', () {
    // web/legal-notice and web/privacy live in the repo so that local builds
    // and Plesk uploads have legal texts. They must match the generator without
    // values and without telemetry; otherwise they deliver old text.
    // Regenerate: dart run tool/gen_legal_html.dart
    for (final String kind in <String>['legal-notice', 'privacy']) {
      for (final String lang in <String>['de', 'en']) {
        test('$kind/$lang matches the generator output', () {
          final String dir = lang == 'de' ? 'web/$kind' : 'web/$kind/en';
          final String expected = renderPage(
            legalDoc(lang, kind),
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
