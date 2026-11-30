import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/features/consent/consent_dialog_frame.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot.dart';
import 'package:linefm_radio/services/trustpilot/trustpilot_bridge.dart';
import 'package:material_ui/material_ui.dart';

/// Bridge to the TrustBox in the web version; tests override it.
final trustpilotBridgeProvider = Provider<TrustpilotBridge>(
  (ref) => createTrustpilotBridge(),
);

/// Is the TrustBox active (web, profile and widget IDs from
/// config/trustpilot.yaml)? Tests override the provider because `kIsWeb` is
/// always false there.
final trustpilotWidgetEnabledProvider = Provider<bool>(
  (ref) => ref.watch(appConfigProvider).trustpilotWidgetConfigured,
);

/// Consent "Reviews from Trustpilot" (web only), separate from all other
/// consents. `null` = not configured or not yet decided. Default is
/// declined: without consent nothing loads from Trustpilot, only the plain
/// profile link is shown.
class TrustpilotConsentNotifier extends Notifier<bool?> {
  @override
  bool? build() {
    if (!ref.watch(trustpilotWidgetEnabledProvider)) return null;
    return ref.read(trustpilotBridgeProvider).decision;
  }

  void set({required bool value}) {
    if (!ref.read(trustpilotWidgetEnabledProvider)) return;
    final bridge = ref.read(trustpilotBridgeProvider);
    value ? bridge.grant() : bridge.deny();
    state = value;
  }

  /// "Clear storage": forget the decision.
  void reset() {
    ref.read(trustpilotBridgeProvider).reset();
    state = null;
  }
}

final trustpilotConsentProvider =
    NotifierProvider<TrustpilotConsentNotifier, bool?>(
      TrustpilotConsentNotifier.new,
    );

/// Should the Trustpilot dialog appear?
bool shouldAskTrustpilotConsent({
  required bool configured,
  required bool? decision,
}) => configured && decision == null;

/// Consent text: names Trustpilot as recipient, the processing outside the
/// EU and the purpose. Paragraphs separated by a blank line.
String trustpilotConsentText(AppLocalizations l10n) => <String>[
  l10n.trustpilotConsentIntro,
  l10n.trustpilotConsentRecipient,
  l10n.trustpilotConsentTransfer,
  l10n.trustpilotConsentOutro,
].join('\n\n');

/// Result: `true` = allowed, `false` = declined, `null` = no choice.
Future<bool?> showTrustpilotConsentDialog(BuildContext context) =>
    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const TrustpilotConsentDialog(),
    );

/// Equal buttons, nothing preselected (like the other consent dialogs).
class TrustpilotConsentDialog extends StatelessWidget {
  const TrustpilotConsentDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ConsentDialogFrame(
      title: l10n.trustpilotConsentTitle,
      text: trustpilotConsentText(l10n),
    );
  }
}
