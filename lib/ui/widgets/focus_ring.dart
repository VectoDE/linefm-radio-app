import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Thickness of the focus ring, as theme extension: 2 dp normally, thicker
/// on Android TV where the ring is read from the sofa.
@immutable
class LinefmFocusStyle extends ThemeExtension<LinefmFocusStyle> {
  const LinefmFocusStyle({this.ringWidth = 2});

  static const double televisionRingWidth = 4;

  final double ringWidth;

  @override
  LinefmFocusStyle copyWith({double? ringWidth}) =>
      LinefmFocusStyle(ringWidth: ringWidth ?? this.ringWidth);

  @override
  LinefmFocusStyle lerp(LinefmFocusStyle? other, double t) => other == null
      ? this
      : LinefmFocusStyle(
          ringWidth: ringWidth + (other.ringWidth - ringWidth) * t,
        );
}

/// Visible keyboard focus ring as in the web app (`outline: 2px solid
/// accent; outline-offset: 4px`). Appears only with keyboard and remote
/// control navigation (traditional focus mode), not with touch or mouse
/// click. The ring is drawn outside the child and does not change the
/// layout.
///
/// Contrast of the ring (`accent` on `background`): dark 18.6:1, light 17.1:1.
class FocusRing extends StatefulWidget {
  const FocusRing({
    super.key,
    required this.child,
    this.borderRadius = LinefmMetrics.radiusCard,
    this.offset = 4,
    this.shape = BoxShape.rectangle,
  });

  final Widget child;
  final double borderRadius;
  final double offset;
  final BoxShape shape;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    super.dispose();
  }

  // Focus can arrive before the first key switches the highlight mode; the
  // ring must still appear once keyboard navigation starts.
  void _onHighlightMode(FocusHighlightMode _) {
    // The listener is removed in dispose, so the state is always mounted.
    if (_focused) setState(() {});
  }

  bool get _visible =>
      _focused &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.extension<LinefmColors>()!.accent;
    final width = theme.extension<LinefmFocusStyle>()?.ringWidth ?? 2;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (value) => setState(() => _focused = value),
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          widget.child,
          if (_visible)
            Positioned.fill(
              left: -widget.offset,
              top: -widget.offset,
              right: -widget.offset,
              bottom: -widget.offset,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: widget.shape,
                    borderRadius: widget.shape == BoxShape.circle
                        ? null
                        : BorderRadius.circular(
                            widget.borderRadius + widget.offset,
                          ),
                    border: Border.all(color: color, width: width),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
