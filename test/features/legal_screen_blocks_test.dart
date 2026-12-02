import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/features/legal/external_link.dart';
import 'package:linefm_radio/features/legal/legal_document.dart';
import 'package:linefm_radio/features/legal/legal_screen.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'feature_host.dart';

const String _doc = '''
{"title":"T","updated":"2026-01-02","blocks":[
 {"type":"h1","text":"Heading one"},
 {"type":"h2","text":"Heading two"},
 {"type":"p","text":"Hello {{NAME}} world"},
 {"type":"ul","items":["first","second {{X}}"]},
 {"type":"link","text":"Open site","url":"https://app.linefm.de/"},
 {"type":"link","text":"Open {{PLACE}}","url":"{{URL}}"},
 {"type":"mail","text":"Write us","address":"hi@linefm.de"},
 {"type":"mail","text":"me@linefm.de"}
]}''';

/// A configuration that reports every provider; the real getters for Google
/// Analytics and the TrustBox are web-only.
class _WebConfig extends AppConfig {
  const _WebConfig()
    : super(
        umamiUrl: 'https://u',
        umamiWebsiteId: 'id',
        sentryDsn: 'https://k@h/1',
        firebaseEnabled: true,
        trustTrustpilotUrl: 'https://www.trustpilot.com/review/linefm.de',
      );

  @override
  bool get googleAnalyticsConfigured => true;

  @override
  bool get trustpilotWidgetConfigured => true;
}

