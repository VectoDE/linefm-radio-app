import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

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
    if (mounted && _focused) setState(() {});
  }

  bool get _visible =>
      _focused &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).extension<LinefmColors>()!.accent;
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
                    border: Border.all(color: color, width: 2),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
