import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/update/app_version.dart';
import 'package:linefm_radio/core/update/update_policy.dart';
import 'package:linefm_radio/core/update/update_service.dart';
import 'package:linefm_radio/features/legal/external_link.dart';
import 'package:linefm_radio/features/update/update_controller.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/theme/typography.dart';
import 'package:linefm_radio/ui/widgets/named_dialog.dart';
import 'package:linefm_radio/ui/widgets/settings_switch.dart';
import 'package:material_ui/material_ui.dart';

/// Status line of the updater in the user's language.
String updateStatusText(AppLocalizations l10n, UpdateState s) {
  final version = s.version?.toString() ?? '';
  return switch (s.phase) {
    UpdatePhase.inactive || UpdatePhase.idle => l10n.updateStatusIdle,
    UpdatePhase.checking => l10n.updateStatusChecking,
    UpdatePhase.upToDate => l10n.updateStatusUpToDate,
    UpdatePhase.available => l10n.updateStatusAvailable(version),
    UpdatePhase.downloading => l10n.updateStatusDownloading(
      version,
      ((s.progress ?? 0) * 100).floor(),
    ),
    UpdatePhase.ready => l10n.updateStatusReady(version),
    UpdatePhase.installing => l10n.updateStatusInstalling(version),
    UpdatePhase.failed => switch (s.failure ?? UpdateFailure.network) {
      UpdateFailure.network => l10n.updateFailedNetwork,
      UpdateFailure.wrongHost => l10n.updateFailedWrongHost,
      UpdateFailure.tooLarge => l10n.updateFailedTooLarge,
      UpdateFailure.badResponse => l10n.updateFailedBadResponse,
      UpdateFailure.noAsset => l10n.updateFailedNoAsset,
      UpdateFailure.signatureInvalid => l10n.updateFailedSignature,
      UpdateFailure.checksumMissing => l10n.updateFailedChecksumMissing,
      UpdateFailure.checksumMismatch => l10n.updateFailedChecksumMismatch,
      UpdateFailure.launchFailed => l10n.updateFailedLaunch,
    },
  };
}

