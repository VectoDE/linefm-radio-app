import 'package:linefm_radio/features/legal/legal_document.dart';
import 'package:linefm_radio/features/legal/legal_screen.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/theme/typography.dart';
import 'package:linefm_radio/ui/widgets/named_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Should the storage notice appear as a popup? Only in the app and on
/// desktop (not in the browser, where the banner is) and as long as it is not
/// confirmed.
bool shouldShowStorageNoticeDialog({
  required PlatformInfo platform,
  required bool confirmed,
}) => !platform.isWeb && !confirmed;

/// Shows the storage notice as a popup. The result is only `true`: the popup
/// closes only via "Understood". Tapping next to the popup,
/// Android back (also the preview gesture) and Esc do not close it, so that
/// the confirmation does not silently fail and the notice would
/// come again at the next start.
Future<bool?> showStorageNoticeDialog(BuildContext context) => showDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (_) => const StorageNoticeDialog(),
);

/// Content of the popup: title, text with "on this device", link
/// "Privacy" and the button "Understood".
class StorageNoticeDialog extends StatelessWidget {
  const StorageNoticeDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.linefm;
    const targetStyle = ButtonStyle(
      minimumSize: WidgetStatePropertyAll<Size>(
        Size(LinefmMetrics.minTarget, LinefmMetrics.minTarget),
      ),
    );
    return PopScope(
      // Discard back/Esc/preview gesture: only "Understood" closes.
      canPop: false,
      child: NamedDialog(
        label: l10n.storageNoticeTitle,
        child: AlertDialog(
          semanticLabel: l10n.storageNoticeTitle,
          // At 200 % text the content scrolls instead of being cut off.
          scrollable: true,
          title: Semantics(header: true, child: Text(l10n.storageNoticeTitle)),
          content: Text(
            l10n.storageNoticeBodyDevice,
            style: LinefmText.listTitle.copyWith(color: c.text, height: 1.55),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(
            LinefmSpace.xl,
            0,
            LinefmSpace.xl,
            LinefmSpace.gutter,
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => openLegal(context, LegalKind.privacy),
              style: targetStyle,
              child: Text(l10n.storageNoticePrivacy),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: targetStyle,
              child: Text(l10n.storageNoticeDismiss),
            ),
          ],
        ),
      ),
    );
  }
}
