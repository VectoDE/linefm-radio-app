import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/gen_legal_html.dart';
import 'gen_legal_html_helpers.dart';

void main() {
  group('strict files', () {
    test('finds placeholders in files, missing files do not count', () {
      final Directory tmp = Directory.systemTemp.createTempSync('legal');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final File a = File('${tmp.path}/a.md')
        ..writeAsStringSync('Kontakt: {{SECURITY_KONTAKT}}');
      final File b = File('${tmp.path}/b.md')..writeAsStringSync('fertig');
      final Map<String, Set<String>> open = openPlaceholdersInFiles(<String>[
        a.path,
        b.path,
        '${tmp.path}/fehlt.md',
      ]);
      expect(open.keys, <String>[a.path]);
      expect(open[a.path], <String>{'SECURITY_KONTAKT'});
    });

    test('accessibility and security contact are captured', () {
      expect(
        strictFiles,
        containsAll(<String>[
          'docs/ACCESSIBILITY.md',
          'SECURITY.md',
          'web/.well-known/security.txt',
        ]),
      );
    });
  });

  group('mandatory rules', () {
    final Map<String, Object?> registry =
        (jsonDecode(File('assets/legal/placeholders.json').readAsStringSync())
                as Map<String, Object?>)['placeholders']!
            as Map<String, Object?>;

    test('empty and whitespace-only values count as open', () {
      expect(
        nonBlankValues(<String, String>{'A': '', 'B': '  ', 'C': 'x'}),
        <String, String>{'C': 'x'},
      );
      final Map<String, Object?> doc = <String, Object?>{
        'blocks': <Object?>[
          <String, Object?>{'type': 'p', 'text': '{{A}} {{B}} {{C}}'},
        ],
      };
      expect(
        openPlaceholders(doc, <String>{}, <String, String>{
          'A': '',
          'B': ' 	',
          'C': 'x',
        }),
        <String>{'A', 'B'},
      );
    });

    test('empty mandatory value yields an open mandatory field (exit 1)', () {
      final Map<String, String> values = nonBlankValues(<String, String>{
        for (final String k in registry.keys)
          k: k == 'BETREIBER_NAME' ? ' ' : 'X',
      });
      final Set<String> open = <String>{};
      for (final String kind in <String>['legal-notice', 'privacy']) {
        open.addAll(openPlaceholders(legalDoc('de', kind), <String>{}, values));
      }
      expect(requiredOpen(open, registry, <String>{}), <String>[
        'BETREIBER_NAME',
      ]);
    });

    test('unregistered placeholders are mandatory', () {
      expect(
        isRequiredPlaceholder('GIBT_ES_NICHT', registry, <String>{}),
        isTrue,
      );
      expect(isRequiredPlaceholder('USTID', registry, <String>{}), isFalse);
    });

    test('required_if: provider details mandatory with active telemetry', () {
      expect(
        isRequiredPlaceholder('UMAMI_BETREIBER', registry, <String>{}),
        isFalse,
      );
      expect(
        isRequiredPlaceholder('UMAMI_BETREIBER', registry, <String>{'umami'}),
        isTrue,
      );
      expect(
        isRequiredPlaceholder('UMAMI_BETREIBER', registry, <String>{'sentry'}),
        isFalse,
      );
      expect(
        isRequiredPlaceholder('SENTRY_BETREIBER', registry, <String>{'sentry'}),
        isTrue,
      );
      expect(
        isRequiredPlaceholder('TELEMETRIE_AUFBEWAHRUNG', registry, <String>{
          'firebase',
        }),
        isTrue,
      );
    });

    test('privacy with Umami without operator: mandatory open', () {
      final Map<String, String> values = <String, String>{
        for (final String k in registry.keys)
          if (k != 'UMAMI_BETREIBER' && k != 'TELEMETRIE_AUFBEWAHRUNG') k: 'X',
      };
      final Set<String> p = <String>{'umami'};
      final Set<String> open = openPlaceholders(
        legalDoc('de', 'privacy'),
        p,
        values,
      );
      expect(requiredOpen(open, registry, p), <String>[
        'TELEMETRIE_AUFBEWAHRUNG',
        'UMAMI_BETREIBER',
      ]);
      expect(requiredOpen(open, registry, <String>{}), isEmpty);
    });
  });

  group('placeholder detection like in the store check', () {
    test('pattern is identical to legal_store_check.py', () {
      final String py = File('tool/legal_store_check.py').readAsStringSync();
      final String block = RegExp(
        r'PLACEHOLDER_PATTERN = \(\n((?:    r"[^\n]*"\n)+)\)',
      ).firstMatch(py)!.group(1)!;
      final String pattern = RegExp(r'r"([^\n]*)"')
          .allMatches(block)
          .map((Match m) => m.group(1))
          .join();
      expect(pattern, placeholderPattern);
    });

    test('loose spellings are detected', () {
      final Map<String, String> cases = <String, String>{
        '{{BETREIBER_NAME}}': 'BETREIBER_NAME',
        '{{ BETREIBER_NAME }}': 'BETREIBER_NAME',
        '{{X-Y}}': 'X-Y',
        '{{STRASSE_ÄÖÜ}}': 'STRASSE_ÄÖÜ',
        '\uFF5B\uFF5BVOLLBREIT\uFF5D\uFF5D': 'VOLLBREIT',
      };
      for (final MapEntry<String, String> c in cases.entries) {
        expect(findPlaceholders('a ${c.key} b'), <String>{c.value});
      }
      expect(findPlaceholders('{einfach} {{\n}}'), isEmpty);
    });

    test('escapes in the JSON show up after decoding', () {
      const String raw =
          r'{"blocks":[{"type":"p","text":"\u007b\u007bVERSTECKT\u007d\u007d"}]}';
      expect(findPlaceholders(raw), isEmpty);
      final Map<String, Object?> doc = jsonDecode(raw) as Map<String, Object?>;
      expect(openPlaceholders(doc, <String>{}, <String, String>{}), <String>{
        'VERSTECKT',
      });
    });

    test('also replaces loosely written placeholders', () {
      expect(substitute('{{ A }} {{A}}', <String, String>{'A': 'x'}), 'x x');
    });

    test('only non-empty strings, without Cf/Zs', () {
      expect(
        nonBlankValues(<String, String>{
          'A': '\u200B',
          'B': '\uFEFF\u00A0',
          'C': '\u2009\u3000',
          'D': '\u200Bx',
        }),
        <String, String>{'D': '\u200Bx'},
      );
      expect(
        stringValues(<String, Object?>{
          'A': null,
          'B': 0,
          'C': false,
          'D': <String>['x'],
          'E': 'x',
        }),
        <String, String>{'E': 'x'},
      );
    });

    test('link targets only http(s) and mailto', () {
      expect(isSafeLinkUrl('https://example.org/x'), isTrue);
      expect(isSafeLinkUrl('mailto:a@b.de'), isTrue);
      for (final String bad in <String>[
        'javascript:alert(1)',
        'JAVASCRIPT:alert(1)',
        'data:text/html,x',
        '//example.org',
        '{{URL}}',
        'http://[broken',
        'https://',
        '',
      ]) {
        expect(isSafeLinkUrl(bad), isFalse, reason: bad);
      }
      final String html = renderPage(
        <String, Object?>{
          'title': 'T',
          'blocks': <Object?>[
            <String, Object?>{
              'type': 'link',
              'text': 'Klick',
              'url': 'javascript:alert(1)',
            },
          ],
        },
        kind: 'legal-notice',
        lang: 'de',
        baseUrl: 'https://app.linefm.de',
        providers: <String>{},
        values: <String, String>{},
      );
      expect(html, isNot(contains('javascript:')));
      expect(html, contains('<p>Klick</p>'));
    });

    test('an unknown block type is rejected', () {
      expect(
        () => renderPage(
          <String, Object?>{
            'title': 'T',
            'blocks': <Object?>[
              <String, Object?>{'type': 'marquee', 'text': 'x'},
            ],
          },
          kind: 'legal-notice',
          lang: 'de',
          baseUrl: 'https://app.linefm.de',
          providers: <String>{},
          values: <String, String>{},
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'Unknown block type: marquee',
          ),
        ),
      );
    });

    test('base URL is checked and escaped', () {
      expect(checkedBaseUrl('https://app.linefm.de'), 'https://app.linefm.de');
      for (final String bad in <String>[
        'javascript:alert(1)',
        'app.linefm.de',
        'https://x.de/?a=1',
        'https://x.de/#f',
      ]) {
        expect(() => checkedBaseUrl(bad), throwsFormatException, reason: bad);
      }
      final String html = renderPage(
        <String, Object?>{'title': 'T', 'blocks': <Object?>[]},
        kind: 'legal-notice',
        lang: 'de',
        baseUrl: 'https://x.de/a"b',
        providers: <String>{},
        values: <String, String>{},
      );
      expect(html, isNot(contains('a"b')));
      expect(html, contains('a&quot;b'));
    });

    test('--providers rejects unknown ones', () {
      expect(parseProviders(' umami, sentry ,'), <String>{'umami', 'sentry'});
      expect(() => parseProviders('umami,matomo'), throwsFormatException);
    });

    test('ga4 is known but does not count as telemetry', () {
      expect(parseProviders('ga4,umami'), <String>{'ga4', 'umami'});
      expect(requirementMet('telemetry', <String>{'ga4'}), isFalse);
      expect(requirementMet('!telemetry', <String>{'ga4'}), isTrue);
      expect(requirementMet('ga4', <String>{'ga4'}), isTrue);
    });
  });
}
