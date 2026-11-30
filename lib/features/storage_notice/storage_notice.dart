import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/navigation.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/features/legal/legal_document.dart';
import 'package:linefm_radio/features/legal/legal_screen.dart';
import 'package:linefm_radio/features/settings/platform_info.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/theme/typography.dart';
import 'package:material_ui/material_ui.dart';

/// Storage notice as a banner, in the browser only (decision of 21.11.2026
/// replaces decision 39). In the app and on desktop a popup shows the notice
/// instead (`StorageNoticeDialog`), the banner stays empty there.
/// Factual wording: what is stored and why.
///
/// Appears in the browser as long as the storage confirmation is missing. "Understood"
/// sets it, "Clear storage" in the settings resets it. The
/// shell places the widget at the bottom edge above the navigation (69 dp +
/// 12 dp gap, max. 760 dp wide).
class StorageNotice extends ConsumerWidget {
  const StorageNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final confirmed = ref.watch(storageConsentProvider);
    final isWeb = ref.watch(platformInfoProvider).isWeb;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: reduce ? Duration.zero : LinefmMetrics.medium,
      switchInCurve: Curves.easeOut,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SizeTransition(sizeFactor: animation, child: child),
      ),
      child: confirmed || !isWeb
          ? const SizedBox.shrink(key: ValueKey<String>('storage-notice-off'))
          : const _NoticeCard(key: ValueKey<String>('storage-notice-on')),
    );
  }
}

class _NoticeCard extends ConsumerWidget {
  const _NoticeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = context.linefm;
    final text = l10n.storageNoticeBodyWeb;

    const compactButton = ButtonStyle(
      minimumSize: WidgetStatePropertyAll<Size>(
        Size(0, LinefmMetrics.minTarget),
      ),
      padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: LinefmSpace.md),
      ),
      visualDensity: VisualDensity.compact,
      tapTargetSize: MaterialTapTargetSize.padded,
    );
    final privacy = TextButton(
      onPressed: () => openLegal(context, LegalKind.privacy),
      style: TextButton.styleFrom(foregroundColor: c.text).merge(compactButton),
      child: Text(l10n.storageNoticePrivacy),
    );
    final dismiss = OutlinedButton(
      onPressed: () =>
          ref.read(storageConsentProvider.notifier).set(value: true),
      style: compactButton,
      child: Text(l10n.storageNoticeDismiss),
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: DecoratedBox(
          // Opaque: cards and tickers must not show through.
          decoration: BoxDecoration(
            color: c.surface,
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(LinefmMetrics.radiusCard),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: c.noticeShadow,
                blurRadius: 26,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              LinefmSpace.lg,
              LinefmSpace.sm,
              LinefmSpace.sm,
              LinefmSpace.sm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                LayoutBuilder(
                  builder: (context, box) {
                    // Live region only around the text, not around the buttons.
                    final copy = Semantics(
                      container: true,
                      liveRegion: true,
                      child: Text(
                        text,
                        style: LinefmText.notice.copyWith(color: c.text),
                      ),
                    );
                    if (box.maxWidth < 400) {
                      // Phones (320 to 399 dp): the text takes the full width and
                      // the buttons share one row below it. A side column left
                      // the text ~165 dp wide and nine lines tall, covering most
                      // of the list.
                      return Column(
                        key: const ValueKey<String>('storage-notice-stacked'),
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.only(
                              top: LinefmSpace.xs,
                              right: LinefmSpace.sm,
                            ),
                            child: copy,
                          ),
                          Wrap(
                            alignment: WrapAlignment.end,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: LinefmSpace.sm,
                            children: <Widget>[privacy, dismiss],
                          ),
                        ],
                      );
                    }
                    if (box.maxWidth < 520) {
                      // Narrow: text on the left, the two buttons on the right
                      // stacked. This saves a whole line compared to text
                      // above buttons.
                      return Row(
                        children: <Widget>[
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: LinefmSpace.sm,
                              ),
                              child: copy,
                            ),
                          ),
                          const SizedBox(width: LinefmSpace.sm),
                          IntrinsicWidth(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[dismiss, privacy],
                            ),
                          ),
                        ],
                      );
                    }
                    return Row(
                      children: <Widget>[
                        Expanded(child: copy),
                        const SizedBox(width: LinefmSpace.lg),
                        privacy,
                        const SizedBox(width: LinefmSpace.sm),
                        dismiss,
                      ],
                    );
                  },
                ),
                const _PreloadChoice(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Link to the opt-in "preload streams" in the settings (web). The notice
/// itself offers no choice: acknowledging it is not consent.
class _PreloadChoice extends ConsumerWidget {
  const _PreloadChoice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = context.linefm;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: MergeSemantics(
        child: Semantics(
          link: true,
          child: TextButton(
            key: const ValueKey<String>('storage-notice-preload'),
            onPressed: () {
              ref
                  .read(settingsFocusProvider.notifier)
                  .request(preloadStreamsRow);
              ref.read(navigationProvider.notifier).go(AppScreen.settings);
            },
            style: TextButton.styleFrom(
              foregroundColor: c.text,
              minimumSize: const Size(
                LinefmMetrics.minTarget,
                LinefmMetrics.minTarget,
              ),
              padding: const EdgeInsets.symmetric(horizontal: LinefmSpace.sm),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.standard,
            ),
            child: Text(
              l10n.preloadStreamsLink,
              style: const TextStyle(decoration: TextDecoration.underline),
            ),
          ),
        ),
      ),
    );
  }
}
