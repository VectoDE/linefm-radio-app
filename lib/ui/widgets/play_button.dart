import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:linefm_radio/domain/player_ui_state.dart';
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:linefm_radio/ui/widgets/focus_ring.dart';
import 'package:linefm_radio/ui/widgets/semantic_focus.dart';
import 'package:material_ui/material_ui.dart';

/// Play/connect/stop button (`fa-circle-play`, spinner, `fa-circle-stop`).
///
/// - [PlayerStatus.playing] shows stop, `idle`/`error` play,
///   `connecting`/`reconnecting` a spinner (button then disabled, the
///   minimum duration of 1 s is controlled by the controller, not the widget).
/// - The icons switch with a short scale/fade animation (180 ms), the button
///   scales on hover (desktop, 1.05) and press (0.94) and shows the focus
///   ring on keyboard focus.
/// - The tap target is at least 48 dp.
class PlayButton extends StatelessWidget {
  const PlayButton({
    super.key,
    required this.status,
    required this.onPressed,
    this.size = 66,
    this.color,
    this.labelPlay = 'Play',
    this.labelConnecting = 'Connecting',
    this.labelStop = 'Stop',
  });

  final PlayerStatus status;
  final VoidCallback? onPressed;

  /// Diameter: player 66, mini player 70, mini player phone 56.
  final double size;

  /// Icon color. Default `accent`; set `onPlayerBody` on a station gradient.
  final Color? color;

  /// Labels for screen readers (localized by the caller, web wording:
  /// "Stream starten", "Stream wird verbunden", "Stream stoppen").
  final String labelPlay;
  final String labelConnecting;
  final String labelStop;

  bool get _busy =>
      status == PlayerStatus.connecting || status == PlayerStatus.reconnecting;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<LinefmColors>()!;
    final fg = color ?? colors.accent;
    final playing = status == PlayerStatus.playing;
    final label = _busy ? labelConnecting : (playing ? labelStop : labelPlay);
    final iconSize = size * 45 / 66;
    final spinnerSize = size * 30 / 66;
    final hit = size < LinefmMetrics.minTarget ? LinefmMetrics.minTarget : size;

    final Widget glyph = _busy
        ? SizedBox.square(
            key: const ValueKey<String>('connecting'),
            dimension: spinnerSize,
            child: CircularProgressIndicator(strokeWidth: 3, color: fg),
          )
        : FaIcon(
            playing ? FontAwesomeIcons.circleStop : FontAwesomeIcons.circlePlay,
            key: ValueKey<bool>(playing),
            size: iconSize,
            color: fg,
          );

    return SemanticFocus(
      builder: (context, focused, onFocus, child) => Semantics(
        container: true,
        button: true,
        enabled: onPressed != null && !_busy,
        label: label,
        focusable: true,
        focused: focused,
        onFocus: onFocus,
        excludeSemantics: true,
        onTap: _busy ? null : onPressed,
        child: child,
      ),
      child: FocusRing(
        borderRadius: hit / 2,
        shape: BoxShape.circle,
        child: _Pressable(
          onPressed: _busy ? null : onPressed,
          size: hit,
          child: AnimatedSwitcher(
            duration: LinefmMetrics.fast,
            switchInCurve: Curves.easeOutBack,
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: animation,
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: glyph,
          ),
        ),
      ),
    );
  }
}

/// Round button with hover and press scaling and keyboard operation.
class _Pressable extends StatefulWidget {
  const _Pressable({
    required this.onPressed,
    required this.size,
    required this.child,
  });

  final VoidCallback? onPressed;
  final double size;
  final Widget child;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _hover = false;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final scale = reduce ? 1.0 : (_down ? 0.94 : (_hover ? 1.05 : 1.0));
    return SizedBox.square(
      dimension: widget.size,
      child: InkResponse(
        onTap: widget.onPressed,
        onHover: (v) => setState(() => _hover = v),
        onHighlightChanged: (v) => setState(() => _down = v),
        radius: widget.size / 2,
        highlightColor: Colors.transparent,
        child: AnimatedScale(
          scale: scale,
          duration: LinefmMetrics.fast,
          curve: Curves.easeOut,
          child: Center(child: widget.child),
        ),
      ),
    );
  }
}
