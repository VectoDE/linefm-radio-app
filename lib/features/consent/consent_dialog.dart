import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/config/app_config.dart';
import 'package:linefm_radio/features/consent/consent_dialog_frame.dart';
import 'package:linefm_radio/features/consent/google_consent.dart';
import 'package:linefm_radio/features/consent/trustpilot_consent.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/features/storage_notice/storage_notice_dialog.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Should the consent dialog appear? Only if telemetry is configured
/// (`telemetry.consentRequired`) and nothing has been decided yet.
bool shouldAskTelemetryConsent({
  required bool consentRequired,
  required bool? decision,
}) => consentRequired && decision == null;

/// Consent text from the active providers: names only the
/// services that are actually configured in [config]; for Firebase additionally
/// Google as recipient and the US transfer (EU-US Data Privacy
/// Framework). Paragraphs separated by a blank line.
String telemetryConsentText(AppLocalizations l10n, AppConfig config) {
  final services = <String>[
    if (config.umamiConfigured) l10n.consentServiceUmami,
    if (config.sentryConfigured) l10n.consentServiceSentry,
    if (config.firebaseConfigured) l10n.consentServiceFirebase,
  ];
  return <String>[
    l10n.consentIntro,
    if (services.isNotEmpty) l10n.consentRecipients(services.join(', ')),
    if (config.firebaseConfigured) l10n.consentFirebaseTransfer,
    l10n.consentOutro,
  ].join('\n\n');
}

/// Frame around the app: controls the dialogs at start one after the other, never two
/// at once. As soon as the first frame is up (the loading screen still lies
/// above it and fades out afterwards):
///
/// 1. App and desktop: storage notice as a popup ([showStorageNoticeDialog]),
///    until confirmed. In the browser this step is skipped, the shell's
///    banner is shown there.
/// 2. Consent dialog "Statistics and error reports".
/// 3. Separately: "Reach measurement with Google" (web only with
///    GTM_ID/GA4_MEASUREMENT_ID).
/// 4. Separately: "Reviews from Trustpilot" (web only with a profile and
///    widget IDs in config/trustpilot.yaml).
///
/// If "Clear storage" resets the confirmation, the popup appears
/// again immediately (app and desktop).
///
/// Without configured telemetry nothing happens (no dialog, no call).
/// If the user closes the dialog without a choice (back/Esc), it counts as
/// "not decided": nothing is sent, the next start asks
/// again. The shell inserts the widget as parent of [child].
class TelemetryConsentGate extends ConsumerStatefulWidget {
  const TelemetryConsentGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<TelemetryConsentGate> createState() =>
      _TelemetryConsentGateState();
}

class _TelemetryConsentGateState extends ConsumerState<TelemetryConsentGate> {
  bool _asked = false;
  bool _noticeOpen = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual<bool>(storageConsentProvider, (previous, next) {
      // After "Clear storage" require the notice again.
      if (_asked && !next) unawaited(_askStorageNotice());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAsk());
  }

  /// Storage notice as a popup (app and desktop only). Closes only with
  /// "Understood"; only then is the confirmation remembered.
  Future<void> _askStorageNotice() async {
    if (!mounted || _noticeOpen) return;
    final show = shouldShowStorageNoticeDialog(
      platform: ref.read(platformInfoProvider),
      confirmed: ref.read(storageConsentProvider),
    );
    if (!show) return;
    _noticeOpen = true;
    try {
      final confirmed = await showStorageNoticeDialog(context);
      if (!mounted || confirmed != true) return;
      await ref.read(storageConsentProvider.notifier).set(value: true);
    } finally {
      _noticeOpen = false;
    }
  }

  Future<void> _maybeAsk() async {
    if (!mounted || _asked) return;
    _asked = true;
    await _askStorageNotice();
    if (!mounted) return;
    final ask = shouldAskTelemetryConsent(
      consentRequired: ref.read(telemetryProvider).consentRequired,
      decision: ref.read(telemetryConsentProvider),
    );
    if (ask) {
      final answer = await showTelemetryConsentDialog(context);
      if (!mounted) return;
      if (answer != null) {
        await ref.read(telemetryConsentProvider.notifier).set(value: answer);
      }
    }
    // Afterwards, separately: reach measurement with Google (web only with IDs).
    if (!mounted) return;
    final askGoogle = shouldAskGoogleConsent(
      configured: ref.read(googleAnalyticsEnabledProvider),
      decision: ref.read(googleConsentProvider),
    );
    if (askGoogle) {
      final google = await showGoogleConsentDialog(context);
      if (!mounted) return;
      if (google != null) {
        ref.read(googleConsentProvider.notifier).set(value: google);
      }
    }
    // Last, separately: reviews from Trustpilot (web only with widget IDs).
    final askTrustpilot = shouldAskTrustpilotConsent(
      configured: ref.read(trustpilotWidgetEnabledProvider),
      decision: ref.read(trustpilotConsentProvider),
    );
    if (!askTrustpilot) return;
    final trustpilot = await showTrustpilotConsentDialog(context);
    if (trustpilot == null || !mounted) return;
    ref.read(trustpilotConsentProvider.notifier).set(value: trustpilot);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Shows the dialog. Result: `true` = allowed, `false` = declined,
/// `null` = closed without a choice.
///
/// Both answers are designed equally (same button type, same
/// size, nothing preselected, no emphasis).
Future<bool?> showTelemetryConsentDialog(BuildContext context) =>
    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const TelemetryConsentDialog(),
    );

class TelemetryConsentDialog extends ConsumerWidget {
  const TelemetryConsentDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ConsentDialogFrame(
      title: l10n.consentTitle,
      text: telemetryConsentText(l10n, ref.watch(appConfigProvider)),
    );
  }
}