void main() {
  Future<String> loader(String path) async => _doc;

  group('LegalScreen', () {
    testWidgets('renders every block type and opens links', (tester) async {
      useSize(tester, 400, 3000);
      final host = FeatureHost(legalLoader: loader);
      await tester.pumpWidget(
        host.app(const LegalScreen(kind: LegalKind.privacy), scaffold: false),
      );
      await tester.pumpAndSettle();
      for (final text in <String>[
        'HEADING ONE',
        'Heading two',
        'first',
        'Open site',
        'Write us',
        'me@linefm.de',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.textContaining('{{NAME}}', findRichText: true), findsWidgets);
      // A link with an open placeholder is plain text, not a link.
      expect(find.text('Open {{PLACE}}', findRichText: true), findsOneWidget);
      await tester.tap(find.text('Open site'));
      await tester.tap(find.text('Write us'));
      await tester.tap(find.text('me@linefm.de'));
      expect(host.opened, <Uri>[
        Uri.parse('https://app.linefm.de/'),
        Uri.parse('mailto:hi@linefm.de'),
        Uri.parse('mailto:me@linefm.de'),
      ]);
    });

    testWidgets('open-in-browser button points to the web page', (
      tester,
    ) async {
      useSize(tester, 400, 3000);
      final host = FeatureHost(legalLoader: loader);
      await tester.pumpWidget(
        host.app(const LegalScreen(kind: LegalKind.imprint), scaffold: false),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.open_in_new));
      await tester.pump();
      expect(host.opened.single.path, '/${LegalKind.imprint.webPath}/');
    });

    testWidgets('English page address and trailing slash in the base', (
      tester,
    ) async {
      useSize(tester, 400, 3000);
      final host = FeatureHost(
        config: const AppConfig(webBaseUrl: 'https://app.linefm.de/'),
        legalLoader: loader,
      );
      await tester.pumpWidget(
        host.app(
          const LegalScreen(kind: LegalKind.privacy),
          locale: const Locale('en'),
          scaffold: false,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.open_in_new));
      await tester.pump();
      expect(host.opened.single.path, '/${LegalKind.privacy.webPath}/en/');
    });

    testWidgets('web has no open-in-browser button', (tester) async {
      final host = FeatureHost(
        legalLoader: loader,
        platform: const PlatformInfo(
          isWeb: true,
          platform: TargetPlatform.android,
        ),
      );
      await tester.pumpWidget(
        host.app(const LegalScreen(kind: LegalKind.privacy), scaffold: false),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.open_in_new), findsNothing);
    });

    testWidgets('error shows retry which loads again', (tester) async {
      var calls = 0;
      final host = FeatureHost(
        legalLoader: (path) async {
          calls++;
          if (calls <= 2) throw StateError('offline');
          return _doc;
        },
      );
      await tester.pumpWidget(
        host.app(const LegalScreen(kind: LegalKind.privacy), scaffold: false),
      );
      await tester.pumpAndSettle();
      final de = lookupAppLocalizations(const Locale('de'));
      expect(find.text(de.legalLoadError), findsOneWidget);
      await tester.tap(find.text(de.actionRetry));
      await tester.pumpAndSettle();
      expect(find.text('HEADING ONE'), findsOneWidget);
    });

    testWidgets('loading shows a progress indicator first', (tester) async {
      final host = FeatureHost(legalLoader: loader);
      await tester.pumpWidget(
        host.app(const LegalScreen(kind: LegalKind.privacy), scaffold: false),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pumpAndSettle();
    });

    testWidgets('television uses the remote scroll and wide layout', (
      tester,
    ) async {
      useSize(tester, 1280, 800);
      final host = FeatureHost(
        legalLoader: loader,
        platform: const PlatformInfo(
          isWeb: false,
          platform: TargetPlatform.android,
          isTelevision: true,
        ),
      );
      await tester.pumpWidget(
        host.app(const LegalScreen(kind: LegalKind.privacy), scaffold: false),
      );
      await tester.pumpAndSettle();
      expect(find.text('HEADING ONE'), findsOneWidget);
    });

    testWidgets('a document without a date shows no date line', (tester) async {
      final host = FeatureHost(
        legalLoader: (path) async =>
            '{"title":"T","updated":"","blocks":[{"type":"p","text":"x"}]}',
      );
      await tester.pumpWidget(
        host.app(const LegalScreen(kind: LegalKind.privacy), scaffold: false),
      );
      await tester.pumpAndSettle();
      expect(find.text('x', findRichText: true), findsOneWidget);
      expect(find.textContaining('Stand'), findsNothing);
    });

    testWidgets('openLegal pushes the screen', (tester) async {
      final host = FeatureHost(legalLoader: loader);
      await tester.pumpWidget(
        host.app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => openLegal(context, LegalKind.imprint),
              child: const Text('go'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.byType(LegalScreen), findsOneWidget);
    });
  });

  group('formatLegalDate', () {
    test('formats per language, keeps unreadable values', () {
      expect(formatLegalDate('2026-11-18', 'de'), '18. November 2026');
      expect(formatLegalDate('2026-11-18', 'en'), 'November 18, 2026');
      expect(formatLegalDate('someday', 'de'), 'someday');
    });
  });

  group('LegalDocument parsing', () {
    test('rejects a non-object and a missing block list', () {
      expect(() => LegalDocument.fromJson(5), throwsFormatException);
      expect(
        () => LegalDocument.fromJson(<String, Object?>{'title': 'x'}),
        throwsFormatException,
      );
    });

    test('skips non-map blocks and normalises field types', () {
      final d = LegalDocument.fromJson(<String, Object?>{
        'blocks': <Object?>[
          'not a map',
          <String, Object?>{'type': 'ul', 'items': 5, 'requires': 'umami'},
          <String, Object?>{
            'type': 'p',
            'text': 1,
            'requires': <Object?>['umami', '!sentry'],
          },
        ],
      });
      expect(d.title, isEmpty);
      expect(d.updated, isEmpty);
      expect(d.blocks, hasLength(2));
      expect(d.blocks.first.items, isEmpty);
      expect(d.blocks.first.requires, <String>['umami']);
      expect(d.blocks.last.text, '1');
      expect(d.blocks.last.requires, <String>['umami', '!sentry']);
    });

    test('all providers are named when configured', () {
      expect(
        activeLegalProviders(const _WebConfig()),
        containsAll(<String>[
          'umami',
          'sentry',
          'firebase',
          'ga4',
          'trustpilot',
          'trustpilot-widget',
        ]),
      );
      expect(activeLegalProviders(const AppConfig()), isEmpty);
    });

    test('the default asset loader reads from the app bundle', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final text = await container.read(legalAssetLoaderProvider)(
        'assets/legal/de/legal_notice.json',
      );
      expect(LegalDocument.parse(text).blocks, isNotEmpty);
    });
  });

  group('openExternalUrl', () {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');

    testWidgets('the default opener hands https links to the platform', (
      tester,
    ) async {
      final launched = <Object?>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            launched.add(call.arguments);
            return true;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final ok = await tester.runAsync(
        () => container.read(urlOpenerProvider)(
          Uri.parse('https://app.linefm.de/'),
        ),
      );
      expect(ok, isTrue);
      expect(launched, hasLength(1));
    });

    testWidgets('disallowed hosts and failing openers show the hint', (
      tester,
    ) async {
      final de = lookupAppLocalizations(const Locale('de'));
      late BuildContext ctx;
      late WidgetRef ref;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(const AppConfig()),
            urlOpenerProvider.overrideWithValue(
              (uri) async => throw StateError('boom'),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('de'),
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Consumer(
                builder: (context, r, _) {
                  ctx = context;
                  ref = r;
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      );
      await openExternalUrl(ctx, ref, 'http://evil.example/');
      await tester.pump();
      expect(find.text(de.linkOpenError), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      await openExternalUrl(ctx, ref, 'https://app.linefm.de/');
      await tester.pump();
      expect(find.text(de.linkOpenError), findsOneWidget);
    });

    testWidgets('without a messenger a failure is silent', (tester) async {
      late BuildContext ctx;
      late WidgetRef ref;
      final host = FeatureHost();
      await tester.pumpWidget(
        ProviderScope(
          overrides: host.overrides,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Localizations(
              locale: const Locale('de'),
              delegates: const <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                DefaultWidgetsLocalizations.delegate,
              ],
              child: Consumer(
                builder: (context, r, _) {
                  ctx = context;
                  ref = r;
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await openExternalUrl(ctx, ref, 'http://evil.example/');
      expect(tester.takeException(), isNull);
    });
  });
}
