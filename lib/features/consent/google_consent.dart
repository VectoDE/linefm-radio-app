import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/features/consent/consent_dialog_frame.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/services/analytics/google_analytics.dart';
import 'package:linefm_radio/services/analytics/google_analytics_bridge.dart';
import 'package:material_ui/material_ui.dart';

/// Bridge to web/analytics.js; tests override it.
final googleAnalyticsBridgeProvider = Provider<GoogleAnalyticsBridge>(
  (ref) => createGoogleAnalyticsBridge(),
);

/// Is reach measurement with Google active (web and valid ID)? Tests
/// override the provider because `kIsWeb` is always false there.
final googleAnalyticsEnabledProvider = Provider<bool>(
  (ref) => ref.watch(appConfigProvider).googleAnalyticsConfigured,
);

/// Consent "Reach measurement with Google" (web only), separate from
/// "Statistics and error reports". `null` = not configured or not yet
/// decided. Default is declined: without consent nothing loads from Google.
class GoogleConsentNotifier extends Notifier<bool?> {
  @override
  bool? build() {
    if (!ref.watch(googleAnalyticsEnabledProvider)) return null;
    final config = ref.read(appConfigProvider);
    final bridge = ref.read(googleAnalyticsBridgeProvider)
      ..configure(gtmId: config.validGtmId, ga4Id: config.validGa4Id);
    return bridge.decision;
  }

  void set({required bool value}) {
    if (!ref.read(googleAnalyticsEnabledProvider)) return;
    final bridge = ref.read(googleAnalyticsBridgeProvider);
    value ? bridge.grant() : bridge.deny();
    state = value;
  }

  /// "Clear storage": forget the decision, remove cookies.
  void reset() {
    ref.read(googleAnalyticsBridgeProvider).reset();
    state = null;
  }
}

final googleConsentProvider = NotifierProvider<GoogleConsentNotifier, bool?>(
  GoogleConsentNotifier.new,
);

/// Should the Google dialog appear?
bool shouldAskGoogleConsent({
  required bool configured,
  required bool? decision,
}) => configured && decision == null;

/// Consent text: names Google as recipient, the US transfer (DPF)
/// and the purpose. Paragraphs separated by a blank line.
String googleConsentText(AppLocalizations l10n) => <String>[
  l10n.googleConsentIntro,
  l10n.googleConsentRecipient,
  l10n.googleConsentTransfer,
  l10n.googleConsentOutro,
].join('\n\n');

/// Result: `true` = allowed, `false` = declined, `null` = no choice.
Future<bool?> showGoogleConsentDialog(BuildContext context) => showDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (_) => const GoogleConsentDialog(),
);

/// Equal buttons, nothing preselected (like the telemetry dialog).
class GoogleConsentDialog extends StatelessWidget {
  const GoogleConsentDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ConsentDialogFrame(
      title: l10n.googleConsentTitle,
      text: googleConsentText(l10n),
    );
  }
}
