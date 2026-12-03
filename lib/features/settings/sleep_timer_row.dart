import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linefm_radio/app/providers.dart';
import 'package:linefm_radio/domain/sleep_timer/sleep_timer_logic.dart';
import 'package:linefm_radio/l10n/gen/app_localizations.dart';
import 'package:linefm_radio/services/sleep_timer/sleep_timer_service.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/theme/typography.dart';
import 'package:linefm_radio/ui/widgets/focus_ring.dart';
import 'package:material_ui/material_ui.dart';

/// Status text of the sleep timer (web wording) for state [state] at
/// time [now].
String sleepTimerStatusText(
  AppLocalizations l10n,
  SleepTimerState state,
  DateTime now,
) {
  if (!state.isActive) return l10n.sleepTimerStatusNone;
  if (SleepTimerLogic.isExpired(state, now)) return l10n.sleepTimerExpired;
  final left = SleepTimerLogic.remaining(state, now);
  if (left == null || state.mode is SleepTimerEndOfSong) {
    return l10n.sleepTimerStatusEndOfSong;
  }
  final minutes = ((left.inSeconds + 59) ~/ 60).clamp(1, 24 * 60);
  return l10n.sleepTimerStatusRunning(minutes);
}

/// "Sleep timer" row: description with live status and selection Off / 15 / 30 /
/// 45 / 60 min. / End of song.
class SleepTimerRow extends ConsumerStatefulWidget {
  const SleepTimerRow({
    super.key,
    this.showDivider = true,
    this.pickerBelow = false,
  });

  final bool showDivider;

  /// Picker directly under the description at every width (player sheet).
  /// In a wide sheet a picker on the far right drifted away from its label.
  final bool pickerBelow;

  @override
  ConsumerState<SleepTimerRow> createState() => _SleepTimerRowState();
}

class _SleepTimerRowState extends ConsumerState<SleepTimerRow> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && ref.read(sleepTimerProvider).isActive) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _choose(SleepTimerMode mode) async {
    final notifier = ref.read(sleepTimerProvider.notifier);
    if (mode is SleepTimerOff) {
      await notifier.cancel();
    } else {
      await notifier.start(
        mode,
        currentTrack: ref.read(currentTrackProvider).value,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.linefm;
    final state = ref.watch(sleepTimerProvider);
    final now = ref.watch(clockProvider).now();
    final expired = SleepTimerLogic.isExpired(state, now);
    final track = ref.watch(currentTrackProvider).value;
    // Live broadcast: laut.fm does not know the end of the song, so "End of song"
    // does not work then.
    final endOfSongOk = sleepTimerEndOfSongAvailable(track, now);
    final status = sleepTimerStatusText(l10n, state, now);

    final presets = <SleepTimerMode>[
      const SleepTimerOff(),
      for (final m in SleepTimerLogic.presetMinutes) SleepTimerMinutes(m),
      const SleepTimerEndOfSong(),
    ];
    final current = expired || !presets.contains(state.mode)
        ? const SleepTimerOff()
        : state.mode;

    String label(SleepTimerMode m) => switch (m) {
      SleepTimerOff() => l10n.sleepTimerOff,
      SleepTimerMinutes(:final minutes) => l10n.sleepTimerMinutes(minutes),
      SleepTimerEndOfSong() => l10n.sleepTimerEndOfSong,
    };

    // Own height only: in a Row a full-height column stretched the player's
    // sleep timer sheet to ~450 dp.
    final copy = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          l10n.sleepTimerTitle,
          style: LinefmText.settingTitle.copyWith(color: c.text),
        ),
        const SizedBox(height: LinefmSpace.xs),
        Semantics(
          liveRegion: true,
          child: Text(
            status,
            style: LinefmText.settingCopy.copyWith(color: c.muted),
          ),
        ),
        if (!endOfSongOk && track != null) ...<Widget>[
          const SizedBox(height: LinefmSpace.xs),
          Text(
            l10n.sleepTimerEndOfSongUnavailable,
            style: LinefmText.settingCopy.copyWith(color: c.muted),
          ),
        ],
      ],
    );

    Widget picker({required bool expand}) => Semantics(
      label: l10n.sleepTimerTitle,
      child: FocusRing(
        borderRadius: LinefmMetrics.radiusLogo,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.surfaceRaised,
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(LinefmMetrics.radiusLogo),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: LinefmSpace.md),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<SleepTimerMode>(
                value: current,
                isExpanded: expand,
                dropdownColor: c.surfaceRaised,
                borderRadius: BorderRadius.circular(
                  LinefmMetrics.radiusPopover,
                ),
                iconEnabledColor: c.muted,
                style: LinefmText.listMeta.copyWith(color: c.text),
                onChanged: (m) {
                  if (m != null) unawaited(_choose(m));
                },
                items: <DropdownMenuItem<SleepTimerMode>>[
                  for (final m in presets)
                    DropdownMenuItem<SleepTimerMode>(
                      value: m,
                      enabled: m is! SleepTimerEndOfSong || endOfSongOk,
                      child: Text(label(m)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        border: widget.showDivider
            ? Border(bottom: BorderSide(color: c.line))
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: LinefmSpace.lg),
        child: LayoutBuilder(
          builder: (context, box) {
            // Narrow or large text: selection below the text.
            final stacked =
                box.maxWidth < 420 ||
                MediaQuery.textScalerOf(context).scale(14) > 20;
            if (widget.pickerBelow) {
              return Column(
                key: const ValueKey<String>('sleep-timer-picker-below'),
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  copy,
                  const SizedBox(height: LinefmSpace.md),
                  picker(expand: stacked),
                ],
              );
            }
            if (stacked) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  copy,
                  const SizedBox(height: LinefmSpace.md),
                  picker(expand: true),
                ],
              );
            }
            return Row(
              children: <Widget>[
                Expanded(child: copy),
                const SizedBox(width: LinefmSpace.xl),
                picker(expand: false),
              ],
            );
          },
        ),
      ),
    );
  }
}
