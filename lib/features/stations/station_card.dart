import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:linefm_radio/domain/station.dart';
import 'package:linefm_radio/ui/theme/station_style.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/theme/typography.dart';
import 'package:linefm_radio/ui/widgets/focus_ring.dart';
import 'package:linefm_radio/ui/widgets/marquee_text.dart';
import 'package:linefm_radio/ui/widgets/quiet_tooltip.dart';
import 'package:linefm_radio/ui/widgets/semantic_focus.dart';
import 'package:linefm_radio/ui/widgets/station_art.dart';
import 'package:material_ui/material_ui.dart';

/// Card of a station (`.station-card` of the web app).
///
/// - [grid] false: row for phones (logo 72, at least 90 high).
/// - [grid] true: tile from 600 dp (logo 76 top centre, at least 196 high,
///   name and ticker centred).
/// - Gradient of 285 degrees from 20 % station colour into `surface`, border 2 dp in
///   `background`, in the station colour when active or hovered (lightened
///   if contrast is lacking, see `StationStyle.border`).
/// - On the active card three bars show that it is playing.
/// - With [onToggleFavorite] a star sits at the top right: tapping remembers the
///   station as a favorite station or removes it. For
///   screen readers this is its own action of the card ([favoriteLabel]).
class StationCard extends StatefulWidget {
  const StationCard({
    super.key,
    required this.station,
    required this.semanticLabel,
    required this.onTap,
    this.ticker = '',
    this.active = false,
    this.playing = false,
    this.grid = false,
    this.marquee = true,
    this.onLongPress,
    this.longPressLabel,
    this.favorite = false,
    this.onToggleFavorite,
    this.favoriteLabel,
  });

  final Station station;

  /// Ticker "Artist - Title", empty as long as unknown.
  final String ticker;

  /// Label for screen readers (localized by the caller).
  final String semanticLabel;

  final bool active;
  final bool playing;
  final bool grid;

  /// "Marquee" setting.
  final bool marquee;

  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Label of the long-press action for screen readers.
  final String? longPressLabel;

  /// Station is remembered as a favorite station (star filled).
  final bool favorite;

  /// Star tapped. Without a callback the card shows no star.
  final VoidCallback? onToggleFavorite;

  /// Tooltip and screen reader action of the star ("... remember"/"... remove").
  final String? favoriteLabel;

  @override
  State<StationCard> createState() => _StationCardState();
}

