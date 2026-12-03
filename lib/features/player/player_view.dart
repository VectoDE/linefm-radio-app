import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/domain/track.dart';
import 'package:linefm_radio/features/player/player_schedule.dart';
import 'package:linefm_radio/features/player/player_strings.dart';
import 'package:linefm_radio/ui/theme/station_style.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/theme/typography.dart';
import 'package:linefm_radio/ui/widgets/cover_image.dart';
import 'package:linefm_radio/ui/widgets/focus_ring.dart';
import 'package:linefm_radio/ui/widgets/marquee_text.dart';
import 'package:linefm_radio/ui/widgets/play_button.dart';
import 'package:linefm_radio/ui/widgets/quiet_tooltip.dart';
import 'package:linefm_radio/ui/widgets/semantic_focus.dart';
import 'package:material_ui/material_ui.dart';

part 'player_view_info.dart';
part 'player_view_actions.dart';
part 'player_slot_gap.dart';

/// Display data of the player. Plain values, so the view can be built
/// and tested without providers.
@immutable
class PlayerViewData {
  const PlayerViewData({
    required this.station,
    this.track,
    this.coverUrl,
    this.status = PlayerStatus.idle,
    this.listeners,
    this.isFavorite = false,
    this.marquee = true,
    this.schedule,
  });

  final Station station;

  /// Current title, `null` as long as it is not loaded yet.
  final Track? track;

  /// Cover (iTunes 600x600). `null`: fallback station logo, then initials.
  final String? coverUrl;
  final PlayerStatus status;
  final int? listeners;
  final bool isFavorite;

  /// Setting "Marquee for long titles".
  final bool marquee;

  /// Schedule section below the controls; `null` hides it.
  final ScheduleViewData? schedule;
}

/// Player screen (spec 4.1/4.2): large cover, title and artist, the three
/// buttons of the web app (shuffle, play/stop, heart), below them music services,
/// share and the slots for cast and AirPlay. The background is the gradient
/// from the station colour.
///
/// - Swipe left/right: next/previous station. Swiping down
///   closes the player (not with [embedded]). Screen reader actions offer the
///   same, arrow keys switch the station (desktop).
/// - [topInset]/[bottomInset] keep space free for the header and navigation
///   of the shell above (web: header + 30 at the top, 110 at the bottom).
class PlayerView extends StatelessWidget {
  const PlayerView({
    super.key,
    required this.data,
    required this.strings,
    required this.onTogglePlayback,
    required this.onShuffle,
    required this.onToggleFavorite,
    required this.onShare,
    required this.onOpenMusicLinks,
    required this.onNextStation,
    required this.onPreviousStation,
    this.onClose,
    this.onRetry,
    this.onRetrySchedule,
    this.castSlot,
    this.airPlaySlot,
    this.onSleepTimer,
    this.sleepTimerActive = false,
    this.topInset = 0,
    this.bottomInset = 0,
    this.embedded = false,
    this.television = false,
  });

  final PlayerViewData data;
  final PlayerStrings strings;
  final VoidCallback onTogglePlayback;
  final VoidCallback onShuffle;
  final VoidCallback onToggleFavorite;
  final VoidCallback onShare;
  final VoidCallback onOpenMusicLinks;
  final VoidCallback onNextStation;
  final VoidCallback onPreviousStation;

  /// Closes the player (phone). `null` disables the swipe gesture.
  final VoidCallback? onClose;
  final VoidCallback? onRetry;

  /// Reloads the schedule after an error.
  final VoidCallback? onRetrySchedule;

  /// Slots from P19 (Chromecast) and P17 (AirPlay). Empty slots take
  /// no space.
  final Widget? castSlot;
  final Widget? airPlaySlot;

  /// Opens the sleep timer selection. `null` hides the button.
  final VoidCallback? onSleepTimer;

  /// Sleep timer running: button highlighted.
  final bool sleepTimerActive;
  final double topInset;
  final double bottomInset;

  /// In the fixed player column of wide layouts: no closing.
  final bool embedded;

  /// Android TV: the arrows are D-pad navigation only. The player area is
  /// then no focus stop of its own (it was an invisible 380 x 540 stop that
  /// swallowed left and right) and the arrows do not step the station.
  final bool television;

  static const double _swipeVelocity = 300;
  static const double _closeVelocity = 700;

  /// Height of everything below the cover in the full-screen player (labels,
  /// controls, action row and gaps), used to fit the cover.
  static const double _chromeHeight = 330;

  /// Smallest cover the full-screen player shrinks to; below that it scrolls.
  static const double _minCover = 120;

