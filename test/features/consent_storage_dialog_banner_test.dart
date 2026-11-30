import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/features/consent/consent_dialog.dart';
import 'package:linefm_radio/features/settings/clear_storage.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/features/storage_notice/storage_notice.dart';
import 'package:linefm_radio/features/storage_notice/storage_notice_dialog.dart';
import 'package:material_ui/material_ui.dart';

import 'consent_storage_helpers.dart';
import 'feature_host.dart';

void main() {
  group('consent dialog', () {
    test('shouldAskTelemetryConsent', () {
      expect(
        shouldAskTelemetryConsent(consentRequired: false, decision: null),
        isFalse,
      );
      expect(
        shouldAskTelemetryConsent(consentRequired: true, decision: null),
        isTrue,
      );
      expect(
        shouldAskTelemetryConsent(consentRequired: true, decision: true),
        isFalse,
      );
      expect(
        shouldAskTelemetryConsent(consentRequired: true, decision: false),
        isFalse,
      );
    });

    testWidgets('without configured telemetry no dialog appears', (
      tester,
    ) async {
      final host = confirmedHost();
      await tester.pumpWidget(
        host.app(const TelemetryConsentGate(child: Text('App'))),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('with telemetry it appears, both buttons equal', (
      tester,
    ) async {
      final host = confirmedHost(config: telemetryConfig);
      await tester.pumpWidget(
        host.app(const TelemetryConsentGate(child: Text('App'))),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Statistik und Fehlerberichte'), findsOneWidget);

      final allow = find.widgetWithText(OutlinedButton, 'Erlauben');
      final decline = find.widgetWithText(OutlinedButton, 'Ablehnen');
      expect(allow, findsOneWidget);
      expect(decline, findsOneWidget);
      // Same size, same button type, no preselection.
      expect(tester.getSize(allow), tester.getSize(decline));
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('Allow saves the consent', (tester) async {
      final host = confirmedHost(config: telemetryConfig);
      await tester.pumpWidget(
        host.app(const TelemetryConsentGate(child: Text('App'))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Erlauben'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(host.prefs.readTelemetryConsent(), isTrue);
    });

    testWidgets('Decline saves false', (tester) async {
      final host = confirmedHost(config: telemetryConfig);
      await tester.pumpWidget(
        host.app(const TelemetryConsentGate(child: Text('App'))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ablehnen'));
      await tester.pumpAndSettle();
      expect(host.prefs.readTelemetryConsent(), isFalse);
    });

    testWidgets('already decided: no asking again', (tester) async {
      final host = confirmedHost(config: telemetryConfig);
      await host.prefs.writeTelemetryConsent(value: false);
      await tester.pumpWidget(
        host.app(const TelemetryConsentGate(child: Text('App'))),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('privacy link opens the legal text', (tester) async {
      final host = confirmedHost(
        config: telemetryConfig,
        legalLoader: (p) async => '{"title":"DS","updated":"","blocks":[{"type":"h1","text":"Datenschutz-Seite"}]}',
      );
      await tester.pumpWidget(
        host.app(const TelemetryConsentGate(child: Text('App'))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mehr in der Datenschutzerklärung'));
      await tester.pumpAndSettle();
      expect(find.text('DATENSCHUTZ-SEITE'), findsOneWidget);
    });
  });

  group('storage notice as a banner (web only)', () {
    testWidgets('browser: banner with web wording, no popup', (tester) async {
      final host = FeatureHost(platform: web);
      await tester.pumpWidget(
        host.app(const TelemetryConsentGate(child: StorageNotice())),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'LINEFM Radio speichert Einstellungen, Favoriten, den zuletzt '
          'gehörten Sender sowie zuletzt gespielte Titel in diesem Browser, damit die App sie beim nächsten '
          'Start kennt. Eine selbst gewählte Sprache bleibt immer gespeichert.',
        ),
        findsOneWidget,
      );
      expect(find.text('Verstanden'), findsOneWidget);
      expect(find.text('Datenschutz'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(StorageNoticeDialog), findsNothing);
    });

    testWidgets('app and desktop: no banner', (tester) async {
      for (final p in TargetPlatform.values) {
        final host = FeatureHost(
          platform: PlatformInfo(isWeb: false, platform: p),
        );
        await tester.pumpWidget(host.app(const StorageNotice()));
        await tester.pump();
        expect(find.text('Verstanden'), findsNothing, reason: '$p');
        expect(find.byType(StorageNotice), findsOneWidget);
      }
    });

    testWidgets('Understood confirms and hides', (tester) async {
      final host = FeatureHost(platform: web);
      await tester.pumpWidget(host.app(const StorageNotice()));
      await tester.pump();
      await tester.tap(find.text('Verstanden'));
      await tester.pumpAndSettle();
      expect(host.prefs.storageConsent, isTrue);
      expect(find.text('Verstanden'), findsNothing);
    });

    testWidgets('already confirmed: nothing to see', (tester) async {
      final host = FeatureHost(platform: web);
      await host.prefs.setStorageConsent(value: true);
      await tester.pumpWidget(host.app(const StorageNotice()));
      await tester.pumpAndSettle();
      expect(find.text('Verstanden'), findsNothing);
    });

    testWidgets('clearing storage brings the banner back', (tester) async {
      final host = FeatureHost(config: telemetryConfig, platform: web);
      await host.prefs.setStorageConsent(value: true);
      await host.prefs.writeTelemetryConsent(value: true);
      late WidgetRef captured;
      await tester.pumpWidget(
        host.app(
          Consumer(
            builder: (context, ref, _) {
              captured = ref;
              return const StorageNotice();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Verstanden'), findsNothing);

      await clearAppStorage(captured);
      await tester.pumpAndSettle();
      expect(find.text('Verstanden'), findsOneWidget);
      expect(host.prefs.storageConsent, isFalse);
      expect(host.prefs.readTelemetryConsent(), isNull);
    });
  });
}
