import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/features/legal/legal_screen.dart';
import 'package:linefm_radio/features/settings/about_section.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/features/settings/radiogruppe_logo.dart';
import 'package:linefm_radio/features/settings/settings_screen.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'feature_host.dart';

const String _doc =
    '{"title":"T","updated":"","blocks":[{"type":"p","text":"body"}]}';

void main() {
  final de = lookupAppLocalizations(const Locale('de'));

  group('versionText', () {
    test('a release shows build number and version', () {
      final text = versionText(
        de,
        const AppConfig(appVersion: '1.2.3', appCommit: 'abc1234'),
      );
      expect(text, contains('1.2.3'));
    });

    test('a development build names the commit or a question mark', () {
      expect(
        versionText(de, const AppConfig(appCommit: 'abc1234')),
        contains('abc1234'),
      );
      expect(versionText(de, const AppConfig()), contains('?'));
    });
  });

  testWidgets('the licence button opens the licence page', (tester) async {
    useSize(tester, 420, 3000);
    await tester.pumpWidget(
      FeatureHost().app(const SingleChildScrollView(child: AboutSection())),
    );
    await tester.pump();
    await tester.tap(find.text(de.aboutLicenses));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });

  testWidgets('semantic taps open the developer and the RadioGruppe link', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    useSize(tester, 420, 3000);
    final host = FeatureHost();
    await tester.pumpWidget(
      host.app(
        const SingleChildScrollView(
          child: Column(
            children: <Widget>[AboutSection(), RadioGruppeCredit()],
          ),
        ),
      ),
    );
    await tester.pump();
    for (final label in <String>[
      '${de.creditsDevelopedBy}. ${de.creditsDeveloperOpen}',
      de.radioGruppeOpen,
    ]) {
      tester.semantics.tap(find.semantics.byLabel(label));
      await tester.pump();
    }
    expect(host.opened.map((u) => u.toString()), <String>[
      developerUrl,
      radioGruppeUrl,
    ]);
    handle.dispose();
  });

  testWidgets('the RadioGruppe logo opens its site on tap', (tester) async {
    useSize(tester, 420, 3000);
    final host = FeatureHost();
    await tester.pumpWidget(host.app(const RadioGruppeCredit()));
    await tester.pump();
    await tester.tap(find.byType(InkWell));
    await tester.pump();
    expect(host.opened.single.toString(), radioGruppeUrl);
  });

  testWidgets('the footer privacy link opens the privacy policy', (
    tester,
  ) async {
    useSize(tester, 420, 3000);
    final host = FeatureHost(legalLoader: (path) async => _doc);
    await tester.pumpWidget(host.app(const SettingsScreen()));
    await tester.pump();
    final link = find.text(de.footerPrivacy);
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.byType(LegalScreen), findsOneWidget);
  });

  testWidgets('the trust links open their pages', (tester) async {
    useSize(tester, 420, 3000);
    final host = FeatureHost(
      config: const AppConfig(
        trustGridinsoftUrl: 'https://gridinsoft.com/website-check/linefm.de',
        trustTrustpilotUrl: 'https://www.trustpilot.com/review/linefm.de',
      ),
    );
    await tester.pumpWidget(
      host.app(const SingleChildScrollView(child: AboutSection())),
    );
    await tester.pump();
    await tester.tap(find.text(de.trustGridinsoft));
    await tester.tap(find.text(de.trustTrustpilot));
    expect(host.opened.map((u) => u.host), <String>[
      'gridinsoft.com',
      'www.trustpilot.com',
    ]);
  });

  group('PlatformInfo', () {
    test('platform flags follow the platform and the web switch', () {
      const android = PlatformInfo(
        isWeb: false,
        platform: TargetPlatform.android,
      );
      const web = PlatformInfo(isWeb: true, platform: TargetPlatform.android);
      const ios = PlatformInfo(isWeb: false, platform: TargetPlatform.iOS);
      expect(android.isAndroid, isTrue);
      expect(web.isAndroid, isFalse);
      expect(ios.isAndroid, isFalse);
      expect(ios.isIOS, isTrue);
      expect(android.isDesktop, isFalse);
    });
  });
}
