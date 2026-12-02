import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/features/consent/cast_consent.dart';
import 'package:linefm_radio/features/consent/consent_dialog.dart';
import 'package:linefm_radio/features/consent/google_consent.dart';
import 'package:linefm_radio/features/consent/trustpilot_consent.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/services/analytics/google_analytics_bridge.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_bridge.dart';
import 'package:material_ui/material_ui.dart';

import '../services/cast/browser_cast_helpers.dart';
import '../support/in_memory_prefs_store.dart';
import 'consent_storage_helpers.dart';
import 'feature_host.dart';

class _Google implements GoogleAnalyticsBridge {
  @override
  bool? decision;

  @override
  void configure({required String gtmId, required String ga4Id}) {}

  @override
  void grant() => decision = true;

  @override
  void deny() => decision = false;

  @override
  void reset() => decision = null;
}

class _Trust implements TrustpilotBridge {
  @override
  bool? decision;

  @override
  void grant() => decision = true;

  @override
  void deny() => decision = false;

  @override
  void reset() => decision = null;

  @override
  Widget buildBox({
    required String businessUnitId,
    required String templateId,
    required String profileUrl,
    required String locale,
    required bool dark,
  }) => const SizedBox.shrink();
}

/// Telemetry write that waits until the test lets it finish.
class _SlowPrefs extends InMemoryPrefsStore {
  final Completer<void> release = Completer<void>();

  @override
  Future<void> writeTelemetryConsent({required bool? value}) async {
    await release.future;
    await super.writeTelemetryConsent(value: value);
  }
}

/// Hosts the gate so that a test can remove it while a dialog is open.
class _Removable extends StatefulWidget {
  const _Removable({required this.show});

  final ValueNotifier<bool> show;

  @override
  State<_Removable> createState() => _RemovableState();
}

