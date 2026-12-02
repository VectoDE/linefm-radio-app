part of 'settings_screen.dart';

/// Selection row with segments (appearance, language): title as heading,
/// optionally an explanation, the segments below. The screen reader reports
/// a button and the chosen state per segment.
class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.title,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.body,
  });

  final String title;
  final String? body;
  final List<ButtonSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  /// Space a segment needs besides its label: horizontal padding (2 x 12),
  /// icon (18) with gap (8) and the border.
  static const double _segmentChrome = 52;

  /// True if every label fits on one line in an equal share of [width].
  /// Otherwise the segments stack, so no label ever breaks inside a word
  /// (long words like "Systemsprache", large text scale, narrow screens).
  bool _segmentsFitInline(BuildContext context, double width) {
    if (segments.isEmpty) return true;
    final share = width / segments.length - _segmentChrome;
    if (share <= 0) return false;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    for (final s in segments) {
      final label = s.label;
      final text = label is Text ? label.data : null;
      if (text == null) continue;
      final painter = TextPainter(
        text: TextSpan(text: text, style: LinefmText.listMeta),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final needed = painter.width;
      painter.dispose();
      if (needed > share) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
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
                title,
                style: LinefmText.settingTitle.copyWith(color: c.text),
              ),
            ),
            if (body != null) ...<Widget>[
              const SizedBox(height: LinefmSpace.xs),
              Text(
                body!,
                style: LinefmText.settingCopy.copyWith(color: c.muted),
              ),
            ],
            const SizedBox(height: LinefmSpace.md),
            LayoutBuilder(
              // Too narrow for three segments side by side (320 dp, large
              // text): stacked instead of letter by letter.
              // The ring marks the group that holds the focus; the focused
              // segment itself shows the focus fill.
              builder: (context, box) => FocusRing(
                borderRadius: LinefmMetrics.radiusLogo,
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<T>(
                    direction: _segmentsFitInline(context, box.maxWidth)
                        ? Axis.horizontal
                        : Axis.vertical,
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      foregroundColor: c.text,
                      backgroundColor: Colors.transparent,
                      selectedForegroundColor: c.onAccent,
                      selectedBackgroundColor: c.accent,
                      side: BorderSide(color: c.muted),
                      textStyle: LinefmText.listMeta,
                      minimumSize: const Size(0, LinefmMetrics.minTarget),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          LinefmMetrics.radiusLogo,
                        ),
                      ),
                    ),
                    // The "selected" state sits in the label part so that it falls into
                    // the screen reader's button node.
                    segments: <ButtonSegment<T>>[
                      for (final s in segments)
                        ButtonSegment<T>(
                          value: s.value,
                          icon: s.icon,
                          enabled: s.enabled,
                          label: Semantics(
                            selected: s.value == selected,
                            inMutuallyExclusiveGroup: true,
                            child: s.label,
                          ),
                        ),
                    ],
                    selected: <T>{selected},
                    onSelectionChanged: (s) => onChanged(s.first),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Alarm" row with the next alarm time; opens the alarm screen.
class _AlarmRow extends ConsumerWidget {
  const _AlarmRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final rules = ref.watch(alarmProvider);
    final now = ref.watch(clockProvider).now();
    final next = AlarmSchedule.nextOf(rules, now);
    return _NavRow(
      title: l10n.settingAlarmTitle,
      subtitle: next == null
          ? l10n.settingAlarmBodyOff
          : l10n.alarmNext(formatAlarmTime(context, l10n, next, now)),
      onTap: () => openAlarm(context),
    );
  }
}

/// Row with title, optional description and arrow.
class _NavRow extends StatelessWidget {
  const _NavRow({required this.title, required this.onTap, this.subtitle});

  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.linefm;
    return SemanticFocus(
      builder: (_, focused, onFocus, child) => Semantics(
        container: true,
        button: true,
        label: title,
        hint: subtitle,
        excludeSemantics: true,
        onTap: onTap,
        focusable: true,
        focused: focused,
        onFocus: onFocus,
        child: child,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.line)),
        ),
        child: FocusRing(
          offset: 2,

          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(LinefmMetrics.radiusCard),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: LinefmMetrics.minTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: LinefmSpace.lg),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            title,
                            style: LinefmText.settingTitle.copyWith(
                              color: c.text,
                            ),
                          ),
                          if (subtitle != null) ...<Widget>[
                            const SizedBox(height: LinefmSpace.xs),
                            Text(
                              subtitle!,
                              style: LinefmText.settingCopy.copyWith(
                                color: c.muted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: LinefmSpace.xl),
                    Icon(Icons.chevron_right, color: c.muted),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
