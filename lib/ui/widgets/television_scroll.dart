import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Text pages have nothing the D-pad could focus, so on Android TV the page
/// itself takes the focus and the up and down keys scroll it. At the top or
/// bottom edge the key is passed on, so the focus can leave the page.
class TelevisionScroll extends StatefulWidget {
  const TelevisionScroll({super.key, required this.builder});

  /// Builds the scroll view with the given controller.
  final Widget Function(BuildContext context, ScrollController controller)
  builder;

  /// Distance of one key press in logical pixels.
  static const double step = 120;

  @override
  State<TelevisionScroll> createState() => _TelevisionScrollState();
}

class _TelevisionScrollState extends State<TelevisionScroll> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !_controller.hasClients) {
      return KeyEventResult.ignored;
    }
    final down = event.logicalKey == LogicalKeyboardKey.arrowDown;
    if (!down && event.logicalKey != LogicalKeyboardKey.arrowUp) {
      return KeyEventResult.ignored;
    }
    final position = _controller.position;
    final target = position.pixels + (down ? 1 : -1) * TelevisionScroll.step;
    if (down
        ? position.pixels >= position.maxScrollExtent
        : position.pixels <= position.minScrollExtent) {
      return KeyEventResult.ignored;
    }
    _controller.jumpTo(
      target.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) =>
      Focus(onKeyEvent: _onKey, child: widget.builder(context, _controller));
}