/// Asks before the installer starts; starts it on "Install".
Future<void> confirmAndInstallUpdate(
  BuildContext context,
  WidgetRef ref,
) async {
  final l10n = AppLocalizations.of(context);
  final version = ref.read(updateControllerProvider).version?.toString() ?? '';
  final title = l10n.updateConfirmTitle(version);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => NamedDialog(
      label: title,
      child: AlertDialog(
        semanticLabel: title,
        title: Text(title),
        content: Text(l10n.updateConfirmBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.updateConfirmLater),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.updateInstall),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return;
  await ref.read(updateControllerProvider.notifier).install();
}

/// Settings block "Updates": automatic installs, channel, "Check now",
/// status, download and skip. With the updater off, desktop builds show a link to the releases.
class UpdateSection extends ConsumerWidget {
  const UpdateSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(updateControllerProvider);
    final l10n = AppLocalizations.of(context);
    final c = context.linefm;
    if (state.phase == UpdatePhase.inactive) {
      final manual =
          !ref.watch(appConfigProvider).updaterEnabled &&
          ref.watch(updateTargetProvider) != null;
      return manual ? _ManualUpdates(l10n: l10n) : const SizedBox.shrink();
    }
    final controller = ref.read(updateControllerProvider.notifier);
    ref.watch(settingsProvider.select((s) => s.updateChannel));
    // "auto" resolves to the stage of the running version; show that.
    // Alpha is historic only and shown as the closest choice, beta.
    final selected = switch (controller.stage) {
      ReleaseStage.stable => UpdateChannel.stable,
      ReleaseStage.rc => UpdateChannel.rc,
      ReleaseStage.beta || ReleaseStage.alpha || null => UpdateChannel.beta,
    };
    final busy =
        state.phase == UpdatePhase.checking ||
        state.phase == UpdatePhase.downloading ||
        state.phase == UpdatePhase.installing;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: LinefmSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              header: true,
              headingLevel: 2,
              container: true,
              child: Text(
                l10n.updateTitle,
                style: LinefmText.settingTitle.copyWith(color: c.text),
              ),
            ),
            const SizedBox(height: LinefmSpace.xs),
            Text(
              l10n.updateBody,
              style: LinefmText.settingCopy.copyWith(color: c.muted),
            ),
            SettingsSwitch(
              title: l10n.updateAutoInstallTitle,
              subtitle: l10n.updateAutoInstallBody,
              value: ref.watch(
                settingsProvider.select((s) => s.autoInstallUpdates),
              ),
              onChanged: (v) {
                if (!v) controller.cancelAutoInstall();
                ref
                    .read(settingsProvider.notifier)
                    .update((s) => s.copyWith(autoInstallUpdates: v));
              },
            ),
            const SizedBox(height: LinefmSpace.md),
            Semantics(
              container: true,
              label: l10n.updateChannelLabel,
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<UpdateChannel>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    foregroundColor: c.text,
                    backgroundColor: Colors.transparent,
                    selectedForegroundColor: c.onAccent,
                    selectedBackgroundColor: c.accent,
                    side: BorderSide(color: c.muted),
                    textStyle: LinefmText.listMeta,
                    minimumSize: const Size(0, LinefmMetrics.minTarget),
                  ),
                  segments: <ButtonSegment<UpdateChannel>>[
                    ButtonSegment<UpdateChannel>(
                      value: UpdateChannel.stable,
                      label: Text(l10n.updateChannelStable),
                    ),
                    ButtonSegment<UpdateChannel>(
                      value: UpdateChannel.rc,
                      label: Text(l10n.updateChannelRc),
                    ),
                    ButtonSegment<UpdateChannel>(
                      value: UpdateChannel.beta,
                      label: Text(l10n.updateChannelBeta),
                    ),
                  ],
                  selected: <UpdateChannel>{selected},
                  onSelectionChanged: (s) => ref
                      .read(settingsProvider.notifier)
                      .update((x) => x.copyWith(updateChannel: s.first.name)),
                ),
              ),
            ),
            const SizedBox(height: LinefmSpace.md),
            Semantics(
              liveRegion: true,
              container: true,
              child: Text(
                updateStatusText(l10n, state),
                style: LinefmText.settingCopy.copyWith(color: c.text),
              ),
            ),
            if (state.phase == UpdatePhase.downloading) ...<Widget>[
              const SizedBox(height: LinefmSpace.xs),
              ExcludeSemantics(
                child: LinearProgressIndicator(value: state.progress),
              ),
            ],
            const SizedBox(height: LinefmSpace.md),
            Wrap(
              spacing: LinefmSpace.md,
              runSpacing: LinefmSpace.xs,
              children: <Widget>[
                OutlinedButton(
                  onPressed: busy || state.phase == UpdatePhase.ready
                      ? null
                      : () => unawaited(controller.checkNow()),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, LinefmMetrics.minTarget),
                  ),
                  child: Text(l10n.updateCheckNow),
                ),
                if (state.phase == UpdatePhase.available) ...<Widget>[
                  FilledButton(
                    onPressed: () => unawaited(controller.download()),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, LinefmMetrics.minTarget),
                    ),
                    child: Text(l10n.updateDownload),
                  ),
                  TextButton(
                    onPressed: controller.skip,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, LinefmMetrics.minTarget),
                    ),
                    child: Text(l10n.updateSkip),
                  ),
                ],
                if (state.phase == UpdatePhase.ready)
                  FilledButton(
                    onPressed: () =>
                        unawaited(confirmAndInstallUpdate(context, ref)),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, LinefmMetrics.minTarget),
                    ),
                    child: Text(l10n.updateInstall),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Updater switched off: updates come manually from the release page.
class _ManualUpdates extends ConsumerWidget {
  const _ManualUpdates({required this.l10n});

  final AppLocalizations l10n;

  static final Uri releasePage = Uri.https(
    'github.com',
    '/$updateRepoOwner/$updateRepoName/releases',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.linefm;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: LinefmSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              header: true,
              headingLevel: 2,
              container: true,
              child: Text(
                l10n.updateTitle,
                style: LinefmText.settingTitle.copyWith(color: c.text),
              ),
            ),
            const SizedBox(height: LinefmSpace.xs),
            Text(
              l10n.updateManualBody,
              style: LinefmText.settingCopy.copyWith(color: c.muted),
            ),
            const SizedBox(height: LinefmSpace.md),
            OutlinedButton(
              onPressed: () =>
                  unawaited(ref.read(urlOpenerProvider)(releasePage)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, LinefmMetrics.minTarget),
              ),
              child: Text(l10n.updateOpenReleases),
            ),
          ],
        ),
      ),
    );
  }
}