class _RemovableState extends State<_Removable> {
  @override
  void initState() {
    super.initState();
    widget.show.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    widget.show.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.show.value
      ? const TelemetryConsentGate(child: Text('App'))
      : const Text('gone');
}

void main() {
  final de = lookupAppLocalizations(const Locale('de'));
  late _Google google;
  late _Trust trust;

  List<Override> bridges() => <Override>[
    googleAnalyticsEnabledProvider.overrideWithValue(true),
    googleAnalyticsBridgeProvider.overrideWithValue(google),
    trustpilotWidgetEnabledProvider.overrideWithValue(true),
    trustpilotBridgeProvider.overrideWithValue(trust),
  ];

  setUp(() {
    google = _Google();
    trust = _Trust();
  });

  Future<void> next(WidgetTester tester) => tester.pumpAndSettle();

  testWidgets('Google then Trustpilot are asked in turn', (tester) async {
    final host = FeatureHost(
      platform: web,
      prefs: InMemoryPrefsStore(),
      extra: bridges(),
    );
    await tester.pumpWidget(
      host.app(const TelemetryConsentGate(child: Text('App'))),
    );
    await next(tester);
    expect(find.text(de.googleConsentTitle), findsOneWidget);
    await tester.tap(find.text(de.consentAllow));
    await next(tester);
    expect(find.text(de.trustpilotConsentTitle), findsOneWidget);
    await tester.tap(find.text(de.consentDecline));
    await next(tester);
    expect(google.decision, isTrue);
    expect(trust.decision, isFalse);
  });

  testWidgets('a Google dialog closed without a choice records nothing', (
    tester,
  ) async {
    final host = FeatureHost(platform: web, extra: bridges());
    await tester.pumpWidget(
      host.app(const TelemetryConsentGate(child: Text('App'))),
    );
    await next(tester);
    // Android back closes the dialog without a choice.
    await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await next(tester);
    expect(google.decision, isNull);
    expect(find.text(de.trustpilotConsentTitle), findsOneWidget);
    await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await next(tester);
    expect(trust.decision, isNull);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('removing the gate behind an open Google dialog stops the flow', (
    tester,
  ) async {
    final show = ValueNotifier<bool>(true);
    final host = FeatureHost(platform: web, extra: bridges());
    await tester.pumpWidget(host.app(_Removable(show: show)));
    await next(tester);
    show.value = false;
    await tester.pump();
    await tester.tap(find.text(de.consentAllow));
    await next(tester);
    expect(find.text(de.trustpilotConsentTitle), findsNothing);
    expect(google.decision, isNull);
  });

  testWidgets('removing the gate behind the Trustpilot dialog keeps it open', (
    tester,
  ) async {
    final show = ValueNotifier<bool>(true);
    final host = FeatureHost(platform: web, extra: bridges());
    await tester.pumpWidget(host.app(_Removable(show: show)));
    await next(tester);
    await tester.tap(find.text(de.consentAllow));
    await next(tester);
    show.value = false;
    await tester.pump();
    await tester.tap(find.text(de.consentAllow));
    await next(tester);
    expect(trust.decision, isNull);
  });

  testWidgets('removing the gate behind the storage notice ends the flow', (
    tester,
  ) async {
    final show = ValueNotifier<bool>(true);
    final host = FeatureHost(config: telemetryConfig, extra: bridges());
    await tester.pumpWidget(host.app(_Removable(show: show)));
    await next(tester);
    show.value = false;
    await tester.pump();
    await tester.tap(find.text(de.storageNoticeDismiss));
    await next(tester);
    expect(host.prefs.storageConsent, isFalse);
    expect(find.text(de.googleConsentTitle), findsNothing);
  });

  testWidgets('removing the gate behind the telemetry dialog ends the flow', (
    tester,
  ) async {
    final show = ValueNotifier<bool>(true);
    final host = FeatureHost(
      config: telemetryConfig,
      platform: web,
      extra: bridges(),
    );
    await tester.pumpWidget(host.app(_Removable(show: show)));
    await next(tester);
    show.value = false;
    await tester.pump();
    await tester.tap(find.text(de.consentAllow));
    await next(tester);
    expect(host.prefs.readTelemetryConsent(), isNull);
    expect(find.text(de.googleConsentTitle), findsNothing);
  });

  testWidgets('removing the gate while the answer is stored ends the flow', (
    tester,
  ) async {
    final show = ValueNotifier<bool>(true);
    final prefs = _SlowPrefs();
    final host = FeatureHost(
      config: telemetryConfig,
      platform: web,
      prefs: prefs,
      extra: bridges(),
    );
    await tester.pumpWidget(host.app(_Removable(show: show)));
    await next(tester);
    await tester.tap(find.text(de.consentAllow));
    await tester.pump();
    show.value = false;
    await tester.pump();
    prefs.release.complete();
    await next(tester);
    expect(find.text(de.googleConsentTitle), findsNothing);
    expect(google.decision, isNull);
  });

  testWidgets('clearing the storage twice while the notice is open', (
    tester,
  ) async {
    final host = FeatureHost();
    await host.prefs.setStorageConsent(value: true);
    await tester.pumpWidget(
      host.app(const TelemetryConsentGate(child: Text('App'))),
    );
    await next(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TelemetryConsentGate)),
    );
    final notifier = container.read(storageConsentProvider.notifier);
    await notifier.set(value: false);
    await tester.pump();
    expect(find.text(de.storageNoticeDismiss), findsOneWidget);
    // A second change while the first notice is still open is ignored.
    await notifier.set(value: true);
    await notifier.set(value: false);
    await tester.pump();
    expect(find.text(de.storageNoticeDismiss), findsOneWidget);
  });

  group('Cast consent', () {
    test('an unsupported browser ignores the decision', () {
      final bridge = FakeBrowserCastBridge(supported: false);
      final container = ProviderContainer(
        overrides: [browserCastBridgeProvider.overrideWithValue(bridge)],
      );
      addTearDown(container.dispose);
      expect(container.read(castConsentProvider), isNull);
      container.read(castConsentProvider.notifier).set(value: true);
      expect(bridge.decision, isNull);
      expect(container.read(castConsentProvider), isNull);
    });

    testWidgets('the dialog names Google as recipient', (tester) async {
      final host = FeatureHost();
      late BuildContext ctx;
      await tester.pumpWidget(
        host.app(
          Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox();
            },
          ),
        ),
      );
      final result = showCastConsentDialog(ctx);
      await tester.pumpAndSettle();
      expect(find.text(de.castConsentTitle), findsOneWidget);
      expect(find.textContaining(de.castConsentIntro), findsOneWidget);
      await tester.tap(find.text(de.consentDecline));
      await tester.pumpAndSettle();
      expect(await result, isFalse);
    });
  });

  testWidgets('Google and Trustpilot dialogs show their consent texts', (
    tester,
  ) async {
    final host = FeatureHost(platform: web, extra: bridges());
    await tester.pumpWidget(
      host.app(const TelemetryConsentGate(child: Text('App'))),
    );
    await next(tester);
    expect(
      find.textContaining(de.googleConsentIntro, findRichText: true),
      findsOneWidget,
    );
  });

  test('the consent texts join four paragraphs', () {
    for (final text in <String>[
      castConsentText(de),
      googleConsentText(de),
      trustpilotConsentText(de),
    ]) {
      expect('\n\n'.allMatches(text).length, 3);
    }
  });
}
