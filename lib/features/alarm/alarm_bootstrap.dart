import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/features/alarm/alarm_hooks.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/services/alarm/alarm_coordinator.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/theme/typography.dart';
import 'package:material_ui/material_ui.dart';

/// Starts the alarm with the app and keeps it up to date:
///
/// * reads the coordinator once at start (reschedules all alarms and
///   attaches the ring listener, even if the alarm screen is never
///   opened),
/// * checks the system permissions at start and on every return to the app
///   (after the system settings, after a time zone/clock change) and then
///   reschedules all alarms,
/// * shows the banner with snooze and off when ringing.
class AlarmBootstrap extends ConsumerStatefulWidget {
  const AlarmBootstrap({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AlarmBootstrap> createState() => _AlarmBootstrapState();
}

class _AlarmBootstrapState extends ConsumerState<AlarmBootstrap>
    with WidgetsBindingObserver {
  late final AlarmCoordinator _coordinator;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _coordinator = ref.read(alarmCoordinatorProvider);
    unawaited(_refresh(reschedule: false));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refresh(reschedule: true));
    }
  }

  Future<void> _refresh({required bool reschedule}) async {
    await ref.read(alarmPermissionStatusProvider.notifier).refresh();
    // Time zone/clock change in the background: the native receiver only set
    // a marker, rescheduling happens here.
    final timeChanged = await ref.read(alarmRescheduleFlagProvider)();
    if (!mounted || !(reschedule || timeChanged)) return;
    await _coordinator.rescheduleAll(ref.read(alarmProvider));
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      textDirection: TextDirection.ltr,
      children: <Widget>[
        Positioned.fill(child: widget.child),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _RingingBanner(coordinator: _coordinator),
        ),
      ],
    );
  }
}

class _RingingBanner extends StatelessWidget {
  const _RingingBanner({required this.coordinator});

  final AlarmCoordinator coordinator;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AlarmRinging?>(
      valueListenable: coordinator.ringing,
      builder: (context, ringing, _) {
        if (ringing == null) return const SizedBox.shrink();
        final l10n = AppLocalizations.of(context);
        final c = context.linefm;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(LinefmSpace.md),
            child: Material(
              color: c.surfaceRaised,
              elevation: 6,
              borderRadius: BorderRadius.circular(LinefmMetrics.radiusCard),
              child: Padding(
                padding: const EdgeInsets.all(LinefmSpace.lg),
                child: Semantics(
                  liveRegion: true,
                  container: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.alarmRingingBody(ringing.station.displayName),
                        style: LinefmText.listTitle.copyWith(color: c.text),
                      ),
                      const SizedBox(height: LinefmSpace.md),
                      Wrap(
                        spacing: LinefmSpace.md,
                        runSpacing: LinefmSpace.sm,
                        children: <Widget>[
                          FilledButton(
                            onPressed: () => coordinator.snooze(ringing.ruleId),
                            child: Text(l10n.alarmSnooze),
                          ),
                          OutlinedButton(
                            onPressed: () =>
                                coordinator.dismiss(ringing.ruleId),
                            child: Text(l10n.alarmDismiss),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