class _StationCardState extends State<StationCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.linefm;
    final station = widget.station;
    final accent = StationStyle.border(station.color, colors);
    // Border only for the active station; hover raises the card with a shadow
    // so that never two cards look selected.
    final hovered = _hover && !widget.active;
    final radius = BorderRadius.circular(LinefmMetrics.radiusCard);
    final grid = widget.grid;
    final artSize = grid ? 76.0 : 72.0;
    final onToggleFavorite = widget.onToggleFavorite;
    final favoriteLabel = widget.favoriteLabel ?? '';
    final hasStar = onToggleFavorite != null;

    final name = Text(
      station.displayName.toUpperCase(),
      // Two lines in both modes: at large text the four LineFM names
      // differ only after "LINEFM +", and one line cut them to the same text.
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: grid ? TextAlign.center : TextAlign.start,
      style: LinefmText.stationName(grid: grid).copyWith(color: colors.text),
    );
    final ticker = widget.ticker.isEmpty
        ? SizedBox(
            height:
                MediaQuery.textScalerOf(context)
                    .scale(LinefmText.ticker.fontSize!) *
                1.4,
          )
        : MarqueeText(
            widget.ticker,
            enabled: widget.marquee,
            textAlign: grid ? TextAlign.center : TextAlign.start,
            style: LinefmText.ticker.copyWith(color: colors.tickerText),
          );

    final copy = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: grid
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: <Widget>[
        name,
        const SizedBox(height: LinefmSpace.sm),
        ticker,
      ],
    );

    final Widget content = grid
        ? Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              StationArt(station: station, size: artSize),
              const SizedBox(height: LinefmSpace.lg),
              copy,
            ],
          )
        : Row(
            children: <Widget>[
              StationArt(station: station, size: artSize),
              const SizedBox(width: 13),
              Expanded(child: copy),
            ],
          );

    final actions = <CustomSemanticsAction, VoidCallback>{
      if (onToggleFavorite != null && favoriteLabel.isNotEmpty)
        CustomSemanticsAction(label: favoriteLabel): onToggleFavorite,
      if (widget.onLongPress != null && widget.longPressLabel != null)
        CustomSemanticsAction(label: widget.longPressLabel!):
            widget.onLongPress!,
    };

    final card = SemanticFocus(
      builder: (context, focused, onFocus, child) => Semantics(
        container: true,
        button: true,
        selected: widget.active,
        label: widget.semanticLabel,
        focusable: true,
        focused: focused,
        onFocus: onFocus,
        excludeSemantics: true,
        onTap: widget.onTap,
        customSemanticsActions: actions.isEmpty ? null : actions,
        child: child,
      ),
      child: FocusRing(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: widget.active ? accent : colors.background,
              width: 2,
            ),
            boxShadow: hovered
                ? <BoxShadow>[
                    BoxShadow(
                      color: colors.coverShadow,
                      blurRadius: LinefmSpace.lg,
                      offset: const Offset(0, LinefmSpace.xs),
                    ),
                  ]
                : null,
            gradient: StationStyle.cardGradient(station.color, colors),
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              onHover: (v) => setState(() => _hover = v),
              borderRadius: radius,
              child: Stack(
                children: <Widget>[
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: grid ? 192 : 86),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        grid ? LinefmSpace.lg : LinefmSpace.md,
                        grid ? LinefmSpace.lg : LinefmSpace.md,
                        // Space for the star next to the marquee text.
                        hasStar && !grid
                            ? 50
                            : (grid ? LinefmSpace.lg : LinefmSpace.md),
                        grid ? LinefmSpace.lg : LinefmSpace.md,
                      ),
                      child: Align(
                        alignment: grid
                            ? Alignment.center
                            : Alignment.centerLeft,
                        child: content,
                      ),
                    ),
                  ),
                  if (widget.active && widget.playing)
                    Positioned(
                      top: hasStar ? 21 : (grid ? 12 : 10),
                      right: hasStar ? 54 : (grid ? 12 : 10),
                      child: _PlayingBars(color: accent),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (onToggleFavorite == null) return card;
    // The star sits next to (not inside) the card node: own, named
    // switch for keyboard and screen reader. The card action
    // additionally stays for swipe navigation.
    return Stack(
      children: <Widget>[
        card,
        Positioned(
          top: 2,
          right: 2,
          child: _FavoriteStar(
            favorite: widget.favorite,
            tooltip: favoriteLabel,
            activeColor: accent,
            idleColor: colors.muted,
            onPressed: onToggleFavorite,
          ),
        ),
      ],
    );
  }
}

/// Star of the favorite stations: switch with its own name ("... remember" /
/// "... remove") and 48 dp target size.
class _FavoriteStar extends StatelessWidget {
  const _FavoriteStar({
    required this.favorite,
    required this.tooltip,
    required this.activeColor,
    required this.idleColor,
    required this.onPressed,
  });

  final bool favorite;
  final String tooltip;
  final Color activeColor;
  final Color idleColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    // Own node (container), otherwise "toggled" moves into the parent
    // node and axe reports a switch around card and star
    // (nested-interactive). Focusable like all buttons.
    return SemanticFocus(
      builder: (_, focused, onFocus, child) => Semantics(
        container: true,
        button: true,
        toggled: favorite,
        label: tooltip,
        excludeSemantics: true,
        onTap: onPressed,
        focusable: true,
        focused: focused,
        onFocus: onFocus,
        child: child,
      ),
      child: QuietTooltip(
        message: tooltip,
        child: IconButton(
          key: const ValueKey<String>('station-favorite-star'),
          onPressed: onPressed,
          iconSize: 18,
          style: IconButton.styleFrom(
            minimumSize: const Size(48, 48),
            fixedSize: const Size(48, 48),
            padding: EdgeInsets.zero,
          ),
          icon: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
            transitionBuilder: (child, animation) =>
                ScaleTransition(scale: animation, child: child),
            child: FaIcon(
              favorite ? FontAwesomeIcons.solidStar : FontAwesomeIcons.star,
              key: ValueKey<bool>(favorite),
              size: 18,
              color: favorite ? activeColor : idleColor,
            ),
          ),
        ),
      ),
    );
  }
}

/// Three bars alternating, still with `disableAnimations`.
class _PlayingBars extends StatefulWidget {
  const _PlayingBars({required this.color});

  final Color color;

  @override
  State<_PlayingBars> createState() => _PlayingBarsState();
}

class _PlayingBarsState extends State<_PlayingBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = 0.5;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 14,
        height: 14,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              for (var i = 0; i < 3; i++)
                Container(
                  width: 3,
                  height: 4 + 10 * _wave(_c.value + i / 3),
                  decoration: BoxDecoration(
                    color: widget.color,
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Sine 0 to 1.
  double _wave(double t) {
    final x = (t % 1) * 2;
    return x < 1 ? x : 2 - x;
  }
}
