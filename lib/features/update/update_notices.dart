import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/core/update/web_update.dart';
import 'package:linefm_radio/features/update/update_controller.dart';
import 'package:linefm_radio/features/update/update_section.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Short notices for new versions, shown over [child]:
///
/// - desktop: a background check found a release ("Download"), and a
///   verified download waits for the install ("Install", then a dialog);
/// - desktop with automatic installs: the verified download installs after
///   [UpdateController.autoInstallNotice] unless the user taps "Not now";
/// - web: a new build took over through the service worker ("Reload").
///
/// With automatic installs off every action needs a tap.
class UpdateNotices extends ConsumerStatefulWidget {
  const UpdateNotices({
    required this.child,
    this.webUpdates = webUpdateAvailable,
    this.reload = reloadWebApp,
    super.key,
  });

  final Widget child;

  /// Fires when a new web build took over; replaced in tests.
  final Stream<void> Function() webUpdates;

  /// Reloads the web app; replaced in tests.
  final VoidCallback reload;

  @override
  ConsumerState<UpdateNotices> createState() => _UpdateNoticesState();
}

class _UpdateNoticesState extends ConsumerState<UpdateNotices> {
  StreamSubscription<void>? _web;

  @override
  void initState() {
    super.initState();
    ref.listenManual<UpdateState>(updateControllerProvider, (previous, next) {
      if (previous?.phase == next.phase) return;
      if (next.phase == UpdatePhase.available && next.automatic) {
        // With automatic installs on the download starts by itself.
        if (!ref.read(settingsProvider).autoInstallUpdates) {
          _showAvailable(next);
        }
      } else if (next.phase == UpdatePhase.ready) {
        if (next.automatic) {
          _showAutoInstall(next);
        } else {
          _showReady(next);
        }
      }
    });
    _web = widget.webUpdates().listen((_) => _showWebReload());
  }

  @override
  void dispose() {
    unawaited(_web?.cancel());
    super.dispose();
  }

  void _show(String text, String action, VoidCallback onPressed, Duration d) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null || !mounted) return;
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: d,
        content: Text(text),
        action: SnackBarAction(label: action, onPressed: onPressed),
      ),
    );
  }

  void _showAvailable(UpdateState state) {
    final l10n = AppLocalizations.of(context);
    _show(
      l10n.updateAvailableNotice(state.version?.toString() ?? ''),
      l10n.updateDownload,
      () => unawaited(ref.read(updateControllerProvider.notifier).download()),
      const Duration(seconds: 30),
    );
  }

  void _showReady(UpdateState state) {
    final l10n = AppLocalizations.of(context);
    _show(
      l10n.updateReadyNotice(state.version?.toString() ?? ''),
      l10n.updateInstall,
      () => unawaited(confirmAndInstallUpdate(context, ref)),
      const Duration(seconds: 30),
    );
  }

  void _showAutoInstall(UpdateState state) {
    final l10n = AppLocalizations.of(context);
    _show(
      l10n.updateAutoInstallNotice(state.version?.toString() ?? ''),
      l10n.updateAutoInstallCancel,
      ref.read(updateControllerProvider.notifier).cancelAutoInstall,
      UpdateController.autoInstallNotice,
    );
  }

  void _showWebReload() {
    final l10n = AppLocalizations.of(context);
    _show(
      l10n.webUpdateNotice,
      l10n.webUpdateReload,
      widget.reload,
      const Duration(days: 1),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
