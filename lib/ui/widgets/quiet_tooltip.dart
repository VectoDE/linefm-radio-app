import 'dart:async';

import 'package:flutter/gestures.dart' show PointerEnterEvent, PointerExitEvent;
import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:linefm_radio/ui/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Hint bubble for mouse (hover) and touch (long press), entirely without
/// semantics.
///
/// Why not `Tooltip`: the Material tooltip attaches its bubble via
/// `OverlayPortal`. Flutter therefore always gives it its own semantics node
/// (even with `excludeFromSemantics`) and links it to the button on the web
/// via `aria-owns`. When the bubble disappears, the attribute stays and
/// points nowhere: axe reports `aria-valid-attr-value` (critical), and
/// `region` as well while it is visible.
///
/// Here the bubble lives in its own [OverlayEntry] unrelated to the button,
/// wrapped in [ExcludeSemantics]. The button carries its label itself
/// (own `Semantics` or `semanticLabel`). Look and wait time come from the
/// [TooltipTheme].
///
/// WCAG 1.4.13 (content on hover or focus):
/// * dismissible: Escape hides the bubble without moving the focus;
/// * hoverable: the bubble stays while the mouse pointer is over it;
/// * persistent: it stays until pointer or focus leave or Escape is pressed.
/// It also appears on keyboard focus (not on focus caused by tapping).
/// The focus frame around the child has no semantics of its own.
///
/// The tree around the child is always the same (even with an empty message),
/// so a change of the message does not discard the child's state (focus,
/// ripple). Escape is only intercepted while the bubble is visible; otherwise
/// the key reaches dialogs and routes as usual. The bubble fades in over
/// [fadeDuration], immediately with reduced motion.
class QuietTooltip extends StatefulWidget {
  const QuietTooltip({super.key, required this.message, required this.child});

  final String message;
  final Widget child;

  @override
  State<QuietTooltip> createState() => _QuietTooltipState();
}

/// Fade-in duration of the bubble (WCAG 2.3.3: short, can be disabled).
const Duration fadeDuration = Duration(milliseconds: 120);

class _QuietTooltipState extends State<QuietTooltip> {
  static const Duration _touchShowDuration = Duration(milliseconds: 1500);
  static const Duration _exitDelay = Duration(milliseconds: 100);

  OverlayEntry? _entry;
  Timer? _timer;
  bool _keyHandlerAdded = false;

  @override
  void didUpdateWidget(QuietTooltip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message) {
      if (widget.message.isEmpty) {
        _hideNow();
      } else {
        // The entry is built in the overlay, a different part of the tree
        // than this widget: marking it during this build phase is an error.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _entry?.markNeedsBuild();
        });
      }
    }
  }

  @override
  void deactivate() {
    _hideNow();
    super.deactivate();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _hideNow();
    super.dispose();
  }

  void _schedule(Duration delay, VoidCallback action) {
    _timer?.cancel();
    _timer = Timer(delay, () {
      if (mounted) action();
    });
  }

  void _onEnter(PointerEnterEvent _) {
    final wait = TooltipTheme.of(context).waitDuration ?? Duration.zero;
    _schedule(wait, _show);
  }

  void _onExit(PointerExitEvent _) => _schedule(_exitDelay, _hideNow);

  /// Pointer on the bubble: do not hide (hoverable).
  void _onBubbleEnter(PointerEnterEvent _) => _timer?.cancel();

  void _onFocusChange(bool focused) {
    if (focused &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional) {
      _timer?.cancel();
      _show();
    } else if (!focused) {
      _hideNow();
    }
  }

  bool _onKey(KeyEvent event) {
    if (_entry != null &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _hideNow();
      return true;
    }
    return false;
  }

  void _onLongPress() {
    _show();
    _schedule(_touchShowDuration, _hideNow);
  }

  void _show() {
    if (_entry != null || widget.message.isEmpty) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final box = context.findRenderObject() as RenderBox?;
    if (overlay == null || box == null || !box.hasSize) return;
    final overlayBox = overlay.context.findRenderObject()! as RenderBox;
    final targetRect =
        box.localToGlobal(Offset.zero, ancestor: overlayBox) & box.size;
    final theme = TooltipTheme.of(context);
    final textStyle = theme.textStyle ?? Theme.of(context).textTheme.bodyMedium;
    _entry = OverlayEntry(
      builder: (overlayContext) => Positioned.fill(
        child: ExcludeSemantics(
          child: CustomSingleChildLayout(
            delegate: _BubbleLayout(
              target: targetRect,
              verticalOffset: theme.verticalOffset ?? 24,
              preferBelow: theme.preferBelow ?? true,
            ),
            // Only the bubble itself accepts the pointer (the rest of the
            // overlay lets it through), so it stays put on hover.
            child: MouseRegion(
              onEnter: _onBubbleEnter,
              onExit: _onExit,
              child: _Fade(
                duration:
                    MediaQuery.maybeDisableAnimationsOf(overlayContext) ?? false
                    ? Duration.zero
                    : fadeDuration,
                child: DecoratedBox(
                  decoration: theme.decoration ?? const BoxDecoration(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: LinefmSpace.sm,
                      vertical: LinefmSpace.xs,
                    ),
                    // Overlay without Material: own text style, otherwise
                    // Flutter draws the yellow underline for missing styles.
                    child: DefaultTextStyle(
                      style: (textStyle ?? const TextStyle()).copyWith(
                        decoration: TextDecoration.none,
                      ),
                      child: Text(widget.message),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(_entry!);
    if (!_keyHandlerAdded) {
      HardwareKeyboard.instance.addHandler(_onKey);
      _keyHandlerAdded = true;
    }
  }

  void _hideNow() {
    _timer?.cancel();
    if (_keyHandlerAdded) {
      HardwareKeyboard.instance.removeHandler(_onKey);
      _keyHandlerAdded = false;
    }
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
  }

  @override
  Widget build(BuildContext context) {
    // Always the same structure; with an empty message `_show` shows nothing.
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: _onFocusChange,
      child: MouseRegion(
        onEnter: _onEnter,
        onExit: _onExit,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onLongPress: _onLongPress,
          excludeFromSemantics: true,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Fading in the bubble; [Duration.zero] shows it immediately.
class _Fade extends StatelessWidget {
  const _Fade({required this.duration, required this.child});

  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (duration == Duration.zero) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOut,
      builder: (_, value, child) => Opacity(opacity: value, child: child),
      child: child,
    );
  }
}

/// Bubble below (or above) the target, centered, kept inside the overlay.
class _BubbleLayout extends SingleChildLayoutDelegate {
  const _BubbleLayout({
    required this.target,
    required this.verticalOffset,
    required this.preferBelow,
  });

  final Rect target;
  final double verticalOffset;
  final bool preferBelow;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) => positionDependentBox(
    size: size,
    childSize: childSize,
    target: target.center,
    verticalOffset: verticalOffset,
    preferBelow: preferBelow,
  );

  @override
  bool shouldRelayout(_BubbleLayout oldDelegate) =>
      target != oldDelegate.target ||
      verticalOffset != oldDelegate.verticalOffset ||
      preferBelow != oldDelegate.preferBelow;
}