  @override
  Widget build(BuildContext context) {
    final colors = context.linefm;
    final brightness = Theme.of(context).brightness;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final station = data.station;
    final schedule = data.schedule;
    final fg = StationStyle.onPlayerBody(station.color, colors, brightness);
    final gradient = StationStyle.playerGradient(
      station.color,
      colors,
      brightness,
    );

    final content = LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final gutter = (width * 0.06).clamp(22.0, 88.0);
        final short = height < 760;
        // Cover size depends on the panel width only: same width, same
        // cover, whatever page is open next to it.
        final coverMax = width >= 600 ? 380.0 : 310.0;
        // Full-screen player: the cover also yields to the height left
        // between header and bottom stack (notice, navigation), so the action
        // row is never hidden behind the storage notice. The embedded panel
        // keeps the width rule only.
        final available = height - topInset - bottomInset;
        final byHeight = embedded
            ? double.infinity
            : math.max(_minCover, available - _chromeHeight);
        final coverSize = math.min(math.min(width * 0.68, coverMax), byHeight);
        // Cover already at its minimum (small phone with the web notice):
        // tighter gaps around it instead of a smaller cover.
        final tight = !embedded && available - _chromeHeight < _minCover;
        final gap = tight ? 8.0 : (short ? 18.0 : 28.0);
        final gapBelow = tight ? 8.0 : (short ? 18.0 : 30.0);
        final radius = width < 600
            ? LinefmMetrics.radiusCoverCompact
            : LinefmMetrics.radiusCover;
        final playing = data.status == PlayerStatus.playing;
        final cover = AnimatedScale(
          scale: playing || reduce ? 1 : 0.93,
          duration: LinefmMetrics.slow,
          curve: Curves.easeOutCubic,
          child: CoverImage(
            station: station,
            url: data.coverUrl,
            size: coverSize,
            borderRadius: radius,
            shadow: true,
            semanticLabel: strings.coverAlt,
          ),
        );

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(gutter, topInset, gutter, bottomInset),
          child: Column(
            children: <Widget>[
              ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(0, height - topInset - bottomInset),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        SizedBox(height: gap),
                        cover,
                        SizedBox(height: gapBelow),
                        _StationLine(
                          name: station.displayName,
                          live: playing,
                          liveLabel: strings.live,
                          color: fg,
                        ),
                        const SizedBox(height: LinefmSpace.md),
                        _TrackInfo(
                          data: data,
                          strings: strings,
                          color: fg,
                          viewportWidth: width,
                        ),
                        if (data.listeners != null) ...<Widget>[
                          const SizedBox(height: LinefmSpace.lg),
                          _ListenerBadge(
                            text: strings.listeners(data.listeners!),
                            color: fg,
                          ),
                        ],
                        SizedBox(height: short ? 16 : 24),
                        _Controls(
                          data: data,
                          strings: strings,
                          color: fg,
                          onShuffle: onShuffle,
                          onTogglePlayback: onTogglePlayback,
                          onToggleFavorite: onToggleFavorite,
                        ),
                        _StatusLine(
                          status: data.status,
                          strings: strings,
                          color: fg,
                          onRetry: onRetry,
                        ),
                        const SizedBox(height: LinefmSpace.sm),
                        _SecondaryRow(
                          data: data,
                          strings: strings,
                          color: fg,
                          onShare: onShare,
                          onOpenMusicLinks: onOpenMusicLinks,
                          castSlot: castSlot,
                          airPlaySlot: airPlaySlot,
                          onSleepTimer: onSleepTimer,
                          sleepTimerActive: sleepTimerActive,
                        ),
                        const SizedBox(height: LinefmSpace.md),
                      ],
                    ),
                  ),
                ),
              ),
              if (schedule != null)
                Padding(
                  padding: const EdgeInsets.only(top: LinefmSpace.xl),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: ScheduleSection(
                      data: schedule,
                      strings: strings.schedule,
                      color: fg,
                      onRetry: onRetrySchedule,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );

    final actions = <CustomSemanticsAction, VoidCallback>{
      CustomSemanticsAction(label: strings.next): onNextStation,
      CustomSemanticsAction(label: strings.previous): onPreviousStation,
      if (!embedded && onClose != null)
        CustomSemanticsAction(label: strings.close): onClose!,
    };

    return AnimatedContainer(
      duration: reduce ? Duration.zero : LinefmMetrics.slow,
      curve: Curves.easeOut,
      decoration: BoxDecoration(gradient: gradient),
      // Material behind the buttons so that ink effects
      // lie above the gradient.
      child: Material(
        type: MaterialType.transparency,
        child: IconTheme(
          data: IconThemeData(color: fg),
          // Arrow keys: CallbackShortcuts must sit ABOVE the focus,
          // key events travel from the focus upwards.
          child: CallbackShortcuts(
            bindings: television
                ? const <ShortcutActivator, VoidCallback>{}
                : <ShortcutActivator, VoidCallback>{
                    const SingleActivator(LogicalKeyboardKey.arrowRight):
                        onNextStation,
                    const SingleActivator(LogicalKeyboardKey.arrowLeft):
                        onPreviousStation,
                  },
            child: Focus(
              autofocus: embedded && !television,
              canRequestFocus: !television,
              skipTraversal: television,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragEnd: (details) {
                  final v = details.primaryVelocity ?? 0;
                  if (v <= -_swipeVelocity) onNextStation();
                  if (v >= _swipeVelocity) onPreviousStation();
                },
                onVerticalDragEnd: embedded || onClose == null
                    ? null
                    : (details) {
                        if ((details.primaryVelocity ?? 0) >= _closeVelocity) {
                          onClose!();
                        }
                      },
                child: Semantics(
                  container: true,
                  customSemanticsActions: actions,
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
