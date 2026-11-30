import 'package:material_ui/material_ui.dart';

/// Fade-in animation for list rows: fades in with a slight upward slide,
/// each row offset by [stepMs] milliseconds (web app: 40 ms per entry).
///
/// Runs only once when the row is first built. With the system setting
/// `disableAnimations` the row appears immediately. The offset is capped at
/// [maxSteps] rows so that long lists do not feel sluggish.
class StaggerIn extends StatefulWidget {
  const StaggerIn({
    super.key,
    required this.index,
    required this.child,
    this.stepMs = 40,
    this.maxSteps = 10,
  });

  final int index;
  final Widget child;
  final int stepMs;
  final int maxSteps;

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  static const int _durationMs = 280;

  late final int _delayMs =
      (widget.index < widget.maxSteps ? widget.index : widget.maxSteps) *
      widget.stepMs;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _durationMs + _delayMs),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _delayMs / (_durationMs + _delayMs),
      1,
      curve: Curves.easeOutCubic,
    ),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) => Opacity(
        opacity: _curve.value,
        child: Transform.translate(
          offset: Offset(0, (1 - _curve.value) * 8),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}
