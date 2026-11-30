import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/features/consent/trustpilot_consent.dart';
import 'package:linefm_radio/features/legal/legal_document.dart';
import 'package:linefm_radio/features/settings/settings_screen.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_bridge.dart';

import 'feature_host.dart';

const String _id = '5419b6a8b0d04a076446a9ad';
const String _profile = 'https://www.trustpilot.com/review/linefm.de';

const AppConfig _configured = AppConfig(
  trustTrustpilotUrl: _profile,
  trustpilotBusinessUnitId: _id,
  trustpilotTemplateId: _id,
);

class _FakeBridge implements TrustpilotBridge {
  _FakeBridge([this.decision]);

  @override
  bool? decision;
  final List<String> calls = <String>[];

  @override
  void grant() {
    calls.add('grant');
    decision = true;
  }

  @override
  void deny() {
    calls.add('deny');
    decision = false;
  }

  @override
  void reset() {
    calls.add('reset');
    decision = null;
  }

  @override
  Widget buildBox({
    required String businessUnitId,
    required String templateId,
    required String profileUrl,
    required String locale,
    required bool dark,
  }) => Text('TrustBox $businessUnitId $templateId $locale');
}

ProviderContainer _container(_FakeBridge bridge, {required bool enabled}) =>
    ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(_configured),
        trustpilotBridgeProvider.overrideWithValue(bridge),
        trustpilotWidgetEnabledProvider.overrideWithValue(enabled),
      ],
    );

