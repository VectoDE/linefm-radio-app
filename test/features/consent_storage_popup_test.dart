import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/features/consent/consent_dialog.dart';
import 'package:linefm_radio/features/settings/clear_storage.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/features/storage_notice/storage_notice_dialog.dart';
import 'package:material_ui/material_ui.dart';

import 'consent_storage_helpers.dart';
import 'feature_host.dart';

void main() {
  group('storage notice as a popup (app and desktop)', () {
    Future<void> pumpGate(WidgetTester tester, FeatureHost host) async {
      await tester.pumpWidget(
        host.app(const TelemetryConsentGate(child: Text('App'))),
      );
      await tester.pumpAndSettle();
    }

    test('shouldShowStorageNoticeDialog', () {
      const native = PlatformInfo(
        isWeb: false,
        platform: TargetPlatform.windows,
      );
      expect(
        shouldShowStorageNoticeDialog(platform: native, confirmed: false),
        isTrue,
      );
      expect(
        shouldShowStorageNoticeDialog(platform: native, confirmed: true),
        isFalse,
      );
      expect(
        shouldShowStorageNoticeDialog(platform: web, confirmed: false),
        isFalse,
      );
    });

    testWidgets('appears on every non-web platform with title and text', (
      tester,
    ) async {
      for (final p in TargetPlatform.values) {
        final host = FeatureHost(
          platform: PlatformInfo(isWeb: false, platform: p),
        );
        await pumpGate(tester, host);
        expect(find.byType(StorageNoticeDialog), findsOneWidget, reason: '$p');
        expect(find.text('Speicher auf diesem Gerät'), findsOneWidget);
        expect(
          find.text(
            'LINEFM Radio speichert Einstellungen, Favoriten, den zuletzt '
            'gehörten Sender sowie zuletzt gespielte Titel auf diesem Gerät, damit die App sie beim '
            'nächsten Start kennt. Eine selbst gewählte Sprache bleibt immer gespeichert.',
          ),
          findsOneWidget,
        );
        expect(find.text('Datenschutz'), findsOneWidget);
        expect(find.text('Verstanden'), findsOneWidget);
      }
    });

    testWidgets('browser: no popup', (tester) async {
      await pumpGate(tester, FeatureHost(platform: web));
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('Understood closes and remembers permanently', (tester) async {
      final host = FeatureHost();
      await pumpGate(tester, host);
      await tester.tap(find.text('Verstanden'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(host.prefs.storageConsent, isTrue);

      // New start with the same settings: no popup anymore.
      final again = FeatureHost(prefs: host.prefs);
      await pumpGate(tester, again);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('tap outside, Esc and back do not close', (tester) async {
      final host = FeatureHost();
      await pumpGate(tester, host);

      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(find.byType(StorageNoticeDialog), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(StorageNoticeDialog), findsOneWidget);

      // Android back and the preview gesture end up in maybePop.
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      await navigator.maybePop();
      await tester.pumpAndSettle();
      expect(find.byType(StorageNoticeDialog), findsOneWidget);
      expect(host.prefs.storageConsent, isFalse);
    });

    testWidgets('privacy opens the page, the notice stays open', (
      tester,
    ) async {
      final host = FeatureHost(
        legalLoader: (p) async => '{"title":"DS","updated":"","blocks":[{"type":"h1","text":"Datenschutz-Seite"}]}',
      );
      await pumpGate(tester, host);
      await tester.tap(find.text('Datenschutz'));
      await tester.pumpAndSettle();
      expect(find.text('DATENSCHUTZ-SEITE'), findsOneWidget);
      expect(host.prefs.storageConsent, isFalse);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      await navigator.maybePop();
      await tester.pumpAndSettle();
      expect(find.text('DATENSCHUTZ-SEITE'), findsNothing);
      expect(find.byType(StorageNoticeDialog), findsOneWidget);
      expect(host.prefs.storageConsent, isFalse);
    });

    testWidgets('order: first storage notice, then consent', (tester) async {
      final host = FeatureHost(config: telemetryConfig);
      await pumpGate(tester, host);
      // Only one dialog at a time.
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byType(StorageNoticeDialog), findsOneWidget);
      expect(find.text('Statistik und Fehlerberichte'), findsNothing);

      await tester.tap(find.text('Verstanden'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byType(StorageNoticeDialog), findsNothing);
      expect(find.text('Statistik und Fehlerberichte'), findsOneWidget);
      expect(host.prefs.storageConsent, isTrue);

      await tester.tap(find.text('Erlauben'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(host.prefs.readTelemetryConsent(), isTrue);
    });

    testWidgets('clear storage: popup appears again', (tester) async {
      final host = FeatureHost();
      await host.prefs.setStorageConsent(value: true);
      late WidgetRef captured;
      await tester.pumpWidget(
        host.app(
          TelemetryConsentGate(
            child: Consumer(
              builder: (context, ref, _) {
                captured = ref;
                return const Text('App');
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      await clearAppStorage(captured);
      await tester.pumpAndSettle();
      expect(find.byType(StorageNoticeDialog), findsOneWidget);
      expect(host.prefs.storageConsent, isFalse);
    });

    testWidgets('usable at 200 % font size, targets at least 48 dp', (
      tester,
    ) async {
      useSize(tester, 320, 480);
      final host = FeatureHost();
      await tester.pumpWidget(
        host.app(
          const MediaQuery(
            data: MediaQueryData(
              size: Size(320, 480),
              textScaler: TextScaler.linear(2),
            ),
            child: TelemetryConsentGate(child: Text('App')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final ok = find.widgetWithText(FilledButton, 'Verstanden');
      expect(ok, findsOneWidget);
      expect(tester.getSize(ok).height, greaterThanOrEqualTo(48));
      final privacy = find.widgetWithText(TextButton, 'Datenschutz');
      expect(tester.getSize(privacy).height, greaterThanOrEqualTo(48));
    });

    testWidgets('dialog has role and name', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpGate(tester, FeatureHost());
      SemanticsData? role;
      for (
        SemanticsNode? n = tester.getSemantics(find.byType(AlertDialog));
        n != null;
        n = n.parent
      ) {
        if (n.getSemanticsData().role == SemanticsRole.alertDialog) {
          role = n.getSemanticsData();
          break;
        }
      }
      expect(role, isNotNull);
      expect(role!.label, 'Speicher auf diesem Gerät');
      expect(role.flagsCollection.namesRoute, isTrue);
      handle.dispose();
    });
  });
}
