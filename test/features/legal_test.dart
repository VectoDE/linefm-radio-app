import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/features/legal/legal_document.dart';
import 'package:linefm_radio/features/legal/legal_screen.dart';

import '../../tool/gen_legal_html.dart' as generator;
import 'feature_host.dart';

const String _doc = '''
{"title":"Test","updated":"2026-01-01","blocks":[
 {"type":"h1","text":"Titel"},
 {"type":"p","text":"immer"},
 {"type":"p","text":"nur umami","requires":"umami"},
 {"type":"p","text":"nur sentry","requires":["sentry"]},
 {"type":"p","text":"irgendeine","requires":"telemetry"},
 {"type":"p","text":"keine","requires":"!telemetry"},
 {"type":"ufo","text":"unbekannt"}
]}''';

List<String> _texts(LegalDocument d, Set<String> providers) => <String>[
  for (final b in d.visibleFor(providers)) b.text,
];

void main() {
  group('LegalDocument', () {
    test('ignores unknown block types', () {
      final d = LegalDocument.parse(_doc);
      expect(d.blocks, hasLength(6));
      expect(d.title, 'Test');
    });

    test('requires filtered against AppConfig', () {
      final d = LegalDocument.parse(_doc);
      expect(_texts(d, activeLegalProviders(const AppConfig())), <String>[
        'Titel',
        'immer',
        'keine',
      ]);
      expect(
        _texts(
          d,
          activeLegalProviders(
            const AppConfig(umamiUrl: 'https://u', umamiWebsiteId: 'id'),
          ),
        ),
        <String>['Titel', 'immer', 'nur umami', 'irgendeine'],
      );
      expect(
        _texts(
          d,
          activeLegalProviders(const AppConfig(sentryDsn: 'https://k@h/1')),
        ),
        <String>['Titel', 'immer', 'nur sentry', 'irgendeine'],
      );
      expect(
        _texts(d, activeLegalProviders(const AppConfig(firebaseEnabled: true))),
        <String>['Titel', 'immer', 'irgendeine'],
      );
    });

    test('filter matches the web generator for all combinations', () {
      const names = <String>['umami', 'sentry', 'firebase'];
      const requirements = <Object?>[
        null,
        'umami',
        'sentry',
        'firebase',
        'telemetry',
        '!telemetry',
        '!umami',
        <String>['telemetry', '!sentry'],
      ];
      for (var mask = 0; mask < 8; mask++) {
        final providers = <String>{
          for (var i = 0; i < 3; i++)
            if (mask & (1 << i) != 0) names[i],
        };
        for (final r in requirements) {
          final list = r == null
              ? const <String>[]
              : r is List
              ? r.cast<String>()
              : <String>[r as String];
          expect(
            legalRequirementMet(list, providers),
            generator.requirementMet(r, providers),
            reason: '$r with $providers',
          );
        }
      }
    });

    test('language: German stays German, otherwise English', () {
      expect(legalLanguageFor(const Locale('de')), 'de');
      expect(legalLanguageFor(const Locale('de', 'AT')), 'de');
      expect(legalLanguageFor(const Locale('en')), 'en');
      expect(legalLanguageFor(const Locale('fr')), 'en');
    });

    test('support page per language', () {
      expect(
        supportPageUrl('https://app.linefm.de', 'de'),
        'https://app.linefm.de/support/',
      );
      expect(
        supportPageUrl('https://example.org/', 'en'),
        'https://example.org/support/en/',
      );
    });

    test('accessibility statement per language', () {
      expect(
        accessibilityStatementUrl('https://app.linefm.de', 'de'),
        'https://app.linefm.de/accessibility/',
      );
      expect(
        accessibilityStatementUrl('https://example.org/', 'en'),
        'https://example.org/accessibility/en/',
      );
    });
  });

  group('loadLegalDocument', () {
    test('fallback English when the language file is missing', () async {
      final asked = <String>[];
      final d = await loadLegalDocument(
        (path) async {
          asked.add(path);
          if (path.contains('/de/')) throw const FileSystemException('missing');
          return _doc;
        },
        LegalKind.privacy,
        'de',
      );
      expect(d.title, 'Test');
      expect(asked, <String>[
        'assets/legal/de/privacy.json',
        'assets/legal/en/privacy.json',
      ]);
    });

    test('broken file also falls back to English', () async {
      final d = await loadLegalDocument(
        (path) async => path.contains('/de/') ? '{kaputt' : _doc,
        LegalKind.imprint,
        'de',
      );
      expect(d.blocks, isNotEmpty);
    });

    test('English without file throws', () {
      expect(
        loadLegalDocument(
          (path) async => throw const FileSystemException('missing'),
          LegalKind.imprint,
          'en',
        ),
        throwsA(isA<FileSystemException>()),
      );
    });

    test('real assets: all four files load and contain content', () async {
      Future<String> disk(String path) => File(path).readAsString();
      for (final kind in LegalKind.values) {
        for (final lang in <String>['de', 'en']) {
          final d = await loadLegalDocument(disk, kind, lang);
          expect(d.blocks.length, greaterThan(5), reason: '$kind $lang');
          expect(d.title, isNotEmpty);
        }
      }
    });
    test(
      'imprint states the draft marker and the attribution condition',
      () async {
        Future<String> disk(String path) => File(path).readAsString();
        const Map<String, (String, String)> expected =
            <String, (String, String)>{
              'de': (
                'ENTWURF',
                'Nennung des Entwicklers Tim Hauke und mit einem Link',
              ),
              'en': (
                'DRAFT',
                'attribution to the developer, Tim Hauke, and a link',
              ),
            };
        for (final MapEntry<String, (String, String)> e in expected.entries) {
          final d = await loadLegalDocument(disk, LegalKind.imprint, e.key);
          final List<String> texts = <String>[for (final b in d.blocks) b.text];
          expect(
            texts.any((t) => t.startsWith(e.value.$1)),
            isTrue,
            reason: 'draft marker ${e.key}',
          );
          final int at = texts.indexWhere((t) => t.contains(e.value.$2));
          expect(at, isNonNegative, reason: 'attribution sentence ${e.key}');
          final next = d.blocks[at + 1];
          expect(next.type, LegalBlockType.link, reason: e.key);
          expect(next.text, 'Tim Hauke');
          expect(next.url, 'https://github.com/VectoDE');
        }
      },
    );
  });

  group('legal asset files', () {
    test('snake_case file names carry the public web path in "path"', () {
      for (final LegalKind kind in LegalKind.values) {
        expect(kind.assetName, matches(RegExp(r'^[a-z]+(_[a-z]+)*$')));
        for (final String lang in <String>['de', 'en']) {
          final Map<String, Object?> json = jsonDecode(
            File('assets/legal/$lang/${kind.assetName}.json')
                .readAsStringSync(),
          ) as Map<String, Object?>;
          expect(json['path'], kind.webPath, reason: '$lang/${kind.assetName}');
        }
        expect(kind.webUri.path, '/${kind.webPath}/');
      }
    });
  });

  group('LegalScreen', () {
    testWidgets('shows legal notice, placeholders stay visible', (
      tester,
    ) async {
      final host = FeatureHost(
        legalLoader: (path) async => File(path).readAsStringSync(),
      );
      await tester.pumpWidget(
        host.app(const LegalScreen(kind: LegalKind.imprint), scaffold: false),
      );
      await tester.pumpAndSettle();
      expect(find.text('IMPRESSUM'), findsOneWidget);
      expect(find.textContaining('{{BETREIBER_NAME}}'), findsWidgets);
    });

    testWidgets('privacy without telemetry has no Umami section', (
      tester,
    ) async {
      useSize(tester, 400, 30000);
      final plain = FeatureHost(
        legalLoader: (path) async => File(path).readAsStringSync(),
      );
      await tester.pumpWidget(
        plain.app(const LegalScreen(kind: LegalKind.privacy), scaffold: false),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Umami'), findsNothing);

      final withUmami = FeatureHost(
        config: telemetryConfig,
        legalLoader: (path) async => File(path).readAsStringSync(),
      );
      await tester.pumpWidget(
        withUmami.app(
          const LegalScreen(kind: LegalKind.privacy),
          scaffold: false,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Umami'), findsWidgets);
    });

    testWidgets('English when the language is English', (tester) async {
      final host = FeatureHost(
        legalLoader: (path) async => File(path).readAsStringSync(),
      );
      await tester.pumpWidget(
        host.app(
          const LegalScreen(kind: LegalKind.imprint),
          locale: const Locale('en'),
          scaffold: false,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('IMPRINT'), findsOneWidget);
    });
  });
}