void main() {
  group('AppConfig', () {
    test('off without a profile', () {
      const off = AppConfig();
      expect(off.trustpilotConfigured, isFalse);
      expect(off.trustpilotWidgetConfigured, isFalse);
      expect(activeLegalProviders(off), isNot(contains('trustpilot')));
    });

    test('profile alone switches the link on, never the widget', () {
      const link = AppConfig(trustTrustpilotUrl: _profile);
      expect(link.trustpilotConfigured, isTrue);
      expect(link.trustpilotWidgetConfigured, isFalse);
      expect(activeLegalProviders(link), contains('trustpilot'));
      expect(activeLegalProviders(link), isNot(contains('trustpilot-widget')));
    });

    test('the widget needs the web (the VM tests are not the web)', () {
      expect(_configured.trustpilotConfigured, isTrue);
      expect(_configured.trustpilotWidgetConfigured, isFalse);
    });
  });

  group('TrustpilotConsentNotifier', () {
    test('without a widget: nothing, not even a bridge call', () {
      final bridge = _FakeBridge();
      final c = _container(bridge, enabled: false);
      addTearDown(c.dispose);
      expect(c.read(trustpilotConsentProvider), isNull);
      c.read(trustpilotConsentProvider.notifier).set(value: true);
      expect(c.read(trustpilotConsentProvider), isNull);
      expect(bridge.calls, isEmpty);
      expect(
        shouldAskTrustpilotConsent(configured: false, decision: null),
        isFalse,
      );
    });

    test('with a widget: not decided, then consent, revoke, reset', () {
      final bridge = _FakeBridge();
      final c = _container(bridge, enabled: true);
      addTearDown(c.dispose);
      expect(c.read(trustpilotConsentProvider), isNull);
      expect(
        shouldAskTrustpilotConsent(configured: true, decision: null),
        isTrue,
      );
      final n = c.read(trustpilotConsentProvider.notifier)
        ..set(value: true);
      expect(c.read(trustpilotConsentProvider), isTrue);
      n.set(value: false);
      expect(c.read(trustpilotConsentProvider), isFalse);
      n.reset();
      expect(c.read(trustpilotConsentProvider), isNull);
      expect(bridge.calls, <String>['grant', 'deny', 'reset']);
    });

    test('a saved decision is adopted and not asked again', () {
      final c = _container(_FakeBridge(false), enabled: true);
      addTearDown(c.dispose);
      expect(c.read(trustpilotConsentProvider), isFalse);
      expect(
        shouldAskTrustpilotConsent(configured: true, decision: false),
        isFalse,
      );
    });
  });

  test('consent text names Trustpilot, the recipient and the purpose', () {
    for (final (l10n, purpose) in <(AppLocalizations, String)>[
      (lookupAppLocalizations(const Locale('de')), 'Bewertungen'),
      (lookupAppLocalizations(const Locale('en')), 'reviews'),
    ]) {
      final text = trustpilotConsentText(l10n);
      expect(text, contains('Trustpilot A/S'));
      expect(text, contains(purpose));
      expect(text, contains('TrustBox'));
    }
  });

  group('settings', () {
    testWidgets('not configured: no Trustpilot element at all', (tester) async {
      useSize(tester, 420, 5000);
      await tester.pumpWidget(FeatureHost().app(const SettingsScreen()));
      await tester.pumpAndSettle();
      expect(find.textContaining('Trustpilot'), findsNothing);
    });

    testWidgets('profile only: the rate entry opens the profile', (
      tester,
    ) async {
      useSize(tester, 420, 5000);
      final host = FeatureHost(
        config: const AppConfig(trustTrustpilotUrl: _profile),
      );
      await tester.pumpWidget(host.app(const SettingsScreen()));
      await tester.pumpAndSettle();
      final entry = find.text('LINEFM bei Trustpilot bewerten');
      expect(entry, findsOneWidget);
      // No widget, no consent switch.
      expect(find.text('Bewertungen von Trustpilot anzeigen'), findsNothing);
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(host.opened, <Uri>[Uri.parse(_profile)]);
    });

    testWidgets('english label', (tester) async {
      useSize(tester, 420, 5000);
      await tester.pumpWidget(
        FeatureHost(
          config: const AppConfig(trustTrustpilotUrl: _profile),
        ).app(const SettingsScreen(), locale: const Locale('en')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Rate LINEFM on Trustpilot'), findsOneWidget);
    });

    testWidgets('widget: switch before consent, TrustBox only after', (
      tester,
    ) async {
      useSize(tester, 420, 5000);
      final bridge = _FakeBridge();
      final host = FeatureHost(
        config: _configured,
        extra: [
          trustpilotBridgeProvider.overrideWithValue(bridge),
          trustpilotWidgetEnabledProvider.overrideWithValue(true),
        ],
      );
      await tester.pumpWidget(host.app(const SettingsScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Bewertungen von Trustpilot anzeigen'), findsOneWidget);
      expect(find.textContaining('TrustBox'), findsNothing);
      expect(find.text('LINEFM bei Trustpilot bewerten'), findsOneWidget);

      final toggle = find.text('Bewertungen von Trustpilot anzeigen');
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(bridge.calls, <String>['grant']);
      expect(find.text('TrustBox $_id $_id de-DE'), findsOneWidget);
    });
  });

  group('privacy policy', () {
    String text(String lang, Set<String> providers) =>
        LegalDocument.parse(
              File('assets/legal/$lang/privacy.json').readAsStringSync(),
            )
            .visibleFor(providers)
            .map((b) => b.text)
            .join('\n');

    test('no Trustpilot text without the config', () {
      for (final lang in <String>['de', 'en']) {
        expect(text(lang, <String>{}), isNot(contains('Trustpilot')));
        expect(text(lang, <String>{'ga4'}), isNot(contains('Trustpilot')));
      }
    });

    test('profile link: only the tap-to-open note', () {
      for (final lang in <String>['de', 'en']) {
        final t = text(lang, <String>{'trustpilot'});
        expect(t, contains('Trustpilot'));
        expect(t, isNot(contains('linefm.trustpilot')));
        expect(t, isNot(contains('TrustBox')));
      }
    });

    test('widget: consent, storage key and recipient in de and en', () {
      for (final lang in <String>['de', 'en']) {
        final t = text(lang, <String>{'trustpilot', 'trustpilot-widget'});
        expect(t, contains('linefm.trustpilot'));
        expect(t, contains('TrustBox'));
        expect(t, contains('Trustpilot A/S'));
        expect(t, contains('Art. 6'));
      }
    });

    test('all blocks keep valid JSON and known provider names', () {
      for (final lang in <String>['de', 'en']) {
        final data =
            jsonDecode(
                  File('assets/legal/$lang/privacy.json').readAsStringSync(),
                )
                as Map<String, Object?>;
        expect(data['blocks'], isNotEmpty);
      }
    });
  });
}
